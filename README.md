# Good Night

<img src="docs/icon.png" width="96" height="96" alt="Good Night icon">

Good Night warms your Mac's screen around sunset and lets you dim it for the night. It is small and free.

[Website](https://paretocybernetics.com/projects/goodnight/) · [Download](https://github.com/michael-berardi/goodnight/releases/latest) · [Guide](docs/guide.md) · [Changelog](CHANGELOG.md)

<p align="center">
  <img src="docs/images/screenshot.png" alt="The Good Night window, with warmth, brightness and Follow the Sun" width="420">
</p>

A bright, bluish screen is unpleasant late in the evening. Good Night changes it slowly, over an hour, so you hardly notice, and brings your normal colors back around sunrise. It works out sunset from your time zone, so it never asks where you are, and it never goes online. The download is under 2 MB.

## Install

You need macOS 13 or newer on Apple silicon. Download the disk image from the [latest release](https://github.com/michael-berardi/goodnight/releases/latest), open it and drag Good Night to Applications. The app is signed and checked by Apple.

## First use

Open Good Night and press **Apply**. **Follow the Sun** is already on, so the screen warms up by itself each evening. If you prefer one fixed color, turn it off, choose **Candle** and move the brightness slider until it looks right.

## What it does

- **Warmth.** Pick one of six settings, from daylight to a deep amber.
- **Brightness.** Dim the screen down to 20%.
- **Follow the Sun.** The change happens by itself every day, or at times you set.
- **Preview.** A timeline shows how the screen will look at any hour before you apply it.
- **Reset.** One button gives your display its normal colors back.

Some displays may ignore color changes from any app.

## Privacy

- No account, no telemetry and no network requests at all.
- The app can read, change and reset your display colors. It cannot open your files or your clipboard.
- It does not check for new versions. Look at the [releases page](https://github.com/michael-berardi/goodnight/releases) now and then.
- [PRIVACY.md](PRIVACY.md) has the details.

## Build from source

You need [Clack](https://github.com/michael-berardi/clack) 0.5.3, [Bezel](https://github.com/michael-berardi/bezel) 0.4.6 and Apple's Command Line Tools. Install Bezel with `make install`, so that its build files are in place.

```sh
git clone https://github.com/michael-berardi/goodnight.git
cd goodnight
bezel build --release -o GoodNight bezel
./GoodNight
```

The [guide](docs/guide.md) explains how the app works and how to test it without changing your screen. See also [Contributing](CONTRIBUTING.md).

## License

[MIT](LICENSE). Good Night is part of [Pareto Cybernetics](https://paretocybernetics.com/projects/goodnight/).
