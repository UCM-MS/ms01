class_name Boss
extends Node3D
## Strážca: bojový mech z MODELS. Ruky a trup sú BossPart, zásahy počíta BossHealth.
## Kým má aspoň jednu ruku, napráhne sa a hráč musí útok odraziť príkladom. S "charge"
## v configu nabíja energetickú guľu (aj bez rúk, potom z hrude) a hráč ju musí prerušiť.
## S "phases" neútočí sám: level ho nechá nabíjať po každej vlne pavúkov (start_charge)
## a každé prerušené nabíjanie zničí celú nabíjajúcu časť, takže súboj má tri kolá.

signal part_changed(part: BossPart)
signal part_destroyed(part: BossPart)
signal parry_started(part: BossPart)
signal parry_ended(part: BossPart, success: bool)
## Začiatok smrti (zášklby a výbuchy); `defeated` príde až po nej.
signal dying
signal defeated

const EXPLOSION := preload("res://scripts/fx/explosion.gd")
const CORRUPTION: Shader = preload("res://assets/shaders/corruption.gdshader")
const BURST := preload("res://scripts/fx/glitch_burst.gd")
const TINT := Color(1.0, 0.2, 0.1)
## Modely mechov: "height" = surová výška modelu (stojí na y = 0; 0 = zmerať), "idle" = klip v pokoji.
## Mech stojí čelom k hráčovi, takže "ľavá ruka" (kláves A) je jeho pravá: tá na ľavej strane obrazovky.
## "shoulders" = kosti, ktoré zmiznú so zničenou rukou; "aim": false = zbraň už mieri dopredu, nedvíha sa;
## "names" = vlastné mená častí na štítkoch.
const MODELS := {
	"mech_type3": {"scene": "res://assets/models/mech_type3/mech_type3.glb", "height": 14.0, "idle": "Idle",
		"hands": {&"left": "Hand.R", &"right": "Hand.L", &"torso": "MechTorso"},
		"shoulders": {&"left": ["ShoulderJoint.R"], &"right": ["ShoulderJoint.L"]}},
	"iso_mech": {"scene": "res://assets/models/iso_mech/iso_mech.tscn", "height": 0.0, "idle": "idle", "aim": false,
		"names": {&"left": "ĽAVÉ DELÁ", &"right": "PRAVÉ DELÁ"},
		"hands": {&"left": "ShotgunTop_R", &"right": "ShotgunTop_L", &"torso": "Top_M"},
		"shoulders": {&"left": ["ShotgunTop_R", "ShotgunBot_R"], &"right": ["ShotgunTop_L", "ShotgunBot_L"]}},
}
const LUNGE := 0.8
## Smrť: najprv elektrické zášklby, potom výbuch, až potom výsledky.
const DEATH_GLITCH := 1.8
const DEATH_AFTER := 1.4
## Počet menších výbuchov pred veľkým.
const CHAIN := 6

var health: BossHealth
## Koľkokrát je mech väčší ako pôvodných 3,6 m; podľa toho sa posúvajú štítky, svetlo a iskry.
var size := 1.0
var parts: Dictionary = {}
var parry: BossPart = null
## Útok je nabíjanie gule (štítok píše PRERUŠ), nie úder rukou.
var charge := false
var phased := false

var _player: Node3D
var _rng: RandomNumberGenerator
var _level := 2
var _parry_level := 1
var _attack_every := 8.0
## Čas na prerušenie útoku ako násobok Settings.approach_time.
var _parry_time := 1.0 / 3.0
## Ruka, ktorá práve útočí (jej štítok level počas odrazu schová).
var parry_arm: StringName
var _model: Node3D
var _skeleton: Skeleton3D
var _anim: AnimationPlayer
var _hider := ArmHider.new()
var _overlay := ShaderMaterial.new()
var _timer := Timer.new()
var _anchors: Dictionary = {}
var _kind: Dictionary
var _compare := false
## "+", "−", "·", ":" = príklady na operácie (sekcie 3–6), inak krátenie / porovnávanie.
var _op := ""
var _orb: MeshInstance3D = null


