# Builds the release APKs and fails if the arm64 APK asks for any permission
# outside the allowlist from ARCHITECTURE.md "## Permissions".
# Usage: powershell -File tool\check_permissions.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$allowed = @(
    'android.permission.INTERNET',
    'android.permission.ACCESS_NETWORK_STATE',
    'android.permission.CHANGE_NETWORK_STATE',
    'android.permission.ACCESS_WIFI_STATE',
    'android.permission.CHANGE_WIFI_STATE',
    'android.permission.CHANGE_WIFI_MULTICAST_STATE',
    'android.permission.NEARBY_WIFI_DEVICES',
    'android.permission.ACCESS_FINE_LOCATION',
    'android.permission.ACCESS_COARSE_LOCATION',
    'android.permission.CAMERA',
    'android.permission.POST_NOTIFICATIONS',
    'android.permission.FOREGROUND_SERVICE',
    'android.permission.FOREGROUND_SERVICE_DATA_SYNC',
    'android.permission.WAKE_LOCK',
    # Added by androidx.core to protect the app's own non-exported receivers (signature level).
    'io.github.bayraminadresi.offgridshare.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION'
)

Write-Host 'Building release APKs...'
& flutter build apk --release --split-per-abi
if ($LASTEXITCODE -ne 0) { Write-Host 'FAIL: build failed'; exit 1 }

$sdk = $env:ANDROID_HOME
if ([string]::IsNullOrEmpty($sdk)) { $sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
$bt = Join-Path $sdk 'build-tools'
if (-not (Test-Path $bt)) { Write-Host "FAIL: build-tools not found ($bt)"; exit 1 }
$latest = Get-ChildItem $bt -Directory | Sort-Object { try { [version]($_.Name -replace '-.*$', '') } catch { [version]'0.0' } } | Select-Object -Last 1
$aapt = Join-Path $latest.FullName 'aapt.exe'
if (-not (Test-Path $aapt)) { Write-Host "FAIL: aapt.exe not found ($aapt)"; exit 1 }

$apk = Join-Path $root 'build\app\outputs\flutter-apk\app-arm64-v8a-release.apk'
if (-not (Test-Path $apk)) { Write-Host "FAIL: APK not found ($apk)"; exit 1 }

$out = & $aapt dump permissions $apk
$out | ForEach-Object { Write-Host $_ }

$names = $out | ForEach-Object { if ($_ -match "^uses-permission: name='([^']+)'") { $Matches[1] } }
$bad = $names | Where-Object { $allowed -notcontains $_ }
if ($bad) {
    Write-Host ''
    Write-Host 'FAIL: permission not in allowlist:'
    $bad | ForEach-Object { Write-Host "  $_" }
    exit 1
}

$named = Join-Path $root 'build\app\outputs\flutter-apk\Off-Grid-Share-arm64-v8a.apk'
Copy-Item $apk $named -Force
Write-Host ''
Write-Host "APK: $named"
Write-Host 'OK'
exit 0
