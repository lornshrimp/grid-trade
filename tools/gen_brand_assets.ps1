# 生成「盘后网格」品牌图标候选（精确几何绘制，非 AI 生图）
# 用法：pwsh -File tools\gen_brand_assets.ps1 -OutDir <输出目录> [-Only A,B,C]
# 产物：<候选>_1024.png、contact_sheet_light.png、contact_sheet_dark.png
# 约束（见 .kiro/specs/v0.7-brand-identity/requirements.md §2）：语义为「网格 / 分层」；不用 K 线、¥、上升箭头。
# 技术要点：① 4096 超采样后降到 1024，边缘干净；② 底色用逐行计算 + 抖动，避免 .NET 渐变的可见色带。

param(
    [string]$OutDir = '',
    [string[]]$Only = @('A', 'B', 'C'),
    # 定稿导出：把指定方向写成 app/assets/brand/ 下的正式资产，并替换 Windows Runner 图标
    [switch]$Export,
    [string]$FinalDir = 'A',
    [string]$RepoRoot = ''
)

$scriptRepoRoot = Split-Path -Parent $PSScriptRoot
if (-not $RepoRoot) { $RepoRoot = $scriptRepoRoot }
if (-not $OutDir) { $OutDir = Join-Path $RepoRoot '_analysis\brand_candidates' }

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $OutDir)) {
    New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
}

function Col([int]$a, [int]$r, [int]$g, [int]$b) {
    $r = [Math]::Max(0, [Math]::Min(255, $r))
    $g = [Math]::Max(0, [Math]::Min(255, $g))
    $b = [Math]::Max(0, [Math]::Min(255, $b))
    [System.Drawing.Color]::FromArgb($a, $r, $g, $b)
}

function New-RoundPath([double]$x, [double]$y, [double]$w, [double]$h, [double]$r) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $r = [Math]::Min($r, [Math]::Min($w, $h) / 2)
    if ($r -le 0.5) {
        $p.AddRectangle((New-Object System.Drawing.RectangleF([float]$x, [float]$y, [float]$w, [float]$h)))
        return $p
    }
    $d = $r * 2
    $p.AddArc([float]$x, [float]$y, [float]$d, [float]$d, 180, 90)
    $p.AddArc([float]($x + $w - $d), [float]$y, [float]$d, [float]$d, 270, 90)
    $p.AddArc([float]($x + $w - $d), [float]($y + $h - $d), [float]$d, [float]$d, 0, 90)
    $p.AddArc([float]$x, [float]($y + $h - $d), [float]$d, [float]$d, 90, 90)
    $p.CloseFigure()
    return $p
}

# 圆角徽章底：逐行绘制，smoothstep 过渡 + ±1 抖动，消除渐变色带
function Draw-Badge($g, [double]$S, [int[]]$top, [int[]]$bottom) {
    $path = New-RoundPath 0 0 $S $S ($S * 0.235)
    $g.SetClip($path)
    $rand = New-Object System.Random 20261229
    $brush = New-Object System.Drawing.SolidBrush((Col 255 $top[0] $top[1] $top[2]))
    $rows = [int]$S
    for ($y = 0; $y -lt $rows; $y++) {
        $t = $y / [double]($rows - 1)
        $e = $t * $t * (3 - 2 * $t)
        $lift = [int][Math]::Round((1 - $t) * (1 - $t) * 12)   # 顶部微高光
        $d = $rand.Next(-1, 2)
        $brush.Color = Col 255 ($top[0] + ($bottom[0] - $top[0]) * $e + $lift + $d) `
            ($top[1] + ($bottom[1] - $top[1]) * $e + $lift + $d) `
            ($top[2] + ($bottom[2] - $top[2]) * $e + $lift + $d)
        $g.FillRectangle($brush, 0, $y, [float]$S, 1)
    }
    $brush.Dispose()
    $g.ResetClip()
    $path.Dispose()
}

function Draw-Line($g, [double]$x1, [double]$y1, [double]$x2, [double]$y2, [double]$w, $color) {
    $pen = New-Object System.Drawing.Pen($color, [float]$w)
    $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $g.DrawLine($pen, [float]$x1, [float]$y1, [float]$x2, [float]$y2)
    $pen.Dispose()
}

