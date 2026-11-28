# EGM release-plan review

## Findings and resolution

| ID | Severity | Status | Resolution |
|---|---|---|---|
| R1 | Blocker | FIX | Ref-check now has an exact six-document invocation and runs before zip cleanup. |
| R2 | Blocker | FIX | The final release-ready gate is the last pre-commit check. The record freeze is limited to the gate-to-commit interval; publication evidence uses a separate docs-only commit. |
| R3 | Major | FIX | Local and CI hygiene require PSScriptAnalyzer and Pester 5. CI installs missing modules and rejects skipped output. |
| R4 | Major | FIX | Telemetry is pinned to LibreHardwareService 0.3.4 and PresentMon 2.6.0 in local and CI release builds. Vulnerable packages block release. |
| R5 | Major | FIX | Local zips are preflight evidence only. CI independently builds, smoke-verifies, publishes, and records its run evidence before release completion. |
| R6 | Major | FIX | The staging manifest is explicit and includes the workflow, helper script, gate trail, and design directory. Hook activation is checked before commit. |
| R7 | Major | FIX | Hardware smoke moves all four original log files to a timestamped backup, preserves test logs separately, and restores originals in `finally`. |
| R8 | Major | FIX | `scripts/inject-malformed-window-title.ps1` is the committed executable fixture. It verifies the retained 63-code-unit malformed title before holding it foreground. |
| R9 | Minor | FIX | Both extracted executables must report FileVersion, ProductVersion, and InformationalVersion as 0.9.8. |
| P1 | - | PASS | Release workflow 46100719656 completed successfully; both assets were published and read-back verified. |

No open EGM release-plan findings remain.
