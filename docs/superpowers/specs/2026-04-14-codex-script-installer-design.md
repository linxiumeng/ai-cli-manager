# Codex Script Installer Design

**Topic:** Replace the current macOS-only Xcode app direction with a script-first, command-line-first product that users can launch by pasting a command into their terminal.

**Status:** Approved for spec drafting

## Goal

Build a cross-platform Codex configurator that does not depend on Xcode as the primary product path. Users should be able to:

- run a single bootstrap command in their terminal
- complete installation and configuration through a simple text menu
- use the tool without preinstalling Node.js themselves
- switch between Chinese and English
- run endpoint speed tests before writing configuration

## Product Direction

The product will stop treating the SwiftUI/Xcode app as the main delivery vehicle. The new primary path is:

- macOS/Linux: shell bootstrap script
- Windows: PowerShell bootstrap script
- terminal-based interactive workflow after bootstrap

The existing Swift codebase remains a reference implementation for business rules, backup behavior, config rendering, and endpoint metadata, but not the main product surface.

## User Experience

### Entry points

macOS/Linux users launch with:

```bash
curl -fsSL https://your-domain/install.sh | bash
```

Windows users launch with:

```powershell
irm https://your-domain/install.ps1 | iex
```

### First-run flow

1. Detect OS, architecture, shell, and existing Codex install state.
2. Detect preferred language from environment and choose a default UI language.
3. Show a text menu in the chosen language.
4. If Node.js is missing, offer automatic installation.
5. If Codex is missing, offer automatic installation.
6. Run endpoint speed tests before configuration is written.
7. Let the user choose model, confirm endpoint, and enter API key.
8. Show a preview of changes.
9. Create a backup automatically.
10. Write configuration and print a clear completion summary.

### Menu shape

The first version uses simple number-based menus instead of fancy TUI dependencies. The main menu includes:

- Install Codex
- Configure model and endpoint
- Test endpoint connectivity
- Backup current config
- Restore backup
- Switch language
- Check environment
- Exit

The Chinese and English labels are both provided by the localization layer, not hardcoded inline.

## Functional Scope

### Included in v1

- shell bootstrap for macOS/Linux
- PowerShell bootstrap for Windows
- language detection and language switching
- Chinese and English UI text
- environment detection
- optional automatic Node.js installation
- optional automatic Codex installation
- config preview before write
- automatic backup before write
- backup listing and restore
- endpoint speed test with simple latency display
- support for one endpoint now, but data structure designed for multiple endpoints later

### Explicitly excluded from v1

- graphical desktop UI
- Xcode-based release workflow as the primary product path
- fancy interactive terminal libraries that require extra dependencies
- complex endpoint weighting algorithms
- cloud sync
- online auto-update daemon
- more than two languages

## Architecture

The script product is split into two layers.

### Layer 1: Bootstrap

Bootstrap scripts are intentionally small and stable. Their responsibilities are:

- identify platform and architecture
- download the correct script bundle or release payload
- place it in a temporary working directory
- invoke the main runner
- fail with readable error messages

Bootstrap files:

- `bootstrap/install.sh`
- `bootstrap/install.ps1`

### Layer 2: Runner

Runner scripts contain the actual product behavior. Responsibilities are split by concern so the implementation can stay maintainable.

Planned shell files:

- `scripts/main.sh`
- `scripts/common.sh`
- `scripts/ui.sh`
- `scripts/detect.sh`
- `scripts/install_node.sh`
- `scripts/install_codex.sh`
- `scripts/config.sh`
- `scripts/backup.sh`
- `scripts/restore.sh`
- `scripts/node_provider.sh`
- `scripts/i18n/zh_CN.sh`
- `scripts/i18n/en_US.sh`
- `scripts/data/built_in_nodes.json`

Planned PowerShell files:

- `powershell/main.ps1`
- `powershell/Detect.ps1`
- `powershell/InstallNode.ps1`
- `powershell/InstallCodex.ps1`
- `powershell/Config.ps1`
- `powershell/Backup.ps1`
- `powershell/Restore.ps1`

## Localization Design

Localization must be simple enough to maintain in shell and PowerShell without introducing a heavy runtime.

### Mechanism

- shell uses sourced translation dictionaries from `scripts/i18n/*.sh`
- PowerShell uses hashtables or equivalent localized string maps
- a shared state file stores the selected language for future runs

### Default behavior

- if locale indicates Chinese, default to `zh_CN`
- otherwise default to `en_US`
- user can switch language from the menu at any time
- future prompts in the same run use the new language immediately

### State file

Store user-level tool state in:

