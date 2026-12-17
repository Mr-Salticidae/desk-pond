extends SceneTree
# 音频与 BGM 系统的无头测试：
#   godot --headless --path . -s res://tests/test_audio.gd
# 验证：默认音频存档、旧存档兼容、音量换算边界、无 BGM 文件优雅降级、主界面声音卡片交互。

var failures := 0
var checks := 0

func _initialize() -> void:
	await process_frame
	_test_save_defaults()
	_test_audio_manager()
	await _test_audio_ui()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _check(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		print("FAIL: ", what)

func _test_save_defaults() -> void:
	var sm := SaveManager.new()
	var def := sm.get_default_save()
	var st: Dictionary = def["settings"]
	_check(String(st.get("bgm_id", "")) == "afternoon_pond", "默认 bgm_id 为 afternoon_pond")
	_check(String(st.get("ambient_id", "")) == "water", "默认 ambient_id 为 water")
	_check(String(st.get("weather", "")) == "clear", "默认 weather 为 clear")
	_check(is_equal_approx(float(st.get("bgm_volume", -1.0)), 0.7), "默认音乐音量 0.7")
	_check(is_equal_approx(float(st.get("ambient_volume", -1.0)), 0.7), "默认水声音量 0.7")
	_check(is_equal_approx(float(st.get("sfx_volume", -1.0)), 0.85), "默认音效音量 0.85")

	# 旧存档只有 muted，加载时应自动补齐新增的音频字段
	var old_path := "user://test_audio_old_save.json"
	SaveManager.save_path = old_path
	sm.save_game({"settings": {"muted": true, "focus_minutes": 30}})
	var loaded := sm.load_save()
	var ls: Dictionary = loaded["settings"]
	_check(bool(ls["muted"]) == true, "旧存档 muted=true 保留")
	_check(int(ls["focus_minutes"]) == 30, "旧存档 focus_minutes 保留")
	_check(String(ls["bgm_id"]) == "afternoon_pond", "旧存档补齐 bgm_id")
	_check(is_equal_approx(float(ls["bgm_volume"]), 0.7), "旧存档补齐 bgm_volume")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(old_path))

func _test_audio_manager() -> void:
	var audio := root.get_node("Audio")
	_check(audio != null, "Audio autoload 存在")
	_check(audio.BGM_TRACKS.size() == 6, "预设 6 首纯音乐槽位")
	_check(audio.ready_track_ids().size() == 6, "6 首纯音乐 OGG 均已就绪可播")
	_check(audio.AMBIENT_TRACKS.size() == 3, "预设 3 轨真实自然环境音")
	for at in audio.AMBIENT_TRACKS:
		_check(ResourceLoader.exists(String(at["path"])), "环境音文件就绪：%s" % String(at["id"]))
	audio.set_ambient("rain")
	_check(audio.ambient_id == "rain", "可切换到窗外细雨环境音")
	audio.set_ambient("night")
	_check(audio.ambient_id == "night", "可切换到夏夜虫鸣环境音")
	audio.set_ambient("water")
	_check(audio.ambient_id == "water", "可切回池畔流水环境音")
	_check(audio.get_track_name("off") == "关闭（仅水声）", "off 名称正确")
	_check(audio.get_track_name("shuffle") == "随机轮播", "shuffle 名称正确")
	_check(audio.get_track_name("afternoon_pond") == "午后鱼塘", "曲目名称映射正确")

	# 音量 dB 换算边界
	_check(is_equal_approx(audio._vol_to_db(0.0, -12.0), audio.SILENT_DB), "音量 0 映射为 SILENT_DB")
	_check(is_equal_approx(audio._vol_to_db(1.0, -12.0), -12.0), "音量 1.0 映射为基准 dB")
	_check(audio._vol_to_db(0.5, -12.0) < -12.0 and audio._vol_to_db(0.5, -12.0) > -30.0, "音量 0.5 处于合理 dB 区间")

	# 初始化与非法值兜底
	audio.init_audio({"muted": false, "bgm_id": "afternoon_pond", "bgm_volume": 1.5, "ambient_volume": -0.2, "sfx_volume": 0.6})
	_check(is_equal_approx(audio.bgm_volume, 1.0), "bgm_volume 上限 clamp 到 1.0")
	_check(is_equal_approx(audio.ambient_volume, 0.0), "ambient_volume 下限 clamp 到 0.0")
	_check(is_equal_approx(audio.sfx_volume, 0.6), "sfx_volume 生效")

	audio.set_bgm("non_existent_track")
	_check(audio.bgm_id == "off", "非法曲目 id 自动回退 off")
	audio.set_bgm("shuffle")
	_check(audio.bgm_id == "shuffle", "可切换到 shuffle")
	audio.set_muted(true)
	_check(audio.muted == true, "set_muted(true) 生效")
	audio.set_muted(false)
	_check(audio.muted == false, "set_muted(false) 生效")

	# 验证双通道平滑交叉淡化切歌
	_check(audio._bgm_players.size() == 2, "具备双通道 BGM 播放器")
	audio.set_bgm("afternoon_pond")
	var ch1: int = audio._bgm_active
	_check(audio.get_playing_bgm_id() == "afternoon_pond", "开始播放 afternoon_pond")
	audio.set_bgm("sunny_bobber")
	var ch2: int = audio._bgm_active
	_check(ch2 != ch1, "切歌时交替切换至另一声道执行渐弱渐强交叉淡化")
	_check(audio.get_playing_bgm_id() == "sunny_bobber", "新声道已接棒播放 sunny_bobber")
	_check(audio._bgm_tweens[ch2] != null, "新声道已启动渐强 Tween")

