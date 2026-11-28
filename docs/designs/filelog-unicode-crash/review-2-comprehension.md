# Stage 2 review: comprehension

## Paraphrase

The draft attributes a ModernWigiDash 0.9.7 process exit to diagnostic logging rather than USB frame delivery. The display log records successful frame delivery and then stops, while the crash log contains an `EncoderFallbackException` for an unpaired UTF-16 surrogate. A direct `FileLog` test reproduces the failure. The app can create malformed text when foreground-window title retrieval truncates a surrogate pair at its retained 63-code-unit limit; `LogLine`'s 2,000-character cap can also split a pair.

The proposed fix is at the `FileLog` disk boundary. `FileLog` will use BOM-less UTF-8 with replacement fallback, converting malformed UTF-16 to U+FFFD instead of throwing. The same encoding will measure bytes. Malformed text remains unchanged until it reaches the writer. Caller APIs, locking, rotation, flushing, I/O-error recovery, and crash-handler policy stay unchanged.

Implementation is limited to `FileLog.cs` and `FileLogTests.cs`: add a shared encoding field, pass it to `StreamWriter` and `GetByteCount`, retain the regression test, run the focused suites and full gate, then inspect the diff. Rollback reverts those two files. The reason for the fix is that best-effort diagnostic logging must not terminate the app.

## Findings

### Major - writer recreation is not covered by the contract

Location: `design.md`, lines 44-46 and 78-79.

The document does not state whether every writer construction or recreation must use `LogEncoding`. An implementer could update only the initial writer and miss a reopen path after rotation or an I/O failure.

Fix: state that every `StreamWriter` construction in `FileLog`, including reset and reopen paths, uses `LogEncoding`. Identify the single construction site and name a test that exercises writer recovery.

### Major - fatal-logging path is undefined

Location: `design.md`, line 55.

The relationship between `FileLog` and `CrashLog.Append` / `WriteFatalLine` is undefined. A reader cannot tell whether the two-file change protects fatal logging or whether a separate writer remains strict.

Fix: state which path each method uses, the separate writer's encoding behavior, and the test that proves the original exception is recorded and a subsequent display-log flush succeeds.

### Major - promised edge cases lack named tests

Location: `design.md`, lines 59-62 and 82-85.

Only one malformed high-surrogate case has a specified regression test. Low-surrogate replacement, valid-pair preservation, line-cap splitting, BOM absence, exact replacement output, accounting equivalence, and fatal-path recovery lack identified tests.

Fix: list test names and assertions for each contract point, or explicitly identify existing tests that cover them.

### Minor - incident evidence has no provenance

Location: `design.md`, line 8.

The supplied logs have no paths, attachment identifiers, or sanitized excerpts. A new teammate cannot inspect the timing, duplicated exception, or 314-title evidence.

Fix: identify the attachments and include sanitized excerpts. Do not commit logs that may contain user data.

### Minor - no end-to-end malformed-title fixture

Location: `design.md`, line 12.

The truncation condition has no reproducible fixture or procedure for generating a title with a high surrogate at the retained boundary.

Fix: add concrete reproduction steps or a resolver-level fixture, or state that end-to-end reproduction is out of scope and link the incident evidence.

### Minor - byte-accounting formula is not defined

Location: `design.md`, lines 44 and 79.

The reader cannot tell whether line terminators or a BOM participate in the byte count.

Fix: state the exact string passed to `GetByteCount` and whether newline or BOM bytes are counted.

## Re-audit

The re-audit confirmed the revised design and added two major requests:

1. Document crash-log test isolation. Fixed: the design names `CrashLog.LogPath`, `TempPath()`, file cleanup, and the composed test's temp directory.
2. Prove the composed fatal path. Fixed: `TeardownPlanTests.FatalLoggingPaths_MalformedExceptionMessage_DoNotThrowAndRecover` follows the production handler order and verifies later entries in both logs. It is red before the fix at `CrashLog.Append`.

The minor requests were resolved as follows:

- The malformed-title test is named and described as a synthetic 63-code-unit fixture at the `FileLog` seam. It does not call user32.
- High-surrogate, low-surrogate, split-pair, and crash-log assertions now check exact U+FFFD output and preserved neighboring text.
- `CrashLog.Append` is documented as the sole crash-log write path.
- Rotation-byte threshold coverage is an accepted trade-off. The formula stays `LogEncoding.GetByteCount(line) + 2`; the encoding's replacement semantics match the previous `Encoding.UTF8` byte count, and the existing rotation tests cover file movement. No rotation policy changes in this fix.

Per the EGM one-re-audit rule, Stage 2 moves on with these resolutions and the accepted rotation-accounting trade-off recorded.
