extends UICard
class_name TackleBox

# 渔具箱弹窗：一站式购买/切换钓竿、购买/挂卸鱼饵，并可查看池底收藏品。
# 沿用 TankShop / UICard 的苹果式简约风格，手机竖屏自动收窄。

signal changed

var tackle: TackleManager
var eco: EcoTank
var ctx: Dictionary = {}
var current_tab := "rods"

var shells_label: Label
var summary_label: Label
var tab_bar: SegmentedControl
var list_box: VBoxContainer

func _ready() -> void:
	configure("工位背包", Vector2i(520, 440))
	_build_content()

func open_box(tm: TackleManager, tank: EcoTank, context: Dictionary, tab := "") -> void:
	tackle = tm
	eco = tank
	ctx = context
	if tab != "":
		current_tab = tab
	_sync_tab_bar()
	refresh(context)
	popup_centered()

func refresh(context: Dictionary = {}) -> void:
	if not context.is_empty():
		ctx = context
	if tackle == null or eco == null or list_box == null:
		return
	shells_label.text = "贝壳 %d" % eco.shells()
	summary_label.text = "当前：%s" % tackle.summary_chip_text()
	_rebuild_list()

func _build_content() -> void:
	body.add_theme_constant_override("separation", 8)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	body.add_child(top)

	summary_label = Label.new()
	summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	summary_label.add_theme_font_size_override("font_size", 13)
	summary_label.add_theme_color_override("font_color", UITheme.INK_SOFT)
	top.add_child(summary_label)

	shells_label = Label.new()
	shells_label.add_theme_font_size_override("font_size", 13)
	shells_label.add_theme_color_override("font_color", UITheme.ACCENT)
	top.add_child(shells_label)

	tab_bar = SegmentedControl.new()
	tab_bar.setup(["钓竿", "鱼饵", "收藏"])
	tab_bar.changed.connect(func(i: int):
		var keys := ["rods", "baits", "collectibles"]
		current_tab = keys[clampi(i, 0, keys.size() - 1)]
		_rebuild_list()
	)
	body.add_child(tab_bar)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)

	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(list_box)

func _sync_tab_bar() -> void:
	if tab_bar == null:
		return
	var map := {"rods": 0, "baits": 1, "collectibles": 2}
	tab_bar.set_selected_no_signal(int(map.get(current_tab, 0)))

func _rebuild_list() -> void:
	for c in list_box.get_children():
		c.queue_free()
	match current_tab:
		"rods":
			_render_rods()
		"baits":
			_render_baits()
		_:
			_render_collectibles()

func _render_rods() -> void:
	for rod in tackle.rods:
		var id := String(rod["id"])
		var owned := tackle.owns_rod(id)
		var equipped := tackle.equipped_rod_id() == id
		var unlock := tackle.unlock_state(rod, ctx)
		var card := _make_card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		row.add_child(TackleIcon.make("rod", id, Vector2(32, 32), not owned and not bool(unlock["ok"])))

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)

		var name_lbl := Label.new()
		name_lbl.text = String(rod["name"]) + ("（使用中）" if equipped else "")
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", UITheme.INK)
		col.add_child(name_lbl)

		var eff_lbl := Label.new()
		eff_lbl.text = String(rod.get("effect", ""))
		eff_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		eff_lbl.add_theme_font_size_override("font_size", 12)
		eff_lbl.add_theme_color_override("font_color", UITheme.POND)
		col.add_child(eff_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(rod.get("desc", ""))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 11)
		desc_lbl.add_theme_color_override("font_color", UITheme.INK_FAINT)
		col.add_child(desc_lbl)

		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if equipped:
			btn.text = "使用中"
			btn.disabled = true
		elif owned:
			btn.text = "换上"
			UITheme.style_primary(btn)
			btn.pressed.connect(func():
				if tackle.equip_rod(id):
					refresh()
					changed.emit()
			)
		elif not bool(unlock["ok"]):
			btn.text = String(unlock["reason"])
			btn.disabled = true
		else:
			var price := int(rod.get("price", 0))
			btn.text = "%d 贝壳" % price
			btn.disabled = eco.shells() < price
			if not btn.disabled:
				UITheme.style_primary(btn)
			btn.pressed.connect(func():
				if tackle.buy_rod(id, eco, ctx):
					refresh()
					changed.emit()
			)
		row.add_child(btn)

