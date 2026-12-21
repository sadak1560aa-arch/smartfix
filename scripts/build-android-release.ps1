$ErrorActionPreference = "Stop"

$scriptRoot = $PSScriptRoot
if ($scriptRoot.StartsWith("\\?\")) {
    $scriptRoot = $scriptRoot.Substring(4)
}
$projectRoot = Split-Path -Parent $scriptRoot
$androidRoot = Join-Path $projectRoot "src-tauri\gen\android"
$gradleFile = Join-Path $androidRoot "app\build.gradle.kts"
$keystorePath = Join-Path $HOME "smartfix-release.jks"
$propertiesPath = Join-Path $androidRoot "keystore.properties"
$distributionPath = "D:\" + [string]::Concat([char[]](0x0627, 0x0644, 0x0645, 0x062D, 0x062F, 0x062B))
$sdkPath = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } elseif ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } else { Join-Path $HOME "AppData\Local\Android\Sdk" }

if (!(Test-Path -LiteralPath $sdkPath)) {
    throw "Android SDK was not found at $sdkPath."
}
$env:ANDROID_HOME = $sdkPath
$env:ANDROID_SDK_ROOT = $sdkPath

if (!(Test-Path -LiteralPath $gradleFile)) {
    throw "Android project is missing. Run cargo tauri android init first."
}
if (!(Test-Path -LiteralPath $keystorePath)) {
    throw "Android release keystore was not found at $keystorePath."
}
if (Test-Path -LiteralPath $propertiesPath) {
    throw "A local Android signing properties file already exists. Move it outside the generated Android project before continuing."
}

$gradle = [System.IO.File]::ReadAllText($gradleFile)
if (!$gradle.Contains('create("release")')) {
    $signingBlock = @'
    signingConfigs {
        create("release") {
            val signingProperties = Properties().apply {
                rootProject.file("keystore.properties").inputStream().use { load(it) }
            }
            keyAlias = signingProperties.getProperty("keyAlias")
            keyPassword = signingProperties.getProperty("keyPassword")
            storeFile = file(signingProperties.getProperty("storeFile"))
            storePassword = signingProperties.getProperty("password")
        }
    }

'@
    $gradle = $gradle.Replace("    buildTypes {", $signingBlock + "    buildTypes {")
    if (!$gradle.Contains('signingConfigs {')) {
        throw "Could not add Android release signing configuration."
    }
}

if (!$gradle.Contains('signingConfig = signingConfigs.getByName("release")')) {
    $needle = '        getByName("release") {'
    if (!$gradle.Contains($needle)) {
        throw "Could not locate Android release build type in build.gradle.kts."
    }
    $gradle = $gradle.Replace($needle, $needle + "`r`n            signingConfig = signingConfigs.getByName(`"release`")")
}
[System.IO.File]::WriteAllText($gradleFile, $gradle, [System.Text.UTF8Encoding]::new($false))

$aliasInput = Read-Host "Keystore alias (press Enter for smartfix)"
$keyAlias = if ([string]::IsNullOrWhiteSpace($aliasInput)) { "smartfix" } else { $aliasInput.Trim() }
$secureStorePassword = Read-Host "Keystore password (input is hidden)" -AsSecureString
$secureKeyPassword = Read-Host "Key password (press Enter to use the keystore password)" -AsSecureString
$storePasswordPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureStorePassword)
$keyPasswordPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureKeyPassword)
try {
    $storePassword = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($storePasswordPointer)
    $keyPassword = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($keyPasswordPointer)
    if ([string]::IsNullOrEmpty($keyPassword)) {
        $keyPassword = $storePassword
    }
    $keystoreForProperties = $keystorePath.Replace("\", "/")
    $properties = @(
        "password=$storePassword"
        "keyPassword=$keyPassword"
        "keyAlias=$keyAlias"
        "storeFile=$keystoreForProperties"
    )
    [System.IO.File]::WriteAllLines($propertiesPath, $properties, [System.Text.UTF8Encoding]::new($false))
}
finally {
    if ($storePasswordPointer -ne [IntPtr]::Zero) {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($storePasswordPointer)
    }
    if ($keyPasswordPointer -ne [IntPtr]::Zero) {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($keyPasswordPointer)
    }
    $secureStorePassword.Dispose()
    $secureKeyPassword.Dispose()
    Remove-Variable storePassword, keyPassword -ErrorAction SilentlyContinue
}

try {
    Push-Location $projectRoot
    try {
        cargo tauri android build --apk --target aarch64
        if ($LASTEXITCODE -ne 0) {
            throw "Android release build failed with exit code $LASTEXITCODE."
        }
    }
    finally {
        Pop-Location
    }

    $apk = Get-ChildItem (Join-Path $androidRoot "app\build\outputs\apk") -Recurse -Filter "*.apk" |
        Where-Object { $_.FullName -match "[\\/]release[\\/]" } |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1
    if (!$apk) {
        throw "Release APK was not found after the build."
    }

    New-Item -ItemType Directory -Force -Path $distributionPath | Out-Null
    $destination = Join-Path $distributionPath "SmartFix-6.1.0-Android-Release.apk"
    Copy-Item -LiteralPath $apk.FullName -Destination $destination -Force

    $apksigner = if ($sdkPath) {
        Get-ChildItem (Join-Path $sdkPath "build-tools") -Recurse -Filter "apksigner.bat" -ErrorAction SilentlyContinue |
            Sort-Object FullName -Descending |
            Select-Object -First 1
    }
    if ($apksigner) {
        & $apksigner.FullName verify --verbose $destination
        if ($LASTEXITCODE -ne 0) {
            throw "APK signature verification failed."
        }
    }
    else {
        Write-Warning "apksigner was not found; APK signature could not be independently verified."
    }

    Get-Item -LiteralPath $destination | Select-Object FullName, Length
}
finally {
    Remove-Item -LiteralPath $propertiesPath -Force -ErrorAction SilentlyContinue
}
