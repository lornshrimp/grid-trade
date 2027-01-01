# Windows 构建脚本：通过 ASCII 盘符别名绕过 Flutter/MSBuild 不支持中文路径的问题
# 用法：pwsh -File tools\build_windows.ps1 [-Mode release|debug] [-Run]
param(
  [ValidateSet('release','debug')] [string]$Mode = 'release',
  [switch]$Run
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot          # 项目根（中文路径）
$drive = 'X'
if (-not (Test-Path "${drive}:\")) { subst "${drive}:" $root }
$app = "${drive}:\app"
if (-not (Test-Path "$app\pubspec.yaml")) { throw "盘符别名 ${drive}: 未指向项目根：$root" }

Push-Location $app
try {
  # 可选：通过环境变量 GRID_TRADE_CMAKE_PATH 指定带同目录 VC 运行库的 CMake 副本
  # （某些受限 Windows 主机上 System32 的 VC 运行库不可读，会导致 VS 自带 cmake 以 0xC0000022 退出）。
  $localCmake = $env:GRID_TRADE_CMAKE_PATH
  if ((-not $env:FLUTTER_CMAKE_PATH) -and $localCmake -and (Test-Path -LiteralPath $localCmake)) {
    $env:FLUTTER_CMAKE_PATH = $localCmake
  }
  & flutter pub get
  if ($Mode -eq 'debug') { & flutter build windows --debug } else { & flutter build windows --release }
  if ($LASTEXITCODE -ne 0) { throw "flutter build 失败（exit $LASTEXITCODE）" }
  $out = "$app\build\windows\x64\runner\$((Get-Culture).TextInfo.ToTitleCase($Mode))\grid_trade_app.exe"
  Write-Host "构建完成: $out"
  if ($Run) { Start-Process $out }
} finally { Pop-Location }
