extends RoomGame
## Sklad: zlomok z množstva ("quantity": rovnaké priečinky, pošli niekoľko)
## a spravodlivé delenie pásov ("share": každý dron dostane kúsok z každého pásu).

const EMPTY := Color("#233843")
const EDGE := Color("#49616d")
const BAY := [Color("#78e2d4"), Color("#8fb6ff"), Color("#ffc989"), Color("#d79bff"), Color("#9fe07b"), Color("#ff9f8a")]

var trays := 1
var sent := 0
var _picked := -1
var _view: Control
var _tray_label: Label
var _sent_label: Label


func _build() -> void:
	_view = Control.new()
	_view.custom_minimum_size = Vector2(600, 150)
	_view.draw.connect(_draw_view)
	add_child(_view)


func _build_tools(row: HBoxContainer) -> void:
	if job["kind"] == "share":
		choices(row, job["options"].map(func(pair: Array) -> String: return text(pair) + " pásu"), func(index: int) -> void: _picked = index)
		return
	button(row, "− priečinok", _set_trays.bind(-1))
	_tray_label = label(19)
	_tray_label.custom_minimum_size.x = 120
	row.add_child(_tray_label)
	button(row, "+ priečinok", _set_trays.bind(1))
	button(row, "− poslať", _set_sent.bind(-1))
	_sent_label = label(19)
	_sent_label.custom_minimum_size.x = 110
	row.add_child(_sent_label)
	button(row, "+ poslať", _set_sent.bind(1))
	_refresh()


func _set_trays(delta: int) -> void:
	trays = clampi(trays + delta, 1, 9)
	sent = mini(sent, trays)
	Audio.sfx("tick", 0.9 + trays * 0.05)
	_refresh()


func _set_sent(delta: int) -> void:
	sent = clampi(sent + delta, 0, trays)
	Audio.sfx("tick", 1.0 + sent * 0.05)
	_refresh()


func _refresh() -> void:
	_tray_label.text = "Priečinky: %d" % trays
	_sent_label.text = "Letí: %d" % sent
	_view.queue_redraw()


func _check() -> bool:
	if job["kind"] == "share":
		return _check_share()
	var total := int(job["total"])
	var goal: Array = job["fraction"]
	if total % trays != 0:
		say("%d článkov sa do %d rovnakých priečinkov nerozdelí. Priečinky musia byť rovnaké." % [total, trays])
		return false
	var cells := sent * total / trays
	if sent * int(goal[1]) == int(goal[0]) * trays:
		say("%d z %d priečinkov = %d/%d z %d článkov = %d článkov. Dron letí." % [sent, trays, sent, trays, total, cells])
		return true
	say("Posielaš %d/%d z %d článkov, to je %d článkov. Úloha chce %s." % [sent, trays, total, cells, text(goal)])
	return false


func _ready_to_check() -> bool:
	return job["kind"] != "share" or _picked >= 0


func _check_share() -> bool:
	var each := [int(job["strips"]), int(job["receivers"])]
	var pick: Array = job["options"][_picked]
	if int(pick[0]) * each[1] == each[0] * int(pick[1]):
		say("Každý dron dostane z každého pásu 1/%d, z %d pásov spolu %s jedného pásu." % [each[1], each[0], text(each)])
		return true
	say("Spočítaj farbu jedného drona: z každého pásu má 1/%d. Koľko takých kúskov má spolu?" % each[1])
	return false


func _hint(level: int) -> String:
	if job["kind"] == "share":
		return "Každý pás je rozrezaný na %d rovnakých kúskov, jeden pre každého drona." % int(job["receivers"]) if level == 1 \
			else "Jeden dron má %d kúsky, každý je 1/%d pásu." % [int(job["strips"]), int(job["receivers"])]
	var goal: Array = job["fraction"]
	if level == 1:
		return "Menovateľ %d hovorí, na koľko rovnakých priečinkov rozdelíš články." % int(goal[1])
	return "V každom priečinku bude %d článkov. Čitateľ %d hovorí, koľko priečinkov pošleš." % [int(job["total"]) / int(goal[1]), int(goal[0])]


func _draw_view() -> void:
	if job["kind"] == "share":
		_draw_strips()
		return
	var total := int(job["total"])
	var per_row := mini(total, 12)
	var side := minf(40.0, (_view.size.x - 20.0) / per_row)
	var even := total % trays == 0
	for cell in total:
		var at := Vector2(10 + (cell % per_row) * side, 12 + (cell / per_row) * (side + 6))
		# Priečinok článku; pri nerovnakom delení sa priečinky prekrývajú (zlé delenie).
		var tray := cell * trays / total
		var color: Color = BAY[tray % BAY.size()] if trays > 1 else EDGE
		var rect := Rect2(at, Vector2(side - 6, side - 6))
		var flying := tray < sent
		_view.draw_rect(rect, color.darkened(0.25) if flying else EMPTY)
		_view.draw_rect(rect, color if even else Color("#ff6b6b"), false, 2.0)
		if flying:
			_view.draw_line(rect.get_center() + Vector2(-6, 4), rect.get_center() + Vector2(0, -6), Color.WHITE, 2.0)
			_view.draw_line(rect.get_center() + Vector2(0, -6), rect.get_center() + Vector2(6, 4), Color.WHITE, 2.0)


## Pásy pod sebou, každý rozrezaný na kúsky; farba kúsku = dron, ktorý ho dostane.
func _draw_strips() -> void:
	var strips := int(job["strips"])
	var receivers := int(job["receivers"])
	var width := _view.size.x - 40.0
	for strip in strips:
		for piece in receivers:
			var rect := Rect2(20 + width * piece / receivers, 10 + strip * 44, width / receivers - 4, 34)
			_view.draw_rect(rect, BAY[piece % BAY.size()].darkened(0.4))
			_view.draw_rect(rect, BAY[piece % BAY.size()], false, 2.0)
