<#
.SYNOPSIS
    Hermes Agent - Second Brain Edition (native Windows setup wizard).

.DESCRIPTION
    Windows counterpart of ./setup-secondbrain.sh. Requires no WSL.

    What it does:
      1. Locates the Hermes CLI (PATH, %LOCALAPPDATA%\hermes\bin, venv\Scripts).
      2. Creates the isolated Second Brain venv with the Windows layout
         (<HermesHome>\venv-second-brain\Scripts\python.exe, where
         <HermesHome> defaults to %LOCALAPPDATA%\hermes).
      3. Installs requirements-second-brain.txt (faster-whisper, pypdf, OCR).
      4. Installs MEMORY.md / USER.md / SOUL.md templates and injects the
         detected Windows environment into MEMORY.md.
      5. Builds the Obsidian vault structure and writes OBSIDIAN_VAULT_DIR to
         <HermesHome>\.env (forward slashes: C:/Users/...).
      6. Registers the three cron jobs through `hermes cron`. The .sh pipeline
         runs under Git Bash, which the official Hermes installer provisions.

.PARAMETER VaultPath
    Vault directory. Default: %USERPROFILE%\obsidian\memo, or the value already
    stored as OBSIDIAN_VAULT_DIR in <HermesHome>\.env. Pass -VaultPath again with
    a different directory to move the vault: it overrides the stored value, the
    old vault is left untouched, and .env is backed up to .env.backup.

.PARAMETER SkipVenv
    Reuse the existing venv without reinstalling requirements.

.PARAMETER SkipCron
    Build the environment only; skip cron job registration.

.PARAMETER RepoPath
    Path to the hermes-agent checkout. Default: the folder containing this script.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-secondbrain.ps1

.EXAMPLE
    .\setup-secondbrain.ps1 -VaultPath 'D:\Brain\vault' -SkipCron
#>
#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$VaultPath = '',
    [switch]$SkipVenv,
    [switch]$SkipCron,
    [string]$RepoPath = '',
    # Hermes data dir (config.yaml, .env, memories/, scripts/). Defaults to
    # $env:HERMES_HOME, then %LOCALAPPDATA%\hermes on Windows -- the same
    # resolution the official installer uses. Pass -HermesHome 'D:\Hermes'
    # when Hermes was installed with -HermesHome on another drive.
    [string]$HermesHome = ''
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

# ── Output helpers ────────────────────────────────────────────────────────
function Write-Step { param([string]$Text) Write-Host ''; Write-Host "[$Text]" -ForegroundColor Cyan }
function Write-Ok   { param([string]$Text) Write-Host "  OK    $Text" -ForegroundColor Green }
function Write-Note { param([string]$Text) Write-Host "  -->   $Text" -ForegroundColor Cyan }
function Write-Warn { param([string]$Text) Write-Host "  WARN  $Text" -ForegroundColor Yellow }
function Write-Fail { param([string]$Text) Write-Host "  FAIL  $Text" -ForegroundColor Red }

function Write-TextFile {
    param([string]$Path, [string]$Content)
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
    }
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

function Read-TextFileUtf8 {
    param([string]$Path)
    return [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
}

# ── Locators ──────────────────────────────────────────────────────────────
function Resolve-HermesCli {
    $candidates = New-Object System.Collections.Generic.List[string]
    $cmd = Get-Command hermes -ErrorAction SilentlyContinue
    if ($cmd) { $candidates.Add($cmd.Source) | Out-Null }
    # $hermesHome is resolved before this runs; it points at the real data dir
    # (D:\Hermes, %LOCALAPPDATA%\hermes, ...), not a hardcoded ~\.hermes.
    if ($hermesHome) {
        $candidates.Add((Join-Path $hermesHome 'bin\hermes.exe')) | Out-Null
        $candidates.Add((Join-Path $hermesHome 'hermes-agent\venv\Scripts\hermes.exe')) | Out-Null
    }
    if ($RepoPath) {
        $candidates.Add((Join-Path $RepoPath 'venv\Scripts\hermes.exe')) | Out-Null
    }
    if ($env:LOCALAPPDATA) {
        $candidates.Add((Join-Path $env:LOCALAPPDATA 'hermes\bin\hermes.exe')) | Out-Null
    }
    $candidates.Add((Join-Path $HOME '.hermes\hermes-agent\venv\Scripts\hermes.exe')) | Out-Null
    $candidates.Add((Join-Path $HOME '.hermes\hermes-agent\.venv\Scripts\hermes.exe')) | Out-Null
    foreach ($c in $candidates) {
        if ($c -and (Test-Path -LiteralPath $c -PathType Leaf)) { return $c }
    }
    return $null
}

function Resolve-UV {
    $cmd = Get-Command uv -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    if ($env:LOCALAPPDATA) {
        $p = Join-Path $env:LOCALAPPDATA 'hermes\bin\uv.exe'
        if (Test-Path -LiteralPath $p -PathType Leaf) { return $p }
    }
    $p = Join-Path $HOME '.cargo\bin\uv.exe'
    if (Test-Path -LiteralPath $p -PathType Leaf) { return $p }
    return $null
}

function Resolve-Python {
    foreach ($name in @('python', 'python3')) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($cmd) { return @{ File = $cmd.Source; Pre = @() } }
    }
    $py = Get-Command py -ErrorAction SilentlyContinue
    if ($py) { return @{ File = $py.Source; Pre = @('-3') } }
    return $null
}

function Join-PathParts {
    # PS 5.1's Join-Path takes two paths only, and a literal 'a\b\c' segment does
    # not work off-Windows. Nesting keeps one code path on both hosts.
    param([string]$Root, [string[]]$Parts)
    $path = $Root
    foreach ($part in $Parts) { $path = Join-Path $path $part }
    return $path
}

function Test-WslBashRelay {
    # %WINDIR%\System32\bash.exe is the WSL launcher, not Git Bash: it needs an
    # installed distro and cannot open Windows paths. It also sits on PATH ahead of
    # Git, so a bare `bash script.sh` dies with
    # "WSL (10 - Relay) ERROR: ... execvpe(/bin/bash) failed" on a machine with no
    # distro -- which reads as a broken install when Git Bash is right there.
    param([string]$Path)
    $leaf = Split-Path -Leaf $Path
    $parent = Split-Path -Leaf (Split-Path -Parent $Path)
    return ($leaf -ieq 'bash.exe') -and ($parent -ieq 'System32')
}

function Resolve-GitBash {
    # Same order as tools/environments/local.py:_windows_bash_candidates, so the
    # command this wizard prints resolves the same interpreter the cron ticker uses:
    # HERMES_GIT_BASH_PATH, the installer's portable Git, known Git-for-Windows
    # locations, then PATH -- with every WSL relay rejected.
    #
    # Returns Path plus the relays it had to skip, so the caller can name the trap
    # instead of silently routing around it.
    param([string]$HermesHome)
    $candidates = New-Object System.Collections.Generic.List[string]
    if ($env:HERMES_GIT_BASH_PATH) { $candidates.Add($env:HERMES_GIT_BASH_PATH) }
    $roots = New-Object System.Collections.Generic.List[string]
    if ($env:LOCALAPPDATA) {
        $roots.Add((Join-PathParts $env:LOCALAPPDATA @('hermes', 'git', 'bin')))
        $roots.Add((Join-PathParts $env:LOCALAPPDATA @('hermes', 'git', 'usr', 'bin')))
        $roots.Add((Join-PathParts $env:LOCALAPPDATA @('Programs', 'Git', 'bin')))
    }
    if ($HermesHome) {
        $roots.Add((Join-PathParts $HermesHome @('git', 'bin')))
    }
    if ($env:ProgramFiles) {
        $roots.Add((Join-PathParts $env:ProgramFiles @('Git', 'bin')))
    }
    if (${env:ProgramFiles(x86)}) {
        $roots.Add((Join-PathParts ${env:ProgramFiles(x86)} @('Git', 'bin')))
    }
    foreach ($root in $roots) { $candidates.Add((Join-Path $root 'bash.exe')) }
    foreach ($cmd in @(Get-Command bash -All -ErrorAction SilentlyContinue)) {
        $path = if ($cmd.Source) { $cmd.Source } else { $cmd.Path }
        if ($path) { $candidates.Add($path) }
    }
    $skippedRelay = New-Object System.Collections.Generic.List[string]
    foreach ($candidate in $candidates) {
        if (-not $candidate) { continue }
        if (Test-WslBashRelay $candidate) {
            $skippedRelay.Add($candidate)
            continue
        }
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return [pscustomobject]@{ Path = $candidate; SkippedRelay = $skippedRelay }
        }
    }
    return [pscustomobject]@{ Path = $null; SkippedRelay = $skippedRelay }
}

function Resolve-HermesHome {
    # Same resolution order as the official installer and hermes_constants:
    # explicit -HermesHome > HERMES_HOME > %LOCALAPPDATA%\hermes > ~\.hermes.
    # Getting this wrong writes .env and memories into a directory the agent
    # never reads -- the whole pipeline then silently no-ops.
    if ($script:HermesHome) { return (ConvertTo-FullPath $script:HermesHome) }
    if ($env:HERMES_HOME) { return (ConvertTo-FullPath $env:HERMES_HOME) }
    if ($env:LOCALAPPDATA) { return (Join-Path $env:LOCALAPPDATA 'hermes') }
    return (Join-Path $HOME '.hermes')
}

function ConvertTo-FullPath {
    param([Parameter(Mandatory = $true)][string]$Path)
    $expanded = [System.Environment]::ExpandEnvironmentVariables($Path)
    try {
        return [System.IO.Path]::GetFullPath($expanded)
    } catch {
        return $expanded
    }
}

function Invoke-NativeResult {
    param(
        [Parameter(Mandatory = $true)][string]$File,
        [string[]]$Arguments = @(),
        [switch]$AllowFail,
        [switch]$Capture
    )
    # Native commands write routine success chatter to stderr ("Already on
    # 'main'", pip/uv progress, wheel build logs). Windows PowerShell 5.1 turns
    # every stderr line from a native command into an error record, and this
    # script runs with $ErrorActionPreference = 'Stop', so a command that had
    # already succeeded aborted the wizard. Judge by $LASTEXITCODE only.
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $collected = @()
    try {
        if ($Capture) {
            $collected = @(& $File @Arguments 2>&1 | ForEach-Object { "$_" })
        } else {
            # Out-Host keeps the child's output on screen; without it the output
            # becomes this function's return value and vanishes.
            & $File @Arguments | Out-Host
        }
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $previous
    }
    if ($null -eq $code) { $code = 0 }
    if ($code -ne 0 -and -not $AllowFail) {
        throw "Command failed with exit code $code : $File $($Arguments -join ' ')"
    }
    return [pscustomobject]@{ ExitCode = [int]$code; Output = $collected }
}

function Invoke-Native {
    param(
        [Parameter(Mandatory = $true)][string]$File,
        [string[]]$Arguments = @(),
        [switch]$AllowFail
    )
    return (Invoke-NativeResult -File $File -Arguments $Arguments -AllowFail:$AllowFail).ExitCode
}

function Sync-ProcessPath {
    # The core installer runs as a CHILD process. It persists PATH and
    # HERMES_HOME at User scope, but Windows never re-broadcasts environment
    # changes into a shell that is already running, so the window that just
    # finished installing still answers "hermes: not recognized" for every
    # command printed at the end. Re-read the registry into this process.
    $machinePath = [System.Environment]::GetEnvironmentVariable('Path', 'Machine')
    $userPath = [System.Environment]::GetEnvironmentVariable('Path', 'User')
    $combined = (@($machinePath, $userPath) | Where-Object { $_ }) -join ';'
    if ($combined) { $env:Path = $combined }
    if ($script:hermesHome) { $env:HERMES_HOME = $script:hermesHome }
    # Belt and braces: the launcher dir must be reachable even when the
    # registry write has not landed or PATH was trimmed by another tool.
    if ($script:hermesHome) {
        $bin = Join-Path $script:hermesHome 'bin'
        if ((Test-Path -LiteralPath (Join-Path $bin 'hermes.exe')) -and ($env:Path -notlike "*$bin*")) {
            $env:Path = "$bin;$env:Path"
        }
    }
}

# ── Banner ────────────────────────────────────────────────────────────────
Write-Host ''
Write-Host '  +-------------------------------------------------------------+' -ForegroundColor Cyan
Write-Host '  |   Hermes Agent - Second Brain Edition (Windows wizard)      |' -ForegroundColor Cyan
Write-Host '  +-------------------------------------------------------------+' -ForegroundColor Cyan
Write-Host ''
Write-Note "Windows $([System.Environment]::OSVersion.Version) / PowerShell $($PSVersionTable.PSVersion)"
Write-Note "User home: $HOME"

# ── 1. Repository + Hermes CLI ────────────────────────────────────────────
Write-Step '1/7  Repository & Hermes CLI'

if (-not $RepoPath) {
    if ($PSScriptRoot) {
        $RepoPath = $PSScriptRoot
    } else {
        $RepoPath = Join-Path $HOME '.hermes\hermes-agent'
    }
}
$RepoPath = (Resolve-Path -LiteralPath $RepoPath).Path
$templatesDir = Join-Path $RepoPath 'scripts\second-brain\templates'
$requirements = Join-Path $RepoPath 'scripts\second-brain\requirements-second-brain.txt'
$sbDir = Join-Path $RepoPath 'scripts\second-brain'

if (-not (Test-Path -LiteralPath $requirements)) {
    Write-Fail "requirements-second-brain.txt not found under $sbDir"
    Write-Fail 'Run this script from the hermes-agent repository root.'
    exit 1
}
Write-Ok "Repository: $RepoPath"

# Resolve the data dir once, before anything writes to it. On Windows the
# official installer defaults HERMES_HOME to %LOCALAPPDATA%\hermes, so the old
# hardcoded $HOME\.hermes sent .env, memories and the venv to a directory the
# agent never reads -- the whole pipeline silently no-opped.
$hermesHome = Resolve-HermesHome
Write-Ok "Hermes home: $hermesHome"
if ($env:HERMES_HOME -and ((ConvertTo-FullPath $env:HERMES_HOME) -ne $hermesHome)) {
    Write-Warn "HERMES_HOME points at $env:HERMES_HOME but this wizard is writing to $hermesHome."
    Write-Warn 'Re-run the core installer with the matching -HermesHome, or drop -HermesHome here.'
}

