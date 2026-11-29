class_name FractionBar
extends Control
## Článok batérie rozdelený na rovnaké dieliky, časť z nich nabitá. Ukazuje, čo zlomok znamená.

@export var parts := 4:
	set(value):
		parts = maxi(value, 1)
		queue_redraw()
@export var filled := 1:
	set(value):
		filled = value
		queue_redraw()
@export var color := Color(0.2, 0.9, 1.0)
## 0..1: koľko z nabitých dielikov sa už ukázalo (na postupné nabíjanie).
var reveal := 1.0:
	set(value):
		reveal = value
		queue_redraw()


func _draw() -> void:
	var gap := 6.0
	var piece := (size.x - gap * (parts - 1)) / parts
	var shown := ceili(reveal * filled)
	for i in parts:
		var rect := Rect2(i * (piece + gap), 0.0, piece, size.y)
		if i < shown:
			draw_rect(rect, color)
			draw_rect(Rect2(rect.position, Vector2(rect.size.x, 6.0)), color.lightened(0.5))
		else:
			draw_rect(rect, Color(0.06, 0.07, 0.1))
		draw_rect(rect, color.darkened(0.3), false, 3.0)
