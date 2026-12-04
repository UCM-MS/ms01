class_name LevelBuilder
extends Node3D
## Postaví 3D level z textovej mapy (štýl Doom 64): každý znak je bunka mriežky,
## textúry sú dlaždice z atlasu 4x4 a farba svetla miestnosti ide do farieb vrcholov.
## Svetlá na stenách žiaria vďaka samostatnej mape žiarenia.

const ALBEDO: Texture2D = preload("res://assets/textures/station_albedo.png")
const EMISSION: Texture2D = preload("res://assets/textures/station_emission.png")
const ATLAS := 4
const UV_INSET := 0.6 / 256.0
const PROPS_DIR := "res://assets/models/psx_industrial/"
const GLASS: Texture2D = preload("res://assets/textures/window_glass.png")
const BACKDROP: Shader = preload("res://assets/shaders/backdrop.gdshader")

const FLOOR := 0
const GRATE := 1
const HAZARD := 2
const CEILING := 3
const CEILING_LIGHT := 4
const PANEL := 5
const RED_STRIP := 6
const CYAN_STRIP := 7
const VENT := 8
const SERVER := 9
const PIPES := 10
const DOOR := 11
const SCREEN := 12
const BINARY := 13
const BEAM := 14
const WARNING := 15

## Znak steny v mape -> dlaždice od podlahy nahor. "O" je veľké okno (žiadna stena).
const WALLS := {
	"#": [PANEL, BEAM],
	"R": [RED_STRIP, BEAM],
	"C": [CYAN_STRIP, BEAM],
	"V": [VENT, BEAM],
	"S": [SERVER, SERVER],
	"P": [PIPES, PIPES],
	"D": [DOOR, BEAM],
	"M": [SCREEN, BEAM],
	"B": [BINARY, BEAM],
	"W": [WARNING, BEAM],
}

var cell_size := 2.0
var wall_tiles := 2
var _custom_window := false
var _map: PackedStringArray
var _rooms: Dictionary = {}
var _door: Array[Node3D] = []
var _albedo := ALBEDO
var _glass := SurfaceTool.new()
var _glass_count := 0
## Loď, po ktorej trupe R-7 chodí ("ship"): trojuholníky jej meshov na hľadanie výšky trupu pod bodom.
var _hull: Array = []
## Vesmír za loďou (videá za oknami, planéty a čierne diery "sky"): level ich môže kresliť v plnom rozlíšení.
var space_nodes: Array[Node3D] = []


func build(data: Dictionary) -> void:
	cell_size = data.get("cell_size", 2.0)
	wall_tiles = int(data.get("wall_tiles", 2))
	_custom_window = data.has("observation_window")
	_map = PackedStringArray(data["map"])
	if data.has("albedo"):
		_albedo = load(data["albedo"])  # iný atlas s rovnakým rozložením dlaždíc
	for id: String in data["rooms"]:
		var room: Dictionary = data["rooms"][id]
		# "wall_tiles" v miestnosti = vlastná výška stropu (napr. vysoká aréna strážcu).
		_rooms[id] = {"top": _color(room["top"]), "bottom": _color(room["bottom"]), "tiles": int(room.get("wall_tiles", wall_tiles)), "open": room.get("open", false)}
	if data.has("ship"):
		_add_ship(data["ship"])
	_build_geometry(data)
	for prop: Dictionary in data.get("props", []):
		_add_prop(prop)
	if data.has("elevator"):
		_add_door(data["elevator"])
	var backdrops: Variant = data.get("backdrop", [])
	for backdrop: Dictionary in (backdrops if backdrops is Array else [backdrops]):
		_add_backdrop(backdrop)


