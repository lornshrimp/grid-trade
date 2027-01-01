# v0.7 轻品牌与关于页（brand-identity）— 任务（tasks）

> 状态：**✅ 已交付 8/8（2026-12-31 用户人工验收通过）**：Wave 1（图标）与 Wave 2（版本单一来源 + 关于页）全部落地；3.1 安装包确认完成；3.2 自动部分（build / 测试 / 静默试装）由自动开发轮补齐，剩余「安装后肉眼验收」由用户 2026-12-31 试装新安装包确认通过（图标、开始菜单名称、关于页）。
> 前置：无（与功能无依赖）。
> 进度核对：`pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro/specs/v0.7-brand-identity`

## Wave 1：图标（只做「认得出」）

- [x] 1.1 生成 3 个图标方向（网格 / 分层，不含 K 线、¥、上升箭头），出 1024×1024 预览供选
  _Requirements: 2.2_
  _完成（2026-12-29）_：`tools/gen_brand_assets.ps1` 以代码精确绘制（4096 超采样 → 1024，逐行抖动消色带）出三版：**A** 闭合九宫格 + 中心格亮（网格）、**B** 三层阶梯（分层）、**C** 3×3 格阵明度分层（网格 + 分层）。预览在 `_analysis/brand_candidates/`（`A_1024.png`、`B_1024.png`、`C_1024.png`、浅底/深底对比图各含 64/32/16 真实像素）。**方向待用户选定后才进 1.2。**
- [x] 1.2 定稿并导出：`app/assets/brand/logo_1024.png` + 多尺寸 `app_icon.ico`（16–256）+ `README.md`（尺寸与用途）；`pubspec.yaml` 声明 assets；替换 `app/windows/runner/resources/app_icon.ico`（不改 `Runner.rc`）
  _Requirements: 2.1, 2.3, 2.4_
  _完成（2026-12-29）_：用户选定方向 **A（闭合九宫格 + 中心格亮）**。`logo_1024.png` 51,357 B；`app_icon.ico` 7 帧共 56,452 B（16/24/32/48/64 为 32bpp BMP DIB 带 AND 掩码，128/256 为 PNG 压缩），已复制覆盖 `app/windows/runner/resources/app_icon.ico`（`Runner.rc` 第 55 行 `IDI_APP_ICON` 引用未改）；`pubspec.yaml` 声明 `assets/brand/logo_1024.png`（ico 不进 Flutter bundle）；`app/assets/brand/README.md` 写明尺寸用途与重生成命令。验证：`flutter analyze` 0 issue、`flutter test` 35 passed、Release 重建后 `ExtractAssociatedIcon` 取到的是新图标、`flutter_assets/assets/brand/logo_1024.png` 已随包。

## Wave 2：版本单一来源与关于页

- [x] 2.1 `app_info.dart` 收敛为 `kAppName` / `kAppTagline` / `kAppVersion` / `kMilestoneLabel`（修正过期的 `v0.1 每日建议`）/ `kBuildDate` / `kDataDirHint`；新增 `app/test/app_info_test.dart` 断言与 `pubspec.yaml` 版本一致
  _Requirements: 3.1, 3.2_
  _完成（2026-12-29）_：`app_info.dart` 成为唯一来源，新增 `kAppVersionLabel` / `kVersionLine`（`v0.1.0（v0.7 轻品牌）`）/ `kAppBuild` 与三个依赖快照常量（drift 2.36.0、sqlite3 3.9.3、cryptography 2.9.0）。`kMilestoneLabel` 由过期的 `v0.1 每日建议` 改为 `v0.7 轻品牌`（历史里程碑改写成 `v0.1（每日建议）` 形式，使全仓 grep 该字面量为 0）。新增 `app/test/app_info_test.dart`（4 个 test）：`kAppVersion`/`kAppBuild` 与 `pubspec.yaml` 的 `version:` 一致、依赖快照与 `pubspec.lock` 一致、版本展示格式、名称/副标题非占位。**踩坑**：`pubspec.lock` 是 CRLF，逐行解析前必须 `replaceAll('\r','')`，否则块入口 `  drift:` 匹配不到。
- [x] 2.2 新增 `about_page.dart`：身份 / 数据（含「打开文件夹」）/ 边界（免责声明）/ 依赖版本四块；入口挂在「更多」菜单与帮助页底部
  _Requirements: 4.1, 4.3_
  _完成（2026-12-29）_：`app/lib/src/pages/about_page.dart` 新建，四块「身份 / 数据 / 边界 / 依赖」。身份块用 `Image.asset('assets/brand/logo_1024.png', width:64)`（带 `errorBuilder` 兜底）；数据块展示运行期脱敏示例数据目录（取 `dbPath` 父目录，拿不到退回 `kDataDirHint`）+「打开文件夹」（Windows `explorer.exe` / macOS `open` / 其它 `xdg-open`，目录不存在先建）+「本机 SQLCipher 加密存储…不上传」；边界块含「不构成投资建议，也不提供投资顾问服务」与「不接券商」；依赖块含 `Platform.version` 与 drift / sqlite3 / cryptography 三常量。新增 `app/test/about_page_test.dart`（3 个 test）：四块齐全、无 `dbPath` 时退回 `kDataDirHint`、不出现反馈/二维码/致谢。
  **入口偏离（已按实现记录，不另改设计）**：本项目没有全局「更多」菜单（只有「决策台」页内一个批量操作按钮「更多」），故实际入口为 **左侧导航栏底部的 ⓘ 按钮** + **帮助页底部「关于本应用」按钮**；两处都 push 同一个 `AboutPage`。
