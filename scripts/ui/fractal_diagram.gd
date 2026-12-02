extends Control

enum Pattern { TRIANGLE, SNOWFLAKE, TREE }

const GOLD := Color("#ffd487")
const COLORS := [Color("#53dcf5"), Color("#a4bbff"), Color("#78f1bd")]

var _pattern := Pattern.TRIANGLE
var _step := 0
var _current := PackedVector2Array()
var _highlight := PackedVector2Array()
var _previous := PackedVector2Array()
var _transition: Tween
var _reveal := 1.0:
	set(value):
		_reveal = value
		queue_redraw()


func show_step(pattern: Pattern, step: int) -> void:
	if _transition:
		_transition.kill()
	_previous = _current if pattern == _pattern and step != _step else PackedVector2Array()
	_pattern = pattern
	_step = step
	_current = PackedVector2Array()
	_highlight = PackedVector2Array()
	match pattern:
		Pattern.TRIANGLE:
			var top := Vector2(0, -0.5)
			var left := Vector2(-0.56, 0.47)
			var right := Vector2(0.56, 0.47)
			_triangle(top, left, right, step)
			_highlight = PackedVector2Array([top, top.lerp(left, 0.5), top.lerp(right, 0.5), top])
		Pattern.SNOWFLAKE:
			var top := Vector2(0, -0.60)
			var left := Vector2(-0.52, 0.30)
			var right := Vector2(0.52, 0.30)
			_koch(top, left, step)
			_koch(left, right, step)
			_koch(right, top, step)
			_current.append(top)
			if step > 0:
				# Prvá štvrtina úsekov na jednej strane tvorí zmenšenú kópiu celej strany.
				_highlight = _current.slice(0, (1 << (2 * (step - 1))) + 1)
		Pattern.TREE:
			var root := Vector2(0, 0.48)
			_branch(root, -PI / 2.0, 0.36, step)
			if step > 0:
				_highlight = _current.slice(2, 2 * (1 << step))
	_reveal = 1.0
	if not _previous.is_empty():
		_reveal = 0.0
		_transition = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_transition.tween_property(self, "_reveal", 1.0, 0.36)


func _draw() -> void:
	var center := size * 0.5
	for x in range(24, int(size.x), 32):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color("#152b40"))
	for y in range(16, int(size.y), 32):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color("#152b40"))
	for radius in [96.0, 172.0, 216.0]:
		draw_arc(center, radius, 0.0, TAU, 96, Color("#244458"), 1.0, true)

	var color: Color = COLORS[_pattern]
	if _reveal < 1.0:
		_draw_shape(_previous, color * Color(1, 1, 1, 0.75 * (1.0 - _reveal)))
	_draw_shape(_current, color * Color(1, 1, 1, _reveal))
	if _step > 0:
		var line := _canvas_points(_highlight)
		var gold := GOLD * Color(1, 1, 1, _reveal)
		if _pattern == Pattern.TREE:
			draw_multiline(line, gold, 3.2, true)
		else:
			draw_polyline(line, gold, 2.6, true)


func _draw_shape(points: PackedVector2Array, color: Color) -> void:
	if points.is_empty():
		return
	var scaled := _canvas_points(points)
	match _pattern:
		Pattern.TRIANGLE:
			var fill := color * Color(1, 1, 1, 0.35)
			for i in range(0, scaled.size(), 3):
				var triangle := scaled.slice(i, i + 3)
				draw_colored_polygon(triangle, fill)
				triangle.append(triangle[0])
				draw_polyline(triangle, color, 1.4, true)
		Pattern.SNOWFLAKE:
			draw_polyline(scaled, color * Color(1, 1, 1, 0.17), 9.0, true)
			draw_polyline(scaled, color, 2.2, true)
		Pattern.TREE:
			draw_multiline(scaled, color * Color(1, 1, 1, 0.22), 9.0, true)
			draw_multiline(scaled, color, 3.0, true)


func _canvas_points(points: PackedVector2Array) -> PackedVector2Array:
	var diameter := minf(size.x, size.y) * 0.76
	var transform := Transform2D(0.0, Vector2.ONE * diameter, 0.0, size * 0.5)
	return transform * points


func _triangle(a: Vector2, b: Vector2, c: Vector2, step: int) -> void:
	if step == 0:
		_current.append(a)
		_current.append(b)
		_current.append(c)
		return
	var ab := (a + b) * 0.5
	var bc := (b + c) * 0.5
	var ca := (c + a) * 0.5
	_triangle(a, ab, ca, step - 1)
	_triangle(ab, b, bc, step - 1)
	_triangle(ca, bc, c, step - 1)


func _koch(a: Vector2, b: Vector2, step: int) -> void:
	if step == 0:
		_current.append(a)
		return
	var third := (b - a) / 3.0
	var left := a + third
	var right := b - third
	var tip := left + third.rotated(PI / 3.0)
	_koch(a, left, step - 1)
	_koch(left, tip, step - 1)
	_koch(tip, right, step - 1)
	_koch(right, b, step - 1)


func _branch(start: Vector2, angle: float, length: float, step: int) -> void:
	var end := start + Vector2.from_angle(angle) * length
	_current.append(start)
	_current.append(end)
	if step > 0:
		_branch(end, angle - 0.52, length * 0.66, step - 1)
		_branch(end, angle + 0.52, length * 0.66, step - 1)
