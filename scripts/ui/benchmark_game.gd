extends RoomGame
## Reaktor: porovnanie s polovicou ("half") alebo s celkom ("one").
## Najprv odhad (výber kazety), test potom ukáže náplne na jednej mierke.

var _picked := -1
var _board: Workbench


func _build() -> void:
	_board = board()


func _build_tools(row: HBoxContainer) -> void:
	var captions: Array = job["options"].map(func(pair: Array) -> String: return "Kazeta " + text(pair))
	choices(row, captions, func(index: int) -> void: _picked = index)


## Náplne oboch kaziet pod sebou a os s polovicou.
func _reveal() -> void:
	var options: Array = job["options"]
	_board.show_model([[options[0][0], options[0][1]], [options[1][0], options[1][1]]], [2, 1 if job["kind"] == "half" else 2], [], false)


func _best() -> int:
	var options: Array = job["options"]
	if job["kind"] == "half":
		return 0 if not less(options[0], [1, 2]) else 1
	return 0 if less(options[1], options[0]) else 1


func _ready_to_check() -> bool:
	return _picked >= 0


func _check() -> bool:
	_reveal()
	var options: Array = job["options"]
	var pick: Array = options[_picked]
	var other: Array = options[1 - _picked]
	if job["kind"] == "half":
		if _picked == _best():
			say("%s je aspoň polovica: %d je aspoň polovica z %d. %s je pod polovicou. Chladič sa otvára." % [text(pick), pick[0], pick[1], text(other)])
			return true
		say("%s je pod polovicou: polovica z %d je %s. Skús druhú kazetu." % [text(pick), pick[1], str(pick[1] / 2.0).replace(".", ",")])
		return false
	var gap_pick := [int(pick[1]) - int(pick[0]), pick[1]]
	var gap_other := [int(other[1]) - int(other[0]), other[1]]
	if _picked == _best():
		say("Do celku chýba %s pri %s a %s pri %s. Menší kúsok chýba pri %s, je bližšie k plnej." % [text(gap_pick), text(pick), text(gap_other), text(other), text(pick)])
		return true
	say("%s chýba do celku %s, %s chýba len %s. Bližšie k plnej je tá, ktorej chýba menej." % [text(pick), text(gap_pick), text(other), text(gap_other)])
	return false


func _hint(level: int) -> String:
	if level >= 2:
		_reveal()
		return "Pozri náplne na doske: značka v strede osi je polovica, koniec osi je plná kazeta."
	if job["kind"] == "half":
		return "Nájdi polovicu menovateľa (polovica z 8 je 4, z 9 je 4,5) a porovnaj s ňou čitateľa."
	return "Spočítaj, koľko každej kazete chýba do celku. Ktorý chýbajúci kúsok je menší?"
