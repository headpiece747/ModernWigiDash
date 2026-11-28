# Stage 1 review: zoom out

## Findings

### Minor - implementation detail above the design boundary

Location: `design.md`, lines 35-40.

The feature section names internal helpers and exact implementation edits, then repeats them in the Detailed Implementation Plan. `LogLine.Flatten`, `FileLog.OpenWriter`, the private encoding declaration, and byte-counting changes are implementation detail above the altitude boundary. The feature contract should remain independent of those internals.

Suggested fix: describe the decision as replacement-mode, BOM-less UTF-8 at the `FileLog` disk boundary, shared with byte accounting. Keep helper names and construction details below `## Detailed Implementation Plan`.

## Re-audit

No findings. The implementation detail now sits below the boundary, and the feature section states the disk-boundary contract without helper names.
