# 第三方组件与数据来源声明（THIRD PARTY NOTICES）

本仓库中**由作者编写的代码与文档**以 [MIT](LICENSE) 许可发布，© 2026 lornshrimp。

下列内容**不属于 MIT 覆盖范围**，各自遵循其原始许可或使用条款。分发本仓库或其构建产物时，请一并保留本文件。

---

## 1. Microsoft Visual C++ 运行库（`tools/vcrt-x64/*.dll`）

| 项 | 说明 |
| --- | --- |
| 文件 | `concrt140.dll`、`msvcp140.dll`、`msvcp140_1.dll`、`msvcp140_2.dll`、`msvcp140_atomic_wait.dll`、`msvcp140_codecvt_ids.dll`、`vccorlib140.dll`、`vcruntime140.dll`、`vcruntime140_1.dll`、`vcruntime140_threads.dll` |
| 来源 | Microsoft Visual Studio 附带的 Visual C++ Redistributable（从本机 VS 安装目录复制的 x64 版本） |
| 许可 | Microsoft 的**可再分发代码条款**（Microsoft Visual Studio / VC++ Redistributable 的 redistributables 清单）。允许随应用程序一起分发，但**不得修改、反编译或单独再许可**，也不在本项目 MIT 范围内 |
| 为何入库 | 部分受限主机上 `System32` 内的 `MSVCP140.dll` / `VCRUNTIME140.dll` 不可读，缺它们会导致程序启动失败（`0xC0000022`）。`app/windows/CMakeLists.txt` 会把它们安装到 Release 根目录做 app-local 部署；安装包一并收录 |

> 若不希望仓库携带这些二进制：可在自己机器上从 VS 安装目录重新复制，或改用「安装 VC++ Redistributable」的方式部署；删除前需同步调整 `app/windows/CMakeLists.txt` 与 `tools/package_windows.ps1`。

## 2. Inno Setup 简体中文语言文件（`tools/installer/ChineseSimplified.isl`）

- 来源：Inno Setup 官方翻译索引（<https://jrsoftware.org/files/istrans/>）提供的社区翻译，文件头注明维护者 Zhenghan Yang (Kira)。
- Inno Setup 本体（`ISCC.exe`）为 Jordan Russell / Martijn Laan 的免费软件，本项目仅调用它打包，不随仓库分发编译器。
- 该语言文件按其原条款使用；本项目不对其主张版权，未作版权声明变更。

## 3. 应用图标（`app/windows/runner/resources/app_icon.ico` 等）

当前仍是 **Flutter SDK 模板自带的默认图标**（随 Flutter SDK 以 BSD-3-Clause 提供），尚未替换。计划在 `.kiro/specs/v0.7-brand-identity` 中替换为自有图标。

## 4. 运行时依赖（经 pub 引用，未修改其源码）

| 依赖 | 用途 | 许可 |
| --- | --- | --- |
| Flutter SDK / Dart SDK | 应用框架 | BSD-3-Clause |
| `material_ui`、`cupertino_icons` | 界面组件与图标字体 | 见各自 pub 页面 |
| `drift` | 本地数据库 ORM | 见 pub 页面 |
| `sqlite3`（含 **SQLCipher** 4.21.0 原生库，通过 `hooks.user_defines.sqlite3.source: sqlcipher` 切换） | 加密 SQLite | SQLCipher 为 Zetetic LLC 的 BSD 风格许可；SQLite 本身为公有领域 |
| SQLCipher 依赖的 **OpenSSL 3.x** | 加密原语 | Apache-2.0 |
| `cryptography` | 备份口令派生与 AES-GCM | Apache-2.0 |
| `archive`、`xml`、`http`、`path`、`excel`、`ffi`、`file_selector` | 文件/网络/解析 | 见各自 pub 页面 |
| Inno Setup 6（`ISCC.exe`，仅构建期使用） | 生成 Windows 安装包 | Inno Setup 自有免费软件许可 |

完整依赖清单可用 `flutter pub deps` / `dart pub deps` 查看；具体许可以各包 pub 页与随包 `LICENSE` 为准。

## 5. 数据来源与使用边界

- **行情与交易日历**：来自公开网络接口（腾讯行情多镜像域名、东方财富公开接口），由使用者本机直接请求，**本项目不转发、不缓存到第三方服务器、不重新分发这些数据**。数据版权与使用条款归数据提供方所有，使用者需自行遵守。
- **估值与交易流水**：由使用者人工录入或从自己的 Excel 导入，仅存本机（SQLCipher 加密），不上传。
- **不提供投资顾问服务**：本项目是作者自用的盘后计算与复盘工具，**不对外提供选股、买卖点或投资咨询服务，不构成任何投资建议**。据此进行真实交易的决策与风险由使用者自负；如涉及对外提供证券投资咨询，须自行取得相应资质。

---

如发现本声明与实际不符（例如新增了第三方二进制或数据源），请在改动中同步更新本文件。
