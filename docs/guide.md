# Good Night guide

The details behind the [README](../README.md). New versions are covered in [Updates](updates.md).

## Controls

- **Warmth** ranges from 6,500 K to 1,900 K, with six presets: Day, Golden, Sunset, Candle, Night and Midnight. With the app focused, ⌘1 to ⌘6 select them.
- **Brightness** dims the displays in software, down to 20%.
- **Follow the Sun** blends between a day setting and a night setting. It warms over an hour around sunset and cools over 45 minutes around sunrise. Solar times come from your time zone's reference city, never from your location; unknown zones use an estimate from the UTC offset. You can also set your own sunrise and sunset times.
- A timeline previews the warmth for any time of day before you commit to it.
- Opening the app changes nothing. Press **Apply**, or change any setting, and every display follows your settings and the schedule from then on. **Reset** hands the displays back to ColorSync until you apply or edit a setting again.

## How it works

Good Night changes the displays' colour lookup tables rather than drawing an overlay. A small C plugin, `bezel/native_gamma.c`, writes the tables through CoreGraphics and restores the ColorSync profile on Reset. The window is one HTML page, `bezel/web/index.html`, shown in a native macOS WebView by [Bezel](https://github.com/michael-berardi/bezel).

The curve uses a blackbody white-point approximation normalized to daylight, so 6,500 K leaves the display unchanged. Whether a table change is honoured depends on the display and its driver.

Releases through 0.5.4 were separate macOS and Windows apps over a shared engine. From 0.6 Good Night is this single Bezel app for macOS: the Windows preview, the menu bar item, the global shortcuts and the in-app updater are not part of it.

## Build from source

Needs [Clack 0.10.12](https://github.com/michael-berardi/clack), [Bezel 0.7.13](https://github.com/michael-berardi/bezel) and the Xcode Command Line Tools. Installing Bezel with `make install` puts its SDK in place; otherwise set `BEZEL_HOME` to a Bezel checkout.

```sh
clack test core                              # the engine's 13 unit tests
bezel build --release -o GoodNight bezel     # the app, as one executable
./GoodNight
```

To look at the app without touching a display, use Bezel's built-in mirror. It runs a hidden copy in which every side effect is denied, including the three display commands:

```sh
bezel mirror bezel --json --screenshot /tmp/goodnight.png
./GoodNight --mirror --json --eval 'return document.title'
```

The report ends with `"denied_count":1,"effect_denied":true`: the page asked for the display status and the mirror refused.

## Layout

- `bezel/`: the app. `bezel.toml` declares the window and the three capabilities, `web/index.html` is the interface and schedule, `native_gamma.c` writes the display tables, and `tests/bezel_smoke.sh` is the end-to-end check.
- `core/`: the warmth curve, sunrise and sunset schedule, and settings rules as a Clack library (`core/src/lib.cl`), with its tests.
- `docs/`: icon and vector mark.
