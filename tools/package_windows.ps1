# 一键构建 Windows Release 并生成 Inno Setup 安装包
# 用法：pwsh -File tools\package_windows.ps1 [-SkipBuild]
param(
  [switch]$SkipBuild
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$pubspec = Join-Path $root 'app\pubspec.yaml'
$versionLine = Select-String -Path $pubspec -Pattern '^version:\s*(.+)$' | Select-Object -First 1
if (-not $versionLine) { throw "无法从 app\pubspec.yaml 读取 version" }
$version = ($versionLine.Matches[0].Groups[1].Value.Trim() -split '\+')[0]
if ($version -notmatch '^\d+\.\d+\.\d+$') { throw "版本号格式异常：$version" }

# 名称与副标题同样以 app_info.dart 为唯一来源（安装包的 AppName / AppVerName 用），避免 iss 里再抄一份文案
$appInfo = Join-Path $root 'app\lib\src\app_info.dart'
$nameLine = Select-String -Path $appInfo -Pattern "kAppName\s*=\s*'([^']+)'" | Select-Object -First 1
if (-not $nameLine) { throw "无法从 app\lib\src\app_info.dart 读取 kAppName" }
$appName = $nameLine.Matches[0].Groups[1].Value
$taglineLine = Select-String -Path $appInfo -Pattern "kAppTagline\s*=\s*'([^']+)'" | Select-Object -First 1
if (-not $taglineLine) { throw "无法从 app\lib\src\app_info.dart 读取 kAppTagline" }
$tagline = $taglineLine.Matches[0].Groups[1].Value

if (-not $SkipBuild) {
  & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'build_windows.ps1') -Mode release
  if ($LASTEXITCODE -ne 0) { throw "Windows Release 构建失败（exit $LASTEXITCODE）" }
}

$isccCandidates = @(
  (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe'),
  'C:\Program Files (x86)\Inno Setup 6\ISCC.exe',
  'C:\Program Files\Inno Setup 6\ISCC.exe'
)
$iscc = $isccCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) {
  $cmd = Get-Command iscc.exe -ErrorAction SilentlyContinue
  if ($cmd) { $iscc = $cmd.Source }
}
if (-not $iscc) {
  throw "未找到 Inno Setup 编译器 ISCC.exe，请先安装：winget install --id JRSoftware.InnoSetup -e"
}

$iss = Join-Path $PSScriptRoot 'installer\grid_trade.iss'
$dist = Join-Path $root 'dist'
if (-not (Test-Path $dist)) { New-Item -ItemType Directory -Path $dist | Out-Null }
& $iscc "/DAppVersion=$version" "/DAppName=$appName" "/DAppTagline=$tagline" $iss
if ($LASTEXITCODE -ne 0) { throw "Inno Setup 编译失败（exit $LASTEXITCODE）" }

$setup = Join-Path $dist "GridTrade-Setup-$version.exe"
if (-not (Test-Path $setup)) { throw "未生成安装包：$setup" }
$item = Get-Item $setup
Write-Host ("安装包已生成：{0}（{1:N1} MB）" -f $item.FullName, ($item.Length / 1MB))