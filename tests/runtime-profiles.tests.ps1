$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'model-settings.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'runtime-profiles.ps1')
function Assert($Condition, [string]$Message) { if (-not $Condition) { throw "FAIL: $Message" } }
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('irodori-profile-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $testRoot
try {
    foreach ($model in $InstallerModels[0..2]) {
        $p = Get-InstallerProfile $testRoot $model
        Assert ($p.Generation -eq 'v4' -and $p.PythonVersion -eq '3.10') 'Keep legacy Python and runtime'
        Assert ($p.App -eq (Join-Path $testRoot 'server')) 'Keep legacy server folder'
        Assert ($p.Commit -eq '61012c760f22f7b4a6c21c5c5f8f9e148120b6f9') 'Keep v4 lock revision'
    }
    $v5 = Get-InstallerProfile $testRoot $InstallerModels[3]
    Assert ($v5.Generation -eq 'v5' -and $v5.PythonVersion -eq '3.12') 'v5 requires Python 3.12'
    Assert ($v5.App -eq (Join-Path $testRoot 'server-v5')) 'Separate v5 environment'
    Assert ($v5.Commit -eq 'a469e35d8c81d5615d6af09d8e5c352f42ea4467') 'Pin official v5 server'
    Assert ((Get-InstallerProfile $testRoot $InstallerModels[4]).App -eq $v5.App) 'Both v5 models share v5 runtime'
    $legacy = Join-Path $testRoot 'server'
    $null = New-Item -ItemType Directory -Path $legacy
    $legacyEnv = "IRODORI_HF_CHECKPOINT=$($InstallerModels[2])`nIRODORI_PORT=8090`nIRODORI_HOST=127.0.0.1`nIRODORI_API_KEY='test # value `$1'`nIRODORI_DEFAULT_CFG_GUIDANCE_MODE=joint`nIRODORI_CHECKPOINT=F:/old/model.safetensors`n"
    [IO.File]::WriteAllText((Join-Path $legacy '.env'), $legacyEnv)
    Assert ((Get-ActiveInstallerModel $testRoot) -eq $InstallerModels[2]) 'Existing installs work without active marker'
    $failed = $false
    try { Assert-InstallerRuntime $v5 } catch { $failed = $true }
    Assert $failed 'Uninstalled v5 cannot become active'
    Assert (-not (Test-Path -LiteralPath (Join-Path $testRoot 'active-model.txt'))) 'Failed validation leaves active state unchanged'
    $template = "IRODORI_HF_CHECKPOINT=default`nIRODORI_HOST=0.0.0.0`nIRODORI_PORT=8088`nIRODORI_DEFAULT_CFG_GUIDANCE_MODE=independent`n"
    $content = New-InstallerEnvironment $template $legacyEnv $InstallerModels[3] 'cu128' '0.0.0.0'
    Assert ((Get-InstallerSetting $content 'IRODORI_HF_CHECKPOINT') -eq $InstallerModels[3]) 'v5 config selected'
    Assert ((Get-InstallerSetting $content 'IRODORI_PORT') -eq '8090') 'Migrate custom port'
    Assert ((Get-InstallerSetting $content 'IRODORI_HOST') -eq '127.0.0.1') 'Migrate bind address'
    Assert ($content.Contains("IRODORI_API_KEY='test # value `$1'")) 'Keep auth quoting and literal dollar'
    Assert ((Get-InstallerSetting $content 'IRODORI_DEFAULT_CFG_GUIDANCE_MODE') -eq 'independent') 'Do not inherit v4 guidance'
    Assert ((Get-InstallerSetting $content 'IRODORI_CHECKPOINT') -eq '') 'Do not inherit v4 local checkpoint'
    Assert ([IO.File]::ReadAllText((Join-Path $legacy '.env')) -ceq $legacyEnv) 'Legacy config untouched'
    $cpu = New-InstallerEnvironment $template '' $InstallerModels[4] 'cpu' '127.0.0.1'
    Assert ((Get-InstallerSetting $cpu 'IRODORI_MODEL_PRECISION') -eq 'fp32') 'CPU precision default'
    Assert ((Get-InstallerSetting $content 'IRODORI_MODEL_PRECISION') -eq 'bf16') 'CUDA precision default'
    $null = New-Item -ItemType Directory -Path (Join-Path $v5.App '.venv\Scripts') -Force
    [IO.File]::WriteAllText((Join-Path $v5.App '.venv\Scripts\python.exe'), 'test-stub')
    [IO.File]::WriteAllText($v5.BackendMarker, 'cpu')
    [IO.File]::WriteAllText((Join-Path $v5.App 'INSTALLER_SOURCE_COMMIT.txt'), 'wrong-revision')
    $failed = $false
    try { Assert-InstallerRuntime $v5 } catch { $failed = $true }
    Assert $failed 'Reject an incompatible v5 server revision'
    [IO.File]::WriteAllText((Join-Path $v5.App 'INSTALLER_SOURCE_COMMIT.txt'), $v5.Commit)
    Assert-InstallerRuntime $v5
    Save-ActiveInstallerModel $testRoot $InstallerModels[3]
    Assert ((Get-ActiveInstallerModel $testRoot) -eq $InstallerModels[3]) 'Activate v5 after installation'
    Save-ActiveInstallerModel $testRoot $InstallerModels[0]
    Assert ((Get-ActiveInstallerModel $testRoot) -eq $InstallerModels[0]) 'Switch back to v4'
    [IO.File]::WriteAllText((Join-Path $testRoot 'active-model.txt'), 'invalid')
    Assert ((Get-ActiveInstallerModel $testRoot -ForSelection) -eq $InstallerModels[0]) 'Allow recovery of an invalid marker'
    Write-Host 'PASS: runtime routing, Python versions, migration, preservation, activation, and rollback.'
} finally {
    # The unique absolute test directory is verified before recursive cleanup.
    $resolved = [IO.Path]::GetFullPath($testRoot)
    $parent = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\') + '\'
    if (-not $resolved.StartsWith($parent) -or (Split-Path -Leaf $resolved) -notlike 'irodori-profile-*') { throw 'Unsafe test cleanup path' }
    Remove-Item -LiteralPath $resolved -Recurse -Force
}
