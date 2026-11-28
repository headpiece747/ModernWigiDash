# Release v0.9.8

Status: published
Owner: User

## Target

Patch release `v0.9.8` for the Unicode logging crash fix. The App csproj stays at `0.0.0`; `scripts/build-release.ps1 -Version 0.9.8` owns the release stamp.

## Scope

- `FileLog` and `CrashLog` use one replacement-mode, BOM-less UTF-8 encoding.
- Malformed UTF-16 from truncated window titles becomes U+FFFD instead of terminating the app.
- Regression coverage includes high/low surrogates, writer reopen, line-cap splitting, valid Unicode, both logs' BOM format, and the fatal logging sequence.
- CI uses the same source and approved telemetry versions, then independently builds, smoke-verifies, and publishes its artifacts.
- `scripts/inject-malformed-window-title.ps1` provides the repeatable physical-device fixture.
- EGM review, read-only code review, full gate, and two physical WigiDash passes are recorded under `docs/designs/filelog-unicode-crash/`.

## Approved dependency versions

- LibreHardwareService: `0.3.4`
- PresentMon: `2.6.0`

This logging-only patch does not upgrade telemetry components. Local and CI release builds must pass `-LhsVersion 0.3.4 -PresentMonVersion 2.6.0`.

Any vulnerable NuGet package blocks release until fixed or explicitly accepted by User in this record. The current scan reports no vulnerable packages.

## Already verified

- Full gate on 2026-11-27 at 22:15:16Z: build 0 warnings/0 errors, 3,107 tests passed/0 failed, format clean.
- Physical WigiDash: two fresh-state passes, direct `U+D835` title injection, U+FFFD logging, continued USB frames, no crash log.
- Code review: no production findings; crash-log BOM test added and verified.
- `ps-hygiene.ps1`: 18 scripts pure ASCII, analyzer clean, 33/33 Pester tests passed.
- Six-document ref-check: clean with the exact invocation below.
- Transitive NuGet vulnerability scan: all six projects report no vulnerable packages.

