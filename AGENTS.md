# Agent Guidelines for SideStore

A file for [guiding AI coding agents](https://agents.md/).

## Project Overview

SideStore is an iOS app that sideloads and refreshes apps on-device with a
personal Apple ID, using a local VPN loopback (`em_proxy` and `minimuxer`)
instead of a computer. It started as an AltStore fork, but 0.6.4 rewrote the
internals to use Swift Concurrency instead of AltStore's old GCD-based design.

Due to the complexity of sideloading, iOS sandboxing, and private Apple protocols,
SideStore relies extensively on the effort of **human reviewers**, which is **a
scarce resource**. There are strictly enforced rules for agents participating in
this project.

SideStore is written in pure Swift and built with Xcode. Dependencies
(`minimuxer`, `SideSign`) are managed as submodules and local Swift Packages
in `Dependencies/`. `minimuxer` is pure Swift, and `em_proxy` is bundled as an
XCFramework via SPM. We use Makefiles for CLI build and packaging automation.

App installation, certificate signing, and pairing have tricky edge cases across
supported iOS versions (iOS 15+). Preserve existing behavior outside the intended
fix, avoid broad refactors in signing or networking code, and be skeptical of
generated code. Prefer modern Swift Concurrency over legacy dispatch queues.
Add occasional comments that say something like "needs proper testing" without it
repeating too much through the diff. Do not commit pairing files, certificates,
private keys, anisette data, Apple IDs, passwords, or device UDIDs.

### Project Structure

- `AltStore/` - Main iOS app target: UI, tab bar navigation (Browse, My Apps,
  Settings, News), App IDs, permissions, and app management.
- `SideStore/` - SideStore-specific logic and UI overrides: boot flow
  (`AppBootManager.swift`), maintenance (`MaintenanceManager.swift`), deep links,
  and core utilities.
- `SideBackup/` - Helper launcher and backup engine target.
- `AltWidget/` - Home Screen and Lock Screen widget extension.
- `Shared/` - Shared utilities, categories, extensions, and error definitions.
- `Dependencies/` - Vendored submodules (`minimuxer`, `SideSign`) integrated as
  local Swift Packages. Avoid touching these unless explicitly updating dependencies.
- `xcconfigs/` - Shared and target-specific build configs.
- `scripts/` - CI scripts, sideconf tools, and build helpers.
- `Makefile` - Command-line build and packaging orchestration.

## Building and Formatting

Requires macOS with Xcode 15+.

### Setup and Dependencies

Clone with submodules:

```sh
git clone https://github.com/SideStore/SideStore.git --recurse-submodules
```

Xcode resolves dependencies automatically through local Swift Packages in `Dependencies/` (`SideSign`, `minimuxer`, and `EMProxy.xcframework`).

### Code Signing

1. Copy `CodeSigning.xcconfig.sample` to `CodeSigning.xcconfig`:
   ```sh
   cp CodeSigning.xcconfig.sample CodeSigning.xcconfig
   ```
2. Set your `DEVELOPMENT_TEAM` and signing options.
3. For local debugging on a device from Xcode, put your device UDID in `ALTDeviceID` in `Info.plist` so apps can be resigned and installed for it.

### Building with Xcode

Open `AltStore.xcodeproj` in Xcode:
```sh
open AltStore.xcodeproj
```

### Packaging an IPA (Makefile)

CLI build and packaging commands:

```sh
# Release IPA
make build fakesign ipa

# Debug IPA
export BUILD_CONFIG=Debug
make build fakesign ipa

# Alpha or Beta IPA
export IS_ALPHA=1; make build fakesign ipa
export IS_BETA=1; make build fakesign ipa

# Custom Bundle ID Suffix
export BUNDLE_ID_SUFFIX=XYZ0123456
make build fakesign ipa
```

### Formatting

- **Swift**: 4 spaces, UTF-8, LF line endings (see `.editorconfig`).
- **Concurrency**: Use modern Swift Concurrency (`async`/`await`, `Task`, actors) rather than GCD or completion callbacks.
- **Makefiles**: Tabs only.
- Match existing formatting in adjacent code. Don't reformat unrelated lines.

