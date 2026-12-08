<#
.SYNOPSIS
    Hermes Agent - Second Brain Edition (one-line installer for Windows).

.DESCRIPTION
    Clones (or fast-forwards) the Second Brain fork into
    $env:HERMES_HOME\hermes-agent (default %LOCALAPPDATA%\hermes\hermes-agent),
    bootstraps the core Hermes install from that same checkout when `hermes` is
    not present yet, then runs setup-secondbrain.ps1. No WSL, no bash.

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
    [string]$Branch = 'main',
    # Hermes data dir. Defaults to $env:HERMES_HOME, then %LOCALAPPDATA%\hermes
    # -- the same resolution scripts/install.ps1 uses. Pass -HermesHome 'D:\Hermes'
    # to keep the checkout and all data on another drive.
    [string]$HermesHome = ''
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

if (-not $HermesHome) {
    if ($env:HERMES_HOME) { $HermesHome = $env:HERMES_HOME }
    elseif ($env:LOCALAPPDATA) { $HermesHome = Join-Path $env:LOCALAPPDATA 'hermes' }
    else { $HermesHome = Join-Path $HOME '.hermes' }
}
$HermesHome = [System.IO.Path]::GetFullPath([System.Environment]::ExpandEnvironmentVariables($HermesHome))
$target = Join-Path $HermesHome 'hermes-agent'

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

New-Item -ItemType Directory -Force -Path $HermesHome | Out-Null
Write-Note "Hermes home: $HermesHome"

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

# ── Core bootstrap ────────────────────────────────────────────────────────
# Installing the core from THIS checkout is not a convenience: scripts/install.ps1
# clones NousResearch upstream whenever its $InstallDir is empty, which would put
# a checkout in place that has no scripts/second-brain and no setup-secondbrain.ps1.
# Pointing both -InstallDir and -HermesHome at what we just cloned keeps the fork
# as the working tree, so `hermes update` keeps following the Second Brain branch.
function Resolve-HermesCli {
    $cmd = Get-Command hermes -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $candidates = @(
        (Join-Path $HermesHome 'bin\hermes.exe'),
        (Join-Path $HermesHome 'bin\hermes'),
        (Join-Path $target 'venv\Scripts\hermes.exe'),
        (Join-Path $target '.venv\Scripts\hermes.exe')
    )
    foreach ($c in $candidates) {
        if ($c -and (Test-Path -LiteralPath $c -PathType Leaf)) { return $c }
    }
    return $null
}

if (-not (Resolve-HermesCli)) {
    $coreInstaller = Join-Path (Join-Path $target 'scripts') 'install.ps1'
    if (-not (Test-Path -LiteralPath $coreInstaller)) {
        Write-Fail "Core installer missing from the checkout: $coreInstaller"
        exit 1
    }
    Write-Note 'Hermes core is not installed yet - provisioning it from this checkout'
    $hostExe = (Get-Process -Id $PID).Path
    # -ExecutionPolicy exists on Windows PowerShell only; pwsh rejects it on
    # POSIX, so build the argv instead of hardcoding both flags.
    $coreArgs = @('-NoProfile', '-File', $coreInstaller, '-HermesHome', $HermesHome, '-InstallDir', $target, '-NonInteractive')
    if ((Split-Path -Leaf $hostExe) -match '^powershell') {
        $coreArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass') + $coreArgs[1..($coreArgs.Count - 1)]
    }
    & $hostExe @coreArgs
    if ($LASTEXITCODE -ne 0) {
        Write-Fail "Core install failed (exit $LASTEXITCODE)"
        exit $LASTEXITCODE
    }
    Write-Ok 'Hermes core installed'
}

$setup = Join-Path $target 'setup-secondbrain.ps1'
if (-not (Test-Path -LiteralPath $setup)) {
    Write-Fail "setup-secondbrain.ps1 missing in $target"
    exit 1
}

$setupArgs = @('-NoProfile', '-File', $setup, '-RepoPath', $target, '-HermesHome', $HermesHome)
if ($VaultPath) { $setupArgs += @('-VaultPath', $VaultPath) }
if ($SkipVenv) { $setupArgs += '-SkipVenv' }
if ($SkipCron) { $setupArgs += '-SkipCron' }

# Same host that is running this script, not a hardcoded powershell.exe: the
# installer is routinely launched from pwsh 7, and Windows ARM64 images can ship
# without Windows PowerShell at all.
$wizardHost = (Get-Process -Id $PID).Path
$wizardArgs = $setupArgs
if ((Split-Path -Leaf $wizardHost) -match '^powershell') {
    $wizardArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass') + $setupArgs[1..($setupArgs.Count - 1)]
}

Write-Note 'Running the setup wizard...'
& $wizardHost @wizardArgs
$code = $LASTEXITCODE
if ($null -eq $code) { $code = 0 }
if ($code -ne 0) {
    Write-Fail "Setup wizard exited with code $code"
    exit $code
}
Write-Ok 'Done.'
