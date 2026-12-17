extends Node
# Steam 成就体系与零依赖桥接层（autoload 名 SteamBridge）。
# - 本地始终记录并持久化已解锁成就，成长档案可直接展示「成就 X/18」。
# - 拿到 Steam AppID 并安装 GodotSteam GDExtension 后，会自动通过 Steam 单例同步官方跳杯，
#   无 SDK 时静默降级，绝不影响桌面/Web/安卓打包与运行。

signal achievement_unlocked(ach_id: String, info: Dictionary)

const ACHIEVEMENTS := [
	{"id": "FIRST_CAST", "zh": "第一杆", "zh_desc": "完成第 1 次专注钓鱼", "en": "First Cast", "en_desc": "Complete your first focus session", "ja": "はじめの一投", "ja_desc": "最初の集中セッションを完了する"},
	{"id": "FOCUS_10", "zh": "渐入佳境", "zh_desc": "累计完成 10 次专注", "en": "Getting in the Flow", "en_desc": "Complete 10 focus sessions", "ja": "波に乗る", "ja_desc": "集中セッションを累計10回完了する"},
	{"id": "FOCUS_50", "zh": "工位老钓手", "zh_desc": "累计完成 50 次专注", "en": "Desk Angler", "en_desc": "Complete 50 focus sessions", "ja": "ベテラン釣り師", "ja_desc": "集中セッションを累計50回完了する"},
	{"id": "FOCUS_100", "zh": "摸鱼大师", "zh_desc": "累计完成 100 次专注", "en": "Master of Calm", "en_desc": "Complete 100 focus sessions", "ja": "池の主", "ja_desc": "集中セッションを累計100回完了する"},
	{"id": "NIGHT_OWL", "zh": "深夜台灯", "zh_desc": "在夜晚完成 1 次专注", "en": "Midnight Desk Lamp", "en_desc": "Finish a focus session at night", "ja": "深夜のデスクライト", "ja_desc": "夜間に集中セッションを完了する"},
	{"id": "RAINY_DAY", "zh": "听雨垂钓", "zh_desc": "在细雨天气下完成 1 次专注", "en": "Rainy Day Cast", "en_desc": "Finish a focus session in rainy weather", "ja": "雨音フィッシング", "ja_desc": "雨の天気で集中セッションを完了する"},
	{"id": "SPECIES_5", "zh": "初识池塘", "zh_desc": "图鉴解锁 5 种不同的鱼", "en": "Pond Acquaintance", "en_desc": "Discover 5 different fish species", "ja": "池の仲間たち", "ja_desc": "図鑑で5種類の魚を発見する"},
	{"id": "SPECIES_ALL", "zh": "全图鉴钓客", "zh_desc": "解锁池塘全部 14 种鱼", "en": "Complete Field Guide", "en_desc": "Discover all 14 fish species", "ja": "図鑑コンプリート", "ja_desc": "全14種類の魚を図鑑に登録する"},
	{"id": "OVER_EEL", "zh": "深夜加班鳗", "zh_desc": "钓到一条「加班鳗鱼」", "en": "Overtime Eel", "en_desc": "Catch an Overtime Eel", "ja": "残業ウナギ", "ja_desc": "「残業ウナギ」を釣り上げる"},
	{"id": "FIRST_TREE", "zh": "种下第一棵树", "zh_desc": "完成任务让森林长成第 1 棵树", "en": "First Sapling Grown", "en_desc": "Grow your first mature tree from tasks", "ja": "はじめての木", "ja_desc": "タスク完了で最初の木を育てる"},
	{"id": "FOREST_10", "zh": "池畔成林", "zh_desc": "森林累计长成 10 棵树", "en": "Lakeside Grove", "en_desc": "Grow 10 mature trees in your forest", "ja": "池畔の森", "ja_desc": "森に10本の木を育てる"},
	{"id": "TANK_STAR_3", "zh": "三星生态缸", "zh_desc": "生态缸历史评级达到 3 星", "en": "Three-Star Ecosystem", "en_desc": "Reach a 3-star aquarium rating", "ja": "三つ星アクアリウム", "ja_desc": "アクアリウム評価で星3を達成する"},
	{"id": "TANK_STAR_5", "zh": "满星水族馆", "zh_desc": "生态缸历史评级达到 5 星", "en": "Five-Star Sanctuary", "en_desc": "Reach a 5-star aquarium rating", "ja": "五つ星アクアリウム", "ja_desc": "アクアリウム評価で星5を達成する"},
	{"id": "FIRST_VISITOR", "zh": "神秘来客", "zh_desc": "迎来第 1 位生态缸访客", "en": "Curious Visitor", "en_desc": "Welcome your first aquarium visitor", "ja": "ふしぎな訪問者", "ja_desc": "最初のアクアリウム訪問者を迎える"},
	{"id": "VISITORS_4", "zh": "客满池塘", "zh_desc": "累计迎来 4 位不同访客", "en": "Busy Sanctuary", "en_desc": "Welcome 4 different aquarium visitors", "ja": "にぎやかな水槽", "ja_desc": "4種類の訪問者を迎える"},
	{"id": "ROD_COLLECTOR", "zh": "装备党", "zh_desc": "工位背包拥有 3 根以上钓竿", "en": "Gear Enthusiast", "en_desc": "Own 3 or more fishing rods", "ja": "道具コレクター", "ja_desc": "釣り竿を3本以上集める"},
	{"id": "SALVAGE_5", "zh": "池底考古", "zh_desc": "收集 5 件池底或纪念收藏品", "en": "Pond Archaeologist", "en_desc": "Collect 5 keepsakes from the pond", "ja": "池底の発掘家", "ja_desc": "コレクションを5個集める"},
	{"id": "ACTIVE_7", "zh": "七日陪伴", "zh_desc": "累计活跃 7 天（无需连续）", "en": "Seven Calm Days", "en_desc": "Spend 7 active days by the pond", "ja": "七日間のともだち", "ja_desc": "累計7日間池で過ごす"},
]

