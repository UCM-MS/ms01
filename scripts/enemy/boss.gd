class_name Boss
extends Node3D
## Strážca hangára: veľký mech z balíka LIFTLINE. Ruky a trup sú BossPart, zásahy počíta
## BossHealth. Kým má aspoň jednu ruku, napráhne sa a hráč musí útok odraziť skrátením zlomku.

signal part_changed(part: BossPart)
signal part_destroyed(part: BossPart)
signal parry_started(part: BossPart)
signal parry_ended(part: BossPart, success: bool)
signal defeated

const MECH: PackedScene = preload("res://assets/models/liftline/frame_heavy.glb")
const CORRUPTION: Shader = preload("res://assets/shaders/corruption.gdshader")
const BURST := preload("res://scripts/fx/glitch_burst.gd")
## Model stojí na y = 0 a je vysoký 10,53 jednotky.
const MODEL_HEIGHT := 10.53
const TINT := Color(1.0, 0.2, 0.1)
## Mech stojí čelom k hráčovi, takže "ľavá ruka" (kláves A) je jeho pravá: tá na ľavej strane obrazovky.
const HANDS := {&"left": "RightHand", &"right": "LeftHand", &"torso": "Chest"}
const SHOULDERS := {&"left": "RightShoulder", &"right": "LeftShoulder"}
const LUNGE := 0.8

var health: BossHealth
var parts: Dictionary = {}
var parry: BossPart = null

var _player: Node3D
var _rng: RandomNumberGenerator
var _level := 2
var _parry_level := 1
var _attack_every := 8.0
var _parry_arm: StringName
var _model: Node3D
var _skeleton: Skeleton3D
var _anim: AnimationPlayer
var _hider := ArmHider.new()
var _overlay := ShaderMaterial.new()
var _timer := Timer.new()
var _anchors: Dictionary = {}


func setup(config: Dictionary, player: Node3D, rng: RandomNumberGenerator) -> void:
	_player = player
	_rng = rng
	_level = _shifted(config.get("level", 2))
	_parry_level = _shifted(config.get("parry_level", 1))
	_attack_every = float(config.get("attack_every", 8.0)) * (0.75 if Settings.difficulty == Settings.Difficulty.HARD else 1.0)
	health = BossHealth.new(BossHealth.PER_PART[Settings.difficulty])
	_model = MECH.instantiate()
	_model.scale = Vector3.ONE * float(config.get("height", 3.6)) / MODEL_HEIGHT
	add_child(_model)
	_overlay.shader = CORRUPTION
	_overlay.set_shader_parameter("tint", TINT)
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = _overlay
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	_skeleton.add_child(_hider)
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	for clip in ["idle", "ready"]:
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for key: StringName in HANDS:
		var anchor := BoneAttachment3D.new()
		anchor.bone_name = HANDS[key]
		_skeleton.add_child(anchor)
		_anchors[key] = anchor
		parts[key] = _make_part(key, SimplifyProblem.generate(_level, _rng))
	var light := OmniLight3D.new()
	light.light_color = TINT.lerp(Color.WHITE, 0.45)
	light.light_energy = 2.4
	light.omni_range = 9.0
	light.position = Vector3(0, 2.4, 2.4)
	add_child(light)


func _ready() -> void:
	var target := _player.global_position
	target.y = global_position.y
	look_at(target, Vector3.UP, true)
	_anim.play("idle")
	_timer.wait_time = _attack_every
	_timer.timeout.connect(_attack)
	add_child(_timer)
	_timer.start()


func _process(_delta: float) -> void:
	if parry != null and parry.deadline <= 0.0:
		_end_parry(false)


## Správna odpoveď (alebo UCM Blaster) na niektorej časti.
func on_part_hit(part: BossPart, big: bool) -> void:
	_burst(part.body_position(), big)
	if part.part == &"parry":
		_end_parry(true)
		return
	health.hit(part.part)
	_flash()
	if health.dead():
		_die()
		return
	if health.alive(part.part):
		part.problem = SimplifyProblem.generate(_level, _rng)
		part_changed.emit(part)
		return
	# Ruka padla: zmizne celá vetva kostí a trup stratí N životov.
	_hider.hidden.append(_skeleton.find_bone(SHOULDERS[part.part]))
	_burst(part.body_position(), true)
	part.finish()
	part_destroyed.emit(part)
	part_changed.emit(parts[&"torso"])
	if parry != null and _parry_arm == part.part:
		_end_parry(true)


func chest_position() -> Vector3:
	return _anchors[&"torso"].global_position


## Zlá odpoveď na odraz: útok prejde hneď.
func fail_parry() -> void:
	if parry != null:
		_end_parry(false)


func _attack() -> void:
	if parry != null or health.dead():
		return
	var arms: Array[StringName] = []
	for arm: StringName in [&"left", &"right"]:
		if health.alive(arm):
			arms.append(arm)
	if arms.is_empty():
		return
	_parry_arm = arms[_rng.randi() % arms.size()]
	_anim.play("aim")
	parry = _make_part(&"parry", SimplifyProblem.generate(_parry_level, _rng), _anchors[_parry_arm])
	parry.deadline = Settings.approach_time / 3.0
	parry_started.emit(parry)


func _end_parry(success: bool) -> void:
	var done := parry
	parry = null
	done.finish()
	if success:
		_anim.play("ready")
		_anim.queue("idle")
	else:
		# Úder: mech sa vrhne k hráčovi a späť.
		var home := position
		var reach := (_player.global_position - global_position) * Vector3(1, 0, 1)
		var tween := create_tween()
		tween.tween_property(self, "position", home + reach.normalized() * LUNGE, 0.12)
		tween.tween_property(self, "position", home, 0.3)
		_anim.play("idle")
	_timer.start()  # ďalší útok až o celý interval
	parry_ended.emit(done, success)
	done.queue_free()


func _die() -> void:
	if parry != null:
		_end_parry(true)
	_timer.stop()
	for part: BossPart in parts.values():
		part.finish()
	_burst(parts[&"torso"].body_position(), true)
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void: _overlay.set_shader_parameter("flash", v), 1.0, 0.0, 0.6)
	tween.parallel().tween_property(_model, "scale:y", 0.0, 0.6).set_delay(0.3)
	defeated.emit()


func _make_part(key: StringName, problem: SimplifyProblem, anchor: Node3D = null) -> BossPart:
	var part := BossPart.new()
	part.part = key
	part.boss = self
	part.anchor = anchor if anchor != null else _anchors[key]
	part.problem = problem
	part.height = 3.0
	add_child(part)
	return part


func _burst(at: Vector3, big: bool) -> void:
	var burst := BURST.new()
	burst.power = 1.8 if big else 1.0
	burst.count = 44 if big else 26
	get_parent().add_child(burst)
	burst.global_position = at


func _flash() -> void:
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void: _overlay.set_shader_parameter("flash", v), 0.9, 0.0, 0.3)


func _shifted(level: int) -> int:
	return clampi(level + Settings.MATH_SHIFT[Settings.difficulty], 0, SimplifyProblem.LEVELS.size() - 1)
