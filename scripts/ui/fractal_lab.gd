extends Control

const Diagram = preload("res://scripts/ui/fractal_diagram.gd")
const MAX_STEP := 4
const PATTERNS := [
	{
		"title": "Sierpińského trojuholník",
		"start": "Začíname jedným plným trojuholníkom.",
		"rule": "Z každého trojuholníka odober stred. V rohoch zostanú tri menšie kópie.",
		"detail": "V zlatom obryse sa opakuje vzor z celého trojuholníka.",
		"pieces": "Trojuholníky",
		"initial": 1,
		"factor": 3,
	},
	{
		"title": "Kochova vločka",
		"start": "Začíname tromi rovnými stranami.",
		"rule": "Strednú tretinu každého úseku nahraď špičkou. Z jedného úseku vzniknú štyri.",
		"detail": "Zlatý úsek má rovnaký tvar ako celá strana o jeden krok skôr.",
		"pieces": "Úseky po obvode",
		"initial": 3,
		"factor": 4,
	},
	{
		"title": "Rozvetvený strom",
		"start": "Začíname jedným kmeňom.",
		"rule": "Na každom konci vyrastú dve kratšie vetvy. Každý nový koniec zopakuje rovnaký rast.",
		"detail": "Zlatá vetva rastie podľa rovnakého pravidla ako celý strom.",
		"pieces": "Konce vetiev",
		"initial": 1,
		"factor": 2,
	},
]

var _pattern := Diagram.Pattern.TRIANGLE
var _step := 0


func _ready() -> void:
	Audio.music("home_base" if Campaign.after_fractal_lab == Campaign.HOMEBASE else "menu")
	var tabs: Array[Button] = [%Triangle, %Snowflake, %Tree]
	var group := ButtonGroup.new()
	for i in tabs.size():
		tabs[i].button_group = group
		tabs[i].pressed.connect(_select_pattern.bind(i))
	tabs[0].button_pressed = true
	%Previous.pressed.connect(_move_step.bind(-1))
	%Next.pressed.connect(_move_step.bind(1))
	%Back.pressed.connect(_close)
	_update()
	%Next.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _select_pattern(pattern: Diagram.Pattern) -> void:
	if _pattern == pattern:
		return
	_pattern = pattern
	_step = 0
	Audio.sfx("ui_move")
	_update()


func _move_step(direction: int) -> void:
	_step = clampi(_step + direction, 0, MAX_STEP)
	Audio.sfx("ui_move")
	_update()
	if _step == 0:
		%Next.grab_focus()
	elif _step == MAX_STEP:
		%Previous.grab_focus()


func _update() -> void:
	var pattern: Dictionary = PATTERNS[_pattern]
	%Diagram.show_step(_pattern, _step)
	%PatternName.text = pattern["title"]
	%Rule.text = pattern["rule"]
	%Detail.text = pattern["start"] if _step == 0 else pattern["detail"]
	%Detail.modulate = Color("#d2e7fa") if _step == 0 else Diagram.GOLD
	var count := int(pattern["initial"]) * int(pow(pattern["factor"], _step))
	%Count.text = "%s  ·  %d" % [pattern["pieces"], count]
	%Step.text = "Krok %d / %d" % [_step, MAX_STEP]
	%Progress.value = _step
	%Previous.disabled = _step == 0
	%Next.disabled = _step == MAX_STEP


func _close() -> void:
	Audio.sfx("ui_select")
	Settings.go_to(Campaign.after_fractal_lab)
