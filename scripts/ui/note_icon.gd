class_name NoteIcon
extends Control
## Dessine la flèche d'un virage (plus la cotation est basse, plus la courbe est serrée).

var note: Dictionary = {}


func _draw() -> void:
	if note.is_empty():
		return
	var c := Color(1, 1, 1)
	var w := 11.0
	var kind := String(note["kind"])
	var cx := size.x * 0.5
	if kind != "turn":
		var col := Color(1.0, 0.8, 0.2)
		if kind == "ice":
			col = Color(0.6, 0.85, 1.0)
		elif kind == "finish":
			col = Color(0.4, 1.0, 0.5)
		draw_circle(Vector2(cx, size.y * 0.5), size.x * 0.32, col)
		var mark := "!" if kind != "finish" else "F"
		var font := ThemeDB.fallback_font
		var fs := 56
		var sw := font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(cx - sw * 0.5, size.y * 0.5 + fs * 0.36), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.05, 0.05, 0.05))
		return
	var dir := float(note["dir"])
	var sev := int(note["sev"])
	var hairpin := bool(note["hairpin"])
	var k := clampf((sev - 1) / 5.0, 0.0, 1.0)
	var ang := PI * 0.95 if hairpin else lerpf(PI * 0.62, PI * 0.22, k)
	var rad := 18.0 if hairpin else lerpf(22.0, 60.0, k)
	var pts := PackedVector2Array()
	var h := -PI * 0.5
	var p := Vector2(cx - dir * (rad * 0.45 if hairpin else rad * 0.25), size.y * 0.92)
	pts.append(p)
	p += Vector2(0, -26)
	pts.append(p)
	var steps := 14
	for i in steps:
		h += dir * ang / steps
		p += Vector2(cos(h), sin(h)) * (rad * ang / steps)
		pts.append(p)
	# Recadre le tracé dans la boîte
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	for q in pts:
		mn = mn.min(q)
		mx = mx.max(q)
	var head := 18.0
	mn -= Vector2(head, head)
	mx += Vector2(head, head)
	var sc := minf(1.0, minf(size.x / (mx.x - mn.x), size.y / (mx.y - mn.y)))
	var off := size * 0.5 - (mn + mx) * 0.5 * sc
	for i in pts.size():
		pts[i] = pts[i] * sc + off
	var col := Color(1.0, 0.55, 0.15) if sev <= 2 or hairpin else c
	draw_polyline(pts, col, w * sc, true)
	var end := pts[pts.size() - 1]
	var d := Vector2(cos(h), sin(h))
	var n := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([end + d * head * sc, end + n * head * 0.9 * sc, end - n * head * 0.9 * sc]), col)
