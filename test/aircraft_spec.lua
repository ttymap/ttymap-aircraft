---@diagnostic disable: duplicate-set-field
local t = require "ttymap.test"

-- An OpenSky state vector: icao, callsign, ..., time_position 4,
-- lon 6, lat 7, baro 8, on_ground 9, speed 10, track 11, climb 12, geo 14.
local function plane(id, lon, lat, alt, speed, track, time, climb)
    return { id, "TEST1   ", "", time, time, lon, lat, alt, false, speed, track, climb or 0, nil, alt }
end

local function near(a, b, eps) assert(math.abs(a - b) < (eps or 1e-6), a .. " ~= " .. b) end

-- Metres north and east of `lat0`, `lon0`.
local function offset(lon, lat, lon0, lat0)
    local north = math.rad(lat - lat0) * 6378137
    local east = math.rad(lon - lon0) * 6378137 * math.cos(math.rad(lat0))
    return north, east
end

describe("aircraft motion", function()
    it("flies a plane on from its fix at its speed, heading and climb", function()
        local motion = require "plugin.aircraft.motion"
        motion.update({ plane("a", 139.0, 35.0, 3000, 100, 0, 1000, 5) }, 50, 1004)
        local lon, lat, alt, heading = motion.at(motion.tracks.a, 60)
        local north, east = offset(lon, lat, 139.0, 35.0)
        near(north, 1400, 1)
        near(east, 0, 1e-3)
        near(alt, 3070)
        near(heading, 0)
    end)

    it("eases into a new fix without a jump", function()
        local motion = require "plugin.aircraft.motion"
        motion.update({ plane("a", 139.0, 35.0, 3000, 100, 90, 1000) }, 0, 1000)
        local lon0, lat0 = motion.at(motion.tracks.a, 10)
        -- The next fix puts it 300 m further east than carried on.
        local ahead = 1300 / (6378137 * math.cos(math.rad(35))) * 180 / math.pi
        motion.update({ plane("a", 139.0 + ahead, 35.0, 3000, 100, 90, 1010) }, 10, 1010)
        local lon1, lat1 = motion.at(motion.tracks.a, 10)
        local north, east = offset(lon1, lat1, lon0, lat0)
        near(north, 0, 1e-3)
        near(east, 0, 1e-3)
        local last = 0
        for i = 1, 40 do
            local lon, lat = motion.at(motion.tracks.a, 10 + i * 0.1)
            local _, e = offset(lon, lat, 139.0, 35.0)
            local step = e - last
            -- At most its own 10 m plus the fastest the 300 m fades.
            assert(i == 1 or step < 10 + 0.1 * 1.5 * 300 / motion.EASE + 1e-6, "no lurch: " .. step)
            last = e
        end
        local lon, lat = motion.at(motion.tracks.a, 10 + motion.EASE)
        local _, east1 = offset(lon, lat, 139.0, 35.0)
        near(east1, 1300 + 100 * motion.EASE, 1)
    end)

    it("goes on with a turn seen between fixes", function()
        local motion = require "plugin.aircraft.motion"
        motion.update({ plane("a", 139.0, 35.0, 3000, 100, 0, 1000) }, 0, 1000)
        motion.update({ plane("a", 139.0, 35.01, 3000, 100, 20, 1010) }, 10, 1010)
        local _, _, _, heading = motion.at(motion.tracks.a, 15)
        near(heading, 30, 1e-6)
        local _, _, _, later = motion.at(motion.tracks.a, 60)
        near(later, 50, 1e-6)
    end)

    it("keeps a stale fix where it is and jumps to a far one", function()
        local motion = require "plugin.aircraft.motion"
        motion.update({ plane("a", 139.0, 35.0, 3000, 100, 0, 800) }, 0, 1000)
        local lon, lat, alt = motion.at(motion.tracks.a, 20)
        near(lon, 139.0)
        near(lat, 35.0)
        near(alt, 3000)
        motion.update({ plane("a", 139.0, 35.5, 3000, 100, 0, 1020) }, 20, 1020)
        local _, lat1 = motion.at(motion.tracks.a, 20)
        near(lat1, 35.5)
    end)

    it("drops a plane the feed drops", function()
        local motion = require "plugin.aircraft.motion"
        motion.update({ plane("a", 139, 35, 3000, 100, 0, 1000), plane("b", 139, 35, 3000, 100, 0, 1000) }, 0, 1000)
        motion.update({ plane("b", 139, 35.01, 3000, 100, 0, 1010) }, 10, 1010)
        assert(motion.tracks.a == nil and motion.tracks.b ~= nil)
    end)
end)

