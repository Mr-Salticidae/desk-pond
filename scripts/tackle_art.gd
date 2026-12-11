extends RefCounted
class_name TackleArt

# 钓具、鱼饵与收藏品的代码像素画（16×16 逻辑格，按容器尺寸等比缩放）。
# 支持 silhouette = true 画未收集剪影，和 TankArt / TankIcon 保持统一手感。

static var _ci: CanvasItem
static var _ox := 0.0
static var _oy := 0.0
static var _u := 1.0
static var _sil := false
const SIL := Color(0.24, 0.28, 0.29, 0.55)

static func draw_icon(ci: CanvasItem, kind: String, id: String, rect: Rect2, silhouette := false) -> void:
	_ci = ci
	_u = minf(rect.size.x, rect.size.y) / 16.0
	_ox = rect.position.x + (rect.size.x - _u * 16.0) * 0.5
	_oy = rect.position.y + (rect.size.y - _u * 16.0) * 0.5
	_sil = false
	if silhouette:
		_draw_mystery()
		return
	match kind:
		"rod": _draw_rod(id)
		"bait": _draw_bait(id)
		"collectible": _draw_collectible(id)
		"bag": _draw_bag()

static func _draw_mystery() -> void:
	# 未解锁 / 未收集：柔和浅底徽章 + 居中像素问号
	_r(2, 2, 12, 12, Color(0.24, 0.28, 0.29, 0.14))
	_r(3, 1, 10, 14, Color(0.24, 0.28, 0.29, 0.10))
	var q := Color(0.36, 0.42, 0.43, 0.78)
	_r(5, 3, 6, 1.8, q)
	_r(4.5, 4.5, 2, 1.8, q)
	_r(9.5, 4.5, 2, 2.5, q)
	_r(7.2, 6.8, 2.8, 1.8, q)
	_r(7.2, 8.2, 2, 1.8, q)
	_r(7.2, 11.2, 2, 2, q)

static func _draw_bag() -> void:
	# 像素风工位帆布小背包
	_r(6, 2, 4, 1.5, Color(0.56, 0.40, 0.26))
	_r(5, 3, 1.5, 2, Color(0.56, 0.40, 0.26))
	_r(9.5, 3, 1.5, 2, Color(0.56, 0.40, 0.26))
	_r(3, 4.5, 10, 9.5, Color(0.80, 0.58, 0.36))
	_r(3, 4.5, 10, 3.8, Color(0.68, 0.46, 0.26))
	_r(4.5, 9.5, 7, 3.5, Color(0.88, 0.70, 0.48))
	_r(7.2, 7.5, 1.6, 2.2, Color(0.95, 0.84, 0.50))

static func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	_ci.draw_rect(Rect2(_ox + x * _u, _oy + y * _u, w * _u, h * _u), SIL if _sil else c)

# ---- 钓竿 ----

static func _draw_rod(id: String) -> void:
	var body := Color(0.66, 0.51, 0.33)
	var bobber := Color(0.85, 0.36, 0.26)
	var accent := Color(0.32, 0.24, 0.16)
	match id:
		"blue_light":
			body = Color(0.35, 0.65, 0.79); bobber = Color(0.94, 0.71, 0.30); accent = Color(0.22, 0.38, 0.50)
		"deep_work":
			body = Color(0.24, 0.27, 0.32); bobber = Color(0.39, 0.83, 0.44); accent = Color(0.14, 0.16, 0.20)
		"night_shift":
			body = Color(0.31, 0.36, 0.58); bobber = Color(0.61, 0.95, 1.00); accent = Color(0.18, 0.22, 0.38)
		"salvage":
			body = Color(0.55, 0.35, 0.24); bobber = Color(0.91, 0.77, 0.41); accent = Color(0.82, 0.66, 0.28)
	# 斜杆 + 手柄
	for i in range(11):
		_r(2 + i, 13 - i, 1.8, 1.8, accent if i < 3 else body)
	# 卷线轮（古董打捞竿画更显眼的黄铜轮）
	_r(4, 11, 2.5, 2.5, accent)
	# 鱼线 + 浮漂
	_r(13, 3, 1, 7, Color(0.82, 0.88, 0.90, 0.8))
	_r(12, 10, 3, 2, bobber)
	_r(12, 12, 3, 1.5, Color(0.96, 0.96, 0.94))

