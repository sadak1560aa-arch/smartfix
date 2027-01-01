param(
    [string]$PfxPath,
    [string]$CertificateThumbprint,
    [string]$TimestampUrl = "http://timestamp.digicert.com"
)

$releaseFolder = [string]::Concat([char[]](
    0x0044, 0x003A, 0x005C,
    0x0627, 0x0644, 0x0645, 0x062D, 0x062F, 0x062B
))
$files = @(
    (Join-Path $releaseFolder "Smart Fix_6.1.0_x64-setup.exe"),
    (Join-Path $releaseFolder "Smart Fix_6.1.0_x64_en-US.msi")
)

$ErrorActionPreference = "Stop"

$signTool = Get-ChildItem `
    -Path "C:\Program Files (x86)\Windows Kits","C:\Program Files\Windows Kits" `
    -Recurse -Filter signtool.exe -ErrorAction SilentlyContinue |
    Sort-Object FullName -Descending |
    Select-Object -First 1 -ExpandProperty FullName

if (!$signTool) {
    throw "SignTool was not found. Install the Windows 10/11 SDK."
}

if ([string]::IsNullOrWhiteSpace($PfxPath) -and [string]::IsNullOrWhiteSpace($CertificateThumbprint)) {
    throw "Provide -PfxPath or -CertificateThumbprint."
}

$storePassword = $null
$passwordPointer = [IntPtr]::Zero
$securePassword = $null

try {
    if ($PfxPath) {
        $resolvedPfx = (Resolve-Path -LiteralPath $PfxPath -ErrorAction Stop).Path
        $securePassword = Read-Host "PFX password (input is hidden)" -AsSecureString
        $passwordPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePassword)
        $storePassword = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($passwordPointer)
    }

    foreach ($file in $files) {
        if (!(Test-Path -LiteralPath $file)) {
            throw "Package was not found: $file"
        }

        $arguments = @("sign", "/fd", "SHA256", "/td", "SHA256", "/tr", $TimestampUrl)
        if ($PfxPath) {
            $arguments += @("/f", $resolvedPfx)
            if (![string]::IsNullOrEmpty($storePassword)) {
                $arguments += @("/p", $storePassword)
            }
        }
        else {
            $arguments += @("/sha1", $CertificateThumbprint)
            $arguments += @("/s", "My")
        }

        $arguments += $file
        & $signTool @arguments
        if ($LASTEXITCODE -ne 0) {
            throw "Signing failed for $file with exit code $LASTEXITCODE."
        }

        & $signTool verify /pa /v $file
        if ($LASTEXITCODE -ne 0) {
            throw "Signature verification failed for $file."
        }

        Get-AuthenticodeSignature -LiteralPath $file |
            Select-Object Status, StatusMessage, Path
    }
}
finally {
    if ($passwordPointer -ne [IntPtr]::Zero) {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($passwordPointer)
    }
    if ($securePassword) {
        $securePassword.Dispose()
    }
    Remove-Variable storePassword -ErrorAction SilentlyContinue
}
