extends Node
# 生成 Steam 商店与库页全套 9 张官方规范图片（全部基于实机自然池塘宽景图 06-banner-clean.png，
# 遵守 Steam 规范：胶囊图仅含美术 + 清晰游戏标题，不含价格/促销/口号；Library Hero 无文字；Logo 透明底）。
# 前置：先运行 tests/capture_steam_shots.tscn 生成 promo/steam/screenshots/06-banner-clean.png。
# 用法：godot --path . res://tests/make_steam_assets.tscn

const ART := "res://promo/steam/screenshots/06-banner-clean.png"
const OUT_DIR := "res://promo/steam/capsules"

var _root: Control
var _art_img: Image
var _sky_color := Color(0.84, 0.92, 0.88)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_art_img = Image.load_from_file(ProjectSettings.globalize_path(ART))
	if _art_img == null:
		push_error("缺少实机底图，请先运行 tests/capture_steam_shots.tscn")
		get_tree().quit(1)
		return
	_sky_color = _art_img.get_pixel(16, 16)
	get_window().borderless = true
	get_window().content_scale_size = Vector2i(0, 0)

	await _make_landscape("header_capsule_920x430", 920, 430, 68, Vector2(44, 56))
	await _make_landscape("library_header_920x430", 920, 430, 68, Vector2(44, 56))
	await _make_landscape("small_capsule_462x174", 462, 174, 46, Vector2(22, 22))
	await _make_landscape("main_capsule_1232x706", 1232, 706, 96, Vector2(64, 96))
	await _make_vertical("vertical_capsule_748x896", 748, 896, 86, Vector2(56, 150))
	await _make_vertical("library_capsule_600x900", 600, 900, 82, Vector2(48, 165))
	await _make_page_background()
	await _make_library_hero()
	await _make_library_logo()

	print("STEAM ASSETS DONE")
	get_tree().quit()

func _begin(w: int, h: int, transparent := false) -> void:
	if _root != null:
		_root.queue_free()
	get_window().transparent_bg = transparent
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0) if transparent else _sky_color)
	get_window().size = Vector2i(w, h)
	await get_tree().process_frame
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

func _add_sky(w: int, h: int) -> void:
	var bg := ColorRect.new()
	bg.color = _sky_color
	bg.size = Vector2(w, h)
	_root.add_child(bg)

func _add_title(text: String, font_size: int, pos: Vector2, with_sub := false) -> void:
	# 柔和浅投影，确保任意缩放下标题都锐利醒目
	var shadow := Label.new()
	shadow.text = text
	shadow.add_theme_font_override("font", load(UITheme.PIXEL_FONT))
	shadow.add_theme_font_size_override("font_size", font_size)
	shadow.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.55))
	shadow.position = pos + Vector2(2, 2)
	_root.add_child(shadow)

	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", load(UITheme.PIXEL_FONT))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", UITheme.INK)
	l.position = pos
	_root.add_child(l)

	var rule := ColorRect.new()
	rule.color = UITheme.ACCENT
	rule.position = pos + Vector2(4, font_size + 14)
	rule.size = Vector2(maxf(font_size * 1.35, 56.0), maxf(font_size * 0.08, 4.0))
	_root.add_child(rule)

	if with_sub:
		var sub := Label.new()
		sub.text = "DESK POND"
		sub.add_theme_font_override("font", load(UITheme.PIXEL_FONT))
		sub.add_theme_font_size_override("font_size", maxi(int(font_size * 0.28), 14))
		sub.add_theme_color_override("font_color", UITheme.INK_SOFT)
		sub.position = rule.position + Vector2(0, rule.size.y + 10)
		_root.add_child(sub)

func _save(name: String, scale := 1) -> void:
	for i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if scale > 1:
		img.resize(img.get_width() * scale, img.get_height() * scale, Image.INTERPOLATE_NEAREST)
	var path := ProjectSettings.globalize_path("%s/%s.png" % [OUT_DIR, name])
	img.save_png(path)
	print("STEAM ", name, " ", img.get_width(), "x", img.get_height())

# 横版胶囊：顶部天空延展放标题，底部完整铺出自然池塘 + 显示器 + 小树实机画面
func _make_landscape(name: String, w: int, h: int, title_size: int, title_pos: Vector2) -> void:
	await _begin(w, h)
	_add_sky(w, h)
	var band_h := int(round(h * 0.62))
	var crop := _art_img.get_region(Rect2i(0, 340, 1920, 740))
	crop.resize(w, band_h, Image.INTERPOLATE_BILINEAR)
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(crop)
	tr.position = Vector2(0, h - band_h)
	tr.size = Vector2(w, band_h)
	_root.add_child(tr)
	_add_title("工位池塘", title_size, title_pos, w >= 900)
	await _save(name)

# 竖版胶囊：上方清透天空 + 大标题，下方取池塘与工位核心中景
func _make_vertical(name: String, w: int, h: int, title_size: int, title_pos: Vector2) -> void:
	await _begin(w, h)
	_add_sky(w, h)
	var band_h := int(round(h * 0.46))
	var crop := _art_img.get_region(Rect2i(220, 320, 1480, 760))
	crop.resize(w, band_h, Image.INTERPOLATE_BILINEAR)
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(crop)
	tr.position = Vector2(0, h - band_h)
	tr.size = Vector2(w, band_h)
	_root.add_child(tr)
	_add_title("工位池塘", title_size, title_pos, true)
	await _save(name)

# 商店页背景 1438×810：实机池塘 + 柔和深青绿压暗，衬托 Steam 商店正文不刺眼
func _make_page_background() -> void:
	await _begin(1438, 810)
	var bg := _art_img.duplicate()
	bg.resize(1438, 810, Image.INTERPOLATE_BILINEAR)
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(bg)
	tr.size = Vector2(1438, 810)
	_root.add_child(tr)
	var veil := ColorRect.new()
	veil.color = Color(0.08, 0.14, 0.17, 0.72)
	veil.size = Vector2(1438, 810)
	_root.add_child(veil)
	await _save("page_background_1438x810")

# Steam 库主图 3840×1240（无文字，1920×620 渲染后 2× 整数放大）
func _make_library_hero() -> void:
	await _begin(1920, 620)
	_add_sky(1920, 620)
	var crop := _art_img.get_region(Rect2i(0, 420, 1920, 660))
	crop.resize(1920, 500, Image.INTERPOLATE_BILINEAR)
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(crop)
	tr.position = Vector2(0, 120)
	tr.size = Vector2(1920, 500)
	_root.add_child(tr)
	await _save("library_hero_3840x1240", 2)

# Steam 库透明底 Logo 1280×720（图标 + 标题）
func _make_library_logo() -> void:
	await _begin(1280, 720, true)
	var icon_size := 448
	var src := Image.load_from_file(ProjectSettings.globalize_path("res://assets/icon.png"))
	if src != null:
		src.resize(icon_size, icon_size, Image.INTERPOLATE_NEAREST)
		var tr := TextureRect.new()
		tr.texture = ImageTexture.create_from_image(src)
		tr.position = Vector2(120, 136)
		tr.size = Vector2(icon_size, icon_size)
		_root.add_child(tr)
	_add_title("工位池塘", 120, Vector2(616, 260), true)
	await _save("library_logo_1280x720")
