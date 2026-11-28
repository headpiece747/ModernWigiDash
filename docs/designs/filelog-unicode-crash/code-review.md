# Code review: Unicode logging fix

## Summary

No production findings in the six scoped files. The implementation matches the approved design: replacement-mode, BOM-less UTF-8 at both disk boundaries, shared byte accounting, unchanged locking and exception policy, and no public API or architecture-boundary expansion.

The current-tree Release build succeeded with 0 warnings and 0 errors. The full gate recorded 3,107 tests passed and 0 failed.

## Critical issues

None.

## Warnings

None.

## Residual test gaps and resolution

### Crash-log BOM compatibility

`CrashLogTests.Append_UnpairedSurrogate_WritesReplacementAndDoesNotThrow` reads through `File.ReadAllText`, which consumes a UTF-8 BOM. A future encoding change could introduce a BOM without failing that test.

Resolution: FIX. Added `CrashLogTests.Append_UsesUtf8WithoutBom` with a raw-byte assertion that a new crash log does not start with `EF BB BF`. The focused suites and full gate pass.

### Dispatcher/AppDomain handler invocation

The composed fatal-path test calls the production methods in the production order, including an unflushed malformed display line before `WriteFatalLine`. It proves the original failure mechanism is fixed, but it does not independently pin event subscription or fatal-propagation policy.

Resolution: CONTEST. Those policies are unchanged by this fix. Driving a real unhandled dispatcher exception in-process would add platform-dependent coverage without proving more about the encoding boundary. Revisit only if handler policy changes.

## Observations

- `FileLog` retains its existing `Gate` lock. The shared encoding adds no mutable per-write state or hot-path allocation.
- `CrashLog` retains its existing per-call append behavior; this change adds no cross-log synchronization.
- `InternalsVisibleTo.cs` documents the existing Sdk-to-App grant accurately. No project reference or public API changed.
- Malformed high and low surrogates, writer reopening, line-cap pair splitting, valid Unicode preservation, subsequent writes, and both logs' BOM behavior are covered.

## Verdict

Approve. The crash-log raw-byte BOM test was added and verified; no production change is required.
