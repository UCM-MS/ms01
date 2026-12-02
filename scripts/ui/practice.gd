extends Control
## Prax: nekonečný generátor príkladov k téme terminálu (Campaign.topic). Odpovedá sa
## v termináli alebo kolesom (asistencia). Po piatich správnych prídu ťažšie príklady.
## Esc = späť do základne.

const FRAME: Texture2D = preload("res://assets/ui/frame_answer.png")
const RIGHT := Color(0.4, 1.0, 0.55)
const WRONG := Color(1.0, 0.35, 0.4)
const PER_LEVEL := 5

var problem: SimplifyProblem
var correct := 0
var wrong := 0
var streak := 0

var _rng := RandomNumberGenerator.new()
var _strip := FractionStrip.new()
var _feedback := Label.new()
var _score := Label.new()
var _field := AnswerField.new()
var _wheel := AnswerWheel.new()
var _box := PanelContainer.new()


func _ready() -> void:
	_rng.randomize()
	var background := ColorRect.new()
	background.color = Color(0.01, 0.01, 0.02)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_top = 60
	column.offset_bottom = -40
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 24)
	add_child(column)

	var title := Label.new()
	title.text = "PRAX · " + OperationProblem.TOPIC_NAMES.get(Campaign.topic, "").to_upper()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.2, 0.9, 1.0))
	column.add_child(title)

	_strip.font_size = 56
	_strip.custom_minimum_size = Vector2(0, 150)
	column.add_child(_strip)

	if Settings.assist:
		_wheel.custom_minimum_size = Vector2(280, 280)
		_wheel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_wheel.picked.connect(_on_answer)
		column.add_child(_wheel)
	else:
		var style := StyleBoxTexture.new()
		style.texture = FRAME
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			style.set_texture_margin(side, 9.0)
			style.set_content_margin(side, 24.0 if side in [SIDE_LEFT, SIDE_RIGHT] else 12.0)
		_box.add_theme_stylebox_override("panel", style)
		_box.custom_minimum_size = Vector2(360, 0)
		_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var mono := SystemFont.new()
		mono.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Courier New", "Monospace"])
		_field.add_theme_font_override("font", mono)
		_field.add_theme_font_size_override("font_size", 36)
		_field.submitted.connect(_on_answer)
		_box.add_child(_field)
		column.add_child(_box)

	for label: Label in [_feedback, _score]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 22)
		column.add_child(label)
	_score.modulate.a = 0.7

	var hint := Label.new()
	hint.text = "Enter = potvrdiť · Esc = späť do základne"
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -620
	hint.offset_top = -44
	hint.modulate.a = 0.6
	add_child(hint)
	_next_problem()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		Audio.sfx("ui_select")
		Settings.go_to(Campaign.HOMEBASE)


func level() -> int:
	return clampi(correct / PER_LEVEL + Settings.MATH_SHIFT[Settings.difficulty], 0, 2)


func _next_problem() -> void:
	problem = OperationProblem.for_topic(Campaign.topic, level(), _rng)
	_strip.items = strip_items(problem)
	_field.clear()
	_field.enabled = true
	_update_score()
	if Settings.assist:
		_wheel.enabled = true
		await get_tree().process_frame  # koleso kreslí výseky podľa svojej veľkosti
		_wheel.set_choices(problem.options(Settings.WHEEL_CHOICES[Settings.difficulty]))


## Zadanie pre FractionStrip: zlomky pod sebou, za nimi "= ?" (pri porovnávaní je ? už v strede).
## `ask` = false: bez "= ?" (štítok nad nepriateľom).
static func strip_items(task: SimplifyProblem, ask := true) -> Array:
	var items: Array = []
	for item: Variant in task.tag_items():
		items.append(FractionStrip.fraction(item.num, item.den) if item is Fraction else item)
	return items + ([] if task is CompareProblem or not ask else ["=", "?"])


func _on_answer(text: String) -> void:
	match problem.check(text):
		SimplifyProblem.Result.CORRECT:
			correct += 1
			streak += 1
			Audio.sfx("correct")
			_say("Správne! %s" % problem.summary(), RIGHT)
			_next_problem()
		SimplifyProblem.Result.NOT_REDUCED:
			_field.clear()
			_say("Skoro: hodnota sedí, ale výsledok sa dá ešte krátiť.", Color(1.0, 0.8, 0.3))
		SimplifyProblem.Result.FORMAT:
			_say(problem.format_hint(), Color(1.0, 0.8, 0.3))
		SimplifyProblem.Result.WRONG:
			wrong += 1
			streak = 0
			Audio.sfx("bzzt")
			_say("Nie. Správne je %s.\n%s" % [problem.summary(), problem.explanation()], WRONG)
			_next_problem()


func _say(text: String, color: Color) -> void:
	_feedback.text = text
	_feedback.modulate = color


func _update_score() -> void:
	_score.text = "správne %d · zle %d · séria %d · úroveň %d" % [correct, wrong, streak, level() + 1]