func setup(config: Dictionary, player: Node3D, rng: RandomNumberGenerator) -> void:
	_player = player
	_rng = rng
	_level = _shifted(config.get("level", 2))
	_parry_level = _shifted(config.get("parry_level", 1))
	_attack_every = float(config.get("attack_every", 8.0)) * (0.75 if Settings.difficulty == Settings.Difficulty.HARD else 1.0)
	health = BossHealth.new(BossHealth.PER_PART[Settings.difficulty])
	_kind = MODELS[config.get("model", "mech_type3")]
	_compare = config.get("kind") == "compare"
	_op = config.get("kind", "") if config.get("kind", "") in OperationProblem.OPS else ""
	charge = config.get("charge", false)
	phased = config.get("phases", false)
	_parry_time = float(config.get("charge_time", _parry_time))
	_model = load(_kind["scene"]).instantiate()
	size = float(config.get("height", 3.6)) / 3.6
	add_child(_model)
	_model.scale = Vector3.ONE * size * 3.6 / _raw_height()
	_overlay.shader = CORRUPTION
	_overlay.set_shader_parameter("tint", TINT)
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = _overlay
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	_skeleton.add_child(_hider)
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	_anim.get_animation(_kind["idle"]).loop_mode = Animation.LOOP_LINEAR
	for key: StringName in _kind["hands"]:
		var anchor := BoneAttachment3D.new()
		anchor.bone_name = _kind["hands"][key]
		_skeleton.add_child(anchor)
		_anchors[key] = anchor
		parts[key] = _make_part(key, _problem(_level))
		if config.has("carry") and key != &"torso":  # žeriav: v každej ruke kontajner
			var crate: Node3D = load(config["carry"]).instantiate()
			anchor.add_child(crate)
			crate.scale = Vector3.ONE * 0.12 * size / _model.scale.x  # kontajner asi 1/3 výšky strážcu
	var light := OmniLight3D.new()
	light.light_color = TINT.lerp(Color.WHITE, 0.45)
	light.light_energy = 2.4
	light.omni_range = 9.0 * size
	light.position = Vector3(0, 2.4, 2.4) * size
	add_child(light)


func _ready() -> void:
	var target := _player.global_position
	target.y = global_position.y
	look_at(target, Vector3.UP, true)
	_anim.play(_kind["idle"])
	_timer.wait_time = _attack_every
	_timer.timeout.connect(_attack)
	add_child(_timer)
	if not phased:
		_timer.start()


func _process(_delta: float) -> void:
	if parry != null and parry.deadline <= 0.0:
		_end_parry(false)


## Správna odpoveď (alebo UCM Blaster) na niektorej časti.
func on_part_hit(part: BossPart, big: bool) -> void:
	_burst(part.body_position(), big)
	if part.part == &"parry":
		if not phased:
			_end_parry(true)
			return
		# Prerušené nabíjanie zničí celú nabíjajúcu časť; zničenie ruky (alebo smrť) ukončí aj odraz.
		var smashed: BossPart = parts[parry_arm]
		for i in health.get(parry_arm):
			if smashed.is_active() and not health.dead():
				on_part_hit(smashed, true)
		if parry != null:
			_end_parry(true)
		return
	health.hit(part.part)
	_flash()
	if health.dead():
		_die()
		return
	if health.alive(part.part):
		part.problem = _problem(_level)
		part_changed.emit(part)
		return
	# Ruka padla: zmizne celá vetva kostí a trup stratí N životov.
	for bone: String in _kind["shoulders"][part.part]:
		_hider.hidden.append(_skeleton.find_bone(bone))
	_burst(part.body_position(), true)
	part.finish()
	part_destroyed.emit(part)
	part_changed.emit(parts[&"torso"])
	if parry != null and parry_arm == part.part:
		_end_parry(true)


