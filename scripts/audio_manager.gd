extends Node
# 全局音频管理（autoload 名 Audio）。
# 轻柔、克制：支持可选纯音乐 BGM（双通道渐弱渐强无缝切歌 / 随机轮播 / 单曲循环 / 关闭）、
# 环境水声常驻与事件音效，三路音量独立可调，也可一键总静音，状态由 main 持久化。

signal bgm_changed(mode_id: String, playing_id: String)

const A_CHIME := preload("res://assets/audio/chime.wav")
const A_CAST := preload("res://assets/audio/cast.wav")
const A_CATCH := preload("res://assets/audio/catch.wav")
const A_TASK := preload("res://assets/audio/task_done.wav")
const A_BREAK_END := preload("res://assets/audio/break_end.wav")

# 可选环境白噪音清单（真实自然录音无缝循环，来源见 AMBIENT_CREDITS.txt）
const AMBIENT_TRACKS := [
	{"id": "water", "name": "池畔流水", "path": "res://assets/audio/ambient_water.ogg"},
	{"id": "rain", "name": "窗外细雨", "path": "res://assets/audio/ambient_rain.ogg"},
	{"id": "night", "name": "夏夜虫鸣", "path": "res://assets/audio/ambient_night.ogg"},
]

# 可选纯音乐 BGM 清单（音频放入 assets/audio/bgm/*.ogg 后自动点亮，缺失时静默降级不报错）
const BGM_TRACKS := [
	{"id": "afternoon_pond", "name": "午后鱼塘", "desc": "温暖 Lo-fi · 日常专注", "path": "res://assets/audio/bgm/afternoon_pond.ogg"},
	{"id": "desk_nap", "name": "工位小憩", "desc": "柔和 Lo-fi · 轻缓放空", "path": "res://assets/audio/bgm/desk_nap.ogg"},
	{"id": "sunny_bobber", "name": "晴日浮标", "desc": "治愈指弹 · 像素田园", "path": "res://assets/audio/bgm/sunny_bobber.ogg"},
	{"id": "pond_breeze", "name": "池畔微风", "desc": "轻松民谣 · 午后水面", "path": "res://assets/audio/bgm/pond_breeze.ogg"},
	{"id": "late_night", "name": "深夜加班", "desc": "慵懒电钢 · 夜晚台灯", "path": "res://assets/audio/bgm/late_night.ogg"},
	{"id": "lamp_glow", "name": "台灯微光", "desc": "舒缓爵士 · 深夜独处", "path": "res://assets/audio/bgm/lamp_glow.ogg"},
]

const BGM_BASE_DB := -12.0
const AMBIENT_BASE_DB := -14.0
const SFX_BASE_DB := -6.0
const SILENT_DB := -60.0

# 渐弱渐强时长：手动切歌 1.2s/1.4s，曲尾自动交界提前 2.6s 平滑交叉淡化
const MANUAL_FADE_OUT_SEC := 1.2
const MANUAL_FADE_IN_SEC := 1.4
const STOP_FADE_OUT_SEC := 0.6
const AUTO_CROSSFADE_SEC := 2.6

var muted := false
var bgm_id := "afternoon_pond"   # "off" / "shuffle" / BGM_TRACKS 中的 id
var ambient_id := "water"        # "off" / "water" / "rain" / "night"
var bgm_volume := 0.7            # 0.0..1.0
var ambient_volume := 0.7        # 0.0..1.0
var sfx_volume := 0.85           # 0.0..1.0
var _playing_bgm_id := ""        # 实际正在播的曲目 id（轮播模式下区分具体哪首）
var _playing_ambient_id := ""

var _ambient: AudioStreamPlayer
var _ambient_tween: Tween
var _ambient_cache: Dictionary = {}
var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_tweens: Array = [null, null]
var _bgm_active := 0
var _bgm_watch: Timer
var _bgm_cache: Dictionary = {}  # id -> AudioStream
var _pool: Array[AudioStreamPlayer] = []
var _pool_idx := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ambient = AudioStreamPlayer.new()
	_ambient.volume_db = SILENT_DB
	add_child(_ambient)

	# 双通道 BGM 播放器，用于在两曲交界与手动切歌时平滑交叉淡化（渐弱 + 渐强）
	for i in range(2):
		var bp := AudioStreamPlayer.new()
		bp.volume_db = SILENT_DB
		bp.finished.connect(_on_bgm_channel_finished.bind(i))
		add_child(bp)
		_bgm_players.append(bp)

	_bgm_watch = Timer.new()
	_bgm_watch.wait_time = 0.2
	_bgm_watch.timeout.connect(_check_bgm_crossfade)
	add_child(_bgm_watch)

	for i in range(5):
		var p := AudioStreamPlayer.new()
		p.volume_db = _vol_to_db(sfx_volume, SFX_BASE_DB)
		add_child(p)
		_pool.append(p)

