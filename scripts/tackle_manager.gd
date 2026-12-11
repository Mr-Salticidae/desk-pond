extends RefCounted
class_name TackleManager

# 钓具、鱼饵与收藏品纯逻辑（不依赖场景树，方便 tests/test_tackle.gd 无头测试）。
# 存档结构挂载在 save_data["tackle"] 下，通过 SaveManager._merge_defaults() 自动向后兼容。

const DATA_PATH := "res://data/tackle_data.json"
const DEFAULT_ROD := "bamboo"
const BASE_SALVAGE_CHANCE := 0.18
const DUPLICATE_SALVAGE_SHELLS := 6

var rods: Array = []
var baits: Array = []
var collectibles: Array = []
var rod_by_id: Dictionary = {}
var bait_by_id: Dictionary = {}
var collectible_by_id: Dictionary = {}
var state: Dictionary = {}

static func default_state() -> Dictionary:
	return {
		"owned_rods": [DEFAULT_ROD],
		"equipped_rod": DEFAULT_ROD,
		"baits": {},
		"equipped_bait": "",
		"collectibles": {},
	}

func _init() -> void:
	_load_data()

func _load_data() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	rods = data.get("rods", [])
	baits = data.get("baits", [])
	collectibles = data.get("collectibles", [])
	rod_by_id.clear()
	for r in rods:
		rod_by_id[String(r["id"])] = r
	bait_by_id.clear()
	for b in baits:
		bait_by_id[String(b["id"])] = b
	collectible_by_id.clear()
	for c in collectibles:
		collectible_by_id[String(c["id"])] = c

func bind(state_dict: Dictionary) -> void:
	state = state_dict
	_sanitize()

func _sanitize() -> void:
	var def := default_state()
	for k in def:
		if not state.has(k) or typeof(state[k]) != typeof(def[k]):
			state[k] = def[k].duplicate(true) if typeof(def[k]) in [TYPE_ARRAY, TYPE_DICTIONARY] else def[k]
	var owned: Array = []
	for id in state["owned_rods"]:
		var s := String(id)
		if rod_by_id.has(s) and not owned.has(s):
			owned.append(s)
	if not owned.has(DEFAULT_ROD) and rod_by_id.has(DEFAULT_ROD):
		owned.insert(0, DEFAULT_ROD)
	state["owned_rods"] = owned
	var eq_rod := String(state.get("equipped_rod", DEFAULT_ROD))
	if not owned.has(eq_rod):
		state["equipped_rod"] = DEFAULT_ROD
	var clean_baits := {}
	for id in state["baits"]:
		var s := String(id)
		var n := int(state["baits"][id])
		if bait_by_id.has(s) and n > 0:
			clean_baits[s] = n
	state["baits"] = clean_baits
	var eq_bait := String(state.get("equipped_bait", ""))
	if eq_bait != "" and int(clean_baits.get(eq_bait, 0)) <= 0:
		state["equipped_bait"] = ""
	var clean_col := {}
	for id in state["collectibles"]:
		var s := String(id)
		var entry: Variant = state["collectibles"][id]
		if collectible_by_id.has(s) and typeof(entry) == TYPE_DICTIONARY and int(entry.get("count", 0)) > 0:
			clean_col[s] = {
				"count": int(entry.get("count", 1)),
				"first_date": String(entry.get("first_date", "")),
			}
	state["collectibles"] = clean_col

# ---------- 查询 ----------

func owns_rod(id: String) -> bool:
	return (state.get("owned_rods", []) as Array).has(id)

func equipped_rod_id() -> String:
	return String(state.get("equipped_rod", DEFAULT_ROD))

func active_rod() -> Dictionary:
	return rod_by_id.get(equipped_rod_id(), rod_by_id.get(DEFAULT_ROD, {}))

func bait_count(id: String) -> int:
	return int((state.get("baits", {}) as Dictionary).get(id, 0))

func equipped_bait_id() -> String:
	var id := String(state.get("equipped_bait", ""))
	return id if id != "" and bait_count(id) > 0 else ""

func active_bait() -> Dictionary:
	var id := equipped_bait_id()
	return bait_by_id.get(id, {}) if id != "" else {}

func has_collectible(id: String) -> bool:
	return (state.get("collectibles", {}) as Dictionary).has(id)

func collectible_count(id: String) -> int:
	var entry: Dictionary = (state.get("collectibles", {}) as Dictionary).get(id, {})
	return int(entry.get("count", 0))