function Draw-Stroke($g, [double]$x, [double]$y, [double]$w, [double]$h, [double]$r, [double]$pw, $color) {
    $p = New-RoundPath $x $y $w $h $r
    $pen = New-Object System.Drawing.Pen($color, [float]$pw)
    $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
    $g.DrawPath($pen, $p)
    $pen.Dispose(); $p.Dispose()
}

function Draw-Fill($g, [double]$x, [double]$y, [double]$w, [double]$h, [double]$r, $brush) {
    $p = New-RoundPath $x $y $w $h $r
    $g.FillPath($brush, $p)
    $p.Dispose()
}

# ---- A：闭合九宫格 · 一格亮（「网格」最直白；闭合外框在 16px 仍是一个方块肌理）
function Draw-A($g, [double]$S) {
    Draw-Badge $g $S @(38, 58, 96) @(14, 22, 40)
    $b0 = 0.205 * $S
    $span = 0.59 * $S
    $b1 = $b0 + $span
    $pw = 0.032 * $S
    $outer = Col 255 118 228 197
    $inner = Col 255 118 228 197
    Draw-Stroke $g $b0 $b0 $span $span (0.075 * $S) $pw $outer
    foreach ($i in 1, 2) {
        $pos = $b0 + $span * $i / 3
        Draw-Line $g $pos ($b0 + $pw * 0.5) $pos ($b1 - $pw * 0.5) ($pw * 0.82) $inner
        Draw-Line $g ($b0 + $pw * 0.5) $pos ($b1 - $pw * 0.5) $pos ($pw * 0.82) $inner
    }
    # 中心格填实：一眼看出「网格里的某一格」
    $csz = ($span / 3) - $pw * 0.55
    $br = New-Object System.Drawing.SolidBrush((Col 255 96 232 196))
    Draw-Fill $g ((0.5 * $S) - ($csz / 2)) ((0.5 * $S) - ($csz / 2)) $csz $csz (0.018 * $S) $br
    $br.Dispose()
}

# ---- B：三层阶梯（「分层」最强；像把仓位按层叠起来，且 16px 最清楚）
function Draw-B($g, [double]$S) {
    Draw-Badge $g $S @(30, 46, 74) @(12, 19, 32)
    $h = 0.088 * $S
    $gap = 0.056 * $S
    $total = 3 * $h + 2 * $gap
    $top = (0.5 * $S) - ($total / 2)
    $widths = @(0.30, 0.46, 0.62)
    $colors = @(@(140, 242, 218), @(72, 214, 178), @(28, 152, 130))
    for ($i = 0; $i -lt 3; $i++) {
        $w = $widths[$i] * $S
        $x = (0.5 * $S) - ($w / 2)
        $y = $top + $i * ($h + $gap)
        $br = New-Object System.Drawing.SolidBrush((Col 255 $colors[$i][0] $colors[$i][1] $colors[$i][2]))
        Draw-Fill $g $x $y $w $h ($h / 2) $br
        $br.Dispose()
    }
}

# ---- C：3×3 格阵 · 明度分层（「网格 + 分层」两个语义合一）
function Draw-C($g, [double]$S) {
    Draw-Badge $g $S @(24, 38, 62) @(10, 17, 30)
    $side = 0.142 * $S
    $gap = 0.042 * $S
    $total = 3 * $side + 2 * $gap
    $start = (0.5 * $S) - ($total / 2)
    $alphas = @(64, 152, 255)
    for ($r = 0; $r -lt 3; $r++) {
        for ($c = 0; $c -lt 3; $c++) {
            $x = $start + $c * ($side + $gap)
            $y = $start + $r * ($side + $gap)
            $br = New-Object System.Drawing.SolidBrush((Col $alphas[$r] 82 226 192))
            Draw-Fill $g $x $y $side $side (0.034 * $S) $br
            $br.Dispose()
        }
    }
}

