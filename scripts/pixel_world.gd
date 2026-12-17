extends Control
class_name PixelWorld

signal cast_requested

# 一次完整动画循环的帧数（anim_timer 每 0.12s 一帧），所有周期动画都以它为基准做到无缝循环。
const LOOP := 360.0
const CLOUD_COLOR := Color(0.93, 0.95, 0.92, 0.95)
const POND_RIM := Color(0.17, 0.42, 0.52)
const POND_BODY := Color(0.24, 0.58, 0.70)
const POND_SHEEN := Color(0.36, 0.72, 0.80)
const RIPPLE_COLOR := Color(0.82, 0.94, 0.93, 0.70)
const FISH_SHADOW := Color(0.10, 0.34, 0.43, 0.40)
const HOVER_TINT := Color(1.0, 0.96, 0.62, 0.16)
const STATUS_INK := Color(0.15, 0.20, 0.24)
const FIREFLY_COLOR := Color(0.98, 0.94, 0.56)
const RAIN_STREAK := Color(0.84, 0.92, 0.96, 0.42)
const RAIN_VEIL := Color(0.24, 0.34, 0.40, 0.14)
const MOON_ROWS := [
	"...####.",
	".####...",
	".###....",
	"###.....",
	"###.....",
	"###.....",
	"###.....",
	".###....",
	".####...",
	"...####.",
]

var status_label: Label
var fishing_active := false
var cast_hovered := false
var mouse_over_pond := false
var tree_stage := 0
var growth_points := 0
var water_frame := 0.0
var reward_flash := 0.0
var rested := false
var weather := "clear"            # "clear" / "rain"
var bite_hint := false            # 倒计时临近结束的咬钩前兆
var catch_anim_t := 0.0           # 鱼跃出水庆祝动画剩余时间
var catch_anim_dur := 1.45
var catch_fish_color := Color(0.92, 0.58, 0.26)
var catch_rarity := "common"
var anim_timer: Timer
var _shade := Color(0, 0, 0, 0)   # 本帧的夜色遮罩，_draw 里取自 DayCycle
var _status_ink := STATUS_INK
var _in_break := false
var rod_id := "bamboo"
var bait_id := ""
var rod_color := Color(0.66, 0.51, 0.33)
var bobber_color := Color(0.85, 0.36, 0.26)
var rod_glow := false

# 彩蛋交互：点击显示器随机小动画 / 点击小树惊醒小松鼠
const SCREEN_EGGS := ["bsod", "code", "chat", "dvd", "fish"]
const SCREEN_EGG_DURATION := 3.0
const SQUIRREL_DURATION := 3.2

var mouse_over_monitor := false
var mouse_over_tree := false
var screen_egg := ""
var screen_egg_left := 0.0
var _last_screen_egg := ""
var squirrel_left := 0.0
var _egg_rng := RandomNumberGenerator.new()

func set_rod_style(r_color: Color, b_color: Color, glow: bool, r_id := "bamboo", b_id := "") -> void:
	rod_color = r_color
	bobber_color = b_color
	rod_glow = glow
	rod_id = r_id
	bait_id = b_id
	queue_redraw()

func trigger_monitor_egg() -> void:
	# 动画播完后才允许触发下一次，避免高频连点打断
	if screen_egg_left > 0.0:
		return
	var pool: Array = []
	for e in SCREEN_EGGS:
		if e != _last_screen_egg:
			pool.append(e)
	screen_egg = String(pool[_egg_rng.randi_range(0, pool.size() - 1)])
	_last_screen_egg = screen_egg
	screen_egg_left = SCREEN_EGG_DURATION
	queue_redraw()

func trigger_squirrel_egg() -> void:
	if squirrel_left > 0.0:
		return
	squirrel_left = SQUIRREL_DURATION
	queue_redraw()

func _ready() -> void:
	_egg_rng.randomize()
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "点击池塘甩杆"
	mouse_exited.connect(func():
		cast_hovered = false
		mouse_over_pond = false
		mouse_over_monitor = false
		mouse_over_tree = false
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		queue_redraw()
	)
	_build_ui()
	anim_timer = Timer.new()
	anim_timer.wait_time = 0.12
	anim_timer.timeout.connect(_on_anim_tick)
	add_child(anim_timer)
	anim_timer.start()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout_labels()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and anim_timer:
		if is_visible_in_tree():
			anim_timer.start()
		else:
			anim_timer.stop()

func _can_cast() -> bool:
	return not fishing_active and not _in_break

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion_event := event as InputEventMouseMotion
		_update_pond_hover(motion_event.position)
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		_update_pond_hover(mouse_event.position)
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			if mouse_over_monitor:
				trigger_monitor_egg()
				accept_event()
			elif mouse_over_tree:
				trigger_squirrel_egg()
				accept_event()
			elif mouse_over_pond and _can_cast():
				reward_flash = 0.35
				cast_requested.emit()
				accept_event()
				queue_redraw()

func set_fishing_active(active: bool) -> void:
	set_activity_state("focusing" if active else "idle")

func set_activity_state(timer_state: String) -> void:
	fishing_active = timer_state == "focusing"
	_in_break = timer_state == "break"
	if not _can_cast():
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		tooltip_text = ""
	if timer_state == "focusing":
		rested = false
	if status_label:
		match timer_state:
			"focusing":
				status_label.text = "已甩杆，专注中"
			"break":
				status_label.text = "收竿休息中"
			"paused":
				status_label.text = "时间暂停中"
			_:
				status_label.text = "休息好了，点池塘再甩一杆" if rested else "点击池塘甩杆"
	queue_redraw()

# 休息结束（计时器随后回到待机）：待机时的提示换成「休息好了」，直到下一次甩杆
func mark_rested() -> void:
	rested = true

func update_tree_visual(stage: int, forest_count: int = 0) -> void:
	tree_stage = int(clamp(stage, 0, 3))
	self.growth_points = forest_count
	queue_redraw()

func set_weather(w: String) -> void:
	weather = "rain" if w == "rain" else "clear"
	queue_redraw()

func set_bite_hint(on: bool) -> void:
	if bite_hint == on:
		return
	bite_hint = on
	queue_redraw()

func play_focus_feedback() -> void:
	reward_flash = 1.0
	queue_redraw()

# 钓获瞬间：浮漂猛沉 + 水花迸发 + 鱼儿按真实颜色跃出水面（稀有鱼带金色星屑）
func play_catch_celebration(fish_color: Color, rarity := "common") -> void:
	bite_hint = false
	reward_flash = 1.0
	catch_fish_color = fish_color
	catch_rarity = rarity
	catch_anim_t = catch_anim_dur
	queue_redraw()

