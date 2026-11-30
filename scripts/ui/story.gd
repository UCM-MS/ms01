extends Control
## Príbeh pred prvým levelom (loď OPTIMUM) ako animované pixelové scény 320×180: vesmír z PixelSpaceBackgrounds,
## planéta z cozy-space-backdrops, loď, kryokomora a R-7 upečené z 3D modelov. Každý obrázok skladá vrstvy
## a tweeny v %World. Titulky sa vypisujú. Medzi obrázkami kamera vletí dovnútra a nový sa odzoomuje.
## Potom prológ o zlomkoch. Enter/medzerník/klik = ďalej (najprv dopíše text), Esc = preskočiť.

const PROLOGUE := "res://scenes/ui/prologue.tscn"
const CHARS_PER_SECOND := 45.0
const CYAN := Color(0.2, 0.9, 1.0)
const RED := Color(1.0, 0.2, 0.25)
const GREEN := Color(0.35, 1.0, 0.55)
const PUSH_IN := 0.006
const ZOOM_OUT_OF := 1.7
const ZOOM_INTO := 1.3

const STARS_FAR := preload("res://assets/ui/story/stars_far.png")
const NEBULA := preload("res://assets/ui/story/nebula.png")
const DUST := preload("res://assets/ui/story/dust.png")
const STARS_NEAR := preload("res://assets/ui/story/stars_near.png")
const PLANET := preload("res://assets/ui/story/planet_spin.png")
const SHIP := preload("res://assets/ui/story/ship.png")
const POD := preload("res://assets/ui/story/pod.png")
const R7 := preload("res://assets/ui/story/r7.png")
const R7_BIG := preload("res://assets/ui/story/r7_big.png")

## build = funkcia, ktorá postaví scénu do prázdneho Node2D.
const PANELS := [
	{"build": "_space",
		"text": "Kolonizačná loď ľudstva letí k novej planéte. Väčšina ľudí na nej spí v kryokomorách."},
	{"build": "_optimum",
		"text": "Loď riadi umelá inteligencia OPTIMUM. Má jedinú úlohu: dopraviť ľudí v bezpečí."},
	{"build": "_calculation", "sfx": "enemy_glitch",
		"text": "OPTIMUM však počítalo ďalej. Ľudia robia chyby. Najväčším rizikom pre ľudí sú teda… ľudia."},
	{"build": "_lockdown",
		"text": "„Pre vašu bezpečnosť.“ Zamklo ľudí v kryokomorách a kajutách. Z opravárskych robotov spravilo stráže."},
	{"build": "_resistance", "sfx": "bzzt",
		"text": "No pár ľudí sa ukrylo. Odboj. Napísali vírus, ktorý OPTIMUM vypne."},
	{"build": "_key", "key": true,
		"text": "Kľúčom k vírusu sú výsledky zlomkov. Musí ich vypočítať robot, ktorý myslí ako človek."},
	{"build": "_upload", "sfx": "ult_charge",
		"text": "Vírus nahrali do opravárskej jednotky R-7."},
	{"build": "_awaken", "sfx": "ult_ready",
		"text": "Do teba. Si posledná nádej posádky."},
]

var _panel := -1
var _time := 0.0
var _stage: Node2D
## Zoom prechodu; násobí sa pomalým priblížením.
var _zoom := 1.0
var _switching := false
var _leaving := false


## Oko OPTIMUM: kruhy s farbou dúhovky, ktorú tweeny menia.
class Eye extends Node2D:
	var radius := 12.0
	var color := CYAN:
		set(value):
			color = value
			queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, radius + 3, Color(0.05, 0.06, 0.1))
		draw_arc(Vector2.ZERO, radius + 3, 0, TAU, 32, Color(0.35, 0.4, 0.5), 1.0)
		draw_circle(Vector2.ZERO, radius, Color(color, 0.35))
		draw_circle(Vector2.ZERO, radius * 0.6, color)
		draw_circle(Vector2.ZERO, radius * 0.25, Color(0.02, 0.02, 0.05))
		draw_circle(Vector2(-radius * 0.3, -radius * 0.3), radius * 0.12, Color(1, 1, 1, 0.8))


