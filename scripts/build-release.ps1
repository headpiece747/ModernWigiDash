[CmdletBinding()]
param(
    [switch]$SkipTelemetry,
    [switch]$Clean,
    [string]$Version = "",
    [string]$LhsVersion = "",
    [string]$PresentMonVersion = "",
    [string]$OutputZip = ""
)

$ErrorActionPreference = "Stop"

# Versioned artifact name (the release standard): the zip is
# ModernWigiDash-v<semver>-win-x64.zip so every release has a distinct,
# immutable, sortable filename. When no -Version is given (local ad-hoc
# builds), fall back to the unversioned name.
# -SkipTelemetry produces a DEV artifact: it carries no telemetry installers,
# so it is not the shippable full bundle, and its name says so. A dev zip under
# the release name is how a 105.9 MB "full bundle" reached the v0.7.0 release
# page, indistinguishable in size from its own app-only zip; the name is the
# one guard that survives a hand upload.
if ([string]::IsNullOrWhiteSpace($OutputZip)) {
    $stem = if ([string]::IsNullOrWhiteSpace($Version)) { "ModernWigiDash" } else { "ModernWigiDash-v$Version" }
    $OutputZip = if ($SkipTelemetry) { "$stem-win-x64-dev-no-telemetry.zip" } else { "$stem-win-x64.zip" }
}

$Root       = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$ReleaseDir = Join-Path $Root "release"
$CacheDir   = Join-Path $Root "scripts\.release-cache"
$Staging    = Join-Path ([System.IO.Path]::GetTempPath()) "wmd-release-staging"
$ZipDir     = Join-Path $Staging "ModernWigiDash-win-x64"
$ZipPath    = Join-Path $Root $OutputZip

# --- Pre-flight validation: check for hardcoded versions in XAML ---
$xamlMatches = & git grep -n -E "\b[vV][0-9]+\.[0-9]+" -- "*.xaml" 2>$null
if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($xamlMatches)) {
    throw "Pre-flight failed: hardcoded version strings found in XAML markup:`n$xamlMatches"
}

# --- 0. Auto-resolve upstream telemetry versions (when pins are empty) ---
# Runs before the download map below so the map uses the resolved versions.
# Gated behind -SkipTelemetry: that switch is the documented offline dev path,
# and the resolved versions are only consumed by the telemetry bundle block.
function Get-LatestReleaseVersion([string]$Repo) {
    $json = & curl.exe -f -L -sS --retry 5 --retry-all-errors --retry-delay 3 "https://api.github.com/repos/$Repo/releases/latest"
    if ($LASTEXITCODE -ne 0) { throw "Could not query latest release for $Repo" }
    $release = $json | ConvertFrom-Json
    return $release.tag_name.TrimStart('v', 'V')
}

if (-not $SkipTelemetry) {
    if ([string]::IsNullOrWhiteSpace($LhsVersion)) {
        $LhsVersion = Get-LatestReleaseVersion "epinter/LibreHardwareService"
        Write-Host "LHS: auto-resolved latest v$LhsVersion"
    }
    if ([string]::IsNullOrWhiteSpace($PresentMonVersion)) {
        $PresentMonVersion = Get-LatestReleaseVersion "GameTechDev/PresentMon"
        Write-Host "PresentMon: auto-resolved latest v$PresentMonVersion"
    }
}

$LhsRelease = "https://github.com/epinter/LibreHardwareService/releases/download/v$LhsVersion"
$PmRelease  = "https://github.com/GameTechDev/PresentMon/releases/download/v$PresentMonVersion"

# PresentMon asset names: v2.5.1 and earlier used PresentMon-v<version>.msi,
# while v2.6.0+ dropped the 'v' in asset filenames (PresentMon-<version>.msi).
# Probe which asset name exists to guarantee download success.
$pmMsiName = "PresentMon-$PresentMonVersion.msi"
$pmMsiUrl  = "$PmRelease/PresentMon-$PresentMonVersion.msi"
if (-not $SkipTelemetry) {
    try {
        $probeV = & curl.exe -I -s -o NUL -w "%{http_code}" -L "$PmRelease/PresentMon-v$PresentMonVersion.msi"
        if ($probeV -eq "200") {
            $pmMsiName = "PresentMon-v$PresentMonVersion.msi"
            $pmMsiUrl  = "$PmRelease/PresentMon-v$PresentMonVersion.msi"
        }
    }
    # Best-effort probe: fallback to un-prefixed asset if probe fails.
    catch { }
}

