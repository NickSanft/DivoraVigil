# P1 (plan 01): install the Divora Vigil toolchain with pinned versions.
# Run it in an ordinary (unelevated) PowerShell; Windows asks for admin rights (UAC) for
# Node.js, GitHub CLI and the Visual Studio Build Tools. Safe to rerun: winget skips what is installed.
#
#   Node.js LTS   26.15.1   https://nodejs.org/dist/v26.15.1/node-v26.15.1-x64.msi                 (MIT)
#   GitHub CLI    2.108.0   https://github.com/cli/cli/releases/download/v2.108.0/...msi           (MIT)
#   VS 2022 Build Tools 17.14.47, "Desktop development with C++" + recommended (Windows 11 SDK),
#                           https://download.microsoft.com/.../vs_BuildTools.exe, about 7 GB       (Microsoft licence)
#   rustup        1.29.3    https://static.rust-lang.org/rustup/archive/1.29.3/...rustup-init.exe  (Apache-2.0 or MIT)
#                           then the stable x86_64-pc-windows-msvc toolchain, about 250 MB
#   pnpm          12.18.0   from the npm registry, into %APPDATA%\npm                               (MIT)

$ErrorActionPreference = 'Continue'
$log = Join-Path $PSScriptRoot '..\toolchain-install.log'
Start-Transcript -Path $log -Append | Out-Null
$results = [ordered]@{}

function Install-Pinned([string]$Id, [string]$Version, [string[]]$Extra) {
    Write-Host "`n=== $Id $Version" -ForegroundColor Cyan
    $wingetArgs = @('install', '--id', $Id, '--exact', '--source', 'winget', '--version', $Version,
                    '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity') + $Extra
    & winget @wingetArgs
    $results[$Id] = $LASTEXITCODE
    Write-Host "exit code: $LASTEXITCODE"
}

Install-Pinned 'OpenJS.NodeJS.LTS' '26.15.1' @('--silent')
Install-Pinned 'GitHub.cli' '2.108.0' @('--silent')
Install-Pinned 'Microsoft.VisualStudio.2022.BuildTools' '17.14.47' @('--override',
    '--passive --wait --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended')
Install-Pinned 'Rustlang.Rustup' '1.29.3' @('--silent')

# Rust: make sure the stable MSVC toolchain is the default (rustup installs it if missing).
$rustup = Join-Path $env:USERPROFILE '.cargo\bin\rustup.exe'
if (Test-Path $rustup) {
    Write-Host "`n=== rustup default stable" -ForegroundColor Cyan
    & $rustup default stable-x86_64-pc-windows-msvc
    $results['rust-stable'] = $LASTEXITCODE
} else {
    $results['rust-stable'] = 'rustup.exe not found'
}

# pnpm: Node 26 ships no Corepack, so install the pinned pnpm globally (plan 01, P1).
$npm = 'C:\Program Files\nodejs\npm.cmd'
if (Test-Path $npm) {
    Write-Host "`n=== pnpm 12.18.0" -ForegroundColor Cyan
    & $npm install --global pnpm@12.18.0
    $results['pnpm'] = $LASTEXITCODE
} else {
    $results['pnpm'] = 'npm.cmd not found'
}

Write-Host "`n=== Summary (0 = ok; winget -1978335189 = already installed; 3010 = restart needed)" -ForegroundColor Cyan
$results.GetEnumerator() | ForEach-Object { '{0,-42} {1}' -f $_.Key, $_.Value }
Write-Host 'TOOLCHAIN-INSTALL-DONE'
Stop-Transcript | Out-Null
