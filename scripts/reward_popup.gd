extends UICard
class_name RewardPopup

signal aquarium_requested

var reward_label: Label
var rarity_label: Label
var description_label: Label
var flavor_label: Label
var extra_label: Label
var confirm_button: Button
var aquarium_button: Button

var flavor_texts := [
	"今天的池塘又热闹了一点。",
	"你没有浪费今天，你只是慢慢把它种下来了。",
	"工作在继续，水面也在继续。",
	"这不是摸鱼，这是生态建设。",
	"树长高了一点，你也是。"
]

func _ready() -> void:
	configure("钓获成功", Vector2i(360, 340))
	exclusive = true
	_build_content()

# extras：生态缸带来的附加收获（贝壳、里程碑赠礼、新访客），每条一行
func show_reward(fish: Dictionary, extras: Array = [], first_catch: bool = false) -> void:
	if reward_label == null:
		_build_content()
	reward_label.text = "你钓到了「%s」" % String(fish.get("name", "神秘小鱼"))
	rarity_label.text = _rarity_name(String(fish.get("rarity", "common")))
	rarity_label.add_theme_color_override("font_color", _rarity_color(String(fish.get("rarity", "common"))))
	description_label.text = String(fish.get("description", "这条鱼还没有写进图鉴。"))
	flavor_label.text = flavor_texts.pick_random()
	extra_label.text = "\n".join(extras)
	extra_label.visible = not extras.is_empty()
	aquarium_button.visible = first_catch
	popup_centered()

func _build_content() -> void:
	if reward_label != null:
		return
	body.add_theme_constant_override("separation", 10)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)

	reward_label = _centered_label(18, UITheme.INK)
	content.add_child(reward_label)

	rarity_label = _centered_label(14, UITheme.INK_SOFT)
	content.add_child(rarity_label)

	description_label = _centered_label(14, UITheme.INK_SOFT)
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description_label.custom_minimum_size = Vector2(300, 0)
	content.add_child(description_label)

	flavor_label = _centered_label(13, UITheme.INK_FAINT)
	flavor_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flavor_label.custom_minimum_size = Vector2(290, 0)
	content.add_child(flavor_label)

	extra_label = _centered_label(13, UITheme.POND)
	extra_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	extra_label.custom_minimum_size = Vector2(300, 0)
	content.add_child(extra_label)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 8)
	body.add_child(actions)
	confirm_button = Button.new()
	confirm_button.text = "收下"
	confirm_button.pressed.connect(hide)
	actions.add_child(confirm_button)
	aquarium_button = Button.new()
	aquarium_button.text = "去水族馆"
	aquarium_button.visible = false
	UITheme.style_primary(aquarium_button)
	aquarium_button.pressed.connect(func():
		hide()
		aquarium_requested.emit()
	)
	actions.add_child(aquarium_button)

func _centered_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _rarity_name(rarity: String) -> String:
	match rarity:
		"uncommon":
			return "少见钓获"
		"rare":
			return "稀有钓获"
		"milestone":
			return "限定钓获"
		_:
			return "常见钓获"

func _rarity_color(rarity: String) -> Color:
	match rarity:
		"uncommon":
			return Color(0.31, 0.52, 0.33)
		"rare":
			return Color(0.55, 0.36, 0.62)
		"milestone":
			return Color(0.85, 0.62, 0.15)
		_:
			return UITheme.INK_SOFT
