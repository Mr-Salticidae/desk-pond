extends Control

const SaveManagerScript = preload("res://scripts/save_manager.gd")
const FishingManagerScript = preload("res://scripts/fishing_manager.gd")
const TreeManagerScript = preload("res://scripts/tree_manager.gd")
const PixelWorldScene = preload("res://scenes/PixelWorld.tscn")
const PomodoroPanelScene = preload("res://scenes/PomodoroPanel.tscn")
const TaskPanelScene = preload("res://scenes/TaskPanel.tscn")
const ICON_SPEAKER_ON := preload("res://assets/speaker_on.png")
const ICON_SPEAKER_OFF := preload("res://assets/speaker_off.png")
const ICON_PIN_ON := preload("res://assets/pin_on.png")
const ICON_PIN_OFF := preload("res://assets/pin_off.png")

var save_manager: SaveManager
var fishing_manager: FishingManager
var tree_manager: TreeManager
var save_data: Dictionary

var pixel_world: PixelWorld
var pomodoro_panel: PomodoroTimer
var task_panel: TaskManager
var reward_popup: RewardPopup
var ledger_button: Button
var always_on_top_button: Button
var mute_button: Button
var catalog_view: Control
var collection_list: VBoxContainer
var catalog_tab_bar: SegmentedControl
var catalog_section := "fish"
var help_window: Window
var audio_window: Window
var _audio_mute_toggle: CheckButton
var _audio_status_label: Label
var _audio_track_buttons: Dictionary = {}
var _audio_weather_buttons: Dictionary = {}
var _audio_ambient_buttons: Dictionary = {}
var _audio_sliders: Dictionary = {}
var _lang_buttons: Dictionary = {}
var _tray_icon: StatusIndicator
var _tray_menu: PopupMenu
var help_button: Button
var update_dot: Panel
var update_banner: PanelContainer
var update_label: Label
var _update_http: HTTPRequest
var ledger_window: Window
var ledger_body: VBoxContainer

var scene_area: Control
var forest_view: ForestView
var aquarium_view: AquariumView
var current_room := "pond"
var room_tabs: Dictionary = {}
var aqua_subtab_panel: PanelContainer
var aqua_subtab_bar: HBoxContainer
var aqua_subtabs: Dictionary = {}
var aquarium_submode := "tank"

# 生态缸：贝壳 / 布置 / 商店 / 生态报告
var eco: EcoTank
var daily_log: DailyLog
var eco_eval: Dictionary = {}
var _eco_back_pay := 0
var tackle: TackleManager
var tackle_box: TackleBox
var tackle_chip_panel: PanelContainer
var tackle_chip_icon: TackleIcon
var tackle_chip_button: Button
var shells_button: Button
var shop: TankShop
var eco_report: EcoReport
var eco_guide: UICard
var share_card: ShareCard

# 逛朋友的缸（打开分享链接 / 粘贴分享码）
var visit_layer: Control
var visit_box: VBoxContainer
var visit_header: PanelContainer
var visit_view: AquariumView
var visit_title: Label
var visit_sub: Label
var _intro_pending := false

# 全屏（收起底部控制台，让房间占满窗口 / 手机整屏）
var root_box: VBoxContainer
var top_bar_panel: PanelContainer
var bottom_margin: MarginContainer
var full_view := false
var _full_view_before_edit := false
var full_view_button: Button
var aqua_full_button: Button
var timer_chip: PanelContainer
var timer_chip_label: Label

var _dragging_window: bool = false
var _drag_anchor: Vector2i = Vector2i.ZERO

# 无边框窗口没有系统边框可拖：右边、下边、右下角各留一条拖拽区来调整大小。
# 内容按 640×520 设计尺寸等比放大（project.godot 里 stretch aspect = expand），
# 比例不一致时多出来的宽 / 高留给场景。
const RESIZE_BAND := 5.0
const RESIZE_GRIP := 14.0
var _resizing := false
var _resize_dir := Vector2i.ZERO      # (1, 0) 拖右边，(0, 1) 拖下边，(1, 1) 拖右下角
var _resize_anchor := Vector2i.ZERO   # 按下时鼠标的屏幕坐标
var _resize_start_size := Vector2i.ZERO
var _resize_handles: Array = []

# 角落小窗（桌面版）：同一个窗口切两套布局，不另开 Window，省得处理两个窗口的焦点和置顶。
# 设计见 docs/设计_v0.7_小窗与昼夜.md 第三节。
const FULL_DESIGN_SIZE := Vector2i(640, 520)
const MINI_MARGIN := 12
var mini_bar: MiniBar
var in_mini := false
var _pending_rewards: Array = []   # 小窗里钓到的鱼，展开时补弹完整奖励

# 手机版（Web / 安卓 APK）：竖屏布局，去掉桌面窗口专属功能。
# 桌面端调试手机布局：godot --path . -- --web-layout [--web-size=390x844] [--safe-area=44,0,34,0]
var is_web := OS.has_feature("web") or OS.has_feature("android") or OS.get_cmdline_user_args().has("--web-layout")
var is_steam := OS.has_feature("steam")
const WEB_DESIGN_SIZE := Vector2i(400, 720)
# 可见宽度达到这个值（平板横屏 / 桌面浏览器）时，控制台改回左右并排
const WEB_WIDE_LAYOUT := 600.0

var bottom_box: BoxContainer
var _vk_height := 0.0

func _ready() -> void:
	# 商店标题与包体解析名统一用中文；config/name 保持 "Desk Pond" 不动，
	# 否则 user:// 存档目录会改名，自有站老用户的进度会读不到。
	get_window().title = "工位池塘"
	UITheme.mobile_layout = is_web
	if is_web:
		get_window().content_scale_size = WEB_DESIGN_SIZE
		# 全面屏：按设计宽度铺满任意长宽比，多出来的高度留给场景（缸更高），不再上下留黑边
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		if not OS.has_feature("web") and not OS.has_feature("android"):
			get_window().size = _debug_web_size()
	else:
		get_window().min_size = Vector2i(640, 520)
	if OS.has_feature("android"):
		get_tree().set_auto_accept_quit(false)
	else:
		set_process(false)
	if OS.get_cmdline_user_args().has("--font-debug"):
		print("FONT_DEBUG\n" + UITheme.font_debug_report())
	save_manager = SaveManagerScript.new()
	fishing_manager = FishingManagerScript.new()
	tree_manager = TreeManagerScript.new()
	save_data = save_manager.load_save()
	_apply_theme()
	_build_ui()
	_setup_modules()
	_apply_window_settings()
	_restore_window_size()
	_start_day_watch()
	# 从朋友的分享链接进来：先带他逛朋友的缸，玩法说明等回到自己池塘再弹
	var incoming := WebShell.take_incoming_code()
	var friend := EcoShare.decode(incoming, eco) if incoming != "" else {}
	# 上次在小窗里关掉的，这次直接是小窗；但首次引导或带分享链接进来时先留在完整窗口，避免 300×84 小窗被模态窗锁死
	if not is_web and bool(save_data["settings"]["mini"].get("on", false)) and friend.is_empty() and bool(save_data.get("seen_intro", false)):
		call_deferred("_enter_mini", true)
	if not friend.is_empty():
		_intro_pending = true
		call_deferred("_open_visit", friend)
	else:
		_maybe_show_intro()

# 第一次打开时提供可跳过的短专注，完整说明仍可从顶栏打开。
func _maybe_show_intro() -> void:
	if bool(save_data.get("seen_intro", false)):
		return
	save_data["seen_intro"] = true
	_save_now()
	call_deferred("_open_welcome_card")

func _open_welcome_card() -> void:
	if in_mini:
		_exit_mini()
	var card := UICard.new()
	card.configure("工位池塘", Vector2i(368, 240))
	card.exclusive = true
	add_child(card)
	card.visibility_changed.connect(func():
		if not card.visible:
			card.queue_free()
	)

	var title := Label.new()
	title.text = "你专注，它钓鱼。"
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", UITheme.INK)
	card.body.add_child(title)

	var note := Label.new()
	note.text = "试着专注 1 分钟，钓来的第一条鱼会游进你的水族馆。之后可以按自己的节奏甩杆。"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", UITheme.INK_SOFT)
	note.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.body.add_child(note)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 8)
	card.body.add_child(actions)
	var later := Button.new()
	later.text = "先看看"
	later.pressed.connect(card.hide)
	actions.add_child(later)
	var try_focus := Button.new()
	try_focus.text = "试钓 1 分钟"
	UITheme.style_primary(try_focus)
	try_focus.pressed.connect(func():
		card.hide()
		pomodoro_panel.start_intro_focus()
	)
	actions.add_child(try_focus)
	card.popup_centered()
	try_focus.grab_focus()

func _process(_delta: float) -> void:
	if not OS.has_feature("android"):
		return
	var raw_h := float(DisplayServer.virtual_keyboard_get_height())
	var h := 0.0
	if raw_h > 0.0:
		var win_h := float(DisplayServer.window_get_size().y)
		var vp_h := get_viewport().get_visible_rect().size.y
		h = raw_h * (vp_h / win_h) if win_h > 0.0 else raw_h
	if not is_equal_approx(h, _vk_height):
		_vk_height = h
		_apply_web_layout()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_now()
		if OS.has_feature("android"):
			get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_save_now()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_dragging_window = false
		_resizing = 0
		if not is_web:
			Engine.max_fps = 15
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		if not is_web:
			Engine.max_fps = 30
		_check_day_rollover()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_android_back()

func _handle_android_back() -> void:
	# 按层级逐层返回：先关弹窗，再退逛缸/布置/全屏，最后才落盘退出
	var closed_any := false
	for c in find_children("*", "Window", true, false):
		if c.visible:
			c.hide()
			closed_any = true
	if closed_any:
		return
	if visit_layer and visit_layer.visible:
		_close_visit(false)
		return
	if aquarium_view and aquarium_view.edit_mode:
		aquarium_view.set_edit_mode(false)
		return
	if full_view:
		_set_full_view(false)
		return
	_save_now()
	get_tree().quit()

# ================= 跨天 =================

# 工位池塘常常整天开着：存档只在启动时判断换天，开过午夜就不会重置当日计数、
# 不结转未完成的任务、活跃天数也不加。这里每分钟（以及切回窗口、专注 / 任务完成时）检查一次。
func _start_day_watch() -> void:
	var timer := Timer.new()
	timer.wait_time = 60.0
	timer.timeout.connect(_check_day_rollover)
	add_child(timer)
	timer.start()

