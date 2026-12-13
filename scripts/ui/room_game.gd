class_name RoomGame
extends VBoxContainer
## Spoločný základ hier v miestnostiach základne (data/games.json): zadanie, ovládanie,
## Otestovať, pomoc po krokoch a zápis, či prvý test prešiel bez pomoci.
## Potomok doplní `_build`, `_check` a `_hint`.

signal solved

const DATA := "res://data/games.json"
const Workbench := preload("res://scripts/ui/fraction_workbench.gd")
const CYAN := Color("#78e2d4")
const GOLD := Color("#ffc989")

var job: Dictionary
## Výzvy: bez tlačidla pomoci.
var no_help := false
var check_button: Button
var help_button: Button
var _help := 0
## Prvý test bez pomoci; null, kým hráč netestoval.
var _independent: Variant = null
var _done := false
var _feedback: Label
var _tools: HBoxContainer


static func games() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA))


static func all_jobs() -> Array:
	var jobs: Array = []
	var data := games()
	for room: String in data:
		jobs.append_array(data[room]["jobs"])
	return jobs


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	var prompt := label(20)
	prompt.text = job["prompt"]
	add_child(prompt)
	_build()
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 8)
	add_child(_tools)
	_build_tools(_tools)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	add_child(actions)
	check_button = button(actions, "Otestovať", check)
	help_button = button(actions, "Ukáž jeden krok", show_step)
	help_button.visible = not no_help
	_feedback = label(19)
	_feedback.custom_minimum_size.y = 56
	add_child(_feedback)


## Prvé tlačidlo na ovládanie klávesnicou.
func first_control() -> Control:
	for control in _tools.find_children("*", "BaseButton", true, false):
		return control
	return check_button


func check() -> void:
	if _done:
		return
	if not _ready_to_check():
		say("Najprv vyber odpoveď.")
		return
	var ok := _check()
	if _independent == null:
		_independent = ok and _help == 0
	if not ok:
		Audio.sfx("wrong")
		return
	_done = true
	Audio.sfx("correct")
	Campaign.record_repair(job["id"], _independent == true)
	Campaign.mark_played(job["id"].get_slice("_", 0))
	solved.emit()


func show_step() -> void:
	Audio.sfx("voice")
	_help += 1
	_feedback.text = _hint(_help)


func _build() -> void:
	pass


## Prázdny test (nič nevybrané) sa nepočíta ako odpoveď.
func _ready_to_check() -> bool:
	return true


func _build_tools(_row: HBoxContainer) -> void:
	pass


## Skontroluje odpoveď, napíše spätnú väzbu do `_feedback` a vráti, či sedí.
func _check() -> bool:
	return false


func _hint(_level: int) -> String:
	return ""


func say(text: String) -> void:
	_feedback.text = text


static func text(pair: Array) -> String:
	return "%d/%d" % [int(pair[0]), int(pair[1])]


## a/b < c/d pomocou celých čísel (bez zaokrúhľovania).
static func less(a: Array, b: Array) -> bool:
	return int(a[0]) * int(b[1]) < int(b[0]) * int(a[1])


func button(parent: Control, caption: String, action: Callable) -> Button:
	var node := Button.new()
	node.text = caption
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.pressed.connect(action)
	parent.add_child(node)
	return node


func label(font_size: int) -> Label:
	var node := Label.new()
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.custom_minimum_size.x = 620
	node.add_theme_font_size_override("font_size", font_size)
	return node


func board() -> Workbench:
	var node := Workbench.new()
	node.custom_minimum_size = Vector2(600, 225)
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(node)
	return node


## Výber jednej z možností (prepínacie tlačidlá); vráti tlačidlá v poradí možností.
func choices(row: HBoxContainer, captions: Array, picked: Callable) -> Array[Button]:
	var group := ButtonGroup.new()
	var buttons: Array[Button] = []
	for index in captions.size():
		var node := button(row, captions[index], picked.bind(index))
		node.toggle_mode = true
		node.button_group = group
		buttons.append(node)
	return buttons