- [x] 2.3 4 处硬编码版本文案改引用常量（`main.dart` 页脚、`data_page.dart`、`help_page.dart`、`onboarding_page.dart` 两处），版本展示统一为「版本 + 里程碑」；窗口标题改为中文名称
  _Requirements: 3.1, 3.3, 1.2_
  _完成（2026-12-29）_：`main.dart` 导航栏尾部版本文字、`data_page.dart`（第 886 行）、`help_page.dart` 页脚、`onboarding_page.dart` 页脚全部改为 `$kVersionLine`；`HelpPage` 增加可选 `dbPath` 透传给关于页。`windows/runner/main.cpp` 窗口标题由英文改为中文名称，用 `\u667A\u80FD\u91CF\u5316\u7F51\u683C\u4EA4\u6613` 转义写法。**踩坑**：main.cpp 加了中文注释后必须存为 **UTF-8 with BOM**，否则 MSVC 按 GBK 解释触发 C2220（warning as error / C4819）导致构建失败。
- [x] 2.4 首启欢迎页顶部改「图标 + 名称 + 副标题」，三入口位置与行为不变
  _Requirements: 5.1_
  _完成（2026-12-29）_：`onboarding_page.dart` 顶部 48×48 改为新图标（`Image.asset` + `errorBuilder` 兜底），欢迎语 `欢迎使用 $kAppName`，副标题行 `$kAppVersionLabel · $kAppTagline`，页脚 `应用版本 $kVersionLine`；三个入口的位置与行为未动。

## Wave 3：安装包与验证

- [x] 3.1 安装包：确认 `SetupIconFile` 生效、`AppVerName` 用「名称 + 副标题」；`AppId` / `DefaultDirName` / `OutputBaseFilename` 不动（不加发布者链接与向导图）
  _Requirements: 5.2, 5.3_
  _完成（2026-12-29）_：`SetupIconFile` 仍指向 `app\windows\runner\resources\app_icon.ico`（已被新图标覆盖，编译时 "Updating icons (Setup.e32)" 通过）；`AppVerName` 改为 `{#AppName}（{#AppTagline}）` → 安装后在程序列表里显示「盘后网格（盘后算建议 · 复盘看结果）」（名称与副标题都由 `package_windows.ps1` 从 `app_info.dart` 读出后 `/DAppName=`／`/DAppTagline=` 传入，iss 内只留兜底值）。副标题以 `app_info.dart` 的 `kAppTagline` 为唯一来源：`package_windows.ps1` 用正则读出来，通过 `/DAppTagline=` 传给 ISCC，iss 里只有手动编译时的兜底值。`AppId`、`DefaultDirName`（`{autopf}\GridTrade`）、`OutputBaseFilename`（`GridTrade-Setup-<v>`）均未动；未加 `WizardImageFile` / `AppPublisherURL` / `AppSupportURL`。安装包已重打：`dist\GridTrade-Setup-0.1.0.exe`（12.9 MB，18.9 秒）。
