# Codex Configurator

Script-first Codex configurator for macOS, Linux, and Windows.

This repository now treats the shell and PowerShell flows as the primary product surface. The older Swift/Xcode macOS app is still kept in the repo as a legacy reference, but it is no longer the recommended entry point.

## What It Does

- Installs Node.js when the machine does not already have it.
- Installs Codex CLI.
- Optionally installs RTK (Rust Token Killer) for terminal output optimization.
- Detects the local environment and shows a simple terminal menu.
- Supports Chinese and English.
- Tests built-in endpoints and recommends the best result based on availability, default priority, and latency.
- Previews config changes before writing them.
- Backs up and restores `~/.codex/config.toml` and `~/.codex/auth.json`.

The current built-in default endpoint is:

- `https://dev.leapmotor.work/ai_api/v1`

## Recommended Entry Points

### macOS / Linux

Run from a local clone:

```bash
bash bootstrap/install.sh
```

### Windows

Run from a local clone in PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\bootstrap\install.ps1
```

If `pwsh` is installed:

```powershell
pwsh -NoProfile -File .\bootstrap\install.ps1
```

If you want a single command after publishing the repository, the honest current pattern is still clone-and-run:

### macOS / Linux

```bash
git clone <repo-url> "Codex Configurator" && cd "Codex Configurator" && bash bootstrap/install.sh
```

### Windows

```powershell
git clone <repo-url> "Codex Configurator"; Set-Location "Codex Configurator"; powershell -ExecutionPolicy Bypass -File .\bootstrap\install.ps1
```

## Published One-Liner Entry

The project now targets a hosted entrypoint at:

- `https://dev.leapmotor.work/codex-configurator/`

### macOS / Linux

```bash
curl -fsSL https://dev.leapmotor.work/codex-configurator/install.sh | bash
```

### Windows

```powershell
powershell -ExecutionPolicy Bypass -Command "irm https://dev.leapmotor.work/codex-configurator/install.ps1 | iex"
```

The hosted entrypoint publishes:

- `install.sh`
- `install.ps1`
- `assets/codex-configurator.tar.gz`
- `assets/codex-configurator.zip`

Important:

- The repo-local bootstrap files are still the entrypoint after the remote installer downloads the package.
- The remote installers live under `deploy/remote/` and are published by `deploy/publish.sh`.
- The Tencent Cloud deployment workflow is documented in [docs/tencent-cloud-deploy.md](docs/tencent-cloud-deploy.md).

## Active Surface

These directories are the current mainline:

- `bootstrap/`: thin entrypoints for shell and PowerShell.
- `scripts/`: the main shell implementation for macOS and Linux.
- `powershell/`: the Windows PowerShell implementation.
- `tests/`: shell tests plus PowerShell smoke coverage.
- `docs/`: implementation notes and project docs.

## Legacy macOS App

These paths are kept only as legacy/reference material:

- `Codex Configurator.xcodeproj`
- `CodexMacConfigurator/`
- `CodexMacConfiguratorTests/`
- `CodexMacConfiguratorUITests/`
- `project.yml`

The legacy app is intentionally not the default path anymore. If you are starting new work, begin with the script entrypoints above.

More detail:

- [Legacy macOS App Notes](docs/legacy-macos-app.md)

## Verification Notes

- Shell tests can be run with:

```bash
./tests/run.sh
```

- In this workspace, the shell path is runnable and testable.
- The PowerShell implementation and smoke tests are present, but this machine does not currently have `pwsh` or `powershell`, so the Windows path has not been runtime-verified here.

## Requirements And Auto-Install Notes

- The shell path can auto-install Node.js on `Darwin` and `Linux` for `x64` and `arm64`.
- The shell auto-install path requires `curl`, `tar`, and either `shasum` or `sha256sum`.
- The shell implementation also uses `python3` for state and JSON handling.
- The Windows path can auto-install Node.js through `winget` or `choco`.
- If a supported Windows package manager is not available, users need to install Node.js manually first.

## Language Support

- `zh_CN`
- `en_US`

The menu can switch languages inside the tool, and the shell path also persists the language preference.

## RTK Integration

RTK (Rust Token Killer) is an optional optimization tool that can help reduce noisy shell context in terminal-output-heavy workflows. After successfully installing Codex, the configurator will offer to install RTK.

Features:
- Automatic detection of existing RTK installation
- Multiple installation methods (Homebrew, winget, choco, or installation script)
- Automatic initialization for Codex (`rtk init -g --codex`)
- Verification guide after installation

RTK is completely optional and does not affect core Codex functionality. It is most useful for users who frequently work with large terminal outputs.

For more details, see [RTK Integration TODO](docs/rtk-integration-todo.md).

## Repository Goal

The goal of this repo is to make Codex configuration usable from a plain terminal, without requiring Xcode, a GUI wrapper, or a native app packaging step.
