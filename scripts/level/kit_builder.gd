class_name KitBuilder
extends LevelBuilder
## Vzhľad sekcie 2: miestnosti z dielov Quaternius Modular SciFi MegaKit na mriežke 4 m
## namiesto dlaždíc atlasu. Každá bunka mapy dostane podlahu a strop, každá hrana k stene
## stenu (spodný pás 0–3 m, horný pás 3–5 m) a rohy stĺpy. Diely sú zafarbené svetlom miestnosti.
## "kit" v dátach levelu vyberá diely; miestnosť ich môže prepísať vlastným "kit".
## shortcut: každý diel je samostatná inštancia; pri väčších mapách zlúčiť do MultiMesh.

const DIR := "res://assets/models/megakit/"
## Výška jedného poschodia steny (diel steny + horný pás); "wall_tiles" miestnosti = počet poschodí.
const LEVEL_HEIGHT := 5.0
## Hrany bunky: posun k susedovi, otočenie dielu steny (stena dielu je na -X), rohy pre sklo a normála.
const EDGES := [
	[Vector2i(-1, 0), 0.0, Vector2(0, 1), Vector2(0, 0), Vector3.RIGHT],
	[Vector2i(0, -1), -90.0, Vector2(0, 0), Vector2(1, 0), Vector3.BACK],
	[Vector2i(1, 0), 180.0, Vector2(1, 0), Vector2(1, 1), Vector3.LEFT],
	[Vector2i(0, 1), 90.0, Vector2(1, 1), Vector2(0, 1), Vector3.FORWARD],
]

var _room_kit: Dictionary = {}
var _scenes: Dictionary = {}
var _tinted: Dictionary = {}


func _build_geometry(data: Dictionary) -> void:
	for id: String in data["rooms"]:
		_room_kit[id] = (data["kit"] as Dictionary).merged(data["rooms"][id].get("kit", {}), true)
	_glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in _map.size():
		for x in _map[y].length():
			if _is_floor(x, y):
				_kit_cell(x, y)
	if _glass_count > 0:
		_add_glass()


func _kit_cell(x: int, y: int) -> void:
	var id := _char(x, y)
	var kit: Dictionary = _room_kit[id]
	var levels: int = _rooms[id]["tiles"]
	var height := levels * LEVEL_HEIGHT
	var center := Vector3((x + 0.5) * cell_size, 0, (y + 0.5) * cell_size)
	if str(_rooms[id]["open"]) == "ship":
		return  # paluba lode: podlahu tvorí trup modelu lode
	_piece(_pick(kit["floor"], x, y), center, 0.0, id)
	if _rooms[id]["open"]:  # trup lode zvonka: len podlaha a nízky okraj, bez stropu a stien
		for edge: Array in EDGES:
			if not _is_floor(x + edge[0].x, y + edge[0].y):
				_piece("BottomMetal_Straight", center, edge[1], id)
		return
	var ceiling := _piece(_pick(kit.get("ceiling", kit["floor"]), x + 3, y + 5), center + Vector3.UP * height, 0.0, id + "^")
	ceiling.rotation.x = PI
	var walls: Array[bool] = []
	for edge: Array in EDGES:
		var next: Vector2i = Vector2i(x, y) + edge[0]
		var from := _tiles(next.x, next.y)  # nižší sused: stena len nad jeho stropom
		walls.append(from == 0 and not _char(next.x, next.y) in ["O", "X"])
		if from >= levels or _char(next.x, next.y) == "X":
			continue  # "X" = diera v trupe po meteorite: žiadna stena ani sklo
		if _char(next.x, next.y) == "O":
			_kit_glass(x, y, edge, height)
			continue
		for level in range(from, levels):
			var base := center + Vector3.UP * level * LEVEL_HEIGHT
			var wall: String = _pick(kit["wall"], x * 5 + next.x, y * 3 + next.y) if level == 0 else kit.get("upper", "WallBand_Straight")
			_piece(wall, base, edge[1], id)
			_piece(kit["top"], base, edge[1], id)
			if level == 0:
				_piece("BottomMetal_Straight", base, edge[1], id)
	# Stĺpy: vnútorné rohy (dve steny) a hroty stien (stena len uhlopriečne).
	for i in 4:
		var a := i
		var b := (i + 1) % 4
		var corner: Vector2 = EDGES[a][3]  # pravý roh hrany a = roh s hranou b
		var diagonal: Vector2i = EDGES[a][0] + EDGES[b][0]
		var tip := not walls[a] and not walls[b] and _tiles(x + diagonal.x, y + diagonal.y) == 0 \
			and _is_floor(x + EDGES[a][0].x, y + EDGES[a][0].y) and _is_floor(x + EDGES[b][0].x, y + EDGES[b][0].y)
		if (walls[a] and walls[b]) or tip:
			for level in levels:
				var at := Vector3((x + corner.x) * cell_size, level * LEVEL_HEIGHT, (y + corner.y) * cell_size)
				_piece(kit.get("column", "Column_Simple"), at, 0.0, id)
	if x % 3 == 1 and y % 3 == 1:
		var lamp := OmniLight3D.new()
		lamp.light_color = _rooms[id]["top"]
		lamp.light_energy = 2.4
		lamp.omni_range = cell_size * 3.6
		lamp.position = center + Vector3.UP * (height - 0.8)
		add_child(lamp)