$hermes = Resolve-HermesCli
if (-not $hermes) {
    Write-Fail 'hermes CLI not found.'
    Write-Fail 'Install the Hermes core first, then re-run this wizard.'
    Write-Note 'Use the installer from THIS fork - the upstream one clones a checkout without scripts/second-brain:'
    Write-Host "    powershell -ExecutionPolicy Bypass -File `"$RepoPath\scripts\install.ps1`" -HermesHome `"$hermesHome`" -InstallDir `"$RepoPath`"" -ForegroundColor Yellow
    Write-Host '  Or run the one-shot installer, which bootstraps the core for you:' -ForegroundColor Yellow
    Write-Host '    irm https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.ps1 | iex' -ForegroundColor Yellow
    exit 1
}
Write-Ok "Hermes CLI: $hermes"

$gitCmd = Get-Command git -ErrorAction SilentlyContinue
if (-not $gitCmd) {
    Write-Warn 'git not found - vault backup to GitHub will be disabled.'
    Write-Note 'Install with: winget install --id Git.Git'
} else {
    Write-Ok "git: $($gitCmd.Source)"
}

# Git Bash is the interpreter Hermes uses for .sh cron scripts. Report the one the
# gateway will actually pick, and call out a WSL launcher shadowing it on PATH --
# a bare `bash` there is not Git Bash and cannot run the pipeline.
$gitBash = Resolve-GitBash -HermesHome $hermesHome
if ($gitBash.Path) {
    Write-Ok "bash (Git Bash): $($gitBash.Path)"
    if ($gitBash.SkippedRelay.Count -gt 0) {
        Write-Warn "Skipped the WSL launcher: $($gitBash.SkippedRelay[0])"
        Write-Note 'A bare bash runs that relay and fails on Windows paths. Use the path above.'
    }
} else {
    Write-Warn 'Git Bash not found. Cron jobs need it to run the .sh pipeline.'
    Write-Note 'Install with: winget install --id Git.Git   (then re-run this wizard)'
}

# ── 2. Virtual environment ────────────────────────────────────────────────
Write-Step '2/7  Second Brain virtual environment'

$venvDir = Join-Path $hermesHome 'venv-second-brain'
$venvPython = Join-Path $venvDir 'Scripts\python.exe'

if ($SkipVenv) {
    if (-not (Test-Path -LiteralPath $venvPython)) {
        Write-Fail "-SkipVenv was passed but $venvPython does not exist."
        exit 1
    }
    Write-Note "Reusing venv: $venvDir"
} else {
    $uv = Resolve-UV
    if (-not (Test-Path -LiteralPath $venvPython)) {
        if ($uv) {
            Write-Note "Creating venv with uv: $venvDir"
            Invoke-Native -File $uv -Arguments @('venv', $venvDir) | Out-Null
        } else {
            $py = Resolve-Python
            if (-not $py) {
                Write-Fail 'No Python interpreter and no uv found.'
                Write-Note 'Install one of:'
                Write-Host '    winget install --id Python.Python.3.12' -ForegroundColor Yellow
                Write-Host '    winget install --id astral-sh.uv' -ForegroundColor Yellow
                exit 1
            }
            Write-Note "Creating venv with $($py.File): $venvDir"
            $venvArgs = @()
            $venvArgs += $py.Pre
            $venvArgs += @('-m', 'venv', $venvDir)
            Invoke-Native -File $py.File -Arguments $venvArgs | Out-Null
        }
    } else {
        Write-Note "Existing venv found, refreshing dependencies: $venvDir"
    }

    if (-not (Test-Path -LiteralPath $venvPython)) {
        Write-Fail "venv creation did not produce $venvPython"
        Write-Fail 'If python came from the Microsoft Store, install the python.org build instead.'
        exit 1
    }
    Write-Ok "Interpreter: $venvPython"

    if ($uv) {
        Write-Note 'Installing requirements with uv pip...'
        Invoke-Native -File $uv -Arguments @('pip', 'install', '-r', $requirements, '--python', $venvPython) | Out-Null
    } else {
        Write-Note 'Installing requirements with pip...'
        Invoke-Native -File $venvPython -Arguments @('-m', 'pip', 'install', '--upgrade', 'pip', '--quiet') -AllowFail | Out-Null
        Invoke-Native -File $venvPython -Arguments @('-m', 'pip', 'install', '-r', $requirements) | Out-Null
    }
    Write-Ok 'Python dependencies installed.'
}

