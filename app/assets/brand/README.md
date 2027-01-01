# 品牌资产（brand）

> 来源：`.kiro/specs/v0.7-brand-identity`（轻品牌，只解决「认得出」）
> 生成方式：**代码绘制，不是 AI 生图** —— `tools/gen_brand_assets.ps1`。线条宽度、格子间距、圆角、配色都是脚本里的确定值，改完重跑即可复现。

## 定稿方向：A「闭合九宫格 · 一格亮」

| 语义 | 说明 |
| --- | --- |
| 闭合九宫格 | 外框闭合 + 内部 2×2 根线切成 9 格 = 「网格」，一眼可读，缩到 16px 仍是带纹理的方块 |
| 中心格点亮 | 「网格里的某一格被占住」= 某一档位上有仓位 |
| 不用 K 线 / ¥ / 上升箭头 | 避免看着像荐股软件，与「不构成投资建议」的免责口径一致（requirements §2.2） |

## 文件

| 文件 | 尺寸 | 用途 |
| --- | --- | --- |
| `logo_1024.png` | 1024×1024，圆角外透明 | 唯一主图。关于页头部、首启欢迎页；也是 ico 的母版 |
| `app_icon.ico` | 内含 16 / 24 / 32 / 48 / 64（BMP DIB）+ 128 / 256（PNG 压缩），共 7 帧，约 55 KB | Windows 程序图标。**与 `app/windows/runner/resources/app_icon.ico` 内容相同**，此处留一份便于复查与重新导出 |

## 重新生成 / 改参数

```powershell
# 出三个方向的 1024 预览 + 浅/深底对比图（含 64/32/16 真实像素）
pwsh -NoProfile -File tools\gen_brand_assets.ps1 -OutDir _analysis\brand_candidates

# 定稿导出：写 logo_1024.png + 多尺寸 ico，并覆盖 runner 的 app_icon.ico
pwsh -NoProfile -File tools\gen_brand_assets.ps1 -Export -FinalDir A
```

脚本里可调的旋钮（都在 `Draw-A` 内）：`$pw` 线宽（现 0.032）、`$b0/$span` 网格占比（现 0.205 起、0.59 宽）、`$outer/$inner` 线色（现 `#76E4C5`）、`Draw-Badge` 的起止色与圆角比（现 0.235）。

## 不做

- 不做 macOS `.icns`、移动端各尺寸：等 `.kiro/specs/v0.3-multiplatform` 真做时按当时尺寸一次性导出，现在导等于做废资产（requirements §2.4）。
- 不做品牌手册、宣传图、官网素材：自用定位下没人看（requirements §6）。
