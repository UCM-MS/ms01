class_name HullBreach
extends Node3D
## Diera v trupe lode po meteorite: roztrhnuté plechy ohnuté von, čierny otvor, z ktorého uniká
## vzduch, a cez otvor rad pretrhnutých káblov. Každá správna odpoveď spojí jeden kábel
## (fix_next): oba konce sa zdvihnú a spoja, spoj sa rozsvieti a kontrolka na okraji zozelenie.
## Po poslednom kábli vzduch prestane unikať. Model leží na trupe, predok mieri na +Z.

const CABLES := 4
const RADIUS := 0.9
const PETALS := 11
## Ako hlboko visia pretrhnuté konce káblov do diery (stupne).
const DROOP := 10.0
## Medzera medzi pretrhnutými koncami (na každej strane), zhora ju vidno ako na náčrte.
const GAP := 0.12
const COLORS := [Color(0.13, 0.7, 0.3), Color(0.55, 0.0, 0.1), Color(0.25, 0.3, 0.8), Color(0.2, 0.2, 0.22), Color(0.85, 0.7, 0.1)]  # zelený, červený, modrý, čierny (svetlejší, nech ho vidno v diere), žltý

## Počet káblov (= príkladov, "hits" opravy); nastaví sa pred pridaním do scény.
var cables := CABLES
## false = uzol štítu alebo strana reaktora: káble vedú cez kovovú skriňu, nie cez dieru v trupe.
var hole := true

## Pravé a ľavé konce každého kábla (otáčajú sa pri spojení), svetielko spoja a kontrolka.
var _ends: Array = []
var _joints: Array[MeshInstance3D] = []
var _leds: Array[MeshInstance3D] = []
var _fixed := 0
var _air := CPUParticles3D.new()

var _metal := _mat(Color(0.36, 0.38, 0.42))
var _scorch := _mat(Color(0.07, 0.06, 0.06))
var _void := _glow(Color(0.0, 0.0, 0.0))
var _red := _glow(Color(1.0, 0.12, 0.08))
var _green := _glow(Color(0.25, 1.0, 0.45))


func _ready() -> void:
	if hole:
		_build_hole()
		_build_air()
	else:
		_build_box()
	for i in cables:
		_build_cable(i)


## Spojí ďalší kábel (volá Enemy po každej správnej odpovedi).
func fix_next() -> void:
	if _fixed >= cables:
		return
	var i := _fixed
	_fixed += 1
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for end: Node3D in _ends[i]:
		tween.parallel().tween_property(end, "rotation_degrees:z", 0.0, 0.45)
	tween.tween_callback(func() -> void: _joints[i].visible = true)
	_leds[i].material_override = _green
	_air.amount = maxi(4, int(_air.amount * 0.6))
	if _fixed == cables:
		_air.emitting = false  # všetky káble spojené: diera je pod kontrolou


func parts_left() -> int:
	return cables - _fixed


func _build_hole() -> void:
	var hole := _disc(RADIUS * 0.92, 0.01, _void)  # čierny otvor do lode
	hole.position.y = 0.005
	var rim := _disc(RADIUS * 1.25, 0.008, _scorch)  # popálený okraj na trupe
	rim.position.y = 0.001
	# Roztrhnuté plechy okolo otvoru, ohnuté von a nahor nárazom
	for i in PETALS:
		var angle := TAU * i / PETALS + sin(i * 2.7) * 0.15
		var pivot := Node3D.new()
		pivot.position = Vector3(cos(angle), 0.0, sin(angle)) * RADIUS
		pivot.rotation.y = -angle
		add_child(pivot)
		var length := 0.25 + absf(sin(i * 1.9)) * 0.2
		var petal := _box(Vector3(length, 0.03, 0.42), Vector3(length / 2.0, 0, 0), _scorch if i % 3 == 0 else _metal, pivot)
		pivot.rotation.z = deg_to_rad(25.0 + absf(cos(i * 1.3)) * 35.0)  # ohnutý nahor
		petal.rotation.x = sin(i * 3.1) * 0.25


func _build_cable(i: int) -> void:
	var z := -RADIUS * 0.6 + RADIUS * 1.2 * i / maxf(cables - 1, 1)
	var half := sqrt(RADIUS * RADIUS - z * z) * 0.95  # od okraja do stredu otvoru
	var color: Color = COLORS[i % COLORS.size()]
	var pair: Array[Node3D] = []
	for side: int in [-1, 1]:
		var end := Node3D.new()
		end.position = Vector3(side * half, 0.04, z)
		end.rotation_degrees.z = DROOP * side * (0.8 + 0.2 * (i % 2))  # pretrhnutý koniec visí do diery
		add_child(end)
		var length := half - 0.04 - GAP
		var wire := _cylinder(0.07, length, _mat(color), end)
		wire.rotation_degrees.z = 90.0
		wire.position.x = -side * length / 2.0
		var tip := _cylinder(0.075, 0.05, _red, end)  # iskriaci koniec
		tip.rotation_degrees.z = 90.0
		tip.position.x = -side * length
		pair.append(end)
	_ends.append(pair)
	var joint := _cylinder(0.08, GAP * 2.0 + 0.1, _glow(color.lightened(0.5)))  # rozsvietený spoj v strede
	joint.rotation_degrees.z = 90.0
	joint.position = Vector3(0, 0.04, z)
	joint.visible = false
	_joints.append(joint)
	_leds.append(_box(Vector3(0.07, 0.05, 0.07), Vector3(half + 0.32, 0.06, z), _red))


## Otvorená skriňa uzla: tmavé dno, kovové bočnice a dve svorkovnice, z ktorých vedú pretrhnuté káble.
func _build_box() -> void:
	_box(Vector3(RADIUS * 2.3, 0.04, RADIUS * 1.9), Vector3(0, 0.0, 0), _void)
	for side: int in [-1, 1]:
		_box(Vector3(RADIUS * 2.5, 0.3, 0.08), Vector3(0, 0.12, side * RADIUS * 0.98), _metal)
		_box(Vector3(0.2, 0.22, RADIUS * 1.6), Vector3(side * RADIUS * 1.08, 0.1, 0), _scorch)


## Vzduch uniká z otvoru von do vesmíru (biele obláčiky), kým nie sú spojené všetky káble.
func _build_air() -> void:
	_air.amount = 16
	_air.lifetime = 0.6  # obláčiky nevyletia až ku kamere nad dierou
	_air.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_air.emission_sphere_radius = RADIUS * 0.6
	_air.direction = Vector3.UP
	_air.spread = 25.0
	_air.gravity = Vector3.ZERO
	_air.initial_velocity_min = 1.5
	_air.initial_velocity_max = 3.0
	_air.scale_amount_min = 0.6
	_air.scale_amount_max = 1.4
	var quad := QuadMesh.new()
	quad.size = Vector2(0.1, 0.1)
	var puff := StandardMaterial3D.new()
	puff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	puff.vertex_color_use_as_albedo = true
	quad.material = puff
	_air.mesh = quad
	var fade := Gradient.new()
	fade.set_color(0, Color(0.9, 0.95, 1.0, 0.45))
	fade.set_color(1, Color(0.9, 0.95, 1.0, 0.0))
	_air.color_ramp = fade
	add_child(_air)


func _box(size: Vector3, at: Vector3, material: Material, parent: Node3D = self) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	(mesh.mesh as BoxMesh).size = size
	mesh.material_override = material
	mesh.position = at
	parent.add_child(mesh)
	return mesh


func _disc(radius: float, height: float, material: Material) -> MeshInstance3D:
	var mesh := _cylinder(radius, height, material)
	(mesh.mesh as CylinderMesh).radial_segments = 14
	return mesh


func _cylinder(radius: float, length: float, material: Material, parent: Node3D = self) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = length
	shape.radial_segments = 8
	mesh.mesh = shape
	mesh.material_override = material
	parent.add_child(mesh)
	return mesh


func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	return mat


func _glow(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat
