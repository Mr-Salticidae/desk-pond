extends Node
# Web 端文字输入桥（autoload 名 WebInput）。
# 手机 webview 里 Godot 画布拿不到系统输入法（实验性虚拟键盘在 B站 App 内实测不弹），
# 改用真 DOM 输入：给每个注册的 LineEdit 盖一层透明命中区，点击后在同一手势内
# focus 顶部的原生输入条（键盘/中文输入法必弹），确定后把文本写回并按回车语义提交。

const SYNC_INTERVAL := 0.15

var _targets: Dictionary = {}
var _js_done: JavaScriptObject
var _sync_accum := 0.0

func _ready() -> void:
	if not OS.has_feature("web"):
		set_process(false)
		return
	_js_done = JavaScriptBridge.create_callback(_on_js_done)
	JavaScriptBridge.eval(_JS_SETUP, true)
	var win := JavaScriptBridge.get_interface("window")
	win.__dpDone = _js_done

# id 需全局唯一；attach 后该 LineEdit 在 Web 端的输入一律走 DOM 输入条。
func attach(id: String, line_edit: LineEdit) -> void:
	if not OS.has_feature("web") or line_edit == null:
		return
	line_edit.virtual_keyboard_enabled = false
	_targets[id] = line_edit

func _process(delta: float) -> void:
	_sync_accum += delta
	if _sync_accum < SYNC_INTERVAL:
		return
	_sync_accum = 0.0
	var root_win := get_tree().root
	var top_popup: Window = null
	for c in root_win.find_children("*", "Window", true, false):
		var cw := c as Window
		if cw != null and cw.visible:
			top_popup = cw
	var payload: Array = []
	for id in _targets:
		var le: LineEdit = _targets[id]
		if le == null or not is_instance_valid(le):
			continue
		var vis_now := le.is_visible_in_tree()
		var w := le.get_window()
		# 有弹窗打开时，压在下面的主窗口或其他弹窗里的输入框不能再铺透明命中层
		if vis_now and top_popup != null and w != top_popup:
			vis_now = false
		var r := Rect2()
		if vis_now:
			r = _clipped_global_rect(le)
			if r.size.x < 4.0 or r.size.y < 4.0:
				vis_now = false
		var entry := {"id": id, "visible": vis_now}
		if vis_now:
			# 嵌入式子窗口（弹窗卡片）里的控件坐标相对子窗口视口，需叠加子窗口位置
			if w != null and w != root_win:
				r.position += Vector2(w.position)
			entry["x"] = r.position.x
			entry["y"] = r.position.y
			entry["w"] = r.size.x
			entry["h"] = r.size.y
			entry["ph"] = le.placeholder_text
			entry["cur"] = le.text
		payload.append(entry)
	var vis := root_win.get_visible_rect().size
	JavaScriptBridge.eval("window.__dpSync && window.__dpSync(%s, %d, %d)" % [JSON.stringify(payload), int(vis.x), int(vis.y)], true)

# 按父级 clip_contents（如 ScrollContainer）裁切可视矩形，避免滚出可视区的输入框透明层溢出劫持点击
func _clipped_global_rect(ctrl: Control) -> Rect2:
	var r := ctrl.get_global_rect()
	var p := ctrl.get_parent()
	while p is Control:
		var pc := p as Control
		if pc.clip_contents:
			r = r.intersection(pc.get_global_rect())
			if r.size.x <= 0.0 or r.size.y <= 0.0:
				return Rect2()
		p = p.get_parent()
	return r

func _on_js_done(args: Array) -> void:
	if args.size() < 2 or args[1] == null:
		return
	var id := String(args[0])
	if not _targets.has(id):
		return
	var le: LineEdit = _targets[id]
	if le == null or not is_instance_valid(le):
		return
	var value := String(args[1])
	var changed := le.text != value
	le.text = value
	le.caret_column = value.length()
	if changed:
		le.text_changed.emit(value)
	le.text_submitted.emit(value)

# vw / vh 为 Godot 的可见设计尺寸（canvas_items + expand 时随屏幕长宽比变化；keep 时会居中留边，公式同样成立）。
const _JS_SETUP := """
(function(){
	if (window.__dpInit) return; window.__dpInit = true;
	var backdrop = document.createElement('div');
	backdrop.style.cssText = 'position:fixed;inset:0;z-index:950;display:none;background:rgba(16,23,26,.45)';
	var bar = document.createElement('div');
	bar.style.cssText = 'position:fixed;left:0;right:0;top:0;z-index:1000;display:none;background:#1b262a;padding:10px;padding-top:calc(10px + env(safe-area-inset-top, 0px));box-sizing:border-box;box-shadow:0 2px 12px rgba(0,0,0,.4)';
	var inp = document.createElement('input');
	inp.type = 'text';
	inp.style.cssText = 'width:calc(100% - 92px);font-size:16px;padding:10px 12px;border:1px solid #56b6c9;border-radius:6px;background:#f6f1e6;color:#1f2a2b;outline:none;box-sizing:border-box;vertical-align:middle';
	var ok = document.createElement('button');
	ok.textContent = '\\u786e\\u5b9a';
	ok.style.cssText = 'width:80px;margin-left:8px;font-size:16px;padding:10px 0;border:none;border-radius:6px;background:#c9824a;color:#fff7ee;vertical-align:middle';
	bar.appendChild(inp); bar.appendChild(ok);
	document.body.appendChild(backdrop); document.body.appendChild(bar);
	var proxies = {}; var active = null;
	function openBar(id){
		var p = proxies[id]; if (!p) return;
		active = id;
		inp.value = p.__cur || ''; inp.placeholder = p.__ph || '';
		backdrop.style.display = 'block'; bar.style.display = 'block';
		inp.focus();
		try { inp.setSelectionRange(inp.value.length, inp.value.length); } catch(e) {}
	}
	function finish(val){
		backdrop.style.display = 'none'; bar.style.display = 'none';
		inp.blur();
		if (active !== null && window.__dpDone) window.__dpDone(active, val);
		active = null;
	}
	ok.addEventListener('click', function(){ finish(inp.value); });
	backdrop.addEventListener('click', function(){ finish(null); });
	inp.addEventListener('keydown', function(e){
		if (e.isComposing || e.keyCode === 229) return;
		if (e.key === 'Enter') finish(inp.value);
		else if (e.key === 'Escape') finish(null);
	});
	window.__dpSync = function(list, vw, vh){
		var c = document.querySelector('canvas');
		if (!c || !vw || !vh) return;
		var r = c.getBoundingClientRect();
		var s = Math.min(r.width/vw, r.height/vh);
		var ox = r.left + (r.width - vw*s)/2, oy = r.top + (r.height - vh*s)/2;
		for (var i = 0; i < list.length; i++) {
			var it = list[i];
			var p = proxies[it.id];
			if (!p) {
				p = document.createElement('div');
				p.style.cssText = 'position:fixed;z-index:900;background:transparent;cursor:text';
				p.setAttribute('data-dp-input', it.id);
				(function(pid){ p.addEventListener('click', function(){ openBar(pid); }); })(it.id);
				document.body.appendChild(p);
				proxies[it.id] = p;
			}
			if (it.visible) {
				p.__ph = it.ph || ''; p.__cur = it.cur || '';
				p.style.left = (ox + it.x*s) + 'px';
				p.style.top = (oy + it.y*s) + 'px';
				p.style.width = (it.w*s) + 'px';
				p.style.height = (it.h*s) + 'px';
				p.style.display = 'block';
			} else {
				p.style.display = 'none';
			}
		}
	};
})();
"""
