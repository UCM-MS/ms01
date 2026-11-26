extends Control
## Úvod pri štarte hry: čepeľ rozsekne logo, potom sa otvorí hlavné menu.
## Snímky sú vedľa seba v jednom PNG. Hocijaká klávesa alebo klik úvod preskočí.

const FRAMES: Texture2D = preload("res://assets/ui/intro_slash.png")
const MENU := "res://scenes/ui/main_menu.tscn"
const FRAME_WIDTH := 136
const FPS := 16.0
const IMPACT_FRAME := 14
const HOLD_AFTER := 0.5

var _atlas := AtlasTexture.new()
var _frame_count := FRAMES.get_width() / FRAME_WIDTH
var _time := 0.0
var _frame := -1
var _leaving := false


func _ready() -> void:
	_atlas.atlas = FRAMES
	%Logo.texture = _atlas
	_show(0)


func _process(delta: float) -> void:
	if _leaving:
		return
	_time += delta
	_show(mini(int(_time * FPS), _frame_count - 1))
	if _time >= _frame_count / FPS + HOLD_AFTER:
		_leave()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		_leave()


func _show(frame: int) -> void:
	if frame == _frame:
		return
	if frame >= IMPACT_FRAME and _frame < IMPACT_FRAME:
		Audio.sfx("enemy_break")
	_frame = frame
	_atlas.region = Rect2(frame * FRAME_WIDTH, 0, FRAME_WIDTH, FRAMES.get_height())


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	var tween := create_tween()
	tween.tween_property(%Logo, "modulate:a", 0.0, 0.35)
	tween.tween_callback(Settings.go_to.bind(MENU))
