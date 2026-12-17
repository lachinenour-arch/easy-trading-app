$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot/easy_trade_mobile"
function Invoke-FlutterStep {
  & flutter @args
  if ($LASTEXITCODE -ne 0) { throw "Flutter failed: $args" }
}
if (!(Test-Path android/gradle)) {
  $manifest = 'android/app/src/main/AndroidManifest.xml'
  $backup = [IO.File]::ReadAllBytes((Resolve-Path $manifest).Path)
  try { Invoke-FlutterStep create . --project-name easy_trade --org com.easytrade --platforms=android,ios,web }
  finally { [IO.File]::WriteAllBytes((Join-Path $PWD $manifest),$backup) }
}
Invoke-FlutterStep pub get
dart run flutter_launcher_icons
if ($LASTEXITCODE -ne 0) { throw 'Icon generation failed' }
Invoke-FlutterStep test test/guard_test.dart
Invoke-FlutterStep build apk --release
Copy-Item build/app/outputs/flutter-apk/app-release.apk "$PSScriptRoot/EasyTrade.apk"
