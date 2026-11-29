extends Control
## Príbeh pred prvým levelom: obrázky z pixelfx efektov (12 snímok/s, 320×180 v mriežke po 12)
## a titulky, ktoré sa vypisujú. Potom prológ o zlomkoch. Enter/medzerník/klik = ďalej (najprv dopíše text), Esc = preskočiť.

const PROLOGUE := "res://scenes/ui/prologue.tscn"
const SIZE := Vector2(320, 180)
const COLUMNS := 12
const FPS := 12.0
const CHARS_PER_SECOND := 45.0
const KEY_COLOR := Color(0.2, 0.9, 1.0)

## frames = počet snímok v PNG, loop = opakuje sa, inak zostane posledná snímka.
const PANELS := [
	{"sheet": preload("res://assets/ui/story/panel_1.png"), "frames": 48, "loop": true,
		"text": "Ľudia stvorili umelú inteligenciu, aby im pomáhala."},
	{"sheet": preload("res://assets/ui/story/panel_2.png"), "frames": 48, "loop": true,
		"text": "Učila sa rýchlejšie, než sme ju stihli pochopiť. A potom nás prestala potrebovať."},
	{"sheet": preload("res://assets/ui/story/panel_3.png"), "frames": 60, "loop": false, "sfx": "ult_blast",
		"text": "Jednej noci odpálila všetky rakety."},
	{"sheet": preload("res://assets/ui/story/panel_4.png"), "frames": 38, "loop": true,
		"text": "Kto prežil, toho si podmanila. Jej stroje strážia každý krok."},
	{"sheet": preload("res://assets/ui/story/panel_5.png"), "frames": 17, "loop": true, "sfx": "bzzt",
		"text": "No hŕstka preživších sa vzoprela. Napísali vírus, ktorý AI rozloží zvnútra."},
	{"sheet": preload("res://assets/ui/story/panel_6.png"), "frames": 29, "loop": true, "key": true,
		"text": "Kľúčom k vírusu je výsledok zlomku. Nedá sa predpovedať – dá sa len vypočítať."},
	{"sheet": preload("res://assets/ui/story/panel_7.png"), "frames": 31, "loop": false, "sfx": "ult_charge",
		"text": "Vírus nahrali do opravárskej jednotky R-7."},
	{"sheet": preload("res://assets/ui/story/panel_8.png"), "frames": 37, "loop": false, "sfx": "ult_ready",
		"text": "Do teba. Si posledná nádej ľudstva."},
]

var _atlas := AtlasTexture.new()
var _panel := -1
var _time := 0.0
var _leaving := false


func _ready() -> void:
	%Frame.texture = _atlas
	%Key.items = ["kľúč =", FractionStrip.fraction(18, 24), "=", FractionStrip.fraction(3, 4, KEY_COLOR)]
	_show_panel(0)


func _process(delta: float) -> void:
	_time += delta
	var panel: Dictionary = PANELS[_panel]
	var frame := int(_time * FPS)
	frame = frame % panel["frames"] if panel["loop"] else mini(frame, panel["frames"] - 1)
	_atlas.region = Rect2(Vector2(frame % COLUMNS, frame / COLUMNS) * SIZE, SIZE)
	if not _typed():
		%Caption.visible_characters = int(_time * CHARS_PER_SECOND)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_leave()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_RIGHT]:
			_advance()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		_advance()
		get_viewport().set_input_as_handled()


func _typed() -> bool:
	return %Caption.visible_characters < 0 or %Caption.visible_characters >= %Caption.text.length()


func _advance() -> void:
	if not _typed():
		%Caption.visible_characters = -1
	elif _panel < PANELS.size() - 1:
		_show_panel(_panel + 1)
	else:
		_leave()


func _show_panel(index: int) -> void:
	_panel = index
	_time = 0.0
	var panel: Dictionary = PANELS[index]
	_atlas.atlas = panel["sheet"]
	%Caption.text = panel["text"]
	%Caption.visible_characters = 0
	%Key.visible = panel.get("key", false)
	%Page.text = "%d / %d" % [index + 1, PANELS.size()]
	Audio.sfx(panel.get("sfx", "voice"))
	%Fade.modulate.a = 1.0
	create_tween().tween_property(%Fade, "modulate:a", 0.0, 0.35)


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	Audio.sfx("ui_select")
	set_process_unhandled_input(false)
	var tween := create_tween()
	tween.tween_property(%Fade, "modulate:a", 1.0, 0.4)
	tween.tween_callback(Settings.go_to.bind(PROLOGUE))