func _check_day_rollover(preserve_done_id: String = "") -> void:
	if save_manager == null or task_panel == null:
		return
	if String(save_data.get("date", "")) == _today():
		return
	# 以面板里的实时任务为准再换天：结转未完成的、清掉已完成的
	var live_tasks := task_panel.get_tasks()
	var preserved: Dictionary = {}
	if preserve_done_id != "":
		for i in range(live_tasks.size()):
			var t: Dictionary = live_tasks[i]
			if String(t.get("id", "")) == preserve_done_id and bool(t.get("done", false)):
				preserved = {
					"completed_at": t.get("completed_at", null),
					"rewarded": bool(t.get("rewarded", false)),
				}
				t["done"] = false
				live_tasks[i] = t
				break
	save_data["tasks"] = live_tasks
	save_manager.check_new_day(save_data)
	var today_done := 0
	if not preserved.is_empty():
		var carried: Array = save_data.get("tasks", [])
		for i in range(carried.size()):
			var t: Dictionary = carried[i]
			if String(t.get("id", "")) == preserve_done_id:
				t["done"] = true
				t["completed_at"] = preserved["completed_at"]
				t["rewarded"] = preserved["rewarded"]
				carried[i] = t
				today_done = 1
				break
		save_data["tasks"] = carried
		save_data["tasks_completed"] = today_done
	task_panel.setup(save_data.get("tasks", []), today_done, save_manager)
	_update_stats()
	_refresh_aquarium()
	_save_now()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UITheme.BG_DEEP
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	root_box = root

	top_bar_panel = PanelContainer.new()
	top_bar_panel.custom_minimum_size = Vector2(0, 36)
	top_bar_panel.add_theme_stylebox_override("panel", UITheme.chrome_bar_style())
	if not is_web:
		top_bar_panel.gui_input.connect(_on_title_bar_input)
		top_bar_panel.mouse_default_cursor_shape = Control.CURSOR_MOVE
		top_bar_panel.tooltip_text = "拖动可移动窗口"
	root.add_child(top_bar_panel)

	var top_bar := HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 2 if is_web else 4)
	top_bar_panel.add_child(top_bar)

	var room_group := ButtonGroup.new()
	_make_room_tab("池塘", "pond", room_group, top_bar)
	_make_room_tab("森林", "forest", room_group, top_bar)
	_make_room_tab("水族馆", "aquarium", room_group, top_bar)

	# 中间保留纯粹的呼吸留白（也是桌面端拖动窗口的手柄区），不再堆叠统计文字导致挤压省略号
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer)

	# 背包放在顶栏：不遮挡池塘树冠，且任意房间都能随时换竿、挂饵、看收藏
	tackle_chip_panel = PanelContainer.new()
	tackle_chip_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	top_bar.add_child(tackle_chip_panel)
	var chip_row := HBoxContainer.new()
	chip_row.add_theme_constant_override("separation", 2)
	tackle_chip_panel.add_child(chip_row)
	tackle_chip_icon = TackleIcon.make("bag", "bag", Vector2(16, 16), false)
	tackle_chip_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip_row.add_child(tackle_chip_icon)
	tackle_chip_button = Button.new()
	tackle_chip_button.text = "背包"
	tackle_chip_button.focus_mode = Control.FOCUS_NONE
	tackle_chip_button.tooltip_text = "打开工位背包：换钓竿、挂鱼饵、看池底收藏品"
	UITheme.style_chrome(tackle_chip_button, false, true)
	tackle_chip_button.pressed.connect(_open_tackle_box)
	chip_row.add_child(tackle_chip_button)

	shells_button = Button.new()
	shells_button.icon = _shell_texture()
	shells_button.focus_mode = Control.FOCUS_NONE
	shells_button.tooltip_text = "贝壳：专注和完成任务获得，点开水族商店"
	UITheme.style_chrome(shells_button, false, is_web)
	shells_button.pressed.connect(_open_shop)
	top_bar.add_child(shells_button)

	ledger_button = Button.new()
	ledger_button.text = "档案"
	ledger_button.focus_mode = Control.FOCUS_NONE
	ledger_button.tooltip_text = "查看成长档案与生态缸"
	UITheme.style_chrome(ledger_button, false, is_web)
	ledger_button.pressed.connect(_open_ledger_window)
	top_bar.add_child(ledger_button)

	help_button = Button.new()
	help_button.text = "?"
	help_button.focus_mode = Control.FOCUS_NONE
	help_button.tooltip_text = "查看玩法说明"
	UITheme.style_chrome(help_button, false, true)
	help_button.pressed.connect(_open_help_window)
	top_bar.add_child(help_button)
	# 有新版本时「?」右上角亮一个小点
	update_dot = Panel.new()
	update_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot_style := StyleBoxFlat.new()
	dot_style.bg_color = UITheme.ACCENT
	dot_style.set_corner_radius_all(3)
	update_dot.add_theme_stylebox_override("panel", dot_style)
	update_dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	update_dot.offset_left = -9
	update_dot.offset_top = 3
	update_dot.offset_right = -3
	update_dot.offset_bottom = 9
	update_dot.visible = false
	help_button.add_child(update_dot)

	mute_button = Button.new()
	mute_button.focus_mode = Control.FOCUS_NONE
	mute_button.tooltip_text = "声音与背景音乐（右键一键静音）"
	UITheme.style_chrome(mute_button, false, true)
	var start_muted := bool(save_data["settings"].get("muted", false))
	_update_mute_icon(start_muted)
	mute_button.pressed.connect(_open_audio_window)
	mute_button.gui_input.connect(_on_mute_button_input)
	top_bar.add_child(mute_button)

	# 小窗 / 置顶 / 最小化 / 关闭都是桌面窗口概念，Web 里没有意义
	if not is_web:
		var mini_button := Button.new()
		mini_button.icon = _mini_icon_texture()
		mini_button.focus_mode = Control.FOCUS_NONE
		mini_button.tooltip_text = "小窗：缩成屏幕角落的一条（自动置顶），点「展开」回来"
		UITheme.style_chrome(mini_button, false, true)
		mini_button.pressed.connect(_enter_mini)
		top_bar.add_child(mini_button)

		always_on_top_button = Button.new()
		always_on_top_button.toggle_mode = true
		always_on_top_button.focus_mode = Control.FOCUS_NONE
		always_on_top_button.tooltip_text = "窗口置顶"
		UITheme.style_chrome(always_on_top_button, false, true)
		var start_pinned := bool(save_data["settings"].get("always_on_top", false))
		always_on_top_button.set_pressed_no_signal(start_pinned)
		_update_pin_icon(start_pinned)
		always_on_top_button.toggled.connect(_on_always_on_top_toggled)
		top_bar.add_child(always_on_top_button)

		var minimize_button := Button.new()
		minimize_button.text = "—"
		minimize_button.focus_mode = Control.FOCUS_NONE
		minimize_button.tooltip_text = "最小化"
		UITheme.style_chrome(minimize_button, false, true)
		minimize_button.pressed.connect(_on_minimize_pressed)
		top_bar.add_child(minimize_button)

		var close_button := Button.new()
		close_button.text = "×"
		close_button.focus_mode = Control.FOCUS_NONE
		close_button.tooltip_text = "关闭"
		UITheme.style_chrome(close_button, true, true)
		close_button.pressed.connect(_on_close_pressed)
		top_bar.add_child(close_button)

	scene_area = Control.new()
	# 桌面高度预算：顶栏 48 + 场景 + 控制台 280 ≤ 窗口最小高度 520。
	# 场景最小高度再大，整列就会比窗口高，控制台底边被裁掉
	scene_area.custom_minimum_size = Vector2(0, 200) if is_web else Vector2(0, 180)
	scene_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scene_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scene_area.clip_contents = true
	root.add_child(scene_area)

	pixel_world = PixelWorldScene.instantiate()
	pixel_world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene_area.add_child(pixel_world)

	forest_view = ForestView.new()
	forest_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	forest_view.visible = false
	scene_area.add_child(forest_view)

	aquarium_view = AquariumView.new()
	aquarium_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aquarium_view.visible = false
	scene_area.add_child(aquarium_view)

	_build_catalog_view()

	# 水族馆内的子标签：鱼缸 / 图鉴。悬浮在场景区右上角，
	# 不占顶栏——顶栏一旦放不下，会把最右侧的窗口按钮挤出屏幕。
	aqua_subtab_panel = PanelContainer.new()
	aqua_subtab_panel.add_theme_stylebox_override("panel", UITheme.chrome_bar_style())
	aqua_subtab_panel.visible = false
	aqua_subtab_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
	aqua_subtab_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	aqua_subtab_panel.grow_vertical = Control.GROW_DIRECTION_END
	scene_area.add_child(aqua_subtab_panel)

	aqua_subtab_bar = HBoxContainer.new()
	aqua_subtab_bar.add_theme_constant_override("separation", 4)
	aqua_subtab_panel.add_child(aqua_subtab_bar)
	var sub_group := ButtonGroup.new()
	_make_aqua_subtab("鱼缸", "tank", sub_group, aqua_subtab_bar)
	_make_aqua_subtab("图鉴", "catalog", sub_group, aqua_subtab_bar)
	_make_aqua_subtab("布置", "edit", sub_group, aqua_subtab_bar)
	aqua_subtabs["edit"].tooltip_text = "摆放水草和装饰、逛商店"
	var share_button := Button.new()
	share_button.text = "分享"
	share_button.focus_mode = Control.FOCUS_NONE
	share_button.tooltip_text = "生成缸的卡片和链接，发给朋友来逛；也能去朋友家看看"
	UITheme.style_chrome(share_button)
	share_button.pressed.connect(_open_share)
	aqua_subtab_bar.add_child(share_button)
	aqua_full_button = Button.new()
	aqua_full_button.text = "全屏"
	aqua_full_button.focus_mode = Control.FOCUS_NONE
	UITheme.style_chrome(aqua_full_button)
	aqua_full_button.pressed.connect(func(): _set_full_view(not full_view))
	aqua_subtab_bar.add_child(aqua_full_button)

	_build_full_view_ui()
	aqua_subtabs["tank"].set_pressed_no_signal(true)

	bottom_margin = MarginContainer.new()
	bottom_margin.custom_minimum_size = Vector2(0, 280)
	# 桌面窗口拉高时，多出来的高度全给场景（池塘 / 鱼缸更大），控制台保持原高
	bottom_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL if is_web else Control.SIZE_FILL
	bottom_margin.add_theme_constant_override("margin_left", 8)
	bottom_margin.add_theme_constant_override("margin_right", 8)
	bottom_margin.add_theme_constant_override("margin_top", 8)
	bottom_margin.add_theme_constant_override("margin_bottom", 8)
	root.add_child(bottom_margin)

	# 桌面横排：钓竿 | 任务；Web 竖屏改为上下堆叠（横屏够宽时再并排，见 _apply_web_layout）
	var bottom := BoxContainer.new()
	bottom_box = bottom
	bottom.vertical = is_web
	bottom.add_theme_constant_override("separation", 8)
	bottom_margin.add_child(bottom)

	pomodoro_panel = PomodoroPanelScene.instantiate()
	pomodoro_panel.custom_minimum_size = Vector2.ZERO if is_web else Vector2(230, 0)
	pomodoro_panel.size_flags_horizontal = Control.SIZE_FILL
	bottom.add_child(pomodoro_panel)

	task_panel = TaskPanelScene.instantiate()
	# 桌面宽度预算：边距 8 + 钓竿 230 + 间隔 8 + 任务 386 + 边距 8 = 窗口最小宽度 640。
	# 超过一点整列就比窗口宽，任务区右侧的按钮会被裁掉（issue #1 同类问题）
	task_panel.custom_minimum_size = Vector2.ZERO if is_web else Vector2(386, 0)
	task_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not is_web else Control.SIZE_FILL
	task_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom.add_child(task_panel)

	reward_popup = RewardPopup.new()
	add_child(reward_popup)
	_build_help_window()
	_build_ledger_window()
	_build_eco_windows()
	_build_visit_layer()
	_build_resize_handles()
	_build_mini_bar()

	room_tabs["pond"].set_pressed_no_signal(true)
	_switch_room("pond")

	if is_web:
		WebShell.safe_area_changed.connect(func(_i: Dictionary): _apply_web_layout())
		get_tree().root.size_changed.connect(_apply_web_layout)
		_apply_web_layout()

func _setup_modules() -> void:
	fishing_manager.set_fish_count(save_data.get("fish_count", {}))
	tree_manager.set_growth_points(int(save_data.get("tree_growth_points", 0)))

	# 每日记录：v0.7 起按天记账（只增不减），旧存档第一次打开时给今天补一行
	var since := DailyLog.start(save_data, _today())
	daily_log = DailyLog.new()
	daily_log.bind(save_data["daily"], since)

	# 钓具、鱼饵与收藏品绑定存档里的 tackle 字典
	tackle = TackleManager.new()
	tackle.bind(save_data["tackle"])

	# 生态缸绑定存档里的 eco 字典（按引用修改）；老玩家第一次打开时把过去的努力折成贝壳
	# 注意：migrate_legacy 的历史补偿与开缸礼不计入当天 DailyLog，之后再绑定 on_earn
	eco = EcoTank.new()
	eco.bind(save_data["eco"], fishing_manager.get_fish_data())
	_eco_back_pay = eco.migrate_legacy(save_data, _eco_ctx())
	eco.on_earn = func(amount: int): daily_log.add_shells(_today(), amount)
	eco.grant_gifts(_eco_ctx())
	eco.accrue_pearls(_today(), int(tackle.eco_bonuses().get("pearl_cap", 0)))
	_sync_tackle_visuals()

	pomodoro_panel.setup(save_data.get("settings", {}))
	task_panel.setup(save_data.get("tasks", []), int(save_data.get("tasks_completed", 0)), save_manager)

	Audio.init_audio(save_data["settings"])
	if not Audio.bgm_changed.is_connected(_on_audio_bgm_changed):
		Audio.bgm_changed.connect(_on_audio_bgm_changed)
	L10n.set_lang(String(save_data["settings"].get("lang", "zh")))
	if not L10n.changed.is_connected(_on_lang_changed):
		L10n.changed.connect(_on_lang_changed)
	SteamBridge.bind(save_data)
	_eval_achievements(false, false)
	DayCycle.set_mode(String(save_data["settings"].get("day_cycle", "auto")))
	_apply_weather(String(save_data["settings"].get("weather", "clear")))
	_setup_system_tray()
	_apply_l10n()
	_schedule_update_check()

	pomodoro_panel.focus_completed.connect(_on_focus_completed)
	pomodoro_panel.break_completed.connect(_on_break_completed)
	reward_popup.aquarium_requested.connect(func(): _goto_aquarium("tank"))
	pomodoro_panel.state_changed.connect(_on_timer_state_changed)
	pomodoro_panel.settings_changed.connect(_on_timer_settings_changed)
	pixel_world.cast_requested.connect(_on_cast_requested)
	task_panel.tasks_changed.connect(_on_tasks_changed)
	task_panel.task_completed.connect(_on_task_completed)
	task_panel.task_added.connect(func(_task: Dictionary): _save_now())
	task_panel.task_deleted.connect(func(_task_id: String): _save_now())
	tree_manager.growth_changed.connect(_on_tree_growth_changed)
	pomodoro_panel.timer_tick.connect(func(sec: int):
		_update_timer_chip()
		if pixel_world:
			var biting := pomodoro_panel.state == "focusing" and not pomodoro_panel.count_up and sec > 0 and sec <= 3
			pixel_world.set_bite_hint(biting)
	)
	aquarium_view.layout_changed.connect(_on_tank_layout_changed)
	aquarium_view.pearl_tapped.connect(_on_pearl_tapped)
	aquarium_view.shop_requested.connect(_open_shop)
	aquarium_view.report_requested.connect(_open_eco_report)
	aquarium_view.edit_mode_changed.connect(_on_tank_edit_mode_changed)
	aquarium_view.resized.connect(_sync_aqua_subtab)   # 布置途中转屏：宽窄变了，标签条跟着收 / 放
	shop.changed.connect(_on_shop_changed)

	_on_tree_growth_changed(tree_manager.growth_points)
	_update_stats()
	_render_collection()
	_refresh_aquarium()
	_save_now()

