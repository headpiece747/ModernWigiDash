# File log survives malformed UTF-16

Status: approved
Owner: User

## Problem

On 2026-11-27, ModernWigiDash v0.9.7 closed 3 minutes 29 seconds after launch when a diagnostic line contained malformed UTF-16. The log timestamps are UTC. The supplied `display_device.log` starts at 20:41:59, records successful USB frame delivery through 20:45:22, and stops without an exit marker. The supplied `crash.log` records `EncoderFallbackException: Unable to translate Unicode character \\uD835` at 20:45:28, twice because both the dispatcher and AppDomain handlers observe the fatal exception.

Incident attachments: `display_device.log`, `display_device.log.1`, and `crash.log`, supplied with the user report. They are not committed because they can contain user data. Sanitized evidence: `20:41:59 Application starting ... app=0.9.7`; `20:45:22 Frame #2160 sent`; `20:45:28 EncoderFallbackException ... \\uD835` twice.

`FileLog.OpenWriter` uses the parameterless `StreamWriter(Stream)` constructor. .NET 10 documents that this constructor uses strict UTF-8 and throws on invalid input. A regression test that sends an unpaired `\uD835` through `FileLog.Write` and `FileLog.Flush` fails at `FileLog.cs:141` with the same exception type and code unit.

The malformed title is produced in this app. `TrackedTargetResolver.GetForegroundWindowTitle` allocates a 64-code-unit `StringBuilder`, so `GetWindowTextW` returns at most 63 UTF-16 code units. If a title's 64th code unit is the low half of a surrogate pair, the retained 63rd code unit is an unpaired high surrogate. The supplied log contains 314 titles at exactly 63 code units. Logging is a best-effort boundary, so this malformed text must not terminate the process.

Reference: https://learn.microsoft.com/en-us/dotnet/api/system.io.streamwriter?view=net-10.0

## Goal

Every display-log and crash-log write tolerates malformed UTF-16. Invalid code units become U+FFFD, valid Unicode stays unchanged, and later log lines continue to reach disk.

## Non-goals

- Do not change foreground-window discovery or filter Discord titles.
- Do not change USB, frame delivery, update, telemetry, or crash-handler policy.
- Do not add a new logging abstraction or change the log file format.

## Constraints

- `ModernWigiDash.Sdk/FileLog.cs` owns the shared display-log writer and its existing lock, rotation, buffering, and I/O failure behavior.
- `ModernWigiDash.Sdk/LogLine.cs` owns flattening, redaction, and the 2,000 UTF-16 code-unit bound (`LogLine.MaxLineLength`). Its bound can split a surrogate pair, so the disk boundary must tolerate invalid UTF-16 regardless of where it originated.
- `ModernWigiDash.App/App.xaml.cs` treats non-cancellation dispatcher exceptions as fatal. A logger exception can therefore close the app.
- `ModernWigiDash.Sdk/InternalsVisibleTo.cs` already grants the App assembly access to Sdk internals, so the encoding contract can be shared without a public API.
- Tests use MSTest and the existing per-test `FileLog.LogPath` isolation in `ModernWigiDash.Tests/FileLogTests.cs`.

## Considered options

| Option | Why it was rejected |
|---|---|
| Do nothing | The supplied crash log and red regression test show a repeatable process-ending failure. |
| Catch `EncoderFallbackException` in `FileLog` | Prevents the immediate throw but leaves the `StreamWriter` encoder in a failed state. Microsoft's StreamWriter guidance says later writes and flushes can keep throwing. It also drops the diagnostic line. |
| Catch `EncoderFallbackException` in `CrashLog.Append` | Suppresses only the current append, drops the malformed line, and throws again on the next malformed message. It does not make the crash logger tolerant of external text. |
| Repair malformed UTF-16 before it reaches the writer | Can repair values from one caller, but does not protect the disk boundary from malformed text introduced by stamps or future callers that bypass that repair. It also needs surrogate-pair-aware truncation logic. |
| Use replacement-mode, BOM-less UTF-8 at both log disk boundaries | Production changes are limited to `FileLog` writer construction and byte accounting plus the encoding argument to `CrashLog.Append`. No new abstraction or caller API is added. Valid Unicode and both BOM-less UTF-8 file formats stay unchanged. |