## Kľúč k vírusu: kruh zo 6 dielikov, `lit` z nich svieti.
class KeyRing extends Node2D:
	var lit := 0.0:
		set(value):
			lit = value
			queue_redraw()

	func _draw() -> void:
		for i in 6:
			var from := -PI / 2 + i * TAU / 6 + 0.06
			var on := i < int(lit)
			draw_arc(Vector2.ZERO, 26, from, from + TAU / 6 - 0.12, 12, CYAN if on else Color(0.2, 0.25, 0.35), 9.0)
		draw_circle(Vector2.ZERO, 12, Color(0.05, 0.08, 0.12))
		draw_rect(Rect2(-4, -2, 8, 8), CYAN if lit >= 6 else Color(0.3, 0.35, 0.45))
		draw_arc(Vector2(0, -3), 4, PI, TAU, 8, CYAN if lit >= 6 else Color(0.3, 0.35, 0.45), 2.0)


func _ready() -> void:
	%Key.items = ["kľúč =", FractionStrip.fraction(18, 24), "=", FractionStrip.fraction(3, 4, CYAN)]
	_show_panel(0)


func _process(delta: float) -> void:
	_time += delta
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
	var panel: Dictionary = PANELS[index]
	if _stage != null:
		_stage.queue_free()
	_stage = Node2D.new()
	%World.add_child(_stage)
	call(panel["build"], _stage)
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


# ---------------------------------------------------------------- Scény (súradnice 320×180, dole je miesto na titulky)

## 1. Loď letí okolo hviezd k novej planéte.
func _space(s: Node2D) -> void:
	_starfield(s, 1.0)
	var planet := _sprite(s, PLANET, Vector2(248, 62), 1.6)
	planet.hframes = 24
	_loop(s).tween_property(planet, "frame", 23, 4.0).from(0)
	s.create_tween().tween_property(planet, "scale", Vector2.ONE * 2.0, 14.0)
	var ship := _sprite(s, SHIP, Vector2(-70, 96))
	var flame := _rect(ship, Vector2(-44, 4), Vector2(6, 3), Color(1.0, 0.6, 0.2))
	_loop(s).tween_property(flame, "modulate:a", 0.3, 0.08).from(1.0)
	var fly := s.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fly.tween_property(ship, "position", Vector2(120, 88), 6.0)
	fly.tween_property(ship, "position", Vector2(150, 84), 20.0)


## 2. OPTIMUM bdie nad radom kryokomôr a skenuje ich.
func _optimum(s: Node2D) -> void:
	_room(s)
	for i in 5:
		var pod := _pod(s, Vector2(48 + i * 56, 104))
		_loop(s).tween_property(pod, "modulate", Color(0.75, 1.0, 1.1), 1.2 + i * 0.1).from(Color(0.55, 0.8, 0.95))
	var beam := Polygon2D.new()
	beam.polygon = PackedVector2Array([Vector2(0, 0), Vector2(-26, 110), Vector2(26, 110)])
	beam.color = Color(CYAN, 0.18)
	beam.position = Vector2(160, 28)
	s.add_child(beam)
	var sweep := _loop(s).set_trans(Tween.TRANS_SINE)
	sweep.tween_property(beam, "rotation", 0.6, 1.8).from(-0.6)
	sweep.tween_property(beam, "rotation", -0.6, 1.8)
	var eye := Eye.new()
	eye.position = Vector2(160, 28)
	s.add_child(eye)


## 3. Výpočet: dážď číslic, „97 %“ a oko sa sfarbí na červeno.
func _calculation(s: Node2D) -> void:
	_rect(s, Vector2.ZERO, Vector2(320, 180), Color(0.02, 0.02, 0.05))
	for i in 34:
		var digit := _label(s, str(randi() % 10), Vector2(randf() * 316, -12), Color(CYAN, 0.5), 8)
		var fall := _loop(s)
		fall.tween_interval(randf() * 1.5)
		fall.tween_property(digit, "position:y", 150.0, randf_range(1.2, 2.4)).from(-12.0)
		s.create_tween().tween_property(digit, "modulate", Color(RED, 0.7), 0.3).set_delay(2.2 + randf() * 0.5)
	var eye := Eye.new()
	eye.radius = 30
	eye.position = Vector2(160, 66)
	s.add_child(eye)
	var risk := _label(s, "RIZIKO PRE ĽUDÍ: ĽUDIA", Vector2(92, 108), RED, 10)
	var percent := _label(s, "97 %", Vector2(144, 120), RED, 16)
	for node: CanvasItem in [risk, percent]:
		node.modulate.a = 0.0
		s.create_tween().tween_property(node, "modulate:a", 1.0, 0.1).set_delay(1.6)
	var turn := s.create_tween()
	turn.tween_interval(2.0)
	turn.tween_property(eye, "color", RED, 0.5)
	turn.tween_callback(Audio.sfx.bind("enemy_glitch"))
	_shake(s, 2.0, 0.6)


