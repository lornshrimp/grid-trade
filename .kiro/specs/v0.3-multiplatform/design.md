# v0.3 macOS 与移动端适配 — 设计（design）

> 输入：`requirements.md`、`docs/03-技术方案.md`、`app/` 现有四端壳与响应式实现（`main.dart` 的 `LayoutBuilder` 断点 1000px）。
> 前提：v0.1 的加密与备份（`v0.1-daily-advice` Wave 2）已就绪，凭据库与文件选择是加密方案的依赖。

## 1. 平台适配点清单

| 适配点 | Windows（现状） | macOS | Android | iOS |
|---|---|---|---|---|
| 数据库路径 | `%LOCALAPPDATA%\grid_trade\grid_trade.sqlite` | `~/Library/Application Support/grid_trade/` | 应用私有文件目录 | 应用支持目录 |
| 路径覆盖 | `GRID_TRADE_DB` 环境变量 | 保持 | 不支持环境变量，改用设置页/导入 | 同 Android |
| 密钥存储 | DPAPI（`flutter_secure_storage`） | Keychain | Keystore | Keychain |
| 文件选择 | 文件路径输入框 | 文件选择器 | SAF 文件选择器（返回可读字节/缓存副本） | DocumentPicker |
| 构建 | `tools/build_windows.ps1`（ASCII 盘符别名） | `tools/build_macos.sh` | `flutter build apk --release` | `flutter build ios --simulator` / Xcode |
| 忽略目录 | `app/build` 等 | 同 | 同 | 同 |

- 路径与密钥统一收口到 `app/lib/src/platform/`（新增），其他页面不写平台判断。
- `ExcelImporters` 只接受字节输入，天然跨端；移动端由文件选择器读入字节后调用。

## 2. 响应式与交互

- 断点沿用现状：宽 ≥ 1000px 用 `NavigationRail`；窄屏用 `NavigationBar`（5 页，`IndexedStack` 保活）。
- 移动端：宽表改为横向滑动 + 关键列优先；弹窗改为全屏或底部弹层；日期/数值输入适配软键盘。
- 复盘看板宽表与计算过程表在移动端提供精简视图，完整表格留给桌面端导出。

## 3. 构建与验证矩阵

| 平台 | 构建环境 | 验证方式 | 通过标准 |
|---|---|---|---|
| macOS | Mac + Xcode（需实体/云 Mac） | `flutter build macos` + 启动冒烟 | 启动进入空态、可导入/同步/计算、宽屏布局正常 |
| Android | 任意带 Android SDK 环境 | `flutter build apk --release` + 模拟器冒烟 | 安装启动、底部导航、导入与计算链路可用 |
| iOS | Mac + Xcode + 签名 | 模拟器 `flutter run` | 布局安全区正常、核心链路可用 |

- 冒烟脚本沿用 `packages/data/tool/smoke_*.dart` 的合成数据思路，不依赖真实家庭数据。
- 每端验证结果追加到 `docs/10-多端构建说明.md`（新增文档），并更新 `tech.md` 平台状态表。

## 4. 风险与依赖

- 无 Mac 环境无法执行 macOS/iOS 构建与签名；需先确认可用构建设备。
- `sqlcipher_flutter_libs`、`flutter_secure_storage`、文件选择插件需要在各端验证打包（与 `v0.1-daily-advice` 2.2/2.3 协同）。
- 移动端数据库体积与内存：实数据全量物化库约数百 MB，需验证移动端打开与查询性能，必要时按需物化。
- 平台差异若扩散到业务页面，说明抽象不足，应在评审时收敛回适配层。