func _build_ui() -> void:
	status_label = Label.new()
	status_label.text = "点击池塘甩杆"
	status_label.position = Vector2(18, 16)
	status_label.add_theme_font_size_override("font_size", 14)
	status_label.add_theme_color_override("font_color", Color(0.15, 0.20, 0.24))
	add_child(status_label)

	_layout_labels()

func _layout_labels() -> void:
	if status_label:
		status_label.position = Vector2(18, 16)

func _on_anim_tick() -> void:
	water_frame = fmod(water_frame + 1.0, LOOP)
	if reward_flash > 0.0:
		reward_flash = max(reward_flash - 0.1, 0.0)
	if catch_anim_t > 0.0:
		catch_anim_t = maxf(catch_anim_t - anim_timer.wait_time, 0.0)
	if screen_egg_left > 0.0:
		screen_egg_left = maxf(screen_egg_left - anim_timer.wait_time, 0.0)
		if screen_egg_left <= 0.0:
			screen_egg = ""
	if squirrel_left > 0.0:
		squirrel_left = maxf(squirrel_left - anim_timer.wait_time, 0.0)
	# 夜里状态文字换成浅色，不然压在夜空上看不清
	if status_label:
		var ink := DayCycle.ink_for(DayCycle.night, STATUS_INK)
		if not ink.is_equal_approx(_status_ink):
			_status_ink = ink
			status_label.add_theme_color_override("font_color", ink)
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var night := DayCycle.night
	draw_rect(Rect2(Vector2.ZERO, size), DayCycle.sky)
	if night > 0.05:
		_draw_night_sky(w, h, night)
	draw_rect(Rect2(Vector2(0, h * 0.56), Vector2(w, h * 0.44)), Color(0.42, 0.66, 0.43))
	draw_rect(Rect2(Vector2(0, h * 0.68), Vector2(w, h * 0.32)), Color(0.35, 0.58, 0.37))
	draw_rect(Rect2(Vector2(0, h * 0.80), Vector2(w, h * 0.20)), Color(0.30, 0.51, 0.34))
	_draw_clouds(w)
	_draw_pond(w, h)
	_draw_desk(w, h)
	_draw_tree(w, h)
	_draw_grass(w, h)
	# 昼夜：整体压一层天色，再把夜里的光源（工位上亮着的显示器）画在遮罩之上。
	# 钓鱼人最后画，自己叠上同一层夜色（_lit）：窄屏（手机 400 宽）时人站在显示器前面，
	# 先画人再画亮光，亮着的屏幕就会盖住人。
	_shade = DayCycle.overlay
	if _shade.a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), _shade)
	if night > 0.05 or screen_egg_left > 0.0:
		_draw_monitor_screen(w, h, night)
	_draw_fisher(w, h)
	if catch_anim_t > 0.0:
		_draw_catch_celebration(w, h)
	if night > 0.05:
		_draw_fireflies(w, h, night)
	if weather == "rain":
		_draw_rain(w, h)

# 画在夜色遮罩之后的东西，颜色自己叠上同一层遮罩，看起来和被遮罩压过一样
# （只把颜色往遮罩色拉、保留自身透明度：半透明的鱼线照样半透明）
func _lit(c: Color) -> Color:
	if _shade.a <= 0.0:
		return c
	return c.lerp(Color(_shade.r, _shade.g, _shade.b, c.a), _shade.a)

# 星星和月亮：画在天空里，随后被夜色遮罩压暗一点，像隔着一层夜气
func _draw_night_sky(w: float, h: float, night: float) -> void:
	if w <= 1.0 or h <= 1.0:
		return
	var phase := water_frame / LOOP * TAU
	for i in range(16):
		var sx := fmod(i * 97.0 + 23.0, w)
		var sy := 8.0 + fmod(i * 37.0, h * 0.30)
		var twinkle := 0.55 + 0.45 * sin(phase * 3.0 + i * 1.7)
		_pixel_rect(Vector2(sx, sy), Vector2(2, 2), Color(1.0, 0.97, 0.85, night * twinkle))
	# 弯月：放在池塘上方偏右的空天里（右上角会被树冠挡住）。逐格画一弯「C」形，每格 2 px；
	# 不能用「满月盖掉一角」的偷懒画法——实际尺寸下会变成一个 L 字
	var moon := Vector2(w * 0.62, 8.0)
	var moon_color := Color(0.98, 0.94, 0.78, night)
	for row in range(MOON_ROWS.size()):
		var line: String = MOON_ROWS[row]
		for col in range(line.length()):
			if line[col] == "#":
				_pixel_rect(moon + Vector2(col * 2, row * 2), Vector2(2, 2), moon_color)

