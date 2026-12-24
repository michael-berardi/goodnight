# Contributing

Issues and focused pull requests are welcome.

## Checks

```sh
clack test core                   # the engine: warmth curve, schedule, settings
bezel mirror bezel --json         # builds the app and runs a hidden copy that cannot change a display
```

See [README.md](README.md#build-from-source) for the tools. Checks run locally; this repository has no GitHub Actions.

## Ground rules

- `core/` holds the engine with its tests. `bezel/web/index.html` is the window, `bezel/native_gamma.c` writes the display tables.
- Opening the app must change nothing, and **Reset** must hand the displays back to ColorSync.
- No account, no telemetry, and no network access beyond Bezel's update notice. The page has none.
- `docs/icon-1024.png` is the source of the app icon, `docs/mark.svg` the logo.
- Do not commit signing keys, notarization credentials or build output.

## Releases

A release carries the disk image, `SHA256SUMS`, and `appcast.xml` and `latest.json` from
[v0.5.4](https://github.com/michael-berardi/goodnight/releases/tag/v0.5.4), unchanged: installs of 0.5 and older ask the
newest release for them once a day.