describe("aircraft models", function()
    it("keep a size to see out to the horizon", function()
        local added, removed = {}, 0
        ttymap.map.add_model = function(spec)
            local m = { spec = spec }
            function m:set(p) self.pose = p end
            m.remove = function() removed = removed + 1 end
            added[#added + 1] = m
            return m
        end
        local models = require "plugin.aircraft.models"
        local view = models.view({ lon = 139.78, lat = 35.55, alt = 500, fov = 60 }, 200)
        -- 300 m off, an airliner is forty dots across: the whole shape.
        local kind, scale = models.place(view, 139.78, 35.5527, 600)
        assert(kind == "shape" and scale == 1, kind)
        -- 100 km off it draws its strokes, big enough to see.
        local far_kind, far_scale = models.place(view, 139.78, 36.45, 10000)
        assert(far_kind == "far", far_kind)
        local dots = 39 * far_scale * 2 * (200 / (2 * math.tan(math.rad(30)))) / 100000
        assert(dots >= models.MIN_DOTS and dots < models.MIN_DOTS * 1.2, dots)
        -- 500 km off, at 3 km, it is under the horizon.
        assert(models.place(view, 139.78, 40.05, 3000) == nil)

        local pose = { lon = 139.78, lat = 35.5527, alt = 600, heading = 90, pitch = 0 }
        models.show("a", pose, "shape", 1, "aircraft")
        models.show("a", pose, "shape", 1, "aircraft")
        assert(#added == 1 and added[1].pose.heading == 90 and added[1].spec.faces)
        models.show("a", pose, "far", 2, "aircraft")
        assert(#added == 2 and removed == 1 and not added[2].spec.faces)
        models.sweep()
        models.sweep()
        assert(removed == 2, "gone once not shown")
    end)
end)

describe("aircraft", function()
    local function interval(opts)
        require("plugin.aircraft").setup(opts)
        return require("plugin.aircraft.opensky").interval_secs()
    end

    it("takes its refresh time in interval_secs", function() assert(interval { interval_secs = 8 } == 8) end)

    it("refreshes every 12 s without credentials", function() assert(interval {} == 12) end)

    it("names the right option for a wrong one", function()
        local ok, err = pcall(interval, { interval_sec = 8 })
        local msg = tostring(err)
        assert(not ok and msg:find("unknown option interval_sec;", 1, true) and msg:find("interval_secs", 1, true), msg)
    end)

    it("shows its hidden window first and closes it next", function()
        require("plugin.aircraft").setup {}
        t.http("opensky-network.org", '{"time":0,"states":[]}')
        local function open() return t.screen():find("fetching OpenSky", 1, true) ~= nil end
        t.keys(":", "Toggle aircraft", "Enter")
        assert(open(), "opened")
        t.keys("\\")
        assert(not open(), "hidden")
        t.keys(":", "Toggle aircraft", "Enter")
        assert(open(), "shown, not closed")
        t.keys(":", "Toggle aircraft", "Enter")
        assert(not open(), "closed")
        t.keys("\\")
        assert(not open(), "closed, not hidden")
    end)

    it("toggles on the key ttymap.keymap.set binds to aircraft", function()
        ttymap.keymap.set("aircraft", "F")
        require("plugin.aircraft").setup {}
        t.http("opensky-network.org", '{"time":0,"states":[]}')
        local function open() return t.screen():find("fetching OpenSky", 1, true) ~= nil end
        t.keys("F")
        assert(open(), "opened")
        t.keys(":", "Toggle aircraft", "Enter")
        assert(not open(), "closed")
    end)
end)