func _on_focus_completed() -> void:
	_check_day_rollover()
	save_data["pomodoro_completed"] = int(save_data.get("pomodoro_completed", 0)) + 1
	save_data["total_focus_sessions"] = int(save_data.get("total_focus_sessions", 0)) + 1
	var is_night := DayCycle.night >= 0.25
	var fish := fishing_manager.roll_reward({
		"total_sessions": int(save_data["total_focus_sessions"]),
		"rarity_mult": tackle.rarity_multipliers(is_night) if tackle else {}
	})
	save_data["fish_count"] = fishing_manager.get_fish_count()
	_record_first_caught(String(fish.get("id", "")))
	var focus_mins := pomodoro_panel.last_focus_seconds / 60
	daily_log.add_focus(_today(), focus_mins, String(fish.get("id", "")))

	# 生态缸：按专注分钟给贝壳；达成里程碑送装饰；条件满足的访客趁这次专注游进来
	var extras: Array = []
	var shells := eco.focus_reward(focus_mins)
	var tres := tackle.resolve_focus(focus_mins, is_night, _today(), _tackle_ctx()) if tackle else {}
	var bonus_shells := int(tres.get("extra_shells", 0))
	if bonus_shells > 0:
		eco.earn(bonus_shells)
	var total_shells := shells + bonus_shells
	if total_shells > 0:
		extras.append("+%d 贝壳" % total_shells)
	else:
		extras.append("专注满 5 分钟才会有贝壳哦")
	var extra_tree := int(tres.get("extra_tree_growth", 0))
	if extra_tree > 0:
		tree_manager.add_growth_point(extra_tree)
		save_data["tree_growth_points"] = tree_manager.growth_points
		save_data["tree_stage"] = tree_manager.pond_tree_stage()
		extras.append("冰美式咖啡渣生效：小树成长 +%d" % extra_tree)
	var salvage: Dictionary = tres.get("salvage", {})
	if not salvage.is_empty():
		var sitem: Dictionary = salvage["item"]
		if bool(salvage.get("is_new", false)):
			var bdesc := String(sitem.get("bonus_desc", ""))
			extras.append("捞到池底收藏「%s」%s" % [String(sitem.get("name", "")), "（%s）" % bdesc if bdesc != "" else ""])
		else:
			var dup := int(salvage.get("dup_shells", 0))
			if dup > 0:
				eco.earn(dup)
			extras.append("又捞到「%s」，折成 +%d 贝壳" % [String(sitem.get("name", "")), dup])
	for m in tres.get("milestones", []):
		extras.append("获得纪念收藏「%s」" % String((m as Dictionary).get("name", "")))
	if bool(tres.get("bait_exhausted", false)) and String(tres.get("bait_used", "")) != "":
		extras.append("「%s」已用完，已自动切回无饵" % String(tres["bait_used"]))
	var ctx := _eco_ctx()
	for gift in eco.grant_gifts(ctx):
		extras.append("里程碑赠礼：%s，已经摆进缸里" % String(gift.get("name", "")))
	for v in eco.arrive_visitors(eco.evaluate(ctx), _today()):
		extras.append("%s游进了你的缸！谢礼 +%d 贝壳" % [String(v.get("name", "")), int(v.get("gift", 0))])
	if tackle:
		for m in tackle.grant_milestones(_tackle_ctx(), _today()):
			extras.append("获得纪念收藏「%s」" % String((m as Dictionary).get("name", "")))
	eco.accrue_pearls(_today(), int(tackle.eco_bonuses().get("pearl_cap", 0)) if tackle else 0)
	_sync_tackle_visuals()

	var fcol := Color.from_string(String(fish.get("color", "#ea9642")), Color(0.92, 0.58, 0.26))
	pixel_world.play_catch_celebration(fcol, String(fish.get("rarity", "common")))
	for ach in _eval_achievements(is_night, String(save_data["settings"].get("weather", "clear")) == "rain"):
		extras.append("解锁成就「%s」" % SteamBridge.title_of(ach, L10n.lang))
	var first_catch := int(save_data["total_focus_sessions"]) == 1
	if in_mini:
		# 小窗里不弹完整奖励窗：冒一个 3 秒的气泡，展开时再补弹
		var shell_note := String(extras[0]) if not extras.is_empty() and String(extras[0]).begins_with("+") else ""
		mini_bar.show_toast("钓到「%s」%s" % [String(fish.get("name", "小鱼")), "\n" + shell_note if shell_note != "" else ""])
		_pending_rewards.append({"fish": fish, "extras": extras, "first_catch": first_catch})
	else:
		reward_popup.show_reward(fish, extras, first_catch)
	Audio.play_chime()
	get_tree().create_timer(0.28).timeout.connect(Audio.play_catch, CONNECT_ONE_SHOT)
	_request_attention()
	_refresh_aquarium()
	_render_collection()
	if shop and shop.visible:
		shop.refresh(_eco_ctx())
	if tackle_box and tackle_box.visible:
		tackle_box.refresh(_tackle_ctx())
	_save_now()

# 休息结束：以前是静默回到待机，窗口被挡住时根本不知道该回来了
func _on_break_completed() -> void:
	Audio.play_break_end()
	if pixel_world:
		pixel_world.mark_rested()
	_request_attention()

# 到点时窗口不在前台：让任务栏按钮闪烁（macOS 是 Dock 图标跳动）。
# 不抢焦点、不把窗口提到最前，不打断正在打字的人；不受静音影响——静音的人更需要它。
func _request_attention() -> void:
	if is_web or get_window().has_focus():
		return
	DisplayServer.window_request_attention(get_window().get_window_id())

func _record_first_caught(fish_id: String) -> void:
	if fish_id == "":
		return
	var first: Dictionary = save_data.get("first_caught", {})
	if not first.has(fish_id):
		first[fish_id] = save_manager.current_datetime().substr(0, 10)
		save_data["first_caught"] = first

func _on_task_completed(task: Dictionary) -> void:
	_check_day_rollover(String(task.get("id", "")))
	Audio.play_task_done()
	tree_manager.add_growth_point(1)
	save_data["tree_growth_points"] = tree_manager.growth_points
	save_data["tree_stage"] = tree_manager.pond_tree_stage()
	save_data["total_tasks_completed"] = int(save_data.get("total_tasks_completed", 0)) + 1
	daily_log.add_task(_today())
	if eco.task_reward(_today()) > 0:
		_flash_shells()
		if shop and shop.visible:
			shop.refresh(_eco_ctx())
	_save_now()

func _on_tasks_changed(tasks: Array) -> void:
	if String(save_data.get("date", "")) != _today():
		_check_day_rollover()
		return
	save_data["tasks"] = tasks
	save_data["tasks_completed"] = task_panel.get_tasks_completed_today()
	_save_now()

func _on_tree_growth_changed(growth_points: int) -> void:
	save_data["tree_growth_points"] = growth_points
	save_data["tree_stage"] = tree_manager.pond_tree_stage()
	if pixel_world:
		pixel_world.update_tree_visual(tree_manager.pond_tree_stage(), tree_manager.mature_count())
	if forest_view:
		forest_view.update_forest(tree_manager)
	# 树长大可能解锁沉木 / 苔藓球，商店开着就顺手刷新
	if shop and eco:
		shop.refresh(_eco_ctx())
	_update_stats()

func _make_room_tab(text: String, room_id: String, group: ButtonGroup, parent: Control) -> Button:
	var tab := Button.new()
	tab.text = text
	tab.toggle_mode = true
	tab.button_group = group
	tab.focus_mode = Control.FOCUS_NONE
	UITheme.style_chrome(tab, false, is_web)
	tab.toggled.connect(func(on: bool):
		if on:
			_switch_room(room_id)
	)
	parent.add_child(tab)
	room_tabs[room_id] = tab
	return tab

func _make_aqua_subtab(text: String, mode: String, group: ButtonGroup, parent: Control) -> Button:
	var tab := Button.new()
	tab.text = text
	tab.toggle_mode = true
	tab.button_group = group
	tab.focus_mode = Control.FOCUS_NONE
	UITheme.style_chrome(tab)
	tab.toggled.connect(func(on: bool):
		if not on:
			return
		# 不在水族馆时只记下子模式（例如布置中直接切去池塘，会回落到「鱼缸」），不要把缸显示出来
		if current_room == "aquarium":
			_set_aqua_submode(mode)
		else:
			aquarium_submode = mode
	)
	parent.add_child(tab)
	aqua_subtabs[mode] = tab
	return tab

func _switch_room(room: String) -> void:
	current_room = room
	_update_full_view_chip()
	if pixel_world:
		pixel_world.visible = room == "pond"
	if forest_view:
		forest_view.visible = room == "forest"
		if room == "forest":
			forest_view.update_forest(tree_manager)
	var in_aqua := room == "aquarium"
	_sync_aqua_subtab()
	if in_aqua:
		_set_aqua_submode(aquarium_submode)
		_maybe_show_eco_guide()
	else:
		if aquarium_view:
			aquarium_view.visible = false
		if catalog_view:
			catalog_view.visible = false

# 水族馆子标签条只在水族馆显示；手机竖屏布置时收起，把顶部让给布置工具条（「完成」退出后恢复）
func _sync_aqua_subtab() -> void:
	if aqua_subtab_panel == null:
		return
	var editing_narrow := aquarium_view != null and aquarium_view.edit_mode and aquarium_view.is_narrow()
	aqua_subtab_panel.visible = current_room == "aquarium" and not editing_narrow

func _set_aqua_submode(mode: String) -> void:
	aquarium_submode = mode
	var show_tank := mode != "catalog"
	if aquarium_view:
		aquarium_view.visible = show_tank
		if show_tank:
			_refresh_aquarium()
			aquarium_view.set_edit_mode(mode == "edit")
	if catalog_view:
		catalog_view.visible = not show_tank
		if not show_tank:
			_render_collection()

func _refresh_aquarium() -> void:
	if aquarium_view == null or eco == null:
		return
	eco.accrue_pearls(_today())
	eco_eval = eco.evaluate(_eco_ctx())
	aquarium_view.update_tank(eco, eco_eval, _eco_names(), _species_levels())
	_update_shells()

func _on_timer_state_changed(state: String) -> void:
	if state == "focusing":
		Audio.play_cast()
	if pixel_world:
		pixel_world.set_activity_state(state)
	_update_timer_chip()

func _on_timer_settings_changed(settings: Dictionary) -> void:
	save_data["settings"]["focus_minutes"] = int(settings.get("focus_minutes", save_data["settings"].get("focus_minutes", 25)))
	save_data["settings"]["break_minutes"] = int(settings.get("break_minutes", save_data["settings"].get("break_minutes", 5)))
	save_data["settings"]["count_up"] = bool(settings.get("count_up", save_data["settings"].get("count_up", false)))
	_save_now()

func _on_cast_requested() -> void:
	if pomodoro_panel:
		pomodoro_panel.start_focus()

func _on_mute_button_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_on_mute_toggled(not Audio.muted)
			mute_button.accept_event()

func _on_mute_toggled(muted: bool) -> void:
	_update_mute_icon(muted)
	save_data["settings"]["muted"] = muted
	Audio.set_muted(muted)
	_refresh_audio_window()
	_save_now()

func _on_audio_bgm_changed(_mode_id: String, _playing_id: String) -> void:
	_refresh_audio_window()

func _open_audio_window() -> void:
	if audio_window == null:
		_build_audio_window()
	if audio_window.visible:
		audio_window.hide()
		return
	_refresh_audio_window()
	audio_window.popup_centered()

