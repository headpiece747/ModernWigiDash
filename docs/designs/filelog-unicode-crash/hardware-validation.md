# Physical WigiDash validation

Date: 2026-11-27
Build: current Release output from `ModernWigiDash.App/bin/Release/net10.0-windows10.0.19041.0/ModernWigiDash.App.exe`
Device: WigiDash, `USB\VID_28DA&PID_EF01\395E384E3230`
Launch: elevated through the `WmdElevatedRunner` scheduled task, no UAC prompt
State: fresh default profile/theme for each run; vendor service stopped during each run

## Pass 1

- App started at 22:24:05 and logged `Hardware connection successful!` at 22:24:06.
- Frames streamed continuously over WinUSB.
- A foreground test window used a valid surrogate pair crossing the 63-code-unit title boundary. Windows retained `?`; the app stayed alive.
- A second test window called `SetWindowTextW` with 62 `x` code units followed by unpaired `U+D835`. `GetWindowTextW` returned 63 code units ending in `U+D835`.
- The app logged that title ending in U+FFFD. Raw log bytes at the boundary were `EF BF BD`.
- The app remained responsive, frames continued through at least frame #1020, and no `crash.log` was created.

## Pass 2

- Fresh launch at 22:27:00 after deleting per-run profile/theme state.
- The app logged `Hardware connection successful!` at 22:27:31 and streamed frames.
- The same direct malformed-title injection again produced a retained `U+D835` title and a U+FFFD log entry.
- The app remained responsive, frame #60 and later frames were sent, and no `crash.log` was created.

## Cleanup

- Test app stopped.
- Per-run `profile.json`, `app_theme.json`, and `updates` state removed.
- `WigiDashService` restored to Running / Automatic.
- No runner pending/result/done files left behind.

## Result

PASS twice on the physical device. The exact malformed-title path no longer terminates the app, and USB frame delivery continues. Updater behavior and pixel-level rendering QA were not part of this logging-only validation.
