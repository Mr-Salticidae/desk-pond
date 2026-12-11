extends RefCounted
class_name UpdateCheck

# 新版本提示（桌面版）。设计见 docs/设计_v0.7_小窗与昼夜.md 第五节。
# 数据源是自有站的一个小文件（香港服务器，国内直连；不直接查 GitHub API，国内访问不稳）：
#   {"version": "0.7.0", "url": "下载页", "notes": "一句话更新说明"}
# 自有站部署时从 GitHub Release 拉 exe 的那一步顺手写出这个文件。
# 请求不带任何玩家数据；不自动下载、不自动安装，只在「?」上亮个小点。

const URL := "https://tiaozhuxiansheng.com/desk-pond/latest.json"
const DEFAULT_PAGE := "https://tiaozhuxiansheng.com/desk-pond/"

static func current_version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", "0.0.0"))

# a 是否比 b 新。按 x.y.z 逐段比数字（0.10.0 > 0.9.9）；可带 v 前缀；
# 同一版本号下，带 -beta 之类后缀的预发布版比正式版旧。
static func is_newer(a: String, b: String) -> bool:
	return compare(a, b) > 0

static func compare(a: String, b: String) -> int:
	var pa := _parse(a)
	var pb := _parse(b)
	if pa.is_empty() or pb.is_empty():
		return 0
	var core_a: Array = pa[0]
	var core_b: Array = pb[0]
	for i in range(maxi(core_a.size(), core_b.size())):
		var x: int = core_a[i] if i < core_a.size() else 0
		var y: int = core_b[i] if i < core_b.size() else 0
		if x != y:
			return 1 if x > y else -1
	var pre_a: String = pa[1]
	var pre_b: String = pb[1]
	if pre_a == pre_b:
		return 0
	if pre_a == "":
		return 1
	if pre_b == "":
		return -1
	var seg_a := pre_a.split(".")
	var seg_b := pre_b.split(".")
	for i in range(maxi(seg_a.size(), seg_b.size())):
		if i >= seg_a.size():
			return -1
		if i >= seg_b.size():
			return 1
		var sa: String = seg_a[i]
		var sb: String = seg_b[i]
		if sa == sb:
			continue
		if _is_digits(sa) and _is_digits(sb):
			return 1 if int(sa) > int(sb) else -1
		return 1 if sa > sb else -1
	return 0

static func _strip_v(v: String) -> String:
	var s := v.strip_edges()
	if s.begins_with("v") or s.begins_with("V"):
		return s.substr(1)
	return s

static func _is_digits(s: String) -> bool:
	if s == "":
		return false
	for ch in s:
		if ch < "0" or ch > "9":
			return false
	return true

# "v0.7.1-beta" -> [[0, 7, 1], "beta"]；格式不对返回 []
static func _parse(v: String) -> Array:
	v = _strip_v(v)
	if v == "":
		return []
	# 剥离 SemVer 构建元数据（+build）
	var plus := v.find("+")
	if plus >= 0:
		if plus == v.length() - 1:
			return []
		v = v.substr(0, plus)
	var pre := ""
	var dash := v.find("-")
	if dash >= 0:
		pre = v.substr(dash + 1)
		if pre == "":
			return []
		v = v.substr(0, dash)
	var core: Array = []
	for part in v.split("."):
		if not _is_digits(part):
			return []
		core.append(int(part))
	return [core, pre]

# 解析 latest.json：返回 {version, url, notes}；内容不对返回 {}
static func parse_latest(body: String) -> Dictionary:
	var data: Variant = JSON.parse_string(body)
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var version := String(data.get("version", "")).strip_edges()
	if _parse(version).is_empty():
		return {}
	var url := String(data.get("url", "")).strip_edges()
	# 只接受 https 链接，防止被塞进奇怪的协议
	if not url.begins_with("https://"):
		url = DEFAULT_PAGE
	return {
		"version": _strip_v(version),
		"url": url,
		"notes": String(data.get("notes", "")).strip_edges().left(60),
	}