$LhsCacheFiles = [ordered]@{
    "LibreHardwareService.msi" = "$LhsRelease/LibreHardwareService.msi"
    "LHS-LICENSE.txt"          = "https://raw.githubusercontent.com/epinter/LibreHardwareService/main/LICENSE"
}
$PmCacheFiles = [ordered]@{
    $pmMsiName                             = $pmMsiUrl
    "PresentMon-$PresentMonVersion-x64.exe" = "$PmRelease/PresentMon-$PresentMonVersion-x64.exe"
    "PresentMon-LICENSE.txt"               = "https://raw.githubusercontent.com/GameTechDev/PresentMon/main/LICENSE.txt"
}

function Get-Download([string]$Url, [string]$Dest) {
    if (Test-Path -LiteralPath $Dest) {
        if ((Get-Item -LiteralPath $Dest).Length -gt 0) { Write-Host "  cached: $(Split-Path $Dest -Leaf)"; return }
        Remove-Item -LiteralPath $Dest -Force
    }
    Write-Host "  downloading $(Split-Path $Dest -Leaf)..."
    # --retry-all-errors makes --retry cover HTTP 5xx too. Without it --retry
    # only covers transport errors, and one transient CDN 504 killed a whole
    # release run (PresentMon's MSI, 2026-09-14) because the download has no
    # other retry.
    & curl.exe -f -L -sS --retry 5 --retry-all-errors --retry-delay 3 -o "$Dest" "$Url"
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $Dest)) {
        if (Test-Path -LiteralPath $Dest) { Remove-Item -LiteralPath $Dest -Force }
        throw "Download failed: $Url"
    }
}

# --- 1. Publish the app (single-file, self-contained, R2R, no PDBs) ---
Write-Host "Publishing ModernWigiDash.App (single-file, self-contained)..."
$publishOut = Join-Path $Staging "publish"
if (Test-Path $Staging) { Remove-Item $Staging -Recurse -Force }
New-Item -ItemType Directory -Path $Staging -Force | Out-Null
$publishArgs = @(
    "-c", "Release", "-r", "win-x64", "--self-contained", "-o", $publishOut,
    "-p:PublishSingleFile=true", "-p:PublishReadyToRun=true",
    "-p:IncludeNativeLibrariesForSelfExtract=true", "-p:EnableCompressionInSingleFile=true",
    "-p:DebugType=None", "-p:DebugSymbols=false"
)
if (-not [string]::IsNullOrWhiteSpace($Version)) {
    $fileVer = ($Version -split '[-+]')[0]
    $publishArgs += "-p:InformationalVersion=$Version"
    $publishArgs += "-p:IncludeSourceRevisionInInformationalVersion=false"
    # The csproj pins <Version>0.0.0</Version> so dev builds parse as
    # unversioned (AppVersion -> IsDevBuild -> updater off); that also pins
    # the Windows FileVersion resource to 0.0.0. Stamp it explicitly so
    # release exes show the real version in Explorer's Details tab.
    $publishArgs += "-p:FileVersion=$fileVer"
}
& dotnet publish (Join-Path $Root "ModernWigiDash.App\ModernWigiDash.App.csproj") @publishArgs | Out-Null
if ($LASTEXITCODE -ne 0) { throw "dotnet publish failed with exit code $LASTEXITCODE" }
if (-not [string]::IsNullOrWhiteSpace($Version)) {
    # Enforce the stamp: a missing FileVersion (csproj 0.0.0) shipped once
    # as a silent regression. Fail the build instead of the eyeball pass.
    $fileVersion = (Get-Item (Join-Path $publishOut "ModernWigiDash.App.exe")).VersionInfo.FileVersion
    if ($fileVersion -ne $fileVer) { throw "Version stamp check failed: exe FileVersion is '$fileVersion', expected '$fileVer'" }
}

# --- 2. Assemble the zip root ---
New-Item -ItemType Directory -Path $ZipDir -Force | Out-Null

# App payload: the single-file exe + the Resources folder (fonts, theme, icons)
Copy-Item (Join-Path $publishOut "ModernWigiDash.App.exe") $ZipDir
Copy-Item (Join-Path $publishOut "Resources") (Join-Path $ZipDir "Resources") -Recurse

