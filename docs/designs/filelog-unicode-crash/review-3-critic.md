# Stage 3 review: design critique and code audit

## Design critic

No findings in lines 1-78.

## Codebase auditor

No Blocker or Major findings. All cited files, symbols, behaviors, test helpers, and gate commands hold against the codebase.

### Minor - concurrency guarantee is too broad

Location: `design.md`, line 59.

`Gate` is private to `FileLog` and serializes its writer. `CrashLog.Append` calls `File.AppendAllText` without that lock.

Fix: limit the statement to display-writer access, or explicitly require shared synchronization if concurrent crash-log appends must be serialized.

### Minor - fatal-path test does not flush malformed display text

Location: `design.md`, lines 60 and 70.

`WriteFatalLine` writes only the exception type. The composed test sends malformed text only to `CrashLog.Append`, so its display-log flush never encounters malformed UTF-16.

Fix: seed an unflushed malformed `FileLog.Write` before `WriteFatalLine`, or narrow the guarantee to the independently replacement-safe crash-message and display-type paths.

### Minor - friend-assembly comment needs the new purpose

Location: `design.md`, line 33.

`ModernWigiDash.Sdk/InternalsVisibleTo.cs` documents the App grant as existing for exactly one thing, `NamedMapAcquirePolicy`. Reusing it for the log-encoding contract expands that purpose.

Fix: update the comment to name the shared log-encoding contract and include that file in the final diff review.

## Style reviewer

### Major - observed and planned verification are mixed

Location: `design.md`, lines 64-73.

The section mixes one reported pre-fix result with unqualified planned runs. An approver cannot tell which guarantees have been observed and which are acceptance criteria.

Fix: mark the pre-fix result with its date or commit, mark post-fix runs as planned, and record dated results when executed.

### Major - line-bound unit is ambiguous

Location: `design.md`, lines 31 and 67.

"2,000-character" does not state the implemented unit. `LogLine.MaxLineLength` counts UTF-16 code units, not scalar values or grapheme clusters.

Fix: use "2,000 UTF-16 code units (`LogLine.MaxLineLength`)" in both places.

### Major - failure modes overstate durability and scope

Location: `design.md`, lines 55 and 58-59.

"The line and later lines land" ignores I/O failures. "The writer" and `Gate` apply only to `FileLog`, while `CrashLog.Append` has a separate append path.

Fix: qualify disk guarantees with a writable file, label display-only behavior, and state the crash log's existing best-effort I/O handling separately.

### Major - fatal-log fields are not exact

Location: `design.md`, lines 60 and 69-70.

"Original exception", "exception type", and "by contract" do not name the preserved fields. `CrashLog.Append` records the type and sanitized message, not the untouched exception.

Fix: name `InvalidOperationException`, `bad U+FFFD`, and the display fatal marker as required assertions, and state that malformed code units are replaced.

### Nit - incident interval lacks date and zone

Location: `design.md`, line 8.

The interval is 3 minutes 29 seconds, and clock-only records are ambiguous.

Fix: record 2026-11-27 and UTC, then state the exact interval.

## Re-audit

The re-audit found four nits, all fixed without another review pass per the EGM one-re-audit rule:

1. The failed-encoder-state rationale now applies only to `FileLog`. `CrashLog.Append` has its own catch-only rejection: it would drop the line and throw again on the next malformed message.
2. The selected option no longer claims an unmeasured superlative. It names the exact production changes and states that no abstraction or caller API is added.
3. Fatal-path wording separates the production handler sequence from the test's injected unflushed display write.
4. The verification status is anchored to 2026-11-27 at `4a8b5c9` and says no post-fix run is recorded yet.

No residual Stage 3 findings remain open.
