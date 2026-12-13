class_name ObservatoryRepair
extends VBoxContainer
## Oprava na vyhliadke: dve priehradky na osi 0–2, jedna priehradka je jeden celok.
## Úlohy sú v data/repairs.json. Stav je jediné celé číslo `count` (počet dielikov);
## popisy, náhľad aj chyba sa z neho počítajú.

signal previewed(count: int, target: int)
signal activated

const DATA := "res://data/repairs.json"
const Workbench := preload("res://scripts/ui/fraction_workbench.gd")
const CYAN := Color("#78e2d4")
const GOLD := Color("#ffc989")
const BAYS := 2
const WORDS := ["nula", "jedna", "dve", "tri", "štyri", "päť", "šesť", "sedem", "osem", "deväť", "desať", "jedenásť", "dvanásť"]
## Tvary pre 1, 2–4 a 5+ dielikov.
const NOUNS := {4: ["štvrtina", "štvrtiny", "štvrtín"], 6: ["šestina", "šestiny", "šestín"]}

var job: Dictionary
var count := 0
var unit := 4
var target := 5
## Posledný test sedel a odvtedy sa dieliky nehýbali.
var _preview_ok := false
var _bundled := false
var _help := 0
## Prvý test bez pomoci; null, kým hráč netestoval.
var _independent: Variant = null
var _prompt: Label
var _board: Workbench
var _notation: FractionStrip
var _feedback: Label
var add_button: Button
var remove_button: Button
var test_button: Button
var bundle_button: Button
var help_button: Button
var launch_button: Button


static func jobs() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA))


func _ready() -> void:
	if job.is_empty():
		job = jobs()[0]
	unit = int(job["unit"])
	target = int(job["target"])
	add_theme_constant_override("separation", 10)
	_prompt = _label(20)
	add_child(_prompt)
	var row := HBoxContainer.new()
	add_child(row)
	_board = Workbench.new()
	_board.wholes = BAYS
	_board.show_wholes = not job.get("hide_one", false)
	_board.custom_minimum_size = Vector2(470, 170)
	_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_board)
	_notation = FractionStrip.new()
	_notation.font_size = 26
	_notation.custom_minimum_size.x = 150
	row.add_child(_notation)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	add_child(tools)
	remove_button = _button(tools, "Odober dielik", change.bind(-1))
	add_button = _button(tools, "Pridaj dielik", change.bind(1))
	test_button = _button(tools, "Otestovať", test)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	add_child(actions)
	bundle_button = _button(actions, "Zviaž celok", bundle)
	bundle_button.visible = _board.show_wholes
	help_button = _button(actions, "Ukáž jeden krok", show_step)
	launch_button = _button(actions, job["launch"], launch)
	_feedback = _label(19)
	_feedback.custom_minimum_size.y = 52
	add_child(_feedback)
	count = int(job["start"])
	if job["id"] == "telescope":
		# Uložený postup: po prvom celku sa pokračuje od jedného celku, hotová oprava ukáže cieľ.
		count = [0, unit, target][Campaign.observatory]
		if Campaign.observatory == 2:
			_feedback.text = "Ďalekohľad beží. Opravu si môžeš zopakovať."
	_refresh()


func change(delta: int) -> void:
	var next := clampi(count + delta, 0, unit * BAYS)
	if next == count:
		Audio.sfx("bzzt")
		_feedback.text = "Priehradky sú plné." if delta > 0 else "Priehradky sú prázdne."
		return
	count = next
	_preview_ok = false
	_board.marks = []
	Audio.sfx("tick", 1.0 + count * 0.04)
	_feedback.text = ""
	if count == unit and _board.show_wholes:
		_feedback.text = "%d/%d = 1. Jedna plná priehradka je jeden celok." % [count, unit]
		if job["id"] == "telescope":
			Campaign.reach_observatory(1)
	_refresh()


## Náhľad pri presne tom množstve, ktoré hráč postavil; dieliky ostávajú na mieste.
func test() -> void:
	var gap := count - target
	_preview_ok = gap == 0
	if _independent == null:
		_independent = _preview_ok and _help == 0
	previewed.emit(count, target)
	if gap < 0:
		Audio.sfx("bzzt")
		_feedback.text = "%s %s. Dieliky, ktoré máš, ostávajú na mieste." % ["Chýbajú" if -gap in [2, 3, 4] else "Chýba", pieces(-gap, unit)]
	elif gap > 0:
		Audio.sfx("bzzt")
		_feedback.text = "%s %s navyše. Odober dielik." % [_cap(pieces(gap, unit)), "sú" if gap in [2, 3, 4] else "je"]
	else:
		Audio.sfx("correct")
		_feedback.text = _success_text()
	_refresh()


