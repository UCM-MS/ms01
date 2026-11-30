class_name Battery
extends Control
## Batéria robota: jeden pás nabitia, 3 články = životy (analýza, kap. 7). Pri strate sa pás
## plynulo skráti s iskrou a zmení farbu (zelená → žltá → červená). Posledný článok zámerne
## nebliká, aby hráč necítil tlak pri počítaní.

const BAR := Vector2(150, 24)
const COLORS := [Color(1.0, 0.25, 0.3), Color(1.0, 0.8, 0.2), Color(0.25, 1.0, 0.75)]
const EMPTY := Color(0.12, 0.12, 0.15)

var max_cells := 3
var cells := 3
## Zobrazené nabitie 0–1; tween ho posúva k cells / max_cells.
var _charge := 1.0

@onready var _sparks: CPUParticles2D = $Sparks


func _ready() -> void:
	custom_minimum_size = BAR + Vector2(14.0, 8.0)


func set_cells(value: int, spark := false) -> void:
	var target := float(value) / max_cells
	if spark and value < cells:
		_sparks.position = Vector2(4.0 + BAR.x * target, 4.0 + BAR.y / 2.0)
		_sparks.restart()
	cells = value
	create_tween().tween_method(_set_charge, _charge, target, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_charge(value: float) -> void:
	_charge = value
	queue_redraw()


func _draw() -> void:
	var body := Rect2(Vector2.ZERO, BAR + Vector2(8.0, 8.0))
	draw_rect(body, Color(0.02, 0.02, 0.03, 0.85))
	draw_rect(body, Color(0.5, 0.55, 0.6), false, 2.0)
	draw_rect(Rect2(body.end.x, body.size.y / 2.0 - 6.0, 6.0, 12.0), Color(0.5, 0.55, 0.6))
	var inner := Rect2(Vector2(4.0, 4.0), BAR)
	draw_rect(inner, EMPTY)
	var color: Color = COLORS[clampi(ceili(_charge * max_cells) - 1, 0, COLORS.size() - 1)]
	draw_rect(Rect2(inner.position, Vector2(BAR.x * _charge, BAR.y)), color)
	# Jemné rysky medzi článkami, aby bolo vidieť, koľko zostáva.
	for i in range(1, max_cells):
		var x := inner.position.x + BAR.x * i / max_cells
		draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), Color(0.02, 0.02, 0.03, 0.6), 2.0)
