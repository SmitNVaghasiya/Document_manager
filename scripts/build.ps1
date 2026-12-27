# Release APKs (one per ABI) with build number = commit count. Commit first.
#   pwsh scripts/build.ps1
# Phone: app-arm64-v8a-release.apk · emulator: app-x86_64-release.apk (frontend/build/app/outputs/flutter-apk/)
$ErrorActionPreference = 'Stop'
$app = Join-Path (Split-Path $PSScriptRoot -Parent) 'frontend'
$build = git rev-list --count HEAD
Push-Location $app
try {
  # ponytail: same Flutter quirk as Photos_Cleaner — a stale registrant after `flutter test` can break one release compile.
  Remove-Item 'android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java' -ErrorAction SilentlyContinue
  flutter build apk --release --split-per-abi --build-number=$build
} finally { Pop-Location }