# Import smoke test: catches a broken wheel/Avx mismatch now instead of at 12h cron.
Write-Note 'Verifying imports (faster_whisper, pypdf, PIL)...'
$probeResult = Invoke-NativeResult -File $venvPython -Arguments @('-c', "import faster_whisper, pypdf, PIL; print('IMPORTS_OK')") -Capture -AllowFail
$probe = (@($probeResult.Output) -join "`n")
if ($probeResult.ExitCode -ne 0 -or $probe -notmatch 'IMPORTS_OK') {
    Write-Warn 'Import smoke test failed:'
    Write-Host "    $probe" -ForegroundColor DarkYellow
    Write-Note 'Audio transcription / OCR may not work. Re-run without -SkipVenv to reinstall.'
} else {
    Write-Ok 'Imports OK.'
}

# ── 3. Memory templates ───────────────────────────────────────────────────
Write-Step '3/7  Memory templates'

$memDir = Join-Path $hermesHome 'memories'
New-Item -ItemType Directory -Force -Path $memDir | Out-Null

function Install-Template {
    param([string]$Source, [string]$Destination)
    if (-not (Test-Path -LiteralPath $Source)) { return $false }
    if (Test-Path -LiteralPath $Destination) {
        Copy-Item -LiteralPath $Destination -Destination "$Destination.backup" -Force
    }
    Copy-Item -LiteralPath $Source -Destination $Destination -Force
    return $true
}

if (Test-Path -LiteralPath $templatesDir) {
    foreach ($pair in @(
        @{ Src = 'MEMORY.md'; Dst = (Join-Path $memDir 'MEMORY.md') },
        @{ Src = 'USER.md';   Dst = (Join-Path $memDir 'USER.md') },
        @{ Src = 'SOUL.md';   Dst = (Join-Path $hermesHome 'SOUL.md') }
    )) {
        $src = Join-Path $templatesDir $pair.Src
        if (Install-Template -Source $src -Destination $pair.Dst) {
            Write-Ok "Installed $($pair.Src) -> $($pair.Dst)"
        }
    }
} else {
    Write-Warn "Templates directory missing: $templatesDir"
}

# ── 4. Environment injection into MEMORY.md ──────────────────────────────
Write-Step '4/7  Injecting detected environment into MEMORY.md'

function Update-MemoryEnvironment {
    param([string]$MemoryPath)

    if (-not (Test-Path -LiteralPath $MemoryPath)) {
        Write-Warn "MEMORY.md not found at $MemoryPath - skipping environment injection."
        return
    }
    $content = Read-TextFileUtf8 -Path $MemoryPath
    $startMarker = '<!-- ENVIRONMENT_START -->'
    $endMarker = '<!-- ENVIRONMENT_END -->'
    if ($content.IndexOf($startMarker) -lt 0 -or $content.IndexOf($endMarker) -lt 0) {
        Write-Warn 'Environment markers missing in MEMORY.md - skipping injection.'
        return
    }

    $workspace = Join-Path $HOME 'workspace'
    $osInfo = "$([System.Environment]::OSVersion.VersionString)"

    $toolLines = New-Object System.Collections.Generic.List[string]
    $checks = @(
        @{ Name = 'git';       Command = 'git' },
        @{ Name = 'node';      Command = 'node' },
        @{ Name = 'npm';       Command = 'npm' },
        @{ Name = 'pnpm';      Command = 'pnpm' },
        @{ Name = 'python';    Command = 'python' },
        @{ Name = 'uv';        Command = 'uv' },
        @{ Name = 'docker';    Command = 'docker' },
        @{ Name = 'ffmpeg';    Command = 'ffmpeg' },
        @{ Name = 'tesseract'; Command = 'tesseract' }
    )
    foreach ($c in $checks) {
        if (Get-Command $c.Command -ErrorAction SilentlyContinue) {
            $toolLines.Add("- $($c.Name) is installed") | Out-Null
        } else {
            $toolLines.Add("- $($c.Name) is NOT installed") | Out-Null
        }
    }

    $elevated = $false
    try {
        $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object System.Security.Principal.WindowsPrincipal($identity)
        $elevated = $principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        # WindowsIdentity is Windows-only; a non-Windows host simply reports non-elevated.
        $elevated = $false
    }
    if ($elevated) {
        $adminStatus = 'User has an elevated shell (Administrator rights in this session).'
    } else {
        $adminStatus = 'User does NOT have an elevated shell (no Administrator rights in this session).'
    }

    $block = @(
        "Workspace environment ($workspace, $osInfo):"
        ($toolLines -join [Environment]::NewLine)
        $adminStatus
        '*(Note for agent: Do not assume tools are available if marked with NOT installed. On Windows, paths are native (C:/...) and shell commands run through Git Bash; use winget for installs, not apt.)*'
    ) -join [Environment]::NewLine

    $pattern = '(?s)' + [regex]::Escape($startMarker) + '.*?' + [regex]::Escape($endMarker)
    $replacement = $startMarker + [Environment]::NewLine + $block + [Environment]::NewLine + $endMarker
    $updated = [regex]::Replace($content, $pattern, [System.Text.RegularExpressions.MatchEvaluator] {
        param($m)
        return $replacement
    })
    Write-TextFile -Path $MemoryPath -Content $updated
    Write-Ok "Environment block written to $MemoryPath"
}