## Obrovské video ("video") alebo obrázok ("image") vonku: plocha otočená k lodi (+Z, "rot" ju otočí), video hrá v slučke.
func _add_backdrop(config: Dictionary) -> void:
	var material := ShaderMaterial.new()
	material.shader = BACKDROP
	if config.has("image"):
		material.set_shader_parameter("video", load(config["image"]))
	else:
		var player := VideoStreamPlayer.new()
		player.stream = load(config["video"])
		player.loop = true
		player.autoplay = true
		player.visible = false  # obraz ide len do textúry plochy, nie na obrazovku
		add_child(player)
		material.set_shader_parameter("video", player.get_video_texture())
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.mesh.size = Vector2(config["size"][0], config["size"][1])
	quad.material_override = material
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.position = to_world(config["at"], config.get("y", 0.0))
	quad.rotation_degrees.y = config.get("rot", 0.0)
	add_child(quad)
	space_nodes.append(quad)


## Steny, podlahy a stropy z dlaždíc atlasu; KitBuilder ich nahrádza modulárnymi dielmi.
func _build_geometry(_data: Dictionary) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in _map.size():
		for x in _map[y].length():
			if _is_floor(x, y):
				_add_cell(tool, x, y)
	var mesh := MeshInstance3D.new()
	mesh.mesh = tool.commit()
	mesh.material_override = _material()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	if _glass_count > 0:
		_add_glass()


## Posuvné dvere výťahu: dve krídla na hrane bunky "door", ktoré sa rozídu do stien.
## shortcut: dvere vedú len v smere osi X (vodorovne na mape); zvislé by potrebovali otočenie.
func _add_door(lift: Dictionary) -> void:
	var cell: Array = lift["door"]
	var leaf_width := float(lift.get("width", 2)) * cell_size / 2.0
	# Kúsok za hranou bunky, aby sa otvorené krídla schovali za stenu bez blikania.
	var origin := to_world(cell) + Vector3(0, 0, 0.05)
	var light := light_at(origin - Vector3(0, 0, 1.0))
	for side in 2:
		var leaf := Node3D.new()
		add_child(leaf)
		leaf.position = origin + Vector3(leaf_width * (side + 0.5), 0, 0)
		leaf.set_meta("closed_x", leaf.position.x)
		leaf.set_meta("open_x", leaf.position.x + leaf_width * (side * 2 - 1))
		for level in wall_tiles:
			var mesh := QuadMesh.new()
			mesh.size = Vector2(leaf_width, cell_size)
			var quad := MeshInstance3D.new()
			quad.mesh = mesh
			quad.material_override = _tile_material(DOOR if level == 0 else BEAM, light.lerp(Color.WHITE, 0.2 * level))
			quad.position.y = (level + 0.5) * cell_size
			leaf.add_child(quad)
		_door.append(leaf)


## Priesvitné sklo okien (znak "O"), rám zafarbený svetlom miestnosti cez farbu vrcholov.
func _add_glass() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = GLASS
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var mesh := MeshInstance3D.new()
	mesh.mesh = _glass.commit()
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


## Otvorí alebo zatvorí dvere výťahu; počkaj na `.finished` vráteného tweenu.
func set_door_open(open: bool, time := 0.9) -> Tween:
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	for leaf in _door:
		tween.tween_property(leaf, "position:x", leaf.get_meta("open_x" if open else "closed_x"), time)
	return tween


func _tile_material(tile: int, color: Color) -> StandardMaterial3D:
	var mat := _material()
	mat.vertex_color_use_as_albedo = false
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_scale = Vector3(1.0, 1.0, 1.0) / ATLAS
	mat.uv1_offset = Vector3(tile % ATLAS, tile / ATLAS, 0) / ATLAS
	return mat