# --- 3. Telemetry bundle (unless skipped) ---
if (-not $SkipTelemetry) {
    Write-Host "Downloading telemetry installers + licenses..."
    $lhsCacheDir = Join-Path $CacheDir "lhs-$LhsVersion"
    $pmCacheDir  = Join-Path $CacheDir "pm-$PresentMonVersion"
    New-Item -ItemType Directory -Path $lhsCacheDir, $pmCacheDir -Force | Out-Null
    $lhsDir = Join-Path $ZipDir "telemetry\LibreHardwareService"
    $pmDir  = Join-Path $ZipDir "telemetry\PresentMon"
    $licDir = Join-Path $ZipDir "telemetry\third-party-licenses"
    New-Item -ItemType Directory -Path $lhsDir, $pmDir, $licDir -Force | Out-Null

    foreach ($name in $LhsCacheFiles.Keys) {
        Get-Download -Url $LhsCacheFiles[$name] -Dest (Join-Path $lhsCacheDir $name)
    }
    foreach ($name in $PmCacheFiles.Keys) {
        Get-Download -Url $PmCacheFiles[$name] -Dest (Join-Path $pmCacheDir $name)
    }

    Copy-Item (Join-Path $lhsCacheDir "LibreHardwareService.msi") $lhsDir
    Copy-Item (Join-Path $pmCacheDir $pmMsiName) $pmDir
    Copy-Item (Join-Path $pmCacheDir "PresentMon-$PresentMonVersion-x64.exe") $pmDir
    Copy-Item (Join-Path $lhsCacheDir "LHS-LICENSE.txt") $lhsDir
    Copy-Item (Join-Path $pmCacheDir "PresentMon-LICENSE.txt") $pmDir
    Copy-Item (Join-Path $lhsCacheDir "LHS-LICENSE.txt") (Join-Path $licDir "LHS-LICENSE.txt")
    Copy-Item (Join-Path $pmCacheDir "PresentMon-LICENSE.txt") (Join-Path $licDir "PresentMon-LICENSE.txt")

    $notices = @"
ModernWigiDash redistributes the following third-party components:

1. LibreHardwareService  v$LhsVersion
   License: MPL-2.0
   Source:  https://github.com/epinter/LibreHardwareService
   Files:   LibreHardwareService.msi, LHS-LICENSE.txt (in LibreHardwareService/)

2. PresentMon Service    v$PresentMonVersion
   License: MIT
   Source:  https://github.com/GameTechDev/PresentMon
   Files:   $pmMsiName, PresentMon-$PresentMonVersion-x64.exe,
            PresentMon-LICENSE.txt (in PresentMon/)

Full license texts are included next to each component and in this folder.
MPL-2.0 requires that corresponding source be made available; both components'
source is public at the URLs above.
"@
[System.IO.File]::WriteAllText((Join-Path $licDir "NOTICES.txt"), $notices, [System.Text.UTF8Encoding]::new($false))
[System.IO.File]::WriteAllText(
    (Join-Path $licDir "telemetry-versions.txt"),
    "LibreHardwareService=$LhsVersion`r`nPresentMon=$PresentMonVersion`r`n",
    [System.Text.UTF8Encoding]::new($false))
}

# --- 4. Templates ---
$readme = Get-Content (Join-Path $ReleaseDir "README.txt") -Raw -Encoding UTF8
if (-not [string]::IsNullOrWhiteSpace($Version)) {
    # Stamp the version into the user-facing doc so the zip is self-describing.
    # (Match on the ASCII prefix so the em-dash in the template never matters.
    # The instance Replace's third argument is the COUNT; the static
    # Regex.Replace's fourth argument is RegexOptions, so the old call passed 1
    # there and silently replaced every occurrence, version-stamping the
    # uninstall paths too.)
    $readme = ([regex]"ModernWigiDash ").Replace($readme, "ModernWigiDash v$Version ", 1)
    $readme = $readme -replace "== Quick Start \(3 steps\) ==",
        "== Version ==`r`n`r`n  This is release v$Version.`r`n`r`n== Quick Start (3 steps) =="
}
[System.IO.File]::WriteAllText((Join-Path $ZipDir "README.txt"), $readme, [System.Text.UTF8Encoding]::new($false))
Copy-Item (Join-Path $ReleaseDir "setup-telemetry.bat") $ZipDir
Copy-Item (Join-Path $Root "LICENSE") (Join-Path $ZipDir "LICENSE-ModernWigiDash.txt")