Update-MemoryEnvironment -MemoryPath (Join-Path $memDir 'MEMORY.md')

# ── 5. Vault ──────────────────────────────────────────────────────────────
Write-Step '5/7  Obsidian vault'

if ($VaultPath) {
    $vault = $VaultPath
} else {
    $vault = Join-Path $HOME 'obsidian\memo'
}
# Forward slashes: native Windows Python opens them, and Git Bash does too.
$vault = $vault -replace '\\', '/'
$vault = $vault.TrimEnd('/')

$folders = @('01-Audio', '02-Documents', '03-Notes/Transcripts', '03-Notes/Extracted-Docs',
             '04-Wiki', '05-Projects', '06-Tasks', '07-Daily')
foreach ($f in $folders) {
    New-Item -ItemType Directory -Force -Path (Join-Path $vault $f) | Out-Null
}
$schemaSource = Join-Path $templatesDir 'WIKI_SCHEMA.md'
$schemaDest = Join-Path $vault 'WIKI_SCHEMA.md'
if ((Test-Path -LiteralPath $schemaSource) -and -not (Test-Path -LiteralPath $schemaDest)) {
    Copy-Item -LiteralPath $schemaSource -Destination $schemaDest -Force
    Write-Ok 'Copied WIKI_SCHEMA.md into the vault.'
}
Write-Ok "Vault ready: $vault"

# ── 6. .env ───────────────────────────────────────────────────────────────
Write-Step "6/7  $hermesHome\.env"

$envFile = Join-Path $hermesHome '.env'
New-Item -ItemType Directory -Force -Path $hermesHome | Out-Null

$envLines = New-Object System.Collections.Generic.List[string]
if (Test-Path -LiteralPath $envFile) {
    foreach ($line in [System.IO.File]::ReadAllLines($envFile, [System.Text.Encoding]::UTF8)) {
        $envLines.Add($line) | Out-Null
    }
}

$existingIndex = -1
for ($i = 0; $i -lt $envLines.Count; $i++) {
    if ($envLines[$i] -match '^\s*OBSIDIAN_VAULT_DIR\s*=') { $existingIndex = $i; break }
}

if ($existingIndex -ge 0) {
    $current = ($envLines[$existingIndex] -replace '^\s*OBSIDIAN_VAULT_DIR\s*=\s*', '').Trim('"', "'")
    $looksPosix = $current.StartsWith('/')
    # Compare in one normalized form: "D:\Brain\vault" and "D:/Brain/vault/" are
    # the same vault, while a genuinely different -VaultPath must win. It used to
    # be read only when .env had no value yet, so re-running the wizard to move
    # the vault to another drive silently did nothing and reported success.
    $currentNorm = ($current -replace '\\', '/').TrimEnd('/')
    # Rewrite only when the target really differs: an explicit -VaultPath wins,
    # and a POSIX value (copied from a Linux VPS) is fixed only when no explicit
    # target was given. Identical values are left alone, so re-running the wizard
    # is a no-op instead of churning .env and .env.backup on every run.
    if ($VaultPath -ne '') {
        $needsRewrite = ($currentNorm -ne $vault)
    } else {
        $needsRewrite = $looksPosix
    }
    if ($needsRewrite) {
        # POSIX path: copied from a Linux VPS (/root/obsidian/memo) it silently
        # resolves under the current drive. Explicit -VaultPath: the operator
        # asked for a different location. Both rewrite, keeping a backup.
        Copy-Item -LiteralPath $envFile -Destination "$envFile.backup" -Force
        $envLines[$existingIndex] = "OBSIDIAN_VAULT_DIR=$vault"
        $envText = ($envLines -join [Environment]::NewLine) + [Environment]::NewLine
        Write-TextFile -Path $envFile -Content $envText
        if ($looksPosix) {
            Write-Warn "OBSIDIAN_VAULT_DIR pointed at a POSIX path ($current)."
        } else {
            Write-Warn "OBSIDIAN_VAULT_DIR was $current; -VaultPath overrides it."
        }
        Write-Warn "Rewrote it to $vault (backup: $envFile.backup)"
        # Moving notes is the operator's call, not a setup script's: point at the
        # old vault and leave its contents where they are.
        if ($currentNorm -ne $vault -and (Test-Path -LiteralPath $currentNorm)) {
            $oldFiles = @(Get-ChildItem -LiteralPath $currentNorm -Recurse -File -Force -ErrorAction SilentlyContinue)
            if ($oldFiles.Count -gt 0) {
                Write-Warn "The previous vault still holds $($oldFiles.Count) file(s) -- nothing was moved from:"
                Write-Warn "  $currentNorm"
            }
        }
    } else {
        $vault = $current -replace '\\', '/'
        Write-Note "Existing OBSIDIAN_VAULT_DIR kept: $vault"
        foreach ($f in $folders) {
            New-Item -ItemType Directory -Force -Path (Join-Path $vault $f) | Out-Null
        }
    }
} else {
    if ($envLines.Count -gt 0 -and $envLines[$envLines.Count - 1].Trim() -ne '') {
        $envLines.Add('') | Out-Null
    }
    $envLines.Add('# Second Brain Vault Directory') | Out-Null
    $envLines.Add("OBSIDIAN_VAULT_DIR=$vault") | Out-Null
    $envText = ($envLines -join [Environment]::NewLine) + [Environment]::NewLine
    Write-TextFile -Path $envFile -Content $envText
    Write-Ok "Configured OBSIDIAN_VAULT_DIR in $envFile"
}

