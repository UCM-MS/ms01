class_name AnswerWheel
extends Control
## Koleso odpovedí pre asistenciu: možnosti dookola stredu, vyberá sa klávesom 1–4
## alebo kliknutím. Tab prepína cieľ ako pri písaní.

signal picked(text: String)
signal next_target

const RADIUS := Vector2(125, 46)
const BUTTON := Vector2(120, 40)

var enabled := false

var _buttons: Array[Button] = []


## Možnosti sú zlomky alebo znaky (<, =, >); na tlačidle je ich text.
func set_choices(options: Array) -> void:
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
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
		button.position = size / 2.0 + Vector2(cos(angle), sin(angle)) * RADIUS - BUTTON / 2.0
		_buttons.append(button)


func _input(event: InputEvent) -> void:
	if not enabled or not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	var index := key.physical_keycode - KEY_1
	if key.keycode >= KEY_KP_1 and key.keycode <= KEY_KP_9:
		index = key.keycode - KEY_KP_1
	if key.keycode == KEY_TAB:
		next_target.emit()
	elif index >= 0 and index < _buttons.size():
		_buttons[index].pressed.emit()
	else:
		return
	get_viewport().set_input_as_handled()


func _pick(text: String) -> void:
	if enabled:
		Audio.sfx("key")
		picked.emit(text)
