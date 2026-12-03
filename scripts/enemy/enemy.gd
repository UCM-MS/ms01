class_name Enemy
extends Node3D
## Poškodená opravárska jednotka. Je to ten istý model ako hlavný robot, len s
## prekryvom "korupcie". Ide k hráčovi a čas cesty určuje Settings.approach_time.

signal touched(enemy: Enemy)
signal destroyed(enemy: Enemy)
## Nákladný robot ("drop" v configu): hráč nestihol odpovedať počas nabíjania, kontajner padá na R-7.
signal cargo_dropped(enemy: Enemy)

enum State { SPAWN, WALK, GONE }

const ROBOT: PackedScene = preload("res://assets/models/robot.glb")
const CORRUPTION: Shader = preload("res://assets/shaders/corruption.gdshader")
const BURST := preload("res://scripts/fx/glitch_burst.gd")
const EXPLOSION := preload("res://scripts/fx/explosion.gd")
const ZAP: Texture2D = preload("res://assets/vfx/pixelfx/zap_hit.png")
## Ako dlho robota prepaľuje elektrina, kým vybuchne.
const ZAP_TIME := 0.45
## Model robota je vysoký 1 jednotku a stred má v strede tela.
const MODEL_HEIGHT := 1.0
const REACH := 2.2

var problem: SimplifyProblem
var show_hint := false
var spawn_entry: Dictionary = {}
## Obvod: koľko príkladov ešte treba vyriešiť, kým je opravený.
var hits_left := 1
## Násobok rýchlosti zo zastávky (útočníci pri obvode idú pomaly).
var speed_scale := 1.0
var height := 1.7
## Nabíjanie zhodenia nákladu: zostávajúce sekundy, -1 = nenabíja.
var charge := -1.0
## Zásobovač: cieľ cesty (prielez), kam odváža zásoby; INF = ide k hráčovi.
var haul_to := Vector3.INF
var moving_allowed: Callable
var route := PackedVector3Array()

var _player: Node3D
var _speed := 0.5
var _state := State.SPAWN
var _time := 0.0
var _model: Node3D
var _overlay := ShaderMaterial.new()
var _light: OmniLight3D
var _tint := Color(1.0, 0.1, 0.65)
var _config: Dictionary = {}
## Animácia vlastného modelu (napr. pavúk); null = hlavný robot s kývaním v kóde.
var _anim: AnimationPlayer = null
## Vnútorný model z configu (napr. poistková skriňa s dielmi na opravu).
var _inner: Node3D = null
## Výška modelu v pokoji (kývanie pri chôdzi okolo nej): hlavný robot má stred v strede tela, vlastné modely nohy na zemi.
var _base_y := 0.0
## Kontajner, ktorý nesie nákladný robot nad hlavou.
var _cargo: Node3D = null
var _drop_wait := 0.0
## Červený kruh na podlahe pred R-7: sem spadne kontajner, ak hráč neodpovie včas.
var _mark: MeshInstance3D = null
## Zásobovač: blikajúci kruh na prieleze, kam letí.
var _exit_ring: MeshInstance3D = null
var _recovery := 0.0
var _routed := false


func setup(new_problem: SimplifyProblem, config: Dictionary, player: Node3D, hint: bool) -> void:
	problem = new_problem
	_player = player
	show_hint = hint
	height = config.get("height", 1.7)
	var rgb: Array = config.get("tint", [1.0, 0.1, 0.65])
	_tint = Color(rgb[0], rgb[1], rgb[2])
	_config = config


