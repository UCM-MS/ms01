extends Control
## Pruhy a os zdieľajú mierku. Hodnoty ostávajú celočíselnými počtami dielikov.
## Pohyb je len na obrazovke: `bars` a `line` sa menia hneď, kreslenie ich dobehne
## (pri Settings.reduced_motion skočí rovno na koniec).

signal point_selected(interval: int)
## Hráč pretiahol dielik z podnosu na posledný pruh (+1) alebo z neho von (−1).
signal piece_dragged(delta: int)

const INK := Color("#e8f3f5")
const QUIET := Color("#869eac")
const TEAL := Color("#78e2d4")
const GOLD := Color("#ffc989")
const RED := Color("#ff6b6b")
const EMPTY := Color("#233843")
const EDGE := Color("#49616d")
const FONT: Font = preload("res://assets/ui/font_bold.tres")
const BAR_TOP := 27.0
const BAR_HEIGHT := 40.0
const BAR_SPACING := 64.0
const AXIS_CLICK_PADDING := 24.0
## Dielikov za sekundu, ktoré dobehne kreslenie.
const FILL_SPEED := 9.0
const TRAY_HEIGHT := 26.0

var bars: Array = []
var line: Array = []
var overlay: Array = []
var interactive := false
## Koľko celkov má os (0, 1, 2…); pruhy aj os sa delia na rovnaké priehradky.
var wholes := 1
## false: os ukáže len krajné čísla a pruh nedelí celky (hráč hľadá jeden celok sám).
var show_wholes := true
## Zvýraznené úseky osi [od, do] v dielikoch (pomoc).
var marks: Array = []
## Pod pruhmi je podnos s dielikom na ťahanie (úlohy „zostav“).
var draggable := false

var _shown: Array[float] = []
var _shown_point := -1.0
var _sweep := -1.0
var _gap := 0.0
var _glow := 0.0
var _shake := 0.0
var _sparks: Array = []
var _drag_from := 0
var _drag_at := Vector2.ZERO


func show_model(strips: Array, axis: Array, pieces: Array, can_place: bool) -> void:
	var old_cuts := _cuts(bars[0]) if not bars.is_empty() else []
	var old_value := _fraction(bars[0]) if not bars.is_empty() else -1.0
	var same_task := bars.size() == strips.size() and line.size() == axis.size() and (axis.is_empty() or int(axis[0]) == int(line[0]))
	bars = strips
	line = axis
	overlay = pieces
	interactive = can_place
	mouse_default_cursor_shape = CURSOR_ARROW
	if not bars.is_empty() and same_task and old_cuts != _cuts(bars[0]):
		if _filled(bars[0]) == 0:
			_sweep = 0.0  # nový rez: laser prejde celkom a dieliky sa rozostúpia
			_gap = 1.0
			Audio.sfx("cut")
		elif is_equal_approx(old_value, _fraction(bars[0])):
			_gap = 1.0  # rozdelenie alebo zviazanie: rovnaký koniec, iné dieliky
			_glow = 1.0
			Audio.sfx("ui_move")
		same_task = false
	if not same_task or _shown.size() != bars.size():
		_shown.clear()
		for model: Variant in bars:
			_shown.append(float(_filled(model)))
	if not same_task or line.is_empty() or int(line[1]) < 0 or _shown_point < 0.0:
		_shown_point = float(line[1]) if not line.is_empty() else -1.0
	_animate()


## Nová úloha: nič z predošlej sa nedokresľuje, prvý model sa ukáže hneď.
func reset() -> void:
	bars = []
	line = []
	marks = []
	_shown.clear()
	_shown_point = -1.0
	_sweep = -1.0
	_gap = 0.0
	_glow = 0.0
	_shake = 0.0
	_sparks.clear()
	_drag_from = 0


## Krátke zatrasenie a červený okraj pri zlej odpovedi; nič neblokuje.
func flash_wrong() -> void:
	_shake = 0.35
	_animate()


## Iskry na konci postaveného množstva pri správnej odpovedi.
func celebrate() -> void:
	var at := _end_point()
	for i in 14:
		var direction := Vector2.from_angle(randf() * TAU)
		_sparks.append([at, direction * randf_range(70.0, 170.0), randf_range(0.25, 0.45)])
	_animate()


