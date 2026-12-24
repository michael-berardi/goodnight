<!-- update-contract: v1 -->
# Updates

When a newer release exists, Good Night shows one line at the bottom of its window:

- **Open release page** opens it on GitHub. Download the disk image, quit Good Night and replace the app in Applications.
  Your settings stay.
- **Later** hides the line for a day.
- **Skip** hides it until a newer release.

Nothing is downloaded or installed by itself. It asks at most once a day; [PRIVACY.md](../PRIVACY.md#new-versions) says
what is sent. Turn it off with **Check for Updates Automatically** in the Good Night menu, or with the environment variable
`GOOD_NIGHT_NO_UPDATE_CHECK=1`.

Versions 0.6.0 to 0.6.9 had no check: update those by hand once.

## From 0.5.4 or older

0.6 and newer is a new app and only for Macs with Apple silicon. The Windows app, the menu bar item, the global shortcuts and the
in-app updater are not part of it. For that reason 0.5 does not offer 0.6 as an update: its daily check reads
`appcast.xml` (macOS) or `latest.json` (Windows) from the newest release, and both name 0.5.4, the last version of that
line. How its updater works is described in the
[0.5.4 documentation](https://github.com/michael-berardi/goodnight/blob/v0.5.4/docs/updates.md).

To move to 0.6 on a Mac, turn off **Start at login** in the old app, quit it, and replace it with the new one. Settings are
not carried over.
