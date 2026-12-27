# ttymap-aircraft

Live aircraft for [ttymap](https://github.com/Kohei-Wada/ttymap), from the
[OpenSky Network](https://opensky-network.org) ADS-B feed, around the
map's center.

Open the palette with `:` and run **Toggle aircraft**. Each aircraft is a
marker with its callsign, in its own color (`aircraft` in ttymap's
[colors](https://github.com/Kohei-Wada/ttymap/blob/main/docs/configuration.md#colors)).
A window lists them with altitude, speed and climb; `C-n` / `C-p`
select and the map follows, Enter centers it. Run it again to stop.

It has no key of its own. To toggle it with one, bind a key to its id,
`aircraft`, in your `init.lua`:

```lua
ttymap.keymap.set("aircraft", "p")
```

![Aircraft over Tokyo Bay, with the list](assets/aircraft.png)

In the 3D view each one in the air is a model airliner at its altitude,
heading and climb, with its callsign beside it; one far off draws in five
strokes, about five cells across. They are drawn out to the horizon, about
as far as the box asked for (`bbox_half_deg`). Aircraft on the ground
keep their marker, out to the near ground.

Between the feed's updates each aircraft flies on at its speed, heading,
climb and turn. An update that finds it elsewhere moves it there over
three seconds. One whose position the feed has not had for a minute stays
where it was last seen.

## Install

ttymap fetches this plugin by default, at the tag it names, so there is
nothing to do; ttymap 0.17.0 and earlier bring their own copy. It needs
ttymap 0.13.0 or later (`ttymap-version`).

To turn it off, declare it disabled in your `init.lua`:

```lua
require("ttymap.pack").setup({
    { "ttymap/ttymap-aircraft", enabled = false },
})
```

## Options

OpenSky lets anonymous users spend 400 credits a day; a query around the
map costs one to four. An API client, made at
<https://opensky-network.org> under Account → API clients, gets 4000.
Give it to the plugin as options:

```lua
require("ttymap.pack").setup({
    {
        "ttymap/ttymap-aircraft",
        opts = { client_id = "your-client-id", client_secret = "your-client-secret" },
    },
})
```

| Option | Default | Meaning |
| --- | --- | --- |
| `client_id`, `client_secret` | `false` | OpenSky API client; false: anonymous |
| `max_count` | `false` | Show only this many aircraft, those nearest the map's center; false: all |
| `interval_secs` | `false` | Seconds between refreshes; false: 5 with credentials, 12 without |
| `bbox_half_deg` | `5` | Half the side of the box queried around the map's center, in degrees. A bigger box shows more aircraft and costs more credits (up to 25 square degrees 1, 100 2, 400 3, else 4) |

Before ttymap fetched it from here, these were `opts = { aircraft = { ... } }`
of `"Kohei-Wada/ttymap"`; that form is now an error that names this repository.

## Tests

`ttymap test` (ttymap v0.16.0 or later) runs `test/aircraft_spec.lua`: the motion between fixes, the models' sizes, the options and the window.

## License

Dual-licensed under either of

- Apache License, Version 2.0 ([LICENSE-APACHE](LICENSE-APACHE) or <http://www.apache.org/licenses/LICENSE-2.0>)
- MIT license ([LICENSE-MIT](LICENSE-MIT) or <https://opensource.org/licenses/MIT>)

at your option.
