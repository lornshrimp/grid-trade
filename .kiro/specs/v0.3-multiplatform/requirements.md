# v0.3 macOS 与移动端适配 — 需求（requirements）

> Spec：`v0.3-multiplatform` ｜ 状态：**待开发（规划）**
> 事实来源：`docs/02-需求基线.md`（R-50 平台与非功能、Q7）、`docs/03-技术方案.md` 第 4/9/14 节；当前仅 Windows 端完成构建验证，`app/` 已带 macos / android / ios 壳但未验证。

## 需求 1：多端可构建、可运行

**用户故事**：作为家庭投资者，我希望同一套核心与界面代码能在 macOS 桌面、Android 和 iOS 手机端构建运行，以便在常用设备上使用同一份本地数据与算法。

**验收标准**

1.1 macOS 桌面端可通过构建脚本或 `flutter build macos` 产出可运行应用，界面按宽屏（≥1000px 侧栏）布局展示，数据库默认路径为 `~/Library/Application Support/grid_trade/grid_trade.sqlite`（或 `GRID_TRADE_DB` 覆盖）。

1.2 Android 端可产出安装包并在模拟器/真机启动：使用底部导航（5 页）、支持文件选择导入交易流水 Excel 与选择数据库路径，不请求与功能无关的权限。

1.3 iOS 端可在 macOS 构建环境完成模拟器运行：布局适配安全区与触控尺寸，数据库路径使用应用支持目录，不依赖 Windows 专有路径或脚本。

1.4 平台差异集中在少量适配点（数据库路径、密钥/凭据库、文件选择、构建脚本），`core_models` / `core_calc` 代码零改动复用，`app/` 仅在适配层与必要布局分支出现平台判断。

1.5 各端完成最小冒烟（启动 → 空库 → 导入/添加标的 → 计算 → 决策台有数据）并将构建环境、命令、结果记录进 `docs/`；`README.md`、`tech.md` 同步更新平台状态。