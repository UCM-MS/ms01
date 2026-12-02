class_name PlayerRig
extends Node3D
## Robot z pohľadu prvej osoby. Pravá ruka je kanón (bežné výstrely),
## ľavá drží UCM Blaster 9000 (ultimátna schopnosť). Pohyb je po dráhe (on-rails).

signal arrived

const EYE_HEIGHT := 1.6
const WALK_SPEED := 4.0
## Plynulé otáčanie: čas dorovnania a strop uhlovej rýchlosti, aby záber neskákal pri zmene cieľa.
const TURN_TIME := 0.3
const MAX_TURN := 3.5
## Sklon pri sledovaní cieľa: zblízka sa nepozerá kolmo pod nohy ani do stropu.
const PITCH_MIN := -0.75
const PITCH_MAX := 1.1
const BLASTER_SCENE: PackedScene = preload("res://assets/models/ucm_blaster_9000.glb")
## Uzly v GLB, ktoré nie sú súčasťou zbrane (kamery z pôvodnej scény)
const BLASTER_KEEP := "Big Fucking gun_28"

const RIGHT_HOME := Vector3(0.3, -0.27, -0.52)
const LEFT_HOME := Vector3(-0.36, -0.33, -0.66)
const LEFT_HIDDEN := Vector3(-0.42, -0.95, -0.5)
const LANCE := preload("res://assets/vfx/energy_beams_fx/01_cyan_lance/01_cyan_lance.tscn")
## Plazmová puška (sekcia 3): model SMG-1311 (Frostoise, CC BY 4.0) v pravej ruke namiesto kanóna, keď je cieľom meteorit.
const METEOR_GUN: PackedScene = preload("res://assets/models/smg_1311/smg_1311.glb")
const METEOR_GUN_LENGTH := 0.62
const SWAP_DROP := Vector3(0, -0.6, 0.1)

const MOUSE_SENSITIVITY := 0.0025
const KEY_TURN := 1.8

var is_walking := false
var look_point: Variant = null
## Voľné rozhliadanie myšou a šípkami (rozcestie); dráha a look_point sa vtedy neotáčajú.
var free_look := false
## Pohľad zhora pri oprave diery: sklon kamery bez obmedzenia (pozerá kolmo dole).
var top_view := false
## Odkiaľ letia výstrely v pohľade zhora (hruď tela R-7); null = z hlavne zbrane pri kamere.
var shot_from: Variant = null

var _path: PackedVector3Array = []
var _yaw := 0.0
var _pitch := 0.0
var _yaw_speed := 0.0
var _pitch_speed := 0.0
var _bob := 0.0
var _last_step := 0
var _shake := 0.0
var _kick := 0.0
var _ult_ready := false
## Plazmová puška zdvihnutá (na meteority); 0 = kanón, 1 = puška.
var meteor_mode := false
var _swap := 0.0
var meteor_arm := Node3D.new()
var _meteor_muzzle := Node3D.new()

@onready var camera: Camera3D = $Camera
@onready var right_arm: Node3D = $Camera/RightArm
@onready var left_arm: Node3D = $Camera/LeftArm
@onready var muzzle: Node3D = $Camera/RightArm/Muzzle
@onready var muzzle_light: OmniLight3D = $Camera/MuzzleLight
@onready var ult_beam: MeshInstance3D = $UltBeam


func _ready() -> void:
	_build_cannon()
	_build_blaster()
	left_arm.position = LEFT_HIDDEN
	left_arm.visible = false
	var gun := make_meteor_gun(METEOR_GUN_LENGTH)
	gun.position.z = -0.08
	meteor_arm.add_child(gun)
	_meteor_muzzle.position = Vector3(0, 0.03, gun.get_meta("front") - 0.18)
	meteor_arm.add_child(_meteor_muzzle)
	meteor_arm.scale = Vector3.ONE * 0.8
	meteor_arm.rotation_degrees.y = 7.0
	meteor_arm.visible = false
	camera.add_child(meteor_arm)


