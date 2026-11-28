# Review report

| ID | Severity | Stage | Location | Status | Resolution |
|---|---|---|---|---|---|
| Z1 | Minor | 1 - zoom out | `design.md`, lines 35-40 | FIX | Moved helper names, construction details, and byte-counting edits below `## Detailed Implementation Plan`. Re-audit: no findings. |
| C1 | Major | 2 - comprehension | Writer recreation contract | FIX | All display-writer construction funnels through `OpenWriter`. The path-change reopen test proves a new writer uses the shared encoding. |
| C2 | Major | 2 - comprehension | Fatal-logging path | FIX | `WriteFatalLine` uses `FileLog`. A new test proved `File.AppendAllText` is also strict on malformed UTF-16, so `CrashLog.Append` shares the Sdk encoding contract. |
| C3 | Major | 2 - comprehension | Edge-case verification | FIX | Named tests cover high and low surrogates, an already-open writer, a reopened writer, valid pairs, a pair split by the line cap, exact U+FFFD output, later writes, BOM absence, and the crash-log path. |
| C4 | Minor | 2 - comprehension | Incident provenance | FIX | Identified the three attachments and added sanitized timing excerpts. The raw logs stay out of the repo because they can contain user data. |
| C5 | Minor | 2 - comprehension | End-to-end title fixture | CONTEST | The failing seam is `FileLog`, not window-title discovery. The regression reproduces the exact 63-code-unit malformed title at that seam. A real-window P/Invoke fixture would add platform dependence without proving more about the crash fix. |
| C6 | Minor | 2 - comprehension | Byte-accounting formula | FIX | Recorded the unchanged formula `LogEncoding.GetByteCount(line) + 2`, including CRLF and the BOM-less preamble. |
| C7 | Major | 2 - re-audit | Crash-log test isolation | FIX | Documented `CrashLog.LogPath`, the per-test `TempPath()` helper, cleanup, and the composed test's temp directory. |
| C8 | Major | 2 - re-audit | Composed fatal path | FIX | Added `TeardownPlanTests.FatalLoggingPaths_MalformedExceptionMessage_DoNotThrowAndRecover`. It follows the real handler order and verifies later entries in both logs. Red before the fix at `CrashLog.Append`. |
| C9 | Minor | 2 - re-audit | Malformed-title test scope | FIX | Named the test and stated that it builds the exact synthetic 63-code-unit title at the `FileLog` seam without calling user32. |
| C10 | Minor | 2 - re-audit | Exact replacement output | FIX | High-surrogate, low-surrogate, split-pair, and crash-log tests now assert exact U+FFFD output and preserved neighboring text. |
| C11 | Minor | 2 - re-audit | Rotation-byte threshold test | ACCEPTED TRADE-OFF | The formula and replacement semantics are unchanged, and existing rotation tests cover file movement. A new threshold test would not isolate `_bufferedBytes` from `StreamWriter`'s own character-buffer flush. |
| C12 | Minor | 2 - re-audit | Crash-log write-path scope | FIX | Documented `CrashLog.Append` as the sole crash-log write path. |
| A1 | Minor | 3 - codebase audit | Concurrency guarantee | FIX | Limited `Gate` serialization to the display log and stated that crash-log per-call behavior is unchanged. |
| A2 | Minor | 3 - codebase audit | Fatal-path display coverage | FIX | The composed test now seeds an unflushed malformed `FileLog.Write` before `WriteFatalLine` and asserts U+FFFD in the display log. |
| A3 | Minor | 3 - codebase audit | Friend-assembly comment | FIX | Updated `ModernWigiDash.Sdk/InternalsVisibleTo.cs` to name both the named-map policy and shared log-encoding contract. Added the file to plan and rollback. |
| S1 | Major | 3 - style | Observed vs planned verification | FIX | Marked the 2026-11-27 pre-fix observations at `4a8b5c9` and labeled post-fix runs as planned until executed. |
| S2 | Major | 3 - style | Line-bound unit | FIX | Changed both references to 2,000 UTF-16 code units (`LogLine.MaxLineLength`). |
| S3 | Major | 3 - style | Durability and log scope | FIX | Qualified disk guarantees with writable files and separated display-log I/O, display-log concurrency, and crash-log I/O behavior. |
| S4 | Major | 3 - style | Fatal-log fields | FIX | Named `InvalidOperationException`, `bad U+FFFD`, and `=== FATAL unhandled === InvalidOperationException` as required assertions. |
| S5 | Nit | 3 - style | Incident date and zone | FIX | Recorded 2026-11-27, UTC log timestamps, and the exact 3 minute 29 second interval. |
| S6 | Nit | 3 - re-audit | Catch-only rationale | FIX | Limited the poisoned-encoder claim to `FileLog`; documented that a crash-log catch would drop the line and throw again on the next malformed message. |
| S7 | Nit | 3 - re-audit | Unmeasured superlative | FIX | Replaced "smallest" with the exact production-change scope and the no-new-abstraction/no-caller-API constraint. |
| S8 | Nit | 3 - re-audit | Fatal-path sequence wording | FIX | Separated the production handler sequence from the test's injected unflushed display write. |
| S9 | Nit | 3 - re-audit | Temporary verification status | FIX | Anchored the no-post-fix-run statement to 2026-11-27 at `4a8b5c9`. |
| Z4 | - | 4 - zoom out | Whole design | PASS | No findings. The remediation did not add unnecessary complexity. |
| R1 | Blocker | 5 - readiness | Working-tree artifacts | FIX | The plan now distinguishes uncommitted red-first tests/comment from the two production files to modify. Rollback preserves the tests and comment, which intentionally return to red on the old writers. Re-audit: no findings. |
| R2 | Minor | 5 - codebase audit | Phase 2 file effects | FIX | Recorded that no source files change, but the gate appends `.audit/gates.tsv` and writes build/test outputs. |
| R3 | Minor | 5 - codebase audit | Git baseline evidence | FIX | Recorded the observed `git status --short` and `git diff HEAD --name-status` baseline: four tracked artifacts modified, design untracked, neither production writer changed. |
| V1 | - | Verification | Focused suites | PASS | 2026-11-27: 40 of 40 FileLog, CrashLog, LogLine, and TeardownPlan tests passed. |
| V2 | - | Verification | Full gate | PASS | 2026-11-27 22:15:16Z: build 0 warnings/0 errors, 3,107 tests passed/0 failed, format clean. |
| V3 | - | Verification | Final diff | PASS | Reviewed all tracked changes. Source scope is the two writers, the friend-assembly comment, regression tests, and the expected `.audit/gates.tsv` rows. |
| CR1 | Minor | Code review | Crash-log BOM test | FIX | Added `CrashLogTests.Append_UsesUtf8WithoutBom` with a raw-byte `EF BB BF` assertion; focused suites and full gate pass. |
| CR2 | Minor | Code review | Handler-level test | CONTEST | The composed test already drives the production methods in the failure order. Event subscription and fatal-propagation policy are unchanged; a real unhandled-dispatcher test would be disproportionate. EGM zoom-out review confirmed no handler-test fix is needed. |
| CR3 | Major | EGM review | Crash-log synchronization wording | FIX | Corrected the review to state that `CrashLog` retains per-call append behavior and adds no cross-log synchronization. |
| H1 | - | Hardware validation | Physical pass 1 | PASS | WinUSB connected, direct malformed `U+D835` title logged as U+FFFD (`EF BF BD`), frames continued past #1020, app responsive, no crash log. |
| H2 | - | Hardware validation | Physical pass 2 | PASS | Fresh default-state launch, WinUSB connected, malformed-title path survived again, frames continued, app responsive, no crash log. Vendor service restored afterward. |
| H3 | - | Hardware validation | Packaged v0.9.8 | PASS | Full-bundle exe reported 0.9.8, connected over WinUSB, logged U+FFFD (`EF BF BD`), sent three post-injection frames, stayed responsive, no crash log; original logs and service restored. |
| P1 | - | Publication | Workflow 46100719656 | PASS | Release workflow succeeded; full and app-only assets published and read-back verified at 343,193,504 and 114,471,329 bytes. |

## Notes

The diagnosis confirmed the malformed-text trigger. `TrackedTargetResolver.GetForegroundWindowTitle` caps titles at 63 UTF-16 code units, which can split a surrogate pair. The supplied log contains 314 titles at that cap.

The Stage 2 crash-log test also exposed a second strict writer. The recorded incident message was safe only because it contained the literal escape text `\uD835`; a malformed exception message would have thrown inside the unhandled-exception handler. Both sinks now use one replacement-mode, BOM-less UTF-8 encoding.

The Stage 3 design critic found no issues. The codebase auditor verified every citation and found only the three minor issues recorded above. The style reviewer found the four major wording/evidence issues and one timing nit, all fixed in the design.