func _ready() -> void:
	if _config.has("model"):
		_add_custom_model()
	else:
		_model = ROBOT.instantiate()
		_model.scale = Vector3.ONE * height / MODEL_HEIGHT
		_model.position.y = height * 0.5
		add_child(_model)
	_base_y = _model.position.y
	_overlay.shader = CORRUPTION
	_overlay.set_shader_parameter("tint", _tint)
	for mesh in _model.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_overlay = _overlay
	# Svetlo pred robotom: nasvieti ho farbou poškodenia a zároveň zafarbí okolie
	_light = OmniLight3D.new()
	_light.light_color = _tint.lerp(Color.WHITE, 0.45)
	_light.light_energy = 2.4
	_light.omni_range = 5.0
	_light.position = Vector3(0, height * 0.6, 1.3)
	add_child(_light)
	if is_repair():  # pokazený diel: slabý prekryv a teplé svetlo, aby boli vidieť diely aj popáleniny
		_light.light_color = Color(1.0, 0.8, 0.6)
		_light.light_energy = 1.4
		_overlay.set_shader_parameter("tear", 0.0)
		_overlay.set_shader_parameter("strength", 0.04)
	# Rýchlosť tak, aby k hráčovi došiel presne za nastavený čas (meteorit letí aj nahor/nadol)
	var distance := (_eye() - global_position).length() - REACH if is_meteor() else _flat_distance() - REACH
	if is_hauler():
		distance = (haul_to - global_position).length()
	_routed = not route.is_empty()
	if _routed:
		distance = remaining_distance() - (0.0 if is_hauler() else REACH)
	_speed = maxf(distance, 0.5) / Settings.approach_time * float(_config.get("speed", 1.0)) * speed_scale
	_face_player()
	_materialize()
	if _config.has("drop"):
		_drop_wait = float(_config["drop"]["every"])
		_cargo = load(_config["drop"]["model"]).instantiate()
		_cargo.scale = Vector3.ONE * 0.16  # kontajner 10 × 4 m → asi 1,6 m nad hlavou
		_cargo.position.y = height - 0.04
		_cargo.rotation_degrees.y = 90.0
		add_child(_cargo)
	if is_hauler():
		_add_haul()