## Kanón alebo plazmová puška: zbraň sa vymení spustením jednej a zdvihnutím druhej.
func set_meteor_mode(on: bool) -> void:
	if on == meteor_mode:
		return
	meteor_mode = on
	right_arm.visible = true
	meteor_arm.visible = true
	var tween := create_tween()
	tween.tween_property(self, "_swap", 1.0 if on else 0.0, 0.3)
	tween.tween_callback(func() -> void:
		right_arm.visible = not meteor_mode
		meteor_arm.visible = meteor_mode)


func walk_path(points: PackedVector3Array) -> void:
	_path = points
	look_point = null
	is_walking = not _path.is_empty()


func face(point: Vector3) -> void:
	var dir := point - camera.global_position
	_yaw = atan2(-dir.x, -dir.z)
	_yaw_speed = 0.0
	rotation.y = _yaw


func fire_at(point: Vector3) -> void:
	_kick = 1.0
	_shake = maxf(_shake, 0.03)
	var from: Vector3 = shot_from if shot_from != null else (_meteor_muzzle if meteor_mode else muzzle).global_position
	_lance(from, point, 0.7 if meteor_mode else 1.0)
	muzzle_light.light_color = Color(1.0, 0.6, 0.2) if meteor_mode else Color(0.4, 0.95, 1.0)
	muzzle_light.light_energy = 5.0
	create_tween().tween_property(muzzle_light, "light_energy", 0.0, 0.2)


func set_ult_ready(ready: bool) -> void:
	if ready == _ult_ready:
		return
	_ult_ready = ready
	var tween := create_tween().set_trans(Tween.TRANS_BACK)
	if ready:
		left_arm.visible = true
		tween.tween_property(left_arm, "position", LEFT_HOME, 0.45).set_ease(Tween.EASE_OUT)
	else:
		tween.tween_property(left_arm, "position", LEFT_HIDDEN, 0.35).set_ease(Tween.EASE_IN)
		tween.tween_callback(func() -> void: left_arm.visible = _ult_ready)


## Výstrel UCM Blastera: krátke nabitie, potom hrubý lúč. Vráti sa po dopade.
func fire_ult(point: Vector3) -> void:
	var charge := create_tween()
	charge.tween_property(left_arm, "position", LEFT_HOME + Vector3(0.05, 0.03, 0.08), 0.35)
	await charge.finished
	var from: Vector3 = shot_from if shot_from != null else left_arm.global_position + camera.global_basis * Vector3(0.02, 0.05, -0.45)
	_flash_beam(ult_beam, from, point, 0.45)
	_lance(from, point, 2.2)
	_shake = 0.25
	_kick = 1.4
	muzzle_light.light_color = Color(0.5, 0.75, 1.0)
	muzzle_light.light_energy = 12.0
	create_tween().tween_property(muzzle_light, "light_energy", 0.0, 0.5)


func take_hit() -> void:
	_shake = 0.22
	# Červený záblesk na rukách: zásah je vidieť, nielen cítiť.
	muzzle_light.light_color = Color(1.0, 0.15, 0.2)
	muzzle_light.light_energy = 8.0
	create_tween().tween_property(muzzle_light, "light_energy", 0.0, 0.45)