func _build_audio_window() -> void:
	if audio_window != null:
		return
	var card := UICard.new()
	card.configure("声音与氛围", Vector2i(380, 520))
	add_child(card)
	audio_window = card

	_audio_mute_toggle = _make_setting_toggle("全部静音（右键喇叭也可一键切换）")
	_audio_mute_toggle.toggled.connect(func(on: bool): _on_mute_toggled(on))
	card.body.add_child(_audio_mute_toggle)

	card.body.add_child(HSeparator.new())

	# 天气氛围（晴朗 / 细雨）
	var weather_row := HBoxContainer.new()
	weather_row.add_theme_constant_override("separation", 6)
	card.body.add_child(weather_row)
	var weather_lbl := Label.new()
	weather_lbl.text = "天气"
	weather_lbl.custom_minimum_size = Vector2(44, 0)
	weather_lbl.add_theme_color_override("font_color", UITheme.INK)
	weather_row.add_child(weather_lbl)
	_audio_weather_buttons.clear()
	for pair in [["clear", "晴朗"], ["rain", "细雨"]]:
		var wid: String = pair[0]
		var wbtn := Button.new()
		wbtn.text = String(pair[1])
		wbtn.focus_mode = Control.FOCUS_NONE
		wbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wbtn.pressed.connect(func(): _set_weather(wid))
		weather_row.add_child(wbtn)
		_audio_weather_buttons[wid] = wbtn

	# 环境白噪音（真实自然录音，无刺耳冒泡声）
	var amb_row := HBoxContainer.new()
	amb_row.add_theme_constant_override("separation", 4)
	card.body.add_child(amb_row)
	var amb_lbl := Label.new()
	amb_lbl.text = "环境"
	amb_lbl.custom_minimum_size = Vector2(44, 0)
	amb_lbl.add_theme_color_override("font_color", UITheme.INK)
	amb_row.add_child(amb_lbl)
	_audio_ambient_buttons.clear()
	var amb_opts := [["off", "关闭"], ["water", "流水"], ["rain", "细雨"], ["night", "虫鸣"]]
	for pair in amb_opts:
		var aid: String = pair[0]
		var abtn := Button.new()
		abtn.text = String(pair[1])
		abtn.focus_mode = Control.FOCUS_NONE
		abtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		abtn.pressed.connect(func():
			save_data["settings"]["ambient_id"] = aid
			Audio.set_ambient(aid)
			_refresh_audio_window()
			_save_now()
		)
		amb_row.add_child(abtn)
		_audio_ambient_buttons[aid] = abtn

	card.body.add_child(HSeparator.new())

	var bgm_header := HBoxContainer.new()
	bgm_header.add_theme_constant_override("separation", 8)
	card.body.add_child(bgm_header)

	var bgm_title := Label.new()
	bgm_title.text = "背景纯音乐"
	bgm_title.add_theme_font_size_override("font_size", 14)
	bgm_title.add_theme_color_override("font_color", UITheme.INK)
	bgm_header.add_child(bgm_title)

	_audio_status_label = Label.new()
	_audio_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_audio_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_audio_status_label.add_theme_font_size_override("font_size", 12)
	_audio_status_label.add_theme_color_override("font_color", UITheme.INK_SOFT)
	bgm_header.add_child(_audio_status_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.body.add_child(scroll)

	var track_list := VBoxContainer.new()
	track_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_list.add_theme_constant_override("separation", 6)
	scroll.add_child(track_list)

	_audio_track_buttons.clear()
	_add_audio_track_button(track_list, "off", "关闭（仅环境水声）", "")
	_add_audio_track_button(track_list, "shuffle", "随机轮播", "播完自动切下一首")
	for t in Audio.BGM_TRACKS:
		_add_audio_track_button(track_list, String(t["id"]), String(t["name"]), String(t["desc"]))

	card.body.add_child(HSeparator.new())

	var vol_title := Label.new()
	vol_title.text = "独立音量"
	vol_title.add_theme_font_size_override("font_size", 14)
	vol_title.add_theme_color_override("font_color", UITheme.INK)
	card.body.add_child(vol_title)

	_audio_sliders.clear()
	_add_volume_row(card.body, "bgm_volume", "音乐", func(v: float):
		save_data["settings"]["bgm_volume"] = v
		Audio.set_bgm_volume(v)
	)
	_add_volume_row(card.body, "ambient_volume", "环境", func(v: float):
		save_data["settings"]["ambient_volume"] = v
		Audio.set_ambient_volume(v)
	)
	_add_volume_row(card.body, "sfx_volume", "音效", func(v: float):
		save_data["settings"]["sfx_volume"] = v
		Audio.set_sfx_volume(v)
	)

func _add_audio_track_button(parent: VBoxContainer, id: String, title_text: String, desc_text: String) -> void:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 32)
	btn.pressed.connect(func():
		save_data["settings"]["bgm_id"] = id
		Audio.set_bgm(id)
		_refresh_audio_window()
		_save_now()
	)
	parent.add_child(btn)
	_audio_track_buttons[id] = {"button": btn, "title": title_text, "desc": desc_text}

func _add_volume_row(parent: VBoxContainer, key: String, label_text: String, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(36, 0)
	lbl.add_theme_color_override("font_color", UITheme.INK_SOFT)
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.focus_mode = Control.FOCUS_NONE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)

	var pct := Label.new()
	pct.custom_minimum_size = Vector2(38, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.add_theme_color_override("font_color", UITheme.INK_SOFT)
	row.add_child(pct)

	slider.value_changed.connect(func(val: float):
		pct.text = "%d%%" % int(round(val))
		on_change.call(val / 100.0)
	)
	slider.drag_ended.connect(func(_changed: bool): _save_now())
	_audio_sliders[key] = {"slider": slider, "pct": pct}

func _apply_weather(w: String) -> void:
	var mode := "rain" if w == "rain" else "clear"
	if pixel_world:
		pixel_world.set_weather(mode)
	if forest_view:
		forest_view.set_weather(mode)

func _set_weather(w: String) -> void:
	var mode := "rain" if w == "rain" else "clear"
	save_data["settings"]["weather"] = mode
	_apply_weather(mode)
	# 切到细雨时若环境音未关闭，贴心自动切到窗外细雨；切回晴朗时恢复流水（之后仍可自由混搭）
	if Audio.ambient_id != "off":
		var next_amb := "rain" if mode == "rain" else ("water" if Audio.ambient_id == "rain" else Audio.ambient_id)
		if next_amb != Audio.ambient_id:
			save_data["settings"]["ambient_id"] = next_amb
			Audio.set_ambient(next_amb)
	_refresh_audio_window()
	_save_now()

func _refresh_audio_window() -> void:
	if audio_window == null:
		return
	if _audio_mute_toggle:
		_audio_mute_toggle.set_pressed_no_signal(Audio.muted)

	var cur_weather := String(save_data["settings"].get("weather", "clear"))
	for wid in _audio_weather_buttons.keys():
		var wb: Button = _audio_weather_buttons[wid]
		if String(wid) == cur_weather:
			UITheme.style_primary(wb)
		else:
			UITheme.style_ghost(wb)

	for aid in _audio_ambient_buttons.keys():
		var ab: Button = _audio_ambient_buttons[aid]
		if String(aid) == Audio.ambient_id:
			UITheme.style_primary(ab)
		else:
			UITheme.style_ghost(ab)

	var any_bgm := Audio.has_any_bgm()
	if _audio_status_label:
		if Audio.muted:
			_audio_status_label.text = "已静音"
		elif not any_bgm:
			_audio_status_label.text = "待放入纯音乐文件"
		elif Audio.bgm_id == "off":
			_audio_status_label.text = "仅环境水声"
		elif Audio.get_playing_bgm_id() != "":
			_audio_status_label.text = "播放中 · %s" % Audio.get_track_name(Audio.get_playing_bgm_id())
		else:
			_audio_status_label.text = "音量已调至 0%"

	for id in _audio_track_buttons.keys():
		var info: Dictionary = _audio_track_buttons[id]
		var btn: Button = info["button"]
		var title_text: String = info["title"]
		var desc_text: String = info["desc"]
		var ready := true
		if id == "shuffle":
			ready = any_bgm
		elif id != "off":
			ready = Audio.is_track_ready(id)
		btn.disabled = not ready
		var selected: bool = (Audio.bgm_id == String(id))
		var suffix := "" if ready else "（待导入）"
		if desc_text != "" and ready:
			btn.text = "%s  ·  %s" % [title_text, desc_text]
		else:
			btn.text = title_text + suffix
		if selected and ready:
			UITheme.style_primary(btn)
		else:
			UITheme.style_ghost(btn)

	var vols := {
		"bgm_volume": Audio.bgm_volume,
		"ambient_volume": Audio.ambient_volume,
		"sfx_volume": Audio.sfx_volume,
	}
	for key in vols.keys():
		if _audio_sliders.has(key):
			var entry: Dictionary = _audio_sliders[key]
			var s: HSlider = entry["slider"]
			var p: Label = entry["pct"]
			var v := roundf(float(vols[key]) * 100.0)
			s.set_value_no_signal(v)
			p.text = "%d%%" % int(v)

func _update_mute_icon(muted: bool) -> void:
	if mute_button:
		mute_button.icon = ICON_SPEAKER_OFF if muted else ICON_SPEAKER_ON

func _on_always_on_top_toggled(enabled: bool) -> void:
	_update_pin_icon(enabled)
	save_data["settings"]["always_on_top"] = enabled
	_apply_window_settings()
	_save_now()

# 置顶用颜色区分：未置顶=灰图钉，已置顶=彩色红图钉（点亮）
func _update_pin_icon(pinned: bool) -> void:
	if always_on_top_button:
		always_on_top_button.icon = ICON_PIN_ON if pinned else ICON_PIN_OFF

func _apply_window_settings() -> void:
	if is_web:
		return
	get_window().always_on_top = bool(save_data["settings"].get("always_on_top", false))

func _on_title_bar_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging_window = event.pressed
		if event.pressed:
			_drag_anchor = DisplayServer.mouse_get_position() - get_window().position
	elif event is InputEventMouseMotion and _dragging_window:
		get_window().position = _clamp_window_to_screen(DisplayServer.mouse_get_position() - _drag_anchor)

# 按窗口中心最近的物理屏幕可用区约束，避免异形多屏合并外接矩形产生无显示器死区。
func _clamp_window_to_screen(pos: Vector2i) -> Vector2i:
	var win := get_window()
	var area := _nearest_usable_rect(pos, win.size)
	var max_x := area.position.x + area.size.x - win.size.x
	var max_y := area.position.y + area.size.y - win.size.y
	pos.x = clampi(pos.x, area.position.x, maxi(area.position.x, max_x))
	pos.y = clampi(pos.y, area.position.y, maxi(area.position.y, max_y))
	return pos

func _nearest_usable_rect(pos: Vector2i, win_size: Vector2i) -> Rect2i:
	var center := pos + win_size / 2
	var best := DisplayServer.screen_get_usable_rect(0)
	var best_d2 := INF
	for i in range(DisplayServer.get_screen_count()):
		var r := DisplayServer.screen_get_usable_rect(i)
		if r.has_point(center):
			return r
		var cx := clampi(center.x, r.position.x, r.end.x)
		var cy := clampi(center.y, r.position.y, r.end.y)
		var d2 := float((center.x - cx) * (center.x - cx) + (center.y - cy) * (center.y - cy))
		if d2 < best_d2:
			best_d2 = d2
			best = r
	return best

func _is_rect_on_any_screen(rect: Rect2i) -> bool:
	for i in range(DisplayServer.get_screen_count()):
		if DisplayServer.screen_get_usable_rect(i).encloses(rect):
			return true
	return false

func _virtual_usable_rect() -> Rect2i:
	var rect := DisplayServer.screen_get_usable_rect(0)
	for i in range(1, DisplayServer.get_screen_count()):
		rect = rect.merge(DisplayServer.screen_get_usable_rect(i))
	return rect

# ================= 窗口缩放 =================

func _build_resize_handles() -> void:
	if is_web:
		return
	var right := _make_resize_handle(Vector2i(1, 0), Control.CURSOR_HSIZE)
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.anchor_bottom = 1.0
	right.offset_left = -RESIZE_BAND
	var bottom := _make_resize_handle(Vector2i(0, 1), Control.CURSOR_VSIZE)
	bottom.anchor_top = 1.0
	bottom.anchor_right = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_top = -RESIZE_BAND
	# 右下角：带三道斜纹的小手柄，看得出这里能拖
	var grip := _make_resize_handle(Vector2i(1, 1), Control.CURSOR_FDIAGSIZE)
	grip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grip.offset_left = -RESIZE_GRIP
	grip.offset_top = -RESIZE_GRIP
	grip.draw.connect(func():
		var c := Color(UITheme.INK_FAINT, 0.8)
		for i in range(3):
			var d := 4.0 + i * 4.0
			grip.draw_line(Vector2(RESIZE_GRIP - d, RESIZE_GRIP - 2.0), Vector2(RESIZE_GRIP - 2.0, RESIZE_GRIP - d), c, 1.0)
	)

func _make_resize_handle(dir: Vector2i, cursor: Control.CursorShape) -> Control:
	var handle := Control.new()
	handle.mouse_filter = Control.MOUSE_FILTER_STOP
	handle.mouse_default_cursor_shape = cursor
	handle.gui_input.connect(_on_resize_input.bind(dir))
	add_child(handle)
	_resize_handles.append(handle)
	return handle

func _on_resize_input(event: InputEvent, dir: Vector2i) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_resizing = event.pressed
		if event.pressed:
			_resize_dir = dir
			_resize_anchor = DisplayServer.mouse_get_position()
			_resize_start_size = get_window().size
		else:
			_remember_window_size()
	elif event is InputEventMouseMotion and _resizing:
		var delta := DisplayServer.mouse_get_position() - _resize_anchor
		var target := _resize_start_size + Vector2i(delta.x * _resize_dir.x, delta.y * _resize_dir.y)
		get_window().size = _clamp_window_size(target)

# 不小于设计尺寸，也不超出桌面：窗口右下角最多拉到所在桌面区域的边上
func _clamp_window_size(target: Vector2i) -> Vector2i:
	var win := get_window()
	var area := _virtual_usable_rect()
	var max_size := (area.end - win.position).max(win.min_size)
	return target.clamp(win.min_size, max_size)

func _remember_window_size() -> void:
	var s := get_window().size
	save_data["settings"]["window_size"] = [s.x, s.y]
	_save_now()

func _restore_window_size() -> void:
	if is_web:
		return
	var saved: Variant = save_data["settings"].get("window_size", [])
	if typeof(saved) != TYPE_ARRAY or saved.size() != 2:
		return
	var win := get_window()
	var area := DisplayServer.screen_get_usable_rect(win.current_screen)
	var target := Vector2i(int(saved[0]), int(saved[1])).clamp(win.min_size, area.size.max(win.min_size))
	if target == win.size:
		return
	win.size = target
	win.move_to_center()

func _on_minimize_pressed() -> void:
	get_window().mode = Window.MODE_MINIMIZED

func _on_close_pressed() -> void:
	_save_now()
	get_tree().quit()

# ================= 角落小窗 =================

func _build_mini_bar() -> void:
	if is_web:
		return
	mini_bar = MiniBar.new()
	mini_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mini_bar.visible = false
	add_child(mini_bar)
	mini_bar.bind(pomodoro_panel)
	mini_bar.expand_requested.connect(_exit_mini)
	mini_bar.gui_input.connect(_on_mini_bar_input)

# 进小窗：记下完整窗口的位置，收起完整界面，缩成小窗贴到屏幕角落并置顶。
# at_startup：上次在小窗里关掉、这次启动直接进小窗——此时窗口是刚居中的，不能把它当成完整窗口的位置记下来。
func _enter_mini(at_startup := false) -> void:
	if is_web or in_mini or mini_bar == null:
		return
	var win := get_window()
	var mini: Dictionary = save_data["settings"]["mini"]
	if not at_startup:
		mini["full_pos"] = [win.position.x, win.position.y]
	in_mini = true
	_close_cards()
	# 正在逛朋友的缸：那层会盖住小窗，先退出来（进小窗期间不要补弹新手引导）
	if visit_layer and visit_layer.visible:
		_close_visit(false, false)
	root_box.visible = false
	for h in _resize_handles:
		h.visible = false
	mini_bar.visible = true
	# 内容按 1:1 画：不改设计尺寸的话，300×84 的窗口会把 640×520 的内容整个缩到看不清
	win.min_size = MiniBar.SIZE
	win.content_scale_size = MiniBar.SIZE
	win.size = MiniBar.SIZE
	win.position = _mini_position()
	win.always_on_top = true
	mini["on"] = true
	_save_now()

func _exit_mini() -> void:
	if not in_mini:
		return
	var win := get_window()
	var mini: Dictionary = save_data["settings"]["mini"]
	in_mini = false
	mini_bar.visible = false
	root_box.visible = true
	for h in _resize_handles:
		h.visible = true
	win.content_scale_size = FULL_DESIGN_SIZE
	win.min_size = FULL_DESIGN_SIZE
	var saved: Variant = save_data["settings"].get("window_size", [])
	var target := FULL_DESIGN_SIZE
	if typeof(saved) == TYPE_ARRAY and saved.size() == 2:
		target = Vector2i(int(saved[0]), int(saved[1]))
	var area := _virtual_usable_rect()
	win.size = target.clamp(FULL_DESIGN_SIZE, area.size.max(FULL_DESIGN_SIZE))
	var full_pos: Variant = mini.get("full_pos", [])
	if typeof(full_pos) == TYPE_ARRAY and full_pos.size() == 2:
		win.position = _clamp_window_to_screen(Vector2i(int(full_pos[0]), int(full_pos[1])))
	else:
		win.move_to_center()
	_apply_window_settings()   # 置顶恢复成进小窗前的设置
	mini["on"] = false
	_save_now()
	if not _pending_rewards.is_empty():
		call_deferred("_show_pending_rewards")
	elif _intro_pending:
		_intro_pending = false
		_maybe_show_intro()

# 小窗位置：上次拖到哪就回哪（还在桌面内的话）；第一次进小窗贴到当前屏幕可用区域的右下角（避开任务栏）
func _mini_position() -> Vector2i:
	var saved: Variant = save_data["settings"]["mini"].get("pos", [])
	if typeof(saved) == TYPE_ARRAY and saved.size() == 2:
		var p := Vector2i(int(saved[0]), int(saved[1]))
		if _is_rect_on_any_screen(Rect2i(p, MiniBar.SIZE)):
			return p
	var area := DisplayServer.screen_get_usable_rect(get_window().current_screen)
	return area.end - MiniBar.SIZE - Vector2i(MINI_MARGIN, MINI_MARGIN)

# 小窗整条都能拖（按钮除外），松手记住位置；双击展开
func _on_mini_bar_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
		_dragging_window = false
		_exit_mini()
		return
	_on_title_bar_input(event)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and in_mini:
		var p := get_window().position
		save_data["settings"]["mini"]["pos"] = [p.x, p.y]
		_save_now()

# 进小窗前收起所有弹出的卡片（含任务面板里的完整代办 / 编辑窗）：嵌入式子窗口放不进 300×84 的小窗
func _close_cards() -> void:
	for c in find_children("*", "Window", true, false):
		if c.visible:
			c.hide()

# 展开时补弹小窗期间的收获：最后一条的完整奖励；钓了不止一次时，合并期间全部赠礼 / 访客与首次钓获标记
func _show_pending_rewards() -> void:
	if _pending_rewards.is_empty():
		return
	var last: Dictionary = _pending_rewards.back()
	var extras: Array = (last["extras"] as Array).duplicate()
	var any_first := false
	for r in _pending_rewards:
		if bool(r.get("first_catch", false)):
			any_first = true
	if _pending_rewards.size() > 1:
		var names: Array = []
		var earlier_specials: Array = []
		for i in range(_pending_rewards.size()):
			var r: Dictionary = _pending_rewards[i]
			names.append(String((r["fish"] as Dictionary).get("name", "")))
			if i < _pending_rewards.size() - 1:
				for line in (r["extras"] as Array):
					var s := String(line)
					if not s.begins_with("+") and not s.begins_with("专注满"):
						earlier_specials.append(s)
		for s in earlier_specials:
			if not extras.has(s):
				extras.append(s)
		extras.insert(0, "小窗期间一共钓到 %d 条：%s" % [names.size(), "、".join(names)])
	_pending_rewards.clear()
	reward_popup.show_reward(last["fish"], extras, any_first)

# 图鉴已并入水族馆：作为缸内「图鉴」子标签的内容，铺在场景区里。
func _build_catalog_view() -> void:
	if catalog_view != null:
		return
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", UITheme.card_style())
	panel.visible = false
	scene_area.add_child(panel)
	catalog_view = panel

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	# 上边距避开悬浮在场景区右上角的「鱼缸 / 图鉴」子标签条
	margin.add_theme_constant_override("margin_top", 52)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)

	var cat_col := VBoxContainer.new()
	cat_col.add_theme_constant_override("separation", 8)
	cat_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cat_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(cat_col)

	catalog_tab_bar = SegmentedControl.new()
	catalog_tab_bar.setup(["鱼类", "访客", "收藏"])
	catalog_tab_bar.changed.connect(func(i: int):
		var keys := ["fish", "visitors", "collectibles"]
		catalog_section = keys[clampi(i, 0, keys.size() - 1)]
		_render_collection()
	)
	cat_col.add_child(catalog_tab_bar)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cat_col.add_child(scroll)

	collection_list = VBoxContainer.new()
	collection_list.add_theme_constant_override("separation", 6)
	collection_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(collection_list)