# --- 5. Zip (root folder included inside) ---
Write-Host "Zipping..."
if ($Clean) { Get-ChildItem -Path $Root -Filter 'ModernWigiDash-*.zip' -File | Remove-Item -Force }
if (Test-Path $ZipPath) { Remove-Item $ZipPath -Force }
Compress-Archive -Path $ZipDir -DestinationPath $ZipPath
if (-not (Test-Path $ZipPath)) { throw "Zip creation failed" }

# --- 5b. Slim app-only zip (updater payload: exe + Resources + docs) ---
# The zip's root folder is named like the full zip's ("ModernWigiDash-win-x64")
# because the in-app updater's extraction resolves the exe at that fixed path.
Write-Host "Building app-only slim zip..."
$SlimDir = Join-Path $Staging "slim"
New-Item -ItemType Directory -Path $SlimDir -Force | Out-Null
$SlimPayload = Join-Path $SlimDir "ModernWigiDash-win-x64"
New-Item -ItemType Directory -Path $SlimPayload -Force | Out-Null
Copy-Item (Join-Path $publishOut "ModernWigiDash.App.exe") $SlimPayload
Copy-Item (Join-Path $publishOut "Resources") (Join-Path $SlimPayload "Resources") -Recurse
[System.IO.File]::WriteAllText((Join-Path $SlimPayload "README.txt"), $readme, [System.Text.UTF8Encoding]::new($false))
Copy-Item (Join-Path $Root "LICENSE") (Join-Path $SlimPayload "LICENSE-ModernWigiDash.txt")

$SlimZipPath = if ([string]::IsNullOrWhiteSpace($Version)) { Join-Path $Root "ModernWigiDash-app-only-win-x64.zip" } else { Join-Path $Root "ModernWigiDash-v$Version-app-only.zip" }
if (Test-Path $SlimZipPath) { Remove-Item $SlimZipPath -Force }
Compress-Archive -Path $SlimPayload -DestinationPath $SlimZipPath
if (-not (Test-Path $SlimZipPath)) { throw "Slim zip creation failed" }

# --- 5c. Artifact shape: the shippable full bundle carries the telemetry set ---
# Both zips hold the same self-contained exe; the full bundle's extra ~218 MB IS
# the bundled telemetry installers (LibreHardwareService + PresentMon MSIs), so
# it lands near 3x the app-only zip. A payload without them is a dev artifact,
# not a release: the v0.7.0 release shipped a 105.9 MB "full bundle" within 1 KB
# of its own app-only zip and nothing failed. This check turns that into a build
# error instead of a bad release asset.
$fullBytes = (Get-Item $ZipPath).Length
$slimBytes = (Get-Item $SlimZipPath).Length
Write-Host ("Artifact sizes: full {0:N1} MB, app-only {1:N1} MB ({2:N2}x)" -f ($fullBytes / 1MB), ($slimBytes / 1MB), ($fullBytes / $slimBytes))
if ($SkipTelemetry) {
    Write-Host "WARNING: offline build (-SkipTelemetry). $OutputZip is a dev artifact with no telemetry installers; do not publish it as a release asset." -ForegroundColor Yellow
} else {
    $minRatio = 2.0
    $minFullBytes = 150MB
    if ($fullBytes -lt ($slimBytes * $minRatio) -or $fullBytes -lt $minFullBytes) {
        $message = ("Release artifact check failed: the full bundle is {0:N1} MB against an app-only zip of {1:N1} MB. " +
            "The shippable full bundle adds the bundled telemetry installers (LibreHardwareService + PresentMon, ~218 MB) " +
            "to the same exe, so it must be at least {2:N1}x the app-only zip and at least {3:N0} MB. " +
            "A payload without them is a dev artifact: check that the telemetry block ran (-SkipTelemetry off) and that " +
            "the full zip was built from its own staging folder.") -f ($fullBytes / 1MB), ($slimBytes / 1MB), $minRatio, ($minFullBytes / 1MB)
        throw $message
    }
}

Write-Host ""
Write-Host "Built $SlimZipPath"

# --- 5d. Unpack and smoke-verify release artifacts in sandbox ---
Write-Host "Verifying release package integrity in sandbox..."
$smokeDir = Join-Path $Staging "smoke-verify"
if (Test-Path $smokeDir) { Remove-Item $smokeDir -Recurse -Force }
New-Item -ItemType Directory -Path $smokeDir -Force | Out-Null

Expand-Archive -LiteralPath $ZipPath -DestinationPath $smokeDir -Force
$unpackedExe = Join-Path $smokeDir "ModernWigiDash-win-x64\ModernWigiDash.App.exe"
if (-not (Test-Path $unpackedExe)) {
    throw "Release package verification failed: ModernWigiDash.App.exe missing from unpacked full zip!"
}