## Rekvizita z PSX Industrial Props (pivot dole v strede, 1 jednotka = 1 m),
## zafarbená svetlom miestnosti, aby nesvietila bielo v tmavej miestnosti.
func _add_prop(prop: Dictionary) -> void:
	var model: String = prop["model"]  # meno z PSX Industrial Props alebo celá cesta res://
	var node: Node3D = load(model if model.begins_with("res://") else PROPS_DIR + model + ".glb").instantiate()
	node.position = to_world(prop["at"], prop.get("y", 0.0))  # "y" = výška, napr. monitor na stole
	node.rotation_degrees.y = prop.get("rot", 0.0)
	node.rotation_degrees.x = prop.get("tilt", 0.0)  # napr. disk čiernej diery natočený k hráčovi
	node.scale = Vector3.ONE * float(prop.get("scale", 1.0))
	add_child(node)  # až po pozícii: kryokomora si podľa nej vyberie kolonistu
	if prop.has("light"):  # žiariace jadro (reaktor): farebné svetlo v strede modelu
		var glow := OmniLight3D.new()
		glow.light_color = Color(prop["light"][0], prop["light"][1], prop["light"][2])
		glow.light_energy = 3.0
		glow.omni_range = cell_size * 4.0
		node.add_child(glow)
		glow.scale = Vector3.ONE / node.scale
	if prop.get("sky", false):  # planéta alebo čierna diera ďaleko vo vesmíre: bez svetla miestnosti, s vlastnou animáciou
		space_nodes.append(node)
		for player: AnimationPlayer in (node.find_children("*", "AnimationPlayer", true, false) if prop.get("anim", true) else []):
			var clip := player.get_animation_list()[0]
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			player.play(clip)
		return
	if prop.has("texture"):  # FBX bez materiálu (loď): farba a svetielka zvonka
		var skin := StandardMaterial3D.new()
		skin.albedo_texture = load(prop["texture"])
		if prop.has("emission"):
			skin.emission_enabled = true
			skin.emission_texture = load(prop["emission"])
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = skin
		return
	var light := light_at(node.position).lerp(Color.WHITE, 0.3)
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			var base := mesh.get_active_material(i)
			if base is StandardMaterial3D:
				var mat := base.duplicate() as StandardMaterial3D
				mat.albedo_color *= light
				mat.metallic = 0.0  # bez odrazov by kovové diely MegaKitu boli čierne
				mat.metallic_texture = null
				mesh.set_surface_override_material(i, mat)


func to_world(cell: Array, height := 0.0) -> Vector3:
	var point := Vector3(float(cell[0]) * cell_size, height, float(cell[1]) * cell_size)
	if not _hull.is_empty():
		point.y += hull_height(point)  # na lodi je "height" výška nad trupom
	return point


## Model lode ("model", "at" = bunka, "y", "rot", "scale"); mapa levelu leží nad jeho palubou.
func _add_ship(config: Dictionary) -> void:
	var ship: Node3D = load(config["model"]).instantiate()
	ship.position = Vector3(float(config["at"][0]) * cell_size, float(config.get("y", 0.0)), float(config["at"][1]) * cell_size)
	ship.rotation_degrees.y = config.get("rot", 0.0)
	ship.scale = Vector3.ONE * float(config.get("scale", 1.0))
	add_child(ship)
	for mesh: MeshInstance3D in ship.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hull.append([mesh.global_transform, mesh.mesh.generate_triangle_mesh(), mesh.global_transform * mesh.get_aabb()])


func has_hull() -> bool:
	return not _hull.is_empty()


## Výška najvyššieho miesta trupu pod bodom (0, ak tam loď nie je).
func hull_height(point: Vector3) -> float:
	var best := -INF
	for part: Array in _hull:
		var box: AABB = part[2]
		if point.x < box.position.x or point.x > box.end.x or point.z < box.position.z or point.z > box.end.z:
			continue
		var inverse := (part[0] as Transform3D).affine_inverse()
		var hit: Dictionary = (part[1] as TriangleMesh).intersect_ray(inverse * Vector3(point.x, box.end.y + 1.0, point.z), inverse.basis * Vector3.DOWN)
		if not hit.is_empty():
			best = maxf(best, ((part[0] as Transform3D) * (hit["position"] as Vector3)).y)
	return best if best > -INF else 0.0


