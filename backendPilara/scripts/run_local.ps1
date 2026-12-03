$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$envFile = Join-Path $projectRoot '.env'
if (-not (Test-Path -LiteralPath $envFile -PathType Leaf)) {
    throw "Missing $envFile. Copy .env.example to .env and configure Firebase credentials and JWT_SECRET."
}

foreach ($line in Get-Content -LiteralPath $envFile) {
    $trimmedLine = $line.Trim()
    if (-not $trimmedLine -or $trimmedLine.StartsWith('#')) {
        continue
    }

    $separator = $trimmedLine.IndexOf('=')
    if ($separator -lt 1) {
        throw "Invalid .env entry. Expected KEY=VALUE."
    }

    $name = $trimmedLine.Substring(0, $separator).Trim()
    $value = $trimmedLine.Substring($separator + 1).Trim()
    if ($value.Length -ge 2 -and
        (($value.StartsWith('"') -and $value.EndsWith('"')) -or
            ($value.StartsWith("'") -and $value.EndsWith("'")))) {
        $value = $value.Substring(1, $value.Length - 2)
    }
    [Environment]::SetEnvironmentVariable($name, $value, 'Process')
}

$projectId = $env:FIREBASE_PROJECT_ID
if (-not $projectId) {
    $projectId = $env:GOOGLE_CLOUD_PROJECT
}
if (-not $projectId) {
    $projectId = $env:GCLOUD_PROJECT
}
if (-not $projectId) {
    throw 'Set FIREBASE_PROJECT_ID (or GOOGLE_CLOUD_PROJECT) in .env.'
}
if (-not $env:JWT_SECRET -or $env:JWT_SECRET.Length -lt 32) {
    throw 'Set JWT_SECRET in .env to a random value of at least 32 characters.'
}
if ($env:GOOGLE_APPLICATION_CREDENTIALS -and
    -not (Test-Path -LiteralPath $env:GOOGLE_APPLICATION_CREDENTIALS -PathType Leaf)) {
    throw 'GOOGLE_APPLICATION_CREDENTIALS does not point to an existing file.'
}

Set-Location $projectRoot
dart run bin/server.dart
