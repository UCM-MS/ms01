class_name CargoSorter
extends Boss
## Triediaci žeriav. Odrazený náklad odistí práve napájaný modul.

signal shield_requested(attack_name: String, at: Vector3)
signal module_opened(module: BossPart)
signal module_closed(module: BossPart)

const CONTAINER := preload("res://assets/models/section_4/cargo_container.tscn")
const CRATE := preload("res://assets/models/section_4/crate-2.glb")
const MODULES: Array[StringName] = [&"left", &"right", &"torso"]
const NAMES := {&"left": "TRIEDIČ A", &"right": "TRIEDIČ B", &"torso": "RIADIACE JADRO"}
const LANES := [Color("#56dce3"), Color("#ffb751"), Color("#fb6b56")]
const STEEL := Color("#3d5369")
const DARK := Color("#182733")
const AMBER := Color("#d78a37")
const OFF := Color("#572a29")

var phase := 0
var exposed := false
var may_attack: Callable

var _seconds := 3.0
var _loading := false
var _attack_count := 0
var _sweeping := false
var _pickup: Tween
var _floor_loads: Array[Node3D] = []
var _staged_loads: Dictionary = {}
var _module_lights: Array[StandardMaterial3D] = []
var _metal: Dictionary = {}
var _trolley := Node3D.new()
var _hook := Node3D.new()
var _cable: MeshInstance3D
var _payload: Node3D
var _belt_time := 0.0


func setup(config: Dictionary, player: Node3D, rng: RandomNumberGenerator) -> void:
	_player = player
	_rng = rng
	_level = _shifted(int(config.get("level", 0)))
	_op = "−"
	health = BossHealth.new(4 if Settings.difficulty != Settings.Difficulty.HARD else 5)
	for key in MODULES:
		var anchor := Node3D.new()
		_anchors[key] = anchor
		add_child(anchor)
		anchor.position = Vector3(0, 4.5, 1.65) if key == &"torso" else Vector3(-4.75 if key == &"left" else 4.75, 2.45, 1.15)
		var part := _make_part(key, _problem(_level))
		part.tag_offset = Vector3.UP * 0.95
		parts[key] = part
	_build_machine()


func _ready() -> void:
	_hider.free()
	add_child(_timer)
	var target := _player.global_position
	target.y = global_position.y
	look_at(target, Vector3.UP, true)


func part_names() -> Dictionary:
	return NAMES


func stage_title() -> String:
	return NAMES[MODULES[phase]]


func _process(delta: float) -> void:
	if health.dead():
		return
	_cable.scale.y = maxf(0.1, -_hook.position.y)
	_cable.position.y = _hook.position.y * 0.5
	if not Settings.student:
		_belt_time += delta
		for i in _floor_loads.size():
			var progress := fposmod(_belt_time * (0.11 if exposed else 0.19) + float(i % 3) / 3.0, 1.0)
			var load_piece := _floor_loads[i]
			load_piece.position.z = lerpf(-3.3, -1.35, progress)
			var fade := minf(smoothstep(0.0, 0.14, progress), 1.0 - smoothstep(0.83, 1.0, progress))
			load_piece.scale = Vector3.ONE * lerpf(0.01, 0.32, fade)
	if _loading or (Settings.student and exposed) or not may_attack.call():
		return
	_seconds -= delta
	if _seconds <= 0.0:
		_attack()


func _attack() -> void:
	_loading = true
	_attack_count += 1
	_sweeping = phase == 1 or (phase == 2 and _attack_count % 2 == 0)
	var lane_x := 4.75 if _sweeping else -4.75
	if not _staged_loads.has(_sweeping):
		_stage_load(_sweeping)
	_pickup = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pickup.tween_property(_trolley, "position:x", lane_x, 0.8)
	_pickup.tween_property(_hook, "position:y", -6.31 if _sweeping else -7.19, 0.85)
	_pickup.tween_callback(func() -> void:
		Audio.sfx("door", 0.85)
		_payload = _staged_loads[_sweeping]
		_staged_loads.erase(_sweeping)
		_payload.reparent(_hook))
	_pickup.tween_property(_hook, "position:y", -3.2 if _sweeping else -1.9, 0.95)
	_pickup.tween_property(_trolley, "position:x", 2.9 if _sweeping else 0.0, 0.7)
	_pickup.tween_callback(func() -> void:
		_pickup = null
		var name_of_attack := "BOČNÝ HOD" if _sweeping else "PADAJÚCI KONTAJNER"
		shield_requested.emit(name_of_attack, _payload.global_position))


