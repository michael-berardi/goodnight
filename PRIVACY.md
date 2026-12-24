# Privacy

Good Night collects nothing. It has no account, no telemetry, no analytics, no crash reporting and no ads. Its only
network request is the [check for a new version](#new-versions).

## What it can touch

The app is granted three things, all for the display colour tables: read their status, apply settings, and reset them.
Its window has no access to files, the clipboard or the network. Solar times come from your time zone's reference city, never
from your location.

## What is stored

Your settings (warmth, brightness, Follow the Sun and your own sunrise and sunset times) are kept in the app's local web
storage, in the folder macOS gives its web view:

- `~/Library/WebKit/com.paretocybernetics.goodnight`
- `~/Library/Caches/com.paretocybernetics.goodnight`

To delete everything, press **Reset**, quit Good Night, drag it to the Trash and delete these two folders, and the two
named under [New versions](#new-versions).

## New versions

At most once a day, a moment after its window opens, Good Night asks GitHub for its latest release:

```text
https://api.github.com/repos/michael-berardi/goodnight/releases/latest
```

It is one anonymous request with the User-Agent `bezel-update-check` and no version, identifier or machine data; as with
any web request, GitHub sees your IP address. The window's page has no network access. Turn it off with **Check for
Updates Automatically** in the Good Night menu, or with `GOOD_NIGHT_NO_UPDATE_CHECK=1`.

Two small files, readable only by your account: `~/Library/Caches/good-night/update.json` (when it last asked, what it
found, what you skipped) and, while the check is off, `~/Library/Application Support/good-night/updates-off`.

## Version 0.5.4 and older

Those were different apps, with a daily update check and other files on disk. Their privacy page is
[here](https://github.com/michael-berardi/goodnight/blob/v0.5.4/PRIVACY.md). Every release still carries the two files
they ask for, `appcast.xml` and `latest.json`, which name 0.5.4 as the last version of that line.
