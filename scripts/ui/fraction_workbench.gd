extends Control
## Pruhy a os zdieľajú mierku. Hodnoty ostávajú celočíselnými počtami dielikov.

signal point_selected(interval: int)

const INK := Color("#e8f3f5")
const QUIET := Color("#869eac")
const TEAL := Color("#78e2d4")
const GOLD := Color("#ffc989")
const EMPTY := Color("#233843")
const EDGE := Color("#49616d")
const FONT: Font = preload("res://assets/ui/font_bold.tres")
const BAR_TOP := 27.0
const BAR_HEIGHT := 40.0
const BAR_SPACING := 64.0
const AXIS_CLICK_PADDING := 24.0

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


func show_model(strips: Array, axis: Array, pieces: Array, can_place: bool) -> void:
	bars = strips
	line = axis
	overlay = pieces
	interactive = can_place
	mouse_default_cursor_shape = CURSOR_ARROW
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	var click_area := Rect2(_start(), _axis_y(), _width(), 0.0).grow(AXIS_CLICK_PADDING)
	if event is InputEventMouseMotion:
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if click_area.has_point(event.position) else CURSOR_ARROW
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and click_area.has_point(event.position)):
		return
	var click := event as InputEventMouseButton
	var x := (click.position.x - _start()) / _width()
	point_selected.emit(clampi(roundi(x * int(line[0])), 0, int(line[0])))
	accept_event()


func _draw() -> void:
	var y := BAR_TOP
	for index in bars.size():
		var model: Variant = bars[index]
		var sizes: Array = []
		var filled: int
		var breadth := 1.0
		var disc := false
		if model is Dictionary:
			sizes = model["cuts"]
			filled = int(model["filled"])
			disc = model.get("shape", "") == "disc"
		else:
			sizes.resize(int(model[1]))
			sizes.fill(1)
			filled = int(model[0])
			breadth = float(model[2]) if model.size() > 2 else 1.0
			disc = model.size() > 3 and model[3] == "disc"
		var color := TEAL if index == 0 else GOLD
		if disc:
			_draw_disc(sizes, filled, color)
		else:
			_draw_bar(sizes, filled, y, breadth, color)
		y += BAR_SPACING
	for whole in range(1, wholes if show_wholes else 1):
		var edge := _start() + _width() * whole / wholes
		draw_line(Vector2(edge, BAR_TOP - 8.0), Vector2(edge, y - BAR_SPACING + BAR_HEIGHT + 8.0), INK, 4.0)
	if not overlay.is_empty():
		_draw_overlay(y)
	if not line.is_empty():
		_draw_axis(_axis_y())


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


func _draw_bar(parts: Array, filled: int, y: float, breadth: float, color: Color) -> void:
	var x := _start()
	var unit := _width() * breadth / _sum(parts)
	for index in parts.size():
		var width := float(parts[index]) * unit
		var rect := Rect2(x + 2.0, y, width - 4.0, BAR_HEIGHT)
		draw_rect(rect, color.darkened(0.52) if index < filled else EMPTY)
		draw_rect(rect, color if index < filled else EDGE, false, 1.5)
		if index < filled:
			for stripe in range(7, int(rect.size.x) - 3, 10):
				var left := rect.position + Vector2(stripe, 31)
				draw_line(left, left + Vector2(4, -22), Color(color, 0.48), 1.5, true)
		x += width


func _draw_disc(parts: Array, filled: int, color: Color) -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.49)
	var radius := minf(91.0, size.y * 0.42)
	var angle := -PI / 2.0
	var unit := TAU / _sum(parts)
	for index in parts.size():
		var finish := angle + float(parts[index]) * unit
		var points := PackedVector2Array([center])
		for i in range(49):
			var direction := Vector2.from_angle(lerpf(angle, finish, i / 48.0))
			points.append(center + direction * radius)
		draw_colored_polygon(points, color.darkened(0.52) if index < filled else EMPTY)
		points.append(center)
		draw_polyline(points, color if index < filled else EDGE, 2.0, true)
		if index < filled:
			var middle := (angle + finish) * 0.5
			for offset in [-0.12, 0.0, 0.12]:
				var direction := Vector2.from_angle(middle + offset)
				draw_line(center + direction * radius * 0.35, center + direction * radius * 0.82, color, 2.0, true)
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
	var point := int(line[1])
	if point < 0:
		return
	var highlight := from + Vector2(0, -5.0)
	var at := highlight + Vector2(step * point, 0)
	for jump in point:
		var arc := PackedVector2Array()
		for i in range(17):
			var progress := i / 16.0
			arc.append(highlight + Vector2(step * (jump + progress), -sin(progress * PI) * minf(step * 0.29, 21.0)))
		draw_polyline(arc, TEAL, 1.6, true)
	draw_line(highlight, at, TEAL, 2.5, true)
	draw_circle(at, 6.0, TEAL, true, -1.0, true)
