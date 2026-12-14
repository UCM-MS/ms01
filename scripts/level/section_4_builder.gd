extends KitBuilder
## Geometria, osvetlenie a trasy nákladných palúb.

const SIGN_FONT := preload("res://assets/ui/font_bold.tres")
const ROUTE_STEP := 0.5
const WALL_MARGIN := 0.22

var _obstacles: Array[Rect2] = []
var _grids: Dictionary = {}


func build(data: Dictionary) -> void:
	super.build(data)
	for sign: Dictionary in data.get("signs", []):
		_add_sign(sign)
	for fixture: Array in data.get("fixtures", []):
		_add_fixture(fixture)
	for lane: Dictionary in data.get("lanes", []):
		var start := to_world(lane["from"], 0.035)
		var finish := to_world(lane["to"], 0.035)
		_box(self, Vector3(0.085, 0.025, start.distance_to(finish)), (start + finish) * 0.5, Color(lane["color"]))
		(get_child(-1) as Node3D).look_at(finish)


func _piece(piece: String, at: Vector3, degrees: float, room: String, parent: Node = self) -> Node3D:
	var node := super._piece(piece, at, degrees, room, parent)
	# Diely MegaKitu majú pôdorys 4 × 4 m. Výšku podlaží nemeníme.
	var width := cell_size / 4.0
	node.scale *= Vector3(width, 1.0, width)
	return node


func _add_prop(prop: Dictionary) -> void:
	super._add_prop(prop)
	if not prop.get("solid", false):
		return
	var node := get_child(-1)
	var footprint := Rect2()
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var bounds := mesh.global_transform * mesh.get_aabb()
		if bounds.position.y >= 2.45 or bounds.end.y <= 0.04:
			continue
		var rect := Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
		footprint = footprint.merge(rect) if footprint.has_area() else rect
	if footprint.has_area():
		_obstacles.append(footprint)


func is_open(point: Vector3, radius := 0.0) -> bool:
	if not super.is_open(point, radius + WALL_MARGIN):
		return false
	for obstacle in _obstacles:
		if obstacle.grow(radius).has_point(Vector2(point.x, point.z)):
			return false
	return true


func clear_segment(start: Vector3, finish: Vector3, radius: float) -> bool:
	var steps := maxi(ceili(start.distance_to(finish) / (ROUTE_STEP * 0.35)), 1)
	for i in steps + 1:
		if not is_open(start.lerp(finish, float(i) / steps), radius):
			return false
	return true


func route_to(start: Vector3, finish: Vector3, radius: float) -> PackedVector3Array:
	if clear_segment(start, finish, radius):
		return PackedVector3Array([finish])
	if not is_open(start, radius) or not is_open(finish, radius):
		return PackedVector3Array()
	var grid := _grid(radius)
	var from := _route_id(start, grid, radius)
	var to := _route_id(finish, grid, radius)
	if from.x < 0 or to.x < 0:
		return PackedVector3Array()
	var path := grid.get_id_path(from, to)
	if path.is_empty():
		return PackedVector3Array()
	var points := PackedVector3Array()
	var last := start
	var previous := start
	for id in path:
		var point := _grid_point(id)
		if not clear_segment(last, point, radius):
			points.append(previous)
			last = previous
		previous = point
	if not clear_segment(last, finish, radius):
		points.append(previous)
	points.append(finish)
	return points


func _grid(radius: float) -> AStarGrid2D:
	if _grids.has(radius):
		return _grids[radius]
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, ceili(_map[0].length() * cell_size / ROUTE_STEP), ceili(_map.size() * cell_size / ROUTE_STEP))
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for z in grid.region.size.y:
		for x in grid.region.size.x:
			var id := Vector2i(x, z)
			grid.set_point_solid(id, not is_open(_grid_point(id), radius))
	_grids[radius] = grid
	return grid


func _route_id(at: Vector3, grid: AStarGrid2D, radius: float) -> Vector2i:
	var center := Vector2i(floori(at.x / ROUTE_STEP), floori(at.z / ROUTE_STEP))
	var best := Vector2i(-1, -1)
	var distance := INF
	for z in range(-2, 3):
		for x in range(-2, 3):
			var id := center + Vector2i(x, z)
			if not grid.is_in_boundsv(id) or grid.is_point_solid(id):
				continue
			var point := _grid_point(id)
			var length := at.distance_squared_to(point)
			if length < distance and clear_segment(at, point, radius):
				best = id
				distance = length
	return best


func _grid_point(id: Vector2i) -> Vector3:
	return Vector3(id.x + 0.5, 0.0, id.y + 0.5) * ROUTE_STEP


func _add_sign(spec: Dictionary) -> void:
	var panel := Node3D.new()
	panel.position = to_world(spec["at"], float(spec.get("y", 3.65)))
	panel.rotation_degrees.y = float(spec.get("rot", 0.0))
	add_child(panel)

	var title := Label3D.new()
	title.text = spec["text"]
	title.font = SIGN_FONT
	title.font_size = 82
	title.pixel_size = 0.008
	title.outline_size = 0
	title.modulate = Color(spec["color"])
	title.position.z = 0.035
	title.shaded = false
	panel.add_child(title)

	var width := title.font.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.font_size).x * title.pixel_size + 0.62
	_box(panel, Vector3(width, 0.91, 0.05), Vector3.ZERO, Color("#101924"))
	_box(panel, Vector3(width, 0.065, 0.052), Vector3(0, -0.42, 0.002), title.modulate)


## Krátke svietidlo zviditeľní odbočku a jemne nasvieti rekvizity.
func _add_fixture(spec: Array) -> void:
	var cell := [spec[0], spec[1]]
	var at := to_world(cell, spec[2])
	var color := Color(spec[3])
	if at.y > 0.3:
		var stem := ceiling_height(cell) - at.y
		_box(self, Vector3(0.07, stem, 0.07), at + Vector3.UP * stem * 0.5, Color("#455361"))
		_box(self, Vector3(0.32, 0.15, 1.16), at + Vector3.UP * 0.07, Color("#202c39"))
	_box(self, Vector3(0.18, 0.07, 0.94), at, color)
	var light := OmniLight3D.new()
	light.position = at + Vector3.DOWN * 0.28
	light.light_color = color
	light.light_energy = 1.35
	light.omni_range = 5.2
	add_child(light)


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var panel := MeshInstance3D.new()
	var geometry := BoxMesh.new()
	geometry.size = size
	panel.mesh = geometry
	panel.position = at
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	panel.material_override = material
	parent.add_child(panel)