func _open_help_window() -> void:
	if help_window == null:
		_build_help_window()
	help_window.popup_centered()

func _build_help_window() -> void:
	if help_window != null:
		return
	var card := UICard.new()
	card.configure("玩法说明", Vector2i(440, 470))
	add_child(card)
	help_window = card

	# 新版本提示条：平时隐藏，查到新版时显示「有新版本 vX：说明 [去下载]」
	update_banner = PanelContainer.new()
	update_banner.add_theme_stylebox_override("panel", UITheme.chip_style())
	update_banner.visible = false
	card.body.add_child(update_banner)
	var banner_row := HBoxContainer.new()
	banner_row.add_theme_constant_override("separation", 8)
	update_banner.add_child(banner_row)
	update_label = Label.new()
	update_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	update_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	update_label.add_theme_color_override("font_color", UITheme.INK_ON_CHROME)
	banner_row.add_child(update_label)
	var get_button := Button.new()
	get_button.text = "去下载"
	get_button.focus_mode = Control.FOCUS_NONE
	UITheme.style_primary(get_button)
	get_button.pressed.connect(func():
		var latest: Dictionary = save_data["update"].get("latest", {})
		OS.shell_open(String(latest.get("url", UpdateCheck.DEFAULT_PAGE)))
	)
	banner_row.add_child(get_button)

	var intro := Label.new()
	intro.text = "工位池塘，慢慢养成一天。"
	intro.add_theme_font_size_override("font_size", 15)
	intro.add_theme_color_override("font_color", UITheme.INK)
	card.body.add_child(intro)

	var tips := [
		"点击池塘水面，或按“甩杆”，开始一次专注。",
		"专注和休息时间可以在左侧直接调整，开始后会锁定。",
		"钓竿右上角可切换“倒计时 / 正计时”：正计时从 0 往上数，想停时点“收竿”，满 1 分钟就有收获。",
		"专注完成会自动钓获奖励，并进入休息倒计时。",
		"写下今日任务，完成任务会让森林里多长一棵树。",
		"专注（满 5 分钟）和完成任务都会得到贝壳，顶栏点贝壳就能逛商店。",
		"水族馆点“布置”：把买来的水草、石头、装饰拖进缸里，上下拖改前后。",
		"缸里的氧气、水质、美观决定生态星级；星级越高，解锁越多，还会引来访客。",
		"点水面喂鱼，点鱼看它是谁；缸里冒出的珍珠泡泡，点一下收集贝壳。",
		"“全屏”收起下方控制台，让场景占满屏幕（水族馆在右上角，池塘 / 森林在右下角）。",
	]
	tips.append("池塘、森林和水族馆跟着本地时间换天色：清晨、白天、黄昏、夜晚。只改画面，什么时候来都能收集到一样多的东西。")
	if not is_web:
		tips.append("拖动窗口的右边、下边或右下角可以调整窗口大小，下次打开会记住。")
		tips.append("顶栏「小窗」把池塘缩成屏幕角落的一条，自动置顶；拖动可以挪位置，点「展开」或双击回来。")
		tips.append("到点时窗口不在前台，任务栏按钮会闪一下；休息结束也会轻轻响一声。")
	# 条目多了，手机竖屏（卡片限高 560）放不下，交给滚动容器
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for tip in tips:
		var label := Label.new()
		label.text = "·  %s" % tip
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_color_override("font_color", UITheme.INK_SOFT)
		list.add_child(label)
	_build_settings_section(list)

# 玩法说明底部的两个小设置
func _build_settings_section(list: VBoxContainer) -> void:
	list.add_child(HSeparator.new())
	var title := Label.new()
	title.text = "设置"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", UITheme.INK)
	list.add_child(title)

	var day_toggle := _make_setting_toggle("昼夜跟随本地时间（关掉就一直是白天）")
	day_toggle.set_pressed_no_signal(String(save_data["settings"].get("day_cycle", "auto")) == "auto")
	day_toggle.toggled.connect(func(on: bool):
		save_data["settings"]["day_cycle"] = "auto" if on else "day"
		DayCycle.set_mode(save_data["settings"]["day_cycle"])
		_save_now()
	)
	list.add_child(day_toggle)

	# 界面语言（简体中文 / English / 日本語）
	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 6)
	list.add_child(lang_row)
	var lang_lbl := Label.new()
	lang_lbl.text = L10n.t("语言")
	lang_lbl.custom_minimum_size = Vector2(48, 0)
	lang_lbl.add_theme_color_override("font_color", UITheme.INK_SOFT)
	lang_row.add_child(lang_lbl)
	_lang_buttons.clear()
	for entry in L10n.LANGS:
		var code: String = entry["id"]
		var lb := Button.new()
		lb.text = String(entry["name"])
		lb.focus_mode = Control.FOCUS_NONE
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.pressed.connect(func():
			save_data["settings"]["lang"] = code
			L10n.set_lang(code)
			_save_now()
		)
		lang_row.add_child(lb)
		_lang_buttons[code] = lb
	_refresh_lang_buttons()

	if not is_web and not is_steam:
		var update_toggle := _make_setting_toggle("启动时检查新版本（只读取一个版本号文件，不上传任何数据）")
		update_toggle.set_pressed_no_signal(bool(save_data["settings"].get("update_check", true)))
		update_toggle.toggled.connect(func(on: bool):
			save_data["settings"]["update_check"] = on
			_save_now()
			_refresh_update_badge()
		)
		list.add_child(update_toggle)

