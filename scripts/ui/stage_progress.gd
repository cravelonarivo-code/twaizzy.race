class_name StageProgress
extends Control
## Barre de progression de la spéciale avec marqueurs des intermédiaires.

var frac := 0.0
var splits: Array = []


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0, 0, 0, 0.45))
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(frac, 0.0, 1.0), size.y)), Color(1.0, 0.48, 0.1, 0.9))
	for s in splits:
		var x := size.x * float(s)
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(1, 1, 1, 0.9), 3.0)
	draw_rect(r, Color(1, 1, 1, 0.5), false, 2.0)