## Okno ("O"): tabule skla cez celú výšku miestnosti, medzi nimi stĺpy ako rám.
func _kit_glass(x: int, y: int, edge: Array, height: float) -> void:
	var left := Vector3((x + edge[2].x) * cell_size, 0, (y + edge[2].y) * cell_size)
	var right := Vector3((x + edge[3].x) * cell_size, 0, (y + edge[3].y) * cell_size)
	var rows := int(height / 2.5)
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var color := (_rooms[_char(x, y)]["top"] as Color).lerp(Color.WHITE, 0.5)
	for row in rows:
		var up0 := Vector3.UP * row * height / rows
		var up1 := Vector3.UP * (row + 1) * height / rows
		var corners := [left + up1, right + up1, right + up0, left + up0]
		for i: int in [0, 1, 2, 0, 2, 3]:
			_glass.set_color(color)
			_glass.set_uv(uvs[i])
			_glass.set_normal(edge[4])
			_glass.add_vertex(corners[i])
		_glass_count += 1
	for level in int(height / LEVEL_HEIGHT):
		_piece("Column_Simple", left + Vector3.UP * level * LEVEL_HEIGHT, 0.0, _char(x, y))


## Dvere výťahu z dielu Door_DarkMetal (3 m vysoké) a nad nimi horný pás steny.
func _add_door(lift: Dictionary) -> void:
	var cell: Array = lift["door"]
	var width := int(lift.get("width", 2))
	var leaf_width := float(width) * cell_size / 2.0
	var origin := to_world(cell) + Vector3(0, 0, 0.05)
	for side in 2:
		var leaf := Node3D.new()
		add_child(leaf)
		leaf.position = origin + Vector3(leaf_width * (side + 0.5), 0, 0)
		leaf.set_meta("closed_x", leaf.position.x)
		leaf.set_meta("open_x", leaf.position.x + leaf_width * (side * 2 - 1))
		var door := _piece("Door_DarkMetal", Vector3(leaf_width / 2.0, 0, 0), 0.0, _char(int(cell[0]), int(cell[1]) - 1), leaf)
		door.scale = Vector3(leaf_width / 2.11, 3.0 / 4.05, 1.0)
		_door.append(leaf)
	for i in width:
		var x := int(cell[0]) + i
		var y := int(cell[1]) - 1
		var center := Vector3((x + 0.5) * cell_size, 0, (y + 0.5) * cell_size)
		_piece(_room_kit[_char(x, y)]["top"], center, 90.0, _char(x, y))  # z izby
		_piece(_room_kit[_char(x, y + 1)]["top"], center + Vector3(0, 0, cell_size), -90.0, _char(x, y + 1))  # z výťahu


func _pick(choice: Variant, x: int, y: int) -> String:
	if choice is String:
		return choice
	return choice[_hash(x, y) % (choice as Array).size()]


## Diel z MegaKitu, materiály zafarbené svetlom miestnosti `room` ("^" = tmavší strop).
func _piece(piece: String, at: Vector3, degrees: float, room: String, parent: Node = self) -> Node3D:
	if not _scenes.has(piece):
		_scenes[piece] = load(DIR + piece + ".gltf")
	var node: Node3D = _scenes[piece].instantiate()
	node.position = at
	node.rotation_degrees.y = degrees
	parent.add_child(node)
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.mesh.get_surface_count():
			var base := mesh.get_active_material(i)
			var key := "%d%s" % [base.get_instance_id(), room]
			if not _tinted.has(key) and base is StandardMaterial3D:
				var id := room.trim_suffix("^")
				var light: Color = (_rooms[id]["top"] as Color).lerp(_rooms[id]["bottom"], 0.3).lerp(Color.WHITE, 0.15)
				var mat := base.duplicate() as StandardMaterial3D
				mat.albedo_color *= light.darkened(0.35) if room.ends_with("^") else light
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				# Kovové diely bez odrazov oblohy kreslí renderer Compatibility čierne.
				mat.metallic = 0.0
				mat.metallic_texture = null
				mat.roughness = 1.0
				_tinted[key] = mat
			if _tinted.has(key):
				mesh.set_surface_override_material(i, _tinted[key])
	return node


func _tile_height() -> float:
	return LEVEL_HEIGHT
