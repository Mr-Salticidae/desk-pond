<#
.SYNOPSIS
    一键把 Suno 导出的原始纯音乐（MP3 / WAV / M4A / FLAC）处理为游戏内可用 OGG：
    - EBU R128 响度归一化（-18 LUFS，防止切歌音量忽大忽小）
    - 首尾柔和淡入淡出（淡入 0.4s / 淡出 2.0s，循环衔接无爆音）
    - 转码为 44.1kHz 立体声 OGG Vorbis（约 128 kbps，兼顾桌面与 Web 包体）

.EXAMPLE
    把原始音频按目标 ID 命名后放进 assets\audio\bgm_raw\：
      - afternoon_pond.mp3  (午后鱼塘)
      - sunny_bobber.mp3    (晴日浮标)
      - tank_glow.mp3       (深水微光)
      - late_night.mp3      (深夜加班)
    然后运行：
      powershell -ExecutionPolicy Bypass -File .\tools\prepare_bgm.ps1
#>

param(
    [string]$RawDir = (Join-Path $PSScriptRoot '..\assets\audio\bgm_raw'),
    [string]$OutDir = (Join-Path $PSScriptRoot '..\assets\audio\bgm'),
    [double]$TargetLUFS = -18.0,
    [int]$Quality = 3
)

$ErrorActionPreference = 'Stop'

if (-not (Get-Command ffmpeg -ErrorAction SilentlyContinue)) {
    Write-Error '未找到 ffmpeg，请先安装并加入 PATH。'
}
if (-not (Get-Command ffprobe -ErrorAction SilentlyContinue)) {
    Write-Error '未找到 ffprobe，请先安装并加入 PATH。'
}

New-Item -ItemType Directory -Force -Path $RawDir | Out-Null
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$validIds = @('afternoon_pond', 'desk_nap', 'sunny_bobber', 'pond_breeze', 'late_night', 'lamp_glow')
$files = Get-ChildItem -Path $RawDir -File | Where-Object { $_.Extension -match '^\.(mp3|wav|m4a|flac|ogg)$' }

if ($files.Count -eq 0) {
    Write-Host "未在 $RawDir 找到原始音频文件。" -ForegroundColor Yellow
    Write-Host "请把 Suno 下载的 MP3/WAV 按以下文件名放入该目录：" -ForegroundColor Cyan
    Write-Host "  afternoon_pond.mp3  -> 午后鱼塘"
    Write-Host "  sunny_bobber.mp3    -> 晴日浮标"
    Write-Host "  tank_glow.mp3       -> 深水微光"
    Write-Host "  late_night.mp3      -> 深夜加班"
    exit 0
}

foreach ($f in $files) {
    $stem = [IO.Path]::GetFileNameWithoutExtension($f.Name)
    if ($validIds -notcontains $stem) {
        Write-Host "[跳过] $($f.Name) — 文件名不在标准槽位中（允许：$($validIds -join ', ')）" -ForegroundColor DarkYellow
        continue
    }

    $durStr = & ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 $f.FullName
    $dur = 0.0
    if (-not [double]::TryParse($durStr.Trim(), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$dur) -or $dur -lt 5.0) {
        Write-Host "[跳过] $($f.Name) — 无法解析有效音频时长" -ForegroundColor Red
        continue
    }

    $fadeOutDur = 2.0
    $fadeOutStart = [math]::Max(0.5, $dur - $fadeOutDur)
    $outFile = Join-Path $OutDir ($stem + '.ogg')

    $filter = "loudnorm=I=$($TargetLUFS):TP=-1.5:LRA=11,afade=t=in:st=0:d=0.4,afade=t=out:st=$([string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0:F2}', $fadeOutStart)):d=$fadeOutDur"

    Write-Host "[处理] $($f.Name) ($([math]::Round($dur, 1))s) -> $stem.ogg ..." -ForegroundColor Cyan
    & ffmpeg -y -v warning -i $f.FullName -vn -af $filter -ar 44100 -ac 2 -c:a libvorbis -q:a $Quality $outFile

    if ($LASTEXITCODE -eq 0 -and (Test-Path $outFile)) {
        $kb = [math]::Round((Get-Item $outFile).Length / 1KB)
        Write-Host "  完成：$outFile (${kb} KB)" -ForegroundColor Green
    } else {
        Write-Host "  失败：$($f.Name)" -ForegroundColor Red
    }
}