# 显示器亮屏层（画在夜色遮罩之上、钓鱼人之下）：夜里发微光，点击播放随机打工小动画
func _draw_monitor_screen(w: float, h: float, night: float) -> void:
	var screen := _get_monitor_screen_rect(w, h)
	var glow_a := maxf(night, 0.35 if screen_egg_left > 0.0 else 0.0)
	if glow_a > 0.05:
		var glow_col := Color(0.28, 0.56, 0.96) if screen_egg == "bsod" else Color(0.55, 0.80, 0.95)
		draw_rect(screen.grow(6.0), Color(glow_col, 0.10 * glow_a))
		draw_rect(screen.grow(3.0), Color(glow_col, 0.16 * glow_a))
	if screen_egg_left <= 0.0:
		draw_rect(screen, Color(0.62, 0.86, 0.96, night * 0.85))
		# 待机夜屏：淡淡的两行编辑器亮条
		_pixel_rect(screen.position + Vector2(4, 5), Vector2(18, 2), Color(0.90, 0.96, 1.0, night * 0.7))
		_pixel_rect(screen.position + Vector2(4, 10), Vector2(26, 2), Color(0.84, 0.94, 0.98, night * 0.6))
		return
	var elapsed := SCREEN_EGG_DURATION - screen_egg_left
	var p := screen.position
	var sw := screen.size.x
	var sh := screen.size.y
	match screen_egg:
		"bsod":
			# 经典蓝屏 + :( + 进度条
			draw_rect(screen, Color(0.11, 0.42, 0.82))
			_pixel_rect(p + Vector2(5, 4), Vector2(2, 2), Color.WHITE)
			_pixel_rect(p + Vector2(5, 8), Vector2(2, 2), Color.WHITE)
			_pixel_rect(p + Vector2(10, 4), Vector2(2, 6), Color.WHITE)
			_pixel_rect(p + Vector2(12, 3), Vector2(2, 2), Color.WHITE)
			_pixel_rect(p + Vector2(12, 9), Vector2(2, 2), Color.WHITE)
			_pixel_rect(p + Vector2(18, 5), Vector2(22, 2), Color(0.86, 0.92, 1.0))
			_pixel_rect(p + Vector2(18, 9), Vector2(15, 2), Color(0.86, 0.92, 1.0))
			var prog := clampf(elapsed / (SCREEN_EGG_DURATION * 0.85), 0.0, 1.0)
			_pixel_rect(p + Vector2(5, sh - 5), Vector2(sw - 10, 2), Color(0.06, 0.24, 0.52))
			_pixel_rect(p + Vector2(5, sh - 5), Vector2((sw - 10) * prog, 2), Color.WHITE)
		"code":
			# 终端代码瀑布 + 闪烁光标
			draw_rect(screen, Color(0.09, 0.13, 0.15))
			var step := int(elapsed / 0.18)
			var cols := [Color(0.36, 0.86, 0.54), Color(0.45, 0.82, 0.92), Color(0.95, 0.76, 0.36)]
			for row in range(5):
				var idx := (step + row) % 7
				var line_w := 10.0 + float((idx * 11 + row * 7) % 26)
				_pixel_rect(p + Vector2(4, 3 + row * 3.5), Vector2(line_w, 2), cols[(idx + row) % cols.size()])
			if (step % 2) == 0:
				_pixel_rect(p + Vector2(4 + 14, 17), Vector2(3, 2), Color(0.92, 0.98, 0.94))
		"chat":
			# 钉钉/飞书「在吗」消息连弹
			draw_rect(screen, Color(0.92, 0.94, 0.95))
			for i in range(3):
				var appear := i * 0.45
				if elapsed < appear:
					continue
				var bounce := maxf(0.0, 1.0 - (elapsed - appear) * 5.0) * 2.0
				var by := 2.5 + i * 6.0 - bounce
				_pixel_rect(p + Vector2(4, by), Vector2(sw - 10, 4.5), Color(1.0, 1.0, 1.0))
				_pixel_rect(p + Vector2(6, by + 1.5), Vector2(18 + i * 5, 1.5), Color(0.28, 0.36, 0.40))
				_pixel_rect(p + Vector2(sw - 9, by + 1), Vector2(2.5, 2.5), Color(0.90, 0.30, 0.24))
		"dvd":
			# 摸鱼弹跳小屏保
			draw_rect(screen, Color(0.10, 0.14, 0.24))
			var bw := 10.0
			var bh := 6.0
			var tx := elapsed * 26.0
			var ty := elapsed * 18.0
			var max_x := sw - bw - 2.0
			var max_y := sh - bh - 2.0
			var bx := absf(fmod(tx, max_x * 2.0) - max_x)
			var by := absf(fmod(ty, max_y * 2.0) - max_y)
			var hits := int(tx / maxf(max_x, 1.0)) + int(ty / maxf(max_y, 1.0))
			var pal := [Color(0.96, 0.48, 0.36), Color(0.42, 0.84, 0.96), Color(0.96, 0.82, 0.32), Color(0.52, 0.90, 0.56)]
			_pixel_rect(p + Vector2(1 + bx, 1 + by), Vector2(bw, bh), pal[hits % pal.size()])
		"fish":
			# 屏幕里游过一条摸鱼小鱼
			draw_rect(screen, Color(0.18, 0.46, 0.62))
			var fx := -8.0 + (elapsed / SCREEN_EGG_DURATION) * (sw + 16.0)
			var fy := sh * 0.48 + sin(elapsed * 6.0) * 2.5
			if fx > 0.0 and fx < sw - 8.0:
				_pixel_rect(p + Vector2(fx, fy), Vector2(7, 4), Color(0.98, 0.64, 0.26))
				_pixel_rect(p + Vector2(fx - 3, fy + 1), Vector2(3, 2), Color(0.90, 0.44, 0.18))
				_pixel_rect(p + Vector2(fx + 5, fy + 1), Vector2(1.5, 1.5), Color(0.10, 0.12, 0.14))
			for b in range(3):
				var bx := p.x + clampf(fx + 4.0 - b * 5.0, 2.0, sw - 4.0)
				var by := p.y + clampf(fy - 3.0 - fmod(elapsed * 8.0 + b * 3.0, 8.0), 2.0, sh - 3.0)
				_pixel_rect(Vector2(bx, by), Vector2(2, 2), Color(0.84, 0.96, 1.0, 0.8))

func _draw_clouds(w: float) -> void:
	# 云层向右匀速漂移，按 span 取模并画两份（相隔一个 span），
	# 当一朵从右侧滑出时左侧无缝接上，循环不跳变。
	var span := w + 140.0
	var shift := fmod(water_frame / LOOP * span, span)
	var clouds := [
		[Vector2(70.0, 36.0), Vector2(46.0, 10.0)],
		[Vector2(150.0, 26.0), Vector2(34.0, 12.0)],
		[Vector2(360.0, 44.0), Vector2(58.0, 10.0)],
		[Vector2(520.0, 30.0), Vector2(40.0, 10.0)],
	]
	for c in clouds:
		var pos: Vector2 = c[0]
		var csize: Vector2 = c[1]
		var x := fmod(pos.x + shift, span)
		_pixel_rect(Vector2(x, pos.y), csize, CLOUD_COLOR)
		_pixel_rect(Vector2(x - span, pos.y), csize, CLOUD_COLOR)

# 逐行像素阶梯画自然有机椭圆（带轻微波浪起伏），彻底告别硬直边长方形鱼缸感
func _draw_organic_oval(center: Vector2, rx: float, ry: float, color: Color, step_y := 2.0, wobble := 0.0) -> void:
	if rx <= 1.0 or ry <= 1.0:
		return
	var y := -ry
	while y <= ry:
		var ny := y / ry
		var span := sqrt(maxf(0.0, 1.0 - ny * ny))
		var left_wob := sin(ny * 4.2 + 0.6) * wobble
		var right_wob := cos(ny * 3.7 - 0.4) * wobble
		var x0 := center.x - rx * span + left_wob
		var x1 := center.x + rx * span + right_wob
		if x1 > x0 + 1.0:
			_pixel_rect(Vector2(x0, center.y + y), Vector2(x1 - x0, step_y + 0.5), color)
		y += step_y