# main 启动时调用，一次性恢复存档里的音频设置。
func init_audio(settings: Dictionary) -> void:
	muted = bool(settings.get("muted", false))
	bgm_id = String(settings.get("bgm_id", "afternoon_pond"))
	ambient_id = String(settings.get("ambient_id", "water"))
	if ambient_id != "off" and _find_ambient(ambient_id).is_empty():
		ambient_id = "water"
	bgm_volume = clampf(float(settings.get("bgm_volume", 0.7)), 0.0, 1.0)
	ambient_volume = clampf(float(settings.get("ambient_volume", 0.7)), 0.0, 1.0)
	sfx_volume = clampf(float(settings.get("sfx_volume", 0.85)), 0.0, 1.0)
	_apply_sfx_volume()
	_refresh_ambient(true)
	_refresh_bgm(true)

# 兼容旧调用签名
func init_muted(is_muted: bool) -> void:
	muted = is_muted
	_refresh_ambient()
	_refresh_bgm(false)

func set_muted(is_muted: bool) -> void:
	muted = is_muted
	if muted:
		for p in _pool:
			if p.playing:
				p.stop()
	_refresh_ambient()
	_refresh_bgm(true)

func set_bgm(id: String) -> void:
	if id != "off" and id != "shuffle" and _find_track(id).is_empty():
		id = "off"
	bgm_id = id
	_refresh_bgm(true)

func set_bgm_volume(vol: float) -> void:
	bgm_volume = clampf(vol, 0.0, 1.0)
	_refresh_bgm(false)

func set_ambient(id: String) -> void:
	if id != "off" and _find_ambient(id).is_empty():
		id = "off"
	ambient_id = id
	_refresh_ambient(true)

func set_ambient_volume(vol: float) -> void:
	ambient_volume = clampf(vol, 0.0, 1.0)
	_refresh_ambient(false)

func set_sfx_volume(vol: float) -> void:
	sfx_volume = clampf(vol, 0.0, 1.0)
	_apply_sfx_volume()

func get_playing_bgm_id() -> String:
	return _playing_bgm_id

func get_track_name(id: String) -> String:
	if id == "off":
		return "关闭（仅水声）"
	if id == "shuffle":
		return "随机轮播"
	var t := _find_track(id)
	return String(t.get("name", ""))

func is_track_ready(id: String) -> bool:
	var t := _find_track(id)
	if t.is_empty():
		return false
	return _resolve_track_path(String(t["path"])) != ""

func ready_track_ids() -> Array[String]:
	var ids: Array[String] = []
	for t in BGM_TRACKS:
		var id := String(t["id"])
		if is_track_ready(id):
			ids.append(id)
	return ids

func has_any_bgm() -> bool:
	return not ready_track_ids().is_empty()

static func _vol_to_db(vol: float, base_db: float) -> float:
	if vol <= 0.005:
		return SILENT_DB
	return linear_to_db(clampf(vol, 0.005, 1.0)) + base_db

func _find_track(id: String) -> Dictionary:
	for t in BGM_TRACKS:
		if String(t["id"]) == id:
			return t
	return {}

func _resolve_track_path(ogg_path: String) -> String:
	if ResourceLoader.exists(ogg_path):
		return ogg_path
	var stem := ogg_path.get_basename()
	for ext in [".mp3", ".wav"]:
		if ResourceLoader.exists(stem + ext):
			return stem + ext
	return ""

func _load_bgm_stream(id: String) -> AudioStream:
	if _bgm_cache.has(id):
		return _bgm_cache[id]
	var t := _find_track(id)
	if t.is_empty():
		return null
	var p := _resolve_track_path(String(t["path"]))
	if p == "":
		return null
	var stream := load(p) as AudioStream
	if stream != null:
		_disable_stream_loop(stream)
		_bgm_cache[id] = stream
	return stream

func _disable_stream_loop(stream: AudioStream) -> void:
	# 统一关闭底层硬循环，由双通道交叉淡化在曲尾平滑接棒
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = false
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED

func _pick_next_track_id(avoid_current: bool) -> String:
	if bgm_id == "off":
		return ""
	var avail := ready_track_ids()
	if avail.is_empty():
		return ""
	if bgm_id == "shuffle":
		var pool := avail.duplicate()
		if avoid_current and pool.size() > 1 and pool.has(_playing_bgm_id):
			pool.erase(_playing_bgm_id)
		return String(pool[randi() % pool.size()])
	return bgm_id if avail.has(bgm_id) else ""