## Model z configu ("model"): zmenší sa na výšku `height`, nohy na zemi, "turn" ho otočí čelom k hráčovi.
func _add_custom_model() -> void:
	_model = Node3D.new()
	add_child(_model)
	var inner: Node3D = load(_config["model"]).instantiate()
	_inner = inner
	if "cables" in inner:  # diera v trupe alebo uzol: toľko káblov, koľko príkladov
		inner.cables = hits_left
		inner.hole = _config.get("hole", true)
	_model.add_child(inner)
	inner.rotation_degrees.y = float(_config.get("turn", 0.0))
	var skin: StandardMaterial3D = null
	if _config.has("texture"):  # GLB bez materiálu: pixelový atlas zvonka
		skin = StandardMaterial3D.new()
		skin.albedo_texture = load(_config["texture"])
		skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in inner.find_children("*", "MeshInstance3D", true, false):
		if skin != null:
			mesh.material_override = skin
		var bounds := (_model.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		box = bounds if first else box.merge(bounds)
		first = false
	# "scale" v configu: model má už správnu veľkosť (diera v trupe s káblami visiacimi pod zem).
	var factor: float = float(_config["scale"]) if _config.has("scale") else height / maxf(box.size.y, 0.001)
	inner.scale = Vector3.ONE * factor
	# Meteorit sa točí okolo stredu, ostatné modely stoja nohami na zemi.
	inner.position = -Vector3(box.get_center().x, box.get_center().y if is_meteor() else box.position.y, box.get_center().z) * factor
	if is_meteor():
		_model.position.y = height * 0.5
	var players := inner.find_children("*", "AnimationPlayer", true, false)
	var walk: String = _config.get("walk", "Walk")
	if not players.is_empty() and (players[0] as AnimationPlayer).has_animation(walk):
		_anim = players[0]
		_anim.get_animation(walk).loop_mode = Animation.LOOP_LINEAR
		_anim.speed_scale = float(_config.get("speed", 1.0))
		_anim.play(walk)


## Meteorit ("fly"): letí cez dieru v trupe priamo na hlavu R-7, zostrelí ho len nová zbraň.
func is_meteor() -> bool:
	return _config.get("fly", false)


## Zásobovač ("to" v zázname vlny): letí s nákladom k prielezu; kto ho nezastaví včas, príde o zásoby aj článok.
func is_hauler() -> bool:
	return haul_to != Vector3.INF


## Bedňa v klepetách a kruh na prieleze, kam ju zásobovač odnáša.
func _add_haul() -> void:
	var crate: Node3D = load(_config.get("carry", "res://assets/models/containers/blue_container.tscn")).instantiate()
	crate.scale = Vector3.ONE * 0.09
	crate.position = Vector3(0, height * 0.72, -height * 0.3)  # na chrbte za hlavou
	add_child(crate)
	_exit_ring = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.03
	_exit_ring.mesh = disc
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_exit_ring.material_override = mat
	get_parent().add_child(_exit_ring)
	_exit_ring.global_position = haul_to + Vector3.UP * 0.03


func _clear_marks() -> void:
	_show_mark(false)
	if _exit_ring != null:
		_exit_ring.queue_free()
		_exit_ring = null


## Pokazený diel lode ("repair"): stojí, iskrí a správna odpoveď ho opraví namiesto výbuchu.
func is_repair() -> bool:
	return _config.get("repair", false)


func _eye() -> Vector3:
	return _player.global_position + Vector3.UP * PlayerRig.EYE_HEIGHT


func head_position() -> Vector3:
	return global_position + Vector3.UP * (height + (1.1 if _cargo != null else 0.2))  # štítok nad kontajnerom, nie cez neho


func body_position() -> Vector3:
	return global_position + Vector3.UP * (height * (0.72 if is_repair() else 0.55))


## 0 = ďaleko, 1 = o chvíľu dotyk: posledné ~4 s cesty (pre výstražnú šípku a blikanie štítku).
func danger() -> float:
	if _state != State.WALK or is_repair() or Settings.student:
		return 0.0
	if charge >= 0.0:  # nabíja zhodenie nákladu: o chvíľu príde o článok
		return clampf(1.0 - charge / float(_config["drop"]["time"]), 0.0, 1.0)
	if _routed:
		var reach := REACH if not is_hauler() and route.size() == 1 else 0.0
		return clampf(1.0 - (remaining_distance() - reach) / _speed / 4.0, 0.0, 1.0)
	var to := (_eye() if is_meteor() else (haul_to if is_hauler() else _player.global_position)) - global_position
	if not is_meteor():
		to.y = 0.0
	return clampf(1.0 - (to.length() - (0.0 if is_hauler() else REACH)) / _speed / 4.0, 0.0, 1.0)


func remaining_distance() -> float:
	var at := global_position
	var distance := 0.0
	for point in route:
		distance += at.distance_to(point)
		at = point
	return distance if _routed else global_position.distance_to(haul_to)


func recover_from_contact(retreat: Vector3, waypoints: PackedVector3Array) -> void:
	_state = State.WALK
	_recovery = 4.0
	route = waypoints
	create_tween().tween_property(self, "global_position", retreat, 0.22)


func is_active() -> bool:
	return _state != State.GONE


## Nákladný robot: počká "every" s, potom "time" s nabíja (kontajner sa dvíha a trasie); kto neodpovie, dostane náklad.
func _tick_drop(delta: float) -> void:
	if Settings.student:
		return
	if charge < 0.0:
		_drop_wait -= delta
		_cargo.position = Vector3(0, height - 0.04, 0)
		if _drop_wait <= 0.0:
			charge = float(_config["drop"]["time"])
			Audio.sfx("ult_charge", 0.6)
		return
	charge -= delta
	_cargo.position = Vector3(randf_range(-0.04, 0.04), height - 0.04 + 0.5 * (1.0 - charge / float(_config["drop"]["time"])), 0)
	_show_mark(true)
	if charge <= 0.0:
		charge = -1.0
		_drop_wait = float(_config["drop"]["every"])
		_show_mark(false)
		cargo_dropped.emit(self)


## Kruh pod miestom dopadu (pred R-7, ako v TutorialLevel._on_cargo_dropped), bliká čoraz rýchlejšie.
func _show_mark(on: bool) -> void:
	if not on:
		if _mark != null:
			_mark.queue_free()
			_mark = null
		return
	if _mark == null:
		_mark = MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 1.1
		disc.bottom_radius = 1.1
		disc.height = 0.03
		_mark.mesh = disc
		var red := StandardMaterial3D.new()
		red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mark.material_override = red
		get_parent().add_child(_mark)
	_mark.global_position = _player.global_position - _player.global_basis.z * 1.6 + Vector3.UP * 0.03
	var left := charge / float(_config["drop"]["time"])
	(_mark.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.15, 0.1, 0.35 + 0.35 * absf(sin(_time * lerpf(14.0, 4.0, left))))


## Zásah správnou odpoveďou alebo UCM Blasterom.
func destroy(big := false) -> void:
	if _state == State.GONE:
		return
	_state = State.GONE
	destroyed.emit(self)
	_clear_marks()
	if is_repair():
		_repaired()
		return
	# Najprv ho prepáli elektrina: zášklby, blikanie a výboje po tele, potom výbuch.
	Audio.sfx("bzzt", randf_range(0.9, 1.15))
	var home := _model.position
	var shock := create_tween()
	for i in int(ZAP_TIME / 0.05):
		shock.tween_callback(func() -> void:
			_model.position = home + Vector3(randf_range(-0.05, 0.05), randf_range(0.0, 0.04), randf_range(-0.05, 0.05))
			_overlay.set_shader_parameter("flash", randf_range(0.3, 1.0))
			_light.light_color = Color(0.6, 0.85, 1.0)
			_light.light_energy = randf_range(1.0, 4.0))
		shock.tween_interval(0.05)
	for i in 4:
		get_tree().create_timer(i * 0.1, false).timeout.connect(_zap)
	shock.tween_callback(_explode.bind(big))


## Výboj z pixelfx (lightning/zap-hit) na náhodnom mieste tela.
func _zap() -> void:
	if not is_inside_tree():
		return
	var sprite := Sprite3D.new()
	sprite.texture = ZAP
	sprite.hframes = 5
	sprite.vframes = 6
	sprite.pixel_size = 0.016
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.shaded = false
	sprite.no_depth_test = false
	sprite.flip_h = randf() < 0.5
	sprite.modulate = Color(1.6, 1.8, 2.0)
	get_parent().add_child(sprite)
	sprite.global_position = body_position() + Vector3(randf_range(-0.3, 0.3), randf_range(-0.4, 0.4), randf_range(-0.3, 0.3))
	var tween := sprite.create_tween()
	tween.tween_property(sprite, "frame", 27, 0.9).from(0)
	tween.tween_callback(sprite.queue_free)


func _explode(big: bool) -> void:
	var burst := BURST.new()
	burst.power = 1.8 if big else 1.0
	burst.count = 44 if big else 26
	get_parent().add_child(burst)
	burst.global_position = body_position()
	var boom := EXPLOSION.new()
	boom.size = 0.35 if big else 0.22
	boom.sound = "explosion_small_01" if big else ""
	get_parent().add_child(boom)
	boom.global_position = body_position()
	_overlay.set_shader_parameter("flash", 1.0)
	var tween := create_tween()
	tween.tween_property(_model, "scale:y", 0.01, 0.18)
	tween.parallel().tween_property(_light, "light_energy", 0.0, 0.18)
	tween.tween_callback(queue_free)


func config() -> Dictionary:
	return _config


## Poistková skriňa: opraví sa ďalší diel (poistka, kábel alebo gombík).
func _fix_part() -> void:
	if _inner != null and _inner.has_method("fix_next"):
		_inner.fix_next()


## Vyriešený jeden z príkladov obvodu: iskra, záblesk a nový príklad.
func fix_step(new_problem: SimplifyProblem) -> void:
	problem = new_problem
	if _config.has("drop"):  # zásah preruší nabíjanie a odloží ďalšie
		charge = -1.0
		_show_mark(false)
		_drop_wait = float(_config["drop"]["every"])
	_fix_part()
	_zap()
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void: _overlay.set_shader_parameter("flash", v), 0.8, 0.0, 0.3)


