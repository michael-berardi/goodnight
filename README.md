<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="Good Night icon">
</p>

<h1 align="center">Good Night</h1>

<p align="center">
  Warm your screen after sunset and dim it for the night.<br>
  A tiny, free app for macOS.
</p>

<p align="center">
  <a href="https://github.com/michael-berardi/goodnight/releases/latest"><img src="https://img.shields.io/github/v/release/michael-berardi/goodnight?style=flat-square&label=release" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green?style=flat-square" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/platform-macOS%2013%2B-555?style=flat-square" alt="macOS 13 or later">
  <a href="https://github.com/michael-berardi/clack"><img src="https://img.shields.io/badge/built%20with-Clack%200.4.0-111111?style=flat-square" alt="Clack 0.4.0"></a>
  <a href="https://github.com/michael-berardi/bezel"><img src="https://img.shields.io/badge/built%20with-Bezel%200.4.0-111111?style=flat-square" alt="Bezel 0.4.0"></a>
</p>

<p align="center">
  <a href="https://github.com/michael-berardi/goodnight/releases/latest">Download</a> ·
  <a href="#controls">Controls</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#privacy">Privacy</a> ·
  <a href="#build-from-source">Build from source</a> ·
  <a href="#why-clack-and-bezel">Why Clack and Bezel</a>
</p>

## Install

**macOS 13 or later, Apple silicon:** download `Good-Night-<version>-macos-arm64.dmg` from the [latest release](https://github.com/michael-berardi/goodnight/releases/latest), open it, and drag Good Night to Applications.

The release also carries `SHA256SUMS`; check the download with `shasum -a 256 -c SHA256SUMS`. The app is Developer ID signed but not notarized, so macOS asks you to approve the first launch under **System Settings › Privacy & Security**.

Open Good Night, choose **Candle**, then adjust brightness. Turn on **Follow the Sun** to schedule warmth automatically.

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

If Good Night earns a permanent spot on your Mac, starring the repo helps other night owls find it. Rough edges → [open an issue](https://github.com/michael-berardi/goodnight/issues).

## Privacy

- No account, no telemetry, no usage data, and no network requests at all.
- The app is granted three capabilities, all for the display tables: read their status, apply, and reset. It has no file, clipboard or network access.
- Settings are kept in the app's local web storage on this device.
- New versions come from the [Releases](https://github.com/michael-berardi/goodnight/releases) page; the app does not check for them.
- Details: [PRIVACY.md](PRIVACY.md).

## Build from source

Needs [Clack 0.4.0](https://github.com/michael-berardi/clack), [Bezel 0.4.0](https://github.com/michael-berardi/bezel) and the Xcode Command Line Tools. Installing Bezel with `make install` puts its SDK in place; otherwise set `BEZEL_HOME` to a Bezel checkout.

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

## Why Clack and Bezel

Good Night is a window with two sliders and a schedule, so it should cost about that much. [Bezel](https://github.com/michael-berardi/bezel) builds desktop apps on the system WebView with [Clack](https://github.com/michael-berardi/clack), a small systems language that compiles straight to a native binary. Measured with Clack 0.4.0 and Bezel 0.4.0 on an Apple silicon Mac (single runs, so treat them as indicative):

- **One small executable.** The release build is 317 KiB with the page embedded, and the download is a 1.6 MB disk image. There is no bundled browser engine.
- **Fast builds.** `bezel build --release` takes about 1.6 s, and the build leaves no `target/` directory in the checkout.
- **Capabilities are declared, not assumed.** `bezel.toml` grants three display commands and nothing else; anything not listed is refused.
- **A safe twin for testing.** `bezel mirror` and `--mirror` let you, or an agent, render and screenshot the real app while it is unable to change a display.
- **Contracts beside the code.** The engine in `core/` states its ranges on the functions that compute them. `clack verify core` reports `15 proved, 29 runtime checked, 15 unproved`: what the compiler cannot prove keeps its runtime check.

## License

MIT. See [LICENSE](LICENSE).

---

**Works well with** [Bezel](https://github.com/michael-berardi/bezel) (the desktop framework behind Good Night) · [UltraLink](https://github.com/michael-berardi/ultralink) (Mac menu bar Starlink monitor) · [Skribi](https://github.com/michael-berardi/skribi) (calm Markdown reader) · [All projects →](https://github.com/michael-berardi)

Part of [Pareto Cybernetics](https://paretocybernetics.com/projects/goodnight/): free, private, open-source software.
