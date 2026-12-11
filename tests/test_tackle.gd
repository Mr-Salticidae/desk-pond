extends SceneTree
# 钓具、鱼饵与收藏品的无头测试：
#   godot --headless --path . --script tests/test_tackle.gd
# 全部通过时退出码 0，否则 1。

const TEST_SAVE := "user://test_tackle_save.json"

var failures := 0
var checks := 0

func _initialize() -> void:
	await process_frame
	_test_catalog_and_defaults()
	_test_rods_and_unlocks()
	_test_baits_and_multipliers()
	_test_salvage_milestones_and_bonuses()
	await _test_ui_and_main_integration()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _check(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		print("FAIL: ", what)

func _fish_data() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/fish_data.json"))

func _tank(shells := 500) -> EcoTank:
	var s := EcoTank.default_state()
	s["shells"] = shells
	var t := EcoTank.new()
	t.bind(s, _fish_data())
	return t

func _tackle() -> TackleManager:
	var tm := TackleManager.new()
	tm.bind(TackleManager.default_state())
	return tm

func _test_catalog_and_defaults() -> void:
	var tm := _tackle()
	_check(tm.rods.size() == 5, "5 根钓竿已加载")
	_check(tm.baits.size() == 5, "5 款鱼饵已加载")
	_check(tm.collectibles.size() == 12, "12 件收藏品已加载")
	_check(tm.owns_rod("bamboo") and tm.equipped_rod_id() == "bamboo", "默认拥有并装备竹节摸鱼竿")
	_check(tm.equipped_bait_id() == "", "默认无饵")
	var fish := _fish_data()
	_check(fish.size() == 14, "鱼类总数扩展至 14 种")
	_check(String(fish[0]["id"]) == "slacking_crucian" and String(fish[10]["id"]) == "slacking_legend", "旧鱼下标 0..10 保持不变（兼容旧分享码）")

func _test_rods_and_unlocks() -> void:
	var tm := _tackle()
	var eco := _tank(500)
	_check(not tm.buy_rod("blue_light", eco, {"total_sessions": 3}), "未满 5 次专注不可买蓝光护眼竿")
	_check(tm.buy_rod("blue_light", eco, {"total_sessions": 5}), "满 5 次专注可买蓝光护眼竿")
	_check(eco.shells() == 420 and tm.equipped_rod_id() == "blue_light", "购买扣贝壳并自动装备")
	_check(not tm.buy_rod("blue_light", eco, {"total_sessions": 5}), "已拥有不可重复购买")
	_check(tm.equip_rod("bamboo") and tm.equipped_rod_id() == "bamboo", "可免费切换回竹节摸鱼竿")

func _test_baits_and_multipliers() -> void:
	var tm := _tackle()
	var eco := _tank(500)
	tm.buy_rod("blue_light", eco, {"total_sessions": 5})
	_check(tm.buy_bait("midnight_krill", eco, 2), "可购买 2 份深夜磷虾")
	_check(tm.equipped_bait_id() == "midnight_krill" and tm.bait_count("midnight_krill") == 2, "无饵时购买自动挂上")
	var mult := tm.rarity_multipliers(false)
	_check(is_equal_approx(float(mult["uncommon"]), 1.4) and is_equal_approx(float(mult["rare"]), 1.8 * 2.5), "钓竿与鱼饵稀有度倍率叠加正确")

	# 夜班荧光竿在夜晚叠加稀有倍率
	tm.buy_rod("night_shift", eco, {"trees": 3})
	tm.equip_bait("")
	var day_m := tm.rarity_multipliers(false)
	var night_m := tm.rarity_multipliers(true)
	_check(is_equal_approx(float(day_m["rare"]), 1.0) and is_equal_approx(float(night_m["rare"]), 1.6), "夜班荧光竿仅在黄昏/夜晚提升稀有倍率")

func _test_salvage_milestones_and_bonuses() -> void:
	var tm := _tackle()
	var eco := _tank(1000)
	tm.buy_rod("deep_work", eco, {"best_stars": 2})
	tm.buy_bait("paperclip_magnet", eco, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var res := tm.resolve_focus(25, false, "2026-12-11", {"total_sessions": 15, "best_stars": 5, "trees": 5, "visitors_seen": 3}, rng)
	_check(int(res["extra_shells"]) == 2, "深度专注竿满 25 分钟额外 +2 贝壳")
	_check(bool(res["bait_exhausted"]) and tm.equipped_bait_id() == "", "1 份磁铁饵用完后自动切回无饵")
	var salvage: Dictionary = res["salvage"]
	_check(not salvage.is_empty() and bool(salvage["is_new"]), "回形针磁铁必捞到 1 件池底收藏品")
	_check((res["milestones"] as Array).size() == 4, "4 件里程碑收藏品达成条件自动获赠")
	_check(tm.grant_milestones({"total_sessions": 15, "best_stars": 5, "trees": 5, "visitors_seen": 3}, "2026-12-11").is_empty(), "里程碑收藏品幂等不重复颁发")

	# 冰美式咖啡渣 +1 树成长 & 重复打捞折算 +6 贝壳
	for c in tm.collectibles:
		if String(c.get("source", "")) == "salvage":
			tm.state["collectibles"][String(c["id"])] = {"count": 1, "first_date": "2026-12-11"}
	tm.buy_bait("paperclip_magnet", eco, 1)
	var dup_res := tm.resolve_focus(10, false, "2026-12-11", {}, rng)
	_check(not bool((dup_res["salvage"] as Dictionary)["is_new"]) and int((dup_res["salvage"] as Dictionary)["dup_shells"]) == TackleManager.DUPLICATE_SALVAGE_SHELLS, "重复打捞折算 +6 贝壳")
	tm.buy_bait("iced_americano", eco, 1)
	var coffee_res := tm.resolve_focus(10, false, "2026-12-11", {}, rng)
	_check(int(coffee_res["extra_tree_growth"]) == 1, "冰美式咖啡渣额外给小树 +1 成长")

	# 生态缸被动加成与珍珠上限加成
	var bonuses := tm.eco_bonuses()
	_check(float(bonuses["oxygen"]) == 3.0 and float(bonuses["clean"]) == 2.0 and float(bonuses["beauty"]) == 6.0 and float(bonuses["life"]) == 8.0 and int(bonuses["pearl_cap"]) == 3, "收藏品生态被动汇总正确：%s" % bonuses)
	var base_eval := eco.evaluate({"fish_counts": {"slacking_crucian": 2}})
	var boosted_eval := eco.evaluate({"fish_counts": {"slacking_crucian": 2}, "collectible_bonuses": bonuses})
	_check(int(boosted_eval["score"]) > int(base_eval["score"]), "收藏品被动提升生态评分")
	eco.state["last_stars"] = 5
	eco.state["pearls"] = EcoTank.PEARL_PENDING_CAP
	eco.state["pearl_date"] = "2026-12-10"
	eco.accrue_pearls("2026-12-11", int(bonuses["pearl_cap"]))
	_check(eco.pearls() == EcoTank.PEARL_PENDING_CAP + 3, "带薪沙漏提升珍珠待领上限")

func _test_ui_and_main_integration() -> void:
	SaveManager.save_path = TEST_SAVE
	var data := SaveManager.new().get_default_save()
	data["seen_intro"] = true
	data["eco"]["migrated"] = true
	data["eco"]["seen_guide"] = true
	data["eco"]["shells"] = 300
	data["total_focus_sessions"] = 10
	SaveManager.new().save_game(data)
	var main: Control = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	for i in range(4):
		await process_frame
	_check(main.tackle != null and main.tackle_box != null, "主场景初始化 TackleManager 与 TackleBox")
	_check(main.tackle_chip_panel.visible and main.tackle_chip_button.text == "背包", "顶栏显示背包入口")
	main._open_tackle_box()
	await process_frame
	_check(main.tackle_box.visible, "背包弹窗正常打开")
	main.tackle_box.open_box(main.tackle, main.eco, main._tackle_ctx(), "baits")
	main.tackle_box.open_box(main.tackle, main.eco, main._tackle_ctx(), "collectibles")
	main.tackle_box.hide()
	main._goto_aquarium("catalog")
	await process_frame
	_check(main.tackle_chip_panel.visible, "切去水族馆时顶栏背包依然可见")
	main.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
