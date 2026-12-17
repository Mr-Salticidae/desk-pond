extends Node
# 轻量中 / 英 / 日三语本地化管理（autoload 名 L10n）。
# 查表即译、未命中自动回退中文原文，零外部依赖，运行时可一键切换并持久化。

signal changed(lang: String)

const LANGS := [
	{"id": "zh", "name": "简体中文"},
	{"id": "en", "name": "English"},
	{"id": "ja", "name": "日本語"},
]

var lang := "zh"

const UI := {
	"池塘": {"en": "Pond", "ja": "池"},
	"森林": {"en": "Forest", "ja": "森"},
	"水族馆": {"en": "Tank", "ja": "水槽"},
	"背包": {"en": "Bag", "ja": "バッグ"},
	"档案": {"en": "Log", "ja": "記録"},
	"全屏": {"en": "Expand", "ja": "拡大"},
	"还原": {"en": "Restore", "ja": "戻す"},
	"声音与氛围": {"en": "Sound & Ambience", "ja": "サウンドと雰囲気"},
	"全部静音（右键喇叭也可一键切换）": {"en": "Mute All (Right-click speaker anytime)", "ja": "すべてミュート（右クリックでも切替）"},
	"天气": {"en": "Weather", "ja": "天気"},
	"晴朗": {"en": "Clear", "ja": "晴れ"},
	"细雨": {"en": "Rain", "ja": "小雨"},
	"环境": {"en": "Ambience", "ja": "環境音"},
	"关闭": {"en": "Off", "ja": "オフ"},
	"流水": {"en": "Stream", "ja": "せせらぎ"},
	"虫鸣": {"en": "Night", "ja": "虫の声"},
	"背景纯音乐": {"en": "Instrumental BGM", "ja": "BGM（インスト）"},
	"独立音量": {"en": "Volume", "ja": "音量"},
	"音乐": {"en": "BGM", "ja": "音楽"},
	"音效": {"en": "SFX", "ja": "効果音"},
	"关闭（仅环境水声）": {"en": "Off (Ambience only)", "ja": "オフ（環境音のみ）"},
	"随机轮播": {"en": "Shuffle", "ja": "シャッフル"},
	"播完自动切下一首": {"en": "Smooth crossfade", "ja": "自動で次の曲へ"},
	"已静音": {"en": "Muted", "ja": "ミュート中"},
	"仅环境水声": {"en": "Ambience only", "ja": "環境音のみ"},
	"玩法说明": {"en": "Guide & Settings", "ja": "ガイドと設定"},
	"设置": {"en": "Settings", "ja": "設定"},
	"语言": {"en": "Language", "ja": "言語"},
	"成长档案": {"en": "Growth Log", "ja": "成長の記録"},
	"成就": {"en": "Achievements", "ja": "実績"},
	"点击池塘甩杆": {"en": "Click pond to cast", "ja": "池をクリックして釣り開始"},
	"已甩杆，专注中": {"en": "Line cast · Focusing", "ja": "集中中…"},
	"收竿休息中": {"en": "Taking a break", "ja": "休憩中"},
	"时间暂停中": {"en": "Paused", "ja": "一時停止中"},
	"休息好了，点池塘再甩一杆": {"en": "Rested · Click pond to cast", "ja": "休憩完了・もう一度釣る"},
	"显示 / 隐藏窗口": {"en": "Show / Hide Window", "ja": "ウィンドウ表示 / 非表示"},
	"开始专注甩杆": {"en": "Cast & Focus", "ja": "集中を開始"},
	"暂停专注": {"en": "Pause Focus", "ja": "一時停止"},
	"切换角落小窗": {"en": "Toggle Mini Bar", "ja": "ミニバー切替"},
	"静音 / 取消静音": {"en": "Toggle Mute", "ja": "ミュート切替"},
	"退出工位池塘": {"en": "Quit Desk Pond", "ja": "終了"},
	"午后鱼塘": {"en": "Afternoon Pond", "ja": "午後の池"},
	"工位小憩": {"en": "Desk Nap", "ja": "デスクの小休止"},
	"晴日浮标": {"en": "Sunny Bobber", "ja": "晴れの日のウキ"},
	"池畔微风": {"en": "Pond Breeze", "ja": "池畔のそよ風"},
	"深夜加班": {"en": "Late Night Overtime", "ja": "深夜の残業"},
	"台灯微光": {"en": "Desk Lamp Glow", "ja": "デスクライトの灯り"},
	"你的水族馆": {"en": "Your Aquarium", "ja": "あなたの水槽"},
	"你的森林": {"en": "Your Forest", "ja": "あなたの森"},
}

const FISH_NAMES := {
	"slacking_crucian": {"en": "Slacking Crucian", "ja": "サボりフナ"},
	"salted_fish": {"en": "Salted Fish", "ja": "塩漬け魚"},
	"meeting_carp": {"en": "Meeting Carp", "ja": "会議ゴイ"},
	"commute_sardine": {"en": "Commute Sardine", "ja": "通勤イワシ"},
	"keyboard_loach": {"en": "Keyboard Loach", "ja": "キーボードドジョウ"},
	"deadline_goldfish": {"en": "Deadline Goldfish", "ja": "締切キンギョ"},
	"weekly_pufferfish": {"en": "Weekly Report Puffer", "ja": "週報フグ"},
	"overtime_eel": {"en": "Overtime Eel", "ja": "残業ウナギ"},
	"drift_bottle": {"en": "Drift Bottle", "ja": "漂流ビン"},
	"annual_koi": {"en": "Year-End Bonus Koi", "ja": "ボーナス錦鯉"},
	"slacking_legend": {"en": "Mythic Slacker Fish", "ja": "伝説の主魚"},
	"nap_sunfish": {"en": "Naptime Sunfish", "ja": "昼寝マンボウ"},
	"scope_sunfish": {"en": "Scope Creep Sunfish", "ja": "仕様追加マンボウ"},
	"bonus_guppy": {"en": "Payday Guppy", "ja": "給料日グッピー"},
}

func set_lang(code: String) -> void:
	var next := code if code in ["zh", "en", "ja"] else "zh"
	if lang == next:
		return
	lang = next
	changed.emit(lang)

func t(zh_text: String) -> String:
	if lang == "zh":
		return zh_text
	if UI.has(zh_text):
		var entry: Dictionary = UI[zh_text]
		return String(entry.get(lang, zh_text))
	return zh_text

func fish_name(fish_id: String, zh_fallback: String) -> String:
	if lang == "zh":
		return zh_fallback
	if FISH_NAMES.has(fish_id):
		var entry: Dictionary = FISH_NAMES[fish_id]
		return String(entry.get(lang, zh_fallback))
	return zh_fallback
