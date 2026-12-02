class_name AirlockScene
extends Node3D
## Sekcia 3 (Trup lode): prechodová komora na trupe Erizonu, záber zvonka.
## Von: komora vypustí vzduch, gravitácia sa vypne, R-7 vyletí prielezom a magnetické topánky
## ho pritiahnu k trupu. Dnu: prielez sa otvorí, topánky sa vypnú, R-7 klesne dnu a prielez sa zavrie.
## Krídla sa rozchádzajú pozdĺž osi Z (kamera stojí na boku v osi X). Trup nie je dutý: prielez je rám s krídlami nad čiernou plochou, ktorá zakryje R-7 pod trupom.

const SIZE := 1.6  # otvor prielezu (m)
const DEEP := -2.2  # R-7 celý pod trupom
const LID_X := SIZE / 4 + 0.05

var camera := Camera3D.new()
var _robot := Node3D.new()
var _lids: Array[MeshInstance3D] = []
var _lamp := OmniLight3D.new()
var _focus := Vector3.ZERO
var _shake := 0.0


func _ready() -> void:
	var hole := StandardMaterial3D.new()
	hole.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hole.albedo_color = Color.BLACK
	_box(Vector3(SIZE, 0.02, SIZE), Vector3(0, 0.05, 0), hole)
	var dark := _material(Color(0.22, 0.24, 0.27))
	var glow := _material(Color(1.0, 0.6, 0.15))
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.55, 0.1)
	glow.emission_energy_multiplier = 2.0
	var rim := SIZE / 2 + 0.15
	for side in [-1, 1]:  # rám okolo otvoru a svietiace pásy, aby bol prielez vidieť aj v pixelovanom obraze
		_box(Vector3(0.3, 0.3, SIZE + 0.6), Vector3(side * rim, 0.15, 0), dark)
		_box(Vector3(SIZE, 0.3, 0.3), Vector3(0, 0.15, side * rim), dark)
		_box(Vector3(0.08, 0.05, SIZE + 0.6), Vector3(side * (rim + 0.1), 0.32, 0), glow)
	var lid := _material(Color(0.5, 0.52, 0.55))
	for side in [-1, 1]:
		_lids.append(_box(Vector3(SIZE + 0.3, 0.1, SIZE / 2 + 0.2), Vector3(0, 0.35, side * LID_X), lid))
	_lamp.light_color = Color(1.0, 0.55, 0.15)
	_lamp.light_energy = 0.0
	_lamp.omni_range = 5.0
	_lamp.position = Vector3(rim + 0.3, 0.6, 0)  # na kraji rámu, mimo dráhy R-7
	add_child(_lamp)
	var model: Node3D = Outro.ROBOT.instantiate()
	model.scale = Vector3.ONE * Outro.HEIGHT
	model.position.y = Outro.HEIGHT * 0.5
	model.rotation.y = PI  # model má predok v +Z, R-7 pozerá do -Z
	_robot.add_child(model)
	# Vlastné nesvietené kópie materiálov: pri konci levelu renderer bodové svetlá na R-7 nepustí (limit svetiel) a bol by čierny.
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for k in mesh.get_surface_override_material_count():
			var base := mesh.get_active_material(k) as BaseMaterial3D
			if base != null:
				var flat := base.duplicate() as BaseMaterial3D
				flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				flat.albedo_color = base.albedo_color.darkened(0.25)
				mesh.set_surface_override_material(k, flat)
	_robot.visible = false
	add_child(_robot)
	camera.set_cull_mask_value(2, false)  # bez rúk R-7
	add_child(camera)


func _process(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * 0.4)
	camera.h_offset = randf_range(-_shake, _shake)
	camera.v_offset = randf_range(-_shake, _shake)
	if not camera.global_position.is_equal_approx(_focus):
		camera.look_at(_focus)