## Štyri štvrtiny zviaže do jedného celku a späť; koniec na osi sa nepohne.
func bundle() -> void:
	if count < unit:
		Audio.sfx("bzzt")
		_feedback.text = "Na celok treba %s." % pieces(unit, unit)
		return
	_bundled = not _bundled
	Audio.sfx("ui_move")
	var whole := pieces(unit, unit)
	_feedback.text = "%s sú jeden celok. Koniec ostal na rovnakom mieste." % _cap(whole) if _bundled \
		else "Celok je zase rozdelený na %s." % whole
	_refresh()


## Pomoc po krokoch: úsek jedného celku, jeden dielik, potom ukážka jedného pohybu.
func show_step() -> void:
	Audio.sfx("voice")
	_help += 1
	if _help == 1:
		_board.marks = [[0, unit]]
		_feedback.text = "Jeden celok je jedna plná priehradka: úsek od 0 po 1 má %s." % pieces(unit, unit)
	elif _help == 2:
		var at := count - 1 if count > target else count
		_board.marks = [[at, at + 1]]
		_feedback.text = "Jeden dielik je 1/%d priehradky, jeden úsek na osi. Počítaj úseky od nuly." % unit
	elif count == target:
		_feedback.text = "Množstvo sedí. Otestuj."
	else:
		var adding := count < target
		change(1 if adding else -1)
		_feedback.text = "Ukážka: %s som jeden dielik. Pokračuj sám a otestuj." % ("pridal" if adding else "odobral")
	_board.queue_redraw()


## Spustí sa len po aktuálnom úspešnom teste a novej presnej kontrole.
func launch() -> void:
	if not _preview_ok or count != target:
		return
	if job["id"] == "telescope":
		Campaign.reach_observatory(2)
	Campaign.record_repair(job["id"], _independent == true)
	Campaign.mark_played("observatory")
	activated.emit()


func _success_text() -> String:
	var start := int(job["start"])
	var sum := ""
	if start > 0:
		sum = "%d/%d %s %d/%d = " % [start, unit, "+" if target > start else "−", absi(target - start), unit]
	sum += "%d/%d" % [target, unit]
	if target > unit:
		return "%s = 1 + %d/%d. Jedna plná priehradka a %s ďalšej." % [sum, target - unit, unit, pieces(target - unit, unit)]
	return "%s. Menej ako jedna plná priehradka." % sum


## Slovensky: „jedna štvrtina“, „dve štvrtiny“, „päť štvrtín“.
static func pieces(n: int, denominator := 4) -> String:
	var forms: Array = NOUNS[denominator]
	var noun: String = forms[0] if n == 1 else (forms[1] if n < 5 else forms[2])
	return "%s %s" % [WORDS[n] if n < WORDS.size() else str(n), noun]


static func _cap(text: String) -> String:
	return text[0].to_upper() + text.substr(1)


func _refresh() -> void:
	if count < unit:
		_bundled = false
	var whole := count / unit
	var rest := count % unit
	_prompt.text = "Skús doplniť energiu. Jedna plná priehradka je jeden celok." if job["id"] == "telescope" and Campaign.observatory == 0 and count < unit \
		else job["prompt"]
	var bar: Variant = [count, unit * BAYS]
	if _bundled:
		var cuts: Array = [unit]
		for i in unit * BAYS - unit:
			cuts.append(1)
		bar = {"cuts": cuts, "filled": 1 + count - unit}
	_board.show_model([bar], [unit * BAYS, count], [], false)
	var items: Array = [FractionStrip.fraction(count, unit, CYAN)]
	if whole > 0 and _board.show_wholes:
		items.append("=")
		items.append(str(whole))
		if rest > 0:
			items.append_array(["+", FractionStrip.fraction(rest, unit, GOLD)])
	_notation.items = items
	launch_button.disabled = not _preview_ok


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _label(font_size: int) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 620
	label.add_theme_font_size_override("font_size", font_size)
	return label
