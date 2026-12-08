<#
.SYNOPSIS
    Hermes Agent - Second Brain Edition (one-line installer for Windows).

.DESCRIPTION
    Clones (or fast-forwards) the Second Brain fork into
    %USERPROFILE%\.hermes\hermes-agent and runs setup-secondbrain.ps1.
    No WSL, no bash required for the install itself.

.PARAMETER VaultPath
    Vault directory passed through to the wizard.

.PARAMETER SkipCron
    Build the environment only; skip cron registration.

.PARAMETER SkipVenv
    Reuse the existing venv.

.EXAMPLE
    irm https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.ps1 | iex

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\install-secondbrain.ps1 -VaultPath 'D:\Brain\vault'
#>
#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$VaultPath = '',
    [switch]$SkipVenv,
    [switch]$SkipCron,
    [string]$Branch = 'main'
)

$ErrorActionPreference = 'Stop'

function Write-Ok   { param([string]$Text) Write-Host "  OK    $Text" -ForegroundColor Green }
function Write-Note { param([string]$Text) Write-Host "  -->   $Text" -ForegroundColor Cyan }
function Write-Warn { param([string]$Text) Write-Host "  WARN  $Text" -ForegroundColor Yellow }
function Write-Fail { param([string]$Text) Write-Host "  FAIL  $Text" -ForegroundColor Red }

if (-not ($PSVersionTable.PSVersion.Major -ge 5)) {
    Write-Fail 'PowerShell 5.1 or newer is required.'
    exit 1
}
if ($env:OS -ne 'Windows_NT') {
    Write-Fail 'This installer is for Windows. On Linux/macOS run:'
    Write-Host '    curl -fsSL https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.sh | bash' -ForegroundColor Yellow
    exit 1
}

$repoUrl = 'https://github.com/ahlfs/hermes-agent.git'
$target = Join-Path $HOME '.hermes\hermes-agent'

Write-Host ''
Write-Host '  +------------------------------------------------------------+' -ForegroundColor Cyan
Write-Host '  |   Hermes Agent - Second Brain Edition (Windows installer)   |' -ForegroundColor Cyan
Write-Host '  +------------------------------------------------------------+' -ForegroundColor Cyan
Write-Host ''

$git = Get-Command git -ErrorAction SilentlyContinue
if (-not $git) {
    Write-Fail 'git not found.'
    Write-Note 'Install Git for Windows (it also provides the bash Hermes uses):'
    Write-Host '    winget install --id Git.Git' -ForegroundColor Yellow
    Write-Host '  Then open a NEW terminal and re-run this installer.' -ForegroundColor Yellow
    exit 1
}

New-Item -ItemType Directory -Force -Path (Join-Path $HOME '.hermes') | Out-Null

if (Test-Path -LiteralPath (Join-Path $target '.git')) {
    Write-Note "Existing checkout found - updating $target"
    & $git.Source -C $target remote set-url origin $repoUrl 2>$null
    & $git.Source -C $target fetch origin
    if ($LASTEXITCODE -ne 0) { throw "git fetch failed in $target" }
    & $git.Source -C $target checkout -B $Branch "origin/$Branch"
    if ($LASTEXITCODE -ne 0) { throw "git checkout $Branch failed in $target" }
} else {
    Write-Note "Cloning $repoUrl -> $target"
    & $git.Source clone $repoUrl $target
    if ($LASTEXITCODE -ne 0) { throw "git clone failed" }
    & $git.Source -C $target checkout $Branch 2>$null
}
Write-Ok "Repository ready: $target"

$setup = Join-Path $target 'setup-secondbrain.ps1'
if (-not (Test-Path -LiteralPath $setup)) {
    Write-Fail "setup-secondbrain.ps1 missing in $target"
    exit 1
}

$setupArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $setup, '-RepoPath', $target)
if ($VaultPath) { $setupArgs += @('-VaultPath', $VaultPath) }
if ($SkipVenv) { $setupArgs += '-SkipVenv' }
if ($SkipCron) { $setupArgs += '-SkipCron' }

Write-Note 'Running the setup wizard...'
& powershell.exe @setupArgs
$code = $LASTEXITCODE
if ($null -eq $code) { $code = 0 }
if ($code -ne 0) {
    Write-Fail "Setup wizard exited with code $code"
    exit $code
}
Write-Ok 'Done.'