$unpackedVersion = (Get-Item $unpackedExe).VersionInfo.FileVersion
if (-not [string]::IsNullOrWhiteSpace($fileVer) -and $unpackedVersion -ne $fileVer) {
    throw "Release package verification failed: unpacked exe FileVersion is '$unpackedVersion', expected '$fileVer'"
}

$unpackedRoot = Join-Path $smokeDir "ModernWigiDash-win-x64"
$unpackedResources = Join-Path $unpackedRoot "Resources"
$unpackedReadme = Join-Path $unpackedRoot "README.txt"
$unpackedLicense = Join-Path $unpackedRoot "LICENSE-ModernWigiDash.txt"
if (-not (Test-Path $unpackedResources) -or -not (Test-Path $unpackedReadme) -or -not (Test-Path $unpackedLicense)) {
    throw "Release package verification failed: Resources, README.txt, or LICENSE-ModernWigiDash.txt missing from unpacked full zip!"
}

if (-not $SkipTelemetry) {
    $expectedTelemetryPaths = @(
        (Join-Path $unpackedRoot "setup-telemetry.bat"),
        (Join-Path $unpackedRoot "telemetry\LibreHardwareService\LibreHardwareService.msi"),
        (Join-Path $unpackedRoot "telemetry\LibreHardwareService\LHS-LICENSE.txt"),
        (Join-Path $unpackedRoot "telemetry\PresentMon\$pmMsiName"),
        (Join-Path $unpackedRoot "telemetry\PresentMon\PresentMon-$PresentMonVersion-x64.exe"),
        (Join-Path $unpackedRoot "telemetry\PresentMon\PresentMon-LICENSE.txt"),
        (Join-Path $unpackedRoot "telemetry\third-party-licenses\NOTICES.txt"),
        (Join-Path $unpackedRoot "telemetry\third-party-licenses\telemetry-versions.txt"),
        (Join-Path $unpackedRoot "telemetry\third-party-licenses\LHS-LICENSE.txt"),
        (Join-Path $unpackedRoot "telemetry\third-party-licenses\PresentMon-LICENSE.txt")
    )
    foreach ($expectedPath in $expectedTelemetryPaths) {
        if (-not (Test-Path $expectedPath)) {
            throw "Release package verification failed: expected telemetry asset missing from unpacked full zip: $expectedPath"
        }
    }
}

Remove-Item $smokeDir -Recurse -Force

$smokeSlimDir = Join-Path $Staging "smoke-verify-slim"
if (Test-Path $smokeSlimDir) { Remove-Item $smokeSlimDir -Recurse -Force }
New-Item -ItemType Directory -Path $smokeSlimDir -Force | Out-Null

Expand-Archive -LiteralPath $SlimZipPath -DestinationPath $smokeSlimDir -Force
$slimExe = Join-Path $smokeSlimDir "ModernWigiDash-win-x64\ModernWigiDash.App.exe"
if (-not (Test-Path $slimExe)) {
    throw "Release package verification failed: ModernWigiDash.App.exe missing from unpacked app-only zip!"
}
$slimVersion = (Get-Item $slimExe).VersionInfo.FileVersion
if (-not [string]::IsNullOrWhiteSpace($fileVer) -and $slimVersion -ne $fileVer) {
    throw "Release package verification failed: unpacked app-only exe FileVersion is '$slimVersion', expected '$fileVer'"
}
foreach ($relPath in @("Resources", "README.txt", "LICENSE-ModernWigiDash.txt")) {
    $fullRel = Join-Path $smokeSlimDir "ModernWigiDash-win-x64\$relPath"
    if (-not (Test-Path $fullRel)) {
        throw "Release package verification failed: $relPath missing from unpacked app-only zip!"
    }
}
Remove-Item $smokeSlimDir -Recurse -Force
Write-Host "Release package sandbox smoke verification PASSED." -ForegroundColor Green

# --- 6. Contents manifest + size ---
Write-Host ""
Write-Host "Built $ZipPath"
Get-ChildItem $ZipDir -Recurse -File | ForEach-Object {
    "{0,12:N0}  {1}" -f $_.Length, $_.FullName.Substring($ZipDir.Length + 1)
}
Write-Host ""
Write-Host ("Zip size: {0:N1} MB" -f ((Get-Item $ZipPath).Length / 1MB))
