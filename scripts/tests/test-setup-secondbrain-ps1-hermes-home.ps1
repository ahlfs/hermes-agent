<#
.SYNOPSIS
    Behaviour harness for Resolve-HermesHome in setup-secondbrain.ps1.

.DESCRIPTION
    The Windows wizard must write .env, memories, the venv and the cron wrappers
    into the SAME directory the agent reads: HERMES_HOME. The official installer
    defaults that to %LOCALAPPDATA%\hermes and honours -HermesHome (e.g.
    D:\Hermes), so a hardcoded ~\.hermes sends the whole pipeline to a directory
    that is never read -- and the failure is silent.

    This harness pulls the resolver's own AST text out of the wizard (so the
    shipped code is what runs, not a copy) and asserts the precedence order.
    No wizard side effects: only the two function bodies are evaluated.

.EXAMPLE
    pwsh -File scripts/tests/test-setup-secondbrain-ps1-hermes-home.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if (-not $repoRoot) { $repoRoot = (Get-Location).Path }
$wizard = Join-Path $repoRoot 'setup-secondbrain.ps1'
$installer = Join-Path $repoRoot 'install-secondbrain.ps1'

$failures = New-Object System.Collections.Generic.List[string]

function Assert-Equal {
    param([string]$Label, [string]$Expected, [string]$Actual)
    if ($Expected -ne $Actual) {
        $script:failures.Add("$Label`n    expected: $Expected`n    actual:   $Actual")
        Write-Host "  FAIL  $Label" -ForegroundColor Red
    } else {
        Write-Host "  PASS  $Label" -ForegroundColor Green
    }
}

foreach ($file in @($wizard, $installer)) {
    if (-not (Test-Path -LiteralPath $file)) {
        Write-Host "  FAIL  missing $file" -ForegroundColor Red
        $failures.Add("missing $file")
        continue
    }
    $tokens = $null
    $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$tokens, [ref]$errors) | Out-Null
    if ($errors -and $errors.Count -gt 0) {
        $first = $errors[0]
        Write-Host "  FAIL  parse $([System.IO.Path]::GetFileName($file)): line $($first.Extent.StartLineNumber) $($first.Message)" -ForegroundColor Red
        $failures.Add("parse error in $file")
    } else {
        Write-Host "  PASS  parse $([System.IO.Path]::GetFileName($file))" -ForegroundColor Green
    }
}

# ── Load the real resolver bodies from the wizard ─────────────────────────
# The wizard is a script with side effects (installs packages, writes files),
# so dot-sourcing it is not an option. Extracting the two function definitions
# by AST runs exactly the shipped implementation.
$ast = [System.Management.Automation.Language.Parser]::ParseFile($wizard, [ref]$null, [ref]$null)
$wanted = @('Resolve-HermesHome', 'ConvertTo-FullPath')
$functions = $ast.FindAll({
        param($node)
        $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and
        $wanted -contains $node.Name
    }, $true)

if ($functions.Count -ne $wanted.Count) {
    Write-Host "  FAIL  expected $($wanted.Count) resolver functions, found $($functions.Count)" -ForegroundColor Red
    $failures.Add('resolver functions not found in the wizard')
} else {
    foreach ($fn in $functions) { Invoke-Expression $fn.Extent.Text }

    $original = @{
        HermesHome   = $script:HermesHome
        EnvHome      = $env:HERMES_HOME
        LocalAppData = $env:LOCALAPPDATA
    }
    try {
        $isWindowsHost = [System.Environment]::OSVersion.Platform -eq [System.PlatformID]::Win32NT
        # GetFullPath treats "D:\Hermes" as relative on Unix, so the drive-letter
        # case can only be asserted on its own host. Never fake the OS: use a
        # rooted path that is absolute here and assert the wording separately.
        $absPath = if ($isWindowsHost) { 'D:\Hermes' } else { '/mnt/d/Hermes' }

        # 1. -HermesHome wins over everything (D:\Hermes scenario).
        $script:HermesHome = $absPath
        $env:HERMES_HOME = '/tmp/from-env'
        $env:LOCALAPPDATA = '/tmp/from-localappdata'
        Assert-Equal 'explicit -HermesHome wins' $absPath (Resolve-HermesHome)

        # 2. A D: install also has to survive being passed with a trailing slash.
        $script:HermesHome = $absPath.TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
        $value = Resolve-HermesHome
        Assert-Equal 'trailing separator normalised' $absPath $value.TrimEnd('\', '/')

        # 3. HERMES_HOME (set by the core installer) wins over the default.
        $script:HermesHome = ''
        $env:HERMES_HOME = '/tmp/from-env'
        Assert-Equal 'HERMES_HOME wins over %LOCALAPPDATA%' '/tmp/from-env' (Resolve-HermesHome)

        # 4. No HERMES_HOME: the Windows default is %LOCALAPPDATA%\hermes,
        #    NOT ~\.hermes. This is the regression the wizard shipped with.
        $env:HERMES_HOME = ''
        $env:LOCALAPPDATA = '/tmp/from-localappdata'
        Assert-Equal '%LOCALAPPDATA%\hermes default' '/tmp/from-localappdata/hermes' (Resolve-HermesHome)
    } finally {
        $script:HermesHome = $original.HermesHome
        $env:HERMES_HOME = $original.EnvHome
        $env:LOCALAPPDATA = $original.LocalAppData
    }
}

Write-Host ''
if ($failures.Count -gt 0) {
    Write-Host "$($failures.Count) failure(s):" -ForegroundColor Red
    $failures | ForEach-Object { Write-Host "  - $_" }
    exit 1
}
Write-Host 'All Hermes-home resolution checks passed.' -ForegroundColor Green
exit 0