func _make_setting_toggle(text: String) -> CheckButton:
	var t := CheckButton.new()
	t.text = text
	t.focus_mode = Control.FOCUS_NONE
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.add_theme_color_override(key, UITheme.INK_SOFT)
	return t

# ================= 新版本提示（桌面版） =================

# 每天最多查一次，启动后 10 秒再查，不拖慢启动；查不到（离线 / 超时 / 文件不在）就静默，下次启动再试
func _schedule_update_check() -> void:
	if is_web or is_steam:
		return
	_refresh_update_badge()
	if not bool(save_data["settings"].get("update_check", true)):
		return
	# 无头运行（测试 / CI）不联网
	if DisplayServer.get_name() == "headless":
		return
	if String(save_data["update"].get("last_check", "")) == _today():
		return
	get_tree().create_timer(10.0).timeout.connect(_check_update, CONNECT_ONE_SHOT)

func _check_update() -> void:
	if _update_http != null or not bool(save_data["settings"].get("update_check", true)):
		return
	_update_http = HTTPRequest.new()
	_update_http.timeout = 5.0
	add_child(_update_http)
	_update_http.request_completed.connect(_on_update_response)
	if _update_http.request(UpdateCheck.URL) != OK:
		_update_http.queue_free()
		_update_http = null

func _on_update_response(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_update_http.queue_free()
	_update_http = null
	if result != HTTPRequest.RESULT_SUCCESS:
		return
	if code == 404:
		save_data["update"]["last_check"] = _today()
		save_data["update"]["latest"] = {}
		_save_now()
		_refresh_update_badge()
		return
	if code != 200:
		return
	var latest := UpdateCheck.parse_latest(body.get_string_from_utf8())
	if latest.is_empty():
		return
	save_data["update"]["last_check"] = _today()
	if UpdateCheck.is_newer(String(latest["version"]), UpdateCheck.current_version()):
		save_data["update"]["latest"] = latest
	else:
		save_data["update"]["latest"] = {}
	_save_now()
	_refresh_update_badge()

# 小点和提示条只在「确实有更新的版本、且没关掉检查」时出现；装了新版以后自动消失
func _refresh_update_badge() -> void:
	var latest: Dictionary = save_data["update"].get("latest", {})
	var has_update := not is_web and not is_steam and bool(save_data["settings"].get("update_check", true)) \
		and UpdateCheck.is_newer(String(latest.get("version", "")), UpdateCheck.current_version())
	if update_dot:
		update_dot.visible = has_update
	if help_button:
		help_button.tooltip_text = "有新版本 v%s，点开看看" % String(latest.get("version", "")) if has_update else "查看玩法说明"
	if update_banner:
		update_banner.visible = has_update
		if has_update:
			var notes := String(latest.get("notes", ""))
			update_label.text = "有新版本 v%s%s" % [String(latest["version"]), "：" + notes if notes != "" else ""]

func _open_ledger_window() -> void:
	if ledger_window == null:
		_build_ledger_window()
	_render_ledger()
	ledger_window.popup_centered()

func _build_ledger_window() -> void:
	if ledger_window != null:
		return
	var card := UICard.new()
	card.configure("成长档案", Vector2i(360, 440))
	add_child(card)
	ledger_window = card

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.body.add_child(scroll)

	ledger_body = VBoxContainer.new()
	ledger_body.add_theme_constant_override("separation", 8)
	ledger_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(ledger_body)

func _render_ledger() -> void:
	if ledger_body == null:
		return
	for child in ledger_body.get_children():
		child.queue_free()

	# —— 累计成长（只增不减）——
	var caught_species := 0
	for value in fishing_manager.get_fish_count().values():
		if int(value) > 0:
			caught_species += 1
	var total_species := fishing_manager.get_fish_data().size()
	var stat_lines := [
		"累计专注  %d 次" % int(save_data.get("total_focus_sessions", 0)),
		"累计完成  %d 个任务" % int(save_data.get("total_tasks_completed", 0)),
		"活跃天数  %d 天" % int(save_data.get("active_days", 1)),
		"已集鱼种  %d / %d" % [caught_species, total_species],
	]
	for line in stat_lines:
		var label := Label.new()
		label.text = line
		label.add_theme_font_size_override("font_size", 15)
		label.add_theme_color_override("font_color", UITheme.INK)
		ledger_body.add_child(label)

	var note := Label.new()
	note.text = "这些只会往上走，漏了哪天也不会清零。"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", UITheme.INK_FAINT)
	ledger_body.add_child(note)

	ledger_body.add_child(HSeparator.new())
	_render_daily_section()

	var sep := HSeparator.new()
	ledger_body.add_child(sep)

	# —— 生态缸 ——
	var eco_title := Label.new()
	eco_title.text = "生态缸"
	eco_title.add_theme_font_size_override("font_size", 15)
	eco_title.add_theme_color_override("font_color", UITheme.INK)
	ledger_body.add_child(eco_title)

	var seen := 0
	for v in eco.visitors:
		if eco.visitor_seen(String(v["id"])):
			seen += 1
	var eco_lines := [
		"贝壳  %d（累计获得 %d）" % [eco.shells(), int(eco.state.get("shells_earned", 0))],
		"鱼缸  %s · 住得下 %d 条" % [String(eco.level_info(eco.tank_level()).get("name", "")), eco.capacity()],
		"生态  当前 %d 星 · 历史最佳 %d 星" % [int(eco_eval.get("stars", 0)), int(eco.state.get("best_stars", 0))],
		"访客  来过 %d / %d 位" % [seen, eco.visitors.size()],
	]
	for line in eco_lines:
		var label := Label.new()
		label.text = line
		label.add_theme_color_override("font_color", UITheme.INK_SOFT)
		ledger_body.add_child(label)

	var go := Button.new()
	go.text = "去布置水缸"
	go.focus_mode = Control.FOCUS_NONE
	UITheme.style_primary(go)
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	go.pressed.connect(func():
		ledger_window.hide()
		_goto_aquarium("edit")
	)
	ledger_body.add_child(go)

	# —— 成就进度（同步 Steam 成就体系）——
	ledger_body.add_child(HSeparator.new())
	var ach_title := Label.new()
	ach_title.text = "%s  %d / %d" % [L10n.t("成就"), SteamBridge.unlocked_count(), SteamBridge.total_count()]
	ach_title.add_theme_font_size_override("font_size", 15)
	ach_title.add_theme_color_override("font_color", UITheme.INK)
	ledger_body.add_child(ach_title)
	for ach in SteamBridge.ACHIEVEMENTS:
		var aid := String(ach["id"])
		var got := SteamBridge.is_unlocked(aid)
		var row := Label.new()
		var mark := "★" if got else "☆"
		row.text = "%s  %s — %s" % [mark, SteamBridge.title_of(ach, L10n.lang), SteamBridge.desc_of(ach, L10n.lang)]
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_theme_font_size_override("font_size", 12)
		row.add_theme_color_override("font_color", UITheme.INK if got else UITheme.INK_FAINT)
		ledger_body.add_child(row)

# 档案里的「最近 14 天」与本周合计（每日记录从 v0.7 开始，之前的日子留白）
func _render_daily_section() -> void:
	var title := Label.new()
	title.text = "最近 14 天"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", UITheme.INK)
	ledger_body.add_child(title)

	var today := _today()
	var rows := daily_log.recent(today, 14)
	var chart := DailyChart.new()
	chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chart.set_rows(rows)
	ledger_body.add_child(chart)

	var detail := Label.new()
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 12)
	detail.add_theme_color_override("font_color", UITheme.INK_SOFT)
	detail.text = DailyChart.describe(rows[rows.size() - 1])
	ledger_body.add_child(detail)
	chart.day_selected.connect(func(row: Dictionary): detail.text = DailyChart.describe(row))

	var week := daily_log.week_totals(today)
	var week_label := Label.new()
	week_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	week_label.add_theme_color_override("font_color", UITheme.INK_SOFT)
	week_label.text = "本周  专注 %d 分钟 · 完成 %d 个任务 · 钓到 %d 条鱼" % [int(week["m"]), int(week["t"]), int(week["fish"])]
	ledger_body.add_child(week_label)

	# 记录满 14 天以后就不用再解释了
	var parts := daily_log.since.split("-")
	if parts.size() == 3 and not bool(rows[0]["recorded"]):
		var since_note := Label.new()
		since_note.text = "从 %d月%d日 开始记录，之前的日子没有按天的数据。" % [int(parts[1]), int(parts[2])]
		since_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		since_note.add_theme_font_size_override("font_size", 12)
		since_note.add_theme_color_override("font_color", UITheme.INK_FAINT)
		ledger_body.add_child(since_note)

func _render_collection() -> void:
	if collection_list == null or fishing_manager == null or eco == null:
		return
	for child in collection_list.get_children():
		child.queue_free()
	var counts := fishing_manager.get_fish_count()
	var caught := 0
	for fish in fishing_manager.get_fish_data():
		if int(counts.get(String(fish.get("id", "")), 0)) > 0:
			caught += 1
	var seen := 0
	for v in eco.visitors:
		if eco.visitor_seen(String(v["id"])):
			seen += 1
	if catalog_section == "visitors":
		_render_visitor_catalog(seen)
		return
	if catalog_section == "collectibles":
		_render_collectible_catalog()
		return
	collection_list.add_child(_catalog_header("鱼  %d / %d 种" % [caught, fishing_manager.get_fish_data().size()], "同一种鱼钓得越多等级越高，缸里的它也越大"))

	for fish in fishing_manager.get_fish_data():
		var fish_id := String(fish.get("id", ""))
		var count := int(counts.get(fish_id, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		collection_list.add_child(row)

		var icon := TankIcon.new().setup("fish", fish_id, count == 0, EcoTank.species_level(count))
		icon.custom_minimum_size = Vector2(46, 34)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(icon)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)

		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 8)
		col.add_child(top_row)

		var name_label := Label.new()
		name_label.text = String(fish.get("name", "神秘小鱼")) if count > 0 else "未知钓获"
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.add_theme_color_override("font_color", UITheme.INK if count > 0 else UITheme.INK_FAINT)
		top_row.add_child(name_label)

		var rarity_label := Label.new()
		rarity_label.text = _rarity_name(String(fish.get("rarity", "common")))
		rarity_label.add_theme_color_override("font_color", _rarity_color(String(fish.get("rarity", "common"))))
		top_row.add_child(rarity_label)

		var count_label := Label.new()
		count_label.text = "×%d" % count
		count_label.custom_minimum_size = Vector2(40, 0)
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count_label.add_theme_color_override("font_color", UITheme.POND if count > 0 else UITheme.INK_FAINT)
		top_row.add_child(count_label)

		var description_label := Label.new()
		description_label.text = String(fish.get("description", "")) if count > 0 else "完成专注，看看池塘里会不会遇到它。"
		description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description_label.add_theme_font_size_override("font_size", 12)
		description_label.add_theme_color_override("font_color", UITheme.INK_SOFT if count > 0 else UITheme.INK_FAINT)
		col.add_child(description_label)

		if count == 0:
			continue
		var eco_info: Dictionary = fish.get("eco", {})
		var lv := EcoTank.species_level(count)
		var next := EcoTank.next_level_at(count)
		var is_milestone := int(fish.get("weight", 0)) <= 0
		var lv_note := "（限定）" if is_milestone else ("（再钓 %d 条升级）" % (next - count) if next > 0 else "（满级）")
		var meta := "Lv.%d%s · %s" % [lv, lv_note, String(eco_info.get("trait_desc", ""))]
		var first := String((save_data.get("first_caught", {}) as Dictionary).get(fish_id, ""))
		if first != "":
			meta += " · 首次钓获 " + first
		var meta_label := Label.new()
		meta_label.text = meta
		meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		meta_label.add_theme_font_size_override("font_size", 11)
		meta_label.add_theme_color_override("font_color", UITheme.INK_FAINT)
		col.add_child(meta_label)

		# 入缸开关：让玩家自己决定缸里养谁（影响耗氧 / 水质 / 鱼群）
		var excluded := eco.is_excluded(fish_id)
		var stock := Button.new()
		stock.text = "留池塘" if excluded else "入缸"
		stock.focus_mode = Control.FOCUS_NONE
		stock.tooltip_text = "点一下切换：这种鱼住进水族馆，还是留在池塘里自由游"
		stock.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		if not excluded:
			UITheme.style_primary(stock)
		stock.pressed.connect(func():
			eco.set_excluded(fish_id, not eco.is_excluded(fish_id))
			_save_now()
			_refresh_aquarium()
			_render_collection()
		)
		row.add_child(stock)

