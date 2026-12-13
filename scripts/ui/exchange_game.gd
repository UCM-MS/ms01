extends RoomGame
## Spojovňa: rôzne dieliky sa najprv rozmenia na rovnaké (dĺžka sa nemení), potom sa spoja
## ("add") alebo odpoja ("subtract"). Spojenie rôznych dielikov ukáže, prečo nefunguje.

const UNITS := [2, 3, 4, 6, 8, 12]

var pieces: Array = []
var _unit := 4
var _board: Workbench


func _build() -> void:
	for pair: Array in job["pieces"]:
		pieces.append([int(pair[0]), int(pair[1])])
	_board = board()
	_show([])


func _build_tools(row: HBoxContainer) -> void:
	var selector := OptionButton.new()
	for unit in UNITS:
		selector.add_item("Rozmeň na 1/%d" % unit)
	selector.selected = UNITS.find(_unit)
	selector.item_selected.connect(func(index: int) -> void: _unit = UNITS[index])
	row.add_child(selector)
	button(row, "Rozmeň", exchange)


## Rozmení pôvodné dieliky na zvolené, ak to ide bez zmeny dĺžky (menovateľ ho delí).
## Vždy z pôvodných, aby sa dala každá voľba vrátiť inou.
func exchange() -> void:
	var stuck: Array = []
	pieces.clear()
	for pair: Array in job["pieces"]:
		var piece := [int(pair[0]), int(pair[1])]
		if _unit % piece[1] == 0:
			piece = [piece[0] * _unit / piece[1], _unit]
		else:
			stuck.append(text(piece))
		pieces.append(piece)
	if not stuck.is_empty() and _independent == null:
		_independent = false  # neúspešné rozmenenie je pokus
	Audio.sfx("ui_move")
	_show([])
	say("Rozmenené na 1/%d, dĺžky sa nezmenili." % _unit if stuck.is_empty() \
		else "%s sa na 1/%d rozmeniť nedá: nevyjde celý počet dielikov." % [", ".join(stuck), _unit])


func _show(extra: Array) -> void:
	var strips: Array = pieces.map(func(piece: Array) -> Array: return [piece[0], piece[1]])
	_board.show_model(strips + extra, [], [], false)


func _check() -> bool:
	var a: Array = pieces[0]
	var b: Array = pieces[1]
	var adding: bool = job["kind"] == "add"
	if a[1] != b[1]:
		if adding:
			var naive := [a[0] + b[0], a[1] + b[1]]
			_show([naive])
			say("Spojiť %s a %s nejde: %s by bolo kratšie ako %s, hoci pridávaš. Najprv rozmeň na rovnaké dieliky." % [text(a), text(b), text(naive), text(a)])
		else:
			say("Od %s nejde odpojiť %s, kým nie sú dieliky rovnaké. Najprv ich rozmeň." % [text(a), text(b)])
		return false
	var result := [a[0] + b[0] if adding else a[0] - b[0], a[1]]
	_show([result])
	var start: Array = job["pieces"]
	say("%s %s %s = %s %s %s = %s." % [text(start[0]), "+" if adding else "−", text(start[1]), text(a), "+" if adding else "−", text(b), text(result)])
	return true


func _hint(level: int) -> String:
	var dens: Array = job["pieces"].map(func(pair: Array) -> int: return int(pair[1]))
	var common: int = dens[0] * dens[1] / Fraction.gcd(dens[0], dens[1])
	if level == 1:
		return "Hľadaj dieliky, na ktoré sa dajú rozmeniť oba: menovateľ, ktorý je násobkom %d aj %d." % [dens[0], dens[1]]
	return "Skús rozmeniť na 1/%d." % common