## Celý záber; `out` = von na trup (na konci kamera vletí do hlavy R-7), inak dnu (končí čiernou).
## `lines` = tri hlášky Operátorky, `fade` = čierny obdĺžnik cez obraz, `say` vypíše hlášku.
func play(out: bool, rig: PlayerRig, fade: ColorRect, lines: Array, say: Callable) -> void:
	var stand := rig.global_position  # kde R-7 stojí na trupe vedľa prielezu
	var hatch := global_position
	var mid := hatch.lerp(stand, 0.5) + Vector3.UP * 1.0
	var side := ((stand - hatch) * Vector3(1, 0, 1)).normalized().cross(Vector3.UP)
	var view := mid + side * 4.5 + Vector3.UP * 1.6
	_robot.rotation.y = rig.rotation.y
	camera.fov = rig.camera.fov
	camera.current = true
	if out:
		_robot.visible = true
		_robot.global_position = hatch + Vector3.UP * DEEP
		camera.global_position = view
		_focus = mid
		var drift := create_tween()
		drift.tween_property(fade, "color:a", 0.0, 0.6)
		drift.parallel().tween_property(camera, "global_position", view - side * 1.0 + Vector3.UP * 0.6, 4.2)
		say.call(lines[0])
		_blink()
		await _wait(0.8)
		await _open(true)
		say.call(lines[1])
		var up := create_tween().set_trans(Tween.TRANS_SINE)
		up.tween_property(_robot, "global_position", hatch + Vector3.UP * 1.4, 1.3).set_ease(Tween.EASE_OUT)
		up.parallel().tween_property(_robot, "rotation:x", 0.3, 1.3)  # beztiažový stav: R-7 sa voľne nakloní
		up.parallel().tween_property(self, "_focus", mid + Vector3.UP * 0.8, 1.3)
		up.tween_property(_robot, "global_position", stand + Vector3.UP * 1.2, 0.8).set_ease(Tween.EASE_IN_OUT)
		up.parallel().tween_property(_robot, "rotation:x", 0.0, 0.8)
		up.parallel().tween_property(self, "_focus", mid, 0.8)
		await up.finished
		say.call(lines[2])
		await create_tween().tween_property(_robot, "global_position", stand, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).finished
		Audio.sfx("step", 0.6)
		Audio.sfx("spark")
		_shake = 0.06
		_open(false)
		await _wait(0.4)
		# Kamera vletí späť do hlavy R-7; model zmizne, kým by ním prešla.
		var into := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		into.tween_property(camera, "global_position", rig.camera.global_position, 0.8)
		into.parallel().tween_property(self, "_focus", rig.camera.global_position - rig.camera.global_basis.z * 4.0, 0.8)
		get_tree().create_timer(0.55, false).timeout.connect(func() -> void: _robot.visible = false)
		await into.finished
		return
	# Dnu: kamera vyletí z hlavy R-7 (model sa ukáže, až keď z neho vyjde).
	_robot.global_position = stand
	camera.global_transform = rig.camera.global_transform
	_focus = rig.camera.global_position - rig.camera.global_basis.z * 4.0
	get_tree().create_timer(0.4, false).timeout.connect(func() -> void: _robot.visible = true)
	var pull := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pull.tween_property(camera, "global_position", view, 1.0)
	pull.parallel().tween_property(self, "_focus", mid, 1.0)
	say.call(lines[0])
	_blink()
	await pull.finished
	await _open(true)
	say.call(lines[1])
	var drop := create_tween().set_trans(Tween.TRANS_SINE)
	drop.tween_property(_robot, "global_position", stand + Vector3.UP * 0.9, 0.5).set_ease(Tween.EASE_OUT)
	drop.tween_property(_robot, "global_position", hatch + Vector3.UP * 0.9, 0.8).set_ease(Tween.EASE_IN_OUT)
	drop.tween_property(_robot, "global_position", hatch + Vector3.UP * DEEP, 0.9).set_ease(Tween.EASE_IN)
	await drop.finished
	await _open(false)
	say.call(lines[2])
	Audio.sfx("lift")
	await create_tween().tween_property(fade, "color:a", 1.0, 0.7).finished


func _open(open: bool) -> void:
	Audio.sfx("door", 1.0 if open else 0.85)
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	for i in _lids.size():
		var side := -1.0 if i == 0 else 1.0
		tween.parallel().tween_property(_lids[i], "position:z", side * (LID_X + (SIZE / 2 + 0.1 if open else 0.0)), 0.6)
	await tween.finished


## Oranžový maják bliká, kým komora mení tlak.
func _blink() -> void:
	var tween := create_tween()
	for i in 4:
		tween.tween_property(_lamp, "light_energy", 4.0, 0.2)
		tween.tween_property(_lamp, "light_energy", 0.0, 0.2)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.6
	mat.roughness = 0.5
	return mat


func _box(size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	box.mesh = mesh
	box.material_override = mat
	box.position = at
	add_child(box)
	return box