func _render_baits() -> void:
	var eq_id := tackle.equipped_bait_id()
	if eq_id != "":
		var bar := HBoxContainer.new()
		bar.add_theme_constant_override("separation", 8)
		list_box.add_child(bar)
		var tip := Label.new()
		tip.text = "当前挂饵：%s（剩 %d 份，每次专注消耗 1 份）" % [String(tackle.bait_by_id[eq_id]["name"]), tackle.bait_count(eq_id)]
		tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.add_theme_font_size_override("font_size", 12)
		tip.add_theme_color_override("font_color", UITheme.INK_SOFT)
		bar.add_child(tip)
		var unequip := Button.new()
		unequip.text = "先不挂饵"
		unequip.focus_mode = Control.FOCUS_NONE
		unequip.pressed.connect(func():
			tackle.equip_bait("")
			refresh()
			changed.emit()
		)
		bar.add_child(unequip)

	for bait in tackle.baits:
		var id := String(bait["id"])
		var count := tackle.bait_count(id)
		var equipped := eq_id == id
		var price := int(bait.get("price", 0))
		var card := _make_card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		row.add_child(TackleIcon.make("bait", id, Vector2(32, 32), false))

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)

		var name_lbl := Label.new()
		name_lbl.text = "%s%s" % [String(bait["name"]), " · 库存 %d" % count if count > 0 else ""]
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", UITheme.INK)
		col.add_child(name_lbl)

		var eff_lbl := Label.new()
		eff_lbl.text = String(bait.get("effect", ""))
		eff_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		eff_lbl.add_theme_font_size_override("font_size", 12)
		eff_lbl.add_theme_color_override("font_color", UITheme.POND)
		col.add_child(eff_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(bait.get("desc", ""))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 11)
		desc_lbl.add_theme_color_override("font_color", UITheme.INK_FAINT)
		col.add_child(desc_lbl)

		var actions := VBoxContainer.new()
		actions.alignment = BoxContainer.ALIGNMENT_CENTER
		actions.add_theme_constant_override("separation", 4)
		row.add_child(actions)

		if count > 0:
			var use_btn := Button.new()
			use_btn.focus_mode = Control.FOCUS_NONE
			use_btn.text = "已挂上" if equipped else "挂上"
			use_btn.disabled = equipped
			if not equipped:
				UITheme.style_primary(use_btn)
			use_btn.pressed.connect(func():
				if tackle.equip_bait(id):
					refresh()
					changed.emit()
			)
			actions.add_child(use_btn)

		var buy_btn := Button.new()
		buy_btn.focus_mode = Control.FOCUS_NONE
		buy_btn.text = "买 1 份 · %d" % price
		buy_btn.disabled = eco.shells() < price
		buy_btn.pressed.connect(func():
			if tackle.buy_bait(id, eco, 1):
				refresh()
				changed.emit()
		)
		actions.add_child(buy_btn)

func _render_collectibles() -> void:
	var header := Label.new()
	header.text = "已收集 %d / %d 件 · 重复捞到的池底旧物会自动折成 +%d 贝壳" % [
		tackle.collected_total(), tackle.collectibles.size(), TackleManager.DUPLICATE_SALVAGE_SHELLS
	]
	header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_theme_font_size_override("font_size", 12)
	header.add_theme_color_override("font_color", UITheme.INK_SOFT)
	list_box.add_child(header)

	for item in tackle.collectibles:
		var id := String(item["id"])
		var got := tackle.has_collectible(id)
		var card := _make_card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		row.add_child(TackleIcon.make("collectible", id, Vector2(32, 32), not got))

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)

		var top_row := HBoxContainer.new()
		col.add_child(top_row)
		var name_lbl := Label.new()
		name_lbl.text = String(item["name"]) if got else "？？？"
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", UITheme.INK if got else UITheme.INK_FAINT)
		top_row.add_child(name_lbl)

		if got:
			var cnt := tackle.collectible_count(id)
			var cnt_lbl := Label.new()
			cnt_lbl.text = "×%d" % cnt
			cnt_lbl.add_theme_font_size_override("font_size", 12)
			cnt_lbl.add_theme_color_override("font_color", UITheme.POND)
			top_row.add_child(cnt_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(item.get("desc", "")) if got else String(item.get("hint", ""))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", UITheme.INK_SOFT if got else UITheme.INK_FAINT)
		col.add_child(desc_lbl)

		if got:
			var bits: Array = []
			var bdesc := String(item.get("bonus_desc", ""))
			if bdesc != "":
				bits.append("被动：%s" % bdesc)
			var fd := tackle.collectible_first_date(id)
			if fd != "":
				bits.append("首次获得 %s" % fd)
			if not bits.is_empty():
				var meta := Label.new()
				meta.text = " · ".join(bits)
				meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				meta.add_theme_font_size_override("font_size", 11)
				meta.add_theme_color_override("font_color", UITheme.POND if bdesc != "" else UITheme.INK_FAINT)
				col.add_child(meta)

func _make_card() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.panel_style())
	list_box.add_child(p)
	return p
