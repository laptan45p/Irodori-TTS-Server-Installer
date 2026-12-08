function Get-InstallerProfile([string]$Root, [string]$Model) {
    $generation = 'v4'
    $directory = 'server'
    $python = '3.10'
    $commit = '61012c760f22f7b4a6c21c5c5f8f9e148120b6f9'
    $marker = 'installed-backend.txt'
    if ($Model -match '^Aratako/Irodori-TTS-v5-') {
        $generation = 'v5'
        $directory = 'server-v5'
        $python = '3.12'
        $commit = 'a469e35d8c81d5615d6af09d8e5c352f42ea4467'
        $marker = 'installed-backend-v5.txt'
    }
    return [pscustomobject]@{
        Generation = $generation
        App = Join-Path $Root $directory
        PythonVersion = $python
        Commit = $commit
        BackendMarker = Join-Path $Root $marker
    }
}

function Get-ActiveInstallerModel([string]$Root, [switch]$ForSelection) {
    $marker = Join-Path $Root 'active-model.txt'
    if (Test-Path -LiteralPath $marker -PathType Leaf) {
        $model = [IO.File]::ReadAllText($marker).Trim()
        if ($model -notin $InstallerModels) {
            if ($ForSelection) { return $InstallerModels[0] }
            throw 'active-model.txt contains an unsupported model. Use 06_Select_Model.bat to select a model.'
        }
        return $model
    }
    $legacy = Join-Path $Root 'server\.env'
    if (Test-Path -LiteralPath $legacy -PathType Leaf) {
        $model = Get-InstallerSetting ([IO.File]::ReadAllText($legacy)) 'IRODORI_HF_CHECKPOINT'
        if ($model) { return $model }
    }
    return $InstallerModels[0]
}

function Save-ActiveInstallerModel([string]$Root, [string]$Model) {
    if ($Model -notin $InstallerModels) { throw 'Unsupported active model.' }
    [IO.File]::WriteAllText((Join-Path $Root 'active-model.txt'), $Model, (New-Object Text.UTF8Encoding($false)))
}

function Assert-InstallerRuntime($Profile) {
    $python = Join-Path $Profile.App '.venv\Scripts\python.exe'
    if (-not (Test-Path -LiteralPath $python -PathType Leaf) -or -not (Test-Path -LiteralPath $Profile.BackendMarker -PathType Leaf)) {
        throw 'Run 01_Install.bat and select this model to prepare its runtime first. The active model was not changed.'
    }
    if ($Profile.Generation -eq 'v5') {
        $sourceMarker = Join-Path $Profile.App 'INSTALLER_SOURCE_COMMIT.txt'
        if (-not (Test-Path -LiteralPath $sourceMarker -PathType Leaf) -or [IO.File]::ReadAllText($sourceMarker).Trim() -ne $Profile.Commit) {
            throw 'server-v5 is not the supported v5 server revision. Keep the folder and use a fresh Installer folder.'
        }
    }
}

function New-InstallerEnvironment([string]$Template, [string]$LegacyContent, [string]$Model, [string]$Backend, [string]$Bind) {
    $content = Set-InstallerModelContent $Template $Model
    # Carry only connection/auth settings into the new v5 profile. Old caption,
    # guidance, voices and local checkpoint settings belong to the v4 runtime.
    $values = @{
        IRODORI_HOST = $Bind
        IRODORI_TTS_BACKEND = $Backend
        IRODORI_MODEL_LOAD_TIMEOUT = '1800'
        IRODORI_MODEL_PRECISION = $(if ($Backend -eq 'cu128') { 'bf16' } else { 'fp32' })
    }
    foreach ($key in @('IRODORI_HOST', 'IRODORI_PORT', 'IRODORI_API_KEY', 'IRODORI_MODEL_NAME', 'IRODORI_SYNTHESIS_WAIT_TIMEOUT')) {
        $pattern = '(?m)^[ \t]*(?:export[ \t]+)?' + $key + '[ \t]*=[ \t]*([^\r\n]*)'
        $entries = [regex]::Matches($LegacyContent, $pattern)
        if ($entries.Count -gt 0 -and $entries[$entries.Count - 1].Groups[1].Value.Trim()) {
            # Preserve the original dotenv quoting and escaping without logging it.
            $values[$key] = $entries[$entries.Count - 1].Groups[1].Value.Trim()
        }
    }
    foreach ($key in $values.Keys) {
        $pattern = '(?m)^[ \t]*(?:export[ \t]+)?' + $key + '[ \t]*=[^\r\n]*'
        $replacement = $key + '=' + $values[$key]
        if ([regex]::IsMatch($content, $pattern)) {
            $valueForMatch = $replacement
            $content = [regex]::Replace($content, $pattern, [Text.RegularExpressions.MatchEvaluator]{ param($match) $valueForMatch })
        } else {
            $content = $content.TrimEnd("`r", "`n") + "`r`n" + $replacement + "`r`n"
        }
    }
    return $content
}
