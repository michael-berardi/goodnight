# Privacy

Good Night collects nothing. It has no account, no telemetry, no analytics, no crash reporting and no ads, and it makes
no network requests at all.

## What it can touch

The app is granted three things, all for the display colour tables: read their status, apply settings, and reset them.
It has no access to files, the clipboard or the network. Solar times come from your time zone's reference city, never
from your location.

## What is stored

Your settings (warmth, brightness, Follow the Sun and your own sunrise and sunset times) are kept in the app's local web
storage, in the folder macOS gives its web view:

- `~/Library/WebKit/com.paretocybernetics.goodnight`
- `~/Library/Caches/com.paretocybernetics.goodnight`

To delete everything, press **Reset**, quit Good Night, drag it to the Trash and delete these two folders.

## New versions

The app does not look for them. They are on the [Releases](https://github.com/michael-berardi/goodnight/releases) page.

## Version 0.5.4 and older

Those were different apps, with a daily update check and other files on disk. Their privacy page is
[here](https://github.com/michael-berardi/goodnight/blob/v0.5.4/PRIVACY.md). Every release still carries the two files
they ask for, `appcast.xml` and `latest.json`, which name 0.5.4 as the last version of that line.
