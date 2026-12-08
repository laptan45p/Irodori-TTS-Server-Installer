function Set-InstallerV5DependencyFix([string]$App) {
    $projectPath = Join-Path $App 'pyproject.toml'
    $project = [IO.File]::ReadAllText($projectPath)
    $override = 'override-dependencies = ["sentencepiece==0.2.3"]'
    $sectionPattern = '(?ms)^\[tool\.uv\][ \t]*\r?\n(?<body>.*?)(?=^\[|\z)'
    $section = [regex]::Match($project, $sectionPattern)
    if (-not $section.Success) { throw 'The expected [tool.uv] section was not found. No dependencies were changed.' }
    $body = $section.Groups['body'].Value
    if ($body -match '(?m)^override-dependencies[ \t]*=') {
        if (-not $body.Contains($override)) { throw 'Existing dependency overrides differ from this Installer. Keep the files and use a fresh Installer folder.' }
        return
    }
    $newline = "`n"
    if ($project.Contains("`r`n")) { $newline = "`r`n" }
    $insertAt = $section.Groups['body'].Index
    $updated = $project.Insert($insertAt, "# Installer v1.2.1: Windows CPython 3.12 wheel; upstream pins <0.2." + $newline + $override + $newline)
    # Preserve the original upstream manifests once, including on a retry after
    # an interrupted install. These contain no voice or user settings.
    foreach ($path in @($projectPath, (Join-Path $App 'uv.lock'))) {
        $backup = $path + '.before-v1.2.1.bak'
        if (-not (Test-Path -LiteralPath $backup)) { [IO.File]::Copy($path, $backup, $false) }
    }
    [IO.File]::WriteAllText($projectPath, $updated, (New-Object Text.UTF8Encoding($false)))
    Write-Host 'Windows dependency fix: sentencepiece 0.2.3 (prebuilt wheel).'
}
