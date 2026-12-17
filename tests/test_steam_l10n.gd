extends SceneTree
# Steam 成就桥接层与三语本地化的无头测试：
#   godot --headless --path . -s res://tests/test_steam_l10n.gd

var failures := 0
var checks := 0

func _initialize() -> void:
	await process_frame
	_test_l10n()
	_test_achievements()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _check(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		print("FAIL: ", what)

func _test_l10n() -> void:
	var l10n := root.get_node("L10n")
	_check(l10n != null, "L10n autoload 存在")
	l10n.set_lang("zh")
	_check(l10n.t("池塘") == "池塘", "中文原文直出")
	l10n.set_lang("en")
	_check(l10n.t("池塘") == "Pond", "英文翻译命中")
	_check(l10n.fish_name("overtime_eel", "加班鳗鱼") == "Overtime Eel", "英文鱼名命中")
	l10n.set_lang("ja")
	_check(l10n.t("池塘") == "池", "日文翻译命中")
	_check(l10n.t("未收录的句子") == "未收录的句子", "未命中文本回退原句")
	l10n.set_lang("zh")

func _test_achievements() -> void:
	var sb := root.get_node("SteamBridge")
	_check(sb != null, "SteamBridge autoload 存在")
	_check(sb.total_count() == 18, "共定义 18 项成就")
	var data := {"achievements": {}, "total_focus_sessions": 12, "active_days": 8,
		"fish_count": {"overtime_eel": 1, "slacking_crucian": 2, "meeting_carp": 1, "salted_fish": 1, "commute_sardine": 1},
		"eco": {"best_stars": 3, "visitors_arrived": {"hermit_crab": true}},
		"tackle": {"owned_rods": ["bamboo", "blue_light", "deep_work"], "collectibles": {"a": 1, "b": 1, "c": 1, "d": 1, "e": 1}}}
	sb.bind(data)
	var newly: Array = sb.evaluate(data, {"today": "2026-12-17", "mature_trees": 2, "just_focused_night": true, "just_focused_rain": true})
	_check(newly.size() >= 10, "批量评估解锁多项成就（实际 %d）" % newly.size())
	_check(sb.is_unlocked("FIRST_CAST") and sb.is_unlocked("FOCUS_10"), "专注成就解锁")
	_check(sb.is_unlocked("NIGHT_OWL") and sb.is_unlocked("RAINY_DAY"), "夜晚与细雨成就解锁")
	_check(sb.is_unlocked("OVER_EEL") and sb.is_unlocked("SPECIES_5"), "鱼种成就解锁")
	_check(sb.is_unlocked("TANK_STAR_3") and sb.is_unlocked("FIRST_VISITOR"), "生态缸成就解锁")
	_check(sb.is_unlocked("ROD_COLLECTOR") and sb.is_unlocked("SALVAGE_5"), "背包成就解锁")
	# 幂等性：再次评估不重复触发
	var again: Array = sb.evaluate(data, {"today": "2026-12-17", "mature_trees": 2, "just_focused_night": true, "just_focused_rain": true})
	_check(again.is_empty(), "重复评估保持幂等")
