# Weather Desk for Omarchy (beta)

Animated weather, time of day and seasons drawn **over your existing wallpaper** on
[Omarchy](https://omarchy.org). Rain, snow, fog, thunder, a sun and moon that move with the real
sunrise and sunset, seasonal light, and a few rare events (blizzard, rainbow, meteor shower, full moon).

- **10 weather states** × **10 times of day** × **4 seasons**, plus 4 rare events.
- **Automatic** from current conditions at your location, your local clock and the calendar.
- **Manual** choice for each axis independently (weather, season, time of day, event) from the
  Omarchy menu; "Auto" returns any axis to automatic.
- Your wallpaper is never changed. Weather Desk is a separate transparent, click-through layer
  between the wallpaper and your windows; stop it and the desktop is exactly as before.

> Community beta for Omarchy 4.5 on Hyprland.

[Watch the 25-second trailer](https://github.com/Lyten02/omarchy-weather-desk/releases/download/v0.1.0-beta/weather-desk-trailer.mp4) · [See the three-scene gallery](https://github.com/Lyten02/omarchy-weather-desk/releases/download/v0.1.0-beta/weather-desk-gallery.png)

## How it works

The same layer (`qml/Desk.qml`) runs in one of two ways — use **one**, not both:

- **Omarchy plugin (native)**: `omarchy-shell` loads `qml/Service.qml` as a plugin service of kind
  `service` (see `manifest.json`). It lives inside the shell: enabling the plugin creates the layer,
  disabling or removing it destroys the layer. It uses no systemd unit or additional Quickshell process.
- **Standalone**: `weather-desk.service` (a systemd **user** service) runs one Quickshell (`qs`)
  process with `qml/shell.qml`.

Every 60 s the layer asks `weather-desk-state` for the current state:

| Axis | Automatic source |
|---|---|
| weather | [Open-Meteo](https://open-meteo.com) current conditions (WMO weather code) for your coordinates |
| time of day | today's sunrise/sunset for your coordinates (from Open-Meteo, else computed locally), in your system time zone |
| season | the month, meteorological seasons, flipped south of the equator |
| event | artistic interpretation of matching conditions (strong wind + snow, low sun + rain, clear dark sky during a major meteor shower, clear sky near full moon). Not a weather warning. |

The layer pauses its animation while the monitor's workspace has windows, while the screen is locked
or off, and fades out while Omarchy's wallpaper engine (OWE) plays a background intro. It is drawn on
every monitor.

## Requirements

- Omarchy 4.5 on Hyprland. See [Limitations](#limitations) for what has been tested.
- `qs` (Quickshell) and `python3` ≥ 3.9 — both are part of a stock Omarchy install.
- For the manual-choice menus: Omarchy's `omarchy-menu-select` (stock) or `fuzzel`.

No root access, packages or system files are needed.

## Install as an Omarchy plugin

```bash
omarchy plugin add https://github.com/Lyten02/omarchy-weather-desk --enable
```

Omarchy clones the repository to `~/.config/omarchy/plugins/io.github.lyten02.weather-desk/`,
validates it and loads the layer inside `omarchy-shell`. Without `--enable` the plugin lands disabled;
enable it later with `omarchy plugin enable io.github.lyten02.weather-desk`. This installation mode
does not install a systemd unit, command links or launcher entries.

If the standalone version is installed, turn it off first so two layers are not drawn on top of each
other: `systemctl --user disable --now weather-desk.service` (or `./uninstall.sh`). Your location
and manual choices are shared by both and kept.

Plugin mode differences:

- Manual choices: there are no launcher entries; run the bundled scripts directly, for example
  `~/.config/omarchy/plugins/io.github.lyten02.weather-desk/bin/weather-desk-menu weather`
  (`weather`, `season`, `phase`, `rare` or `auto`), or `.../bin/weather-desk-state set weather snow`.
  The layer picks up the choice within 60 s. You can bind the menu command to a key in Hyprland yourself.
- Environment variables (`WEATHER_DESK_TZ`, `WEATHER_DESK_LAT`, …) are those of `omarchy-shell`;
  prefer `location.conf` for the location.
- Update: `omarchy plugin update`. Turn off: `omarchy plugin disable io.github.lyten02.weather-desk`.
- Remove: `omarchy plugin remove io.github.lyten02.weather-desk`. This deletes the plugin folder;
  your settings in `~/.config/weather-desk/` and the cache in `~/.cache/weather-desk/` stay. Delete
  those two folders yourself if you want them gone.

## Install standalone (systemd user service)

```bash
git clone https://github.com/Lyten02/omarchy-weather-desk
cd omarchy-weather-desk
./install.sh
```

To set an explicit location, run `./install.sh --location LAT,LON` with your town's coordinates.

`install.sh` writes these paths (respecting `XDG_DATA_HOME` / `XDG_CONFIG_HOME`):

| Path | What |
|---|---|
| `~/.local/share/omarchy-weather-desk/` | program files (QML, scripts) |
| `~/.local/bin/weather-desk-state`, `~/.local/bin/weather-desk-menu` | symlinks to the scripts |
| `~/.config/systemd/user/weather-desk.service` | the user service (enabled and started) |
| `~/.local/share/applications/omarchy-weather-desk-*.desktop` | 5 launcher entries |
| `~/.config/weather-desk/location.conf` | only with `--location`, only if it does not exist |

If any of these paths already exists and was not created by Weather Desk (a file, a symlink, even a
broken one), the installer stops **before changing anything** and lists them.

Options: `--no-start` installs without enabling/starting the service.

### Update

```bash
git pull && ./install.sh
```

Re-running the installer replaces the program files and restarts the layer. Your location and manual
choices are kept.

### Uninstall

```bash
./uninstall.sh            # or: ~/.local/share/omarchy-weather-desk/uninstall.sh
./uninstall.sh --purge     # also remove the add-on's location, overrides and cache files
```

Only files Weather Desk created are removed; anything else found at those paths is reported and kept.

### Turn it off without uninstalling

```bash
systemctl --user disable --now weather-desk.service   # back: enable --now
```

## Location

Weather needs coordinates. They are looked up in this order; nothing is guessed from your IP address:

1. `WEATHER_DESK_LAT` / `WEATHER_DESK_LON` environment variables
2. `~/.config/weather-desk/location.conf` (`lat=…` and `lon=…`, see `examples/location.conf.example`)
3. Omarchy's own weather location, if it contains coordinates:
   `omarchy-weather-location --set "Berlin" 52.52,13.40`

Without a location Weather Desk makes **no network requests**: weather shows as "unknown" (a neutral
sky), the time of day follows a nominal 06:30–18:30 day and the season follows the month (northern
hemisphere). South of the equator without a location, set `WEATHER_DESK_HEMISPHERE=south`.

After changing the location: `systemctl --user restart weather-desk.service`.

The time zone is your system time zone (`timedatectl`, or Omarchy's time zone menu). Override with
`WEATHER_DESK_TZ` (an IANA name such as `America/Sao_Paulo`).

Environment variables for the layer go into a drop-in, which survives updates:
`systemctl --user edit weather-desk.service`, then `[Service]` and `Environment=WEATHER_DESK_TZ=…`.
The "Auto (now: …)" hint in the menus does not see such service-only variables; prefer
`location.conf` for the location.

## Manual choices

Open the Omarchy menu (**Super + Space**) and search for:

- **Wallpaper Weather** — clear, mostly clear, partly cloudy, overcast, fog, drizzle, rain, showers, snow, thunderstorm
- **Wallpaper Time of Day** — deep night, before dawn, dawn, sunrise, early morning, morning, midday, afternoon, sunset, evening twilight
- **Wallpaper Season** — winter, spring, summer, autumn
- **Wallpaper Event** — blizzard, rainbow, meteor shower, full moon, or "no event"
- **Wallpaper Weather: Auto** — reset all four to automatic

Each list starts with "Auto (now: …)", which shows what automatic mode would pick. Esc changes nothing.
Menus are in English, or Russian when your `LANG` starts with `ru`.

From a terminal:

```bash
weather-desk-state                       # current state as JSON
weather-desk-state set weather snow      # weather|season|phase|rare  VALUE|auto  (rare also: none)
weather-desk-state reset                 # everything automatic
weather-desk-state values phase          # allowed values
```

Choices are stored in `~/.config/weather-desk/override.json`.

## Privacy and data

- When a location is configured, `weather-desk-state` sends **your coordinates, rounded to 0.01°
  (about 1 km)**, to `https://api.open-meteo.com/v1/forecast` at most once every 20 minutes
  (`WEATHER_DESK_INTERVAL` seconds), including after failures. Open-Meteo also sees your IP address,
  as with any web request. Nothing else is sent; there is no telemetry.
- Use your town's coordinates, not your street address.
- The last response is cached in `~/.cache/weather-desk/state.json`. Data older than 6 hours is not
  shown; rare events need data younger than 1 hour.

## Weather data: Open-Meteo

Weather data by [Open-Meteo.com](https://open-meteo.com/), licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Open-Meteo's free API is for
**non-commercial use** under its [terms](https://open-meteo.com/en/terms); commercial use needs an
Open-Meteo API subscription. Weather Desk is not affiliated with Open-Meteo.

## Limitations

- Standalone mode runs in its own Quickshell process and uses its launcher entries for manual
  controls. Plugin mode runs inside `omarchy-shell`; manual choices from its bundled scripts apply on
  the next minute tick instead of immediately. Plugin mode was checked with `omarchy plugin validate`
  and an isolated Quickshell host that loads and unloads `qml/Service.qml` the way `omarchy-shell`
  does, not yet inside a real Omarchy 4.5 session.
- The original layer was used on two customized Omarchy desktops. For this beta, installation,
  updates and removal were exercised with temporary homes, and the layer was rendered with Quickshell
  in an isolated Sway session. Clean Omarchy 4.5 login, native menu interaction and multi-monitor
  behavior for the standalone package are still unverified.
- Effects are stylised and drawn on top of any wallpaper; a lower-centre area is kept free of stars
  (where wallpaper subjects usually sit). There is no per-wallpaper tuning.
- Rare events are artistic, not forecasts or warnings. The meteor-shower dates are the peaks of major
  annual showers and ignore visibility from your hemisphere.
- Sunrise/sunset come from Open-Meteo for today; without data they are computed (NOAA
  approximation). Polar day/night is clamped to a nominal day.
- A manual weather/time-of-day choice hides automatic rare events (they belong to the real sky); a
  manually chosen event is always shown.
- The animation costs some GPU time while the desktop is visible; it stops when windows cover it.

## Development

```bash
python3 tests/test_state.py     # state, seasons, time zones, overrides, menus (no network)
bash tests/test_install.sh      # install/update/uninstall in throwaway HOMEs (fake systemctl)
```

`qml/preview.qml` renders fixed states over a backdrop image for screenshots; it covers the whole
screen until you quit it (see the comment at its top):

```bash
WEATHER_DESK_PREVIEW='[{"weather":"snow","phase":"sunset","season":"winter"},{"weather":"rain","phase":"afternoon","season":"spring","rare":"rainbow"}]' qs -p qml/preview.qml
```

The live layer also accepts `WEATHER_DESK_FIXTURE='{"weather":…}'` to show one fixed state.

## License

The code in this repository is licensed under the [MIT License](LICENSE). The effects are drawn
procedurally in QML. The promo wallpaper and trailer are available as separate release media.