## Farba svetla miestnosti v danom bode (zafarbí svetlo nepriateľov).
func light_at(point: Vector3) -> Color:
	var x := floori(point.x / cell_size)
	var y := floori(point.z / cell_size)
	if not _is_floor(x, y):
		return Color.WHITE
	var room: Dictionary = _rooms[_char(x, y)]
	return (room["top"] as Color).lerp(room["bottom"], 0.5)


## Je bod na podlahe (aj s okrajom `radius` na všetky strany)? Na voľný pohyb v základni.
func is_open(point: Vector3, radius := 0.0) -> bool:
	for offset: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		if not _is_floor(floori((point.x + offset.x * radius) / cell_size), floori((point.z + offset.y * radius) / cell_size)):
			return false
	return true


func _material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _albedo
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission_texture = EMISSION
	mat.emission_energy_multiplier = 1.6
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.roughness = 0.85
	mat.metallic_specular = 0.2
	return mat


func _add_cell(tool: SurfaceTool, x: int, y: int) -> void:
	var room: Dictionary = _rooms[_char(x, y)]
	var top: Color = room["top"]
	var bottom: Color = room["bottom"]
	var tiles: int = room["tiles"]
	var height := tiles * cell_size
	var x0 := x * cell_size
	var x1 := x0 + cell_size
	var z0 := y * cell_size
	var z1 := z0 + cell_size

	var floor_tile := FLOOR
	if _hash(x, y) % 4 == 0:
		floor_tile = GRATE
	if _next_to_door(x, y):
		floor_tile = HAZARD
	_quad(tool, floor_tile, [Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1)],
		[bottom, bottom, bottom, bottom], Vector3.UP)
	var ceiling_tile := CEILING_LIGHT if x % 3 == 1 and y % 2 == 0 else CEILING
	var ceiling := top.darkened(0.25)
	_quad(tool, ceiling_tile, [Vector3(x0, height, z1), Vector3(x1, height, z1), Vector3(x1, height, z0), Vector3(x0, height, z0)],
		[ceiling, ceiling, ceiling, ceiling], Vector3.DOWN)

	# Stena aj tam, kde susedná miestnosť má nižší strop (schod v strope nad vchodom).
	if _tiles(x, y - 1) < tiles:
		_wall(tool, x, y - 1, Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3.BACK, top, bottom, tiles)
	if _tiles(x, y + 1) < tiles:
		_wall(tool, x, y + 1, Vector3(x1, 0, z1), Vector3(x0, 0, z1), Vector3.FORWARD, top, bottom, tiles)
	if _tiles(x - 1, y) < tiles:
		_wall(tool, x - 1, y, Vector3(x0, 0, z1), Vector3(x0, 0, z0), Vector3.RIGHT, top, bottom, tiles)
	if _tiles(x + 1, y) < tiles:
		_wall(tool, x + 1, y, Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3.LEFT, top, bottom, tiles)


## `left` a `right` sú spodné rohy steny z pohľadu hráča v miestnosti.
## `tiles` = výška miestnosti v dlaždiciach; pri susednej podlahe sa stena kreslí až nad jej strop.
func _wall(tool: SurfaceTool, wx: int, wy: int, left: Vector3, right: Vector3, normal: Vector3, top: Color, bottom: Color, tiles_high: int) -> void:
	var from := _tiles(wx, wy)
	var symbol := "#" if from > 0 else _char(wx, wy)
	var height := tiles_high * cell_size
	if symbol == "O":
		if _custom_window:
			return  # panoramatický rám a sklo pridá základňa, hranica mapy ostane pevná
		# Okno: namiesto steny tabule skla v ráme, cez ne vidno oblohu (vesmír) z Environment scény.
		var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for level in tiles_high:
			var up0 := Vector3.UP * level * cell_size
			var up1 := up0 + Vector3.UP * cell_size
			var corners := [left + up1, right + up1, right + up0, left + up0]
			for i: int in [0, 1, 2, 0, 2, 3]:
				_glass.set_color(top.lerp(Color.WHITE, 0.5))
				_glass.set_uv(uvs[i])
				_glass.set_normal(normal)
				_glass.add_vertex(corners[i])
			_glass_count += 1
		return
	var tiles: Array = WALLS.get(symbol, WALLS["#"])
	for level in range(from, tiles_high):
		var tile: int = tiles[mini(level, tiles.size() - 1)]
		if level >= tiles.size():
			tile = BEAM if level % 2 else PANEL  # vysoká stena: striedanie, nie len samé nosníky
		if symbol == "#" and level == 0 and _hash(wx, wy) % 3 == 0:
			tile = VENT
		var y0 := level * cell_size
		var y1 := y0 + cell_size
		# Dole tmavšie, hore svetlejšie: typický farebný prechod Doom 64
		var c0 := bottom.lerp(top, y0 / height).darkened(0.35 if level == 0 else 0.0)
		var c1 := bottom.lerp(top, y1 / height)
		_quad(tool, tile, [left + Vector3.UP * y1, right + Vector3.UP * y1, right + Vector3.UP * y0, left + Vector3.UP * y0],
			[c1, c1, c0, c0], normal)