func _draw_pond(w: float, h: float) -> void:
	var pond := _get_pond_rect()
	var center := pond.get_center()
	var rx := pond.size.x * 0.5
	var ry := pond.size.y * 0.5
	var phase := water_frame / LOOP * TAU

	# 1. 湿润泥土与浅草外岸（凹入草地的自然边缘）
	_draw_organic_oval(center + Vector2(0, 1), rx + 5.0, ry + 4.0, Color(0.28, 0.44, 0.30), 2.0, 3.0)
	_draw_organic_oval(center, rx + 2.0, ry + 1.5, Color(0.45, 0.38, 0.28), 2.0, 2.5)
	# 2. 水体深色上岸阴影（制造水面略低于草地的立体凹陷感）
	_draw_organic_oval(center, rx - 1.0, ry - 1.0, Color(0.15, 0.39, 0.48), 2.0, 2.0)
	# 3. 主池水（略微下移，露出一圈上岸阴影）+ 天光浅色水心
	var water_c := center + Vector2(0, 2.5)
	var wrx := maxf(rx - 3.5, 4.0)
	var wry := maxf(ry - 3.5, 4.0)
	_draw_organic_oval(water_c, wrx, wry, POND_BODY, 2.0, 1.8)
	var sky_tint := POND_SHEEN.lerp(DayCycle.sky, 0.18)
	_draw_organic_oval(water_c + Vector2(-wrx * 0.06, -wry * 0.12), wrx * 0.72, wry * 0.56, sky_tint, 2.0, 1.2)

	# 悬停可甩杆：温柔的椭圆日光微亮
	if cast_hovered and not fishing_active:
		_draw_organic_oval(water_c, wrx - 2.0, wry - 2.0, HOVER_TINT, 2.0, 1.2)

	# 4. 鱼影：在椭圆水体内悠闲往返游动，绝不越出岸线
	for i in range(3):
		var oy := (-0.28 + 0.30 * i) * wry
		var max_x := wrx * sqrt(maxf(0.15, 1.0 - (oy / wry) * (oy / wry))) * 0.62
		var fx := water_c.x + sin(phase + i * 2.1) * max_x
		var fy := water_c.y + oy
		_pixel_rect(Vector2(fx - 6.0, fy), Vector2(12, 4), FISH_SHADOW)
		var dir := 1.0 if cos(phase + i * 2.1) >= 0.0 else -1.0
		_pixel_rect(Vector2(fx - dir * 8.0, fy + 1.0), Vector2(3, 2), FISH_SHADOW)

	# 5. 水面轻波纹
	for i in range(4):
		var ry_off := (-0.35 + 0.24 * i) * wry
		var rx_off := (-0.42 + 0.28 * i) * wrx + sin(phase * 2.0 + i * 1.4) * 3.5
		_pixel_rect(Vector2(water_c.x + rx_off, water_c.y + ry_off), Vector2(18, 2.5), RIPPLE_COLOR)

	# 6. 专注甩杆时，在浮漂落点周围荡出扩散水波圈
	if fishing_active:
		var bp := _get_bobber_pos(w, h)
		var r_prog := fmod(water_frame * 0.08, 1.0)
		var r_w := 6.0 + r_prog * 18.0
		var r_a := (1.0 - r_prog) * 0.65
		_pixel_rect(Vector2(bp.x - r_w, bp.y + 1.0), Vector2(r_w * 2.0, 1.5), Color(0.88, 0.96, 0.96, r_a))
		_pixel_rect(Vector2(bp.x - r_w * 0.65, bp.y - 2.0), Vector2(r_w * 1.3, 1.5), Color(0.88, 0.96, 0.96, r_a * 0.7))

	# 7. 漂浮荷叶与一朵粉白小荷花（随水微微起伏）
	var bob1 := sin(phase * 2.0) * 1.0
	var bob2 := sin(phase * 2.0 + 1.8) * 1.0
	_draw_lily_pad(water_c + Vector2(wrx * 0.42, -wry * 0.22 + bob1), 11.0, true)
	_draw_lily_pad(water_c + Vector2(wrx * 0.24, wry * 0.34 + bob2), 8.0, false)
	_draw_lily_pad(water_c + Vector2(-wrx * 0.48, wry * 0.22 - bob1), 9.0, false)

	# 8. 岸边鹅卵石与两簇轻摆的芦苇/香蒲
	_draw_pebble(center + Vector2(-rx * 0.78, ry * 0.56), Vector2(10, 5), Color(0.58, 0.60, 0.56))
	_draw_pebble(center + Vector2(-rx * 0.64, ry * 0.72), Vector2(7, 4), Color(0.68, 0.66, 0.60))
	_draw_pebble(center + Vector2(rx * 0.74, -ry * 0.64), Vector2(9, 4), Color(0.56, 0.58, 0.55))
	_draw_pebble(center + Vector2(rx * 0.62, ry * 0.70), Vector2(11, 5), Color(0.62, 0.60, 0.54))
	_draw_reeds(center + Vector2(rx * 0.88, -ry * 0.15), phase, 1.0)
	_draw_reeds(center + Vector2(-rx * 0.84, -ry * 0.42), phase + 1.4, -1.0)

	# 钓获闪光
	if reward_flash > 0.0:
		var flash_color := Color(1.0, 0.95, 0.46, reward_flash)
		_pixel_rect(water_c + Vector2(-15, -3), Vector2(30, 6), flash_color)
		_pixel_rect(water_c + Vector2(-3, -13), Vector2(6, 26), flash_color)

	# 细雨水面涟漪：随机 6 处轻柔小圆环在池塘表面错峰扩散
	if weather == "rain":
		for i in range(6):
			var rp := fmod(water_frame / 18.0 + i * 0.17, 1.0)
			var rx_n := sin(i * 19.3 + floor(water_frame / 18.0 + i * 0.17) * 7.1) * 0.62
			var ry_n := cos(i * 27.7 + floor(water_frame / 18.0 + i * 0.17) * 5.3) * 0.56
			var rpos := water_c + Vector2(rx_n * wrx, ry_n * wry)
			var rw := 3.0 + rp * 11.0
			var ra := (1.0 - rp) * 0.55
			_pixel_rect(Vector2(rpos.x - rw, rpos.y), Vector2(rw * 2.0, 1.5), Color(0.86, 0.95, 0.98, ra))
			_pixel_rect(Vector2(rpos.x - rw * 0.6, rpos.y - 2.0), Vector2(rw * 1.2, 1.0), Color(0.86, 0.95, 0.98, ra * 0.7))

func _draw_lily_pad(pos: Vector2, radius: float, with_flower: bool) -> void:
	var pad_dark := Color(0.18, 0.48, 0.27)
	var pad_top := Color(0.30, 0.66, 0.36)
	_pixel_rect(pos + Vector2(-radius, -radius * 0.35 + 1.5), Vector2(radius * 2.0, radius * 0.85), pad_dark)
	_pixel_rect(pos + Vector2(-radius + 1.0, -radius * 0.45), Vector2(radius * 2.0 - 2.0, radius * 0.80), pad_top)
	# 荷叶小缺口
	_pixel_rect(pos + Vector2(radius * 0.35, -radius * 0.45), Vector2(3.0, 3.0), POND_BODY)
	if with_flower:
		_pixel_rect(pos + Vector2(-4, -6), Vector2(8, 4), Color(0.96, 0.68, 0.74))
		_pixel_rect(pos + Vector2(-2.5, -8), Vector2(5, 3), Color(0.99, 0.84, 0.88))
		_pixel_rect(pos + Vector2(-1, -5.5), Vector2(2, 2), Color(0.98, 0.86, 0.34))

