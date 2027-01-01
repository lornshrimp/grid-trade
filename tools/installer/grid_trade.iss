; 盘后网格 — Windows 安装包（Inno Setup 6）
; 由 tools\package_windows.ps1 编译；AppVersion 由脚本从 app\pubspec.yaml 读取传入。

#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif

; 名称与副标题的唯一来源是 app\lib\src\app_info.dart 的 kAppName / kAppTagline，
; package_windows.ps1 会读出来用 /DAppName、/DAppTagline 覆盖这里；此处的值只是手动编译时的兜底。
#ifndef AppName
  #define AppName "盘后网格"
#endif
#ifndef AppTagline
  #define AppTagline "盘后算建议 · 复盘看结果"
#endif

#define AppPublisher "GridTrade"
#define AppExeName "grid_trade_app.exe"

[Setup]
AppId={{8F6C2B10-7B7A-4D8D-9F39-6C2E7A1D5B41}
AppName={#AppName}
AppVersion={#AppVersion}
; 需求 5.2：AppVerName 用「名称 + 副标题」，不带版本号（版本见安装包文件名与 VersionInfoProductVersion）
AppVerName={#AppName}（{#AppTagline}）
AppPublisher={#AppPublisher}
DefaultDirName={autopf}\GridTrade
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=..\..\dist
OutputBaseFilename=GridTrade-Setup-{#AppVersion}
SetupIconFile=..\..\app\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExeName}
UninstallDisplayName={#AppName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; 关闭自动升级检查，安装包离线可用
VersionInfoVersion={#AppVersion}.0
VersionInfoProductVersion={#AppVersion}
VersionInfoDescription={#AppName} 安装程序
VersionInfoProductName={#AppName}
VersionInfoCompany={#AppPublisher}

[Languages]
Name: "chinesesimplified"; MessagesFile: "ChineseSimplified.isl"

[Tasks]
Name: "desktopicon"; Description: "创建桌面快捷方式"; GroupDescription: "附加任务："; Flags: unchecked

[Files]
Source: "..\..\app\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExeName}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExeName}"; Description: "启动 {#AppName}"; Flags: nowait postinstall skipifsilent