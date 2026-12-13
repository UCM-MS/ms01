class_name WorkshopMachine
extends Control
## Stroj vedľa dosky dielne (kreslený kódom): batéria ukazuje práve zostavený zlomok,
## svetlá sú jeho dieliky a po správnej odpovedi sa otvoria dvere. Len zobrazenie.

const TEAL := Color("#78e2d4")
const GOLD := Color("#ffc989")
const DARK := Color("#14232c")
const EDGE := Color("#49616d")
const RED := Color("#ff6b6b")
const FONT: Font = preload("res://assets/ui/font_bold.tres")

var numerator := 0
var denominator := 1
var _level := 0.0
var _door := 0.0
var _door_goal := 0.0
var _flicker := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(120, 0)
	mouse_filter = MOUSE_FILTER_IGNORE


func show_value(num: int, den: int) -> void:
	numerator = num
	denominator = maxi(den, 1)
	_animate()


## Správna odpoveď: dvere sa otvoria a svetlá zasvietia.
func power_up() -> void:
	_door_goal = 1.0
	Audio.sfx("machine_on")
	_animate()


## Zlá odpoveď: krátke blikanie bez zmeny hodnoty.
func fail() -> void:
	_flicker = 0.4
	_animate()


## Nová úloha: dvere sa zatvoria.
func reset() -> void:
	_door_goal = 0.0
	_animate()


func _animate() -> void:
	if Settings.reduced_motion:
		_level = _goal()
		_door = _door_goal
		_flicker = 0.0
	set_process(true)
	queue_redraw()


func _goal() -> float:
	return clampf(float(numerator) / denominator, 0.0, 1.0)


func _process(delta: float) -> void:
	_level = move_toward(_level, _goal(), delta * 1.6)
	_door = move_toward(_door, _door_goal, delta * 1.4)
	_flicker = maxf(_flicker - delta, 0.0)
	queue_redraw()
	if _level == _goal() and _door == _door_goal and _flicker == 0.0:
		set_process(false)


func _draw() -> void:
	var off := _flicker > 0.0 and int(_flicker * 30.0) % 2 == 0
	var glow := RED if _flicker > 0.0 else TEAL
	# Batéria: náplň po hodnotu zlomku.
	var battery := Rect2(10, 14, 34, size.y - 52)
	draw_rect(battery, DARK)
	var fill := battery.size.y * _level
	if not off:
		draw_rect(Rect2(battery.position.x, battery.end.y - fill, battery.size.x, fill), glow.darkened(0.35))
	draw_rect(battery, EDGE, false, 2.0)
	draw_rect(Rect2(battery.position.x + 10, battery.position.y - 6, 14, 6), EDGE)
	var caption := "%d/%d" % [numerator, denominator]
	draw_string(FONT, Vector2(4, size.y - 16), caption, HORIZONTAL_ALIGNMENT_CENTER, 46, 17, glow)
	# Svetlá: jedno na dielik (najviac 12), zasvietia sa podľa čitateľa.
	var lights := mini(denominator, 12)
	var gap := (battery.size.y) / maxf(lights, 1)
	for i in lights:
		var at := Vector2(60, battery.end.y - gap * (i + 0.5))
		var lit := i < numerator and not off
		draw_circle(at, minf(gap * 0.32, 6.0), glow if lit else EDGE)
	# Dvere: dve krídla, ktoré sa po správnej odpovedi rozídu.
	var frame := Rect2(76, 14, 36, battery.size.y)
	draw_rect(frame, Color("#0b141a"))
	if _door > 0.05:
		draw_rect(frame.grow(-4), Color(GOLD, 0.25 * _door))
	var leaf := frame.size.x / 2.0 * (1.0 - _door)
	draw_rect(Rect2(frame.position, Vector2(leaf, frame.size.y)), Color("#3c4a54"))
	draw_rect(Rect2(frame.end.x - leaf, frame.position.y, leaf, frame.size.y), Color("#3c4a54"))
	draw_rect(frame, GOLD if _door > 0.95 else EDGE, false, 2.0)