func _animate() -> void:
	if Settings.reduced_motion:
		for index in _shown.size():
			_shown[index] = float(_filled(bars[index]))
		_shown_point = float(line[1]) if not line.is_empty() else -1.0
		_sweep = -1.0
		_gap = 0.0
		_shake = 0.0
		_sparks.clear()
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	var busy := false
	for index in _shown.size():
		var goal := float(_filled(bars[index]))
		_shown[index] = move_toward(_shown[index], goal, FILL_SPEED * delta)
		busy = busy or _shown[index] != goal
	if not line.is_empty() and int(line[1]) >= 0:
		_shown_point = move_toward(_shown_point, float(line[1]), FILL_SPEED * 0.8 * delta)
		busy = busy or _shown_point != float(line[1])
	if _sweep >= 0.0:
		_sweep += delta * 2.6
		if _sweep > 1.0:
			_sweep = -1.0
	_gap = maxf(_gap - delta * 2.5, 0.0)
	_glow = maxf(_glow - delta * 1.2, 0.0)
	_shake = maxf(_shake - delta, 0.0)
	for spark: Array in _sparks:
		spark[0] += spark[1] * delta
		spark[1] *= 0.9
		spark[2] -= delta
	_sparks = _sparks.filter(func(spark: Array) -> bool: return spark[2] > 0.0)
	busy = busy or _sweep >= 0.0 or _gap > 0.0 or _glow > 0.0 or _shake > 0.0 or not _sparks.is_empty() or _drag_from != 0
	queue_redraw()
	if not busy:
		set_process(false)


func _gui_input(event: InputEvent) -> void:
	if draggable and _drag(event):
		accept_event()
		return
	if not interactive:
		return
	var click_area := Rect2(_start(), _axis_y(), _width(), 0.0).grow(AXIS_CLICK_PADDING)
	if event is InputEventMouseMotion:
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if click_area.has_point(event.position) else CURSOR_ARROW
	var pressed: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var dragged: bool = event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT
	if not ((pressed or dragged) and click_area.has_point(event.position)):
		return
	var x: float = (event.position.x - _start()) / _width()
	point_selected.emit(clampi(roundi(x * int(line[0])), 0, int(line[0])))
	accept_event()


## Ťahanie dielikov: z podnosu na posledný pruh pridá, z pruhu von odoberie.
func _drag(event: InputEvent) -> bool:
	if bars.is_empty():
		return false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _tray_rect().has_point(event.position):
				_drag_from = 1
			elif _last_bar_rect().has_point(event.position) and _filled(bars[-1]) > 0:
				_drag_from = -1
			else:
				return false
			_drag_at = event.position
			_animate()
			return true
		if _drag_from == 0:
			return false
		var inside := _last_bar_rect().grow(12.0).has_point(event.position)
		if (_drag_from == 1 and inside) or (_drag_from == -1 and not inside):
			piece_dragged.emit(_drag_from)
		_drag_from = 0
		queue_redraw()
		return true
	if event is InputEventMouseMotion:
		var over: bool = _tray_rect().has_point(event.position) or _last_bar_rect().has_point(event.position)
		mouse_default_cursor_shape = CURSOR_DRAG if _drag_from != 0 else (CURSOR_POINTING_HAND if over else CURSOR_ARROW)
		if _drag_from != 0:
			_drag_at = event.position
			return true
	return false