func _test_audio_ui() -> void:
	var test_save := "user://test_audio_ui_save.json"
	SaveManager.save_path = test_save
	var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	main._open_audio_window()
	await process_frame
	_check(main.audio_window != null and main.audio_window.visible, "点喇叭打开声音与背景音乐卡片")
	_check(main._audio_track_buttons.size() == 8, "列表包含 off + shuffle + 6 首曲目")
	_check(main._audio_weather_buttons.size() == 2, "包含 晴朗 / 细雨 天气切换")
	_check(main._audio_ambient_buttons.size() == 4, "包含 4 档环境音切换")
	_check(main._audio_sliders.size() == 3, "包含 音乐 / 环境 / 音效 3 条滑块")

	# 切换细雨天气应同步视觉并自动联动细雨环境音
	main._set_weather("rain")
	await process_frame
	_check(main.pixel_world.weather == "rain" and main.forest_view.weather == "rain", "细雨天气同步到池塘和森林")
	_check(root.get_node("Audio").ambient_id == "rain", "切到细雨自动联动窗外细雨环境音")
	main.pixel_world.set_bite_hint(true)
	_check(main.pixel_world.bite_hint == true, "咬钩前兆开关生效")
	main.pixel_world.play_catch_celebration(Color(0.95, 0.72, 0.28), "rare")
	_check(main.pixel_world.catch_anim_t > 0.0 and not main.pixel_world.bite_hint, "鱼跃出水动效启动并清除咬钩状态")

	# 切换静音开关同步 Audio 与存档
	main._audio_mute_toggle.button_pressed = true
	await process_frame
	_check(root.get_node("Audio").muted == true, "卡片静音开关同步到 Audio.muted")
	_check(bool(main.save_data["settings"]["muted"]) == true, "卡片静音开关写入存档")

	# 拖动滑块更新音量
	var s: HSlider = main._audio_sliders["bgm_volume"]["slider"]
	s.value = 45.0
	await process_frame
	_check(is_equal_approx(root.get_node("Audio").bgm_volume, 0.45), "音乐滑块同步到 Audio.bgm_volume")
	_check(is_equal_approx(float(main.save_data["settings"]["bgm_volume"]), 0.45), "音乐滑块写入存档")

	main.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save))