# ---- 鱼饵 ----

static func _draw_bait(id: String) -> void:
	match id:
		"paid_worm":
			_r(3, 9, 4, 2, Color(0.82, 0.30, 0.26))
			_r(6, 7, 4, 2, Color(0.90, 0.40, 0.34))
			_r(9, 8, 4, 2, Color(0.76, 0.26, 0.22))
			_r(11, 6, 2, 2, Color(0.94, 0.52, 0.44))
		"report_shrimp":
			_r(4, 5, 7, 3, Color(0.94, 0.58, 0.36))
			_r(9, 7, 3, 4, Color(0.90, 0.48, 0.28))
			_r(6, 10, 4, 2, Color(0.96, 0.72, 0.54))
			_r(3, 6, 1.5, 1.5, Color(0.15, 0.15, 0.15))
		"midnight_krill":
			_r(3, 6, 10, 4, Color(0.32, 0.62, 0.86, 0.35))
			_r(4, 7, 7, 2.5, Color(0.56, 0.90, 1.00))
			_r(10, 8, 2.5, 2.5, Color(0.36, 0.74, 0.94))
			_r(3, 7, 1.5, 1.5, Color(0.98, 0.96, 0.70))
		"paperclip_magnet":
			_r(3, 3, 3, 8, Color(0.82, 0.26, 0.24))
			_r(10, 3, 3, 8, Color(0.82, 0.26, 0.24))
			_r(3, 10, 10, 3, Color(0.82, 0.26, 0.24))
			_r(3, 3, 3, 2.5, Color(0.86, 0.88, 0.90))
			_r(10, 3, 3, 2.5, Color(0.86, 0.88, 0.90))
		"iced_americano":
			_r(4, 4, 8, 10, Color(0.88, 0.92, 0.94))
			_r(5, 6, 6, 7, Color(0.36, 0.22, 0.14))
			_r(5, 5, 6, 2, Color(0.68, 0.50, 0.34))
			_r(3, 3, 10, 1.5, Color(0.95, 0.95, 0.94))
			_r(9, 1, 1.5, 4, Color(0.28, 0.60, 0.42))

# ---- 收藏品 ----

