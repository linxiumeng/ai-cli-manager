# RTK Integration TODO

This document captures the first-pass plan for integrating `RTK` into `Codex Configurator` without changing the current installer flow yet.

## Why This Exists

`RTK` is a useful optional companion for users who rely heavily on shell output inside `Codex`. It can reduce noisy context from commands such as:

- `git diff`
- `git status`
- `rg`
- `cat`
- `npm test`
- `cargo test`

The current goal is not to make `RTK` mandatory. The goal is to define a safe path to add it as an optional installable enhancement.

## Product Positioning

Recommended positioning inside this project:

- `Codex CLI` remains the primary product.
- `RTK` is an optional optimization layer.
- The installer should explain that `RTK` mainly helps with terminal-output-heavy workflows, not all token usage.

## Current Official Flow

As of `2026-04-17`, the upstream README documents this flow for `Codex`:

```bash
brew install rtk
rtk init -g --codex
rtk init --show
rtk gain
```

Important nuance:

- `Codex` support is documented as `AGENTS.md + RTK.md instructions`.
- This should be presented honestly in the installer UI and docs.
- We should avoid claiming guaranteed token savings.

## Recommended Integration Scope

Start with the shell and PowerShell flows only. Do not revive the legacy macOS app for this feature.

Suggested scope:

1. Detect whether `rtk` is already installed.
2. Offer `RTK` as an optional step after `Codex CLI` installation succeeds.
3. If accepted, install `RTK`.
4. Run `rtk init -g --codex`.
5. Show a short explanation of what changed and how to verify it.

## Proposed UX

Recommended prompt copy:

- `Install RTK to optimize terminal-output-heavy Codex workflows?`
- `RTK can help reduce noisy shell context, but it does not reduce every kind of Codex token usage.`

Recommended choices:

- `Yes, install RTK`
- `Skip for now`

Recommended success copy:

- `RTK installed and Codex integration initialized. Restart Codex to apply the new instructions.`
- `Use 'rtk init --show' to inspect the setup and 'rtk gain' to review estimated savings.`

## Shell Work Items

Likely files to touch when implementation starts:

- `scripts/main.sh`
- `scripts/ui.sh`
- `scripts/i18n/en_US.sh`
- `scripts/i18n/zh_CN.sh`
- `scripts/detect.sh`
- `scripts/common.sh`
- `tests/shell/test_main_menu.sh`
- `tests/shell/test_install_scripts.sh`
- `tests/shell/test_i18n.sh`

Implementation notes:

- Add `rtk` detection without breaking existing Codex-only paths.
- Keep `RTK` install logic isolated in its own helper script if the flow grows.
- Prefer a dedicated script such as `scripts/install_rtk.sh` instead of mixing logic into `install_codex.sh`.

## PowerShell Work Items

Likely files to touch when implementation starts:

- `powershell/Main.ps1`
- `powershell/Common.ps1`
- `powershell/Detect.ps1`
- `powershell/InstallCodex.ps1`
- `tests/powershell/smoke.ps1`

Implementation notes:

- Check whether upstream provides a Windows-friendly install path we want to support.
- If native Windows support is weaker than macOS/Linux, expose that clearly instead of forcing parity.
- It may be acceptable to ship macOS/Linux support first and keep Windows as a documented follow-up.

## Docs Work Items

Add or update:

- `README.md`
- installation docs under `docs/`
- user-facing explanation of when `RTK` is worth enabling

The docs should state:

- `RTK` is optional
- `RTK` is most useful for shell-output-heavy workflows
- `Codex` integration uses `rtk init -g --codex`
- users should restart `Codex` after initialization

## Testing Expectations

Minimum test coverage when implementation begins:

- detection path when `rtk` already exists
- skip path when user declines installation
- install path when user accepts installation
- graceful failure messaging when `rtk init -g --codex` fails
- i18n coverage for the new prompts

## Suggested Delivery Phases

### Phase 1

Document the feature and add installer TODO notes.

### Phase 2

Implement macOS/Linux shell support:

- detect `rtk`
- offer install
- install via Homebrew when available
- run `rtk init -g --codex`
- print verification guidance

### Phase 3

Add PowerShell support if the UX and upstream Windows path are good enough.

## Open Questions

- Should `RTK` be offered only when Homebrew is available, or should we also support the upstream script path?
- Should the installer auto-run `rtk init -g --codex`, or ask for a second confirmation after install?
- Should `RTK` be offered only on macOS first?
- Do we want a config flag to suppress the `RTK` prompt in automated setups?

## Definition Of Done For The Future Feature

This TODO can be considered complete when:

- shell installer offers optional `RTK` installation
- the installer explains the real benefit boundary clearly
- `rtk init -g --codex` is wired into the success path
- tests cover install, skip, detect, and failure flows
- docs explain verification and uninstall paths
