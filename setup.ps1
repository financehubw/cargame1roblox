# One-shot Windows setup: Git, Rokit, Rojo (pinned in rokit.toml), Rojo Studio plugin, then `rojo serve`.
# Run from the project folder in PowerShell:
#   powershell -ExecutionPolicy Bypass -File .\setup.ps1
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

function Check($step) { if ($LASTEXITCODE -ne 0) { Write-Host "[FAILED] $step (exit $LASTEXITCODE)" -ForegroundColor Red; $script:failed += $step } }
$failed = @()
function Have($cmd) { [bool](Get-Command $cmd -ErrorAction SilentlyContinue) }
function RefreshPath {
    $env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
                [Environment]::GetEnvironmentVariable("Path", "User") + ";" +
                "$env:USERPROFILE\.rokit\bin"
}

Write-Host "== Checking tools ==" -ForegroundColor Cyan
foreach ($t in "git", "node", "rokit", "aftman", "rojo") {
    if (Have $t) { Write-Host "[ok]      $t" } else { Write-Host "[missing] $t" -ForegroundColor Yellow }
}

if (-not (Have git)) {
    Write-Host "== Installing Git ==" -ForegroundColor Cyan
    winget install --id Git.Git -e --accept-source-agreements --accept-package-agreements
    RefreshPath
}

if (-not (Have rokit)) {
    Write-Host "== Installing Rokit ==" -ForegroundColor Cyan
    $rel = Invoke-RestMethod "https://api.github.com/repos/rojo-rbx/rokit/releases/latest"
    $asset = $rel.assets | Where-Object { $_.name -like "*windows-x86_64.zip" } | Select-Object -First 1
    $tmp = Join-Path $env:TEMP "rokit-install"
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory $tmp | Out-Null
    Invoke-WebRequest $asset.browser_download_url -OutFile "$tmp\rokit.zip"
    Expand-Archive "$tmp\rokit.zip" -DestinationPath $tmp
    & "$tmp\rokit.exe" self-install
    RefreshPath
}

Write-Host "== Installing project tools (rokit.toml) ==" -ForegroundColor Cyan
rokit install --no-trust-check
Check "rokit install"
RefreshPath
rojo --version

Write-Host "== Installing Rojo Studio plugin ==" -ForegroundColor Cyan
rojo plugin install
Check "rojo plugin install (install Roblox Studio, open it once, then rerun)"

Write-Host ""
if ($failed.Count -gt 0) { Write-Host "Finished with errors: $($failed -join '; ')" -ForegroundColor Red }
else { Write-Host "Done." -ForegroundColor Green }
Write-Host "Manual steps:" -ForegroundColor Green
Write-Host " - Install Roblox Studio if needed: https://create.roblox.com"
Write-Host " - (Optional) Blender: https://www.blender.org"
Write-Host " - Restart Studio, open a Baseplate place, Plugins > Rojo > Connect"
Write-Host ""
Write-Host "Starting rojo serve (Ctrl+C to stop)..." -ForegroundColor Cyan
rojo serve