var steam_ready := false
var unlocked: Dictionary = {}  # id -> date_str

func _ready() -> void:
	if Engine.has_singleton("Steam"):
		var s := Engine.get_singleton("Steam")
		if s.has_method("steamInitEx"):
			var res: Dictionary = s.call("steamInitEx", false)
			steam_ready = int(res.get("status", 1)) == 0
		elif s.has_method("steamInit"):
			s.call("steamInit")
			steam_ready = true

func bind(save_data: Dictionary) -> void:
	if not save_data.has("achievements") or typeof(save_data["achievements"]) != TYPE_DICTIONARY:
		save_data["achievements"] = {}
	unlocked = save_data["achievements"]

func is_unlocked(ach_id: String) -> bool:
	return unlocked.has(ach_id)

func unlocked_count() -> int:
	return unlocked.size()

func total_count() -> int:
	return ACHIEVEMENTS.size()

func find(ach_id: String) -> Dictionary:
	for a in ACHIEVEMENTS:
		if String(a["id"]) == ach_id:
			return a
	return {}

func unlock(ach_id: String, date_str := "") -> bool:
	if unlocked.has(ach_id):
		return false
	var info := find(ach_id)
	if info.is_empty():
		return false
	unlocked[ach_id] = date_str if date_str != "" else Time.get_date_string_from_system()
	_push_to_steam(ach_id)
	achievement_unlocked.emit(ach_id, info)
	return true

func _push_to_steam(ach_id: String) -> void:
	if not steam_ready or not Engine.has_singleton("Steam"):
		return
	var s := Engine.get_singleton("Steam")
	if s.has_method("setAchievement"):
		s.call("setAchievement", ach_id)
	if s.has_method("storeStats"):
		s.call("storeStats")

# 按当前游戏状态统一检查并补齐所有已达成的成就，返回本次新解锁的成就列表
func evaluate(save_data: Dictionary, ctx: Dictionary) -> Array:
	var newly: Array = []
	var today := String(ctx.get("today", Time.get_date_string_from_system()))
	var sessions := int(save_data.get("total_focus_sessions", 0))
	var active_days := int(save_data.get("active_days", 1))
	var fish_count: Dictionary = save_data.get("fish_count", {})
	var species := 0
	for k in fish_count.keys():
		if int(fish_count[k]) > 0:
			species += 1
	var mature_trees := int(ctx.get("mature_trees", 0))
	var best_stars := int((save_data.get("eco", {}) as Dictionary).get("best_stars", 0))
	var visitors: Dictionary = (save_data.get("eco", {}) as Dictionary).get("visitors_arrived", {})
	var tackle_d: Dictionary = save_data.get("tackle", {})
	var rods: Array = tackle_d.get("owned_rods", [])
	var collectibles: Dictionary = tackle_d.get("collectibles", {})

	var conds := {
		"FIRST_CAST": sessions >= 1,
		"FOCUS_10": sessions >= 10,
		"FOCUS_50": sessions >= 50,
		"FOCUS_100": sessions >= 100,
		"NIGHT_OWL": bool(ctx.get("just_focused_night", false)),
		"RAINY_DAY": bool(ctx.get("just_focused_rain", false)),
		"SPECIES_5": species >= 5,
		"SPECIES_ALL": species >= 14,
		"OVER_EEL": int(fish_count.get("overtime_eel", 0)) > 0,
		"FIRST_TREE": mature_trees >= 1,
		"FOREST_10": mature_trees >= 10,
		"TANK_STAR_3": best_stars >= 3,
		"TANK_STAR_5": best_stars >= 5,
		"FIRST_VISITOR": visitors.size() >= 1,
		"VISITORS_4": visitors.size() >= 4,
		"ROD_COLLECTOR": rods.size() >= 3,
		"SALVAGE_5": collectibles.size() >= 5,
		"ACTIVE_7": active_days >= 7,
	}
	for id in conds.keys():
		if bool(conds[id]) and unlock(String(id), today):
			newly.append(find(String(id)))
	return newly

func title_of(info: Dictionary, lang := "zh") -> String:
	if lang == "en":
		return String(info.get("en", info.get("zh", "")))
	if lang == "ja":
		return String(info.get("ja", info.get("zh", "")))
	return String(info.get("zh", ""))

func desc_of(info: Dictionary, lang := "zh") -> String:
	if lang == "en":
		return String(info.get("en_desc", info.get("zh_desc", "")))
	if lang == "ja":
		return String(info.get("ja_desc", info.get("zh_desc", "")))
	return String(info.get("zh_desc", ""))
