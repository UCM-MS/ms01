class_name FuseBox
extends Node3D
## Poistková skriňa obvodu na trupe lode: otvorené ohnuté dvierka, popálený a premáčknutý plášť,
## vnútri rad dielov (poistka, kábel alebo gombík). Každá správna odpoveď opraví jeden diel
## (fix_next): poistka sa zasunie, kábel sa pripojí, gombík sa otočí a kontrolka zmení farbu.
## Model stojí na zemi, predok mieri na +Z (Enemy ho otočí k hráčovi).

enum Part { FUSE, CABLE, KNOB }

const SLOTS := 5
const WIDTH := 1.0
const HEIGHT := 1.2
const DEPTH := 0.32
## Výška stredu skrine nad zemou (pod ňou stĺpik).
const CENTER_Y := 1.5

var _parts: Array[Part] = []
## Uzol, ktorý sa pri oprave pohne (poistka, kábel, gombík), a kontrolka každého dielu.
var _movers: Array[Node3D] = []
var _leds: Array[MeshInstance3D] = []
var _fixed := 0

var _metal := _mat(Color(0.32, 0.34, 0.38))
var _scorch := _mat(Color(0.06, 0.05, 0.05))
var _rust := _mat(Color(0.35, 0.18, 0.08))
var _inside := _mat(Color(0.55, 0.57, 0.6))
var _red := _glow(Color(1.0, 0.12, 0.08))
var _green := _glow(Color(0.2, 1.0, 0.35))


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(global_position) if is_inside_tree() else 7
	for i in SLOTS:
		_parts.append((rng.randi() % 3) as Part)
	_build_housing()
	for i in SLOTS:
		_build_part(i)


## Opraví ďalší diel (volá Enemy po každej správnej odpovedi).
func fix_next() -> void:
	if _fixed >= SLOTS:
		return
	var i := _fixed
	_fixed += 1
	var mover := _movers[i]
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	match _parts[i]:
		Part.FUSE:  # poistka sa zasunie do držiaka
			tween.tween_property(mover, "position:z", -DEPTH * 0.25, 0.35)
			(mover.get_child(0) as MeshInstance3D).material_override = _glow(Color(1.0, 0.8, 0.3))
		Part.CABLE:  # visiaci kábel sa pripojí na svorku
			tween.tween_property(mover, "rotation_degrees:z", 0.0, 0.4)
		Part.KNOB:  # gombík sa otočí na zelenú značku
			tween.tween_property(mover, "rotation_degrees:z", 0.0, 0.4)
	_leds[i].material_override = _green


func parts_left() -> int:
	return SLOTS - _fixed


func _build_housing() -> void:
	var top := CENTER_Y + HEIGHT / 2.0
	var bottom := CENTER_Y - HEIGHT / 2.0
	_box(Vector3(0.12, bottom, 0.1), Vector3(0, bottom / 2.0, -DEPTH / 2.0), _metal)  # stĺpik
	_box(Vector3(WIDTH, HEIGHT, 0.04), Vector3(0, CENTER_Y, -DEPTH / 2.0), _metal)  # zadná stena
	_box(Vector3(WIDTH - 0.08, HEIGHT - 0.08, 0.01), Vector3(0, CENTER_Y, -DEPTH / 2.0 + 0.025), _inside)  # svetlý vnútorný panel
	_box(Vector3(WIDTH, 0.04, DEPTH), Vector3(0, top, 0), _metal)
	_box(Vector3(WIDTH, 0.04, DEPTH), Vector3(0, bottom, 0), _metal)
	_box(Vector3(0.04, HEIGHT, DEPTH), Vector3(-WIDTH / 2.0, CENTER_Y, 0), _metal)
	var dented := _box(Vector3(0.04, HEIGHT, DEPTH), Vector3(WIDTH / 2.0 + 0.02, CENTER_Y, 0.01), _metal)
	dented.rotation_degrees = Vector3(0, 9, -4)  # premáčknutá bočnica po náraze
	# Popáleniny a hrdza zvonka
	_box(Vector3(0.36, 0.3, 0.005), Vector3(0.22, top - 0.2, -DEPTH / 2.0 - 0.025), _scorch)
	_box(Vector3(0.005, 0.5, 0.22), Vector3(-WIDTH / 2.0 - 0.022, CENTER_Y - 0.15, 0.02), _scorch)
	_box(Vector3(WIDTH * 0.6, 0.005, 0.2), Vector3(-0.15, top + 0.022, 0.0), _rust)
	# Dvierka visia na ľavom pante, ohnuté a otvorené
	var hinge := Node3D.new()
	hinge.position = Vector3(-WIDTH / 2.0, CENTER_Y, DEPTH / 2.0)
	hinge.rotation_degrees = Vector3(6, -118, 3)
	add_child(hinge)
	var door := _box(Vector3(WIDTH, HEIGHT, 0.03), Vector3(WIDTH / 2.0, -0.04, 0), _metal, hinge)
	door.rotation_degrees.x = -5
	_box(Vector3(0.4, 0.45, 0.005), Vector3(WIDTH * 0.62, 0.15, 0.018), _scorch, hinge)
	_box(Vector3(0.25, 0.2, 0.005), Vector3(WIDTH * 0.3, -0.35, 0.018), _rust, hinge)


func _build_part(i: int) -> void:
	var x := -WIDTH / 2.0 + WIDTH * (i + 0.5) / SLOTS
	var back := -DEPTH / 2.0 + 0.04
	var led := _box(Vector3(0.06, 0.06, 0.04), Vector3(x, CENTER_Y + 0.42, back + 0.02), _red)
	_leds.append(led)
	var mover := Node3D.new()
	add_child(mover)
	_movers.append(mover)
	match _parts[i]:
		Part.FUSE:
			_box(Vector3(0.1, 0.04, 0.06), Vector3(x, CENTER_Y + 0.18, back + 0.03), _metal)  # držiak hore
			_box(Vector3(0.1, 0.04, 0.06), Vector3(x, CENTER_Y - 0.18, back + 0.03), _metal)  # držiak dole
			mover.position = Vector3(x, CENTER_Y, DEPTH * 0.55)  # vypadnutá poistka trčí von zo skrine
			mover.rotation_degrees.z = 0
			var fuse := _cylinder(0.035, 0.36, _scorch, mover)
			fuse.position = Vector3.ZERO
		Part.CABLE:
			_box(Vector3(0.08, 0.06, 0.06), Vector3(x, CENTER_Y + 0.2, back + 0.03), _metal)  # horná svorka
			_box(Vector3(0.08, 0.06, 0.06), Vector3(x, CENTER_Y - 0.25, back + 0.03), _rust)  # spodná svorka
			mover.position = Vector3(x, CENTER_Y + 0.2, back + 0.06)
			mover.rotation_degrees.z = 70.0 if i % 2 == 0 else -70.0  # pretrhnutý kábel visí nabok
			var cable := _cylinder(0.025, 0.45, _mat(Color(0.9, 0.55, 0.1)), mover)
			cable.position = Vector3(0, -0.225, 0)
		Part.KNOB:
			var dial := _cylinder(0.12, 0.02, _inside)
			dial.rotation_degrees.x = 90
			dial.position = Vector3(x, CENTER_Y, back + 0.01)
			_box(Vector3(0.02, 0.05, 0.01), Vector3(x, CENTER_Y + 0.13, back + 0.02), _green)  # správna značka
			mover.position = Vector3(x, CENTER_Y, back + 0.05)
			mover.rotation_degrees.z = 135.0  # gombík ukazuje na zlú stranu
			var knob := _cylinder(0.07, 0.06, _metal, mover)
			knob.rotation_degrees.x = 90
			_box(Vector3(0.02, 0.09, 0.02), Vector3(0, 0.05, 0.04), _red, mover)  # ryska gombíka


func _box(size: Vector3, at: Vector3, material: Material, parent: Node3D = self) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	(mesh.mesh as BoxMesh).size = size
	mesh.material_override = material
	mesh.position = at
	parent.add_child(mesh)
	return mesh


func _cylinder(radius: float, length: float, material: Material, parent: Node3D = self) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = length
	shape.radial_segments = 10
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