## Mená častí na štítkoch, ak model nemá ruky (napr. delá); inak BossPart.NAMES.
func part_names() -> Dictionary:
	return _kind.get("names", {})


func chest_position() -> Vector3:
	return _anchors[&"torso"].global_position


## Fázy: level spustí nabíjanie, keď hráč zlikviduje vlnu pavúkov.
func start_charge() -> void:
	_attack()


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
		if not charge:
			return
		arms.append(&"torso")  # bez rúk nabíja z hrude
	parry_arm = arms[_rng.randi() % arms.size()]
	if parry_arm != &"torso" and _kind.get("aim", true):
		_hider.aim_bone = _skeleton.find_bone(_kind["shoulders"][parry_arm][0])
		_set_aim(1.0, 0.35)
	parry = _make_part(&"parry", _problem(_parry_level), _anchors[parry_arm])
	parry.deadline = Settings.approach_time * _parry_time
	if charge:
		_start_orb(_anchors[parry_arm], parry.deadline)
	parry_started.emit(parry)


func _end_parry(success: bool) -> void:
	var done := parry
	parry = null
	done.finish()
	_set_aim(0.0, 0.4)
	if _orb != null:
		_end_orb(success)
	if not success:
		# Úder: mech sa vrhne k hráčovi a späť.
		var home := position
		var reach := (_player.global_position - global_position) * Vector3(1, 0, 1)
		var tween := create_tween()
		tween.tween_property(self, "position", home + reach.normalized() * LUNGE, 0.12)
		tween.tween_property(self, "position", home, 0.3)
	if not phased:
		_timer.start()  # ďalší útok až o celý interval
	parry_ended.emit(done, success)
	done.queue_free()


func _die() -> void:
	if parry != null:
		_end_parry(true)
	_timer.stop()
	dying.emit()
	for part: BossPart in parts.values():
		part.finish()
		part_destroyed.emit(part)  # štítky zmiznú hneď, nie až po výbuchu
	# Elektrické zášklby: mech sa trhá, bliká a sršia z neho iskry.
	var chest := chest_position()
	var home := position
	_anim.speed_scale = 0.0
	_overlay.set_shader_parameter("strength", 0.5)
	var height := size * 3.6
	var end := Time.get_ticks_msec() + int(DEATH_GLITCH * 1000)
	var pops := 0
	while Time.get_ticks_msec() < end:
		position = home + Vector3(_rng.randf_range(-0.12, 0.12), 0, _rng.randf_range(-0.12, 0.12)) * size
		_overlay.set_shader_parameter("flash", _rng.randf_range(0.2, 1.0))
		var spark := BURST.new()
		spark.count = 10
		spark.power = 0.7
		get_parent().add_child(spark)
		spark.global_position = chest + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1.2, 0.8), _rng.randf_range(-0.6, 0.6)) * size
		Audio.sfx("spark", _rng.randf_range(0.8, 1.3))
		pops += 1
		if pops % 3 == 0:  # malé výbuchy medzi iskrami
			_boom("air", _body_point(height), height * 0.04, "explosion_small_01" if pops % 6 == 0 else "")
		await get_tree().create_timer(_rng.randf_range(0.08, 0.2), false).timeout
	position = home
	# Reťaz výbuchov po celom tele, potom veľký výbuch a mech zmizne.
	for i in CHAIN:
		_boom("air", _body_point(height), height * 0.1, ["explosion_medium_01", "explosion_medium_02", "explosion_large_01"][i % 3])
		await get_tree().create_timer(0.2, false).timeout
	_boom("nuke", global_position, height * 0.15, "explosion_boss")
	_boom("air", chest, height * 0.25, "explosion_large_02")
	for i in 3:
		_boom("air", _body_point(height), height * 0.15, "")
	_burst(chest, true)
	visible = false  # aj so svetlom
	for i in 2:  # dozvuky
		await get_tree().create_timer(0.3, false).timeout
		_boom("air", _body_point(height), height * 0.15, "explosion_large_01")
	await get_tree().create_timer(0.3, false).timeout
	Audio.sfx("explosion_debris")
	await get_tree().create_timer(DEATH_AFTER, false).timeout
	defeated.emit()