func _draw_pebble(pos: Vector2, sz: Vector2, col: Color) -> void:
	_pixel_rect(pos + Vector2(0, 1), sz, col.darkened(0.22))
	_pixel_rect(pos + Vector2(1, 0), Vector2(sz.x - 2, sz.y - 1), col)
	_pixel_rect(pos + Vector2(2, 0.5), Vector2(maxf(sz.x * 0.35, 2.0), 1.5), col.lightened(0.18))

func _draw_reeds(base: Vector2, phase: float, lean: float) -> void:
	var sway := sin(phase * 1.5) * 1.8
	var stalks := [[-4.0, 18.0, true], [0.0, 22.0, true], [4.0, 15.0, false]]
	for st in stalks:
		var ox: float = st[0]
		var sh: float = st[1]
		var top := base + Vector2(ox + sway + lean * 2.0, -sh)
		draw_line(base + Vector2(ox, 0), top, Color(0.26, 0.50, 0.28), 2.0)
		if bool(st[2]):
			# 棕色小香蒲穗
			_pixel_rect(top + Vector2(-1.5, 1.0), Vector2(3.5, 6.0), Color(0.48, 0.28, 0.16))

func _get_bobber_pos(w: float, h: float) -> Vector2:
	var pond := _get_pond_rect()
	var c := pond.get_center()
	var bob := sin(water_frame / LOOP * TAU * 4.0) * 2.5
	if bite_hint and fishing_active:
		# 咬钩前兆：轻点水面抖动 + 微微下沉
		bob = 2.0 + sin(water_frame * 2.6) * 3.8
	return Vector2(c.x - pond.size.x * 0.14, c.y - pond.size.y * 0.06 + bob)

func _draw_desk(w: float, h: float) -> void:
	var base := Vector2(w * 0.12, h * 0.60)
	# 工位木桌 + 桌腿
	_pixel_rect(base, Vector2(108, 12), Color(0.52, 0.35, 0.23))
	_pixel_rect(base + Vector2(0, 10), Vector2(108, 3), Color(0.38, 0.25, 0.17))
	_pixel_rect(base + Vector2(8, 13), Vector2(8, 42), Color(0.30, 0.21, 0.16))
	_pixel_rect(base + Vector2(92, 13), Vector2(8, 42), Color(0.30, 0.21, 0.16))
	# 宽屏液晶显示器：支架底座 + 支架颈 + 纤薄外框 + 屏幕面板 + 电源小灯
	var frame := _get_monitor_frame_rect(w, h)
	var screen := _get_monitor_screen_rect(w, h)
	var cx := frame.position.x + frame.size.x * 0.5
	_pixel_rect(Vector2(cx - 11, base.y - 3), Vector2(22, 3), Color(0.32, 0.36, 0.38))
	_pixel_rect(Vector2(cx - 3, base.y - 9), Vector2(6, 7), Color(0.24, 0.28, 0.30))
	_pixel_rect(frame.position, frame.size, Color(0.18, 0.22, 0.25))
	_pixel_rect(frame.position + Vector2(1, frame.size.y - 3), Vector2(frame.size.x - 2, 2), Color(0.26, 0.30, 0.33))
	_pixel_rect(screen.position, screen.size, Color(0.20, 0.30, 0.36))
	# 白天屏幕上的淡淡反光斜纹 + 待机界面条
	_pixel_rect(screen.position + Vector2(4, 4), Vector2(16, 2), Color(0.34, 0.48, 0.54, 0.65))
	_pixel_rect(screen.position + Vector2(4, 9), Vector2(26, 2), Color(0.30, 0.42, 0.48, 0.55))
	_pixel_rect(screen.position + Vector2(4, 14), Vector2(12, 2), Color(0.30, 0.42, 0.48, 0.45))
	if mouse_over_monitor:
		draw_rect(screen, Color(1.0, 0.98, 0.82, 0.14))
	# 电源指示灯（绿色常亮，蓝屏时变橙）
	var led := Color(0.95, 0.52, 0.26) if screen_egg == "bsod" else Color(0.38, 0.86, 0.52)
	_pixel_rect(Vector2(frame.end.x - 5, frame.end.y - 2.5), Vector2(2, 2), led)
	# 桌面机械键盘 + 鼠标 + 咖啡杯
	_pixel_rect(base + Vector2(26, -3), Vector2(34, 3), Color(0.26, 0.30, 0.33))
	_pixel_rect(base + Vector2(28, -4), Vector2(30, 1.5), Color(0.84, 0.86, 0.84))
	_pixel_rect(base + Vector2(64, -3), Vector2(6, 3), Color(0.32, 0.36, 0.38))
	_pixel_rect(base + Vector2(6, -8), Vector2(8, 8), Color(0.92, 0.88, 0.80))
	_pixel_rect(base + Vector2(14, -6), Vector2(2, 4), Color(0.82, 0.78, 0.70))
	_pixel_rect(base + Vector2(7, -7), Vector2(6, 2), Color(0.46, 0.30, 0.20))

func _draw_fisher(w: float, h: float) -> void:
	var p := Vector2(w * 0.24, h * 0.56)
	_pixel_rect(p + Vector2(0, -30), Vector2(18, 18), _lit(Color(0.98, 0.76, 0.54)))
	_pixel_rect(p + Vector2(-5, -36), Vector2(28, 8), _lit(Color(0.20, 0.28, 0.30)))
	_pixel_rect(p + Vector2(-4, -12), Vector2(28, 30), _lit(Color(0.84, 0.36, 0.27)))
	_pixel_rect(p + Vector2(0, 18), Vector2(8, 20), _lit(Color(0.16, 0.25, 0.31)))
	_pixel_rect(p + Vector2(18, 18), Vector2(8, 20), _lit(Color(0.16, 0.25, 0.31)))
	var grip := p + Vector2(24, -12)
	if fishing_active:
		var bobber_pos := _get_bobber_pos(w, h)
		var rod_end := Vector2(bobber_pos.x, minf(bobber_pos.y - 34.0, h * 0.46))
		_draw_rod_body(grip, rod_end)
		draw_line(rod_end, bobber_pos, _lit(Color(0.12, 0.18, 0.19, 0.55)), 1.0)
		# 水下垂挂的鱼饵微影（浮漂下方）
		if bait_id != "":
			draw_line(bobber_pos + Vector2(0, 3), bobber_pos + Vector2(0, 11), _lit(Color(0.12, 0.18, 0.19, 0.35)), 1.0)
			_draw_equipped_bait(bobber_pos + Vector2(0, 11), true)
		if rod_glow:
			draw_rect(Rect2((bobber_pos - Vector2(6, 5)).round(), Vector2(12, 10)), Color(bobber_color, 0.28))
		_pixel_rect(bobber_pos - Vector2(3, 2), Vector2(6, 3), bobber_color if rod_glow else _lit(bobber_color))
		_pixel_rect(bobber_pos + Vector2(-3, 1), Vector2(6, 2), _lit(Color(0.96, 0.96, 0.94)))
	else:
		var rod_end := p + Vector2(78, -32)
		_draw_rod_body(grip, rod_end)
		# 待机时如果挂了鱼饵，从竿尖垂下一小段鱼线和清晰的鱼饵小挂件，一眼可见
		if bait_id != "":
			var sway := sin(water_frame / LOOP * TAU * 3.0) * 1.5
			var hook := rod_end + Vector2(sway, 16)
			draw_line(rod_end, hook, _lit(Color(0.12, 0.18, 0.19, 0.50)), 1.0)
			_draw_equipped_bait(hook, false)