func collectible_first_date(id: String) -> String:
	var entry: Dictionary = (state.get("collectibles", {}) as Dictionary).get(id, {})
	return String(entry.get("first_date", ""))

func collected_total() -> int:
	return (state.get("collectibles", {}) as Dictionary).size()

func rod_color() -> Color:
	return Color.html(String(active_rod().get("color", "#a88254")))

func bobber_color() -> Color:
	return Color.html(String(active_rod().get("bobber", "#d95b43")))

func rod_glows() -> bool:
	return bool(active_rod().get("glow", false))

func summary_chip_text() -> String:
	var rname := String(active_rod().get("name", "竹节摸鱼竿"))
	var bid := equipped_bait_id()
	if bid != "":
		var bname := String(bait_by_id[bid].get("name", ""))
		return "%s · %s×%d" % [rname, bname, bait_count(bid)]
	return rname

# ---------- 解锁、购买与装备 ----------

func unlock_state(entry: Dictionary, ctx: Dictionary) -> Dictionary:
	var u: Variant = entry.get("unlock", null)
	if typeof(u) != TYPE_DICTIONARY:
		return {"ok": true, "reason": ""}
	var need := int(u.get("value", 0))
	match String(u.get("type", "")):
		"sessions":
			if int(ctx.get("total_sessions", 0)) >= need:
				return {"ok": true, "reason": ""}
			return {"ok": false, "reason": "累计专注 %d 次解锁" % need}
		"stars":
			if int(ctx.get("best_stars", 0)) >= need:
				return {"ok": true, "reason": ""}
			return {"ok": false, "reason": "生态缸 %d 星解锁" % need}
		"trees":
			if int(ctx.get("trees", 0)) >= need:
				return {"ok": true, "reason": ""}
			return {"ok": false, "reason": "森林长成 %d 棵树解锁" % need}
		"visitors":
			if int(ctx.get("visitors_seen", 0)) >= need:
				return {"ok": true, "reason": ""}
			return {"ok": false, "reason": "累计 %d 位访客来过解锁" % need}
	return {"ok": true, "reason": ""}

func buy_rod(id: String, eco: EcoTank, ctx: Dictionary) -> bool:
	if not rod_by_id.has(id) or owns_rod(id) or eco == null:
		return false
	var rod: Dictionary = rod_by_id[id]
	if not bool(unlock_state(rod, ctx)["ok"]):
		return false
	var price := int(rod.get("price", 0))
	if eco.shells() < price:
		return false
	eco.state["shells"] = eco.shells() - price
	(state["owned_rods"] as Array).append(id)
	state["equipped_rod"] = id
	return true

func equip_rod(id: String) -> bool:
	if not owns_rod(id):
		return false
	state["equipped_rod"] = id
	return true

func buy_bait(id: String, eco: EcoTank, qty := 1) -> bool:
	if not bait_by_id.has(id) or qty <= 0 or eco == null:
		return false
	var price := int(bait_by_id[id].get("price", 0)) * qty
	if eco.shells() < price:
		return false
	eco.state["shells"] = eco.shells() - price
	var inv: Dictionary = state["baits"]
	inv[id] = int(inv.get(id, 0)) + qty
	# 没挂饵时买完自动挂上，省一步操作
	if equipped_bait_id() == "":
		state["equipped_bait"] = id
	return true

func equip_bait(id: String) -> bool:
	if id == "":
		state["equipped_bait"] = ""
		return true
	if bait_count(id) <= 0:
		return false
	state["equipped_bait"] = id
	return true

# ---------- 钓鱼倍率与专注结算 ----------

# 合并当前钓竿 + 鱼饵对各稀有度的权重倍率，传给 FishingManager.roll_reward()
func rarity_multipliers(is_night: bool) -> Dictionary:
	var mult := {"common": 1.0, "uncommon": 1.0, "rare": 1.0}
	var rod := active_rod()
	for k in (rod.get("rarity_mult", {}) as Dictionary):
		mult[String(k)] = float(mult.get(String(k), 1.0)) * float(rod["rarity_mult"][k])
	if is_night and rod.has("night_rare_mult"):
		mult["rare"] = float(mult["rare"]) * float(rod["night_rare_mult"])
	var bait := active_bait()
	for k in (bait.get("rarity_mult", {}) as Dictionary):
		mult[String(k)] = float(mult.get(String(k), 1.0)) * float(bait["rarity_mult"][k])
	return mult