## Design

The Sdk owns one internal replacement-mode, BOM-less UTF-8 encoding. `FileLog` uses it at the display-log disk boundary and for byte accounting. Every display writer, including a reopen after rotation, a path change, or I/O recovery, uses that encoding. `CrashLog.Append` is the sole crash-log write path; it passes the same encoding to its separate `File.AppendAllText` call. No public API or caller contract changes.

A malformed code unit stays in the line until the disk boundary. Replacement fallback emits U+FFFD instead of throwing. The display writer's lock, rotation checks, flush cadence, and I/O exception handling stay as they are.

`WriteFatalLine` routes through `FileLog`. The crash-log writer now has the same malformed-text guarantee, so an exception message with an unpaired surrogate cannot kill the unhandled-exception handler while it is being recorded.

## Failure modes

- **Unpaired high or low surrogate, writable file:** replaced with U+FFFD; the line and later lines land.
- **Valid surrogate pair:** encoded as the original Unicode scalar value.
- **Surrogate pair split by the 2,000-code-unit line cap:** the unmatched half becomes U+FFFD; no exception escapes.
- **Display-log I/O failure:** existing `IOException` and `UnauthorizedAccessException` handling still resets the writer. A failed write is best-effort, not a durability guarantee.
- **Display-log concurrency:** the existing `Gate` lock still serializes `FileLog` writer access. `CrashLog.Append` keeps its existing per-call file behavior; this fix does not add cross-log synchronization.
- **Crash-log I/O failure:** existing best-effort handling still absorbs `IOException` and `UnauthorizedAccessException`.
- **Fatal exception handling:** `CrashLog.Append` preserves `InvalidOperationException` and the sanitized message `bad U+FFFD`. The production handler sequence (`CrashLog.Append` then `WriteFatalLine`) survives a malformed crash message. `WriteFatalLine` writes the type-only marker `=== FATAL unhandled === InvalidOperationException` and flushes the display log.

## Verification

Observed before fix on 2026-11-27 at `4a8b5c9`: items 1, 2, 4, 6, and 7 failed with `EncoderFallbackException`; items 3 and 5 passed.

Post-fix results on 2026-11-27: the focused logging/teardown suites passed 40 of 40 tests. The full gate at 22:15:16Z passed with 0 build warnings, 0 build errors, 3,107 tests passed, 0 failed, and format clean. Physical WigiDash validation passed twice, including direct malformed `U+D835` title injection, U+FFFD logging, continued USB frames, and no crash log. The final diff was reviewed; `.audit/gates.tsv` contains the expected trail rows.

