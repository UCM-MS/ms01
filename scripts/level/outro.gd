class_name Outro
extends Node3D
## Animovaný koniec levelu v 3D: kamera vyjde z hlavy R-7 a ukáže ho zvonka.
## Tri zábery: odchod do výťahu, smrť strážcu a víťazný oblet (levely bez výťahu a strážcu).
## R-7 je ten istý model ako nepriatelia, len bez prekryvu korupcie, a ide za PlayerRig.

const ROBOT: PackedScene = preload("res://assets/models/robot.glb")
const HEIGHT := 1.7
## Ako dlho kamera vyletí z hlavy R-7 na prvý záber.
const PULL_OUT := 1.2

var camera := Camera3D.new()
## Bod, na ktorý sa kamera pozerá (tweenuje sa spolu s pozíciou).
var focus := Vector3.ZERO

var _rig: PlayerRig
var _builder: LevelBuilder
var _robot := Node3D.new()
var _model: Node3D
var _shake := 0.0
var _bob := 0.0
var _light := OmniLight3D.new()


func setup(rig: PlayerRig, builder: LevelBuilder) -> void:
	_rig = rig
	_builder = builder


func _ready() -> void:
	add_child(camera)
	add_child(_robot)
	_model = ROBOT.instantiate()
	_model.scale = Vector3.ONE * HEIGHT
	_model.position.y = HEIGHT * 0.5
	_model.rotation.y = PI  # model má predok v +Z, kamera hráča pozerá do -Z
	_robot.add_child(_model)
	# Svetlo pred R-7, aby nebol v tmavých chodbách len čierna silueta (nepriatelia majú tiež svoje).
	_light.light_color = Color(0.6, 0.9, 1.0)
	_light.light_energy = 3.0
	_light.omni_range = 4.5
	add_child(_light)
	# Kamera štartuje v hlave R-7: model sa ukáže, až keď z neho vyletí.
	_model.visible = false
	get_tree().create_timer(PULL_OUT * 0.4, false).timeout.connect(func() -> void: _model.visible = true)
	camera.fov = _rig.camera.fov
	camera.global_transform = _rig.camera.global_transform
	camera.current = true
	_rig.right_arm.visible = false
	_rig.left_arm.visible = false
	_rig.meteor_arm.visible = false
	focus = _rig.camera.global_position - _rig.camera.global_basis.z * 4.0
	_follow(0.0)


func _process(delta: float) -> void:
	_follow(delta)
	for arm: Node3D in [_rig.right_arm, _rig.left_arm, _rig.meteor_arm]:
		arm.visible = false  # zbrane hráča sú pri hlave R-7; prepínanie zbraní ich vie znova ukázať
	_shake = move_toward(_shake, 0.0, delta * 0.6)
	camera.h_offset = randf_range(-_shake, _shake)
	camera.v_offset = randf_range(-_shake, _shake)
	if not camera.global_position.is_equal_approx(focus):
		camera.look_at(focus)


