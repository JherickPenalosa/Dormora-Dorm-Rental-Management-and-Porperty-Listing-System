param([string]$Device='android', [switch]$SlowUsb)
$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
$key = Get-Content ../frontend/.env.local | Where-Object { $_ -match '^VITE_DORMORA_RECAPTCHA_V2_SITE_KEY=' } | Select-Object -Last 1
if (!$key) { throw 'Missing public reCAPTCHA site key.' }
$key=$key.Split('=',2)[1].Trim().Trim('"').Trim("'")
if ($key -notmatch '^[A-Za-z0-9_-]+$') { throw 'Invalid public site key.' }
if ($Device -eq 'chrome') {
 flutter run -d chrome --web-hostname localhost --web-port 5173 "--dart-define=DORMORA_SITE_KEY=$key"
} else {
 $adb="$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
 function Get-DormoraDeviceState {
   $devices = & $adb devices
   if ($LASTEXITCODE) { throw 'ADB could not list connected devices.' }
   $rows = @($devices | Where-Object { $_ -match '^\S+\t\S+' })
   if ($Device -ne 'android') {
     $rows = @($rows | Where-Object { ($_ -split '\s+')[0] -eq $Device })
   }
   if ($rows.Count -gt 1) { throw 'Multiple devices connected. Use .\run-local.ps1 -Device <serial>.' }
   if (!$rows.Count) { throw 'ADB lost the phone. Reconnect it with a USB data cable and check adb devices.' }
   $serial, $state = $rows[0] -split '\s+', 2
   if ($state -eq 'unauthorized') { throw 'Unlock the phone and accept the USB debugging prompt.' }
   if ($state -ne 'device') { throw "ADB reports $serial as $state. Unplug USB, toggle USB debugging off and on, then reconnect directly to the PC." }
   return $serial
 }
 $Device = Get-DormoraDeviceState
 & $adb -s $Device reverse tcp:8100 tcp:8100
 if ($LASTEXITCODE) { throw 'USB port forwarding failed.' }
 if ($SlowUsb) {
   $abi = & $adb -s $Device shell getprop ro.product.cpu.abi
   if ($LASTEXITCODE -or !$abi) { throw 'Could not identify the phone CPU.' }
   $abi = $abi.Trim()
   if ($abi -notin 'arm64-v8a','armeabi-v7a') { throw "SlowUsb requires an ARM Android phone. Detected $abi." }
   flutter build apk --debug --split-per-abi --target-platform android-arm,android-arm64 "--dart-define=DORMORA_SITE_KEY=$key"
   if ($LASTEXITCODE) { throw 'ARM debug build failed.' }
   $apk = Get-Item "build/app/outputs/flutter-apk/app-$abi-debug.apk"
   $null = Get-DormoraDeviceState
   if ($Device -notmatch '^[a-zA-Z0-9._-]+$') { throw 'Use a USB device serial.' }
   # Pace binary writes directly to Android without storing another copy on the phone.
   Write-Host "Installing $($apk.Name). Unlock the phone and approve installation if prompted."
   $process = New-Object System.Diagnostics.Process
   $process.StartInfo.FileName = $adb
   $process.StartInfo.Arguments = "-s $Device shell -T pm install -r -t -S $($apk.Length) -"
   $process.StartInfo.UseShellExecute = $false
   $process.StartInfo.CreateNoWindow = $true
   $process.StartInfo.RedirectStandardInput = $true
   $stream = $apk.OpenRead()
   try {
     $null = $process.Start()
     $buffer = New-Object byte[] 32768
     try {
       while (($count = $stream.Read($buffer,0,$buffer.Length)) -gt 0) {
         $process.StandardInput.BaseStream.Write($buffer,0,$count)
         Start-Sleep -Milliseconds 6
       }
     } finally {
       $process.StandardInput.Close()
     }
     $process.WaitForExit()
     if ($process.ExitCode) { throw 'Android installation failed. Check the package manager output above.' }
   } finally {
     $stream.Dispose()
     $process.Dispose()
   }
   & $adb -s $Device shell am start -W -n com.example.mobile/.MainActivity
   if ($LASTEXITCODE) { throw 'Could not launch Dormora.' }
   Write-Host "For hot reload, run flutter attach -d $Device"
   return
 }
 flutter run -d $Device "--dart-define=DORMORA_SITE_KEY=$key"
 if ($LASTEXITCODE) {
   $null = Get-DormoraDeviceState
   throw 'Flutter failed while the device was connected. Check the Flutter output and any installation prompt on the phone.'
 }
}
