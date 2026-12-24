# Security Policy

## Scope

Good Night changes the display colour tables of the Mac it runs on. It has no account and no telemetry, and its window has no
network access; the only request is the daily [check for a new version](PRIVACY.md#new-versions). What can matter for security:

- `bezel/native_gamma.c`, the C code that reads and writes the display tables through CoreGraphics.
- The three commands the window may call: status, apply and reset. Bezel refuses every other one.
- The settings in the app's local web storage.

Security fixes are made for the newest release.

## Reporting a Vulnerability

Please report security issues privately through GitHub's
[security advisories](https://github.com/michael-berardi/goodnight/security/advisories/new)
rather than opening a public issue. Include the version, macOS version, and reproduction steps.