# 专注完成时结算钓竿加成、消耗 1 份鱼饵、池底打捞与里程碑收藏品
func resolve_focus(focus_minutes: int, is_night: bool, today: String, ctx: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var rod := active_rod()
	var bait := active_bait()
	var bait_id := equipped_bait_id()
	var bait_exhausted := false
	if bait_id != "":
		var inv: Dictionary = state["baits"]
		var left := int(inv.get(bait_id, 0)) - 1
		if left <= 0:
			inv.erase(bait_id)
			state["equipped_bait"] = ""
			bait_exhausted = true
		else:
			inv[bait_id] = left

	var extra_shells := 0
	var min_m := int(rod.get("long_focus_minutes", 0))
	if min_m > 0 and focus_minutes >= min_m:
		extra_shells += int(rod.get("long_focus_shells", 0))
	extra_shells += int(bait.get("extra_shells", 0))

	var extra_tree := int(bait.get("extra_tree_growth", 0))

	# 池底打捞
	var chance := BASE_SALVAGE_CHANCE * float(rod.get("salvage_mult", 1.0))
	if is_night:
		chance += float(rod.get("night_salvage_bonus", 0.0))
	var guaranteed := bool(bait.get("guarantee_salvage", false))
	var salvage := {}
	if guaranteed or rng.randf() < clampf(chance, 0.0, 1.0):
		var picked := _roll_salvage(rng)
		if not picked.is_empty():
			var cid := String(picked["id"])
			var is_new := _grant_collectible(cid, today)
			var dup_shells := 0 if is_new else DUPLICATE_SALVAGE_SHELLS
			salvage = {"item": picked, "is_new": is_new, "dup_shells": dup_shells}

	var milestones := grant_milestones(ctx, today)
	return {
		"extra_shells": extra_shells,
		"extra_tree_growth": extra_tree,
		"bait_used": String(bait.get("name", "")),
		"bait_exhausted": bait_exhausted,
		"salvage": salvage,
		"milestones": milestones,
	}

# 检查并颁发新达成的里程碑 / 访客纪念收藏品（幂等）
func grant_milestones(ctx: Dictionary, today: String) -> Array:
	var got: Array = []
	for c in collectibles:
		if String(c.get("source", "")) != "milestone":
			continue
		var cid := String(c["id"])
		if has_collectible(cid):
			continue
		if bool(unlock_state(c, ctx)["ok"]):
			_grant_collectible(cid, today)
			got.append(c)
	return got

func _roll_salvage(rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = []
	var total := 0
	for c in collectibles:
		if String(c.get("source", "")) != "salvage":
			continue
		# 未收集到的收藏品权重 ×3，避免最后一件长期捞不到
		var w := 1 if has_collectible(String(c["id"])) else 3
		pool.append([c, w])
		total += w
	if pool.is_empty():
		return {}
	var r := rng.randi_range(1, total)
	var acc := 0
	for pair in pool:
		acc += int(pair[1])
		if r <= acc:
			return pair[0]
	return pool[0][0]

func _grant_collectible(cid: String, today: String) -> bool:
	var col: Dictionary = state["collectibles"]
	if col.has(cid):
		var entry: Dictionary = col[cid]
		entry["count"] = int(entry.get("count", 1)) + 1
		col[cid] = entry
		return false
	col[cid] = {"count": 1, "first_date": today}
	return true

# ---------- 生态缸被动加成 ----------

func eco_bonuses() -> Dictionary:
	var out := {"oxygen": 0.0, "clean": 0.0, "beauty": 0.0, "life": 0.0, "pearl_cap": 0}
	var col: Dictionary = state.get("collectibles", {})
	for cid in col:
		var c: Dictionary = collectible_by_id.get(String(cid), {})
		var b: Variant = c.get("bonus", null)
		if typeof(b) != TYPE_DICTIONARY:
			continue
		out["oxygen"] = float(out["oxygen"]) + float(b.get("oxygen", 0.0))
		out["clean"] = float(out["clean"]) + float(b.get("clean", 0.0))
		out["beauty"] = float(out["beauty"]) + float(b.get("beauty", 0.0))
		out["life"] = float(out["life"]) + float(b.get("life", 0.0))
		out["pearl_cap"] = int(out["pearl_cap"]) + int(b.get("pearl_cap", 0))
	return out