func _draw() -> void:
	var offset := Vector2(sin(_shake * 60.0) * 6.0 * _shake / 0.35, 0.0)
	draw_set_transform(offset)
	var y := BAR_TOP
	for index in bars.size():
		var model: Variant = bars[index]
		var sizes := _cuts(model)
		var breadth := 1.0
		var disc := false
		if model is Dictionary:
			disc = model.get("shape", "") == "disc"
		else:
			breadth = float(model[2]) if model.size() > 2 else 1.0
			disc = model.size() > 3 and model[3] == "disc"
		var color := TEAL if index == 0 else GOLD
		if _shake > 0.0:
			color = RED
		var shown: float = _shown[index] if index < _shown.size() else float(_filled(model))
		if disc:
			_draw_disc(sizes, roundi(shown), color)
		else:
			_draw_bar(sizes, shown, y, breadth, color)
		y += BAR_SPACING
	for whole in range(1, wholes if show_wholes else 1):
		var edge := _start() + _width() * whole / wholes
		draw_line(Vector2(edge, BAR_TOP - 8.0), Vector2(edge, y - BAR_SPACING + BAR_HEIGHT + 8.0), INK, 4.0)
	if _sweep >= 0.0 and not bars.is_empty():
		var x := _start() + _width() * _sweep
		draw_line(Vector2(x, BAR_TOP - 10.0), Vector2(x, BAR_TOP + BAR_HEIGHT + 10.0), Color(1.0, 0.35, 0.35), 3.0)
		draw_circle(Vector2(x, BAR_TOP - 10.0), 4.0, Color(1.0, 0.8, 0.8))
	if _glow > 0.0 and not bars.is_empty():
		var end := _start() + _width() * _fraction(bars[0])
		draw_line(Vector2(end, BAR_TOP - 12.0), Vector2(end, BAR_TOP + BAR_HEIGHT + 12.0), Color(GOLD, _glow), 5.0)
	if not overlay.is_empty():
		_draw_overlay(y)
	if not line.is_empty():
		_draw_axis(_axis_y())
	if draggable and not bars.is_empty():
		_draw_tray()
	for spark: Array in _sparks:
		draw_circle(spark[0], 2.5, Color(GOLD, clampf(spark[2] * 3.0, 0.0, 1.0)))
	draw_set_transform(Vector2.ZERO)


func _start() -> float:
	return 32.0


func _width() -> float:
	return size.x - 64.0


func _axis_y() -> float:
	var below_bars := BAR_TOP + (bars.size() - 1) * BAR_SPACING + BAR_HEIGHT + 35.0
	return maxf(size.y * 0.46, below_bars)


func _sum(parts: Array) -> float:
	var total := 0.0
	for part: Variant in parts:
		total += float(part)
	return total


func _cuts(model: Variant) -> Array:
	if model is Dictionary:
		return model["cuts"]
	var sizes: Array = []
	sizes.resize(int(model[1]))
	sizes.fill(1)
	return sizes


func _filled(model: Variant) -> int:
	return int(model["filled"]) if model is Dictionary else int(model[0])


## Podiel naplnenej dĺžky pruhu (0–1), nezávisle od toho, na koľko dielikov je rozdelený.
func _fraction(model: Variant) -> float:
	var parts := _cuts(model)
	var total := 0.0
	for index in mini(_filled(model), parts.size()):
		total += float(parts[index])
	return total / _sum(parts)


func _end_point() -> Vector2:
	if not line.is_empty() and int(line[1]) >= 0:
		return Vector2(_start() + _width() * int(line[1]) / int(line[0]), _axis_y())
	if bars.is_empty():
		return size / 2.0
	var row := bars.size() - 1
	return Vector2(_start() + _width() * _fraction(bars[row]), BAR_TOP + row * BAR_SPACING + BAR_HEIGHT / 2.0)


func _last_bar_rect() -> Rect2:
	return Rect2(_start(), BAR_TOP + (bars.size() - 1) * BAR_SPACING, _width(), BAR_HEIGHT)


func _tray_rect() -> Rect2:
	var piece := _width() / _sum(_cuts(bars[-1]))
	return Rect2(size.x - 32.0 - piece, size.y - TRAY_HEIGHT - 6.0, piece, TRAY_HEIGHT)


func _draw_tray() -> void:
	var tray := _tray_rect()
	draw_string(FONT, tray.position + Vector2(-150.0, 19.0), "ťahaj dielik ›", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, QUIET)
	draw_rect(tray, GOLD.darkened(0.55))
	draw_rect(tray, GOLD, false, 2.0)
	if _drag_from != 0:
		var ghost := Rect2(_drag_at - tray.size / 2.0, tray.size)
		draw_rect(ghost, Color(GOLD, 0.45))
		draw_rect(ghost, GOLD, false, 2.0)


