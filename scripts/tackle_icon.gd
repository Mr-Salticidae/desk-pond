extends Control
class_name TackleIcon

# 钓具 / 鱼饵 / 收藏品的像素小图控件（可用于渔具箱、图鉴「收藏」页与奖励弹窗）

var kind := "collectible"
var item_id := ""
var silhouette := false

static func make(icon_kind: String, id: String, sz := Vector2(28, 28), sil := false) -> TackleIcon:
	var c := TackleIcon.new()
	c.kind = icon_kind
	c.item_id = id
	c.silhouette = sil
	c.custom_minimum_size = sz
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _draw() -> void:
	if item_id != "":
		TackleArt.draw_icon(self, kind, item_id, Rect2(Vector2.ZERO, size), silhouette)
