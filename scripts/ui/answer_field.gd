class_name AnswerField
extends Label
## Pole na odpoveď. Číslice berieme podľa fyzickej klávesy, aby horný rad fungoval
## aj na slovenskej klávesnici bez Shiftu. Lomka ide aj klávesom vedľa pravého Shiftu.

signal submitted(text: String)
signal next_target

const MAX_LENGTH := 9

var enabled := false:
	set(value):
		enabled = value
		_refresh()

var _text := ""
var _blink := 0.0


func clear() -> void:
	_text = ""
	_refresh()


func _process(delta: float) -> void:
	_blink += delta
	_refresh()


func _input(event: InputEvent) -> void:
	if not enabled or not event is InputEventKey or not event.pressed:
		return
	var key := event as InputEventKey
	match key.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if not key.echo and not _text.strip_edges().is_empty():
				submitted.emit(_text)
		KEY_BACKSPACE:
			_text = _text.left(-1)
		KEY_TAB:
			if not key.echo:
				next_target.emit()
		_:
			var typed := _typed_char(key)
			if typed.is_empty():
				return
			if _text.length() < MAX_LENGTH:
				_text += typed
				Audio.sfx("key", randf_range(0.95, 1.05))
	_refresh()
	get_viewport().set_input_as_handled()


func _typed_char(key: InputEventKey) -> String:
	if key.unicode == "/".unicode_at(0) or key.keycode == KEY_KP_DIVIDE or key.physical_keycode == KEY_SLASH:
		return "/"
	# Znaky na porovnávanie; na slovenskej klávesnici sú < a > len cez AltGr,
	# preto ich dáva aj čiarka a bodka.
	if key.unicode > 0 and char(key.unicode) in ["<", ">", "="]:
		return char(key.unicode)
	if key.physical_keycode == KEY_COMMA:
		return "<"
	if key.physical_keycode == KEY_PERIOD:
		return ">"
	if key.physical_keycode >= KEY_0 and key.physical_keycode <= KEY_9:
		return str(key.physical_keycode - KEY_0)
	if key.keycode >= KEY_KP_0 and key.keycode <= KEY_KP_9:
		return str(key.keycode - KEY_KP_0)
	return ""


func _refresh() -> void:
	# Výzva > a blikajúci podčiarkovník ako na ikone terminálu.
	var cursor := "_" if enabled and fmod(_blink, 0.9) < 0.45 else " "
	text = "> " + _text + cursor