func rumble(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Výťah: záber zvonka cez dvere, R-7 vojde dnu, otočí sa a kamera sa pomaly blíži k dverám.
## `seconds` = ako dlho trvá zvyšok odchodu (vojdenie, otočenie, dvere, klesanie).
func elevator(door: Vector3, inside: Vector3, seconds: float) -> void:
	var out := Vector3(0, 0, signf(door.z - inside.z))
	var side := out.cross(Vector3.UP) * 1.2
	var far := _open_point(door + Vector3.UP * 2.0 + side, out, 6.0)
	var near := door + out * 2.6 + Vector3.UP * 1.6 + side * 0.3
	var aim := inside + Vector3.UP * 1.1
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(camera, "global_position", far, PULL_OUT)
	tween.parallel().tween_property(self, "focus", aim, PULL_OUT)
	tween.tween_property(camera, "global_position", near, seconds)


## Strážca: R-7 v popredí, za ním umierajúci mech; kamera ho pomaly obletí.
func boss_death(boss: Boss, seconds: float) -> void:
	var center := boss.global_position
	var back := (_rig.global_position - center) * Vector3(1, 0, 1)
	var side := back.normalized().cross(Vector3.UP)
	# Šikmo za R-7 do strany: aj v malej aréne sú v zábere obaja.
	var start := _open_point(_rig.global_position + Vector3.UP * 2.2, (side * 0.8 + back.normalized() * 0.6).normalized(), 5.0)
	var aim := (_rig.global_position + Vector3.UP * HEIGHT).lerp(boss.chest_position(), 0.5)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(camera, "global_position", start, PULL_OUT)
	tween.parallel().tween_property(self, "focus", aim, PULL_OUT)
	var offset := start - center
	tween.tween_method(func(angle: float) -> void:
		camera.global_position = center + offset.rotated(Vector3.UP, angle), 0.0, -0.45, seconds)
	tween.parallel().tween_property(self, "focus", center + Vector3.UP * (aim.y - center.y) * 0.6, seconds)


## Víťazstvo bez výťahu: kamera vyletí pred R-7 a obletí ho. Počkaj na návrat (await).
func victory() -> void:
	var forward := -_rig.global_basis.z * Vector3(1, 0, 1)
	var chest := _rig.global_position + Vector3.UP * HEIGHT * 0.7
	var start := _open_point(chest + Vector3.UP * 0.3 + forward.cross(Vector3.UP) * 1.2, forward.normalized(), 3.4)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(camera, "global_position", start, PULL_OUT)
	tween.parallel().tween_property(self, "focus", chest, PULL_OUT)
	var offset := start - chest
	tween.tween_method(func(angle: float) -> void:
		camera.global_position = chest + offset.rotated(Vector3.UP, angle), 0.0, 0.7, 2.4)
	await tween.finished


## Reaktor opravený: R-7 v popredí, za ním diera v trupe (stred `center`, veľkosť `size`, plocha otočená o `rot`
## stupňov ako pozadie). Tri kovové platne sa zasunú zhora, zboku a zdola, iskria na švoch a dieru zacelia.
func seal(center: Vector3, size: Vector2, rot: float) -> void:
	var across := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(rot))
	var inward := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(rot))  # od diery dnu do lode
	var start := _open_point(_rig.global_position + Vector3.UP * 2.2 - across * 1.5, (_rig.global_position - center).normalized() * Vector3(1, 0, 1), 3.0)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(camera, "global_position", start, PULL_OUT)
	tween.parallel().tween_property(self, "focus", center, PULL_OUT)
	await tween.finished
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.32, 0.34, 0.4)
	metal.roughness = 0.8
	var slides := [Vector3.UP * size.y, -across * size.x, Vector3.DOWN * size.y]
	for i in 3:
		var plate := MeshInstance3D.new()
		plate.mesh = BoxMesh.new()
		plate.mesh.size = Vector3(size.x, size.y / 3.0 + 0.1, 0.15)
		plate.material_override = metal
		plate.rotation_degrees.y = rot
		add_child(plate)
		var home := center + Vector3.UP * size.y * (1.0 - i) / 3.0 + inward * 0.1
		plate.global_position = home + slides[i]
		var slide := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		slide.tween_interval(i * 0.7)
		slide.tween_property(plate, "global_position", home, 0.6)
		slide.tween_callback(func() -> void:
			Audio.sfx("door", 0.7)
			rumble(0.08))
	for i in 8:  # zváranie švov
		get_tree().create_timer(0.5 + i * 0.3, false).timeout.connect(func() -> void:
			Audio.sfx("spark", randf_range(0.8, 1.3)))
	await get_tree().create_timer(3.4, false).timeout


## R-7 ide za hráčom (kamera hráča je teraz jeho hlava); pri chôdzi sa kolíše ako nepriatelia.
func _follow(delta: float) -> void:
	_robot.global_position = _rig.global_position
	# Svetlo vždy zo strany kamery, nech je R-7 vidieť z každého záberu.
	var toward := (camera.global_position - _robot.global_position) * Vector3(1, 0, 1)
	_light.global_position = _robot.global_position + toward.normalized() * 1.0 + Vector3.UP * HEIGHT * 0.8
	_robot.rotation.y = _rig.rotation.y
	if _rig.is_walking:
		_bob += delta * 9.0
		_model.rotation.z = sin(_bob) * 0.06
		_model.position.y = HEIGHT * 0.5 + absf(sin(_bob)) * 0.05
	else:
		_model.rotation.z = move_toward(_model.rotation.z, 0.0, delta)
		_model.position.y = HEIGHT * 0.5


## Bod `from + dir * distance`, ale bližšie, ak by bol v stene (skúša po pol metri).
func _open_point(from: Vector3, dir: Vector3, distance: float) -> Vector3:
	var step := distance
	while step > 1.0 and not _builder.is_open(from + dir * step, 0.6):
		step -= 0.5
	return from + dir * step