func _draw_rod_body(grip: Vector2, tip: Vector2) -> void:
	draw_line(grip, tip, _lit(rod_color), 3.0)
	match rod_id:
		"bamboo":
			# 竹节纹
			for frac in [0.30, 0.58, 0.82]:
				var pt := grip.lerp(tip, frac)
				_pixel_rect(pt - Vector2(1.5, 1.5), Vector2(3, 3), _lit(Color(0.42, 0.30, 0.16)))
		"blue_light":
			# 银蓝金属导环
			for frac in [0.40, 0.72]:
				var pt := grip.lerp(tip, frac)
				_pixel_rect(pt - Vector2(1, 1), Vector2(2.5, 2.5), _lit(Color(0.86, 0.94, 0.98)))
		"deep_work":
			# 机械轴荧光绿握把环
			var ring := grip.lerp(tip, 0.18)
			_pixel_rect(ring - Vector2(2, 2), Vector2(4, 4), Color(0.39, 0.83, 0.44))
		"night_shift":
			# 竿尖微光小灯
			draw_rect(Rect2((tip - Vector2(3, 3)).round(), Vector2(6, 6)), Color(0.61, 0.95, 1.0, 0.32))
			_pixel_rect(tip - Vector2(1.5, 1.5), Vector2(3, 3), Color(0.76, 0.98, 1.0))
		"salvage":
			# 握把处黄铜大卷线轮
			var reel := grip.lerp(tip, 0.16) + Vector2(0, 3)
			_pixel_rect(reel - Vector2(3, 3), Vector2(6, 6), _lit(Color(0.86, 0.68, 0.28)))
			_pixel_rect(reel - Vector2(1, 1), Vector2(2, 2), _lit(Color(0.48, 0.34, 0.14)))

func _draw_equipped_bait(pos: Vector2, underwater: bool) -> void:
	var a := 0.78 if underwater else 1.0
	match bait_id:
		"paid_worm":
			var wig := sin(water_frame * 0.9) * 1.2
			_pixel_rect(pos + Vector2(-3, 0), Vector2(4, 2), _lit(Color(0.86, 0.34, 0.28, a)))
			_pixel_rect(pos + Vector2(0, 1.5 + wig * 0.5), Vector2(4, 2), _lit(Color(0.92, 0.44, 0.36, a)))
		"report_shrimp":
			_pixel_rect(pos + Vector2(-3, 0), Vector2(5, 3), _lit(Color(0.95, 0.58, 0.36, a)))
			_pixel_rect(pos + Vector2(1, 2), Vector2(3, 2), _lit(Color(0.90, 0.46, 0.26, a)))
		"midnight_krill":
			draw_rect(Rect2((pos - Vector2(4, 2)).round(), Vector2(10, 7)), Color(0.46, 0.88, 1.0, 0.28))
			_pixel_rect(pos + Vector2(-2.5, 0), Vector2(6, 2.5), Color(0.64, 0.94, 1.0, a))
		"paperclip_magnet":
			_pixel_rect(pos + Vector2(-3, 0), Vector2(2, 5), _lit(Color(0.84, 0.26, 0.24, a)))
			_pixel_rect(pos + Vector2(1, 0), Vector2(2, 5), _lit(Color(0.84, 0.26, 0.24, a)))
			_pixel_rect(pos + Vector2(-3, 3.5), Vector2(6, 2), _lit(Color(0.84, 0.26, 0.24, a)))
			_pixel_rect(pos + Vector2(-3, 0), Vector2(2, 1.5), _lit(Color(0.90, 0.92, 0.94, a)))
			_pixel_rect(pos + Vector2(1, 0), Vector2(2, 1.5), _lit(Color(0.90, 0.92, 0.94, a)))
		"iced_americano":
			_pixel_rect(pos + Vector2(-2.5, 0), Vector2(5, 4), _lit(Color(0.36, 0.22, 0.14, a)))
			_pixel_rect(pos + Vector2(-1, 1), Vector2(2, 1), _lit(Color(0.68, 0.50, 0.34, a)))

func _draw_tree(w: float, h: float) -> void:
	var base := Vector2(w * 0.82, h * 0.66)
	var sq_elapsed := SQUIRREL_DURATION - squirrel_left if squirrel_left > 0.0 else -1.0
	# 被点击惊醒前 0.40 秒：树冠轻晃（幅度克制在 1.2px，不出重影）
	var shake_x := 0.0
	if sq_elapsed >= 0.0 and sq_elapsed < 0.40:
		shake_x = sin(sq_elapsed * 42.0) * 1.2
	if tree_stage == 0:
		if sq_elapsed >= 0.0:
			# 幼苗阶段：松鼠在土丘正上方探头，底部严格裁在土丘顶线（base.y + 8）以上，绝不漏底
			_draw_squirrel(base + Vector2(10, 8), sq_elapsed, base.y + 8.0)
		_pixel_rect(base + Vector2(0, 8), Vector2(24, 8), Color(0.40, 0.24, 0.14))
		_pixel_rect(base + Vector2(8 + shake_x, 0), Vector2(8, 8), Color(0.43, 0.64, 0.28))
		return
	var trunk_h := 28 + tree_stage * 12
	_pixel_rect(base + Vector2(6, -trunk_h), Vector2(14, trunk_h + 14), Color(0.44, 0.28, 0.16))
	var crown := 26 + tree_stage * 12
	var crown_pos := base + Vector2(13 - crown * 0.5 + shake_x, -trunk_h - crown * 0.70)
	_pixel_rect(crown_pos + Vector2(8, 0), Vector2(crown, crown * 0.55), Color(0.25, 0.55, 0.30))
	if sq_elapsed >= 0.0:
		# 小松鼠从树冠顶部探出，底部严格裁在树冠上缘内，不会从树下漏出或压到池塘
		var clip_y := crown_pos.y + crown * 0.22
		_draw_squirrel(Vector2(crown_pos.x + crown * 0.52, clip_y), sq_elapsed, clip_y)
	_pixel_rect(crown_pos, Vector2(crown * 0.72, crown * 0.52), Color(0.34, 0.68, 0.36))
	_pixel_rect(crown_pos + Vector2(crown * 0.42, crown * 0.35), Vector2(crown * 0.70, crown * 0.46), Color(0.20, 0.47, 0.28))
	# 飘落 2 片小绿叶：限定在树干附近（绝不飘向左侧池塘）
	if sq_elapsed >= 0.0 and sq_elapsed < 0.9:
		for i in range(2):
			var lt := sq_elapsed - i * 0.14
			if lt > 0.0:
				var lx := base.x + 6.0 + i * 12.0 + sin(lt * 7.0 + i) * 2.5
				var ly := crown_pos.y + crown * 0.50 + lt * 18.0
				_pixel_rect(Vector2(lx, ly), Vector2(3, 2), Color(0.42, 0.74, 0.36, clampf(1.0 - lt / 0.75, 0.0, 1.0)))

