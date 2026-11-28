extends CanvasLayer
## Úvod pri štarte hry: logo naskočí s glitchom, čepeľ ho prekryje, úder, a rez sa otvorí rovno na hlavné menu.
## Snímky 320×180 sú v mriežke v jednom PNG (vyrobené z pixelfx efektov). Menu sa načíta pod úvod, kým je
## obrazovka zakrytá, preto je úvod CanvasLayer a po výmene scény ešte dobehne. Hocijaká klávesa alebo klik preskočí.

const FRAMES: Texture2D = preload("res://assets/ui/intro.png")
const MENU := "res://scenes/ui/main_menu.tscn"
const SIZE := Vector2(320, 180)
const COLUMNS := 12
const FRAME_COUNT := 56
const FPS := 16.0
const SLASH_FRAME := 28
const IMPACT_FRAME := 36
## Prvá snímka, keď je obrazovka celá zakrytá a dá sa pod ňou vymeniť scéna.
const SWAP_FRAME := 38
const SHAKE_FRAMES := 5

var _atlas := AtlasTexture.new()
var _time := 0.0
var _frame := -1
var _swapped := false


func _ready() -> void:
	_atlas.atlas = FRAMES
	%Frame.texture = _atlas
	_show(0)


func _process(delta: float) -> void:
	_time += delta
	var frame := int(_time * FPS)
	if frame >= FRAME_COUNT:
		_skip()
		return
	_show(frame)
	var shake := IMPACT_FRAME + SHAKE_FRAMES - frame
	if frame >= IMPACT_FRAME and shake > 0:
		# zväčšené, aby pri trasení nebolo vidno okraj
		%Frame.pivot_offset = %Frame.size / 2.0
		%Frame.scale = Vector2.ONE * 1.05
		%Frame.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 3.0
	else:
		%Frame.scale = Vector2.ONE
		%Frame.position = Vector2.ZERO
	if frame >= SWAP_FRAME:
		_swap()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
		_skip()


func _show(frame: int) -> void:
	if frame == _frame:
		return
	if frame >= SLASH_FRAME and _frame < SLASH_FRAME:
		Audio.sfx("ult_charge")
	if frame >= IMPACT_FRAME and _frame < IMPACT_FRAME:
		Audio.sfx("enemy_break")
	_frame = frame
	_atlas.region = Rect2(Vector2(frame % COLUMNS, frame / COLUMNS) * SIZE, SIZE)


## Úvod sa odpojí od current_scene, aby ho change_scene nezmazal, a menu sa načíta pod neho.
func _swap() -> void:
	if _swapped:
		return
	_swapped = true
	get_tree().current_scene = null
	Settings.go_to(MENU)


func _skip() -> void:
	_swap()
	queue_free()
