# Teams Caption Saver - Windows installer.
# One-liner:
#   irm https://raw.githubusercontent.com/chneau/teams-caption-saver/master/scripts/install.ps1 | iex
#
# Downloads the latest release, unpacks it to
# %LOCALAPPDATA%\TeamsCaptionSaver, copies that path to the clipboard and opens
# the Chromium extensions page.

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

# Ready to paste into the "Load unpacked" dialog.
try {
	Set-Clipboard -Value $installDir
	Write-Host "Folder path copied to clipboard." -ForegroundColor Green
} catch {
	# Clipboard unavailable (e.g. non-interactive session); path is printed.
}

# Find an installed Chromium browser (Chrome, Edge, Brave) and open its
# extensions page directly. Firefox cannot load these unpacked builds.
$browserExe = $null
foreach ($name in @("chrome.exe", "msedge.exe", "brave.exe")) {
	$key = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\$name"
	$item = Get-Item -Path $key -ErrorAction SilentlyContinue
	$candidate = if ($item) { $item.GetValue("") } else { $null }
	if ($candidate -and (Test-Path $candidate)) {
		$browserExe = $candidate
		break
	}
}

if (-not $browserExe) {
	$fallbacks = @(
		"$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
		"${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
		"$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe",
		"${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
		"$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
		"$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe",
		"$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe"
	)
	$browserExe = $fallbacks |
		Where-Object { Test-Path $_ } |
		Select-Object -First 1
}

Write-Host ""
Write-Host "Installed to: $installDir" -ForegroundColor Green
Write-Host "Load it in Chrome / Edge / Brave:" -ForegroundColor Yellow
Write-Host "  1. Enable Developer mode (top right)"
Write-Host "  2. Click 'Load unpacked'"
Write-Host "  3. Paste the path (already on your clipboard) and confirm"
Write-Host ""

if ($browserExe) {
	try {
		# Passing chrome://extensions as an argument is ignored by Chromium, so
		# open a fresh window, make sure it has focus and type the URL instead.
		$extensionsUrl = if ($browserExe -match "msedge\.exe$") {
			"edge://extensions"
		} elseif ($browserExe -match "brave\.exe$") {
			"brave://extensions"
		} else {
			"chrome://extensions"
		}

		Add-Type -AssemblyName System.Windows.Forms
		try {
			Add-Type -Namespace InstallerNative -Name Win32 -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
'@
		} catch {
			# Activation helpers unavailable; plain SendKeys still runs below.
		}
		try {
			Add-Type -AssemblyName Microsoft.VisualBasic
		} catch {
			# AppActivate fallback unavailable.
		}

		Start-Process -FilePath $browserExe -ArgumentList "--new-window", "about:blank"

		# Wait for the new browser window, then force it to the foreground so
		# SendKeys cannot type the URL into the terminal that ran the script.
		$browserName = [System.IO.Path]::GetFileNameWithoutExtension($browserExe)
		$browserProc = $null
		for ($i = 0; $i -lt 40; $i++) {
			Start-Sleep -Milliseconds 250
			$browserProc = Get-Process -Name $browserName -ErrorAction SilentlyContinue |
				Where-Object { $_.MainWindowHandle -ne 0 } |
				Select-Object -First 1
			if ($browserProc) { break }
		}

		if (-not $browserProc) {
			throw "No $browserName window appeared, so the address bar cannot be focused."
		}

		$hwnd = $browserProc.MainWindowHandle
		try {
			[InstallerNative.Win32]::ShowWindow($hwnd, 9) | Out-Null # SW_RESTORE
			[InstallerNative.Win32]::SetForegroundWindow($hwnd) | Out-Null
		} catch {}
		try {
			[Microsoft.VisualBasic.Interaction]::AppActivate($browserProc.Id) | Out-Null
		} catch {}
		Start-Sleep -Milliseconds 500

		[System.Windows.Forms.SendKeys]::SendWait("^l")
		Start-Sleep -Milliseconds 250
		[System.Windows.Forms.SendKeys]::SendWait("$extensionsUrl{ENTER}")
		Write-Host "Opening $extensionsUrl in $browserExe ..." -ForegroundColor Cyan
		return
	} catch {
		Write-Host "Could not open the extensions page automatically: $($_.Exception.Message)" -ForegroundColor DarkYellow
		# Fall through to the manual instructions below.
	}
}

Write-Host "Open the extensions page manually: chrome://extensions" -ForegroundColor Yellow
try {
	Start-Process "explorer.exe" $installDir
} catch {
	# Explorer unavailable (e.g. Server Core); the path is printed above.
}
