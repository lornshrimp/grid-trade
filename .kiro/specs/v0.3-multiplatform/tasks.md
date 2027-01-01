# v0.3 macOS 与移动端适配 — 任务（tasks）

> 状态：待开发（0 已完成）。需先完成 `v0.1-daily-advice` Wave 2 的加密与备份。
> **2026-12-27 定位修订**：自用为最高准则 → 本 spec 改为**按需**：只有当我自己有 Mac 构建机、或确实需要在手机上看简报时才开工；未具备设备时不做，也不为「支持多端」提前抽象（见 `.kiro/steering/product.md` §定位准则）。
> 进度核对：`pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro/specs/v0.3-multiplatform`

## Wave 1：平台适配层与布局

- [ ] 1.1 新增平台适配层（数据库路径、凭据库、文件选择器），Windows 行为保持不变
  _Requirements: 1.4_
- [ ] 1.2 移动端响应式与交互适配：底部导航、宽表横滑、弹窗、软键盘与安全区
  _Requirements: 1.2, 1.3_

## Wave 2：三端构建与冒烟

- [ ] 2.1 macOS：构建脚本 `tools/build_macos.sh`、路径/图标/签名配置与启动冒烟
  _Requirements: 1.1, 1.5_
- [ ] 2.2 Android：包名/图标/权限收敛、`flutter build apk --release` 与模拟器冒烟
  _Requirements: 1.2, 1.5_
- [ ] 2.3 iOS：Bundle ID/安全区适配、模拟器构建与运行冒烟
  _Requirements: 1.3, 1.5_
- [ ] 2.4 新增 `docs/10-多端构建说明.md` 记录各端环境、命令与结果，同步 `README.md` 与 `tech.md`
  _Requirements: 1.5_

## Task Dependency Graph

```json
{
  "waves": [
    { "wave": 1, "tasks": ["1.1", "1.2"] },
    { "wave": 2, "tasks": ["2.1", "2.2", "2.3", "2.4"] }
  ]
}
```