class_name Battery
extends Control
## Batéria robota: 3 články = životy (analýza, kap. 7). Pri strate článok zhasne
## s iskrou. Posledný článok zámerne nebliká, aby hráč necítil tlak pri počítaní.

const CELL := Vector2(46, 24)
const GAP := 6.0
const FULL := Color(0.25, 1.0, 0.75)
const EMPTY := Color(0.12, 0.12, 0.15)

var max_cells := 3
var cells := 3

@onready var _sparks: CPUParticles2D = $Sparks


func _ready() -> void:
	custom_minimum_size = Vector2(max_cells * (CELL.x + GAP) + 14.0, CELL.y + 8.0)


func set_cells(value: int, spark := false) -> void:
	if spark and value < cells:
		_sparks.position = _cell_rect(value).get_center()
		_sparks.restart()
	cells = value
	queue_redraw()


func _draw() -> void:
	var body := Rect2(Vector2.ZERO, Vector2(max_cells * (CELL.x + GAP) + GAP, CELL.y + 8.0))
	draw_rect(body, Color(0.02, 0.02, 0.03, 0.85))
	draw_rect(body, Color(0.5, 0.55, 0.6), false, 2.0)
	draw_rect(Rect2(body.end.x, body.size.y / 2.0 - 6.0, 6.0, 12.0), Color(0.5, 0.55, 0.6))
	for i in max_cells:
		draw_rect(_cell_rect(i), FULL if i < cells else EMPTY)


func _cell_rect(index: int) -> Rect2:
	return Rect2(Vector2(GAP + index * (CELL.x + GAP), 4.0), CELL)