```text
~/.codex-configurator/state.json
```

This file contains at minimum:

- selected language
- last run timestamp
- optional future-safe metadata fields

## Endpoint Testing Design

The current product only has one endpoint, but the implementation should not special-case itself into a corner.

### Endpoint metadata

The endpoint list is stored in JSON and supports future growth. Minimum shape:

```json
[
  {
    "id": "default-endpoint",
    "name": "Default Endpoint",
    "base_url": "https://example.com",
    "test_path": "/v1/models",
    "priority": 100
  }
]
```

The current built-in endpoint data from the Swift app can be used as the seed dataset.

### Test behavior

For each endpoint, the runner performs a lightweight connectivity test and records:

- success or failure
- HTTP status code if present
- elapsed time in milliseconds
- error message if present

### Sorting behavior

For v1, sorting is simple and explicit:

- available endpoints first
- lower latency first
- higher configured priority as a tie-breaker

If only one endpoint exists, the UI still runs the test and shows the measured result. The user sees:

- endpoint name
- reachable or unreachable state
- latency in ms when successful
- a retry option on failure

This satisfies the current requirement without overbuilding a complex ranking engine.

## Node.js and Codex Installation Strategy

The user should not need to preinstall Node.js manually.

### Requirements

- detect whether `node` and `npm` are available
- if missing, offer automatic installation
- prefer user-space installation when possible
- avoid requiring Xcode as part of the installer design

### v1 policy

For macOS/Linux:

- first support automatic Node.js installation in user space
- then install `@openai/codex`
- re-check availability after install

For Windows:

- provide a PowerShell path that can use platform-native package tooling where available
- keep the first implementation conservative and explicit

This design accepts that platform-specific installation code is necessary, but isolates it in dedicated install scripts instead of spreading it through the whole product.

## Configuration and Backup Design

The existing Swift services define the desired behavior and should be mirrored.

### Configuration behavior

The runner should:

- inspect `~/.codex/config.toml`
- inspect `~/.codex/auth.json`
- generate a preview of pending changes
- write only after confirmation

### Backup behavior

Before any write, the runner creates a backup under:

```text
~/.codex-configurator/backups
```

Each backup contains:

- timestamped directory name
- `config.toml` snapshot if present
- `auth.json` snapshot if present
- metadata describing reason and time

### Restore behavior

The runner lists backups in reverse chronological order, lets the user choose one, and asks for a second confirmation before restore.

## Error Handling

The first version should bias toward clarity over clever recovery.

### Principles

- print the failing step
- explain what was attempted
- suggest the next action
- never silently overwrite config
- never write config without backup

### Examples of recoverable failures

- endpoint test failed
- Node install failed
- Codex install failed
- malformed `auth.json`
- config directory not writable

## Security and Trust Model

Because users launch via pasted terminal commands, trust and transparency matter.

### Design rules

- bootstrap scripts stay small and auditable
- main logic lives in versioned files fetched from a known release source
- secrets are never echoed back in logs
- API key input should avoid unnecessary terminal exposure where practical
- backups are stored locally only

## Migration Guidance From Current Swift App

The current Swift app remains useful as a behavioral reference.

### Reuse targets

These areas should inform the script implementation:

- endpoint metadata from `BuiltInNodes.json`
- config preview and write semantics from `CodexConfigService`
- backup and restore semantics from `BackupService`
- install detection behavior from `CodexInstallService`

### Non-goals for migration

- do not port SwiftUI views directly
- do not preserve macOS-only AppKit behavior
- do not treat the Xcode project structure as the new source of truth

## Delivery Sequence

### Phase 1

- bootstrap shell installer
- shell runner
- Chinese/English localization
- environment detection
- Node/Codex install on macOS/Linux
- endpoint test
- preview, backup, write, restore

### Phase 2

- Windows PowerShell parity
- polish around retries and diagnostics

### Phase 3

- optional packaging or alternate distribution paths if later needed

## Success Criteria

The design is successful when:

- a user can start from a pasted command instead of an app bundle
- the main install/config flow works without Xcode
- the user can switch between Chinese and English
- endpoint testing runs and displays latency before configuration is written
- backups and restores work safely
- the script flow is understandable without extra tools installed

## Open Decisions Resolved In This Spec

- Primary product path: script-first, not Xcode-first
- Languages in v1: Chinese and English
- Endpoint testing in v1: yes
- Endpoint ranking complexity in v1: simple latency-first ordering only
- Node prerequisite in v1: handled by installer, not required from user
- Terminal UX style in v1: plain numbered menus, no heavy TUI dependency