# 惊醒的小松鼠：0~0.4s 冒「!」，0.4~0.9s 探头，0.9~2.55s 左右观望晃尾巴，2.55~3.2s 缩回树里
# clip_bottom：低于此 y 坐标的像素一律裁掉，保证松鼠完全藏在树冠/土丘里
func _draw_squirrel(anchor: Vector2, t: float, clip_bottom: float) -> void:
	if t < 0.42:
		var ex := anchor + Vector2(3, -15)
		_pixel_rect(ex, Vector2(3, 6), Color(0.96, 0.42, 0.28))
		_pixel_rect(ex + Vector2(0, 8), Vector2(3, 2.5), Color(0.96, 0.42, 0.28))
		return
	var peek := 1.0
	if t < 0.90:
		peek = clampf((t - 0.42) / 0.48, 0.0, 1.0)
	elif t > 2.55:
		peek = clampf(1.0 - (t - 2.55) / 0.65, 0.0, 1.0)
	if peek <= 0.02:
		return
	var pos := anchor + Vector2(0, (1.0 - peek) * 16.0)
	var fur := Color(0.76, 0.42, 0.22)
	var fur_dark := Color(0.58, 0.30, 0.14)
	var belly := Color(0.96, 0.88, 0.74)
	var tail_wag := sin(t * 9.0) * 1.5
	# 蓬松大尾巴
	_clipped_pixel_rect(pos + Vector2(8, -10 + tail_wag), Vector2(6, 9), fur_dark, clip_bottom)
	_clipped_pixel_rect(pos + Vector2(10, -13 + tail_wag), Vector2(5, 6), fur, clip_bottom)
	# 圆身子 + 浅色小肚皮
	_clipped_pixel_rect(pos + Vector2(0, -8), Vector2(10, 9), fur, clip_bottom)
	_clipped_pixel_rect(pos + Vector2(2, -5), Vector2(5, 5), belly, clip_bottom)
	# 脑袋 + 一对竖起的小耳朵
	var look := -1 if (t > 1.15 and t < 1.75) else (1 if (t > 1.85 and t < 2.35) else 0)
	var hx := pos.x + float(look)
	var hy := pos.y - 15.0
	_clipped_pixel_rect(Vector2(hx, hy), Vector2(9, 8), fur, clip_bottom)
	_clipped_pixel_rect(Vector2(hx + 1, hy - 3), Vector2(2.5, 3), fur_dark, clip_bottom)
	_clipped_pixel_rect(Vector2(hx + 6, hy - 3), Vector2(2.5, 3), fur_dark, clip_bottom)
	# 小眼睛（眨眼一下）+ 小鼻尖
	var blink := absf(t - 1.55) < 0.08 or absf(t - 2.15) < 0.08
	if not blink:
		_clipped_pixel_rect(Vector2(hx + 2 + look, hy + 2.5), Vector2(2, 2), Color(0.08, 0.08, 0.10), clip_bottom)
		_clipped_pixel_rect(Vector2(hx + 5.5 + look, hy + 2.5), Vector2(2, 2), Color(0.08, 0.08, 0.10), clip_bottom)
	else:
		_clipped_pixel_rect(Vector2(hx + 2 + look, hy + 3.5), Vector2(2, 1), Color(0.08, 0.08, 0.10), clip_bottom)
		_clipped_pixel_rect(Vector2(hx + 5.5 + look, hy + 3.5), Vector2(2, 1), Color(0.08, 0.08, 0.10), clip_bottom)
	_clipped_pixel_rect(Vector2(hx + 4 + look, hy + 5), Vector2(2, 1.5), Color(0.24, 0.14, 0.10), clip_bottom)

func _clipped_pixel_rect(pos: Vector2, rect_size: Vector2, color: Color, clip_bottom: float) -> void:
	if pos.y >= clip_bottom:
		return
	var h := minf(rect_size.y, clip_bottom - pos.y)
	if h > 0.5:
		_pixel_rect(pos, Vector2(rect_size.x, h), color)

func _draw_grass(w: float, h: float) -> void:
	if w <= 1.0 or h <= 1.0:
		return
	var pond := _get_pond_rect().grow(6.0)
	for i in range(18):
		var x := fmod(i * 43.0 + 19.0, w)
		var y := h * 0.76 + (i % 4) * 8
		if pond.has_point(Vector2(x + 6, y + 6)):
			continue
		_pixel_rect(Vector2(x, y), Vector2(6, 16), Color(0.24, 0.48, 0.28, 0.75))
		_pixel_rect(Vector2(x + 7, y + 5), Vector2(5, 11), Color(0.55, 0.68, 0.32, 0.75))

func _update_pond_hover(local_position: Vector2) -> void:
	var over_mon := _get_monitor_frame_rect(size.x, size.y).grow(4.0).has_point(local_position)
	var over_tree := not over_mon and _get_tree_click_rect().has_point(local_position)
	var over_pond := not over_mon and not over_tree and _get_pond_click_rect().has_point(local_position)
	var clickable_mon := over_mon and screen_egg_left <= 0.0
	var clickable_tree := over_tree and squirrel_left <= 0.0
	var clickable_pond := over_pond and _can_cast()
	var changed := clickable_mon != mouse_over_monitor or clickable_tree != mouse_over_tree or over_pond != mouse_over_pond
	mouse_over_monitor = clickable_mon
	mouse_over_tree = clickable_tree
	mouse_over_pond = over_pond
	cast_hovered = clickable_pond
	if clickable_mon:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = "点一下屏幕看看"
	elif clickable_tree:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = "点一下小树看看"
	elif clickable_pond:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = "点击池塘甩杆"
	else:
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		tooltip_text = ""
	if changed:
		queue_redraw()

