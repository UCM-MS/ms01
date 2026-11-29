class_name AnswerWheel
extends Control
## Koleso odpovedí pre asistenciu: možnosti dookola stredu. Šípkou sa vyberie možnosť
## v danom smere a Enter ju potvrdí; ide to aj klávesom 1–4 alebo kliknutím.
## Tab prepína cieľ ako pri písaní.

signal picked(text: String)
signal next_target

const RADIUS := Vector2(125, 46)
const BUTTON := Vector2(120, 40)
const SELECTED := Color(0.3, 1.0, 1.0)
const ARROWS := {KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN, KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT}

var enabled := false

var _buttons: Array[Button] = []
var _directions: Array[Vector2] = []
var _selected := 0


## Možnosti sú zlomky alebo znaky (<, =, >); na tlačidle je ich text.
func set_choices(options: Array) -> void:
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
	_directions.clear()
	for i in options.size():
		var button := Button.new()
		button.text = "%d · %s" % [i + 1, options[i]]
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 24)
		button.custom_minimum_size = BUTTON
		button.pressed.connect(_pick.bind(str(options[i])))
		add_child(button)
		# Rozložené po kruhu od vrchu v smere hodín.
		var angle := TAU * i / options.size() - PI / 2.0
		var direction := Vector2(cos(angle), sin(angle))
		button.position = size / 2.0 + direction * RADIUS - BUTTON / 2.0
		_buttons.append(button)
		_directions.append(direction)
	_select(0)


func _input(event: InputEvent) -> void:
	if not enabled or not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	var index := key.physical_keycode - KEY_1
	if key.keycode >= KEY_KP_1 and key.keycode <= KEY_KP_9:
		index = key.keycode - KEY_KP_1
	if key.keycode == KEY_TAB:
		next_target.emit()
	elif ARROWS.has(key.keycode) and not _buttons.is_empty():
		_select(_closest(ARROWS[key.keycode]))
		Audio.sfx("ui_move")
	elif key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not _buttons.is_empty():
		_buttons[_selected].pressed.emit()
	elif index >= 0 and index < _buttons.size():
		_buttons[index].pressed.emit()
	else:
		return
	get_viewport().set_input_as_handled()


## Možnosť, ktorá na kolese leží najbližšie k smeru šípky.
func _closest(direction: Vector2) -> int:
	var best := 0
	for i in _directions.size():
		if _directions[i].dot(direction) > _directions[best].dot(direction) + 0.01:
			best = i
	return best


func _select(index: int) -> void:
	_selected = index
	for i in _buttons.size():
		_buttons[i].modulate = SELECTED if i == index else Color(1, 1, 1, 0.75)
		_buttons[i].scale = Vector2.ONE * (1.12 if i == index else 1.0)
		_buttons[i].pivot_offset = BUTTON / 2.0


func _pick(text: String) -> void:
	if enabled:
		Audio.sfx("key")
		picked.emit(text)
