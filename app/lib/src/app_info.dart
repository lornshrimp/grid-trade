// 应用信息的**唯一来源**（v0.7 2.1）。
//
// 改版本时必须同步 `app/pubspec.yaml` 的 `version:` —— `app/test/app_info_test.dart`
// 会读 pubspec.yaml / pubspec.lock 做断言，改一处忘另一处会直接测试失败。
//
// 里程碑推进史：v0.1（每日建议）→ v0.2（复盘回测）→ v0.3（多平台）→ v0.4（盘后简报）
//            → v0.5（上手体验）→ v0.6（理解优化）→ v0.7（轻品牌，当前）

/// 应用名称：窗口标题、安装包 AppName、快捷方式、关于页、首启欢迎语五处一致。
///
/// 2026-12-29 由「智能量化网格交易」改为「盘后网格」：原名是功能描述而非名字，
/// 8 字在任务栏/开始菜单被挤，且「智能量化」在 A 股语境里近乎荐股暗示——
/// 与本项目「盘后算建议、不接券商、不构成投资建议」的定位相反。
/// 文件名 `grid_trade_app.exe`、安装目录 `GridTrade`、`AppId` 一律不动（升级不产生第二份）。
const String kAppName = '盘后网格';

/// 副标题：只在「首启欢迎语」「关于页」「安装包 AppVerName」出现，不参与窗口标题。
const String kAppTagline = '盘后算建议 · 复盘看结果';

const String kAppVersion = '0.1.0';
const String kAppBuild = '1';
const String kAppVersionLabel = 'v$kAppVersion';

/// 当前里程碑标签。与 `kAppVersion` 无关：版本跟 pubspec 走，里程碑跟 spec 进度走。
const String kMilestoneLabel = 'v0.7 轻品牌';

/// 版本展示统一格式：`v0.1.0（v0.7 轻品牌）`。四处界面都引用它，不各写各的。
const String kVersionLine = '$kAppVersionLabel（$kMilestoneLabel）';

/// 构建日期：发布前手改。不走 `--dart-define`（Windows 注入要改 CMake 参数，收益不抵成本）。
const String kBuildDate = '2026-12-29';

/// 数据目录提示：只在拿不到运行期 `dbPath` 时兜底展示；真实路径以 `defaultDbPath()` 为准。
const String kDataDirHint = r'%LOCALAPPDATA%\grid_trade';

/// 依赖快照（来源 `app/pubspec.lock`）。由 `app_info_test.dart` 校验：
/// lock 升级了但这里没改，测试会失败，所以不需要人记。
const String kDriftVersion = '2.36.0';

/// `sqlite3` 包的版本；本项目通过 hooks 让它编进 **SQLCipher** 而不是官方 SQLite。
const String kSqlite3Version = '3.9.3';
const String kCryptographyVersion = '2.9.0';