## Exact ref-check invocation

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -Command "& .\scripts\ref-check.ps1 -Files @('CONTEXT.md','.opencode/AGENTS.md','.opencode/rules/dotnet-rules.md','docs/agents/domain.md','docs/agents/issue-tracker.md','docs/designs/filelog-unicode-crash/release-v0.9.8.md')"
```

## Local pre-flight evidence

- Workflow telemetry pins and mandatory hygiene preflight are in place.
- `scripts/inject-malformed-window-title.ps1` runs successfully and verifies 63 retained code units ending in `U+D835`.
- Local hygiene: 18 scripts pure ASCII, analyzer clean, 33/33 Pester tests passed.
- Six-document ref-check: clean.
- NuGet audit: no vulnerable packages in any of the six projects.
- Telemetry pins: LibreHardwareService `0.3.4`, PresentMon `2.6.0`.
- Full preflight bundle: 343,321,843 bytes; app-only preflight bundle: 114,599,668 bytes; ratio 3.00x.
- Full preflight SHA-256: `FFE333710A71BA5F7B323FF051F2EA7528D8D1DDA24CC41C752D662569976A84`.
- App-only preflight SHA-256: `98AA9CE129A4A8E1AA1526C8965F8412919097F136F7C61EC0C35D9741FDF63C`.
- Both extracted executables: 120,966,485 bytes, `FileVersion=0.9.8`, `ProductVersion=0.9.8`.
- Built-in full and app-only sandbox extraction smoke: passed.
- Packaged-exe hardware smoke at 2026-11-28 01:52 UTC: app reported `0.9.8`, connected over WinUSB, wrote the malformed title as U+FFFD (`EF BF BD`), sent three frames after injection, stayed responsive, and created no crash log.
- Original display/crash logs and rotated logs were restored afterward; per-run profile/theme state was removed and `WigiDashService` returned to Running/Automatic.
- The local `ModernWigiDash-v0.9.8*.zip` files are preflight evidence only. CI independently rebuilds and publishes its own artifacts.

## Ordered pre-release work

1. [x] Retained and verified the workflow edits: telemetry pins plus a CI preflight that installs/requires PSScriptAnalyzer and Pester 5 and rejects skipped hygiene output.
2. [x] Inventoried `ModernWigiDash-v0.9.8*.zip` before the first build. No prior v0.9.8 zip existed; the current files are this run's outputs.
3. [x] Required PSScriptAnalyzer and Pester 5 in Windows PowerShell and ran `scripts/ps-hygiene.ps1` without `-SkipPester`: ASCII-clean, analyzer clean, 33/33 Pester tests passed.
4. [x] Built local preflight artifacts with the approved telemetry pins. Both zips, the 3.00x size guard, exact `FileVersion=0.9.8` and `ProductVersion=0.9.8`, and both sandbox extraction smokes passed.
5. [x] Ran the packaged-exe hardware smoke:
   - Created timestamped temp backup and evidence directories.
   - Moved `display_device.log`, `display_device.log.1`, `crash.log`, and `crash.log.1` into backup when present.
   - Stopped `WigiDashService`, cleared per-run profile/theme/update state, extracted the full bundle, and launched the packaged exe elevated from default state.
   - Ran `scripts/inject-malformed-window-title.ps1 -DurationSeconds 15` through the no-UAC runner. The helper verified 63 retained code units ending in `U+D835`.
   - Observed U+FFFD (`EF BF BD`) in the new display log, three post-injection frame sends, a responsive app, and no new crash log.
   - Copied test logs to evidence, restored all original logs, restarted the service, and removed per-run state in `finally`.
6. [x] Recorded local preflight evidence above using the wildcard artifact name `ModernWigiDash-v0.9.8*.zip`. Local zips are preflight evidence only; CI rebuilds and publishes its own artifacts.
7. [x] Re-ran the exact six-document ref-check while the new zips existed: clean, six docs checked, no stale references.
8. [x] Deleted only the two v0.9.8 zip paths created by this run. All older artifacts remain untouched.
9. [x] Ran `scripts/run-gates.ps1 -Label "v0.9.8 release-ready"` at 2026-11-28 02:00:25Z: build 0 warnings/0 errors, 3,107 tests passed/0 failed, format clean.
10. [x] Verified `core.hooksPath=scripts/hooks`, staged only the manifest, and committed `453058c` while the gate was fresh. Lone-CR and user-data guards passed.
11. [x] User approved publication. Created annotated tag `v0.9.8` at `453058c` and pushed `master` plus the tag. The Release workflow completed successfully.

## Staging manifest

- `ModernWigiDash.Sdk/FileLog.cs`
- `ModernWigiDash.App/CrashLog.cs`
- `ModernWigiDash.Sdk/InternalsVisibleTo.cs`
- `ModernWigiDash.Tests/FileLogTests.cs`
- `ModernWigiDash.Tests/CrashLogTests.cs`
- `ModernWigiDash.Tests/TeardownPlanTests.cs`
- `scripts/inject-malformed-window-title.ps1`
- `scripts/build-release.ps1`
- `.github/workflows/release.yml`
- `.audit/gates.tsv`
- `docs/designs/filelog-unicode-crash/`

No other path is staged.

## Publication evidence

- Annotated tag `v0.9.8` points to `453058ce07c6da3bbb26378bff49d79ea8349da7`.
- Release: https://github.com/headpiece747/ModernWigiDash/releases/tag/v0.9.8
- Workflow run: `46100719656`, https://github.com/headpiece747/ModernWigiDash/actions/runs/46100719656
- Workflow window: 2026-11-28 03:00:04Z to 03:07:51Z; conclusion `success`.
- CI used LibreHardwareService `0.3.4` and PresentMon `2.6.0` through the explicit workflow pins.
- CI artifact shape: full 327.3 MB, app-only 109.2 MB, ratio 3.00x.
- CI sandbox result: `Release package sandbox smoke verification PASSED.`
- Published full asset: ModernWigiDash-v0.9.8-win-x64.zip, 343,193,504 bytes; workflow read-back verification passed.
- Published app-only asset: ModernWigiDash-v0.9.8-app-only.zip, 114,471,329 bytes; workflow read-back verification passed.
- Release-note credit step passed. CI rebuilt independently, so published sizes differ from the local preflight sizes recorded above.

## Post-publication phase

After an approved tag push or manual dispatch completes:

1. [x] Recorded the workflow run ID, telemetry pins, artifact sizes, sandbox result, and published-asset verification above.
2. [x] Re-ran the six-document ref-check and `scripts/run-gates.ps1 -Label "v0.9.8 release record"` at `453058c`: ref-check clean, build 0 warnings/0 errors, 3,107 tests passed/0 failed, format clean.
3. [x] Created and pushed this documentation-only commit for the release record and gate trail.

The release is published; this documentation commit closes the record.

## Release ownership

`.github/workflows/release.yml` owns the GitHub release on a `v*` tag push. No release is created, edited, or deleted by hand.

## Non-goals

- No csproj version bump.
- No telemetry upgrade in this patch.
- No updater-cycle or pixel-level rendering QA for this logging-only patch.
- No tag, push, or publication without explicit User approval.

## Rollback

Before publication, revert the release commit or leave the tree uncommitted. After publication, ship a forward patch release; do not move or delete the published tag/release.
