# Legacy macOS App Notes

This repository used to center on a native macOS app built with SwiftUI and Xcode.

That code is still kept in the repo for reference, but it is no longer the main delivery path.

## Legacy Paths

- `Codex Configurator.xcodeproj`
- `CodexMacConfigurator/`
- `CodexMacConfiguratorTests/`
- `CodexMacConfiguratorUITests/`
- `project.yml`

## Current Mainline

New work should target the script-first flow:

- `bootstrap/install.sh`
- `bootstrap/install.ps1`
- `scripts/`
- `powershell/`
- `tests/`

## Why This Changed

- The script path avoids forcing macOS packaging or Xcode into the main workflow.
- The terminal flow is easier to carry across macOS, Linux, and Windows.
- Users can run the tool from a copied script, a pasted one-liner, or a local clone.

## Maintenance Expectation

- Treat the Swift/Xcode app as legacy unless there is a specific reason to revive it.
- Do not assume new features need to be added to both the legacy app and the script path.
- Prefer documenting script-first behavior in the root README and future docs.

## What "Legacy" Means Here

Legacy does not mean the old app must be deleted immediately. It means:

- it stays available for historical reference,
- it should not define current architecture decisions,
- and it should not be the default onboarding path for contributors or users.
