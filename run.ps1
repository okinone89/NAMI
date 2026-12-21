#Requires -Version 5.1
[CmdletBinding()]
param(
    [switch]$CI,
    [ValidateSet('all', 'frontend', 'backend', 'browser', 'smoke')]
    [string]$Suite = 'all',
    [switch]$DockerDev,
    [switch]$Docker,
    [switch]$DockerStop,
    [switch]$Dev,
    [switch]$Setup,
    [switch]$ResetEditorPassword,
    [string]$Urls = $env:ASPNETCORE_URLS
)

$ErrorActionPreference = 'Stop'
if ($Setup -and $ResetEditorPassword) { throw 'Choose either -Setup or -ResetEditorPassword.' }
$environment = if ($Dev) { 'Development' } else { 'Production' }
$configuration = if ($Dev) { 'Debug' } else { 'Release' }
$previousAspNetEnvironment = $env:ASPNETCORE_ENVIRONMENT
$previousDotNetEnvironment = $env:DOTNET_ENVIRONMENT

Push-Location -LiteralPath $PSScriptRoot
try {
    if ($CI) {
        $project = "nami-ci-$([guid]::NewGuid().ToString('N'))"
        $compose = @('compose', '-p', $project, '-f', 'compose.ci.yaml')
        New-Item -ItemType Directory -Force "artifacts/$project" | Out-Null
        $previousSuite = $env:NAMI_SUITE
        try {
            $env:NAMI_SUITE = $Suite.ToLowerInvariant()
            & docker @compose up --build --exit-code-from tests
            $result = $LASTEXITCODE
        }
        finally {
            $env:NAMI_SUITE = $previousSuite
            try {
                & docker @compose cp tests:/workspace/artifacts/. "artifacts/$project/"
                if ($LASTEXITCODE -ne 0 -and $result -eq 0) { $result = 1 }
            }
            finally {
                & docker @compose down --volumes --rmi local
                if ($LASTEXITCODE -ne 0 -and $result -eq 0) { $result = 1 }
            }
        }
        exit $result
    }
    if ($DockerDev) { & docker compose -f compose.dev.yaml up; exit $LASTEXITCODE }
    if ($Docker) { & docker compose up -d --build; exit $LASTEXITCODE }
    if ($DockerStop) { & docker compose down; exit $LASTEXITCODE }

    $env:ASPNETCORE_ENVIRONMENT = $environment
    $env:DOTNET_ENVIRONMENT = $environment
    if ($Setup -or $ResetEditorPassword) {
        $command = if ($Setup) { '--setup' } else { '--reset-editor-password' }
        & dotnet run --project src/Nami.Api --configuration $configuration --no-launch-profile -- $command
        exit $LASTEXITCODE
    }

    # npm.cmd works with Windows installations that also ship an npm.ps1 shim.
    $npm = if ($env:OS -eq 'Windows_NT') { 'npm.cmd' } else { 'npm' }
    $vite = if ($env:OS -eq 'Windows_NT') { 'vite.cmd' } else { 'vite' }
    $installedLock = Get-Item 'frontend/node_modules/.package-lock.json' -Force -ErrorAction SilentlyContinue
    if (-not (Test-Path "frontend/node_modules/.bin/$vite") -or
        -not $installedLock -or
        (Get-Item 'frontend/package-lock.json').LastWriteTimeUtc -gt $installedLock.LastWriteTimeUtc) {
        & $npm --prefix frontend ci
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    }

    & $npm --prefix frontend run build -- --outDir ../src/Nami.Api/wwwroot --emptyOutDir
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    [string[]]$listenerArgs = if ($Urls) {
        @('--urls', $Urls)
    } elseif ($Dev) {
        @('--urls', 'http://127.0.0.1:5080')
    } else {
        @('--local-https')
    }
    & dotnet run --project src/Nami.Api --configuration $configuration --no-launch-profile -- @listenerArgs
    exit $LASTEXITCODE
}
finally {
    $env:ASPNETCORE_ENVIRONMENT = $previousAspNetEnvironment
    $env:DOTNET_ENVIRONMENT = $previousDotNetEnvironment
    Pop-Location
}