# ── 6b. Skip the link-local AWS metadata probe ────────────────────────────
# Core's provider resolution asks boto3 for credentials; with nothing local it
# probes the EC2 metadata endpoint (169.254.169.254). A host that drops
# link-local traffic holds each SYN until the retry budget runs out, which freezes
# `hermes setup` right after "Previous config backed up to:" with no output and no
# prompt. Setting this in .env (the CLI loads it) makes the chain answer "no"
# immediately, so the freeze is fixed without patching agent/bedrock_adapter.py.
$probeKey = 'AWS_EC2_METADATA_DISABLED'
$hasProbeKey = $false
foreach ($line in $envLines) {
    if ($line -match "^\s*$probeKey\s*=") { $hasProbeKey = $true; break }
}
if (-not $hasProbeKey) {
    if ($envLines.Count -gt 0 -and $envLines[$envLines.Count - 1].Trim() -ne '') {
        $envLines.Add('') | Out-Null
    }
    $envLines.Add('# Answer "no AWS credentials" without probing 169.254.169.254') | Out-Null
    $envLines.Add("$probeKey=true") | Out-Null
    $envText = ($envLines -join [Environment]::NewLine) + [Environment]::NewLine
    Write-TextFile -Path $envFile -Content $envText
    Write-Ok "Set $probeKey=true in $envFile"
}

# ── 7. Cron jobs ──────────────────────────────────────────────────────────
Write-Step '7/7  Scheduled jobs (hermes cron)'

