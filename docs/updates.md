<!-- update-contract: v1 -->
# Updates

Good Night 0.6 and newer makes no network requests, so it does not tell you about new versions. Look at the
[Releases](https://github.com/michael-berardi/goodnight/releases) page, or choose **Watch → Custom → Releases** on GitHub
to get a message. To update, download the disk image, quit Good Night and replace the app in Applications. Your settings
stay.

## From 0.5.4 or older

0.6 is a new app and only for Macs with Apple silicon. The Windows app, the menu bar item, the global shortcuts and the
in-app updater are not part of it. For that reason 0.5 does not offer 0.6 as an update: its daily check reads
`appcast.xml` (macOS) or `latest.json` (Windows) from the newest release, and both name 0.5.4, the last version of that
line. How its updater works is described in the
[0.5.4 documentation](https://github.com/michael-berardi/goodnight/blob/v0.5.4/docs/updates.md).

To move to 0.6 on a Mac, turn off **Start at login** in the old app, quit it, and replace it with the new one. Settings are
not carried over.
