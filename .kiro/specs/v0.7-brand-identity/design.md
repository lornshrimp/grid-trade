# v0.7 轻品牌与关于页（brand-identity）— 设计（design）

> 状态：**✅ 已交付（2026-12-31，8/8）**；对应 `requirements.md` 与 `tasks.md`

## 1. 为什么还留这一条

按 2026-12-27 的定位修订（自用最高、不作为商品），「品牌化」原本该整条砍掉。留下的原因只有一个：**现在的状态会让我自己觉得这软件没收尾**——安装包叫 A、目录叫 B、exe 叫 C、`kMilestoneLabel` 还写着 `v0.1 每日建议`、关于入口根本不存在。这不是「不像商品」，是「不像自己认真做的东西」。

所以范围收窄成两件事：**换掉默认图标**、**把版本信息收成一个来源并加一个关于页**；改名只在 2.1 里做一次「定名 + 固化」，发布物料、品牌资产体系全部砍掉。

## 2. 关键设计取舍

### 2.1 改名（2026-12-29 决策反转）：定名「盘后网格」

- 原设计是「不改名，只固化名字」。**2026-12-29 用户复核后改为定名「盘后网格」**（英文别名沿用仓库名 `Grid Trade`），理由见 requirements 1.1：原名是功能描述句、「智能量化」与「不构成投资建议」的边界声明互相打架、8 字在任务栏被挤。
- 名称写进 `kAppName`，副标题保持「盘后算建议 · 复盘看结果」写进 `kAppTagline`。**名称 / 副标题都是单一来源**：安装包 `AppName` / `AppVerName` 由 `package_windows.ps1` 从 `app_info.dart` 读出后用 `/D` 传入 iss，iss 内只有手动编译兜底值。
- 5 处引用（窗口标题、安装包 `AppName`、快捷方式、关于页、首启欢迎语）统一走常量；C++ 侧读不到 Dart 常量，`main.cpp` 窗口标题必须手改一行——这是已知的、唯一的重复点。`Runner.rc` 的 `ProductName` / `FileDescription` 同步为中文名。
- 文件名（`grid_trade_app.exe`）、安装目录（`GridTrade`）、产物名（`GridTrade-Setup-<v>.exe`）一律不动——这三项一动，老版本升级会装成第二份，属于自伤。

### 2.2 版本单一来源 + 测试断言

- `app_info.dart` 收敛：`kAppName` / `kAppTagline` / `kAppVersion` / `kMilestoneLabel` / `kBuildDate` / `kDataDirHint`。
- `app/test/app_info_test.dart` 读 `pubspec.yaml` 的 `version:`，与 `kAppVersion` 比对，不一致直接失败。这是唯一能防住「改了代码忘改版本」的办法——本项目已经出现过一次（`kMilestoneLabel` 停在 v0.1 六个里程碑）。
- 构建日期用常量（发布前手改），不走 `--dart-define`：Windows 上注入要改 CMake 参数，收益不抵成本。

### 2.3 图标：一张图 + 一个 ico，其它都不做

- 流程：生成 3 个方向 → 我选 1 个 → 1024 png 定稿 → 导出多尺寸 ico → 入 `app/assets/brand/`。
- **已定稿（2026-12-29）：方向 A「闭合九宫格 + 中心格亮」**。生成器是 `tools/gen_brand_assets.ps1`（代码绘制，非 AI 生图；4096 超采样降采样；底色逐行抖动消色带）。落选方向 B（三层阶梯）、C（3×3 格阵明度分层）仍可一键重出，保留作备选。
- 语义：网格 / 分层，不用 K 线、¥、上升箭头（避免自己看着像荐股软件，也和免责声明一致）。
- 不导 `.icns` 与移动端尺寸：v0.3 真做时尺寸要求可能变，现在导等于做废资产。

### 2.4 关于页：只放「换机 / 报问题」时真正会看的东西

| 区块 | 内容 | 自用价值 |
| --- | --- | --- |
| 身份 | 图标 / 名称 / 副标题 / 版本 / 里程碑 / 构建日期 | 换机或截图问问题时，一句话说清是哪个版本 |
| 数据 | 数据目录 + 「打开文件夹」+「本机加密、不上传」 | 备份、迁移、排查「数据在哪」时最常找 |
| 边界 | 免责声明一句 | 提醒自己这工具的边界（不接券商、不构成建议） |
| 依赖 | Flutter / drift / SQLCipher 版本 | 排查环境与升级兼容 |

不做反馈渠道、二维码、许可证全文：自己就是客服。

## 3. 模块改动

| 层 | 文件 | 改动 |
| --- | --- | --- |
| 资产 | `app/assets/brand/`（新） | `logo_1024.png`、`app_icon.ico`、`README.md`（尺寸与用途） |
| 配置 | `app/pubspec.yaml` | 声明 `assets: - assets/brand/` |
| app | `src/app_info.dart` | 收敛为名称 / 副标题 / 版本 / 里程碑 / 构建日期 / 数据目录提示 |
| app | `src/pages/about_page.dart`（新） | 关于页（身份 / 数据 / 边界 / 依赖） |
| app | `src/pages/help_page.dart`、`src/main.dart` | 关于入口 + 页脚版本文案改引用常量 |
| app | `src/pages/onboarding_page.dart` | 顶部「图标 + 名称 + 副标题」，三入口不动 |
| app | `src/pages/data_page.dart` | 版本文案改引用 |
| 构建 | `app/windows/runner/resources/app_icon.ico` | 同路径替换（不改 `Runner.rc`） |
| 打包 | `tools/installer/grid_trade.iss` | 仅确认 `SetupIconFile` 与 `AppVerName`（副标题）；不加发布者链接与向导图 |
| 测试 | `app/test/app_info_test.dart`（新） | 版本号与 pubspec 一致 |

## 4. 风险与约束

1. **不动安装路径与 `AppId`**：否则升级装成两份。
2. **体积**：图标资产控制在 150 KB 内，不引插画、不引字体。
3. **不改交互**：首启三入口、结论卡、参数分层的结构一律不动，只换皮。
4. **命名不再讨论**：这一条定死后，后续 spec 不再反复纠结名字。

## 5. 打开问题

1. 构建日期手改常量会不会又忘？——由 3.2 的测试只拦版本号，日期只能在发布清单里勾；可接受。
2. 是否顺手把窗口标题从 `grid_trade_app` 改成中文名？——是，属于 5 处一致的一部分（只有标题，不改 exe 名）。
