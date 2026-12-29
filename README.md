# Good Night

Warmer, dimmer evenings on your Mac, timed to sunset without ever asking where you are.

**Your screen warms gradually over an hour at sunset and cools over 45 minutes at sunrise. Under 2 MB.**

[Website](https://paretocybernetics.com/projects/goodnight/) · [Guide](docs/guide.md) · [Releases](https://github.com/michael-berardi/goodnight/releases) · [Changelog](CHANGELOG.md)

<p align="center">
  <img src="docs/images/screenshot.png" alt="The Good Night window, with warmth, brightness and Follow the Sun" width="420">
</p>

## Why Good Night

- **No location permission.** Solar times come from your time zone's reference city.
- **A change you barely notice.** Colors warm over an hour around sunset and cool over 45 minutes around sunrise.
- **See it first.** A timeline shows the warmth at any time of day before you apply it.
- **One way back.** Reset hands your displays back to their normal color profile.
- **Display colors only.** Good Night can only read, adjust, and reset display color profiles — it cannot access your files or clipboard.

## Install

You need macOS 13 or newer on Apple silicon. Download the disk image from the [latest release](https://github.com/michael-berardi/goodnight/releases/latest), open it and drag Good Night to Applications. The app is signed and notarized by Apple.

## First use

Open Good Night and press **Apply**. Nothing changes until you do. **Follow the Sun** is already on, so your screen warms each evening. For one fixed color, turn it off, choose **Candle** and set the brightness slider.

## What you can do

- Pick one of six warmth presets, from daylight (6,500 K) to Midnight (1,900 K).
- Dim your displays down to 20%.
- Follow the sun automatically, or set your own sunrise and sunset times.
- Press ⌘1 to ⌘6 to switch presets while the app is focused.

The [guide](docs/guide.md) explains how the color tables work.

## Compatibility and limitations

Good Night 0.6 and later is for Apple silicon Macs; it has no Windows build, menu bar item or global shortcuts. Dimming is done in software. Whether a color change is honoured depends on your display and its driver.

## Privacy

- No account and no telemetry. The only network request is a daily-at-most version check, which you can turn off.
- The window has no access to files, the clipboard or the network.
- A new version appears as a link in the window. [Updates](docs/updates.md)
- [PRIVACY.md](PRIVACY.md) has the details.

## Build from source

You need [Clack](https://github.com/michael-berardi/clack) 0.10.11, [Bezel](https://github.com/michael-berardi/bezel) 0.7.12 and Apple's Command Line Tools. Install Bezel with `make install` first.

```sh
git clone https://github.com/michael-berardi/goodnight.git
cd goodnight
bezel build --release -o GoodNight bezel
./GoodNight
```

See [Contributing](CONTRIBUTING.md) and [Security](SECURITY.md).

## License

[MIT](LICENSE). Good Night is part of [Pareto Cybernetics](https://paretocybernetics.com/projects/goodnight/).
