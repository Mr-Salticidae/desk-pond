# 纯音乐 BGM 放置说明

将处理好的 `.ogg` 放入本目录后，游戏内的「声音与背景音乐」面板会自动点亮对应曲目：

| 文件名 | 游戏内曲名 | 氛围 |
|---|---|---|
| `afternoon_pond.ogg` | 午后鱼塘 | 温暖 Lo-fi · 日常专注 |
| `desk_nap.ogg` | 工位小憩 | 柔和 Lo-fi · 轻缓放空 |
| `sunny_bobber.ogg` | 晴日浮标 | 治愈指弹 · 像素田园 |
| `pond_breeze.ogg` | 池畔微风 | 轻松民谣 · 午后水面 |
| `late_night.ogg` | 深夜加班 | 慵懒电钢 · 夜晚台灯 |
| `lamp_glow.ogg` | 台灯微光 | 舒缓爵士 · 深夜独处 |

原始 Suno 音频（MP3/WAV）可放入 `assets/audio/bgm_raw/`，然后运行项目根目录下的：

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\prepare_bgm.ps1
```

脚本会自动做 `-18 LUFS` 响度统一、首尾柔和淡入淡出并转码为轻量 `.ogg`。