func _get_monitor_frame_rect(w: float, h: float) -> Rect2:
	var base := Vector2(w * 0.12, h * 0.60)
	return Rect2((base + Vector2(18, -36)).round(), Vector2(52, 28))

func _get_monitor_screen_rect(w: float, h: float) -> Rect2:
	var frame := _get_monitor_frame_rect(w, h)
	return Rect2(frame.position + Vector2(2, 2), Vector2(frame.size.x - 4, frame.size.y - 6))

func _get_tree_click_rect() -> Rect2:
	var base := Vector2(size.x * 0.82, size.y * 0.66)
	if tree_stage == 0:
		return Rect2(base + Vector2(-8, -14), Vector2(40, 32))
	var trunk_h := 28 + tree_stage * 12
	var crown := 26 + tree_stage * 12
	var crown_pos := base + Vector2(13 - crown * 0.5, -trunk_h - crown * 0.70)
	return Rect2(crown_pos - Vector2(4, 6), Vector2(crown * 1.2 + 8, crown * 0.85 + trunk_h + 18))

func _get_pond_rect() -> Rect2:
	# 嵌在草地中的自然池塘（不再突到天空里像鱼缸）
	return Rect2(Vector2(size.x * 0.30, size.y * 0.58), Vector2(size.x * 0.44, size.y * 0.30))

func _get_pond_click_rect() -> Rect2:
	var pond := _get_pond_rect()
	return pond.grow(6.0)

func _pixel_rect(pos: Vector2, rect_size: Vector2, color: Color) -> void:
	draw_rect(Rect2(pos.round(), rect_size.round()), color)

# 夜晚萤火虫：池畔草地与小树周边飘起 7 颗呼吸闪烁的暖黄微光
func _draw_fireflies(w: float, h: float, night: float) -> void:
	if w <= 1.0 or h <= 1.0:
		return
	var t := water_frame * 0.12
	var anchors := [
		Vector2(0.10, 0.72), Vector2(0.28, 0.86), Vector2(0.56, 0.90),
		Vector2(0.76, 0.64), Vector2(0.84, 0.50), Vector2(0.90, 0.76), Vector2(0.68, 0.56),
	]
	for i in range(anchors.size()):
		var base := Vector2(w * anchors[i].x, h * anchors[i].y)
		var sp := 0.75 + float(i % 3) * 0.25
		var p := base + Vector2(sin(t * sp + i * 1.9) * 12.0, cos(t * sp * 1.2 + i * 2.3) * 7.0)
		var blink := clampf(0.45 + 0.60 * sin(t * (1.4 + sp) + i * 1.5), 0.0, 1.0)
		var glow := FIREFLY_COLOR
		glow.a = night * blink * 0.24
		_pixel_rect(p - Vector2(2, 2), Vector2(6, 6), glow)
		var core := FIREFLY_COLOR
		core.a = night * blink
		_pixel_rect(p, Vector2(2, 2), core)

# 细雨天气：柔和阴雨雾感 + 斜向细雨丝（克制半透明，不挡信息）
func _draw_rain(w: float, h: float) -> void:
	if w <= 1.0 or h <= 1.0:
		return
	draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), RAIN_VEIL)
	var count := clampi(int(w / 18.0), 18, 52)
	var t := water_frame * 0.12
	for i in range(count):
		var seed_x := fmod(i * 61.7 + 13.0, w + 40.0) - 20.0
		var speed := 155.0 + float(i % 4) * 32.0
		var y := fmod(t * speed + i * 47.3, h + 24.0) - 12.0
		var x := seed_x - y * 0.14
		var len_y := 8.0 + float(i % 3) * 3.0
		draw_line(Vector2(x, y), Vector2(x - 1.5, y + len_y), RAIN_STREAK, 1.0)

# 钓获瞬间微动效：像素水花迸发 + 钓获鱼儿抛物线跃出水面 + 稀有鱼金色星屑
func _draw_catch_celebration(w: float, h: float) -> void:
	var p := clampf(1.0 - catch_anim_t / catch_anim_dur, 0.0, 1.0)
	var origin := _get_bobber_pos(w, h)
	# 1. 水花粒子（前 0.55 阶段向外飞溅后落回）
	if p < 0.60:
		var sp := p / 0.60
		var splash_a := (1.0 - sp) * 0.88
		for i in range(8):
			var ang := -PI * 0.12 - (PI * 0.76) * (float(i) / 7.0)
			var dist := (14.0 + float(i % 3) * 8.0) * sp
			var px := origin.x + cos(ang) * dist
			var py := origin.y + sin(ang) * dist + sp * sp * 14.0
			_pixel_rect(Vector2(px, py), Vector2(2.5, 2.5), Color(0.88, 0.97, 1.0, splash_a))
	# 2. 像素小鱼沿抛物线跃出水面
	var jump_p := clampf(p / 0.88, 0.0, 1.0)
	var arc_y := -sin(jump_p * PI) * 44.0
	var arc_x := (jump_p - 0.5) * 28.0
	var fpos := origin + Vector2(arc_x, arc_y)
	var fa := 1.0 if p < 0.78 else clampf((1.0 - p) / 0.22, 0.0, 1.0)
	var fcol := Color(catch_fish_color.r, catch_fish_color.g, catch_fish_color.b, fa)
	var fin_col := fcol.darkened(0.18)
	_pixel_rect(fpos + Vector2(-5, -3), Vector2(10, 6), fcol)
	_pixel_rect(fpos + Vector2(-9, -2), Vector2(4, 4), fin_col)
	_pixel_rect(fpos + Vector2(3, -1), Vector2(2, 2), Color(0.10, 0.14, 0.18, fa))
	# 3. 少见 / 稀有 / 传说鱼附带金色闪耀星屑
	if catch_rarity != "common":
		var stars := 6 if catch_rarity == "legendary" else 4
		for i in range(stars):
			var sp_t := fmod(p * 1.4 + float(i) * 0.23, 1.0)
			var sa := sin(sp_t * PI) * fa
			var ox := cos(float(i) * 1.7 + p * 3.0) * (12.0 + float(i) * 3.0)
			var oy := sin(float(i) * 2.1 + p * 2.5) * 10.0 - 6.0
			var sc := Color(1.0, 0.90, 0.42, sa)
			_pixel_rect(fpos + Vector2(ox - 1, oy), Vector2(3, 1), sc)
			_pixel_rect(fpos + Vector2(ox, oy - 1), Vector2(1, 3), sc)
