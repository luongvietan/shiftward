<#
.SYNOPSIS
    Publish SHIFTWARD Windows Desktop and HTML5 WebGL2 builds to itch.io using butler.
.EXAMPLE
    .\tools\publish_itch.ps1 -Target "youruser/shiftward" -Version "0.4.0" -DryRun
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$Target,

    [string]$Version = "0.4.0",

    [switch]$DryRun,

    [switch]$IfChanged
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$WinDir = Join-Path $RepoRoot "builds\windows"
$WebDir = Join-Path $RepoRoot "builds\web"

if (-not (Get-Command butler -ErrorAction SilentlyContinue)) {
    throw "butler CLI not found in PATH. Install from https://itchio.itch.io/butler"
}

if (-not (Test-Path (Join-Path $WinDir "Shiftward.exe"))) {
    throw "Missing Windows build at $WinDir\Shiftward.exe. Re-export Windows Desktop preset first."
}
if (-not (Test-Path (Join-Path $WebDir "index.html"))) {
    throw "Missing HTML5 build at $WebDir\index.html. Re-export Web preset first."
}

$CommonFlags = @(
    "--userversion", $Version,
    "--ignore", "*.import",
    "--ignore", "*.pdb",
    "--ignore", "*.log"
)
if ($DryRun) { $CommonFlags += "--dry-run" }
if ($IfChanged) { $CommonFlags += "--if-changed" }

Write-Host ">>> Validating Windows build folder..."
butler validate $WinDir
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host ">>> Pushing Windows channel ($Target`:windows) v$Version..."
& butler push $WinDir "${Target}:windows" @CommonFlags
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host ">>> Pushing HTML5 WebGL2 channel ($Target`:html5) v$Version..."
& butler push $WebDir "${Target}:html5" @CommonFlags
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host ">>> itch.io butler push complete ($Version)."
