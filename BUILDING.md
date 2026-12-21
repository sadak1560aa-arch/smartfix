# Smart Fix

Smart Fix is one Tauri application with one HTML interface and a shared Rust platform layer. Tauri builds that same app as an Android APK or a Windows installer; the operating systems require different package files.

The app's web payload is assembled from the repository-root `app.html` and `manifest.json` during Cargo builds. Sync pages and their settings or credentials are not copied into the package. Existing browser data is not automatically migrated from the old Android or Windows wrappers; import a Smart Fix JSON backup when moving data.

## Prerequisites

- Rust stable and the Tauri CLI v2 (`cargo install tauri-cli --version "^2"`).
- Windows development: Visual Studio C++ Build Tools, plus NSIS and/or WiX for the selected installer target.
- Android development: Android Studio, JDK 17, Android SDK Platform 35, and the Android NDK/CMake components required by Tauri. This project requires Android 10 (API 29) or newer for saving exports to the system Downloads folder.

## Windows installer

From the repository root, run:

```powershell
cargo tauri build --bundles nsis,msi
```

Tauri writes the Windows installers under `src-tauri/target/release/bundle/`. They are unsigned; no signing certificate or private key is included.

## Android testing APK

Initialize the Android project once, then build a debug APK:

```powershell
cargo tauri android init
cargo tauri android build --debug --apk
```

The APK is written under `src-tauri/gen/android/app/build/outputs/apk/`. A debug APK is for testing, not distribution. A release APK requires a release keystore provided by the owner; keep it outside version control.

The new Android application ID is `com.smartfix.app`. Compatibility with an installation made by the deleted Android project cannot be guaranteed without its original application ID and signing key.

## Android signed release APK

The local release build expects the owner's keystore at `%USERPROFILE%\smartfix-release.jks`. Run:

```powershell
.\scripts\build-android-release.ps1
```

The script asks for the keystore alias and passwords in the local terminal using hidden password input, configures the generated Gradle project, builds an arm64 release APK, verifies its signature when `apksigner` is installed, copies it to `D:\المحدث`, and removes its temporary plaintext signing properties. The keystore and its passwords must remain private and backed up; do not commit them. If the existing keystore or alias differs, provide the correct alias when prompted.

## Windows code signing

The Windows NSIS and MSI packages are currently unsigned. A real Windows release requires a trusted code-signing certificate and a signing step configured for the owner's certificate. Do not distribute unsigned installers as a fully trusted production release.

## Platform behavior

- Invoices and reports use the native Android print service or the Windows WebView print dialog.
- Android exports are saved through the system Downloads collection; Windows exports use the Save dialog.
- User data is stored locally in the WebView origin and remains subject to each platform's app-data lifecycle.
- No cloud deployment, embedded sync credential, or signing key is part of this project.
