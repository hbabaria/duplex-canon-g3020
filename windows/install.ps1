<#
.SYNOPSIS
    Builds Duplex Helper and installs it for the current user, with a Start menu shortcut.

.DESCRIPTION
    Needs the .NET 10 SDK (install it with: winget install Microsoft.DotNet.SDK.10).
    Installs to %LOCALAPPDATA%\Programs\Duplex Helper. No administrator rights needed.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File install.ps1
    powershell -ExecutionPolicy Bypass -File install.ps1 -DesktopShortcut
    powershell -ExecutionPolicy Bypass -File install.ps1 -Uninstall
#>
param(
    [switch]$DesktopShortcut,
    [switch]$Uninstall
)

$ErrorActionPreference = 'Stop'
$AppName = 'Duplex Helper'
$InstallDir = Join-Path $env:LOCALAPPDATA "Programs\$AppName"
$StartMenuLink = Join-Path ([Environment]::GetFolderPath('Programs')) "$AppName.lnk"
$DesktopLink = Join-Path ([Environment]::GetFolderPath('Desktop')) "$AppName.lnk"
$Exe = Join-Path $InstallDir 'DuplexHelper.exe'

function Stop-RunningApp {
    Get-Process -Name 'DuplexHelper' -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Milliseconds 500
}

if ($Uninstall) {
    Stop-RunningApp
    Remove-Item $InstallDir -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item $StartMenuLink, $DesktopLink -Force -ErrorAction SilentlyContinue
    Write-Host "$AppName has been removed. Your settings are in $env:APPDATA\DuplexHelper (delete that folder to forget them)."
    exit 0
}

# 1. Check for the .NET 10 SDK.
$sdks = & dotnet --list-sdks 2>$null
if (-not ($sdks -match '^10\.')) {
    Write-Host "The .NET 10 SDK is needed to build $AppName." -ForegroundColor Yellow
    Write-Host "Install it with:  winget install Microsoft.DotNet.SDK.10"
    Write-Host "or from https://dotnet.microsoft.com/download/dotnet/10.0 , then open a new PowerShell window and run this script again."
    exit 1
}

# 2. Build a standalone copy.
$project = Join-Path $PSScriptRoot 'src\DuplexHelper\DuplexHelper.csproj'
$publishDir = Join-Path $PSScriptRoot 'publish'
$arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'win-arm64' } else { 'win-x64' }
Write-Host "Building $AppName ($arch)..."
& dotnet publish $project -c Release -r $arch --self-contained true `
    -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -p:EnableCompressionInSingleFile=true `
    -o $publishDir --nologo
if ($LASTEXITCODE -ne 0) { Write-Host 'The build failed. See the messages above.' -ForegroundColor Red; exit 1 }

# 3. Copy it into place.
Stop-RunningApp
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
Copy-Item (Join-Path $publishDir 'DuplexHelper.exe') $Exe -Force

# 4. Shortcuts.
$shell = New-Object -ComObject WScript.Shell
$links = @($StartMenuLink)
if ($DesktopShortcut) { $links += $DesktopLink }
foreach ($path in $links) {
    $link = $shell.CreateShortcut($path)
    $link.TargetPath = $Exe
    $link.WorkingDirectory = $InstallDir
    $link.Description = 'Print on both sides, one side at a time'
    $link.Save()
}

Write-Host ''
Write-Host "$AppName is installed in $InstallDir" -ForegroundColor Green
Write-Host "Open it from the Start menu (search for ""$AppName"")."