## Náhodný bod na tele mecha, kúsok pred ním (k hráčovi), aby výbuch nezakryl model.
func _body_point(height: float) -> Vector3:
	var toward := (_player.global_position - global_position) * Vector3(1, 0, 1)
	var side := toward.normalized().cross(Vector3.UP)
	return global_position + side * _rng.randf_range(-0.3, 0.3) * height \
		+ Vector3.UP * _rng.randf_range(0.25, 0.9) * height + toward.normalized() * 0.2 * height


## `scale_by`: zväčšenie efektu z ExplosionFXFree (1 = ohnivá guľa asi 4 m).
func _boom(kind: String, at: Vector3, scale_by: float, sound: String) -> void:
	var blast := EXPLOSION.new()
	blast.kind = kind
	blast.size = scale_by
	blast.sound = sound
	get_parent().add_child(blast)
	blast.global_position = at


func _set_aim(value: float, seconds: float) -> void:
	create_tween().tween_property(_hider, "aim", value, seconds)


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


## Po zlej odpovedi: vysvetlenie prezradilo výsledok, časť dostane nový príklad.
func reroll(part: BossPart) -> void:
	part.problem = _problem(_level)
	part_changed.emit(part)


func _problem(level: int) -> SimplifyProblem:
	if _op != "":
		return OperationProblem.make(_op, level, _rng)
	return CompareProblem.make(level, _rng) if _compare else SimplifyProblem.generate(level, _rng)


## Surová výška modelu: z MODELS, alebo (0) zmeraná z obalu sietí.
func _raw_height() -> float:
	if _kind["height"] > 0.0:
		return _kind["height"]
	var top := -INF
	var bottom := INF
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		# Boss ešte nie je v strome: transformácia od modelu po sieť ručne cez rodičov.
		var local := Transform3D()
		var node: Node = mesh
		while node != _model:
			local = (node as Node3D).transform * local
			node = node.get_parent()
		var box := local * mesh.get_aabb()
		top = maxf(top, box.end.y)
		bottom = minf(bottom, box.position.y)
	return maxf(top - bottom, 0.001)


## Nabíjanie: energetická guľa v ruke rastie, kým hráč útok nepreruší alebo nevyprší čas.
func _start_orb(anchor: Node3D, seconds: float) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.55, 0.9, 1.0)
	_orb = MeshInstance3D.new()
	_orb.mesh = mesh
	_orb.material_override = mat
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.4, 0.8, 1.0)
	glow.omni_range = 6.0 * size
	_orb.add_child(glow)
	anchor.add_child(_orb)
	_orb.scale = Vector3.ONE * 0.05
	var tween := _orb.create_tween().set_parallel()
	tween.tween_property(_orb, "scale", Vector3.ONE * 0.9 * size, seconds)
	tween.tween_property(glow, "light_energy", 6.0, seconds).from(0.5)
	Audio.sfx("ult_charge", 0.7)


## Prerušené: guľa sa rozpadne v iskrách. Nestihol: guľa vyletí na hráča a vybuchne.
func _end_orb(interrupted: bool) -> void:
	var orb := _orb
	_orb = null
	var at := orb.global_position
	orb.reparent(get_parent())
	orb.global_position = at
	if interrupted:
		_burst(at, true)
		Audio.sfx("enemy_break")
		orb.queue_free()
		return
	var hit := _player.global_position + Vector3.UP * 1.2 + (global_position - _player.global_position).normalized() * 1.5
	var tween := orb.create_tween()
	tween.tween_property(orb, "global_position", hit, 0.18)
	tween.tween_callback(func() -> void:
		_boom("air", hit, 0.25, "explosion_small_01")
		orb.queue_free())


func _shifted(level: int) -> int:
	return clampi(level + Settings.MATH_SHIFT[Settings.difficulty], 0, SimplifyProblem.LEVELS.size() - 1)