func resolve_attack(success: bool, shield_at: Vector3) -> void:
	var cargo := _payload
	_payload = null
	var attack_phase := phase
	cargo.reparent(get_parent())
	var angle := -0.8 if _sweeping else 0.45
	var flight := create_tween()
	flight.tween_property(cargo, "global_position", shield_at, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	flight.parallel().tween_property(cargo, "rotation:y", cargo.rotation.y + angle, 0.34)
	if success:
		var module: BossPart = parts[MODULES[phase]]
		flight.tween_callback(func() -> void:
			Audio.sfx("ult_ready", 1.15)
			_burst(shield_at, false))
		var rebound := shield_at.lerp(module.body_position(), 0.55) + Vector3.UP * 1.6
		flight.tween_property(cargo, "global_position", rebound, 0.22)
		flight.tween_property(cargo, "global_position", module.body_position(), 0.23)
		flight.tween_callback(func() -> void:
			if phase != attack_phase or health.dead():
				return
			if not exposed:
				exposed = true
				_module_lights[phase].albedo_color = LANES[phase]
				module_opened.emit(module)
			on_part_hit(module, true))
	else:
		var ground := shield_at * Vector3(1, 0, 1)
		flight.tween_property(cargo, "global_position", ground, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		flight.tween_callback(func() -> void: _boom("air", ground + Vector3.UP * 0.3, 0.19, "explosion_debris"))
		flight.tween_property(cargo, "scale", Vector3.ONE * 0.01, 0.32)
	flight.tween_callback(cargo.queue_free)
	flight.tween_callback(func() -> void:
		_loading = false
		if phase == attack_phase:
			_seconds = (4.0 if phase == 2 else 5.0) if not exposed else (8.5 if phase == 2 else 11.0))


func on_part_hit(part: BossPart, big: bool) -> void:
	if not exposed or part.part != MODULES[phase] or health.dead():
		return
	health.hit(part.part)
	_burst(part.body_position(), big)
	if health.alive(part.part):
		reroll(part)
		if phase == 2 and health.torso == ceili(health.per_part * 0.5):
			_lock_module()
			_seconds = 2.7
			module_closed.emit(part)
		return
	part.finish()
	_lock_module()
	_boom("air", part.body_position(), 0.3, "explosion_medium_01")
	if health.dead():
		module_closed.emit(part)
		_collapse()
		return
	phase += 1
	module_closed.emit(part)
	_seconds = 2.7


func _lock_module() -> void:
	exposed = false
	_module_lights[phase].albedo_color = OFF
	if _pickup != null:
		_pickup.kill()
		_pickup = null
		_loading = false
		if _payload != null:
			_payload.queue_free()
			_payload = null
		create_tween().tween_property(_hook, "position:y", -2.0, 0.35)


func _collapse() -> void:
	dying.emit()
	for key in MODULES:
		_boom("air", _anchors[key].global_position, 0.45, "explosion_medium_02")
		await get_tree().create_timer(0.42, false).timeout
	var fall := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(_hook, "position:y", -7.8, 0.65)
	fall.parallel().tween_property(_hook, "rotation_degrees:z", 22.0, 0.65)
	await fall.finished
	_boom("nuke", global_position, 0.42, "explosion_boss")
	await get_tree().create_timer(1.7, false).timeout
	defeated.emit()


func _build_machine() -> void:
	for side: int in [-1, 1]:
		var x := 7.1 * side
		_block(self, Vector3(2.2, 0.55, 3.8), Vector3(x, 0.27, -0.5), DARK)
		_block(self, Vector3(1.35, 9.7, 1.65), Vector3(x, 4.85, -0.5), STEEL)
		_block(self, Vector3(0.5, 8.6, 0.13), Vector3(x, 4.8, 0.38), AMBER)
		for stripe in 9:
			var band := _block(self, Vector3(0.7, 0.18, 0.14), Vector3(x, 0.9 + stripe * 0.88, 0.46), DARK)
			band.rotation_degrees.z = -32.0 * side
	for y in [8.2, 9.9]:
		_block(self, Vector3(15.6, 0.52, 1.6), Vector3(0, y, -0.5), STEEL)
		_block(self, Vector3(15.35, 0.1, 0.14), Vector3(0, y, 0.39), AMBER, true)
	for i in range(-4, 5):
		var brace := _block(self, Vector3(0.22, 1.9, 0.55), Vector3(i * 1.68, 9.05, -0.35), AMBER)
		brace.rotation_degrees.z = 33.0 * (-1 if i % 2 == 0 else 1)
	for i in MODULES.size():
		_build_module(i)
	for x in [-4.75, 4.75]:
		_block(self, Vector3(2.65, 0.48, 7.65), Vector3(x, 0.24, -0.14), STEEL)
		_block(self, Vector3(2.35, 0.055, 7.5), Vector3(x, 0.5, -0.14), DARK)
		for i in 12:
			_block(self, Vector3(2.18, 0.07, 0.09), Vector3(x, 0.56, -3.56 + i * 0.6), STEEL)
		for edge in [-1, 1]:
			_block(self, Vector3(0.075, 0.08, 7.35), Vector3(x + edge * 1.27, 0.52, -0.14), Color("#62c7c9"), true)
		for i in 3:
			var box: Node3D = CRATE.instantiate()
			add_child(box)
			box.position = Vector3(x, 0.76, -3.3 + i * 0.85)
			box.scale = Vector3.ONE * 0.32
			_floor_loads.append(box)
	add_child(_trolley)
	_trolley.position = Vector3(0, 8.75, 1.4)
	_block(_trolley, Vector3(2.1, 0.78, 1.45), Vector3.ZERO, AMBER)
	_block(_trolley, Vector3(1.8, 0.13, 0.05), Vector3(0, 0.17, 0.746), Color("#fff1c6"), true)
	_cable = _block(_trolley, Vector3(0.09, 1.0, 0.09), Vector3.ZERO, STEEL)
	_trolley.add_child(_hook)
	_hook.position.y = -2.0
	_block(_hook, Vector3(1.4, 0.23, 0.95), Vector3.ZERO, DARK)
	for x in [-0.6, 0.6]:
		_block(_hook, Vector3(0.23, 0.85, 0.35), Vector3(x, -0.35, 0), AMBER)
	_stage_load(false)
	_stage_load(true)


func _stage_load(crate: bool) -> void:
	var cargo: Node3D = (CRATE if crate else CONTAINER).instantiate()
	cargo.scale = Vector3.ONE * (0.95 if crate else 0.37)
	cargo.position = Vector3(4.75 if crate else -4.75, 1.51 if crate else 0.56, _trolley.position.z)
	add_child(cargo)
	_staged_loads[crate] = cargo


func _build_module(i: int) -> void:
	var key := MODULES[i]
	var at := (_anchors[key] as Node3D).position
	var housing := Vector3(2.55, 2.2, 1.9) if i == 2 else Vector3(2.15, 2.05, 1.65)
	_block(self, housing, at - Vector3.BACK * (housing.z * 0.5 + 0.06), DARK)
	_block(self, Vector3(1.62, 1.29, 0.13), at, STEEL)
	for rivet in [-1, 1]:
		_block(self, Vector3(0.09, 1.21, 0.13), at + Vector3(rivet * 0.71, 0, 0.09), LANES[i], true)
	var screen := _block(self, Vector3(1.07, 0.72, 0.18), at + Vector3.BACK * 0.1, OFF, true)
	screen.material_override = screen.material_override.duplicate()
	_module_lights.append(screen.material_override as StandardMaterial3D)
	var label := Label3D.new()
	label.text = NAMES[key]
	label.font_size = 48
	label.pixel_size = 0.006
	label.modulate = LANES[i]
	label.position = at + Vector3(0, -0.83, 0.25)
	add_child(label)
	var light := OmniLight3D.new()
	light.position = at + Vector3.BACK * 1.7
	light.light_color = LANES[i]
	light.light_energy = 2.1
	light.omni_range = 6.8
	add_child(light)


func _block(parent: Node3D, dimensions: Vector3, at: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var block := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	block.mesh = box
	block.position = at
	block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var key := [color, glow]
	if not _metal.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.85
		if glow:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_metal[key] = material
	block.material_override = _metal[key]
	parent.add_child(block)
	return block