func _render_visitor_catalog(seen: int) -> void:
	collection_list.add_child(_catalog_header("访客  %d / %d 位" % [seen, eco.visitors.size()], "布置出它们喜欢的缸，完成专注时就会有客人游进来"))
	var present: Array = eco_eval.get("visitors_present", [])
	for v in eco.visitors:
		var vid := String(v["id"])
		var met := eco.visitor_seen(vid)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		collection_list.add_child(row)
		var icon := TankIcon.new().setup("visitor", vid, not met)
		icon.custom_minimum_size = Vector2(46, 34)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(icon)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)
		var name_label := Label.new()
		if met:
			name_label.text = "%s · %s" % [String(v.get("name", "")), "在缸里" if present.has(vid) else "出门溜达了"]
		else:
			name_label.text = "？？？"
		name_label.add_theme_color_override("font_color", UITheme.INK if met else UITheme.INK_FAINT)
		col.add_child(name_label)
		var desc := Label.new()
		desc.text = String(v.get("desc", "")) if met else "线索：" + String(v.get("hint", ""))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", UITheme.INK_SOFT if met else UITheme.INK_FAINT)
		col.add_child(desc)
		if met:
			var first_visit := Label.new()
			first_visit.text = "初次来访 " + String((eco.state["visitors_first"] as Dictionary).get(vid, ""))
			first_visit.add_theme_font_size_override("font_size", 11)
			first_visit.add_theme_color_override("font_color", UITheme.INK_FAINT)
			col.add_child(first_visit)

func _render_collectible_catalog() -> void:
	if tackle == null:
		return
	collection_list.add_child(_catalog_header(
		"收藏品  %d / %d 件" % [tackle.collected_total(), tackle.collectibles.size()],
		"专注钓鱼时有几率从池底捞起旧物，达成特定里程碑也会获赠纪念品"
	))
	for item in tackle.collectibles:
		var cid := String(item["id"])
		var got := tackle.has_collectible(cid)
		var crow := HBoxContainer.new()
		crow.add_theme_constant_override("separation", 10)
		collection_list.add_child(crow)
		var cicon := TackleIcon.make("collectible", cid, Vector2(36, 36), not got)
		cicon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		crow.add_child(cicon)
		var ccol := VBoxContainer.new()
		ccol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ccol.add_theme_constant_override("separation", 2)
		crow.add_child(ccol)
		var cname := Label.new()
		cname.text = "%s%s" % [String(item["name"]), " ×%d" % tackle.collectible_count(cid) if tackle.collectible_count(cid) > 1 else ""] if got else "？？？"
		cname.add_theme_color_override("font_color", UITheme.INK if got else UITheme.INK_FAINT)
		ccol.add_child(cname)
		var cdesc := Label.new()
		cdesc.text = String(item.get("desc", "")) if got else "线索：" + String(item.get("hint", ""))
		cdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cdesc.add_theme_font_size_override("font_size", 12)
		cdesc.add_theme_color_override("font_color", UITheme.INK_SOFT if got else UITheme.INK_FAINT)
		ccol.add_child(cdesc)
		if got:
			var bits: Array = []
			var bdesc := String(item.get("bonus_desc", ""))
			if bdesc != "":
				bits.append("被动：%s" % bdesc)
			var fd := tackle.collectible_first_date(cid)
			if fd != "":
				bits.append("首次获得 " + fd)
			if not bits.is_empty():
				var cmeta := Label.new()
				cmeta.text = " · ".join(bits)
				cmeta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				cmeta.add_theme_font_size_override("font_size", 11)
				cmeta.add_theme_color_override("font_color", UITheme.POND if bdesc != "" else UITheme.INK_FAINT)
				ccol.add_child(cmeta)

func _catalog_header(title: String, note: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 15)
	t.add_theme_color_override("font_color", UITheme.INK)
	box.add_child(t)
	var n := Label.new()
	n.text = note
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.add_theme_font_size_override("font_size", 11)
	n.add_theme_color_override("font_color", UITheme.INK_FAINT)
	box.add_child(n)
	return box

func _rarity_name(rarity: String) -> String:
	match rarity:
		"uncommon":
			return "少见"
		"rare":
			return "稀有"
		"milestone":
			return "限定"
		_:
			return "常见"

func _rarity_color(rarity: String) -> Color:
	match rarity:
		"uncommon":
			return Color(0.22, 0.45, 0.21)
		"rare":
			return Color(0.55, 0.27, 0.63)
		"milestone":
			return Color(0.85, 0.62, 0.15)
		_:
			return Color(0.35, 0.36, 0.30)

func _apply_theme() -> void:
	theme = UITheme.make_theme()

func _update_stats() -> void:
	if ledger_button == null:
		return
	var fish_total := 0
	for value in fishing_manager.get_fish_count().values():
		fish_total += int(value)
	ledger_button.tooltip_text = "成长档案 · 今天：番茄 %d · 任务 %d · 鱼 %d" % [
		int(save_data.get("pomodoro_completed", 0)),
		int(save_data.get("tasks_completed", 0)),
		fish_total
	]

func _save_now() -> void:
	if save_manager == null:
		return
	if task_panel:
		save_data["tasks"] = task_panel.get_tasks()
		save_data["tasks_completed"] = task_panel.get_tasks_completed_today()
	if fishing_manager:
		save_data["fish_count"] = fishing_manager.get_fish_count()
	if tree_manager:
		save_data["tree_growth_points"] = tree_manager.growth_points
		save_data["tree_stage"] = tree_manager.pond_tree_stage()
	_update_stats()
	save_manager.save_game(save_data)

# ================= 生态缸 =================

func _today() -> String:
	return save_manager.current_datetime().substr(0, 10)

func _eco_ctx() -> Dictionary:
	return {
		"fish_counts": fishing_manager.get_fish_count(),
		"total_sessions": int(save_data.get("total_focus_sessions", 0)),
		"mature_trees": tree_manager.mature_count(),
		"collectible_bonuses": tackle.eco_bonuses() if tackle else {},
	}

func _tackle_ctx() -> Dictionary:
	return {
		"total_sessions": int(save_data.get("total_focus_sessions", 0)),
		"best_stars": int(eco.state.get("best_stars", 0)) if eco else 0,
		"trees": tree_manager.mature_count(),
		"visitors_seen": (eco.state.get("visitors_first", {}) as Dictionary).size() if eco else 0,
	}

func _open_tackle_box() -> void:
	if tackle == null or eco == null or tackle_box == null:
		return
	tackle_box.open_box(tackle, eco, _tackle_ctx())

func _on_tackle_changed() -> void:
	_sync_tackle_visuals()
	_flash_shells()
	_refresh_aquarium()
	if shop and shop.visible:
		shop.refresh(_eco_ctx())
	_save_now()

func _sync_tackle_visuals() -> void:
	if tackle == null:
		return
	if tackle_chip_button:
		var bid := tackle.equipped_bait_id()
		tackle_chip_button.text = "背包 · ×%d" % tackle.bait_count(bid) if bid != "" else "背包"
		tackle_chip_button.tooltip_text = "当前：%s（点击打开工位背包）" % tackle.summary_chip_text()
	if pixel_world:
		pixel_world.set_rod_style(tackle.rod_color(), tackle.bobber_color(), tackle.rod_glows(), tackle.equipped_rod_id(), tackle.equipped_bait_id())
	if mini_bar:
		mini_bar.set_rod_style(tackle.rod_color(), tackle.bobber_color(), tackle.rod_glows())

func _eco_names() -> Dictionary:
	var out := {}
	for fish in fishing_manager.get_fish_data():
		out[String(fish.get("id", ""))] = String(fish.get("name", ""))
	for v in eco.visitors:
		out[String(v["id"])] = String(v.get("name", ""))
	return out

func _species_levels() -> Dictionary:
	var out := {}
	var counts := fishing_manager.get_fish_count()
	for fid in counts:
		out[fid] = EcoTank.species_level(int(counts[fid]))
	return out

# 顶栏贝壳图标：用 TankArt 同款扇贝，逐像素生成一张小贴图（Web 字体没有 emoji）
func _shell_texture() -> ImageTexture:
	var rows := [
		"....###....",
		"..#######..",
		".##.#.#.##.",
		"###.#.#.###",
		"###.#.#.###",
		".#########.",
		"...#####...",
		"....###....",
	]
	var body := Color(0.96, 0.78, 0.60)
	var rib := Color(0.84, 0.58, 0.42)
	var img := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(rows.size()):
		var row: String = rows[y]
		for x in range(row.length()):
			if row[x] == "#":
				img.set_pixel(x, y, body)
			elif row[x] == "." and y >= 2 and y <= 4 and x > 0 and x < row.length() - 1:
				img.set_pixel(x, y, rib)
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)

# 顶栏「小窗」图标：一个窗口外框，右下角一小块水色——逐像素生成，和贝壳图标同一做法
func _mini_icon_texture() -> ImageTexture:
	var rows := [
		"###########",
		"#.........#",
		"#.........#",
		"#.........#",
		"#....OOOOO#",
		"#....OOOOO#",
		"#....OOOOO#",
		"###########",
	]
	var frame := Color(UITheme.INK_ON_CHROME, 0.85)
	var water := Color(0.36, 0.72, 0.80)
	var img := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(rows.size()):
		var row: String = rows[y]
		for x in range(row.length()):
			if row[x] == "#":
				img.set_pixel(x, y, frame)
			elif row[x] == "O":
				img.set_pixel(x, y, water)
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)

func _update_shells() -> void:
	if shells_button and eco:
		shells_button.text = str(eco.shells())

func _flash_shells() -> void:
	_update_shells()
	if shells_button == null:
		return
	shells_button.modulate = Color(1.0, 0.85, 0.45)
	var tw := create_tween()
	tw.tween_property(shells_button, "modulate", Color.WHITE, 0.8)

func _build_eco_windows() -> void:
	shop = TankShop.new()
	add_child(shop)
	eco_report = EcoReport.new()
	add_child(eco_report)
	eco_report.share_requested.connect(func():
		eco_report.hide()
		_open_share()
	)
	share_card = ShareCard.new()
	add_child(share_card)
	share_card.name_changed.connect(func(n: String): eco.state["tank_name"] = n)
	share_card.visit_requested.connect(_on_visit_requested)
	share_card.visibility_changed.connect(func():
		if not share_card.visible:
			_save_now()
	)
	tackle_box = TackleBox.new()
	add_child(tackle_box)
	tackle_box.changed.connect(_on_tackle_changed)

func _open_shop() -> void:
	if eco == null:
		return
	shop.open_shop(eco, _eco_ctx())

func _on_shop_changed() -> void:
	_flash_shells()
	_save_now()
	_refresh_aquarium()

func _open_eco_report() -> void:
	if eco_eval.is_empty():
		_refresh_aquarium()
	eco_report.show_report(eco_eval, _eco_names())

func _on_tank_layout_changed() -> void:
	_save_now()
	_refresh_aquarium()

func _on_pearl_tapped(pos: Vector2) -> void:
	var amount := eco.take_pearl()
	if amount <= 0:
		return
	aquarium_view.float_text(pos, "+%d 贝壳" % amount)
	aquarium_view.set_pending_pearls(eco.pearls())
	Audio.play_pearl()
	_flash_shells()
	if shop and shop.visible:
		shop.refresh(_eco_ctx())
	_save_now()

# 布置时自动全屏（缸越大越好摆），退出布置时恢复原来的样子
func _on_tank_edit_mode_changed(on: bool) -> void:
	if on:
		_full_view_before_edit = full_view
		_set_full_view(true)
	else:
		_set_full_view(_full_view_before_edit)
		if aquarium_submode == "edit":
			aquarium_submode = "tank"
			if aqua_subtabs.has("tank"):
				# 用 button_pressed 而非 set_pressed_no_signal：后者不会让同组其它按钮弹起
				aqua_subtabs["tank"].button_pressed = true
	if aqua_full_button:
		aqua_full_button.visible = not on
	_sync_aqua_subtab()

func _goto_aquarium(mode: String) -> void:
	if visit_layer and visit_layer.visible:
		visit_layer.visible = false
		if root_box and not in_mini:
			root_box.visible = true
		_intro_pending = false
	aquarium_submode = mode
	if current_room == "aquarium":
		_set_aqua_submode(mode)
	room_tabs["aquarium"].button_pressed = true
	aqua_subtabs[mode].button_pressed = true

# 第一次走进水族馆：讲清楚生态缸怎么玩；老玩家额外告知补发的贝壳。
func _maybe_show_eco_guide() -> void:
	if eco == null or bool(eco.state.get("seen_guide", false)):
		return
	eco.state["seen_guide"] = true
	_save_now()
	var card := UICard.new()
	card.configure("生态缸开张啦", Vector2i(368, 245))
	add_child(card)
	eco_guide = card
	var welcome := "钓来的鱼会住在这里。用贝壳买些水草，再点「布置」摆进缸里。"
	if _eco_back_pay > EcoTank.WELCOME_SHELLS:
		welcome = "你之前的专注和完成的任务，连同开缸礼，一共折成了 %d 个贝壳。\n\n" % _eco_back_pay + welcome
	elif _eco_back_pay > 0:
		welcome = "给你 %d 个贝壳作开缸礼。\n\n" % _eco_back_pay + welcome
	var note := Label.new()
	note.text = welcome
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", UITheme.INK_SOFT)
	note.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.body.add_child(note)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 8)
	card.body.add_child(actions)
	var later := Button.new()
	later.text = "先看看"
	later.pressed.connect(card.hide)
	actions.add_child(later)
	var browse_shop := Button.new()
	browse_shop.text = "去商店"
	UITheme.style_primary(browse_shop)
	browse_shop.pressed.connect(func():
		card.hide()
		_open_shop()
	)
	actions.add_child(browse_shop)
	card.call_deferred("popup_centered")

