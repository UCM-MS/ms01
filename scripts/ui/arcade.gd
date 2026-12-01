extends Control
## Arkáda k téme terminálu: loď letí cez brány, v každom otvore je jedna odpoveď.
## Preleť otvorom so správnou odpoveďou; zlý otvor, stena alebo okraj stojí článok batérie.
## Medzerník / šípka hore / klik = vzlet, Esc = späť do základne.

const SHIP: Texture2D = preload("res://assets/ui/arcade/player_arrow.png")
const SPACE: Texture2D = preload("res://assets/ui/arcade/space_base_256.png")
const STARS_FAR: Texture2D = preload("res://assets/ui/arcade/stars_far_256.png")
const STARS_NEAR: Texture2D = preload("res://assets/ui/arcade/stars_near_256.png")
const FONT: Font = preload("res://assets/ui/font_bold.tres")
const Practice := preload("res://scripts/ui/practice.gd")
const GRAVITY := 1400.0
const FLAP := -470.0
const SHIP_X := 280.0
const SHIP_RADIUS := 16.0
const TOP := 170.0
const BOTTOM := 700.0
const GATE_WIDTH := 70.0
const GAP := 130.0
const CHOICES := 3
const LIVES := 3
const METAL := Color(0.09, 0.1, 0.13)
const CYAN := Color(0.2, 0.9, 1.0)
const RED := Color(1.0, 0.3, 0.35)

enum State { READY, PLAY, OVER }

var problem: SimplifyProblem
var options: Array = []
var state := State.READY
var score := 0
var lives := LIVES
var ship_y := 0.0
var gate_x := 0.0

var _velocity := 0.0
var _judged := false
var _scroll := 0.0
var _flash := 0.0
var _rng := RandomNumberGenerator.new()
var _strip := FractionStrip.new()
var _info := Label.new()


func _ready() -> void:
	_rng.randomize()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_strip.font_size = 44
	_strip.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_strip.offset_top = 20
	_strip.offset_bottom = 140
	add_child(_strip)
	_info.set_anchors_preset(Control.PRESET_CENTER)
	_info.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_info.grow_vertical = Control.GROW_DIRECTION_BOTH
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.add_theme_font_size_override("font_size", 26)
	add_child(_info)
	restart()


func _unhandled_input(event: InputEvent) -> void:
	var flap: bool = event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_up") \
		or (event is InputEventMouseButton and event.pressed)
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		Audio.sfx("ui_select")
		Settings.go_to(Campaign.HOMEBASE)
		return
	elif flap:
		match state:
			State.OVER:
				restart()
			_:
				state = State.PLAY
				_info.text = ""
				_velocity = FLAP
				Audio.sfx("ui_move", 1.4)
	else:
		return
	get_viewport().set_input_as_handled()


func restart() -> void:
	score = 0
	lives = LIVES
	_respawn("Preleť otvorom so správnou odpoveďou.\nMedzerník = vzlet")


func _respawn(message: String) -> void:
	state = State.READY
	ship_y = (TOP + BOTTOM) / 2.0
	_velocity = 0.0
	_info.text = message
	_new_gate()


func _new_gate() -> void:
	problem = OperationProblem.for_topic(Campaign.topic, clampi(score / 4, 0, 2), _rng)
	options = problem.options(CHOICES)
	_strip.items = Practice.strip_items(problem)
	gate_x = maxf(size.x, 1280.0) + 40.0
	_judged = false


func speed() -> float:
	return 190.0 + 10.0 * score