func _active_player() -> AudioStreamPlayer:
	return _bgm_players[_bgm_active] if _bgm_players.size() == 2 else null

func _refresh_bgm(fade: bool) -> void:
	if _bgm_players.size() < 2:
		return
	var target_db := _vol_to_db(bgm_volume, BGM_BASE_DB)
	var want_play := not muted and bgm_volume > 0.005 and bgm_id != "off"
	if not want_play:
		_stop_all_bgm(fade)
		return

	var active := _active_player()
	# 已在播符合当前模式的曲目：直接平滑调整目标音量即可
	var keep_playing := active.playing and _playing_bgm_id != "" and (
		(bgm_id == "shuffle" and is_track_ready(_playing_bgm_id)) or bgm_id == _playing_bgm_id
	)
	if keep_playing:
		_kill_channel_tween(_bgm_active)
		if fade:
			var tw := create_tween()
			tw.tween_property(active, "volume_db", target_db, 0.25)
			_bgm_tweens[_bgm_active] = tw
		else:
			active.volume_db = target_db
		_sync_watch_timer(true)
		bgm_changed.emit(bgm_id, _playing_bgm_id)
		return

	var next_id := _pick_next_track_id(false)
	if next_id == "":
		_stop_all_bgm(false)
		return
	_crossfade_to(next_id, MANUAL_FADE_OUT_SEC if fade else 0.0, MANUAL_FADE_IN_SEC if fade else 0.0)

func _crossfade_to(track_id: String, fade_out_sec: float, fade_in_sec: float) -> void:
	var stream := _load_bgm_stream(track_id)
	if stream == null:
		_stop_all_bgm(false)
		return

	var old_idx := _bgm_active
	var new_idx := 1 - _bgm_active
	var old_player := _bgm_players[old_idx]
	var new_player := _bgm_players[new_idx]
	var target_db := _vol_to_db(bgm_volume, BGM_BASE_DB)

	# 1) 旧通道渐弱直至停止
	_kill_channel_tween(old_idx)
	if old_player.playing:
		if fade_out_sec > 0.01:
			var tw_out := create_tween()
			tw_out.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw_out.tween_property(old_player, "volume_db", SILENT_DB, fade_out_sec)
			tw_out.tween_callback(func():
				if old_idx != _bgm_active and old_player.playing:
					old_player.stop()
			)
			_bgm_tweens[old_idx] = tw_out
		else:
			old_player.stop()

	# 2) 新通道从静音渐强进入
	_kill_channel_tween(new_idx)
	_bgm_active = new_idx
	_playing_bgm_id = track_id
	new_player.stop()
	new_player.stream = stream
	if fade_in_sec > 0.01:
		new_player.volume_db = SILENT_DB
		new_player.play()
		var tw_in := create_tween()
		tw_in.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw_in.tween_property(new_player, "volume_db", target_db, fade_in_sec)
		_bgm_tweens[new_idx] = tw_in
	else:
		new_player.volume_db = target_db
		new_player.play()

	_sync_watch_timer(true)
	bgm_changed.emit(bgm_id, _playing_bgm_id)

func _stop_all_bgm(fade: bool) -> void:
	_playing_bgm_id = ""
	_sync_watch_timer(false)
	for i in range(_bgm_players.size()):
		_kill_channel_tween(i)
		var p := _bgm_players[i]
		if not p.playing:
			continue
		if fade:
			var tw := create_tween()
			tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_property(p, "volume_db", SILENT_DB, STOP_FADE_OUT_SEC)
			tw.tween_callback(func():
				if _playing_bgm_id == "" and p.playing:
					p.stop()
			)
			_bgm_tweens[i] = tw
		else:
			p.stop()
	bgm_changed.emit(bgm_id, "")

func _kill_channel_tween(idx: int) -> void:
	var tw = _bgm_tweens[idx]
	if tw != null and tw is Tween and (tw as Tween).is_valid():
		(tw as Tween).kill()
	_bgm_tweens[idx] = null

func _sync_watch_timer(running: bool) -> void:
	if _bgm_watch == null:
		return
	if running:
		if _bgm_watch.is_stopped():
			_bgm_watch.start()
	else:
		_bgm_watch.stop()

# 定时监测当前曲目是否临近结尾：剩余 <= AUTO_CROSSFADE_SEC 时提前启动两曲交叉淡化
func _check_bgm_crossfade() -> void:
	if muted or bgm_volume <= 0.005 or bgm_id == "off" or _playing_bgm_id == "":
		_sync_watch_timer(false)
		return
	var active := _active_player()
	if active == null or not active.playing or active.stream == null:
		return
	var total := active.stream.get_length()
	if total <= AUTO_CROSSFADE_SEC * 2.0:
		return
	var remain := total - active.get_playback_position()
	if remain <= AUTO_CROSSFADE_SEC:
		var next_id := _pick_next_track_id(true)
		if next_id != "":
			var dur := clampf(remain, 0.8, AUTO_CROSSFADE_SEC)
			_crossfade_to(next_id, dur, dur)

