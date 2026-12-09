# Builds the Google Play bundle (AAB) signed with the upload key in android/key.properties.
# Output: build\app\outputs\bundle\release\app-release.aab, copied to ..\play\ghars-v<version>.aab
$env:JAVA_HOME = (Get-ChildItem "C:\Program Files\Microsoft" -Directory -Filter "jdk-17*" | Select-Object -First 1).FullName
$env:JAVA_TOOL_OPTIONS = "-Djdk.net.unixdomain.tmpdir=E:\dev\tmp -Djava.net.preferIPv4Stack=true"
$env:ANDROID_HOME = "E:\dev\android-sdk"
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

if (-not (Test-Path "android\key.properties")) {
    Write-Warning "android\key.properties is missing: the bundle will be signed with the DEBUG key and Google Play will refuse it."
}

& E:\dev\flutter\bin\flutter.bat build appbundle --release
if ($LASTEXITCODE -ne 0) { throw "flutter build appbundle failed" }

$version = ((Select-String -Path pubspec.yaml -Pattern '^version:\s*([0-9.]+)').Matches[0].Groups[1].Value)
$out = Join-Path (Split-Path $root -Parent) "play"
New-Item -ItemType Directory -Force $out | Out-Null
Copy-Item "build\app\outputs\bundle\release\app-release.aab" (Join-Path $out "ghars-v$version.aab") -Force
Write-Host "AAB: $(Join-Path $out "ghars-v$version.aab")"
