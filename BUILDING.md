# Building Smart Fix

Smart Fix is a Tauri 2 application. Its web interface is assembled from the repository-root `app.html` and `manifest.json`; the Rust and Android plugin sources live under `src-tauri`.

## Prerequisites

- Rust stable, Cargo, and the Tauri CLI v2 (`cargo install tauri-cli --version "^2"`).
- Windows desktop builds: Visual Studio C++ Build Tools, plus NSIS and/or WiX for the selected installer.
- Android builds: JDK 17, Android Studio, Android SDK Platform 37, and the NDK/CMake components required by Tauri.

## Windows installers

From the repository root:

```powershell
cargo tauri build --bundles nsis,msi
```

Installers are written under `src-tauri\target\release\bundle\`. They are unsigned; a trusted code-signing certificate is required for a production Windows release.

When a trusted certificate is available, sign the packages with:

```powershell
.\scripts\sign-windows-release.ps1 -PfxPath "C:\secure\SmartFix-CodeSigning.pfx"
```

The script prompts for the PFX password through hidden terminal input and never writes the password or private key to the repository. An installed certificate can instead be selected with `-CertificateThumbprint`.

## Android testing APK

Initialize the generated Android project once, then build:

```powershell
cargo tauri android init
cargo tauri android build --debug --apk --target aarch64
```

The APK is written under `src-tauri\gen\android\app\build\outputs\apk\`. Android release builds require the owner's private keystore. Never commit the keystore, passwords, or generated signing properties; the repository ignores these files.

For a signed arm64 release, keep the owner keystore at `%USERPROFILE%\smartfix-release.jks` and run:

```powershell
.\scripts\build-android-release.ps1
```

The script prompts for the keystore alias and passwords through hidden terminal input, removes its temporary Gradle properties after the build, and verifies the APK signature when `apksigner` is available.
## Platform notes

- Android minimum supported version: Android 10 (API 29).
- Android application ID: `com.smartfix.app`.
- Android exports are saved through the system Downloads collection; Windows exports use the Save dialog.
- Existing browser data is not automatically migrated from the deleted Android or Windows wrappers. Import a Smart Fix JSON backup when moving data.
- Signing keys and sync credentials are not included in the repository.