func _draw_bar(parts: Array, shown: float, y: float, breadth: float, color: Color) -> void:
	var x := _start()
	var unit := _width() * breadth / _sum(parts)
	var spread := sin(_gap * PI) * 7.0
	for index in parts.size():
		var width := float(parts[index]) * unit
		var shift := (index - (parts.size() - 1) / 2.0) * spread
		var rect := Rect2(x + 2.0 + shift, y, width - 4.0, BAR_HEIGHT)
		var fill := clampf(shown - index, 0.0, 1.0)
		draw_rect(rect, EMPTY)
		if fill > 0.0:
			draw_rect(Rect2(rect.position, Vector2(rect.size.x * fill, rect.size.y)), color.darkened(0.52))
		draw_rect(rect, color if fill >= 1.0 else EDGE, false, 1.5)
		if fill >= 1.0:
			for stripe in range(7, int(rect.size.x) - 3, 10):
				var left := rect.position + Vector2(stripe, 31)
				draw_line(left, left + Vector2(4, -22), Color(color, 0.48), 1.5, true)
		x += width


func _draw_disc(parts: Array, filled: int, color: Color) -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.49)
	var radius := minf(91.0, size.y * 0.42)
	var angle := -PI / 2.0
	var unit := TAU / _sum(parts)
	var spread := sin(_gap * PI) * 8.0
	for index in parts.size():
		var finish := angle + float(parts[index]) * unit
		var middle := (angle + finish) * 0.5
		var piece_center := center + Vector2.from_angle(middle) * spread
		var points := PackedVector2Array([piece_center])
		for i in range(49):
			var direction := Vector2.from_angle(lerpf(angle, finish, i / 48.0))
			points.append(piece_center + direction * radius)
		draw_colored_polygon(points, color.darkened(0.52) if index < filled else EMPTY)
		points.append(piece_center)
		draw_polyline(points, color if index < filled else EDGE, 2.0, true)
		if index < filled:
			for offset in [-0.12, 0.0, 0.12]:
				var direction := Vector2.from_angle(middle + offset)
				draw_line(piece_center + direction * radius * 0.35, piece_center + direction * radius * 0.82, color, 2.0, true)
		angle = finish


func _draw_overlay(y: float) -> void:
	var unit := _width() / _sum(overlay)
	var edge := _start() + float(overlay[0]) * unit
	draw_dashed_line(Vector2(edge, y - 6), Vector2(edge, y + overlay.size() * 24), QUIET, 1.0, 4.0)
	for i in overlay.size():
		var rect := Rect2(_start(), y + i * 24, float(overlay[i]) * unit, 16.0)
		draw_rect(rect, EMPTY)
		draw_rect(rect, TEAL if i % 2 == 0 else GOLD, false, 2.0)


func _draw_axis(y: float) -> void:
	var divisions := int(line[0])
	var step := _width() / divisions
	var from := Vector2(_start(), y)
	draw_line(from, from + Vector2(_width(), 0), INK, 2.0, true)
	for tick in range(divisions + 1):
		var at := from + Vector2(step * tick, 0.0)
		draw_line(at - Vector2(0, 9), at + Vector2(0, 9), INK, 2.0, true)
	for whole in wholes + 1:
		if not show_wholes and whole not in [0, wholes]:
			continue
		var label_at := from + Vector2(_width() * whole / wholes - (4.0 if whole == 0 else 7.0), 34)
		draw_string(FONT, label_at, str(whole), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, INK)
	for mark: Array in marks:
		draw_line(from + Vector2(step * mark[0], 0), from + Vector2(step * mark[1], 0), GOLD, 7.0)
	if int(line[1]) < 0:
		return
	# Bodka skáče po úsekoch od nuly; rozbehnutý skok kreslí rozpracovaný oblúk.
	var highlight := from + Vector2(0, -5.0)
	var hop := minf(step * 0.29, 21.0)
	var shown := clampf(_shown_point, 0.0, float(divisions))
	var whole_jumps := floori(shown)
	for jump in whole_jumps:
		_draw_arc(highlight, step, jump, 1.0, hop)
	var partial := shown - whole_jumps
	if partial > 0.0:
		_draw_arc(highlight, step, whole_jumps, partial, hop)
	var at := highlight + Vector2(step * shown, -sin(partial * PI) * hop)
	draw_line(highlight, highlight + Vector2(step * shown, 0), TEAL, 2.5, true)
	draw_circle(at, 6.0, TEAL, true, -1.0, true)


func _draw_arc(origin: Vector2, step: float, jump: int, progress: float, hop: float) -> void:
	var arc := PackedVector2Array()
	for i in range(17):
		var t := progress * i / 16.0
		arc.append(origin + Vector2(step * (jump + t), -sin(t * PI) * hop))
	draw_polyline(arc, TEAL, 1.6, true)