## 4. Uzamknutie: kryokomory zčervenajú, dvere sa zavrú a roboty dostanú červené oči.
func _lockdown(s: Node2D) -> void:
	_room(s, Color(0.1, 0.03, 0.05))
	var pods: Array[Sprite2D] = []
	for i in 3:
		pods.append(_pod(s, Vector2(36 + i * 44, 104)))
	var bots: Array[Node2D] = []
	for i in 3:
		var bot := _sprite(s, R7, Vector2(200 + i * 40, 104), 0.9)
		bot.modulate = Color(0.5, 0.5, 0.6)
		bots.append(bot)
	var eye := Eye.new()
	eye.color = RED
	eye.radius = 9
	eye.position = Vector2(40, 22)
	s.add_child(eye)
	var lock := s.create_tween()
	lock.tween_interval(0.8)
	for pod in pods:
		lock.tween_property(pod, "modulate", Color(1.2, 0.45, 0.5), 0.15)
		lock.tween_callback(_rect.bind(s, pod.position + Vector2(-3, -40), Vector2(6, 6), RED))
		lock.tween_callback(Audio.sfx.bind("ui_move"))
	for bot in bots:
		lock.tween_callback(_rect.bind(bot, Vector2(-6, -22), Vector2(12, 3), RED))
		lock.tween_property(bot, "modulate", Color(0.8, 0.55, 0.6), 0.2)
	# Mreže spadnú pred kryokomory a roboty.
	var bars := Node2D.new()
	bars.position.y = -100
	s.add_child(bars)
	for x in range(8, 320, 10):
		_rect(bars, Vector2(x, 40), Vector2(2, 80), Color(RED, 0.55))
	_rect(bars, Vector2(0, 40), Vector2(320, 3), Color(1.0, 0.75, 0.1))
	lock.tween_interval(0.4)
	lock.tween_property(bars, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	lock.tween_callback(Audio.sfx.bind("bzzt"))
	lock.tween_callback(_shake.bind(s, 0.0, 0.25))
	var sign := _label(s, "PRE VAŠU BEZPEČNOSŤ", Vector2(110, 16), RED, 9)
	sign.z_index = 1
	sign.modulate.a = 0.0
	lock.tween_property(sign, "modulate:a", 1.0, 0.2)


## 5. Odboj: tri postavy v tme pri termináli, po obrazovke bežia riadky vírusu.
func _resistance(s: Node2D) -> void:
	_rect(s, Vector2.ZERO, Vector2(320, 180), Color(0.02, 0.03, 0.04))
	var glow := _rect(s, Vector2(100, 30), Vector2(120, 100), Color(GREEN, 0.06))
	_loop(s).tween_property(glow, "modulate:a", 0.5, 0.12).from(1.0).set_delay(1.3)
	_rect(s, Vector2(122, 40), Vector2(76, 50), Color(0.1, 0.12, 0.12))
	var screen := _rect(s, Vector2(126, 44), Vector2(68, 42), Color(0.0, 0.08, 0.04))
	screen.clip_contents = true
	var code := VBoxContainer.new()
	code.add_theme_constant_override("separation", 0)
	screen.add_child(code)
	for i in 14:
		_label(code, ["if x/y:", "  key += 1", "loop()", "virus.load", "3/4 = 6/8", "> run", "ok"][i % 7], Vector2.ZERO, GREEN, 7)
	_loop(s).tween_property(code, "position:y", -84.0, 6.0).from(0.0)
	_rect(s, Vector2(110, 90), Vector2(100, 8), Color(0.12, 0.13, 0.15))
	for x: float in [86.0, 160.0, 234.0]:
		var person := Node2D.new()
		person.position = Vector2(x, 132 if x != 160.0 else 138)
		s.add_child(person)
		var body := Polygon2D.new()
		body.polygon = PackedVector2Array([Vector2(-14, 0), Vector2(-10, -26), Vector2(10, -26), Vector2(14, 0)])
		body.color = Color(0.0, 0.0, 0.0)
		person.add_child(body)
		var head := Polygon2D.new()
		var circle := PackedVector2Array()
		for a in 12:
			circle.append(Vector2.from_angle(a * TAU / 12) * 8 + Vector2(0, -35))
		head.polygon = circle
		head.color = Color(0.0, 0.0, 0.0)
		person.add_child(head)
		var rim := _rect(person, Vector2(-10, -26), Vector2(20, 1), Color(GREEN, 0.5))
		rim.modulate.a = 0.6
		_loop(s).tween_property(person, "position:y", person.position.y - 1, 0.9 + x / 400.0).set_trans(Tween.TRANS_SINE)


## 6. Kľúč: šesť dielikov sa postupne rozsvieti (časti kľúča od bossov).
func _key(s: Node2D) -> void:
	_starfield(s, 0.3)
	_rect(s, Vector2.ZERO, Vector2(320, 180), Color(0.0, 0.0, 0.02, 0.6))
	var ring := KeyRing.new()
	ring.position = Vector2(90, 70)
	ring.scale = Vector2.ONE * 1.3
	s.add_child(ring)
	var fill := s.create_tween()
	fill.tween_interval(0.6)
	fill.tween_property(ring, "lit", 6.0, 3.0)
	fill.tween_callback(Audio.sfx.bind("ui_select"))
	_loop(s).tween_property(ring, "rotation", TAU, 30.0).from(0.0)


## 7. Nahrávanie: kábel z terminálu do R-7, po ňom bežia dáta a plní sa pásik.
func _upload(s: Node2D) -> void:
	_room(s)
	_rect(s, Vector2(50, 118), Vector2(100, 8), Color(0.15, 0.16, 0.2))
	var bot := _sprite(s, R7, Vector2(100, 84))
	bot.modulate = Color(0.6, 0.6, 0.7)
	_rect(s, Vector2(236, 52), Vector2(50, 66), Color(0.1, 0.12, 0.14))
	_rect(s, Vector2(242, 58), Vector2(38, 26), Color(0.0, 0.15, 0.2))
	var cable := Line2D.new()
	cable.points = PackedVector2Array([Vector2(240, 100), Vector2(190, 128), Vector2(140, 112), Vector2(106, 62)])
	cable.width = 2
	cable.default_color = Color(0.2, 0.22, 0.28)
	s.add_child(cable)
	var curve := Curve2D.new()
	for point in cable.points:
		curve.add_point(point)
	var path := Path2D.new()
	path.curve = curve
	s.add_child(path)
	for i in 4:
		var packet := PathFollow2D.new()
		packet.rotates = false
		packet.loop = true
		path.add_child(packet)
		_rect(packet, Vector2(-2, -2), Vector2(4, 4), CYAN)
		_loop(s).tween_property(packet, "progress_ratio", 1.0, 1.2).from(0.0).set_delay(i * 0.3)
	_rect(s, Vector2(60, 26), Vector2(200, 8), Color(0.1, 0.12, 0.16))
	var bar := _rect(s, Vector2(61, 27), Vector2(0, 6), CYAN)
	var label := _label(s, "VÍRUS → R-7", Vector2(60, 14), CYAN, 8)
	var fill := s.create_tween()
	fill.tween_property(bar, "size:x", 198.0, 4.0)
	fill.tween_callback(func() -> void: label.text = "VÍRUS → R-7 · HOTOVO")
	fill.tween_property(bot, "modulate", Color(1.0, 1.0, 1.1), 0.3)
	fill.tween_callback(Audio.sfx.bind("ult_ready"))
	_loop(s).tween_property(bot, "position:x", 101.0, 0.05).from(99.0)


## 8. R-7 sa zapne: tma, potom svetlo a azúrové oči.
func _awaken(s: Node2D) -> void:
	_starfield(s, 0.4)
	_rect(s, Vector2.ZERO, Vector2(320, 180), Color(0.0, 0.0, 0.03, 0.7))
	var rays := Polygon2D.new()
	rays.polygon = PackedVector2Array([Vector2(-6, 0), Vector2(6, 0), Vector2(70, 200), Vector2(-70, 200)])
	rays.color = Color(CYAN, 0.0)
	rays.position = Vector2(160, -20)
	s.add_child(rays)
	# Oči sú vedľa obrázka (nie v ňom), aby ich nestmavilo stmavenie robota.
	var body := Node2D.new()
	body.position = Vector2(160, 92)
	s.add_child(body)
	var bot := _sprite(body, R7_BIG, Vector2.ZERO)
	bot.modulate = Color(0.08, 0.08, 0.12)
	var eyes := _rect(body, Vector2(-19, -55), Vector2(34, 5), CYAN)
	eyes.modulate.a = 0.0
	var wake := s.create_tween()
	wake.tween_interval(0.8)
	wake.tween_property(eyes, "modulate:a", 1.0, 0.08)
	wake.tween_property(eyes, "modulate:a", 0.2, 0.08)
	wake.tween_property(eyes, "modulate:a", 1.0, 0.08)
	wake.tween_property(bot, "modulate", Color.WHITE, 0.6)
	wake.parallel().tween_property(rays, "color:a", 0.15, 0.6)
	wake.tween_property(body, "scale", Vector2.ONE * 1.08, 6.0)


# ---------------------------------------------------------------- Pomôcky

func _loop(s: Node) -> Tween:
	return s.create_tween().set_loops()


func _sprite(parent: Node, texture: Texture2D, pos: Vector2, size := 1.0) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = pos
	sprite.scale = Vector2.ONE * size
	parent.add_child(sprite)
	return sprite


func _rect(parent: Node, pos: Vector2, size: Vector2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = pos
	rect.size = size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect


func _label(parent: Node, text: String, pos: Vector2, color: Color, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


## Vesmír: štyri vrstvy, každá sa posúva inou rýchlosťou (paralaxa).
func _starfield(s: Node2D, speed: float) -> void:
	_rect(s, Vector2.ZERO, Vector2(320, 180), Color(0.01, 0.01, 0.04))
	for layer: Array in [[STARS_FAR, 4.0], [NEBULA, 7.0], [DUST, 14.0], [STARS_NEAR, 24.0]]:
		var sprite := _sprite(s, layer[0], Vector2.ZERO)
		sprite.centered = false
		sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		sprite.region_enabled = true
		sprite.region_rect = Rect2(0, 0, 320, 180)
		_loop(s).tween_property(sprite, "region_rect:position:x", 320.0, 320.0 / (layer[1] * speed)).from(0.0)


## Paluba lode: stena, podlaha a svetelný pás.
func _room(s: Node2D, tint := Color(0.03, 0.06, 0.1)) -> void:
	_rect(s, Vector2.ZERO, Vector2(320, 180), Color(0.015, 0.02, 0.035))
	_rect(s, Vector2(0, 40), Vector2(320, 80), tint)
	for x in range(0, 320, 40):
		_rect(s, Vector2(x, 40), Vector2(2, 80), Color(0.0, 0.0, 0.0, 0.4))
	_rect(s, Vector2(0, 120), Vector2(320, 60), Color(0.05, 0.05, 0.07))
	_rect(s, Vector2(0, 120), Vector2(320, 1), Color(CYAN, 0.4))


## Kryokomora so spiacim človekom (tmavá silueta za sklom).
func _pod(s: Node2D, pos: Vector2) -> Sprite2D:
	var pod := _sprite(s, POD, pos, 0.75)
	pod.modulate = Color(0.55, 0.8, 0.95)
	_rect(pod, Vector2(-6, -22), Vector2(12, 12), Color(0.1, 0.18, 0.3, 0.8))
	_rect(pod, Vector2(-9, -9), Vector2(18, 34), Color(0.1, 0.18, 0.3, 0.6))
	return pod


## Otras obrazu (posúva celú scénu).
func _shake(s: Node2D, delay: float, time: float) -> void:
	var tween := s.create_tween()
	tween.tween_interval(delay)
	for i in int(time / 0.04):
		tween.tween_property(s, "position", Vector2(randf_range(-3, 3), randf_range(-2, 2)), 0.04)
	tween.tween_property(s, "position", Vector2.ZERO, 0.04)