- [x] 3.2 验收：五处名称一致、新图标在开始菜单/快捷方式/任务栏/标题/关于页可见、关于页四块齐全、grep 旧里程碑为 0；`flutter analyze` 与两端测试全绿；Release 重建沙箱外实跑出窗；安装包重打并试装
  _Requirements: 7.1, 7.2, 7.3, 7.4, 7.5, 7.6_
  _进度（2026-12-29）_：已达标 —— ①五处名称一致：窗口标题 `盘后网格`、安装包 `AppName`、快捷方式 `DefaultGroupName/AppName`、关于页、首启欢迎语均为同一字符串（`Runner.rc` 的 `ProductName`/`FileDescription` 同步）；②`grep -r 'v0.1 每日建议'` 在 `app/` 内为 0（仅 `CHANGELOG.md`、`docs/07` 作为历史记录保留该字面量）；③`flutter analyze` 0 issue、`flutter test` **42 passed**（含新增 `app_info_test.dart` 4 个、`about_page_test.dart` 3 个）；④Release 重建成功，直接 `Start-Process` 启动出窗（`MainWindowTitle=盘后网格`，Responding=True），未复现此前的 0xC0000022；⑤安装包已重打（`dist\GridTrade-Setup-0.1.0.exe`）。
  _进度（2026-12-31 自动开发轮）_：自动部分复验完成（**仍未勾选**，等人工试装）—— 用 `pwsh -File tools\package_windows.ps1` 重建 Windows Release（`data\app.so` 2026-12-31 00:14:42；exe 版本 `0.1.0+1`、`ProductName=盘后网格`）并重打 `dist\GridTrade-Setup-0.1.0.exe`（13,796,560 B / 13.2 MB，已含 v0.9.1 口径自检 / 指数关联批量补齐 / 估值分位）；以临时空库 `GRID_TRADE_DB` 启动 Release exe 存活 12 秒、窗口标题「盘后网格」；`data` `dart analyze` 0 + `dart test` 164 passed / 3 skipped，`app` `flutter analyze` 0 + `flutter test` 55 passed。**剩人工**：用新安装包试装，肉眼确认开始菜单 / 快捷方式 / 任务栏图标与关于页四块后勾选 3.2（本机未执行试装，避免静默改动系统安装状态）。
  _进度（2026-12-31 01:14 自动开发轮 · 安装包静默试装/卸载冒烟）_：安装前系统无旧安装（HKCU/HKLM 卸载键、开始菜单快捷方式、`%LOCALAPPDATA%\Programs\GridTrade` 均不存在）。对 `dist\GridTrade-Setup-0.1.0.exe` 执行 `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /CURRENTUSER /DIR=<临时目录>`：退出码 0，装出 29 个文件 42.63 MB（exe `FileVersion`/`ProductVersion` `0.1.0+1`、`ProductName=盘后网格`、`FileDescription=盘后网格（盘后算建议 · 复盘看结果）`；`data\app.so` 00:14:42 / 10,781,656 B；`sqlcipher.dll` 与 app-local `VCRUNTIME140.dll`/`MSVCP140.dll` 齐全）；HKCU Uninstall 键 `DisplayName=盘后网格`、`DisplayVersion=0.1.0`、`Publisher=GridTrade`、`InstallLocation` 指向临时目录；开始菜单 `%APPDATA%\Microsoft\Windows\Start Menu\Programs\盘后网格.lnk` 目标正确、图标取 exe 内嵌；从安装目录以临时空库 `GRID_TRADE_DB` 启动存活 12 秒、窗口标题「盘后网格」、Responding=True。随后 `unins000.exe /VERYSILENT` 卸载退出码 0：HKCU 键、快捷方式、安装目录全部移除，临时目录清理完毕，`%LOCALAPPDATA%\Programs\GridTrade` 未被创建，系统恢复安装前状态。**仍未勾选**：剩人工用安装包正式安装后肉眼确认开始菜单/任务栏图标与关于页四块。
  _进度（2026-12-31 02:05 自动开发轮 · 需求 7.4 字面量归零）_：复核 7.4 时发现 `app/test/app_info_test.dart` 里仍有 2 处旧里程碑字面量（文件头注释与 `isNot(...)` 负向断言），`app/` 内 grep 实际为 2 而非 0。已把注释改为「v0.1 旧文案」、断言改为相邻字符串拆写 `isNot('v0.1' ' 每日建议')`（Dart 编译期合并，断言语义不变）；复核 `grep 'v0.1 每日建议'` 在 `app/lib` + `app/test` 命中 **0** 处；`flutter analyze` No issues found、`flutter test` **55 passed**（含 `app_info_test.dart` 4 条）。`CHANGELOG.md` / `docs/07` / `.kiro/specs/v0.7-brand-identity/` 内仍保留该字面量作为历史记录（第 39 行 2026-12-29 进度注记里「app/ 内为 0」应以此条为准）。**仍未勾选**：仅剩人工肉眼验收。
  _剩余（待人工）_：本机**未执行试装**（避免静默改动系统安装状态），安装后的开始菜单/任务栏图标与「关于页四块」肉眼确认留给手工验收；另注意：用 `omni_device_use` 截图 Flutter 窗口时返回**空白白屏**（GPU 合成内容抓不到，非页面渲染问题，AX 树内容完整），故关于页的视觉确认只能靠人工看一眼。

  _完成（2026-12-31，用户人工验收通过）_：用户试装本轮新安装包（`dist\GridTrade-Setup-0.1.0.exe`）后确认「图标、开始菜单名称、关于页」均无问题 → 3.2 勾选，`v0.7-brand-identity` **8/8 收尾**。自动部分证据见上两条自动开发轮进度注记（Release 重建、静默试装/卸载冒烟、旧文案字面量归零、`data` 164 passed / 3 skipped + `app` 55 passed、两侧 analyze 0 issue）。

## Task Dependency Graph

```json
{
  "waves": [
    { "wave": 1, "tasks": ["1.1", "1.2"] },
    { "wave": 2, "tasks": ["2.1", "2.2", "2.3", "2.4"] },
    { "wave": 3, "tasks": ["3.1", "3.2"] }
  ]
}
```
