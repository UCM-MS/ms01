class_name ObservatoryRepair
extends VBoxContainer
## Oprava vyhliadky: dve priehradky na osi 0–2, jedna priehradka je jeden celok.
## Stav je jediné celé číslo `count` (počet dielikov); popisy, náhľad aj chyba sa z neho počítajú.

signal previewed(count: int)
signal activated

const Workbench := preload("res://scripts/ui/fraction_workbench.gd")
const CYAN := Color("#78e2d4")
const GOLD := Color("#ffc989")
const BAYS := 2
const WORDS := ["nula", "jedna", "dve", "tri", "štyri", "päť", "šesť", "sedem", "osem"]

## Dielik je štvrtina priehradky; ďalekohľad potrebuje päť štvrtín jednej priehradky.
const PIECES := 4
const TARGET := 5

var count := 0
## Posledný test sedel a odvtedy sa dieliky nehýbali.
var _preview_ok := false
var _prompt: Label
var _board: Workbench
var _notation: FractionStrip
var _feedback: Label
var add_button: Button
var remove_button: Button
var test_button: Button
var help_button: Button
var launch_button: Button


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_prompt = _label(20)
	add_child(_prompt)
	var row := HBoxContainer.new()
	add_child(row)
	_board = Workbench.new()
	_board.wholes = BAYS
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
	help_button = _button(actions, "Ukáž jeden krok", show_step)
	launch_button = _button(actions, "Spustiť ďalekohľad", launch)
	_feedback = _label(19)
	_feedback.custom_minimum_size.y = 52
	add_child(_feedback)
	# Uložený postup: po prvom celku sa pokračuje od štyroch štvrtín, hotová oprava ukáže päť.
	count = [0, PIECES, TARGET][Campaign.observatory]
	if Campaign.observatory == 2:
		_feedback.text = "Ďalekohľad beží. Opravu si môžeš zopakovať."
	_refresh()


func change(delta: int) -> void:
	var next := clampi(count + delta, 0, PIECES * BAYS)
	if next == count:
		Audio.sfx("bzzt")
		_feedback.text = "Priehradky sú plné." if delta > 0 else "Priehradky sú prázdne."
		return
	count = next
	_preview_ok = false
	Audio.sfx("tick", 1.0 + count * 0.04)
	_feedback.text = ""
	if count == PIECES:
		_feedback.text = "%d/%d = 1. Jedna plná priehradka je jeden celok." % [count, PIECES]
		Campaign.reach_observatory(1)
	_refresh()


## Náhľad pri presne tom množstve, ktoré hráč postavil; dieliky ostávajú na mieste.
func test() -> void:
	var gap := count - TARGET
	_preview_ok = gap == 0
	previewed.emit(count)
	if gap < 0:
		Audio.sfx("bzzt")
		_feedback.text = "%s %s. Dieliky, ktoré máš, ostávajú na mieste." % ["Chýbajú" if -gap in [2, 3, 4] else "Chýba", pieces(-gap)]
	elif gap > 0:
		Audio.sfx("bzzt")
		var extra := pieces(gap)
		_feedback.text = "%s %s navyše. Odober dielik." % [extra[0].to_upper() + extra.substr(1), "sú" if gap in [2, 3, 4] else "je"]
	else:
		Audio.sfx("correct")
		_feedback.text = "%d/%d = 1 + 1/%d. Jedna plná priehradka a jedna štvrtina ďalšej." % [count, PIECES, PIECES]
	_refresh()


func show_step() -> void:
	Audio.sfx("voice")
	_feedback.text = "Jeden dielik je jeden úsek od nuly po prvú značku. Počítaj úseky od nuly: pri značke 1 je plná prvá priehradka."


## Spustí sa len po aktuálnom úspešnom teste a novej presnej kontrole.
func launch() -> void:
	if not _preview_ok or count != TARGET:
		return
	Campaign.reach_observatory(2)
	activated.emit()


## Slovensky: „jedna štvrtina“, „dve štvrtiny“, „päť štvrtín“.
static func pieces(n: int) -> String:
	var noun := "štvrtina" if n == 1 else ("štvrtiny" if n < 5 else "štvrtín")
	return "%s %s" % [WORDS[n] if n < WORDS.size() else str(n), noun]


func _refresh() -> void:
	var whole := count / PIECES
	var rest := count % PIECES
	_prompt.text = "Skús doplniť energiu. Jedna plná priehradka je jeden celok." if Campaign.observatory == 0 and count < PIECES \
		else "Ďalekohľad potrebuje päť štvrtín jednej priehradky. Pridaj dieliky a otestuj."
	_board.show_model([[count, PIECES * BAYS]], [PIECES * BAYS, count], [], false)
	var items: Array = [FractionStrip.fraction(count, PIECES, CYAN)]
	if whole > 0:
		items.append("=")
		items.append(str(whole))
		if rest > 0:
			items.append_array(["+", FractionStrip.fraction(rest, PIECES, GOLD)])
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