## Opravený diel: posledná iskra, poškodenie zmizne a svetlo sa zmení na zelené. Diel zostane stáť.
func _repaired() -> void:
	_fix_part()
	_zap()
	_overlay.set_shader_parameter("flash", 1.0)
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void: _overlay.set_shader_parameter("flash", v), 1.0, 0.0, 0.4)
	tween.parallel().tween_method(func(v: float) -> void: _overlay.set_shader_parameter("strength", v), 0.04, 0.0, 0.4)
	tween.parallel().tween_property(_light, "light_color", Color(0.3, 1.0, 0.5), 0.4)


## Nepriateľ sa dotkol hráča: zmizne v glitchi a level pošle nového.
func glitch_away() -> void:
	_state = State.GONE
	_clear_marks()
	_overlay.set_shader_parameter("strength", 1.2)
	var tween := create_tween()
	for i in 4:
		tween.tween_callback(func() -> void: _model.visible = not _model.visible).set_delay(0.06)
	tween.tween_property(_model, "scale", Vector3(_model.scale.x * 1.4, 0.01, _model.scale.z), 0.12)
	tween.tween_callback(queue_free)


func _process(delta: float) -> void:
	_time += delta
	if _state != State.WALK:
		return
	if is_repair():
		if fmod(_time, 1.3) < delta:  # pokazený diel iskrí
			_zap()
			Audio.sfx("spark", randf_range(0.8, 1.2))
		return
	_recovery = maxf(0.0, _recovery - delta)
	if Settings.student or _recovery > 0.0 or (moving_allowed.is_valid() and not moving_allowed.call()):
		if _anim != null:
			_anim.pause()
		return
	if _anim != null and not _anim.is_playing():
		_anim.play()
	if _cargo != null:
		_tick_drop(delta)
		if moving_allowed.is_valid() and not moving_allowed.call():
			return
	if is_meteor():
		var to_eye := _eye() - global_position
		_model.rotate(Vector3(1, 0.6, 0.2).normalized(), delta * 1.5)
		if to_eye.length() <= REACH:
			_state = State.GONE
			touched.emit(self)
			return
		global_position += to_eye.normalized() * _speed * delta
		return
	var destination := haul_to if is_hauler() else _player.global_position
	if _routed:
		destination = route[0]
	var to_player := destination - global_position
	to_player.y = 0.0
	if _exit_ring != null:  # kruh na prieleze bliká tým rýchlejšie, čím je zásobovač bližšie
		(_exit_ring.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.75, 0.1, 0.3 + 0.4 * absf(sin(_time * lerpf(10.0, 3.0, minf(to_player.length() / 8.0, 1.0)))))
	if _routed and route.size() > 1 and to_player.length() <= 0.01:
		route.remove_at(0)
		return
	if (not _routed or route.size() == 1) and to_player.length() <= (0.3 if is_hauler() else REACH):
		_state = State.GONE
		touched.emit(self)
		return
	global_position += to_player.normalized() * minf(_speed * delta, to_player.length())
	if to_player.length_squared() > 0.0001:
		look_at(global_position + to_player, Vector3.UP, true)
	if _anim != null:
		return  # vlastný model kráča svojou animáciou
	# Krok robota: kývanie zo strany na stranu a poskakovanie
	var step := _time * 5.0
	_model.rotation.z = sin(step) * 0.07
	_model.position.y = _base_y + absf(sin(step)) * 0.05
	if fmod(_time, 3.0) < delta:
		_model.position.x = randf_range(-0.08, 0.08)
	elif fmod(_time, 3.0) > 0.1:
		_model.position.x = 0.0


func _face_player() -> void:
	var target := haul_to if is_hauler() else _player.global_position
	target.y = global_position.y
	if global_position.distance_to(target) > 0.01:
		look_at(target, Vector3.UP, true)


func _flat_distance() -> float:
	var a := Vector2(global_position.x, global_position.z)
	var b := Vector2(_player.global_position.x, _player.global_position.z)
	return a.distance_to(b)


func _materialize() -> void:
	var full := _model.scale
	_model.scale = Vector3(full.x * 1.6, full.y * 0.01, full.z)
	_overlay.set_shader_parameter("flash", 0.8)
	var tween := create_tween()
	tween.tween_property(_model, "scale", full, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_method(func(v: float) -> void: _overlay.set_shader_parameter("flash", v), 0.8, 0.0, 0.5)
	tween.tween_callback(func() -> void:
		if _state == State.SPAWN:
			_state = State.WALK)
