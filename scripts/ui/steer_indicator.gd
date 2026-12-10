class_name SteerIndicator
extends Control
## Petit indicateur de braquage (utile avec l'inclinaison).

var value := 0.0


func _draw() -> void:
	var mid := size.x * 0.5
	draw_rect(Rect2(0, size.y * 0.35, size.x, size.y * 0.3), Color(0, 0, 0, 0.35))
	draw_line(Vector2(mid, 0), Vector2(mid, size.y), Color(1, 1, 1, 0.5), 2.0)
	var x := mid + value * mid
	draw_rect(Rect2(minf(mid, x), size.y * 0.35, absf(x - mid), size.y * 0.3), Color(1.0, 0.48, 0.1, 0.8))
	draw_circle(Vector2(x, size.y * 0.5), size.y * 0.42, Color(1, 1, 1, 0.95))