## Trvalé chvenie kamery (výťah); volá sa opakovane, napr. z tweenu.
func rumble(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _process(delta: float) -> void:
	if is_walking:
		_walk(delta)
	_aim(delta)
	_animate_arms(delta)
	_shake = move_toward(_shake, 0.0, delta * 0.6)
	camera.h_offset = randf_range(-_shake, _shake)
	camera.v_offset = randf_range(-_shake, _shake)


func _walk(delta: float) -> void:
	var target := _path[0]
	global_position = global_position.move_toward(target, WALK_SPEED * delta)
	_bob += delta * 9.0
	camera.position.y = EYE_HEIGHT + sin(_bob) * 0.045
	var step := int(_bob / PI)
	if step != _last_step:
		_last_step = step
		Audio.sfx("step", randf_range(0.9, 1.1))
	if global_position.distance_to(target) < 0.01:
		_path.remove_at(0)
		if _path.is_empty():
			is_walking = false
			camera.position.y = EYE_HEIGHT
			arrived.emit()


func _input(event: InputEvent) -> void:
	if free_look and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * MOUSE_SENSITIVITY
		_pitch = clampf(_pitch - event.relative.y * MOUSE_SENSITIVITY, -1.3, 1.3)


func _aim(delta: float) -> void:
	if free_look:
		_yaw -= Input.get_axis(&"ui_left", &"ui_right") * KEY_TURN * delta
		_pitch = clampf(_pitch - Input.get_axis(&"ui_up", &"ui_down") * KEY_TURN * delta, -1.3, 1.3)
		_yaw_speed = 0.0
		_pitch_speed = 0.0
		rotation.y = _yaw
		camera.rotation.x = _pitch
		return
	var dir := Vector3.ZERO
	if look_point != null:
		dir = (look_point as Vector3) - camera.global_position
	elif is_walking:
		dir = _path[0] - global_position
		dir.y = 0.0
	if dir.length_squared() < 0.01:
		return
	var goal_pitch := atan2(dir.y, Vector2(dir.x, dir.z).length())
	if not top_view:  # pohľad zhora (kamera nad R-7) sa smie pozerať strmo dole
		goal_pitch = clampf(goal_pitch, PITCH_MIN, PITCH_MAX)
	var y := _damp_angle(_yaw, atan2(-dir.x, -dir.z), _yaw_speed, delta)
	var p := _damp_angle(_pitch, goal_pitch, _pitch_speed, delta)
	_yaw = y.x
	_yaw_speed = y.y
	_pitch = p.x
	_pitch_speed = p.y
	rotation.y = _yaw
	camera.rotation.x = _pitch


func _animate_arms(delta: float) -> void:
	_kick = move_toward(_kick, 0.0, delta * 6.0)
	var sway := Vector3(sin(_bob * 0.5) * 0.012, absf(sin(_bob * 0.5)) * -0.014, 0.0) if is_walking else Vector3.ZERO
	var breathe := sin(Time.get_ticks_msec() / 600.0) * 0.004
	var pose := RIGHT_HOME + sway + Vector3(0, breathe, _kick * 0.07)
	right_arm.position = pose + SWAP_DROP * _swap
	right_arm.rotation.x = _kick * 0.12
	meteor_arm.position = pose + SWAP_DROP * (1.0 - _swap)
	meteor_arm.rotation.x = _kick * 0.2


## Lúč z energy_beams_fx (01_cyan_lance): krátky výstrel s rázovou vlnou pri dopade.
func _lance(from: Vector3, to: Vector3, size: float) -> void:
	var lance: Node3D = LANCE.instantiate()
	lance.autoplay = false
	lance.radius *= size * 0.5
	lance.impact_size = size * 0.8
	lance.impact_speed = 90.0
	lance.fade_in = 0.03
	lance.stop_on_impact = true
	get_tree().current_scene.add_child(lance)
	lance.global_position = from
	lance.fire_at(to)
	var tween := lance.create_tween()
	tween.tween_interval(1.2)
	tween.tween_callback(lance.queue_free)


## Kriticky tlmená pružina (ako SmoothDamp): rozbehne sa a dobrzdí bez preskočenia. Vracia (uhol, rýchlosť).
static func _damp_angle(current: float, goal: float, speed: float, delta: float) -> Vector2:
	var omega := 2.0 / TURN_TIME
	var x := omega * delta
	var decay := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := clampf(wrapf(current - goal, -PI, PI), -MAX_TURN * TURN_TIME, MAX_TURN * TURN_TIME)
	var temp := (speed + omega * change) * delta
	return Vector2(current - change + (change + temp) * decay, (speed - omega * temp) * decay)


func _flash_beam(mesh: MeshInstance3D, from: Vector3, to: Vector3, time: float) -> void:
	mesh.visible = true
	mesh.global_position = from.lerp(to, 0.5)
	mesh.look_at(to, Vector3.UP)
	mesh.scale = Vector3(1, 1, from.distance_to(to))
	var tween := create_tween()
	tween.tween_property(mesh, "scale:x", 0.05, time)
	tween.parallel().tween_property(mesh, "scale:y", 0.05, time)
	tween.tween_callback(func() -> void: mesh.visible = false)


## Pravá ruka: kanón poskladaný z jednoduchých tvarov vo farbách hlavného robota
## (čierny kov, červené a azúrové svetlá).
func _build_cannon() -> void:
	var dark := _metal(Color(0.035, 0.035, 0.045))
	var mid := _metal(Color(0.1, 0.1, 0.13))
	var red := _glow(Color(1.0, 0.16, 0.24))
	var cyan := _glow(Color(0.15, 0.9, 1.0))
	# predlaktie
	_part(right_arm, _box(Vector3(0.13, 0.14, 0.5)), dark, Vector3(0, 0, 0.12))
	_part(right_arm, _box(Vector3(0.17, 0.07, 0.24)), mid, Vector3(0, 0.08, 0.04))
	_part(right_arm, _box(Vector3(0.014, 0.035, 0.42)), red, Vector3(0.069, 0.0, 0.1))
	_part(right_arm, _box(Vector3(0.014, 0.035, 0.42)), red, Vector3(-0.069, 0.0, 0.1))
	_part(right_arm, _box(Vector3(0.06, 0.018, 0.12)), cyan, Vector3(0, 0.122, 0.02))
	# hlaveň s chladiacimi prstencami
	_part(right_arm, _cylinder(0.05, 0.068, 0.38), dark, Vector3(0, 0.0, -0.23), Vector3(90, 0, 0))
	for i in 3:
		_part(right_arm, _cylinder(0.062, 0.062, 0.022), red if i == 1 else mid, Vector3(0, 0.0, -0.16 - i * 0.07), Vector3(90, 0, 0))
	_part(right_arm, _cylinder(0.042, 0.042, 0.014), cyan, Vector3(0, 0.0, -0.42), Vector3(90, 0, 0))
	muzzle.position = Vector3(0, 0, -0.44)
	# Hlaveň mierne natočená k stredu obrazovky
	right_arm.scale = Vector3.ONE * 0.8
	right_arm.rotation_degrees.y = 7.0


func _build_blaster() -> void:
	var blaster := BLASTER_SCENE.instantiate() as Node3D
	var keep := blaster.find_child(BLASTER_KEEP, true, false)
	for node in keep.get_parent().get_children():
		if node != keep:
			node.free()
	# Model je dlhý cca 6 jednotiek a hlaveň mieri na +Z, kamera pozerá na -Z.
	blaster.scale = Vector3.ONE * 0.085
	blaster.rotation_degrees = Vector3(4, 182, -8)
	blaster.position = Vector3(0, -0.09, 0.1)
	left_arm.add_child(blaster)


## Plazmová puška (SMG-1311) dlhá `length` metrov, hlaveň mieri do -Z, stred v počiatku; meta "front" = z hlavne.
static func make_meteor_gun(length: float) -> Node3D:
	var holder := Node3D.new()
	var gun: Node3D = METEOR_GUN.instantiate()
	for copy in gun.find_children("*_low_001", "", true, false):  # GLB má vedľa aj druhú kópiu zbrane
		if is_instance_valid(copy):  # vnorené kópie zmizli už s rodičom
			copy.free()
	gun.rotation_degrees.y = 180.0  # hlaveň modelu mieri na +Z
	holder.add_child(gun)
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D()
		var node: Node = mesh
		while node != holder:  # mimo stromu scény: transformácie rodičov ručne
			t = (node as Node3D).transform * t
			node = node.get_parent()
		box = t * mesh.get_aabb() if first else box.merge(t * mesh.get_aabb())
		first = false
	var factor := length / maxf(box.size.z, 0.001)
	gun.scale = Vector3.ONE * factor
	gun.position = -box.get_center() * factor
	holder.set_meta("front", (box.position.z - box.get_center().z) * factor)
	return holder


func _part(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3, rot := Vector3.ZERO) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = pos
	part.rotation_degrees = rot
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 10
	return mesh


func _metal(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.6
	mat.roughness = 0.45
	return mat


func _glow(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat
