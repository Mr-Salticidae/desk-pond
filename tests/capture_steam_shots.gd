extends Node
# 生成 Steam 商店 1920×1080（16:9）高清实机截图（6 张）+ 纯净宽景底图。
# 以 960×540 渲染后做 2× 最近邻无损整数放大至 1920×1080，像素锐利且不受显示器分辨率限制。
# 使用临时演示存档，绝不触碰玩家真实存档。
# 用法：godot --path . res://tests/capture_steam_shots.tscn

const DEMO_SAVE := "user://steam_demo_save.json"
const OUT_DIR := "res://promo/steam/screenshots"

var _main: Control

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	SaveManager.save_path = DEMO_SAVE
	_write_demo_save()

	get_window().borderless = true
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	get_window().content_scale_size = Vector2i(960, 540)
	get_window().size = Vector2i(960, 540)
	await get_tree().process_frame

	_main = load("res://scenes/Main.tscn").instantiate()
	add_child(_main)
	await _wait_frames(10)
	# 确保窗口保持 960×540 且锁定白天
	get_window().content_scale_size = Vector2i(960, 540)
	get_window().size = Vector2i(960, 540)
	_main.is_steam = true
	_main._refresh_update_badge()
	DayCycle.fixed_hour = 10.5
	DayCycle.refresh()
	_main.pomodoro_panel.start_focus()
	await _wait_frames(18)

	# 1. 白天池塘（自然池塘 + 荷叶荷花 + 宽屏显示器 + 挂饵甩杆）
	await _shot("01-pond-day")

	# 2. 夜晚池塘（星空弯月 + 屏幕代码彩蛋 + 夜光浮漂）
	DayCycle.fixed_hour = 21.5
	DayCycle.refresh()
	if _main.pixel_world:
		_main.pixel_world.screen_egg = "code"
		_main.pixel_world.screen_egg_left = 2.6
		_main.pixel_world.trigger_squirrel_egg()
		_main.pixel_world.squirrel_left = 1.8
		_main.pixel_world.queue_redraw()
	await _wait_frames(12)
	await _shot("02-pond-night")

	# 3. 工位背包（5 钓竿 / 5 鱼饵 / 12 收藏品）
	DayCycle.fixed_hour = 14.5
	DayCycle.refresh()
	_main.pixel_world.screen_egg_left = 0.0
	_main.pixel_world.squirrel_left = 0.0
	_main._open_tackle_box()
	await _wait_frames(10)
	await _shot("03-backpack")
	_main.tackle_box.hide()

	# 4. 生态缸全景（4 星大缸 + 鱼群 + 水草珊瑚 + 访客）
	_main._goto_aquarium("tank")
	_main._set_full_view(true)
	await _wait_frames(30)
	await _shot("04-aquarium")
	_main._set_full_view(false)

	# 5. 森林 + 成长档案（14 天柱图）
	_main._switch_room("forest")
	_main.room_tabs["forest"].set_pressed_no_signal(true)
	_main._open_ledger_window()
	await _wait_frames(10)
	await _shot("05-forest-ledger")
	_main.ledger_window.hide()

	# 6. 纯净无 UI 的白天自然池塘宽景实机图（供 make_steam_assets.gd 合成全套胶囊图）
	_main._switch_room("pond")
	_main.room_tabs["pond"].set_pressed_no_signal(true)
	DayCycle.fixed_hour = 10.5
	DayCycle.refresh()
	_main.top_bar_panel.hide()
	_main.bottom_margin.hide()
	if _main.full_view_button:
		_main.full_view_button.get_parent().hide()
	if _main.timer_chip:
		_main.timer_chip.hide()
	if _main.pixel_world and _main.pixel_world.status_label:
		_main.pixel_world.status_label.hide()
	for h in _main._resize_handles:
		h.hide()
	await _wait_frames(12)
	await _shot("06-banner-clean")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(DEMO_SAVE))
	print("STEAM SHOTS DONE")
	get_tree().quit()

func _wait_frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(1920, 1080, Image.INTERPOLATE_NEAREST)
	var path := ProjectSettings.globalize_path("%s/%s.png" % [OUT_DIR, name])
	img.save_png(path)
	print("SHOT ", name, " ", img.get_width(), "x", img.get_height())

func _write_demo_save() -> void:
	var sm := SaveManager.new()
	var data := sm.get_default_save()
	var today := sm.current_datetime().substr(0, 10)
	data["date"] = today
	data["seen_intro"] = true
	data["pomodoro_completed"] = 4
	data["tasks_completed"] = 3
	data["total_focus_sessions"] = 42
	data["total_tasks_completed"] = 36
	data["active_days"] = 18
	data["tree_growth_points"] = 27
	data["tree_stage"] = 3
	data["tasks"] = [
		{"id": "d1", "title": "整理本周项目进度文档", "done": true, "rewarded": true, "created_at": today, "completed_at": today},
		{"id": "d2", "title": "回复产品群里的接口确认", "done": true, "rewarded": true, "created_at": today, "completed_at": today},
		{"id": "d3", "title": "写完下周计划然后准点下班", "done": false, "rewarded": false, "created_at": today, "completed_at": null},
	]
	data["fish_count"] = {
		"slacking_crucian": 6,
		"salted_fish": 4,
		"meeting_carp": 3,
		"commute_sardine": 6,
		"keyboard_loach": 3,
		"deadline_goldfish": 2,
		"weekly_pufferfish": 2,
		"overtime_eel": 2,
		"drift_bottle": 1,
		"annual_koi": 1,
		"nap_sunfish": 3,
		"scope_sunfish": 1,
		"bonus_guppy": 2,
	}
	# 14 天成长记录
	var daily := {}
	var mins_seq := [50, 75, 25, 100, 75, 0, 50, 125, 75, 50, 100, 75, 50, 100]
	var base_unix := Time.get_unix_time_from_datetime_string(today + "T12:00:00")
	for i in range(14):
		var dstr := Time.get_date_string_from_unix_time(int(base_unix) - (13 - i) * 86400)
		var m: int = mins_seq[i]
		if m > 0:
			daily[dstr] = {"m": m, "n": m / 25, "t": 2 + (i % 3), "s": m / 5 + 4, "f": {"slacking_crucian": 1}}
	data["daily"] = daily
	data["daily_since"] = Time.get_date_string_from_unix_time(int(base_unix) - 13 * 86400)
	# 生态缸
	data["eco"]["migrated"] = true
	data["eco"]["seen_guide"] = true
	data["eco"]["shells"] = 268
	data["eco"]["tank_level"] = 2
	data["eco"]["best_stars"] = 4
	data["eco"]["last_stars"] = 4
	data["eco"]["tank_name"] = "周五下午的池塘"
	data["eco"]["owned"] = {
		"grass": 3, "hornwort": 3, "sword": 2, "moss_ball": 2, "duckweed": 2,
		"rock": 2, "driftwood": 1, "seashell": 1, "coral": 1, "anemone": 1,
		"airstone": 1, "filter": 1, "snail": 1, "shrimp": 1, "chest": 1,
	}
	data["eco"]["placed"] = [
		{"uid": 1, "id": "hornwort", "x": 0.12, "d": 0.25, "flip": false},
		{"uid": 2, "id": "sword", "x": 0.24, "d": 0.30, "flip": false},
		{"uid": 3, "id": "driftwood", "x": 0.42, "d": 0.45, "flip": false},
		{"uid": 4, "id": "coral", "x": 0.68, "d": 0.38, "flip": false},
		{"uid": 5, "id": "anemone", "x": 0.82, "d": 0.50, "flip": false},
		{"uid": 6, "id": "seashell", "x": 0.56, "d": 0.78, "flip": false},
		{"uid": 7, "id": "moss_ball", "x": 0.32, "d": 0.80, "flip": false},
		{"uid": 8, "id": "moss_ball", "x": 0.38, "d": 0.84, "flip": false},
		{"uid": 9, "id": "grass", "x": 0.18, "d": 0.70, "flip": false},
		{"uid": 10, "id": "grass", "x": 0.88, "d": 0.68, "flip": true},
		{"uid": 11, "id": "duckweed", "x": 0.30, "d": 0.20, "flip": false},
		{"uid": 12, "id": "duckweed", "x": 0.65, "d": 0.20, "flip": false},
		{"uid": 13, "id": "airstone", "x": 0.90, "d": 0.35, "flip": false},
		{"uid": 14, "id": "filter", "x": 0.08, "d": 0.22, "flip": false},
		{"uid": 15, "id": "shrimp", "x": 0.48, "d": 0.82, "flip": false},
		{"uid": 16, "id": "snail", "x": 0.74, "d": 0.84, "flip": false},
		{"uid": 17, "id": "chest", "x": 0.22, "d": 0.60, "flip": false},
	]
	data["eco"]["visitors_arrived"] = {"hermit_crab": true, "seahorse": true, "clownfish": true, "axolotl": true}
	data["eco"]["visitors_first"] = {"hermit_crab": today, "seahorse": today, "clownfish": today, "axolotl": today}
	# 工位背包
	data["tackle"] = {
		"owned_rods": ["bamboo", "blue_light", "deep_work", "night_shift"],
		"equipped_rod": "night_shift",
		"baits": {"midnight_krill": 3, "paperclip_magnet": 2, "iced_americano": 4},
		"equipped_bait": "midnight_krill",
		"collectibles": {
			"esc_keycap": {"count": 2, "first_date": today},
			"sticky_note": {"count": 1, "first_date": today},
			"clip_boat": {"count": 1, "first_date": today},
			"payday_hourglass": {"count": 1, "first_date": today},
			"ontime_ticket": {"count": 1, "first_date": today},
			"visitor_chime": {"count": 1, "first_date": today},
		},
	}
	sm.save_game(data)