## Rohy zadávame v smere hodinových ručičiek pri pohľade zo strany normály.
func _quad(tool: SurfaceTool, tile: int, corners: Array, colors: Array, normal: Vector3) -> void:
	var origin := Vector2(tile % ATLAS, tile / ATLAS) / float(ATLAS)
	var span := 1.0 / ATLAS
	var uvs := [
		origin + Vector2(UV_INSET, UV_INSET),
		origin + Vector2(span - UV_INSET, UV_INSET),
		origin + Vector2(span - UV_INSET, span - UV_INSET),
		origin + Vector2(UV_INSET, span - UV_INSET),
	]
	for i: int in [0, 1, 2, 0, 2, 3]:
		tool.set_color(colors[i])
		tool.set_uv(uvs[i])
		tool.set_normal(normal)
		tool.add_vertex(corners[i])


func _next_to_door(x: int, y: int) -> bool:
	for offset: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if _char(x + offset.x, y + offset.y) == "D":
			return true
	return false


func _char(x: int, y: int) -> String:
	if y < 0 or y >= _map.size() or x < 0 or x >= _map[y].length():
		return "#"
	return _map[y][x]


## Výška stropu bunky v dlaždiciach; 0 = stena.
## Výška stropu nad bunkou v metroch (siréna visí zo stropu svojej miestnosti).
func ceiling_height(cell: Array) -> float:
	return _tiles(floori(cell[0]), floori(cell[1])) * _tile_height()


## Bod tesne pri najbližšej stene (do 3 buniek) v osi x alebo z, napr. siréna na stene; bez steny bunka ostane.
func wall_point(cell: Array) -> Array:
	var at := Vector2(float(cell[0]), float(cell[1]))
	var best := at
	var best_distance := INF
	for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var c := Vector2i(floori(at.x), floori(at.y))
		for step in 3:
			if not _is_floor(c.x + dir.x, c.y + dir.y):
				var edge := at
				var inset := 0.2 / cell_size  # guľa sirény sa dotkne steny
				if dir.x != 0:
					edge.x = c.x + (1.0 - inset if dir.x > 0 else inset)
				else:
					edge.y = c.y + (1.0 - inset if dir.y > 0 else inset)
				if edge.distance_to(at) < best_distance:
					best_distance = edge.distance_to(at)
					best = edge
				break
			c += dir
	return [best.x, best.y]


## Výška jedného poschodia steny: v dlaždicovom leveli bunka, KitBuilder má vlastnú.
func _tile_height() -> float:
	return cell_size


func _tiles(x: int, y: int) -> int:
	return _rooms[_char(x, y)]["tiles"] if _is_floor(x, y) else 0


func _is_floor(x: int, y: int) -> bool:
	return _rooms.has(_char(x, y))


func _hash(x: int, y: int) -> int:
	return absi(x * 73 + y * 151) % 97


func _color(rgb: Array) -> Color:
	return Color(rgb[0], rgb[1], rgb[2])
