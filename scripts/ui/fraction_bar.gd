class_name FractionBar
extends Control
## Článok batérie rozdelený na rovnaké dieliky, časť z nich nabitá. Ukazuje, čo zlomok znamená.

const COLORS := {"red": Color(1.0, 0.3, 0.35), "cyan": Color(0.2, 0.9, 1.0), "white": Color(0.92, 0.96, 1.0)}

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

var _case_style := _housing()


static func show_examples(container: VBoxContainer, specs: Array, dimensions: Vector2, animate := false) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
	container.visible = not specs.is_empty()
	for spec: Array in specs:
		var bar := FractionBar.new()
		bar.custom_minimum_size = dimensions
		bar.parts = spec[0]
		bar.filled = spec[1]
		var color_name: String = spec[2] if spec.size() > 2 else "cyan"
		bar.color = COLORS.get(color_name, COLORS["cyan"])
		container.add_child(bar)
		if animate and bar.filled > 0:
			bar.reveal = 0.0
			bar.create_tween().tween_property(bar, "reveal", 1.0, 0.25 + 0.05 * bar.filled)


func _draw() -> void:
	var case := Rect2(12, 0, size.x - 24, size.y)
	for x in [2.0, size.x - 16.0]:
		draw_rect(Rect2(x, size.y * 0.30, 14, size.y * 0.40), Color("#365571"))
	draw_style_box(_case_style, case)

	var chamber := case.grow(-6.0)
	draw_rect(chamber, Color("#0c1727"))
	# Rovnako dlhý celok v každom riadku. Čiary sedia presne na hraniciach dielikov.
	var part_width := chamber.size.x / parts
	var charge := minf(filled, parts) * clampf(reveal, 0.0, 1.0)
	for i in parts:
		var x := chamber.position.x + i * part_width
		var cell := Rect2(x + 2.0, chamber.position.y + 2.0, part_width - 4.0, chamber.size.y - 4.0)
		draw_rect(cell, color.darkened(0.83))
		draw_rect(cell, color.darkened(0.58), false, 1.0)
		var width := cell.size.x * clampf(charge - i, 0.0, 1.0)
		if width > 0.0:
			draw_rect(Rect2(cell.position, Vector2(width, cell.size.y)), color.darkened(0.14))
			draw_rect(Rect2(cell.position, Vector2(width, 5)), color.lightened(0.55))
			draw_rect(Rect2(cell.position + Vector2(0, cell.size.y - 5), Vector2(width, 5)), color.darkened(0.33))


static func _housing() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#172a40")
	style.border_color = Color("#50758c")
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	return style