1. `Write_UnpairedSurrogate_DoesNotThrowAndLoggingRecovers` passed for high and low surrogates on an already-open writer. It builds the exact synthetic 63-code-unit title that the resolver's buffer can produce; it does not call the real user32 title query. It asserts one U+FFFD, intact neighboring text, and a later line.
2. `Write_UnpairedSurrogate_AfterWriterReopen_DoesNotThrow` passed after changing `FileLog.LogPath`, sending malformed UTF-16 through the new writer, and asserting replacement plus a later line.
3. `Write_ValidSurrogatePair_PreservesUnicode` passed with the valid pair unchanged on disk.
4. `Write_SurrogatePairSplitByLineCap_DoesNotThrow` passed with a valid pair across the 2,000 UTF-16 code-unit sanitizer boundary (`LogLine.MaxLineLength`), asserting U+FFFD and a later line.
5. `Write_UsesUtf8WithoutBom` passed with no UTF-8 BOM. Existing flush and rotation tests also passed, covering cadence and file movement.
6. `CrashLogTests.Append_UnpairedSurrogate_WritesReplacementAndDoesNotThrow` passed using the existing internal `CrashLog.LogPath` setter and per-test `TempPath()` helper, then deleted the file. Required assertions passed: `InvalidOperationException` and exact `bad U+FFFD` text. `CrashLogTests.Append_UsesUtf8WithoutBom` also passed its raw-byte no-BOM assertion.
7. `TeardownPlanTests.FatalLoggingPaths_MalformedExceptionMessage_DoNotThrowAndRecover` passed after redirecting both log paths into one temp directory. It calls the production sequence `CrashLog.Append` then `WriteFatalLine`, with an injected unflushed malformed `FileLog.Write` between those calls. Required assertions passed: `InvalidOperationException`, `bad U+FFFD` in crash.log, U+FFFD in display_device.log, `=== FATAL unhandled === InvalidOperationException`, and later entries in both logs.
8. Ran all `FileLogTests`, `LogLineTests`, `CrashLogTests`, and `TeardownPlanTests`: 40 passed.
9. Ran `scripts\run-gates.ps1`: build 0 warnings/0 errors, 3,107 tests passed/0 failed, format clean.
10. Reviewed the final diff. Source changes are limited to the encoding contract, its friend-assembly comment, and regression tests; `.audit/gates.tsv` has the expected gate rows.

## Open questions

None.

## Detailed Implementation Plan

### Phase 1 - Make the log writer replacement-safe

Already present in the working tree as red-first artifacts, not yet committed: `ModernWigiDash.Tests/FileLogTests.cs`, `ModernWigiDash.Tests/CrashLogTests.cs`, `ModernWigiDash.Tests/TeardownPlanTests.cs`, and the `ModernWigiDash.Sdk/InternalsVisibleTo.cs` comment update. Retain them.

Baseline observed on 2026-11-27: `git status --short` lists those four tracked files as modified and the design directory as untracked. `git diff HEAD --name-status` includes the four tracked files and does not include `ModernWigiDash.Sdk/FileLog.cs` or `ModernWigiDash.App/CrashLog.cs`.

Production files changed: `ModernWigiDash.Sdk/FileLog.cs`, `ModernWigiDash.App/CrashLog.cs`.

Signatures: no public API change. Add `internal static readonly UTF8Encoding LogEncoding = new(encoderShouldEmitUTF8Identifier: false, throwOnInvalidBytes: false);` to `FileLog`. The existing Sdk-to-App `InternalsVisibleTo` grant lets `CrashLog` reuse it.

Behaviour:

- Pass `LogEncoding` to the sole `StreamWriter` construction in `OpenWriter`. Rotation, path changes, and I/O recovery all reopen through this method.
- Keep the accounting formula `LogEncoding.GetByteCount(line) + 2`: it counts the encoded line plus the Windows CRLF written by `WriteLine`. The BOM-less encoding contributes no preamble.
- Pass `FileLog.LogEncoding` to `File.AppendAllText` in `CrashLog.Append`, preserving its BOM-less format.
- Do not re-add or duplicate the existing regression tests or friend-assembly comment.

Tests:

- Ran the existing malformed-surrogate regressions before the production edit and confirmed `EncoderFallbackException`.
- Changed only `ModernWigiDash.Sdk/FileLog.cs` and `ModernWigiDash.App/CrashLog.cs`, then confirmed all existing regression tests passed.
- Ran `FileLogTests`, `LogLineTests`, `CrashLogTests`, and `TeardownPlanTests`.

### Phase 2 - Full verification

Source files: none. The gate appends `.audit/gates.tsv` and writes build/test outputs; account for the trail row during final diff review.

Behaviour: run the full gate and inspect the diff.

Tests: all gate stages passed.

## Rollback

Revert only `ModernWigiDash.Sdk/FileLog.cs` and `ModernWigiDash.App/CrashLog.cs` to roll back the implementation. Keep the existing regression tests and `InternalsVisibleTo.cs` comment; they intentionally return to red on the old writers. To abandon the fix entirely, revert the full working-tree change, including those red-first artifacts. No persisted schema, public API, or user data changes.
