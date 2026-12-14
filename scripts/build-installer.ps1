<#
.SYNOPSIS
    Build the Fire Windows installer (Inno Setup), sourcing all product metadata from product.json.

.DESCRIPTION
    product.json is the single source of truth for the product name, version, publisher, etc.
    This script:
      1. Reads product.json.
      2. Regenerates assets\fire.ico from assets\icon.png with ImageMagick (the one icon source).
      3. Builds fire.exe, fire-cli.exe (Asset Check's image checker), fire_shellext.dll (the
         Explorer thumbnail provider) and fire-update.exe (the updater) in release (build.rs reads
         the same product.json, so the binaries report its version and fire.exe embeds its values).
      4. Writes installer\product.generated.iss with #define directives for the Inno script.
      5. Compiles installer\fire.iss with ISCC into dist\, under the name every release carries
         for the updater (product.json's update.asset, e.g. dist\Fire-setup-windows-x64.exe).
      6. Writes its SHA-256 beside it (<asset>.sha256). Upload both to the GitHub release:
         installed copies of Fire update themselves from them.

    Bump the version (or any field) in product.json, re-run this script, and it flows everywhere.

.PARAMETER SkipBuild
    Skip the cargo release build (use the already-built target\release\fire.exe, fire-cli.exe,
    fire_shellext.dll and fire-update.exe).

.PARAMETER SkipIcon
    Skip regenerating fire.ico from icon.png.

.EXAMPLE
    pwsh scripts\build-installer.ps1
#>
[CmdletBinding()]
param(
    [switch] $SkipBuild,
    [switch] $SkipIcon
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# --- paths -------------------------------------------------------------------
$RepoRoot     = Split-Path -Parent $PSScriptRoot
$ProductJson  = Join-Path $RepoRoot 'product.json'
$IconPng      = Join-Path $RepoRoot 'assets\icon.png'
$IconIco      = Join-Path $RepoRoot 'assets\fire.ico'
$IssScript    = Join-Path $RepoRoot 'installer\fire.iss'
$GeneratedIss = Join-Path $RepoRoot 'installer\product.generated.iss'
$ExePath      = Join-Path $RepoRoot 'target\release\fire.exe'
$CliPath      = Join-Path $RepoRoot 'target\release\fire-cli.exe'
$ShellExtPath = Join-Path $RepoRoot 'target\release\fire_shellext.dll'
$UpdaterPath  = Join-Path $RepoRoot 'target\release\fire-update.exe'
$DistDir      = Join-Path $RepoRoot 'dist'

function Write-Step($msg) { Write-Host "==> $msg" -ForegroundColor Cyan }

# --- 1. read product.json ----------------------------------------------------
Write-Step "Reading product.json"
if (-not (Test-Path $ProductJson)) { throw "product.json not found at $ProductJson" }
$product = Get-Content -Raw -LiteralPath $ProductJson | ConvertFrom-Json

# Check property existence before access (Set-StrictMode would throw on a missing property).
$names = $product.PSObject.Properties.Name
$missing = foreach ($field in 'productName','version','publisher','copyright','homepage') {
    if (($names -notcontains $field) -or [string]::IsNullOrWhiteSpace([string]$product.$field)) { $field }
}
if ($missing) { throw "product.json is missing required field(s): $($missing -join ', ')" }
# The installer every release carries for the updater (fire-update reads the same field).
if (($names -notcontains 'update') -or
    ($product.update.PSObject.Properties.Name -notcontains 'asset') -or
    [string]::IsNullOrWhiteSpace([string]$product.update.asset)) {
    throw "product.json is missing update.asset (the installer's name in every release)"
}
$ReleaseAsset = $product.update.asset
# ISCC adds ".exe" to OutputBaseFilename itself.
if (-not $ReleaseAsset.EndsWith('.exe')) { throw "product.json's update.asset must end in .exe: $ReleaseAsset" }
$OutputBase = $ReleaseAsset.Substring(0, $ReleaseAsset.Length - 4)
Write-Host "    $($product.productName) $($product.version) — $($product.publisher)"

# --- 2. regenerate fire.ico from icon.png ------------------------------------
if (-not $SkipIcon) {
    Write-Step "Generating fire.ico from icon.png (ImageMagick)"
    $magickCmd = Get-Command magick -ErrorAction SilentlyContinue
    if (-not $magickCmd) { $magickCmd = Get-Command magick.exe -ErrorAction SilentlyContinue }
    if (-not $magickCmd) { throw "ImageMagick 'magick' not found on PATH. Install it or pass -SkipIcon." }
    $magick = $magickCmd.Source
    if (-not (Test-Path $IconPng)) { throw "Icon source not found at $IconPng" }
    & $magick $IconPng -background none -define icon:auto-resize=256,128,64,48,32,16 $IconIco
    if ($LASTEXITCODE -ne 0) { throw "magick failed to build fire.ico (exit $LASTEXITCODE)" }
    Write-Host "    Wrote $IconIco"
} else {
    Write-Step "Skipping icon regeneration (-SkipIcon)"
}

# --- 3. build the release exe ------------------------------------------------
if (-not $SkipBuild) {
    Write-Step "Building fire.exe + fire-cli.exe + fire_shellext.dll + fire-update.exe (cargo build -p fire -p fire-cli -p fire-shellext -p fire-update --release)"
    & cargo build -p fire -p fire-cli -p fire-shellext -p fire-update --release
    if ($LASTEXITCODE -ne 0) { throw "cargo build failed (exit $LASTEXITCODE)" }
} else {
    Write-Step "Skipping cargo build (-SkipBuild)"
}
if (-not (Test-Path $ExePath)) { throw "Built exe not found at $ExePath (did the build run?)" }
if (-not (Test-Path $CliPath)) { throw "Built fire-cli not found at $CliPath (did the build run?)" }
if (-not (Test-Path $ShellExtPath)) { throw "Built thumbnail provider not found at $ShellExtPath (did the build run?)" }
if (-not (Test-Path $UpdaterPath)) { throw "Built updater not found at $UpdaterPath (did the build run?)" }

# --- 3b. verify the license notices are present ------------------------------
# fire.iss installs these alongside the exe. A statically-linked fire.exe carries code from ~160
# other projects whose licenses require their notices to travel with the binary, so shipping an
# installer without them is a compliance bug, not a cosmetic one. Fail here with a clear message
# rather than letting ISCC report a missing source file.
Write-Step "Verifying license notices"
# Paths are repo-relative: LICENSE is at the root, the two notice documents live under docs/.
$noticeFiles = 'LICENSE', 'docs\THIRD-PARTY-NOTICES.md', 'docs\CREDITS.md'
$absent = $noticeFiles | Where-Object { -not (Test-Path (Join-Path $RepoRoot $_)) }
if ($absent) { throw "Missing license file(s) the installer must ship: $($absent -join ', ')" }
$licenseTexts = @(Get-ChildItem -Path (Join-Path $RepoRoot 'licenses') -Filter '*.txt' -ErrorAction SilentlyContinue)
if ($licenseTexts.Count -eq 0) { throw "No license texts found in $RepoRoot\licenses\ (installer expects licenses\*.txt)" }
Write-Host "    $($noticeFiles.Count) notice files + $($licenseTexts.Count) license texts."

# --- 4. write the generated ISPP include -------------------------------------
Write-Step "Writing installer\product.generated.iss"
# Escape double quotes for ISPP string literals (doubled), so values with quotes survive.
function ConvertTo-IssString([string] $s) { '"' + ($s -replace '"', '""') + '"' }

# Each element is parenthesized: inside @(...) a bare `string + (expr)` is mis-parsed as two
# array elements (the `+` becomes a unary plus), which would split the directive from its value.
$lines = @(
    "; AUTO-GENERATED by scripts\build-installer.ps1 from product.json. Do not edit or commit.",
    ("#define MyAppName "      + (ConvertTo-IssString $product.productName)),
    ("#define MyAppVersion "   + (ConvertTo-IssString $product.version)),
    ("#define MyAppPublisher " + (ConvertTo-IssString $product.publisher)),
    ("#define MyAppURL "       + (ConvertTo-IssString $product.homepage)),
    ("#define MyAppCopyright " + (ConvertTo-IssString $product.copyright)),
    ("#define MyAppExe "       + (ConvertTo-IssString 'fire.exe')),
    ("#define MyExeSource "    + (ConvertTo-IssString $ExePath)),
    ("#define MyCliSource "    + (ConvertTo-IssString $CliPath)),
    ("#define MyShellExtSource " + (ConvertTo-IssString $ShellExtPath)),
    ("#define MyUpdaterSource " + (ConvertTo-IssString $UpdaterPath)),
    ("#define MyIconSource "   + (ConvertTo-IssString $IconIco)),
    ("#define MyOutputDir "    + (ConvertTo-IssString $DistDir)),
    ("#define MyOutputBase "   + (ConvertTo-IssString $OutputBase))
)
Set-Content -LiteralPath $GeneratedIss -Value ($lines -join "`r`n") -Encoding utf8

# --- 5. compile the installer ------------------------------------------------
Write-Step "Locating ISCC (Inno Setup compiler)"
$isccCmd = Get-Command iscc.exe -ErrorAction SilentlyContinue
$iscc = if ($isccCmd) { $isccCmd.Source } else { $null }
if (-not $iscc) {
    foreach ($c in @(
        "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
        "${env:ProgramFiles}\Inno Setup 6\ISCC.exe")) {
        if (Test-Path $c) { $iscc = $c; break }
    }
}
if (-not $iscc) { throw "ISCC.exe not found. Install Inno Setup 6 or add ISCC.exe to PATH." }
Write-Host "    $iscc"

New-Item -ItemType Directory -Force -Path $DistDir | Out-Null

Write-Step "Compiling installer\fire.iss"
& $iscc $IssScript
if ($LASTEXITCODE -ne 0) { throw "ISCC failed (exit $LASTEXITCODE)" }

$setup = Join-Path $DistDir $ReleaseAsset
if (-not (Test-Path $setup)) { throw "ISCC reported success but $setup is missing" }

# --- 6. its SHA-256 ----------------------------------------------------------
# Installed copies of Fire update themselves from the latest GitHub release (fire-update): they
# download <update.asset> from it by that fixed name, and check it against <update.asset>.sha256
# (sha256sum's format: "<hex>  <name>").
Write-Step "Writing $ReleaseAsset.sha256"
$hash = (Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash.ToLowerInvariant()
$sums = "$setup.sha256"
[IO.File]::WriteAllText($sums, "$hash  $ReleaseAsset`n")
Write-Host "    $hash"

Write-Host ""
Write-Step "Done"
Write-Host "    For the GitHub release, upload: $setup and $sums" -ForegroundColor Green
