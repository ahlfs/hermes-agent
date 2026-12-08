<#
.SYNOPSIS
    install.ps1 -HermesHome must carry the checkout with it.

.DESCRIPTION
    -HermesHome is the data dir (config, .env, memories, venv-second-brain).
    Passing only that used to leave InstallDir at its %LOCALAPPDATA% default, so
    a D:\Hermes install put DATA on D: and CODE on C:, and `hermes update`
    re-derived a single install from one of them.

    -ShowResolvedPaths is install.ps1's documented dry run: it prints the
    resolved paths as JSON and exits before any stage touches the machine. This
    harness asserts the RELATIONSHIP between the two paths, not their absolute
    values, so it runs unchanged on Linux and Windows.

.EXAMPLE
    pwsh -File scripts/tests/test-install-ps1-hermes-home-derivation.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$installer = Join-Path $repoRoot 'scripts' 'install.ps1'
$failures = New-Object System.Collections.Generic.List[string]

function Invoke-ResolvedPaths {
    param([string[]]$ExtraArgs)
    $cliArgs = @('-NoLogo', '-NoProfile', '-File', $installer, '-ShowResolvedPaths') + $ExtraArgs
    $raw = & (Get-Process -Id $PID).Path @cliArgs 2>&1
    $text = ($raw | Out-String).Trim()
    $json = $text.Substring($text.IndexOf('{'))
    return ($json | ConvertFrom-Json)
}

function Assert-Equal {
    param([string]$Label, [string]$Expected, [string]$Actual)
    if ($Expected -eq $Actual) {
        Write-Host "  PASS  $Label" -ForegroundColor Green
    } else {
        $script:failures.Add("$Label`n    expected: $Expected`n    actual:   $Actual")
        Write-Host "  FAIL  $Label" -ForegroundColor Red
    }
}

if (-not (Test-Path -LiteralPath $installer)) {
    Write-Host "  FAIL  install.ps1 not found at $installer" -ForegroundColor Red
    exit 1
}

$dataDir = Join-Path ([System.IO.Path]::GetTempPath()) 'hermes-home-derivation-test'

# 1. -HermesHome alone must derive the checkout beside it.
$resolved = Invoke-ResolvedPaths -ExtraArgs @('-HermesHome', $dataDir)
Assert-Equal 'hermes_home echoed back' $dataDir $resolved.hermes_home
Assert-Equal 'install_dir derived from -HermesHome' (Join-Path $dataDir 'hermes-agent') $resolved.install_dir

# 2. An explicit -InstallDir still wins (the desktop bootstrap pins it).
$codeDir = Join-Path ([System.IO.Path]::GetTempPath()) 'hermes-code-derivation-test'
$resolved = Invoke-ResolvedPaths -ExtraArgs @('-HermesHome', $dataDir, '-InstallDir', $codeDir)
Assert-Equal 'explicit -InstallDir not overridden' $codeDir $resolved.install_dir

# 3. No flags: install_dir stays under hermes_home (default relationship).
#    Compared as a prefix + leaf rather than a joined path: the defaults embed
#    literal backslashes on both hosts, so the separator is not portable.
$resolved = Invoke-ResolvedPaths -ExtraArgs @()
$defaultOk = $resolved.install_dir.StartsWith($resolved.hermes_home) -and
    $resolved.install_dir.EndsWith('hermes-agent')
Assert-Equal 'default install_dir follows hermes_home' 'True' "$defaultOk"

Write-Host ''
if ($failures.Count -gt 0) {
    Write-Host "$($failures.Count) failure(s):" -ForegroundColor Red
    $failures | ForEach-Object { Write-Host "  - $_" }
    exit 1
}
Write-Host 'All -HermesHome derivation checks passed.' -ForegroundColor Green
exit 0
