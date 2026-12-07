# Teams Caption Saver - Windows installer.
# One-liner:
#   irm https://raw.githubusercontent.com/chneau/teams-caption-saver/master/scripts/install.ps1 | iex
#
# Downloads the latest release, unpacks it to %LOCALAPPDATA%\TeamsCaptionSaver
# and tells you how to load it (loading unpacked extensions cannot be fully
# scripted by Chrome).

$ErrorActionPreference = "Stop"

$repo = "chneau/teams-caption-saver"
$zipUrl = "https://github.com/$repo/releases/latest/download/teams-caption-saver.zip"
$installDir = Join-Path $env:LOCALAPPDATA "TeamsCaptionSaver"
$zipPath = Join-Path $env:TEMP "teams-caption-saver.zip"

Write-Host "Downloading Teams Caption Saver..." -ForegroundColor Cyan
Invoke-WebRequest -Uri $zipUrl -OutFile $zipPath -UseBasicParsing

Write-Host "Installing to $installDir ..." -ForegroundColor Cyan
if (Test-Path $installDir) {
	Remove-Item $installDir -Recurse -Force
}
Expand-Archive -Path $zipPath -DestinationPath $installDir -Force
Remove-Item $zipPath -Force

# The archive may contain a single nested folder; point at manifest.json's dir.
$manifest = Get-ChildItem -Path $installDir -Filter manifest.json -Recurse |
	Select-Object -First 1
if ($manifest) {
	$installDir = $manifest.Directory.FullName
}

Write-Host ""
Write-Host "Installed to: $installDir" -ForegroundColor Green
Write-Host "Load it in Chrome / Edge / Brave:" -ForegroundColor Yellow
Write-Host "  1. Open the extensions page (chrome://extensions)"
Write-Host "  2. Enable Developer mode (top right)"
Write-Host "  3. Click 'Load unpacked' and select the folder above"
Write-Host ""

try {
	Start-Process "explorer.exe" $installDir
} catch {
	# Explorer is unavailable (e.g. Server Core); the path is printed above.
}
