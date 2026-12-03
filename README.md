# Crepuscolo

> **Crepuscolo** is a monochrome (black & gray) untethered iOS sideloading app store forked from [SideStore](https://github.com/SideStore/SideStore) and [AltStore](https://github.com/rileytestut/AltStore), enhanced with a dedicated `.p12` Signing Kit, biometric App Lock, OLED Pure Black mode, and power-user tools.

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL%20v3-blue.svg)](https://www.gnu.org/licenses/agpl-3.0)

## What's New in Crepuscolo

### Monochrome Black & Gray ("Crepuscolo Noir") Identity
- Complete replacement of the purple theme across `Primary`, `SettingsBackground`, `SettingsHighlighted`, `Background`, `DarkButtonBackground`, `GradientTop`, `GradientBottom`, `SideBackup`, and Interface Builder resources.
- **Appearance Mode Override** (`System` / `Dark` / `Light`) applied dynamically across app windows.
- **OLED Pure Black Mode** for true `#000000` surfaces in Settings and Crepuscolo panels.
- **Custom HEX Input** and monochrome presets (*Crepuscolo Graphite*, *Silver Mist*, *Obsidian Ash*, *Slate Steel*, *Smoke Gray*, *Carbon Frost*) inside **Theme Manager**.

### Enhanced `.p12` Certificate & Provisioning Suite
- **Direct `.p12` / `.pfx` / `.pkcs12` & `.mobileprovision` File Import**: Open certificate and provisioning files directly into Crepuscolo from iOS Files, Safari, AirDrop, or Share Sheet, with native password unlock prompts and one-tap **Import & Set Active**.
- **`.p12` Signing Kit & Tester (`CrepuscoloP12KitView`)**: Inspect any `.p12` file and verify its password before importing, pair an optional `.mobileprovision` file with real-time compatibility verification, tag it with a custom nickname/notes, and activate it in one tap.
- **Encrypted & Unencrypted `.p12` Export**: Export signing certificates from the active certificate card, certificate row menu, or Certificate Details view (set a password or leave blank for unencrypted `.p12`).
- **Certificate Vault Tags, Expiration Countdown & Profile Matching**: Add custom nicknames, notes, and password hints (never storing raw passwords); view color-coded expiration badges (`Valid`, `Expiring Soon`, `Expired`) and matching `.mobileprovision` counts directly in the list and detail screens.
- **Smart Search & Filter Bar**: Search certificates by name, custom alias, or serial number and filter by `All`, `Signable (.p12)`, `Valid`, or `Expiring / Expired`.

### Security & Power-User Tools
- **Biometric App Lock (`AppLockManager`)**: Optional Face ID / Touch ID / Device Passcode lock protecting your certificates, keys, and sideloading settings when returning to Crepuscolo.
- **Crepuscolo Control Center (`Crepuscolo Hub`)**: Unified dashboard showing active `.p12` health, signable certificate/profile counts, Quick Source Importer (`https://`, `crepuscolo://`, `sidestore://`), OLED theme shortcut, App Lock toggle, and one-tap cleanup of expired local certificates and provisioning profiles.
- **`crepuscolo://` Deep Links**: Full support for `crepuscolo://install?url=...`, `crepuscolo://source?url=...`, `crepuscolo://certificates`, and `crepuscolo://hub` alongside backward-compatible `sidestore://` links.

---

## Requirements & Building

Requires **macOS with Xcode 15+**.

```sh
git clone https://github.com/crepuscoloh/Crepuscolo.git --recurse-submodules
```

Copy `CodeSigning.xcconfig.sample` to `CodeSigning.xcconfig`, set your `DEVELOPMENT_TEAM`, or build an unsigned/fakesigned IPA via the Makefile:

```sh
make build fakesign ipa
```

This generates `Crepuscolo.ipa` (and `SideStore.ipa` for CI compatibility).

---

## Credits & Attribution

Crepuscolo is built on the shoulders of the open-source iOS sideloading community:

- **[SideStore](https://github.com/SideStore/SideStore)** and all SideStore maintainers & contributors — for the untethered on-device sideloading architecture (`SideSign`, `minimuxer`, `em_proxy`, Swift Concurrency rewrite, certificate/profile management, and UI).
- **[AltStore](https://github.com/rileytestut/AltStore)** by **Riley Testut** (and **Roxas**) — the original foundation of SideStore.
- **[EM Proxy](https://github.com/jkcoxson/em_proxy)**, **[Minimuxer](https://github.com/jkcoxson/minimuxer)**, and **[LocalDevVPN](https://github.com/jkcoxson/LocalDevVPN)** by **jkcoxson** and contributors.
- **[Jitterbug](https://github.com/osy/Jitterbug)** by **osy** — for inspiring the local loopback VPN method.

## License

This project remains licensed under the **GNU Affero General Public License v3.0 (AGPLv3)** — see [`LICENSE`](./LICENSE) for full details.
