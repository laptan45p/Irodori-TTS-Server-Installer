$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'dependency-fixes.ps1')
function Assert($Condition, [string]$Message) { if (-not $Condition) { throw "FAIL: $Message" } }
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('irodori-dep-fix-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $testRoot
$projectPath = Join-Path $testRoot 'pyproject.toml'
$lockPath = Join-Path $testRoot 'uv.lock'
$original = "[project]`r`nname = `"irodori-tts-server`"`r`n[tool.uv]`r`nconflicts = []`r`n[tool.uv.sources]`r`n# preserve source`r`n"
try {
    [IO.File]::WriteAllText($projectPath, $original)
    [IO.File]::WriteAllText($lockPath, 'original-lock')
    [IO.File]::WriteAllText((Join-Path $testRoot '.env'), 'preserve-config')
    Set-InstallerV5DependencyFix $testRoot
    $updated = [IO.File]::ReadAllText($projectPath)
    Assert ($updated.Contains('[tool.uv]' + "`r`n" + '# Installer')) 'Insert override under exact tool.uv table'
    Assert ($updated.Contains('override-dependencies = ["sentencepiece==0.2.3"]')) 'Pin binary-compatible version'
    Assert ($updated.Contains("conflicts = []`r`n[tool.uv.sources]`r`n# preserve source")) 'Preserve source definitions'
    Assert ([IO.File]::ReadAllText($projectPath + '.before-v1.2.1.bak') -ceq $original) 'Original project backup'
    Assert ([IO.File]::ReadAllText($lockPath + '.before-v1.2.1.bak') -ceq 'original-lock') 'Original lock backup'
    Set-InstallerV5DependencyFix $testRoot
    Assert ([IO.File]::ReadAllText($projectPath) -ceq $updated) 'Idempotent retry'
    Assert ([IO.File]::ReadAllText((Join-Path $testRoot '.env')) -ceq 'preserve-config') 'Keep user configuration'
    [IO.File]::WriteAllText($projectPath, "[tool.uv]`noverride-dependencies = [`"other==1`"]`n")
    $failed = $false
    try { Set-InstallerV5DependencyFix $testRoot } catch { $failed = $true }
    Assert $failed 'Do not overwrite unrecognized overrides'
    Write-Host 'PASS: dependency override, backups, idempotent retry, and config preservation.'
} finally {
    Get-ChildItem -LiteralPath $testRoot -Force -File | Remove-Item -Force
    Remove-Item -LiteralPath $testRoot
}