if ($SkipCron) {
    Write-Note 'Skipped (-SkipCron).'
} else {
    $scriptsDir = Join-Path $hermesHome 'scripts'
    New-Item -ItemType Directory -Force -Path $scriptsDir | Out-Null

    function Get-CronJobIds {
        param([string]$HermesCli, [string]$JobName)
        $ids = New-Object System.Collections.Generic.List[string]
        $raw = (Invoke-NativeResult -File $HermesCli -Arguments @('cron', 'list') -Capture -AllowFail).Output
        $prev = ''
        foreach ($line in @($raw)) {
            $clean = ($line -replace "`e\[[0-9;]*m", '')
            $m = [regex]::Match($clean, '^\s*Name:\s*(.+?)\s*$')
            if ($m.Success -and $m.Groups[1].Value -eq $JobName) {
                $pm = [regex]::Match($prev, '^\s*([0-9A-Za-z]+)\b')
                if ($pm.Success) { $ids.Add($pm.Groups[1].Value) | Out-Null }
            }
            $prev = $clean
        }
        return $ids
    }

    $jobs = @(
        @{ Name = 'second-brain-sync'; File = 'sync-second-brain.sh'; Schedule = '0 */12 * * *';  Desc = 'Sync Second Brain: transcribe, parse, wiki ingest, and push to GitHub' },
        @{ Name = 'skills-sync';       File = 'sync-skills.sh';       Schedule = '0 0 * * *';     Desc = 'Sync Hermes skills folder with GitHub' },
        @{ Name = 'daily-reflection';  File = 'daily-reflection.sh';  Schedule = '5 0 * * *';     Desc = 'Generate daily reflection and journal entry' }
    )

    foreach ($job in $jobs) {
        $realScript = Join-Path $sbDir $job.File
        if (-not (Test-Path -LiteralPath $realScript)) {
            Write-Warn "$($job.File) not found - skipping $($job.Name)"
            continue
        }

        # The scheduler only launches scripts that live in HERMES_HOME\scripts, so
        # each job gets a thin wrapper. It is a .py wrapper, NOT a .sh one: core
        # launches .sh with `bash` resolved from PATH, and on a default Windows box
        # that is C:\Windows\System32\bash.exe -- the WSL launcher -- which cannot
        # open a Windows script path ("execvpe(/bin/bash) failed"). A .py job is
        # launched with the interpreter already running the gateway, and
        # scripts/second-brain/run-pipeline.py resolves Git Bash itself. That keeps
        # cron working without patching cron/scheduler_script.py.
        $wrapperName = [System.IO.Path]::GetFileNameWithoutExtension($job.File) + '.py'
        $legacyWrapper = Join-Path $scriptsDir $job.File
        if (Test-Path -LiteralPath $legacyWrapper) { Remove-Item -LiteralPath $legacyWrapper -Force }
        $wrapperPath = Join-Path $scriptsDir $wrapperName
        $targetForBash = $realScript -replace '\\', '/'
        $runnerForWrapper = (Join-Path $sbDir 'run-pipeline.py') -replace '\\', '/'
        $wrapper = @'
#!/usr/bin/env python3
"""Thin launcher for a Second Brain pipeline; logic lives in run-pipeline.py."""
import runpy
import sys

sys.argv = ["run-pipeline.py", "__TARGET__"]
runpy.run_path(r"__RUNNER__", run_name="__main__")
'@
        $wrapper = $wrapper.Replace('__TARGET__', $targetForBash).Replace('__RUNNER__', $runnerForWrapper)
        Write-TextFile -Path $wrapperPath -Content $wrapper

        foreach ($oldId in (Get-CronJobIds -HermesCli $hermes -JobName $job.Name)) {
            if ((Invoke-Native -File $hermes -Arguments @('cron', 'remove', $oldId) -AllowFail) -eq 0) {
                Write-Note "Removed existing job: $($job.Name) ($oldId)"
            }
        }

        Invoke-Native -File $hermes -Arguments @(
            'cron', 'create',
            '--name', $job.Name,
            '--script', $wrapperName,
            '--no-agent',
            $job.Schedule,
            $job.Desc
        ) | Out-Null
        Write-Ok "Scheduled: $($job.Name)  [$($job.Schedule)]"
    }

    # Verify registration instead of trusting the CLI exit codes.
    $listed = (Invoke-NativeResult -File $hermes -Arguments @('cron', 'list') -Capture -AllowFail).Output
    $listedText = (@($listed) -join "`n") -replace "`e\[[0-9;]*m", ''
    $missing = @()
    foreach ($job in $jobs) {
        if ($listedText -notmatch [regex]::Escape($job.Name)) { $missing += $job.Name }
    }
    if ($missing.Count -gt 0) {
        Write-Warn "Not visible in 'hermes cron list': $($missing -join ', ')"
    } else {
        Write-Ok 'All three jobs are registered.'
    }
}

# ── Done ──────────────────────────────────────────────────────────────────
Sync-ProcessPath

# Verify the command really resolves before telling the user to type it.
$hermesCmd = Get-Command hermes -ErrorAction SilentlyContinue
$sbSync = (Join-Path $sbDir 'sync-second-brain.sh') -replace '\\', '/'

Write-Host ''
Write-Host '  =============================================================' -ForegroundColor Green
Write-Host '   Second Brain setup complete - no WSL required.' -ForegroundColor Green
Write-Host '  =============================================================' -ForegroundColor Green
Write-Host ''
Write-Host '  Next steps in THIS window (PATH was refreshed for you):' -ForegroundColor Cyan
if ($hermesCmd) {
    Write-Host "    1. hermes doctor                 # verify the install"
    Write-Host "    2. hermes cron list              # confirm the three jobs"
    Write-Host "    3. hermes gateway install        # start at login so jobs actually fire"
    Write-Host "       (bare 'hermes gateway' runs in the foreground and dies with this window)"
} else {
    # Never print a command we just proved does not resolve.
    Write-Warn "The 'hermes' command is not on PATH in this session."
    Write-Host "    Open a NEW terminal and run: hermes doctor"
    Write-Host "    Launcher: $(Join-Path $hermesHome 'bin\hermes.exe')"
}
if ($gitBash.Path) {
    # Bare `bash` resolves to the WSL relay on many Windows machines. The printed
    # command uses the same interpreter scripts/second-brain/run-pipeline.py hands
    # the scheduled job, so a manual run tests the real path.
    Write-Host "    4. & `"$($gitBash.Path)`" `"$sbSync`"   # first manual sync"
} else {
    Write-Warn 'Step 4 needs Git Bash, which is not installed yet.'
    Write-Host '    Install it, then run the sync once: winget install --id Git.Git'
    Write-Host "    Script: $sbSync"
}
Write-Host ''
Write-Host "  Vault: $vault"
Write-Host "  Drop audio in 01-Audio/ and documents in 02-Documents/, then sync."
Write-Host ''