func _process(delta: float) -> void:
	_flash = move_toward(_flash, 0.0, delta * 2.0)
	_scroll += delta * (speed() if state == State.PLAY else 40.0)
	queue_redraw()
	if state != State.PLAY:
		return
	_velocity += GRAVITY * delta
	ship_y += _velocity * delta
	gate_x -= speed() * delta
	if ship_y < TOP + SHIP_RADIUS or ship_y > BOTTOM - SHIP_RADIUS:
		_hit("Náraz do okraja!")
		return
	if absf(gate_x - SHIP_X) < GATE_WIDTH / 2.0 + SHIP_RADIUS:
		var lane := lane_at(ship_y)
		if lane < 0:
			_hit("Náraz do brány!")
			return
		if not _judged and gate_x <= SHIP_X:
			_judged = true
			if problem.check(str(options[lane])) == SimplifyProblem.Result.CORRECT:
				score += 1
				Audio.sfx("arcade_ok")
			else:
				_hit("Zlý otvor. Správne je %s.\n%s" % [problem.solution(), problem.explanation()])
				return
	if gate_x < -GATE_WIDTH:
		_new_gate()


## Index otvoru, v ktorom je loď celá, alebo -1 (stena).
func lane_at(y: float) -> int:
	for i in CHOICES:
		if absf(y - gap_center(i)) < GAP / 2.0 - SHIP_RADIUS * 0.6:
			return i
	return -1


func gap_center(index: int) -> float:
	return TOP + (BOTTOM - TOP) * (index + 0.5) / CHOICES


func _hit(message: String) -> void:
	lives -= 1
	_flash = 1.0
	if lives > 0:
		Audio.sfx("arcade_hurt")
		_respawn(message + "\n\nMedzerník = ďalej")
		return
	Audio.sfx("arcade_over")
	state = State.OVER
	var best := maxi(score, int(Campaign.arcade_best.get(Campaign.topic, 0)))
	Campaign.arcade_best[Campaign.topic] = best
	Campaign.save_progress()
	_info.text = "%s\n\nKONIEC · skóre %d · najlepšie %d\nMedzerník = znova · Esc = späť" % [message, score, best]


func _draw() -> void:
	var view := Rect2(Vector2.ZERO, size)
	draw_texture_rect(SPACE, view, true)
	for layer: Array in [[STARS_FAR, 0.15], [STARS_NEAR, 0.45]]:
		var shift := fmod(_scroll * layer[1], 256.0)
		draw_texture_rect(layer[0], Rect2(-shift, 0, size.x + 256.0, size.y), true)
	draw_rect(Rect2(0, TOP - 4, size.x, 4), CYAN)
	draw_rect(Rect2(0, BOTTOM, size.x, 4), CYAN)
	_draw_gate()
	draw_set_transform(Vector2(SHIP_X, ship_y), PI / 2.0 + clampf(_velocity / 900.0, -0.5, 0.6), Vector2(2, 2))
	draw_texture_rect_region(SHIP, Rect2(-16, -16, 32, 32), Rect2(0, 0, 32, 32))
	draw_set_transform(Vector2.ZERO)
	for i in LIVES:
		draw_rect(Rect2(24 + i * 34, 24, 28, 16), CYAN if i < lives else Color(1, 1, 1, 0.15))
	var best := int(Campaign.arcade_best.get(Campaign.topic, 0))
	var text := "ARKÁDA · %s   skóre %d · najlepšie %d" % [OperationProblem.TOPIC_NAMES.get(Campaign.topic, ""), score, best]
	draw_string(FONT, Vector2(24, 70), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.7))
	if _flash > 0.0:
		draw_rect(view, Color(RED, _flash * 0.35))


func _draw_gate() -> void:
	var left := gate_x - GATE_WIDTH / 2.0
	var top := TOP
	for i in CHOICES + 1:
		var bottom := gap_center(i) - GAP / 2.0 if i < CHOICES else BOTTOM
		draw_rect(Rect2(left, top, GATE_WIDTH, bottom - top), METAL)
		draw_rect(Rect2(left, top, GATE_WIDTH, bottom - top), CYAN, false, 2.0)
		top = bottom + GAP
	for i in CHOICES:
		var label := _option_text(options[i])
		var width := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var at := Vector2(gate_x - width / 2.0, gap_center(i) + 11.0)
		draw_rect(Rect2(at.x - 10, at.y - 34, width + 20, 46), Color(0, 0, 0, 0.75))
		draw_string(FONT, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE)


func _option_text(option: Variant) -> String:
	if option is Fraction and option.den == 1:
		return str(option.num)
	return str(option)