# ================= 全屏 =================

func _build_full_view_ui() -> void:
	var fv_panel := PanelContainer.new()
	fv_panel.add_theme_stylebox_override("panel", UITheme.chip_style())
	fv_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	fv_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	fv_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	scene_area.add_child(fv_panel)
	full_view_button = Button.new()
	full_view_button.text = "全屏"
	full_view_button.focus_mode = Control.FOCUS_NONE
	full_view_button.tooltip_text = "收起下方控制台，让场景占满窗口"
	UITheme.style_chrome(full_view_button)
	full_view_button.pressed.connect(func(): _set_full_view(not full_view))
	fv_panel.add_child(full_view_button)

	timer_chip = PanelContainer.new()
	timer_chip.add_theme_stylebox_override("panel", UITheme.chip_style())
	timer_chip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 8)
	timer_chip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	timer_chip.visible = false
	timer_chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	timer_chip.tooltip_text = "点这里回到专注台"
	timer_chip.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_set_full_view(false)
	)
	scene_area.add_child(timer_chip)
	timer_chip_label = Label.new()
	timer_chip_label.add_theme_font_size_override("font_size", 13)
	timer_chip_label.add_theme_color_override("font_color", UITheme.INK_ON_CHROME)
	timer_chip.add_child(timer_chip_label)

func _set_full_view(on: bool) -> void:
	full_view = on
	if bottom_margin:
		bottom_margin.visible = not on
	for b in [full_view_button, aqua_full_button]:
		if b:
			b.text = "还原" if on else "全屏"
			b.tooltip_text = "展开专注钓竿和任务" if on else "收起下方控制台，让场景占满窗口"
	_update_full_view_chip()
	_update_timer_chip()

# 浮动的「全屏」胶囊只在池塘 / 森林出现：水族馆的开关在右上角标签条里，
# 否则会压住图鉴的按钮和布置时的库存条。
func _update_full_view_chip() -> void:
	if full_view_button:
		full_view_button.get_parent().visible = current_room != "aquarium"

# 全屏时控制台被收起，用一枚小计时胶囊告诉你专注还剩多久
func _update_timer_chip() -> void:
	if timer_chip == null or pomodoro_panel == null:
		return
	var state := pomodoro_panel.state
	var active := state == "focusing" or state == "break" or state == "paused"
	var editing := aquarium_view != null and aquarium_view.edit_mode
	timer_chip.visible = full_view and active and not editing
	if not timer_chip.visible:
		return
	var names := {"focusing": "专注中", "break": "休息中", "paused": "暂停中"}
	var secs := pomodoro_panel.display_seconds()
	timer_chip_label.text = "%s %02d:%02d" % [String(names.get(state, "")), secs / 60, secs % 60]

# ================= Web 全面屏 =================

func _debug_web_size() -> Vector2i:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--web-size="):
			var parts := arg.trim_prefix("--web-size=").split("x")
			if parts.size() == 2:
				return Vector2i(int(parts[0]), int(parts[1]))
	return WEB_DESIGN_SIZE

# 让出刘海 / 状态栏 / 手势条：顶栏向下加高并保持深色（与状态栏连成一片），
# 其余三边整体内缩；可见区够宽时控制台改为左右并排。
func _apply_web_layout() -> void:
	var inset: Dictionary = WebShell.insets
	if root_box:
		root_box.offset_left = float(inset["left"])
		root_box.offset_right = -float(inset["right"])
		root_box.offset_bottom = -maxf(float(inset["bottom"]), _vk_height)
	if top_bar_panel:
		var bar := UITheme.chrome_bar_style()
		bar.content_margin_left = 6
		bar.content_margin_right = 4
		bar.content_margin_top += float(inset["top"])
		top_bar_panel.add_theme_stylebox_override("panel", bar)
		top_bar_panel.custom_minimum_size = Vector2(0, 36.0 + float(inset["top"]))
	if visit_box:
		visit_box.offset_left = float(inset["left"])
		visit_box.offset_right = -float(inset["right"])
		visit_box.offset_bottom = -float(inset["bottom"])
		var vbar := UITheme.chrome_bar_style()
		vbar.content_margin_top += float(inset["top"])
		visit_header.add_theme_stylebox_override("panel", vbar)
	if bottom_box:
		var wide := get_viewport().get_visible_rect().size.x >= WEB_WIDE_LAYOUT
		bottom_box.vertical = not wide
		pomodoro_panel.custom_minimum_size = Vector2(230, 0) if wide else Vector2.ZERO
		task_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

# ================= 分享 / 逛朋友的缸 =================

func _open_share() -> void:
	if eco == null:
		return
	_refresh_aquarium()
	share_card.open_card(eco,
		func(tank_name: String) -> Dictionary: return EcoShare.snapshot(eco, eco_eval, _species_levels(), tank_name),
		_eco_names(), fishing_manager.get_fish_data(), String(eco.state.get("tank_name", "")))

func _on_visit_requested(text: String) -> void:
	var friend := EcoShare.decode(text, eco)
	if friend.is_empty():
		share_card.say("这段分享码看不懂……检查一下是不是复制完整了", UITheme.DANGER)
		return
	share_card.hide()
	_open_visit(friend)

func _build_visit_layer() -> void:
	visit_layer = Control.new()
	visit_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visit_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	visit_layer.visible = false
	add_child(visit_layer)
	var bg := ColorRect.new()
	bg.color = UITheme.BG_DEEP
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visit_layer.add_child(bg)

	visit_box = VBoxContainer.new()
	visit_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visit_box.add_theme_constant_override("separation", 0)
	visit_layer.add_child(visit_box)

	visit_header = PanelContainer.new()
	visit_header.add_theme_stylebox_override("panel", UITheme.chrome_bar_style())
	visit_box.add_child(visit_header)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	visit_header.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	visit_title = Label.new()
	visit_title.text = "来逛朋友的生态缸"
	visit_title.add_theme_font_size_override("font_size", 15)
	visit_title.add_theme_color_override("font_color", UITheme.INK_ON_CHROME)
	col.add_child(visit_title)
	visit_sub = Label.new()
	visit_sub.add_theme_font_size_override("font_size", 12)
	visit_sub.add_theme_color_override("font_color", Color(UITheme.INK_ON_CHROME, 0.66))
	visit_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(visit_sub)
	var back := Button.new()
	back.text = "回我的池塘"
	back.focus_mode = Control.FOCUS_NONE
	UITheme.style_chrome(back)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_close_visit.bind(false))
	row.add_child(back)

	visit_view = AquariumView.new()
	visit_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	visit_box.add_child(visit_view)
	visit_view.set_presentation(true, true, "")

	var footer := PanelContainer.new()
	footer.add_theme_stylebox_override("panel", UITheme.chrome_bar_style())
	visit_box.add_child(footer)
	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 8)
	footer.add_child(frow)
	var tip := Label.new()
	tip.text = "点水面帮朋友喂鱼，点鱼看看它是谁"
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 12)
	tip.add_theme_color_override("font_color", UITheme.INK_ON_CHROME)
	frow.add_child(tip)
	var build := Button.new()
	build.text = "我也去搭一只"
	build.focus_mode = Control.FOCUS_NONE
	UITheme.style_primary(build)
	build.pressed.connect(_close_visit.bind(true))
	frow.add_child(build)

func _open_visit(friend: Dictionary) -> void:
	if in_mini:
		_exit_mini()
	var tank := EcoShare.build_tank(friend, fishing_manager.get_fish_data())
	visit_view.reset_runtime_state()
	visit_view.set_presentation(true, true, "「%s」" % EcoShare.display_name(friend))
	visit_view.update_tank(tank, EcoShare.build_eval(friend, tank), _eco_names(), friend.get("levels", {}))
	visit_sub.text = "%d 星 · %s" % [int(friend.get("stars", 0)), EcoShare.summary(friend)]
	visit_layer.visible = true
	if root_box:
		root_box.visible = false
	if is_web:
		_apply_web_layout()

# build = 「我也去搭一只」：直接带去自己的水族馆（第一次会弹生态缸引导，玩法说明留到下次）
func _close_visit(build: bool, allow_intro := true) -> void:
	visit_layer.visible = false
	if root_box and not in_mini:
		root_box.visible = true
	if build:
		_intro_pending = false
		_goto_aquarium("tank")
	elif allow_intro and _intro_pending:
		_intro_pending = false
		_maybe_show_intro()

# ================= 系统托盘 / 成就 / 多语言 =================

func _setup_system_tray() -> void:
	if is_web or DisplayServer.get_name() == "headless":
		return
	if _tray_icon != null:
		return
	_tray_menu = PopupMenu.new()
	_tray_menu.id_pressed.connect(_on_tray_menu_id)
	add_child(_tray_menu)
	_tray_icon = StatusIndicator.new()
	_tray_icon.icon = load("res://assets/icon.png")
	_tray_icon.tooltip = "工位池塘 · Desk Pond"
	_tray_icon.menu = _tray_menu.get_path()
	_tray_icon.pressed.connect(_on_tray_pressed)
	add_child(_tray_icon)
	_refresh_tray_menu()

func _refresh_tray_menu() -> void:
	if _tray_menu == null:
		return
	_tray_menu.clear()
	_tray_menu.add_item(L10n.t("显示 / 隐藏窗口"), 0)
	var focusing := pomodoro_panel != null and pomodoro_panel.state == "focusing"
	_tray_menu.add_item(L10n.t("暂停专注") if focusing else L10n.t("开始专注甩杆"), 1)
	_tray_menu.add_item(L10n.t("切换角落小窗"), 2)
	_tray_menu.add_item(L10n.t("静音 / 取消静音"), 3)
	_tray_menu.add_separator()
	_tray_menu.add_item(L10n.t("退出工位池塘"), 4)

func _on_tray_pressed(mouse_button: int, _pos: Vector2i) -> void:
	if mouse_button == MOUSE_BUTTON_LEFT:
		_toggle_window_visibility()

func _toggle_window_visibility() -> void:
	var win := get_window()
	if win.mode == Window.MODE_MINIMIZED or not win.visible:
		win.visible = true
		win.mode = Window.MODE_WINDOWED
		win.grab_focus()
		Engine.max_fps = 30
	else:
		win.mode = Window.MODE_MINIMIZED
		Engine.max_fps = 15

func _on_tray_menu_id(id: int) -> void:
	match id:
		0:
			_toggle_window_visibility()
		1:
			if pomodoro_panel:
				if pomodoro_panel.state == "focusing":
					pomodoro_panel.pause_timer()
				else:
					pomodoro_panel.start_focus()
			_refresh_tray_menu()
		2:
			if in_mini:
				_exit_mini()
			else:
				_enter_mini()
		3:
			_on_mute_toggled(not Audio.muted)
		4:
			_on_close_pressed()

func _eval_achievements(just_night: bool, just_rain: bool) -> Array:
	var ctx := {
		"today": _today(),
		"mature_trees": tree_manager.mature_count() if tree_manager else 0,
		"just_focused_night": just_night,
		"just_focused_rain": just_rain,
	}
	return SteamBridge.evaluate(save_data, ctx)

func _on_lang_changed(_lang: String) -> void:
	_refresh_lang_buttons()
	_apply_l10n()

func _refresh_lang_buttons() -> void:
	for code in _lang_buttons.keys():
		var b: Button = _lang_buttons[code]
		if String(code) == L10n.lang:
			UITheme.style_primary(b)
		else:
			UITheme.style_ghost(b)

func _apply_l10n() -> void:
	if room_tabs.has("pond"):
		(room_tabs["pond"] as Button).text = L10n.t("池塘")
	if room_tabs.has("forest"):
		(room_tabs["forest"] as Button).text = L10n.t("森林")
	if room_tabs.has("aquarium"):
		(room_tabs["aquarium"] as Button).text = L10n.t("水族馆")
	if ledger_button:
		ledger_button.text = L10n.t("档案")
	if full_view_button:
		full_view_button.text = L10n.t("还原") if full_view else L10n.t("全屏")
	if forest_view and forest_view.title_label:
		forest_view.title_label.text = L10n.t("你的森林")
	if aquarium_view and aquarium_view.title_label and not aquarium_view.read_only:
		aquarium_view.title_label.text = L10n.t("你的水族馆")
	if audio_window and audio_window is UICard:
		(audio_window as UICard).set_card_title(L10n.t("声音与氛围"))
	if ledger_window and ledger_window is UICard:
		(ledger_window as UICard).set_card_title(L10n.t("成长档案"))
		if ledger_window.visible:
			_render_ledger()
	_refresh_tray_menu()
	_refresh_audio_window()