function Render([string]$dir, [int]$S, [string]$outFile) {
    $bmp = New-Object System.Drawing.Bitmap($S, $S, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
    $g.Clear([System.Drawing.Color]::Transparent)
    switch ($dir) {
        'A' { Draw-A $g $S }
        'B' { Draw-B $g $S }
        'C' { Draw-C $g $S }
        default { throw "未知方向 $dir" }
    }
    $g.Dispose()
    $bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

function Resize-Png([string]$src, [int]$size, [string]$dst) {
    $img = [System.Drawing.Image]::FromFile($src)
    $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
    $ia = New-Object System.Drawing.Imaging.ImageAttributes
    $ia.SetWrapMode([System.Drawing.Drawing2D.WrapMode]::TileFlipXY)
    $rect = New-Object System.Drawing.Rectangle(0, 0, $size, $size)
    $g.DrawImage($img, $rect, 0, 0, $img.Width, $img.Height, [System.Drawing.GraphicsUnit]::Pixel, $ia)
    $g.Dispose()
    $bmp.Save($dst, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose(); $img.Dispose(); $ia.Dispose()
}

# 1) 4096 超采样 → 1024
$masters = @{}
foreach ($d in $Only) {
    $big = Join-Path $OutDir "raw_$d.png"
    Render $d 4096 $big
    $final = Join-Path $OutDir "${d}_1024.png"
    Resize-Png $big 1024 $final
    Remove-Item -LiteralPath $big -Force
    $masters[$d] = $final
    Write-Output "rendered $final"
}

# 2) 对比图：浅底 / 深底，含 256 大图 + 64/32/16 真实像素（验收小尺寸是否还认得出）
function New-Sheet([string]$bg, [string]$title, [string]$outFile, [hashtable]$masters) {
    $keys = @($masters.Keys | Sort-Object)
    $W = 120 + 330 * $keys.Count
    $H = 520
    $bmp = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
    $g.Clear([System.Drawing.ColorTranslator]::FromHtml($bg))
    $fg = if ($bg -eq '#F4F6F9') { '#334155' } else { '#CBD5E1' }
    $font = New-Object System.Drawing.Font('Microsoft YaHei', 16, [System.Drawing.FontStyle]::Bold)
    $fontS = New-Object System.Drawing.Font('Microsoft YaHei', 12)
    $brush = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml($fg))
    $g.DrawString($title, $font, $brush, 40, 26)
    $x = 40
    foreach ($d in $keys) {
        $img = [System.Drawing.Image]::FromFile($masters[$d])
        $g.DrawImage($img, (New-Object System.Drawing.Rectangle($x, 80, 256, 256)))
        $g.DrawString($d, $font, $brush, $x, 344)
        $sx = $x
        foreach ($s in @(64, 32, 16)) {
            $g.DrawImage($img, (New-Object System.Drawing.Rectangle($sx, 392, $s, $s)))
            $sx += $s + 14
        }
        $g.DrawString('64 / 32 / 16 px', $fontS, $brush, $x, 464)
        $img.Dispose()
        $x += 330
    }
    $g.Dispose()
    $bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    $font.Dispose(); $fontS.Dispose(); $brush.Dispose()
    Write-Output "rendered $outFile"
}

New-Sheet '#F4F6F9' 'Icon candidates - light' (Join-Path $OutDir 'contact_sheet_light.png') $masters
New-Sheet '#101826' 'Icon candidates - dark' (Join-Path $OutDir 'contact_sheet_dark.png') $masters


# ---- 定稿导出：多尺寸 ICO（16/24/32/48/64 用 BMP DIB，128/256 用 PNG 压）
function Get-DibBytes([System.Drawing.Bitmap]$bmp) {
    $n = $bmp.Width
    $rect = New-Object System.Drawing.Rectangle(0, 0, $n, $n)
    $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $stride = $data.Stride
    $buf = New-Object byte[] ($stride * $n)
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $buf, 0, $buf.Length)
    $bmp.UnlockBits($data)

    $xorSize = $n * $n * 4
    $maskStride = [int]([Math]::Floor(($n + 31) / 32) * 4)
    $maskSize = $maskStride * $n
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $bw.Write([int]40); $bw.Write([int]$n); $bw.Write([int](2 * $n))
    $bw.Write([int16]1); $bw.Write([int16]32); $bw.Write([int]0)
    $bw.Write([int]$xorSize); $bw.Write([int]0); $bw.Write([int]0); $bw.Write([int]0); $bw.Write([int]0)
    for ($y = $n - 1; $y -ge 0; $y--) { $bw.Write($buf, $y * $stride, $n * 4) }
    # AND 掩码：alpha < 128 记 1（透明），行自下而上、4 字节对齐
    for ($y = $n - 1; $y -ge 0; $y--) {
        $row = New-Object byte[] $maskStride
        for ($x = 0; $x -lt $n; $x++) {
            $a = $buf[$y * $stride + $x * 4 + 3]
            if ($a -lt 128) { $row[[int][Math]::Floor($x / 8)] = $row[[int][Math]::Floor($x / 8)] -bor (0x80 -shr ($x % 8)) }
        }
        $bw.Write($row, 0, $maskStride)
    }
    $bw.Flush()
    $bytes = $ms.ToArray()
    $bw.Dispose(); $ms.Dispose()
    return $bytes
}

function Get-PngBytes([System.Drawing.Bitmap]$bmp) {
    $ms = New-Object System.IO.MemoryStream
    $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    $bytes = $ms.ToArray()
    $ms.Dispose()
    return $bytes
}

function New-Frame([string]$dir, [int]$size) {
    # 每个尺寸都从 4× 超采样降到目标尺寸，避免小图标边缘发糊
    $tmp = [System.IO.Path]::GetTempFileName() + '.png'
    Render $dir ($size * 4) $tmp
    $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
    $src = [System.Drawing.Image]::FromFile($tmp)
    $g.DrawImage($src, (New-Object System.Drawing.Rectangle(0, 0, $size, $size)))
    $g.Dispose(); $src.Dispose()
    Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    if ($size -le 64) { $bytes = Get-DibBytes $bmp } else { $bytes = Get-PngBytes $bmp }
    $bmp.Dispose()
    return $bytes
}

function Export-Ico([string]$dir, [int[]]$sizes, [string]$dst) {
    $frames = @()
    foreach ($s in $sizes) {
        $frames += ,@($s, (New-Frame $dir $s))
    }
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $bw.Write([int16]0); $bw.Write([int16]1); $bw.Write([int16]$frames.Count)
    $offset = 6 + 16 * $frames.Count
    foreach ($f in $frames) {
        $s = $f[0]; $bytes = $f[1]
        $dim = if ($s -ge 256) { 0 } else { $s }
        $bw.Write([byte]$dim); $bw.Write([byte]$dim); $bw.Write([byte]0); $bw.Write([byte]0)
        $bw.Write([int16]1); $bw.Write([int16]32)
        $bw.Write([int]$bytes.Length); $bw.Write([int]$offset)
        $offset += $bytes.Length
    }
    foreach ($f in $frames) { $bw.Write($f[1], 0, $f[1].Length) }
    $bw.Flush()
    $out = $ms.ToArray()
    $bw.Dispose(); $ms.Dispose()
    $dirOut = Split-Path -Parent $dst
    if (-not (Test-Path -LiteralPath $dirOut)) { New-Item -ItemType Directory -Path $dirOut -Force | Out-Null }
    [System.IO.File]::WriteAllBytes($dst, $out)
    Write-Output ("ico -> $dst ({0} frames, {1} B)" -f $frames.Count, $out.Length)
}

if ($Export) {
    $brandDir = Join-Path $RepoRoot 'app\assets\brand'
    if (-not (Test-Path -LiteralPath $brandDir)) { New-Item -ItemType Directory -Path $brandDir -Force | Out-Null }

    # 主图：4096 超采样 → 1024
    $raw = Join-Path $OutDir "raw_final_$FinalDir.png"
    Render $FinalDir 4096 $raw
    $logo = Join-Path $brandDir 'logo_1024.png'
    Resize-Png $raw 1024 $logo
    Remove-Item -LiteralPath $raw -Force -ErrorAction SilentlyContinue
    Write-Output "logo -> $logo"

    # 多尺寸 ico：先入 assets/brand，再覆盖 Runner 默认图标（Runner.rc 不改）
    $ico = Join-Path $brandDir 'app_icon.ico'
    Export-Ico $FinalDir @(16, 24, 32, 48, 64, 128, 256) $ico
    $runnerIco = Join-Path $RepoRoot 'app\windows\runner\resources\app_icon.ico'
    Copy-Item -LiteralPath $ico -Destination $runnerIco -Force
    Write-Output "runner icon -> $runnerIco"
    Write-Output ("sizes: logo {0} B, ico {1} B" -f (Get-Item -LiteralPath $logo).Length, (Get-Item -LiteralPath $ico).Length)
}
