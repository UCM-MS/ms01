class_name AnswerWheel
extends Control
## Koleso odpovedí pre asistenciu: kruh rozdelený na výseky (3–5 podľa obtiažnosti) so
## stredom. Šípka hore/dole vyberie výsek v tom smere, doľava/doprava ide po kruhu,
## Enter potvrdí. Ide to aj klávesom 1–5 alebo kliknutím. Tab prepína cieľ ako pri písaní.

signal picked(text: String)
signal next_target

const HOLE := 0.34  # polomer stredu voči kolesu
const GAP := 5.0  # šírka medzery medzi výsekmi v pixeloch
const FILL := Color(0.05, 0.06, 0.09, 0.92)
const FILL_SELECTED := Color(0.08, 0.5, 0.6, 0.95)
const EDGE := Color(0.16, 0.9, 1.0, 0.45)
const TEXT := Color(0.88, 0.94, 1.0)
const DIM := Color(0.55, 0.6, 0.66)

var enabled := false

var _options: Array[String] = []
var _selected := 0
var _previous := -1
## 0 → 1 po zmene výberu: nový výsek sa plynulo vysunie, predošlý zasunie.
var _pop := 1.0:
	set(value):
		_pop = value
		queue_redraw()
## 0 → 1 pri nových možnostiach: koleso sa zväčší a zjaví.
var _appear := 1.0:
	set(value):
		_appear = value
		queue_redraw()
var _tween: Tween
var _pop_tween: Tween


## Možnosti sú zlomky alebo znaky (<, =, >); vo výseku je ich text.
func set_choices(options: Array) -> void:
	_options.clear()
	for option: Variant in options:
		_options.append(str(option))
	_selected = 0
	_previous = -1
	_pop = 1.0
	if _tween != null:
		_tween.kill()
	_appear = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "_appear", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _input(event: InputEvent) -> void:
	if not enabled or not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	var index := key.physical_keycode - KEY_1
	if key.keycode >= KEY_KP_1 and key.keycode <= KEY_KP_9:
		index = key.keycode - KEY_KP_1
	var count := _options.size()
	if key.keycode == KEY_TAB:
		next_target.emit()
	elif count == 0:
		return
	elif key.keycode in [KEY_UP, KEY_DOWN]:
		_select(_closest(Vector2.UP if key.keycode == KEY_UP else Vector2.DOWN))
		Audio.sfx("ui_move")
	elif key.keycode in [KEY_LEFT, KEY_RIGHT]:
		_select((_selected + (1 if key.keycode == KEY_RIGHT else -1) + count) % count)
		Audio.sfx("ui_move")
	elif key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_pick(_selected)
	elif index >= 0 and index < count:
		_pick(index)
	else:
		return
	get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	var index := _sector_at(event.position) if event is InputEventMouse else -1
	if index < 0:
		return
	if event is InputEventMouseMotion and index != _selected:
		_select(index)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_pick(index)
		accept_event()


func _draw() -> void:
	var count := _options.size()
	if count == 0:
		return
	var center := size / 2.0
	var outer := minf(size.x, size.y) / 2.0 - 10.0
	var inner := outer * HOLE
	var font := get_theme_default_font()
	var scale := lerpf(0.8, 1.0, _appear)
	draw_set_transform(center * (1.0 - scale), 0.0, Vector2.ONE * scale)
	var alpha := _appear
	for i in count:
		var chosen := i == _selected
		# Ako veľmi je výsek vybraný (0–1); predošlý výber dobieha opačne.
		var amount := _pop if chosen else (1.0 - _pop if i == _previous else 0.0)
		var grow := 8.0 * amount
		var mid := _angle(i)
		var push := Vector2.from_angle(mid) * grow
		var points := _sector(center + push, inner + grow * 0.5, outer + grow, mid - PI / count, mid + PI / count)
		draw_colored_polygon(points, _fade(FILL.lerp(FILL_SELECTED, amount), alpha))
		points.append(points[0])
		draw_polyline(points, _fade(EDGE.lerp(Color(0.6, 1.0, 1.0), amount), alpha), 1.0 + amount)
		# Text v strede výseku, číslo klávesy bližšie k okraju.
		var spot := center + push + Vector2.from_angle(mid) * (inner + outer) * 0.5
		var font_size := roundi(26 + 4 * amount)
		draw_string(font, spot + Vector2(-60, font_size * 0.35), _options[i], HORIZONTAL_ALIGNMENT_CENTER, 120, font_size, _fade(TEXT.lerp(Color.WHITE, amount), alpha))
		# Číslo v rohu výseku pri okraji, aby nezavadzalo textu.
		var tip := center + push + Vector2.from_angle(mid - PI / count * 0.6) * (outer - 14.0)
		draw_string(font, tip + Vector2(-20, 6), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 40, 15, _fade(DIM, alpha))
	draw_circle(center, inner - GAP, _fade(FILL, alpha))
	draw_arc(center, inner - GAP, 0, TAU, 48, _fade(EDGE, alpha), 1.0)
	draw_string(font, center + Vector2(-40, 5), "ENTER", HORIZONTAL_ALIGNMENT_CENTER, 80, 14, _fade(DIM, alpha))


func _fade(color: Color, alpha: float) -> Color:
	return Color(color, color.a * alpha)


## Výsek medzi uhlami `from` a `to`; medzera medzi výsekmi má všade rovnakú šírku.
func _sector(center: Vector2, inner: float, outer: float, from: float, to: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var steps := 16
	var out_gap := GAP / outer
	var in_gap := GAP / inner
	for s in steps + 1:
		points.append(center + Vector2.from_angle(lerpf(from + out_gap, to - out_gap, float(s) / steps)) * outer)
	for s in steps + 1:
		points.append(center + Vector2.from_angle(lerpf(to - in_gap, from + in_gap, float(s) / steps)) * inner)
	return points


## Výseky idú od vrchu v smere hodín.
func _angle(index: int) -> float:
	return TAU * index / _options.size() - PI / 2.0


func _sector_at(point: Vector2) -> int:
	var offset := point - size / 2.0
	var outer := minf(size.x, size.y) / 2.0
	if _options.is_empty() or offset.length() < outer * HOLE or offset.length() > outer:
		return -1
	var step := TAU / _options.size()
	return posmod(roundi((offset.angle() + PI / 2.0) / step), _options.size())


## Výsek, ktorý na kolese leží najbližšie k smeru šípky.
func _closest(direction: Vector2) -> int:
	var best := 0
	for i in _options.size():
		if Vector2.from_angle(_angle(i)).dot(direction) > Vector2.from_angle(_angle(best)).dot(direction) + 0.01:
			best = i
	return best


func _select(index: int) -> void:
	if index == _selected:
		return
	_previous = _selected
	_selected = index
	_pop = 0.0
	if _pop_tween != null:
		_pop_tween.kill()
	_pop_tween = create_tween()
	_pop_tween.tween_property(self, "_pop", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _pick(index: int) -> void:
	if enabled and index < _options.size():
		_selected = index
		queue_redraw()
		Audio.sfx("key")
		picked.emit(_options[index])
