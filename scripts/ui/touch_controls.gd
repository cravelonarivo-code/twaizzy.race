class_name TouchControls
extends Control
## Pédales et boutons tactiles multi-touch (gaz, frein, frein à main, et
## flèches de direction si le mode "boutons" est choisi).

var buttons: Array = []
var input: CarInput
var _mouse_btn := -1
var force_buttons := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout)
	Game.settings_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var s := size
	if s.x < 10.0:
		return
	var m := UiKit.safe_margins(self)
	var pad := 22.0
	var right := s.x - m.z - pad
	var bottom := s.y - m.w - pad
	var left := m.x + pad
	var steer_buttons := String(Game.settings["steer_mode"]) == "buttons" or force_buttons
	var old_touches := {}
	for b in buttons:
		old_touches[b["action"]] = b["touches"]
	buttons.clear()
	_add("accelerate", "GAZ", Rect2(right - 230, bottom - 290, 230, 290), Color(0.25, 0.8, 0.35))
	if steer_buttons:
		_add("brake", "FREIN", Rect2(right - 230 - 20 - 190, bottom - 200, 190, 200), Color(0.95, 0.3, 0.25))
		_add("handbrake", "FREIN\nÀ MAIN", Rect2(right - 230 - 20 - 190, bottom - 200 - 20 - 130, 190, 130), Color(1.0, 0.7, 0.15))
		_add("steer_left", "<", Rect2(left, bottom - 200, 180, 200), Color(0.8, 0.85, 0.95))
		_add("steer_right", ">", Rect2(left + 200, bottom - 200, 180, 200), Color(0.8, 0.85, 0.95))
	else:
		_add("brake", "FREIN", Rect2(left, bottom - 230, 210, 230), Color(0.95, 0.3, 0.25))
		_add("handbrake", "FREIN\nÀ MAIN", Rect2(left + 230, bottom - 150, 180, 150), Color(1.0, 0.7, 0.15))
	for b in buttons:
		if old_touches.has(b["action"]):
			b["touches"] = old_touches[b["action"]]
	queue_redraw()


func relayout() -> void:
	_layout()


func _add(action: String, text: String, rect: Rect2, color: Color) -> void:
	buttons.append({"action": action, "text": text, "rect": rect, "color": color, "touches": [], "down": false})


func _hit(p: Vector2) -> int:
	for i in buttons.size():
		var r: Rect2 = buttons[i]["rect"]
		if r.grow(14.0).has_point(p):
			return i
	return -1


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var changed := false
	if event is InputEventScreenTouch:
		var p := _to_local(event.position)
		if event.pressed:
			var i := _hit(p)
			if i >= 0:
				buttons[i]["touches"].append(event.index)
				changed = true
		else:
			for b in buttons:
				if b["touches"].has(event.index):
					b["touches"].erase(event.index)
					changed = true
	elif event is InputEventScreenDrag:
		var p := _to_local(event.position)
		var i := _hit(p)
		for j in buttons.size():
			var t: Array = buttons[j]["touches"]
			if t.has(event.index) and j != i:
				t.erase(event.index)
				changed = true
		if i >= 0 and not buttons[i]["touches"].has(event.index):
			buttons[i]["touches"].append(event.index)
			changed = true
	elif event is InputEventMouseButton and not DisplayServer.is_touchscreen_available():
		if event.button_index == MOUSE_BUTTON_LEFT:
			var p := _to_local(event.position)
			if event.pressed:
				var i := _hit(p)
				if i >= 0:
					buttons[i]["touches"].append(-1)
					changed = true
			else:
				for b in buttons:
					if b["touches"].has(-1):
						b["touches"].erase(-1)
						changed = true
	if changed:
		_sync()


func _to_local(p: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * p


func _sync() -> void:
	var ts := 0.0
	for b in buttons:
		var down: bool = not b["touches"].is_empty()
		var action: String = b["action"]
		if action == "steer_left":
			if down:
				ts -= 1.0
		elif action == "steer_right":
			if down:
				ts += 1.0
		elif down != bool(b["down"]):
			if down:
				Input.action_press(action)
			else:
				Input.action_release(action)
		b["down"] = down
	if input:
		input.touch_steer = ts
	queue_redraw()


func release_all() -> void:
	for b in buttons:
		b["touches"].clear()
	_sync()
	for a in ["accelerate", "brake", "handbrake"]:
		Input.action_release(a)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for b in buttons:
		var hit: Rect2 = b["rect"]
		var c: Color = b["color"]
		var down: bool = b["down"]
		# Zone tactile large, mais dessin plus petit et discret au centre
		var vs := Vector2(minf(hit.size.x * 0.82, 175.0), minf(hit.size.y * 0.78, 175.0))
		var r := Rect2(hit.get_center() - vs * 0.5, vs)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(c.r * 0.6, c.g * 0.6, c.b * 0.6, 0.55) if down else Color(0.04, 0.05, 0.07, 0.3)
		sb.border_color = Color(c.r, c.g, c.b, 0.95 if down else 0.7)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(int(minf(vs.x, vs.y) * 0.32))
		sb.anti_aliasing = true
		draw_style_box(sb, r)
		var txt := String(b["text"])
		if txt == "<" or txt == ">":
			var cx := r.position.x + r.size.x * 0.5
			var cy := r.position.y + r.size.y * 0.5
			var d := -1.0 if txt == "<" else 1.0
			draw_colored_polygon(PackedVector2Array([Vector2(cx + d * 30, cy), Vector2(cx - d * 20, cy - 32), Vector2(cx - d * 20, cy + 32)]), Color(1, 1, 1, 0.85))
			continue
		var lines := txt.split("\n")
		var fs := 26 if lines.size() == 1 else 20
		if String(b["text"]).length() <= 1:
			fs = 56
		var total_h := lines.size() * fs * 1.15
		for li in lines.size():
			var w := font.get_string_size(lines[li], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var pos := Vector2(r.position.x + (r.size.x - w) * 0.5, r.position.y + (r.size.y - total_h) * 0.5 + fs * (li + 0.85) * 1.15)
			draw_string_outline(font, pos, lines[li], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.6))
			draw_string(font, pos, lines[li], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9))
