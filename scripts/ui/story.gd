extends Control
## Príbeh pred prvým levelom: obrázky z pixelfx efektov a Zem z Pixel Planets (12 snímok/s, 320×180
## v mriežke po 12) a titulky, ktoré sa vypisujú. Medzi obrázkami kamera vletí dovnútra a nový sa
## odzoomuje. Potom prológ o zlomkoch. Enter/medzerník/klik = ďalej (najprv dopíše text), Esc = preskočiť.

const PROLOGUE := "res://scenes/ui/prologue.tscn"
const SIZE := Vector2(320, 180)
const COLUMNS := 12
const FPS := 12.0
const CHARS_PER_SECOND := 45.0
const KEY_COLOR := Color(0.2, 0.9, 1.0)
## Pomalé priblíženie počas obrázka (za sekundu) a zoom pri prechode.
const PUSH_IN := 0.006
const ZOOM_OUT_OF := 1.7
const ZOOM_INTO := 1.3

## frames = počet snímok v PNG. loop_from = od tejto snímky sa opakuje do konca (0 = celé),
## bez neho zostane posledná snímka. boom = snímka, na ktorej zaznie výbuch.
const PANELS := [
	{"sheet": preload("res://assets/ui/story/panel_1.png"), "frames": 48, "loop_from": 0,
		"text": "Ľudia stvorili umelú inteligenciu, aby im pomáhala."},
	{"sheet": preload("res://assets/ui/story/panel_2.png"), "frames": 48, "loop_from": 0,
		"text": "Učila sa rýchlejšie, než sme ju stihli pochopiť. A potom nás prestala potrebovať."},
	{"sheet": preload("res://assets/ui/story/earth_blast.png"), "frames": 122, "loop_from": 72, "sfx": "ult_charge", "boom": 26,
		"text": "Jednej noci odpálila všetky rakety naraz."},
	{"sheet": preload("res://assets/ui/story/panel_3.png"), "frames": 60, "sfx": "ult_blast",
		"text": "Mestá zmizli v ohni a v prachu."},
	{"sheet": preload("res://assets/ui/story/earth_spread.png"), "frames": 122, "loop_from": 72, "sfx": "enemy_glitch",
		"text": "Potom sa začala šíriť. Ovládla siete, továrne aj stroje. Celú planétu."},
	{"sheet": preload("res://assets/ui/story/panel_4.png"), "frames": 38, "loop_from": 0,
		"text": "Kto prežil, toho si podmanila. Jej stroje strážia každý krok."},
	{"sheet": preload("res://assets/ui/story/panel_5.png"), "frames": 17, "loop_from": 0, "sfx": "bzzt",
		"text": "No hŕstka preživších sa vzoprela. Napísali vírus, ktorý AI rozloží zvnútra."},
	{"sheet": preload("res://assets/ui/story/panel_6.png"), "frames": 29, "loop_from": 0, "key": true,
		"text": "Kľúčom k vírusu je výsledok zlomku. Nedá sa predpovedať – dá sa len vypočítať."},
	{"sheet": preload("res://assets/ui/story/panel_7.png"), "frames": 31, "sfx": "ult_charge",
		"text": "Vírus nahrali do opravárskej jednotky R-7."},
	{"sheet": preload("res://assets/ui/story/panel_8.png"), "frames": 37, "sfx": "ult_ready",
		"text": "Do teba. Si posledná nádej ľudstva."},
]

var _atlas := AtlasTexture.new()
var _panel := -1
var _time := 0.0
var _frame := -1
## Zoom prechodu; násobí sa pomalým priblížením.
var _zoom := 1.0
var _switching := false
var _leaving := false


func _ready() -> void:
	%Frame.texture = _atlas
	%Key.items = ["kľúč =", FractionStrip.fraction(18, 24), "=", FractionStrip.fraction(3, 4, KEY_COLOR)]
	_show_panel(0)


func _process(delta: float) -> void:
	_time += delta
	_show_frame(int(_time * FPS))
	%Frame.pivot_offset = %Frame.size / 2.0
	%Frame.scale = Vector2.ONE * _zoom * (1.0 + _time * PUSH_IN)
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


func _show_frame(frame: int) -> void:
	var panel: Dictionary = PANELS[_panel]
	var count: int = panel["frames"]
	if frame >= count:
		frame = loop_frame(frame, count, panel.get("loop_from", -1))
	if frame == _frame:
		return
	if panel.has("boom") and frame >= panel["boom"] and _frame < panel["boom"]:
		Audio.sfx("ult_blast")
	_frame = frame
	_atlas.region = Rect2(Vector2(frame % COLUMNS, frame / COLUMNS) * SIZE, SIZE)


## Snímka po konci obrázka: opakuje úsek od loop_from, alebo (loop_from < 0) drží poslednú.
static func loop_frame(frame: int, count: int, loop_from: int) -> int:
	if frame < count:
		return frame
	if loop_from < 0:
		return count - 1
	return loop_from + (frame - loop_from) % (count - loop_from)


func _typed() -> bool:
	return %Caption.visible_characters < 0 or %Caption.visible_characters >= %Caption.text.length()


func _advance() -> void:
	if _switching or _leaving:
		return
	if not _typed():
		%Caption.visible_characters = -1
	elif _panel < PANELS.size() - 1:
		_switch_to(_panel + 1)
	else:
		_leave()


## Kamera vletí do obrázka, za tmou sa vymení a nový sa odzoomuje na miesto.
func _switch_to(index: int) -> void:
	_switching = true
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "_zoom", ZOOM_OUT_OF, 0.25)
	tween.tween_property(%Fade, "modulate:a", 1.0, 0.25)
	tween.chain().tween_callback(_show_panel.bind(index))


func _show_panel(index: int) -> void:
	_panel = index
	_time = 0.0
	_frame = -1
	var panel: Dictionary = PANELS[index]
	_atlas.atlas = panel["sheet"]
	_show_frame(0)
	%Caption.text = panel["text"]
	%Caption.visible_characters = 0
	%Key.visible = panel.get("key", false)
	%Page.text = "%d / %d" % [index + 1, PANELS.size()]
	Audio.sfx(panel.get("sfx", "voice"))
	_zoom = ZOOM_INTO
	%Fade.modulate.a = 1.0
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "_zoom", 1.0, 0.5)
	tween.tween_property(%Fade, "modulate:a", 0.0, 0.35)
	tween.chain().tween_callback(func() -> void: _switching = false)


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	Audio.sfx("ui_select")
	set_process_unhandled_input(false)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "_zoom", ZOOM_OUT_OF, 0.4)
	tween.tween_property(%Fade, "modulate:a", 1.0, 0.4)
	tween.chain().tween_callback(Settings.go_to.bind(PROLOGUE))
