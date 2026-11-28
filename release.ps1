param([string]$Notes = "Pembaruan", [switch]$SkipBuild)
$ErrorActionPreference = "Stop"
$repo = "gradilearn/shizai-manager"

$m = Select-String -Path pubspec.yaml -Pattern '^version:\s*(\S+)\+(\d+)'
$ver = $m.Matches[0].Groups[1].Value
$build = [int]$m.Matches[0].Groups[2].Value

if (-not $SkipBuild) {
  flutter build apk --release
  if ($LASTEXITCODE -ne 0) { throw "Build gagal" }
}

gh release create "v$ver" "build\app\outputs\flutter-apk\app-release.apk" --repo $repo --title "v$ver" --notes $Notes
if ($LASTEXITCODE -ne 0) { throw "Release gagal" }

$json = [ordered]@{
  build = $build; version = $ver
  apk_url = "https://github.com/$repo/releases/download/v$ver/app-release.apk"
  notes = $Notes
} | ConvertTo-Json
[System.IO.File]::WriteAllText("$PWD\version.json", $json, (New-Object System.Text.UTF8Encoding $false))

git add version.json
git commit -m "Rilis v$ver"
git push