# 兜底：若极短音频未触发提前交叉淡化就自然播完，柔和渐强接下一首
func _on_bgm_channel_finished(channel_idx: int) -> void:
	if channel_idx != _bgm_active:
		return
	if muted or bgm_volume <= 0.005 or bgm_id == "off":
		return
	var next_id := _pick_next_track_id(true)
	if next_id != "":
		_crossfade_to(next_id, 0.0, MANUAL_FADE_IN_SEC)

func _apply_sfx_volume() -> void:
	var db := _vol_to_db(sfx_volume, SFX_BASE_DB)
	for p in _pool:
		p.volume_db = db

func _find_ambient(id: String) -> Dictionary:
	for t in AMBIENT_TRACKS:
		if String(t["id"]) == id:
			return t
	return {}

func _load_ambient_stream(id: String) -> AudioStream:
	if _ambient_cache.has(id):
		return _ambient_cache[id]
	var t := _find_ambient(id)
	if t.is_empty():
		return null
	var p := String(t["path"])
	if not ResourceLoader.exists(p):
		return null
	var stream := load(p) as AudioStream
	if stream != null:
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		elif stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = true
		_ambient_cache[id] = stream
	return stream

func _kill_ambient_tween() -> void:
	if _ambient_tween != null and _ambient_tween.is_valid():
		_ambient_tween.kill()
	_ambient_tween = null

func _refresh_ambient(fade := false) -> void:
	if _ambient == null:
		return
	var want_play := not muted and ambient_volume > 0.005 and ambient_id != "off"
	var target_db := _vol_to_db(ambient_volume, AMBIENT_BASE_DB)
	if not want_play:
		_playing_ambient_id = ""
		_kill_ambient_tween()
		if fade and _ambient.playing:
			_ambient_tween = create_tween()
			_ambient_tween.tween_property(_ambient, "volume_db", SILENT_DB, 0.45)
			_ambient_tween.tween_callback(func():
				if _playing_ambient_id == "" and _ambient != null:
					_ambient.stop()
			)
		else:
			_ambient.stop()
		return

	if _playing_ambient_id == ambient_id and _ambient.playing:
		_kill_ambient_tween()
		_ambient.volume_db = target_db
		return

	var stream := _load_ambient_stream(ambient_id)
	if stream == null:
		_playing_ambient_id = ""
		_ambient.stop()
		return

	_playing_ambient_id = ambient_id
	_kill_ambient_tween()
	if fade and _ambient.playing:
		_ambient_tween = create_tween()
		_ambient_tween.tween_property(_ambient, "volume_db", SILENT_DB, 0.35)
		_ambient_tween.tween_callback(func():
			if _ambient == null or _playing_ambient_id != ambient_id:
				return
			_ambient.stream = stream
			_ambient.volume_db = SILENT_DB
			_ambient.play()
		)
		_ambient_tween.tween_property(_ambient, "volume_db", target_db, 0.55)
	else:
		_ambient.stream = stream
		if fade:
			_ambient.volume_db = SILENT_DB
			_ambient.play()
			_ambient_tween = create_tween()
			_ambient_tween.tween_property(_ambient, "volume_db", target_db, 0.55)
		else:
			_ambient.volume_db = target_db
			_ambient.play()

func _play(stream: AudioStream, pitch_min := 1.0, pitch_max := 1.0) -> void:
	if muted or sfx_volume <= 0.005 or stream == null:
		return
	var p := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = stream
	p.volume_db = _vol_to_db(sfx_volume, SFX_BASE_DB)
	p.pitch_scale = randf_range(pitch_min, pitch_max)
	p.play()

func play_cast() -> void:
	_play(A_CAST, 0.97, 1.04)

func play_chime() -> void:
	_play(A_CHIME)

func play_catch() -> void:
	_play(A_CATCH, 0.96, 1.06)

func play_task_done() -> void:
	_play(A_TASK, 0.98, 1.05)

# 休息结束：比专注结束更轻的「叮—咚」，提醒可以回来甩杆了
func play_break_end() -> void:
	_play(A_BREAK_END)

# 投喂：借用甩杆的入水声，调高音调变成轻轻的「扑通」
func play_feed() -> void:
	_play(A_CAST, 1.45, 1.6)

# 收集珍珠泡泡
func play_pearl() -> void:
	_play(A_CATCH, 1.25, 1.35)