static func _draw_collectible(id: String) -> void:
	match id:
		"esc_keycap":
			_r(2, 3, 12, 11, Color(0.52, 0.54, 0.56))
			_r(3, 3, 10, 9, Color(0.92, 0.90, 0.84))
			_r(4, 5, 3, 1, Color(0.82, 0.34, 0.26))
			_r(4, 7, 2.5, 1, Color(0.82, 0.34, 0.26))
			_r(4, 9, 3, 1, Color(0.82, 0.34, 0.26))
			_r(4, 5, 1, 5, Color(0.82, 0.34, 0.26))
		"sticky_note":
			_r(3, 2, 10, 11, Color(0.98, 0.88, 0.44))
			_r(3, 2, 10, 2.5, Color(0.92, 0.78, 0.32))
			_r(10, 10, 3, 3, Color(0.86, 0.74, 0.30))
			_r(5, 6, 6, 1, Color(0.45, 0.40, 0.24))
			_r(5, 8.5, 4, 1, Color(0.45, 0.40, 0.24))
		"badge_lanyard":
			_r(5, 1, 6, 1.5, Color(0.32, 0.58, 0.74))
			_r(5, 2, 1.5, 5, Color(0.32, 0.58, 0.74))
			_r(9.5, 2, 1.5, 5, Color(0.32, 0.58, 0.74))
			_r(4, 7, 8, 7, Color(0.90, 0.92, 0.94))
			_r(5, 8, 6, 2, Color(0.32, 0.58, 0.74))
			_r(6, 11, 4, 1.5, Color(0.62, 0.66, 0.70))
		"cold_latte":
			_r(4, 5, 8, 8, Color(0.94, 0.92, 0.88))
			_r(12, 7, 2, 4, Color(0.84, 0.80, 0.74))
			_r(5, 6, 6, 2, Color(0.70, 0.52, 0.36))
			_r(3, 13, 10, 1.5, Color(0.82, 0.78, 0.72))
		"privacy_glass":
			_r(3, 3, 10, 10, Color(0.18, 0.22, 0.26))
			_r(4, 4, 8, 8, Color(0.28, 0.38, 0.46))
			_r(5, 5, 3, 1.5, Color(0.76, 0.90, 0.96))
			_r(8, 8, 3, 1.5, Color(0.60, 0.80, 0.88))
		"clip_boat":
			_r(2, 9, 12, 3, Color(0.76, 0.80, 0.84))
			_r(4, 12, 8, 1.5, Color(0.58, 0.62, 0.68))
			_r(7, 3, 1.5, 6, Color(0.62, 0.66, 0.72))
			_r(8.5, 4, 4, 4, Color(0.94, 0.95, 0.96))
		"payday_hourglass":
			_r(4, 2, 8, 1.5, Color(0.76, 0.56, 0.28))
			_r(4, 12.5, 8, 1.5, Color(0.76, 0.56, 0.28))
			_r(5, 3.5, 6, 3.5, Color(0.82, 0.92, 0.96))
			_r(6.5, 7, 3, 2, Color(0.94, 0.80, 0.44))
			_r(5, 9, 6, 3.5, Color(0.82, 0.92, 0.96))
			_r(6, 10.5, 4, 2, Color(0.94, 0.80, 0.44))
		"silent_switch":
			_r(4, 7, 8, 6, Color(0.26, 0.30, 0.34))
			_r(5, 4, 6, 3, Color(0.82, 0.86, 0.88))
			_r(7, 2.5, 2, 4, Color(0.42, 0.72, 0.62))
			_r(6, 3.5, 4, 1.5, Color(0.42, 0.72, 0.62))
			_r(6, 13, 1.5, 2, Color(0.88, 0.74, 0.36))
			_r(9, 13, 1.5, 2, Color(0.88, 0.74, 0.36))
		"ontime_ticket":
			_r(2, 5, 12, 7, Color(0.95, 0.84, 0.62))
			_r(2, 5, 3, 7, Color(0.82, 0.48, 0.32))
			_r(6, 7, 6, 1.5, Color(0.32, 0.28, 0.22))
			_r(6, 9.5, 4, 1.2, Color(0.48, 0.42, 0.34))
		"visitor_chime":
			_r(3, 2, 10, 2, Color(0.68, 0.48, 0.30))
			_r(5, 4, 1, 5, Color(0.84, 0.86, 0.88))
			_r(8, 4, 1, 7, Color(0.84, 0.86, 0.88))
			_r(11, 4, 1, 5, Color(0.84, 0.86, 0.88))
			_r(4, 9, 3, 2.5, Color(0.96, 0.86, 0.78))
			_r(7, 11, 3, 2.5, Color(0.74, 0.90, 0.94))
			_r(10, 9, 3, 2.5, Color(0.98, 0.88, 0.68))
		"desk_bonsai":
			_r(4, 10, 8, 4, Color(0.76, 0.46, 0.32))
			_r(7, 6, 2, 4, Color(0.46, 0.32, 0.20))
			_r(4, 3, 8, 4, Color(0.28, 0.60, 0.34))
			_r(5, 2, 6, 2, Color(0.42, 0.74, 0.42))
		"slacking_diploma":
			_r(2, 3, 12, 10, Color(0.96, 0.92, 0.80))
			_r(3, 4, 10, 8, Color(0.92, 0.86, 0.70))
			_r(4.5, 6, 7, 1.2, Color(0.48, 0.38, 0.24))
			_r(4.5, 8.2, 5, 1.2, Color(0.48, 0.38, 0.24))
			_r(10, 9.5, 2.5, 2.5, Color(0.86, 0.32, 0.26))
