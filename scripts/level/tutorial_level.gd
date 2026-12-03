class_name TutorialLevel
extends Node
## Priebeh tutoriálu podľa analýzy (kap. 3 a 7):
## úvod s príkladmi -> zastávky s vlnami nepriateľov -> hráč ide ďalej až po ich porážke.
## 3 články batérie; chyba alebo dotyk nepriateľa uberie článok. Kto sa dotkne, zmizne
## a príde nový nepriateľ s novým príkladom. 3 správne za sebou nabijú UCM Blaster.

const ENEMY_SCENE: PackedScene = preload("res://scenes/enemy/enemy.tscn")
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const MAX_CELLS := 3
const ULT_STREAK := 3
const REPLACE_DELAY := 1.2
## Tajný kód: zničí aktuálny cieľ, akoby bola odpoveď správna (na testovanie a prezentáciu).
const SECRET_CODE := "4477"
## Ako dlho výťah klesá, kým sa ukáže hodnotenie.
const LIFT_TIME := 2.6
const PARRY_GRACE_MS := 500
const GRADES := ["S", "A", "B", "C", "D"]
## Najmenšie skóre (v %) pre S, A, B a C; menej je D.
const GRADE_LIMITS := [100.0, 80.0, 65.0, 50.0]
## Binárne hlášky robota (analýza, kap. 1). 101 = 5 je easter egg.
const BINARY_LINES := ["one zero one", "zero one one zero", "one zero one ... to je 5", "one one one one"]

@export_file("*.json") var level_path := "res://data/tutorial_1.json"

## Kontrolný bod pri strážcovi: "Skúsiť znova" po prehre v súboji začne od zastávky so strážcom.
## Drží sa len v pamäti hry, kľúč je level_path, hodnota index zastávky.
static var _resume := {}
## Cesta zvolená na rozcestí pred kontrolným bodom (kľúč level_path, hodnota index cesty), aby ju "Skúsiť znova" vložilo späť.
static var _resume_path := {}

var stats := RunStats.new()
var target: Enemy = null

var _data: Dictionary
var _stops: Array = []
var _stop := -1
var _wave := -1
var _pending := 0
var _alive: Array[Enemy] = []
var _cells := MAX_CELLS
var _total := 0
var _defeated := 0
var _ult_charge := 0
var _ult_busy := false
## Záber nárazu beží; Enter/medzerník ho zrýchli (preskočí) cez Engine.time_scale.
var _impact_playing := false
var _leaving := false
var _riding := false
var _finished := false
var _rng := RandomNumberGenerator.new()
var _boss: Boss = null
var _boss_config: Dictionary = {}
var _return_target: Enemy = null
var _parry_since := 0
## Rozcestie: cesty zastávky s "choice", zvýraznená cesta a zvolená obtiažnosť ("" = level bez rozcestia).
var _choices: Array = []
var _aimed := -1
var _choice_since := 0
var path_tier := ""
var _par_time := 60.0
var _path_index := -1
## Posledná zastávka s kontrolným bodom ("checkpoint" v zastávke alebo v jej oprave); -1 = žiadna.
var _checkpoint := -1
## Pavúky počas súboja so strážcom (config "spiders").
var _spider_timer: Timer = null
## Animovaný koniec levelu (kamera zvonka); null, kým sa nezačne.
var outro: Outro = null
## Oprava reaktora (sekcia 3): config zastávky "reactor", počet opravených dielov a časovač útokov cez dieru.
var _reactor: Dictionary = {}
var _repaired := 0
var _reactor_timer: Timer = null
## Opravy pri obvodoch: koľko príkladov je už vyriešených a koľko ich treba ("hits" na diel).
var _fixes := 0
var _fixes_total := 0
var _circuits_done := 0
var _attacks := 0
## Pohľad zhora pri oprave diery: kamera nad R-7 (jeho telo je vtedy vidieť), s blížiacim sa útočníkom stúpa.
var _top_view := false
var _holes := {}  # config obvodu -> diera na trupe, kým ju nezačne opravovať
var _r7_body: Node3D = null
var _circuit_since := 0
var _base_fov := 74.0
## Sekcia 3: siréna po náraze meteoritu; plazmová puška ležiaca na zemi, kým ju R-7 nezdvihne.
var _siren: AudioStreamPlayer = null
var _gun_pickup: Node3D = null
## Vzduch a drobné úlomky, ktoré to ťahá k diere v trupe ("suction"); zastavia sa, keď sa diera zacelí.
var _suction: Array[CPUParticles3D] = []
## Kamera vesmíru v plnom rozlíšení (len levely s "sky").
var _space_camera: Camera3D = null

@onready var view: SubViewportContainer = %GameView
@onready var builder: LevelBuilder = %LevelBuilder
@onready var rig: PlayerRig = %PlayerRig
@onready var enemies_root: Node3D = %Enemies
@onready var hud: Hud = %HUD


func _ready() -> void:
	_rng.randomize()
	_data = JSON.parse_string(FileAccess.get_file_as_string(level_path))
	_stops = _data["stops"].duplicate()  # rozcestie do nich vloží zvolenú cestu
	_par_time = float(_data.get("par_time", 60))
	builder.build(_data)
	var resume: int = _resume.get(level_path, 0)
	var resume_path: int = _resume_path.get(level_path, -1)
	_resume.clear()
	_resume_path.clear()
	if resume_path >= 0:  # kontrolný bod za rozcestím: zvolená cesta sa vloží späť
		var fork := _stops.find_custom(func(s: Dictionary) -> bool: return s.has("choice"))
		if fork >= 0 and fork < resume:
			_insert_path(fork, resume_path)
	_stop = resume - 1  # _next_stop pôjde rovno na zastávku kontrolného bodu
	rig.global_position = builder.to_world(_data["start"] if resume == 0 else _stops[resume - 1]["path"][-1])
	rig.face(builder.to_world(_stops[resume]["look"], 1.6))
	rig.arrived.connect(_on_arrived)
	_total = 0  # aj so zastávkami cesty vloženými pri návrate na kontrolný bod
	for stop: Dictionary in _stops:
		_total += _count(stop)

	hud.camera = rig.camera
	hud.answer_submitted.connect(_on_answer)
	hud.next_target.connect(_cycle_target)
	hud.ult_requested.connect(_fire_ult)
	hud.meltdown.melted.connect(_on_meltdown)
	hud.intro_done.connect(_begin)
	hud.retry_pressed.connect(func() -> void:
		save_checkpoint()
		Settings.go_to(scene_file_path))
	hud.menu_pressed.connect(func() -> void: Settings.go_to(MENU_SCENE))
	hud.continue_pressed.connect(func() -> void: Settings.go_to(Campaign.HOMEBASE))
	hud.set_cells(_cells)
	hud.set_ult_charge(0, ULT_STREAK)
	_update_objective()
	hud.show_intro(_data["intro"])
	Audio.music(_data.get("music", "section_1"))
	_base_fov = rig.camera.fov
	_setup_space()
	if _data.has("alarm") and not _data.has("impact"):  # po náraze sa siréna zapne až v _begin
		_start_alarm(_data["alarm"])
	if _data.has("suction"):
		_start_suction(_data["suction"])
	_circuits_done = _stops.slice(0, resume).filter(func(s: Dictionary) -> bool: return s.has("circuit")).size()
	for stop: Dictionary in _stops.slice(resume):
		if stop.has("pickup"):
			_place_gun(stop["pickup"])
		if stop.has("circuit"):
			_place_hole(stop)
		for choice: Dictionary in stop.get("choice", []):
			for branch: Dictionary in choice["stops"]:
				if branch.has("circuit"):
					_place_hole(branch)
	for stop: Dictionary in _stops.slice(0, resume):  # štít nahodený pred kontrolným bodom
		if stop.get("circuit", {}).has("seal"):
			_seal(stop["circuit"]["seal"], 0.0)


## Diery v trupe sú na lodi od začiatku levelu; pri oprave ich nahradí opravovaný diel na tom istom mieste.
func _place_hole(stop: Dictionary) -> void:
	var spot: Dictionary = stop["circuit"]["repairs"][0]
	var config: Dictionary = _data["enemies"][spot["type"]]
	var hole: Node3D = load(config["model"]).instantiate()
	if "cables" in hole:  # pred pridaním do scény: _ready podľa toho postaví káble
		hole.cables = int(spot.get("hits", HullBreach.CABLES))
		hole.hole = config.get("hole", true)
	enemies_root.add_child(hole)
	var size := float(config.get("scale", 1.0))
	hole.scale = Vector3.ONE * size
	var low := 0.0  # ako Enemy: najnižší bod modelu na trupe
	for mesh: MeshInstance3D in hole.find_children("*", "MeshInstance3D", true, false):
		low = minf(low, ((hole.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()).position.y)
	hole.global_position = builder.to_world(spot["at"], float(spot.get("y", 0.0))) + Vector3.UP * -low * size
	var stand := builder.to_world(stop["path"][-1])  # odtiaľ ho R-7 opravuje, Enemy sa otočí rovnako
	stand.y = hole.global_position.y
	hole.look_at(stand, Vector3.UP, true)
	hole.rotate_object_local(Vector3.UP, deg_to_rad(float(config.get("turn", 0.0))))  # káble vedú k R-7, zhora sú zvislé
	_holes[stop["circuit"]] = hole


## "Skúsiť znova": level začne od zastávky strážcu alebo posledného kontrolného bodu, so zvolenou cestou.
func save_checkpoint() -> void:
	if _boss != null:
		_resume[level_path] = _stop
	elif _checkpoint >= 0:
		_resume[level_path] = _checkpoint
	if _resume.has(level_path) and _path_index >= 0:
		_resume_path[level_path] = _path_index


func _begin() -> void:
	if _data.has("impact") and _stop < 0:  # z kontrolného bodu bez úvodného záberu
		await _impact_scene()
	if _data.has("airlock") and _stop < 0:
		await _airlock(true)
	stats.start()
	if Campaign.god_mode:
		_set_ult_charge(ULT_STREAK)
	if _data.has("alarm") and _data.has("impact"):  # po náraze; bez nárazu sa zapla už v _ready
		_start_alarm(_data["alarm"])
	if _data.has("impact"):
		await _impact(_data["impact"])
	hud.log_line(_data.get("boot_line", "systém spustený"))
	_next_stop()


# ---------------------------------------------------------------- Sekcia 3: náraz, siréna, zbraň

## Záber zvonka pred levelom: meteorit narazí do lode (ImpactScene), potom späť do hlavy R-7.
func _impact_scene() -> void:
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 1)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fade)
	var scene := ImpactScene.new()
	builder.add_child(scene)
	hud.log_line("Enter = preskočiť", Color(0.6, 0.65, 0.7))
	_impact_playing = true
	hud.set_cinematic(true)
	await scene.play(fade, func(line: String) -> void: hud.log_line(line, Color(1.0, 0.4, 0.35)))
	_impact_playing = false
	hud.set_cinematic(false)
	Engine.time_scale = 1.0
	scene.queue_free()
	rig.camera.current = true
	await create_tween().tween_property(fade, "color:a", 0.0, 0.4).finished
	fade.queue_free()


## Záber zvonka na prielez v trupe (AirlockScene): R-7 ním vyjde na trup (`out`), alebo sa vráti do lode a level skončí.
func _airlock(out: bool) -> void:
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 1.0 if out else 0.0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fade)
	var config: Dictionary = _data["airlock"]
	var scene := AirlockScene.new()
	builder.add_child(scene)
	scene.global_position = builder.to_world(config["out" if out else "in"])
	hud.log_line("Enter = preskočiť", Color(0.6, 0.65, 0.7))
	_impact_playing = true
	hud.set_cinematic(true)
	var since := Time.get_ticks_msec()
	await scene.play(out, rig, fade, config["say_out" if out else "say_in"], func(line: String) -> void:
		hud.log_line(line)
		Audio.sfx("voice"))
	_impact_playing = false
	Engine.time_scale = 1.0
	hud.set_cinematic(false)
	if not out:
		stats.skip(Time.get_ticks_msec() - since)  # záber sa do času nepočíta
		_finish(true)
		return
	rig.camera.current = true
	fade.queue_free()


## Náraz meteoritu na začiatku levelu: otras, výbuch, glitch obrazu a hlášky lode.
func _impact(lines: Array) -> void:
	Audio.sfx("explosion_large_01")
	_glitch_screen()
	var tween := create_tween()
	tween.tween_method(rig.rumble, 0.4, 0.05, 1.6)
	for line: String in lines:
		hud.log_line(line, Color(1.0, 0.4, 0.35))
		await get_tree().create_timer(1.0, false).timeout


## Červené otáčajúce sa majáky a tichá siréna v slučke (loď ide na záložnom systéme).
func _start_alarm(config: Dictionary) -> void:
	for cell: Array in config.get("sirens", []):
		var lamp := MeshInstance3D.new()
		lamp.mesh = SphereMesh.new()
		lamp.mesh.radius = 0.18
		lamp.mesh.height = 0.36
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var tint := Color(config.get("color", "ff1a0d"))  # "color": iná farba majákov (sekcia 4: jantárová, tyrkysová)
		glow.albedo_color = tint
		lamp.material_override = glow
		# Na najbližšej stene, najviac 4 m vysoko a pod stropom; predtým visela vo vzduchu uprostred miestnosti.
		var height := minf(4.0, builder.ceiling_height(cell) - 0.4)
		lamp.position = builder.to_world(builder.wall_point(cell), float(config.get("y", height)))
		builder.add_child(lamp)
		var light := OmniLight3D.new()
		light.light_color = tint
		light.omni_range = builder.cell_size * 2.5
		lamp.add_child(light)
		var pulse := light.create_tween().set_loops()
		pulse.tween_property(light, "light_energy", 3.0, 0.6).from(0.2).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(light, "light_energy", 0.2, 0.6).set_trans(Tween.TRANS_SINE)
	if not config.get("sound", true):  # len svetlá, bez sirény
		return
	_siren = AudioStreamPlayer.new()
	_siren.stream = load("res://audio/sfx/siren.wav")
	_siren.bus = &"Efekty"
	_siren.volume_db = float(config.get("volume_db", -8.0))
	_siren.finished.connect(_siren.play)
	add_child(_siren)
	_siren.play()


## Diera v trupe nasáva vzduch: prach a obláčiky z miestnosti ("from" = obdĺžnik buniek) letia
## zrýchľujúc k diere ("to", výška "y"), medzi nimi kúsky plechu a papiera.
func _start_suction(config: Dictionary) -> void:
	var a := builder.to_world(config["from"][0])
	var b := builder.to_world(config["from"][1])
	var center := (a + b) / 2.0 + Vector3.UP * 1.5
	var hole := builder.to_world(config["to"], float(config.get("y", 3.0)))
	var pull := (hole - center).normalized()
	for kind in 2:  # 0 = vzduch (obláčiky), 1 = úlomky
		var flow := CPUParticles3D.new()
		flow.amount = 90 if kind == 0 else 24
		flow.lifetime = 2.2
		flow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		flow.emission_box_extents = Vector3(absf(b.x - a.x) / 2.0, 1.5, absf(b.z - a.z) / 2.0)
		flow.direction = pull
		flow.spread = 10.0
		flow.initial_velocity_min = 2.0
		flow.initial_velocity_max = 4.0
		flow.gravity = pull * 9.0
		flow.scale_amount_min = 0.5
		flow.scale_amount_max = 1.3
		var mesh: PrimitiveMesh = QuadMesh.new() if kind == 0 else BoxMesh.new()
		var mat := StandardMaterial3D.new()
		if kind == 0:
			(mesh as QuadMesh).size = Vector2(0.25, 0.25)
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			mat.vertex_color_use_as_albedo = true
			var fade := Gradient.new()
			fade.set_color(0, Color(0.85, 0.9, 1.0, 0.0))
			fade.add_point(0.3, Color(0.85, 0.9, 1.0, 0.45))
			fade.set_color(1, Color(0.85, 0.9, 1.0, 0.0))
			flow.color_ramp = fade
		else:
			(mesh as BoxMesh).size = Vector3(0.12, 0.02, 0.08)
			mat.albedo_color = Color(0.45, 0.45, 0.5)
			flow.angular_velocity_min = -360.0
			flow.angular_velocity_max = 360.0
			flow.particle_flag_rotate_y = true
		mesh.material = mat
		flow.mesh = mesh
		flow.position = center
		builder.add_child(flow)
		_suction.append(flow)


## Plazmová puška leží na zemi a pomaly sa točí, kým ju R-7 nezdvihne.
func _place_gun(config: Dictionary) -> void:
	_gun_pickup = PlayerRig.make_meteor_gun(0.9)
	_gun_pickup.position = builder.to_world(config["at"], 1.0)
	builder.add_child(_gun_pickup)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.65, 0.25)
	light.light_energy = 2.0
	light.omni_range = 3.0
	_gun_pickup.add_child(light)
	_gun_pickup.create_tween().set_loops().tween_property(_gun_pickup, "rotation:y", TAU, 3.0).from(0.0)


## R-7 zdvihne pušku: priletí k nemu, zmizne a hráč dostane hlášku o novej zbrani.
func _pick_up_gun(config: Dictionary) -> void:
	if _gun_pickup == null:
		return
	var tween := create_tween()
	tween.tween_property(_gun_pickup, "global_position", rig.camera.global_position, 0.5).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(_gun_pickup, "scale", Vector3.ONE * 0.05, 0.5)
	await tween.finished
	_gun_pickup.queue_free()
	_gun_pickup = null
	Audio.sfx("ult_ready")
	hud.log_line(config.get("say", "plazmová puška získaná"), Color(1.0, 0.75, 0.3))
	rig.set_meteor_mode(true)
	await get_tree().create_timer(1.2, false).timeout
	rig.set_meteor_mode(false)


## Vesmír levelu: obloha zo skyboxu ("sky"), bez hmly ("fog": false) a ďalší dohľad kamery ("camera_far").
## Vesmír v plnom rozlíšení: obloha, videá čiernych dier a planéty sa kreslia v samostatnom viewporte za
## pixelovým obrazom levelu, ktorý má priehľadné pozadie. Kamera vesmíru kopíruje aktívnu kameru levelu.
func _add_space_layer(env: Environment) -> void:
	var low := view.get_node("SubViewport") as SubViewport
	low.transparent_bg = true
	env.background_mode = Environment.BG_CLEAR_COLOR
	var layer := SubViewportContainer.new()
	layer.stretch = true
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var port := SubViewport.new()
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	layer.add_child(port)
	add_child(layer)
	move_child(layer, view.get_index())  # za pixelový obraz
	var sky_env := Environment.new()
	sky_env.background_mode = Environment.BG_SKY
	sky_env.sky = env.sky
	sky_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky_env.ambient_light_color = Color.WHITE
	var world_env := WorldEnvironment.new()
	world_env.environment = sky_env
	port.add_child(world_env)
	_space_camera = Camera3D.new()
	port.add_child(_space_camera)
	_space_camera.current = true
	for node in builder.space_nodes:
		node.reparent(port)
	RenderingServer.frame_pre_draw.connect(_sync_space_camera)  # až po pohybe všetkých kamier v snímke


## Vesmír ide s kamerou, ktorá je práve aktívna (aj záber zvonka a koniec levelu).
func _sync_space_camera() -> void:
	var eye := (view.get_node("SubViewport") as SubViewport).get_camera_3d()
	if eye != null:
		_space_camera.global_transform = eye.global_transform
		_space_camera.fov = eye.fov
		_space_camera.far = maxf(eye.far, 3000.0)  # planéty a čierna diera sú stovky metrov za oknom


func _setup_space() -> void:
	var env: Environment = ($GameView/SubViewport/WorldEnvironment as WorldEnvironment).environment
	if _data.has("sky"):
		(env.sky.sky_material as PanoramaSkyMaterial).panorama = load(_data["sky"])
		_add_space_layer(env)
	if not _data.get("fog", true):
		env.fog_enabled = false
	rig.camera.far = float(_data.get("camera_far", rig.camera.far))
	# Ruky R-7 na vlastnej vrstve: v pohľade zhora ich kamera nekreslí.
	for arm: Node3D in [rig.right_arm, rig.left_arm, rig.meteor_arm]:
		for mesh: VisualInstance3D in arm.find_children("*", "VisualInstance3D", true, false):
			mesh.layers = 2


func _process(delta: float) -> void:
	if builder.has_hull():  # na lodi sa R-7 aj roboty držia povrchu trupu
		if rig.is_walking:
			rig.global_position.y = builder.hull_height(rig.global_position)
		for enemy in _alive:
			if enemy.is_active() and not enemy.is_meteor() and not enemy.is_repair():
				enemy.global_position.y = builder.hull_height(enemy.global_position)
	if not _choices.is_empty():
		_aim_choice()
		return
	if target != null and is_instance_valid(target) and target.is_active():
		rig.look_point = target.body_position()
	_update_top_view(delta)  # až po cieli: v pohľade zhora sa záber stočí aj k útočníkovi


func _exit_tree() -> void:
	Engine.time_scale = 1.0  # odchod počas zrýchleného záberu nárazu
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _count(stop: Dictionary) -> int:
	var count := 0
	for wave: Array in stop.get("waves", []):
		count += wave.size()
	return count


# ---------------------------------------------------------------- Rozcestie

## Zastávka s "choice": R-7 sa voľne rozhliada (myš, šípky) a klikne alebo stlačí Enter na tabuľu cesty.
func _start_choice(choices: Array) -> void:
	_choices = choices
	_choice_since = Time.get_ticks_msec()
	var boards: Array = []
	for choice: Dictionary in choices:
		var enemies := 0
		var holes := 0
		for stop: Dictionary in choice["stops"]:
			enemies += _count(stop)
			holes += 1 if stop.has("circuit") else 0
		var stops: int = choice["stops"].size()
		var info := "%d %s" % [stops, "zastávka" if stops == 1 else ("zastávky" if stops < 5 else "zastávok")]
		if enemies > 0:
			info += " · %d robotov" % enemies
		if holes > 0:
			info += " · %d %s v trupe" % [holes, "diera" if holes == 1 else ("diery" if holes < 5 else "dier")]
		boards.append({"point": builder.to_world(choice["sign"], 1.6), "title": choice["title"], "info": info})
	hud.show_paths(boards)
	hud.log_line(_stops[_stop].get("choice_say", "rozcestie · rozhliadni sa myšou a klikni na cestu"), Color(1.0, 0.85, 0.4))
	# Najprv sa R-7 otočí k oknu (look zastávky), až potom sa uvoľní pohľad.
	await get_tree().create_timer(1.0, false).timeout
	if not _choices.is_empty():
		rig.look_point = null
		rig.free_look = true


## Cesta, na ktorú mieri stred obrazovky (do 14°), sa zvýrazní.
func _aim_choice() -> void:
	if not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var forward := -rig.camera.global_basis.z
	var best := -1
	var best_dot := cos(deg_to_rad(14.0))
	for i in _choices.size():
		var to_board := (builder.to_world(_choices[i]["sign"], 1.6) - rig.camera.global_position).normalized()
		if forward.dot(to_board) > best_dot:
			best = i
			best_dot = forward.dot(to_board)
	if best != _aimed:
		_aimed = best
		hud.highlight_path(best)
		if best >= 0:
			Audio.sfx("ui_move")


func _input(event: InputEvent) -> void:
	if _choices.is_empty() or get_tree().paused or _aimed < 0:
		return
	var click: bool = event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	var enter: bool = event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER]
	if click or enter:
		get_viewport().set_input_as_handled()
		choose_path(_aimed)


## Vloží zastávky cesty `index` za rozcestie `fork`; každá cesta má vlastný časový limit.
func _insert_path(fork: int, index: int) -> void:
	var choice: Dictionary = _stops[fork]["choice"][index]
	_path_index = index
	path_tier = choice.get("tier", "")
	_par_time = float(choice.get("par_time", _par_time))
	var at := fork + 1
	for stop: Dictionary in choice["stops"]:
		_stops.insert(at, stop)
		_total += _count(stop)
		at += 1


func choose_path(index: int) -> void:
	var choice: Dictionary = _choices[index]
	_choices = []
	_aimed = -1
	stats.skip(Time.get_ticks_msec() - _choice_since)  # rozhliadanie sa do času nepočíta
	rig.free_look = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.hide_paths()
	Audio.sfx("ui_select")
	_insert_path(_stop, index)
	_update_objective()
	hud.log_line(choice.get("say", "cesta zvolená"))
	Audio.sfx("voice")
	_next_wave()


# ---------------------------------------------------------------- Odpovede

func _on_answer(text: String) -> void:
	if _finished or get_tree().paused or _ult_busy or target == null or not target.is_active():
		return
	# Odpoveď tesne po začiatku alebo konci odrazu patrila predchádzajúcemu cieľu.
	if _boss != null and Time.get_ticks_msec() - _parry_since < PARRY_GRACE_MS:
		return
	var problem := target.problem
	if Campaign.god_mode and text.strip_edges() == SECRET_CODE:  # len testovací kód (godmode), inak by sa dalo prejsť bez počítania
		_correct()
		return
	match problem.check(text):
		SimplifyProblem.Result.CORRECT:
			_correct()
		SimplifyProblem.Result.NOT_REDUCED:
			hud.clear_answer()
			hud.show_notice("SKORO", "Hodnota sedí, ale %s sa dá ešte krátiť. Skús to znova." % text.strip_edges())
		SimplifyProblem.Result.FORMAT:
			hud.show_notice("NEPLATNÝ ZÁPIS", problem.format_hint())
		SimplifyProblem.Result.WRONG:
			_wrong(problem)


func _correct() -> void:
	stats.record(true)
	Audio.sfx("shot")
	Audio.sfx("correct")
	rig.fire_at(target.body_position())
	hud.show_correct()
	_hit(target)
	_set_ult_charge(_ult_charge + 1)
	if _rng.randf() < 0.2:
		hud.log_line(BINARY_LINES[_rng.randi() % BINARY_LINES.size()], Color(0.7, 0.7, 1.0))


func _wrong(problem: SimplifyProblem) -> void:
	stats.record(false)
	stats.mistakes.append(problem.summary())
	Audio.sfx("bzzt")
	_glitch_screen()
	hud.show_error("%s\n%s" % [problem.summary(), problem.explanation()])  # zadanie hore: štítok už ukazuje nový príklad
	_set_ult_charge(0)
	if _boss != null and target == _boss.parry:
		_boss.fail_parry()  # úder strážcu vezme článok, druhý by bol navyše
		return
	_lose_cell()
	# Vysvetlenie prezradí výsledok: nepriateľ dostane nový príklad rovnakej úrovne, aby dieťa postup
	# skúsilo samo a neopisovalo (a pri kolese neskúšalo všetky možnosti postupne).
	if _finished or target == null or not target.is_active():
		return
	if target is BossPart:
		_boss.reroll(target as BossPart)  # štítok postaví _on_boss_part_changed
	else:
		target.problem = _problem(target.config(), target.spawn_entry)
		hud.remove_tag(target)
		hud.add_tag(target)
		hud.set_target(target)
	hud.log_line("nový príklad · použi rovnaký postup", Color(1.0, 0.85, 0.4))


func _lose_cell() -> void:
	if Campaign.god_mode:
		rig.take_hit()
		return
	_cells -= 1
	hud.set_cells(_cells, true)
	Audio.sfx("spark")
	rig.take_hit()
	if _cells <= 0:
		_finish(false)


func _glitch_screen() -> void:
	var mat := view.material as ShaderMaterial
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void: mat.set_shader_parameter("glitch", v), 1.0, 0.0, 0.6)


# ---------------------------------------------------------------- UCM Blaster

func _set_ult_charge(value: int) -> void:
	_ult_charge = ULT_STREAK if Campaign.god_mode else clampi(value, 0, ULT_STREAK)
	hud.set_ult_charge(_ult_charge, ULT_STREAK)
	var ready := _ult_charge >= ULT_STREAK
	if ready and not rig.left_arm.visible:
		Audio.sfx("ult_ready")
		hud.log_line("UCM Blaster 9000 nabitý · stlač Q", Color(0.4, 0.9, 1.0))
	rig.set_ult_ready(ready)


func _fire_ult() -> void:
	if _ult_charge < ULT_STREAK or _ult_busy or _finished or target == null or not target.is_active():
		return
	_ult_busy = true
	var victim := target
	Audio.sfx("ult_charge")
	await rig.fire_ult(victim.body_position())
	Audio.sfx("ult_blast")
	stats.ult_kills += 1
	if is_instance_valid(victim) and victim.is_active():
		_hit(victim, true)
	_set_ult_charge(0)
	_ult_busy = false


# ---------------------------------------------------------------- Postup levelom

func _next_stop() -> void:
	_stop += 1
	_wave = -1
	if _stop >= _stops.size():
		if not _data.has("exit"):
			_victory()
			return
		_leaving = true
		if _data.has("exit_say"):
			hud.log_line(_data["exit_say"])
			Audio.sfx("voice")
		rig.walk_path(_cells_to_points(_data["exit"]))
		return
	if _stops[_stop].has("go_say"):
		hud.log_line(_stops[_stop]["go_say"])
		Audio.sfx("voice")
	if _stops[_stop].get("open_door", false):
		Audio.sfx("door")
		await builder.set_door_open(true).finished
	rig.walk_path(_cells_to_points(_stops[_stop]["path"]))


func _on_arrived() -> void:
	if _leaving:
		if _data.has("elevator"):
			_ride_elevator()
		elif _data.has("airlock"):
			_airlock(false)
		else:
			_victory()
		return
	var stop: Dictionary = _stops[_stop]
	rig.look_point = builder.to_world(stop["look"], 1.4)
	if stop.has("say"):
		hud.log_line(stop["say"])
		Audio.sfx("voice")
	if stop.get("open_door", false):
		Audio.sfx("door", 0.85)
		builder.set_door_open(false)  # dvere sa za hráčom zavrú
	var repair: Dictionary = stop.get("reactor", stop.get("circuit", {}))
	if stop.get("checkpoint", false) or repair.get("checkpoint", false):
		_checkpoint = _stop
		if repair.is_empty():
			hud.log_line("kontrolný bod uložený", Color(0.4, 0.9, 1.0))
	if stop.has("pickup"):
		await _pick_up_gun(stop["pickup"])
	if stop.has("boss"):
		_start_boss(stop["boss"])
		return
	if stop.has("reactor") or stop.has("circuit"):
		_start_reactor(stop.get("reactor", stop.get("circuit")))
		return
	if stop.has("choice"):
		_start_choice(stop["choice"])
		return
	_next_wave()


# ---------------------------------------------------------------- Boss

## Súboj so strážcom: časti bossa sú v `_alive` ako nepriatelia, A/W/D vyberie časť.
func _start_boss(config: Dictionary) -> void:
	_boss_config = config
	Audio.music("boss")
	hud.log_line("kontrolný bod uložený · batéria nabitá", Color(0.4, 0.9, 1.0))
	_cells = MAX_CELLS
	hud.set_cells(_cells)
	_boss = Boss.new()
	_boss.setup(config, rig, _rng)
	_boss.position = builder.to_world(config["at"])
	enemies_root.add_child(_boss)
	_boss.part_changed.connect(_on_boss_part_changed)
	_boss.part_destroyed.connect(_on_boss_part_destroyed)
	_boss.parry_started.connect(_on_parry_started)
	_boss.parry_ended.connect(_on_parry_ended)
	_boss.defeated.connect(_on_boss_defeated)
	_boss.dying.connect(func() -> void:
		_start_outro().boss_death(_boss, Boss.DEATH_GLITCH + Boss.CHAIN * 0.2 + Boss.DEATH_AFTER + 1.2))
	for part: BossPart in _boss.parts.values():
		if not _boss.phased:  # vo fázach sú časti len ukazovateľ životov, cieľom sú pavúky a nabíjanie
			_alive.append(part)
		hud.add_tag(part)
	if not _boss.phased:
		_select(_boss.parts[&"torso"])
	_update_objective()
	if _boss.phased:
		get_tree().create_timer(float(config["spiders"].get("first", 3.0)), false).timeout.connect(_spider_wave)
	elif config.has("spiders"):
		var spiders: Dictionary = config["spiders"]
		_spider_timer = Timer.new()
		_spider_timer.wait_time = float(spiders.get("every", 8.0))
		_spider_timer.timeout.connect(_spawn_spider)
		add_child(_spider_timer)
		# Prvý pavúk až po "first" sekundách, aby si hráč najprv všimol strážcu.
		get_tree().create_timer(float(spiders.get("first", 6.0)), false).timeout.connect(func() -> void:
			if _spider_timer != null:
				_spawn_spider()
				_spider_timer.start())


## Ďalší pavúk na náhodnom vchode, kým ich nie je naraz "max".
func _spawn_spider() -> void:
	if _finished or _boss == null or _boss.health.dead():
		return
	var spiders: Dictionary = _boss_config["spiders"]
	var count := _alive.filter(func(e: Enemy) -> bool: return not e is BossPart).size() + _pending
	if count >= int(spiders.get("max", 3)):
		return
	var spots: Array = spiders["at"]
	_pending += 1
	_spawn({"type": spiders["type"], "at": spots[_rng.randi() % spots.size()]})


## Fázy: vlna pavúkov na rôznych vchodoch; keď zmizne posledný, strážca začne nabíjať.
func _spider_wave() -> void:
	if _finished or _boss == null or _boss.health.dead():
		return
	var spiders: Dictionary = _boss_config["spiders"]
	var spots: Array = spiders["at"].duplicate()
	spots.shuffle()
	var count: int = int(spiders.get("count", 3)) + (1 if Settings.difficulty == Settings.Difficulty.HARD else 0)
	hud.log_line(_boss_config.get("wave_say", "pavúky! zlikviduj ich"), Color(1.0, 0.45, 0.45))
	for i in count:
		_pending += 1
		var entry := {"type": spiders["type"], "at": spots[i % spots.size()]}
		get_tree().create_timer(i * float(spiders.get("gap", 1.5)), false).timeout.connect(_spawn.bind(entry))


## Fázy: pavúk zmizol (zničený alebo dotykom); po poslednom z vlny začne nabíjanie.
func _check_spiders_done() -> void:
	if _finished or _boss == null or not _boss.phased or _boss.health.dead() or _boss.parry != null:
		return
	if _pending == 0 and _alive.all(func(e: Enemy) -> bool: return e is BossPart):
		get_tree().create_timer(1.0, false).timeout.connect(func() -> void:
			if not _finished and not _boss.health.dead() and _boss.parry == null:
				_boss.start_charge())


## Strážca padol: pavúky prestanú chodiť a tie, čo zostali, zmiznú v glitchi.
func _on_boss_part_destroyed(part: BossPart) -> void:
	_forget(part)
	_update_objective()  # ruka padla: batéria strážcu klesne o N článkov
	if not _boss.health.dead() or not _boss_config.has("spiders"):
		return
	if _spider_timer != null:
		_spider_timer.stop()
		_spider_timer = null
	for enemy in _alive.duplicate():
		if not enemy is BossPart:
			enemy.glitch_away()
			_forget(enemy)


func _unhandled_input(event: InputEvent) -> void:
	if _impact_playing and event.is_action_pressed(&"ui_accept"):
		Engine.time_scale = 8.0
		get_viewport().set_input_as_handled()
		return
	if _boss == null or _finished or get_tree().paused or not event is InputEventKey or not event.pressed or event.echo:
		return
	if (event as InputEventKey).physical_keycode == KEY_S and _boss_config.has("spiders"):
		var spider := _nearest(true)
		if spider != null:
			_select(spider)
		get_viewport().set_input_as_handled()
		return
	var keys := {KEY_A: &"left", KEY_W: &"torso", KEY_D: &"right"}
	var part: StringName = keys.get((event as InputEventKey).physical_keycode, &"")
	if part != &"" and not _boss.phased and _boss.health.alive(part):
		_select(_boss.parts[part])
		get_viewport().set_input_as_handled()


## Nový príklad alebo iné životy: štítok sa postaví znova.
func _on_boss_part_changed(part: BossPart) -> void:
	hud.remove_tag(part)
	if _boss.parry == null or part != _boss.parts[_boss.parry_arm]:  # útočiaca ruka má štítok skrytý
		hud.add_tag(part)
	hud.set_target(target)
	_update_objective()


func _on_parry_started(part: BossPart) -> void:
	_return_target = target
	_parry_since = Time.get_ticks_msec()
	_alive.append(part)
	hud.remove_tag(_boss.parts[_boss.parry_arm])  # odraz má štítok na jej mieste
	hud.add_tag(part)
	_select(part)
	hud.clear_answer()
	Audio.sfx("enemy_glitch")
	hud.log_line(_boss_config.get("attack_say", "útok strážcu! skráť zlomok a odraz ho"), Color(1.0, 0.45, 0.45))


func _on_parry_ended(part: BossPart, success: bool) -> void:
	_alive.erase(part)
	hud.remove_tag(part)
	var arm: BossPart = _boss.parts[_boss.parry_arm]
	if arm.is_active():
		hud.add_tag(arm)
	hud.clear_answer()
	_parry_since = Time.get_ticks_msec()
	var back := _return_target
	if back == null or not is_instance_valid(back) or not back.is_active():
		back = _nearest()
	_select(back)
	if _boss.phased and not _boss.health.dead():
		get_tree().create_timer(2.0, false).timeout.connect(_spider_wave)  # ďalšie kolo
	if success:
		hud.log_line(_boss_config.get("stop_say", "útok odrazený"), Color(0.4, 0.9, 1.0))
		return
	_glitch_screen()
	if _boss_config.has("carry"):  # žeriav: neodrazený útok = kontajner na R-7
		_drop_crate(_boss_config["carry"], 0.22)
	hud.log_line(_boss_config.get("hit_say", "úder strážcu! článok batérie stratený"), Color(1.0, 0.45, 0.45))
	_lose_cell()


func _on_boss_defeated() -> void:
	_update_objective()
	if _boss_config.has("win_say"):
		hud.log_line(_boss_config["win_say"])
		Audio.sfx("voice")
	for part in _alive.duplicate():
		_forget(part)
	_finish(true)


# ---------------------------------------------------------------- Reaktor (boss sekcie 3)

## Oprava centrálneho reaktora: diely na reaktore sa opravujú jeden po druhom ("repairs" pozícií,
## "count" opráv), zatiaľ čo cez dieru v trupe chodia roboty a meteority ("attackers", každých "every" s).
## Bez "hole" je to obvod na trupe: po oprave útoky prestanú a level pokračuje ďalšou zastávkou.
func _start_reactor(config: Dictionary) -> void:
	_reactor = config
	_repaired = 0
	_fixes = 0
	_fixes_total = 0
	for spot: Dictionary in config["repairs"].slice(0, int(config["count"])):
		_fixes_total += int(spot.get("hits", 1))
	if config.get("checkpoint", false) and config.get("refill", true):
		hud.log_line("kontrolný bod uložený · batéria nabitá", Color(0.4, 0.9, 1.0))
		_cells = MAX_CELLS
		hud.set_cells(_cells)
	elif config.get("checkpoint", false):
		hud.log_line("kontrolný bod uložený", Color(0.4, 0.9, 1.0))
	_update_objective()
	_circuit_since = Time.get_ticks_msec()
	if config.has("meltdown"):  # boss 3: časový limit, obnoví sa na kontrolnom bode
		hud.meltdown.start(float(config["meltdown"]))
		Audio.music("meltdown")
	if _holes.has(config):
		_holes[config].queue_free()
		_holes.erase(config)
	_set_top_view(config.get("top_view", false))
	_next_repair()
	_reactor_timer = Timer.new()
	_reactor_timer.wait_time = float(config.get("every", 7.0)) * (0.75 if Settings.difficulty == Settings.Difficulty.HARD else 1.0)
	_reactor_timer.timeout.connect(_reactor_attack)
	add_child(_reactor_timer)
	get_tree().create_timer(float(config.get("first", 4.0)), false).timeout.connect(func() -> void:
		if _reactor_timer != null and not _finished:
			_reactor_attack()
			_reactor_timer.start())


func _next_repair() -> void:
	if _finished:
		return
	var spots: Array = _reactor["repairs"]
	var spot: Dictionary = spots[_repaired % spots.size()]
	hud.log_line(spot.get("say", "oprav poškodený diel reaktora"), Color(1.0, 0.85, 0.4))
	_pending += 1
	_spawn({"type": spot["type"], "at": spot["at"], "y": spot.get("y", 0.0), "hits": spot.get("hits", 1)})


## Robot alebo meteorit cez dieru, kým ich nie je naraz "max" (bez opravovaného dielu).
func _reactor_attack() -> void:
	if _finished or _reactor.is_empty():
		return
	var count := _alive.filter(func(e: Enemy) -> bool: return not e.is_repair()).size()
	if count >= int(_reactor.get("max", 3)):
		return
	# Útočníci sa striedajú po rade (robot, meteorit, ...), aby prišli všetky druhy.
	var attacker: Dictionary = _reactor["attackers"][_attacks % _reactor["attackers"].size()]
	_attacks += 1
	_pending += 1
	_spawn(attacker)
	if not _reactor.has("hole"):
		hud.log_line("pozor · %s sa blíži · Tab = zameraj" % ("meteorit" if _data["enemies"][attacker["type"]].get("fly", false) else "robot"), Color(1.0, 0.45, 0.45))


func _on_reactor_repaired() -> void:
	_repaired += 1
	_update_objective()
	if _repaired < int(_reactor["count"]):
		Audio.sfx("voice")
		get_tree().create_timer(1.0, false).timeout.connect(_next_repair)
		return
	# Opravené: útoky prestanú a zvyšní nepriatelia zmiznú.
	_reactor_timer.stop()
	_reactor_timer.queue_free()
	_reactor_timer = null
	for enemy in _alive.duplicate():
		enemy.glitch_away()
		_forget(enemy)
	if _reactor.get("meltdown_stop", false):
		hud.meltdown.stop()
	elif hud.meltdown.active and _data.has("meltdown_bonus"):
		hud.meltdown.add(float(_data["meltdown_bonus"]))
		hud.log_line("chladenie · +%d s" % int(_data["meltdown_bonus"]), Color(0.4, 0.9, 1.0))
	if _reactor.has("win_say"):
		hud.log_line(_reactor["win_say"])
		Audio.sfx("voice")
	if not _reactor.has("hole"):  # obvod: pohľad späť, ďalej po trupe
		if _reactor.has("seal"):  # štíty nahodené: diera v trupe sa zacelí, ďalej len roboty
			_seal(_reactor["seal"], 2.4)
		if not _reactor.get("timed", false):  # oprava diery nemá časový limit, do známky sa nepočíta (boss áno)
			stats.skip(Time.get_ticks_msec() - _circuit_since)
		_reactor = {}
		_circuits_done += 1
		_set_top_view(false)
		_update_objective()
		get_tree().create_timer(1.0, false).timeout.connect(_next_wave)
		return
	# Reaktor: diera v trupe sa zacelí a vzduch ju prestane ťahať von.
	for flow in _suction:
		flow.emitting = false
	var hole: Dictionary = _reactor["hole"]
	await _start_outro().seal(builder.to_world(hole["at"], float(hole.get("y", 4.0))), Vector2(hole["size"][0], hole["size"][1]), float(hole.get("rot", 0.0)))
	_finish(true)


## MELTDOWN na nule: reaktor sa roztavil, level je prehratý.
func _on_meltdown() -> void:
	hud.log_line("MELTDOWN · reaktor sa roztavil", Color(1.0, 0.3, 0.2))
	hud.lose_title = "REAKTOR SA ROZTAVIL"
	_finish(false)


## Holografický štít zacelí dieru v trupe počas levelu (kamera ostáva hráčovi) a vzduch ju prestane ťahať.
func _seal(config: Dictionary, seconds: float) -> void:
	for flow in _suction:
		flow.emitting = false
	var shield := HexShield.new()
	shield.size = Vector2(config["size"][0], config["size"][1])
	builder.add_child(shield)
	shield.global_position = builder.to_world(config["at"], float(config.get("y", 4.0)))
	shield.rotation_degrees.y = float(config.get("rot", 0.0))
	if seconds > 0.0:
		Audio.sfx("ult_charge")
	shield.close(seconds)


func _next_wave() -> void:
	_wave += 1
	var waves: Array = _stops[_stop].get("waves", [])
	if _wave >= waves.size():
		rig.look_point = null
		_next_stop()
		return
	for entry: Dictionary in waves[_wave]:
		_pending += 1
		get_tree().create_timer(entry.get("delay", 0.0), false).timeout.connect(_spawn.bind(entry))


func _spawn(entry: Dictionary) -> void:
	_pending -= 1
	if _finished:
		return
	var config: Dictionary = _data["enemies"][entry["type"]]
	var enemy: Enemy = ENEMY_SCENE.instantiate()
	enemy.setup(_problem(config, entry), config, rig, _stops[_stop].get("hint", false))
	enemy.spawn_entry = entry
	enemy.hits_left = int(entry.get("hits", config.get("hits", 1)))
	enemy.speed_scale = float(entry.get("speed", 1.0))
	# Pozícia pred add_child: _ready nepriateľa z nej počíta rýchlosť chôdze. "y" = výška (meteorit, diel na reaktore).
	enemy.position = builder.to_world(entry["at"], float(entry.get("y", 0.0)))
	if entry.has("to"):
		enemy.haul_to = builder.to_world(entry["to"])
	_prepare_enemy(enemy)
	enemies_root.add_child(enemy)
	enemy.destroyed.connect(_on_enemy_destroyed)
	enemy.touched.connect(_on_enemy_touched)
	enemy.cargo_dropped.connect(_on_cargo_dropped)
	_alive.append(enemy)
	hud.add_tag(enemy)
	Audio.sfx("enemy_glitch", 0.8)
	if target == null or (_top_view and target.is_repair() and not enemy.is_repair()):  # útočník preruší spájanie káblov
		_select(enemy)


func _prepare_enemy(_enemy: Enemy) -> void:
	pass


func _on_enemy_destroyed(enemy: Enemy) -> void:
	Audio.sfx("enemy_break")
	_forget(enemy)
	if _boss == null:  # pavúky pri strážcovi sa do porazených nerátajú
		_defeated += 1
	_update_objective()
	_check_wave_done()
	_check_spiders_done()
	if enemy.is_repair() and not _reactor.is_empty() and not _finished:
		_on_reactor_repaired()


## Dotyk: článok batérie dole, nepriateľ zmizne a namiesto neho príde nový s iným príkladom.
func _on_enemy_touched(enemy: Enemy) -> void:
	if _finished:
		return
	Audio.sfx("enemy_glitch")
	enemy.glitch_away()
	_forget(enemy)
	stats.reset_streak()
	_set_ult_charge(0)
	hud.log_line("zásoby odvezené! článok batérie stratený" if enemy.is_hauler() else "kontakt! článok batérie stratený", Color(1.0, 0.45, 0.45))
	_lose_cell()
	if _finished or _boss != null or not _reactor.is_empty():  # pri strážcovi a reaktore posiela nepriateľov časovač
		_check_spiders_done()
		return
	_pending += 1
	var entry := enemy.spawn_entry.duplicate()
	entry["delay"] = 0.0
	get_tree().create_timer(REPLACE_DELAY, false).timeout.connect(_spawn.bind(entry))


## Nákladný robot zhodil kontajner: spadne pred R-7, otras, článok batérie preč.
func _on_cargo_dropped(enemy: Enemy) -> void:
	if _finished:
		return
	_drop_crate(enemy.config()["drop"]["model"], 0.16)
	stats.reset_streak()
	_set_ult_charge(0)
	hud.log_line("náklad zhodený! článok batérie stratený", Color(1.0, 0.45, 0.45))
	_lose_cell()


## Kontajner spadne pred R-7 a chvíľu tam leží ako prekážka (nákladný robot, žeriav strážcu zásob).
func _drop_crate(model: String, size: float) -> void:
	var crate: Node3D = load(model).instantiate()
	crate.scale = Vector3.ONE * size
	enemies_root.add_child(crate)
	var front := rig.global_position - rig.global_basis.z * 1.6
	crate.global_position = front + Vector3.UP * 7.0
	crate.rotation.y = rig.rotation.y + randf_range(-0.4, 0.4)
	var fall := create_tween()
	fall.tween_property(crate, "global_position", front, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_callback(func() -> void:
		Audio.sfx("explosion_debris")
		rig.rumble(0.35))
	fall.tween_interval(4.0)
	fall.tween_property(crate, "scale", Vector3.ONE * 0.01, 0.3)
	fall.tween_callback(crate.queue_free)


func _forget(enemy: Enemy) -> void:
	_alive.erase(enemy)
	hud.remove_tag(enemy)
	if target == enemy:
		_select(_nearest())


func _check_wave_done() -> void:
	if _alive.is_empty() and _pending == 0 and not _finished and _boss == null and _reactor.is_empty():
		_next_wave()


func _cycle_target() -> void:
	if _alive.size() < 2:
		return
	_select(_alive[(_alive.find(target) + 1) % _alive.size()])


## Zásah odpoveďou alebo UCM Blasterom; obvod s viac príkladmi dostane ďalší príklad namiesto opravy.
func _hit(enemy: Enemy, big := false) -> void:
	if enemy.is_repair() and not _reactor.is_empty():
		_fixes += 1
		_update_objective()
	if enemy.hits_left <= 1:
		enemy.destroy(big)
		return
	enemy.hits_left -= 1
	enemy.fix_step(_problem(enemy.config()))
	hud.remove_tag(enemy)
	hud.add_tag(enemy)
	hud.set_target(target)
	hud.log_line("%s · ešte %d" % ["kábel spojený" if enemy.is_repair() else "zásah", enemy.hits_left], Color(1.0, 0.85, 0.4))


## Príklad podľa configu nepriateľa ("kind": compare / + − · :, inak krátenie; "level"; zastávka môže "level" prepísať).
func _problem(config: Dictionary, entry: Dictionary = {}) -> SimplifyProblem:
	var level: int = int(entry.get("level", config.get("level", 1))) + Settings.MATH_SHIFT[Settings.difficulty]
	level = clampi(level, 0, SimplifyProblem.LEVELS.size() - 1)
	var kind: String = config.get("kind", "")
	if kind in OperationProblem.OPS:  # "+", "−", "·", ":" (sekcie 3–6)
		return OperationProblem.make(kind, level, _rng)
	return CompareProblem.make(level, _rng) if kind == "compare" else SimplifyProblem.generate(level, _rng)


func _select(enemy: Enemy) -> void:
	target = enemy
	hud.set_target(enemy)
	if enemy != null and outro == null:
		rig.set_meteor_mode(enemy.is_meteor())  # na meteority plazmová puška, na roboty kanón



## Oprava diery ("top_view" v configu): kamera vyletí nad R-7 a ukáže ho zhora aj s dierou.
func _set_top_view(on: bool) -> void:
	if on == _top_view:
		return
	_top_view = on
	rig.top_view = on
	if _r7_body == null:
		_r7_body = Outro.ROBOT.instantiate()
		_r7_body.scale = Vector3.ONE * Outro.HEIGHT
		_r7_body.position.y = Outro.HEIGHT * 0.5
		_r7_body.rotation.y = PI  # model má predok v +Z, R-7 pozerá do -Z
		rig.add_child(_r7_body)
	_r7_body.visible = on
	rig.camera.set_cull_mask_value(2, not on)
	rig.shot_from = rig.global_position + Vector3.UP * Outro.HEIGHT * 0.7 if on else null  # strieľa telo R-7, nie kamera nad ním


## Pohľad zhora: kým nikto neútočí, kamera sa nakloní priamo nad dieru a pozerá na káble zvrchu
## (bez zbrane). Útočník to preruší: čím je bližšie, tým vyššie a ďalej za R-7 je kamera a tým širší záber,
## aby bolo vidieť dieru aj útočníka; pohľad sa stočí trochu k nemu.
func _update_top_view(delta: float) -> void:
	var near := INF
	var foe: Enemy = null
	for enemy in _alive:
		if not enemy.is_repair() and enemy.is_active():
			var distance := Vector2(enemy.global_position.x - rig.global_position.x, enemy.global_position.z - rig.global_position.z).length()
			if distance < near:
				near = distance
				foe = enemy
	var closeness := clampf(inverse_lerp(28.0, 6.0, near), 0.0, 1.0) if foe != null else 0.0
	var fixing := _top_view and foe == null and target != null and is_instance_valid(target) and target.is_repair() and target.is_active()
	hud.show_weapon(not fixing)
	hud.tag_beside = fixing
	var goal := Vector3(0, PlayerRig.EYE_HEIGHT, 0)
	var fov := _base_fov
	if fixing:  # nad dierou, kúsok k R-7 pozdĺž káblov: R-7 sa otočí v ich smere a zhora sú zvislé
		var along := Vector3(target.global_basis.z.x, 0.0, target.global_basis.z.z).normalized()  # +Z diery mieri k R-7
		goal = rig.to_local(target.global_position + along * 0.5 + Vector3.UP * 3.2)
		fov = 50.0
		rig.look_point = target.global_position
	elif _top_view:
		goal = Vector3(0, lerpf(4.5, float(_reactor.get("top_high", 10.0)), closeness), lerpf(3.5, float(_reactor.get("top_back", 7.5)), closeness))
		fov = lerpf(55.0, 78.0, closeness)
	var weight := 1.0 - exp(-3.0 * delta)
	# Mimo pohľadu zhora (a po návrate z neho) kameru drží chôdza so svojím kolísaním.
	if _top_view or absf(rig.camera.position.z) > 0.02 or rig.camera.position.y > PlayerRig.EYE_HEIGHT + 0.1:
		rig.camera.position = rig.camera.position.lerp(goal, weight)
		rig.camera.fov = lerpf(rig.camera.fov, fov, weight)
	if _top_view and foe != null and target != null and is_instance_valid(target) and target.is_repair() and target.is_active():
		rig.look_point = target.body_position().lerp(foe.body_position(), 0.5 * closeness)


## `small_only`: len obyčajní nepriatelia, bez častí strážcu (kláves S na pavúky).
func _nearest(small_only := false) -> Enemy:
	var best: Enemy = null
	var best_distance := INF
	for enemy in _alive:
		if not enemy.is_active() or (small_only and enemy is BossPart):
			continue
		# Vzdialenosť + trest za otočenie: ďalší cieľ radšej ten, ku ktorému sa kamera netočí cez pol miestnosti.
		var to := enemy.global_position - rig.global_position
		var distance := to.length() + 6.0 * absf(Vector2(-rig.global_basis.z.x, -rig.global_basis.z.z).angle_to(Vector2(to.x, to.z))) - 20.0 * enemy.danger()  # kto je o chvíľu pri R-7, ide prvý
		if distance < best_distance:
			best = enemy
			best_distance = distance
	return best


func _update_objective() -> void:
	if _boss != null:
		hud.set_objective("%s · strážca: trup %d / %d" % [_data.get("short_title", ""), _boss.health.torso, 3 * _boss.health.per_part])
		hud.set_boss(str(_data.get("short_title", "")).get_slice(" · ", 1).to_upper(), _boss.health.remaining(), 3 * _boss.health.per_part)
		return
	if not _reactor.is_empty():
		var what: String = _reactor.get("what", "reaktor" if _reactor.has("hole") else "diera v trupe")
		hud.set_objective("%s · %s: opravy %d / %d" % [_data.get("short_title", ""), what, _fixes, _fixes_total])
		return
	var circuits := _stops.filter(func(s: Dictionary) -> bool: return s.has("circuit")).size()
	if circuits > 0:
		hud.set_objective("%s · %s %d / %d" % [_data.get("short_title", ""), _data.get("repairs_label", "opravené diery"), _circuits_done, circuits])
		return
	hud.set_objective("%s · porazení %d / %d" % [_data.get("short_title", ""), _defeated, _total])


## Koniec levelu: dvere sa rozídu, R-7 vojde do výťahu, otočí sa, dvere sa zavrú
## a výťah s chvením klesá, kým obraz nezhasne. Potom hodnotenie.
func _ride_elevator() -> void:
	if _riding:
		return  # `arrived` po vojdení do výťahu sem príde znova
	_riding = true
	var lift: Dictionary = _data["elevator"]
	var inside := builder.to_world(lift["inside"])
	var door := builder.to_world(lift["door"]) + Vector3(float(lift.get("width", 2)) * builder.cell_size / 2.0, 0, 0)
	var walk := rig.global_position.distance_to(inside) / PlayerRig.WALK_SPEED
	_start_outro().elevator(door, inside, 0.9 + walk + 0.8 + 0.9 + LIFT_TIME)
	Audio.sfx("door")
	await builder.set_door_open(true).finished
	rig.walk_path(_cells_to_points([lift["inside"]]))
	await rig.arrived
	rig.look_point = builder.to_world(lift["look"], 1.6)
	await get_tree().create_timer(0.8, false).timeout
	Audio.sfx("door", 0.85)
	await builder.set_door_open(false).finished
	Audio.sfx("lift")
	hud.log_line(lift.get("say", "výťah · klesanie"), Color(1.0, 0.85, 0.4))
	# Stmavenie cez čierny obdĺžnik: shader pixelov na GameView ignoruje modulate.
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fade)
	var tween := create_tween()
	tween.tween_method(outro.rumble, 0.1, 0.03, LIFT_TIME)
	tween.parallel().tween_property(fade, "color:a", 1.0, LIFT_TIME * 0.6).set_delay(LIFT_TIME * 0.4)
	await tween.finished
	_finish(true)


## Kamera vyjde z hlavy R-7 a ukáže ho zvonka (záber vyberie volajúci).
func _start_outro() -> Outro:
	if outro == null:
		hud.set_target(null)
		outro = Outro.new()
		outro.setup(rig, builder)
		rig.get_parent().add_child(outro)
	return outro


## Level bez výťahu a strážcu: víťazný oblet okolo R-7, potom hodnotenie.
func _victory() -> void:
	if _finished or outro != null:
		return
	await _start_outro().victory()
	_finish(true)


## Známka S–D: skóre v percentách proti hraniciam pre S, A, B a C.
static func grade(score: float) -> String:
	for i in GRADE_LIMITS.size():
		if score >= GRADE_LIMITS[i]:
			return GRADES[i]
	return GRADES[-1]


func _finish(won: bool) -> void:
	if _finished:
		return
	_finished = true
	for enemy in _alive:
		enemy.set_process(false)
	if _boss != null:
		_boss.process_mode = Node.PROCESS_MODE_DISABLED  # po konci už neútočí (časovač aj odraz)
	if _reactor_timer != null:
		_reactor_timer.stop()
	hud.meltdown.stop()
	if _siren != null:
		_siren.stop()
	Audio.result_music(won)
	var seconds := int(stats.seconds())
	var accuracy := 0.0 if stats.correct + stats.wrong == 0 else stats.accuracy() * 100.0
	# Čas pod limitom levelu je S; dvojnásobok limitu je ešte C.
	var speed := 100.0 * _par_time / maxf(seconds, 1)
	var battery := 100.0 * _cells / MAX_CELLS
	var grades: Array = [grade(accuracy), grade(speed), grade(battery)] if won else ["", "", ""]
	if Settings.student and won:
		grades[1] = ""  # bez časového limitu sa čas neznámkuje
	var rows := [
		["Presnosť", accuracy, "percent", grades[0]],
		["Čas", seconds, "time", grades[1]],
		["Články batérie", _cells, "count", grades[2]],
		["Najdlhšia séria", stats.best_streak, "count", ""],
		["Zásahy UCM Blasterom", stats.ult_kills, "count", ""],
	]
	var rank := ""
	if won:
		var graded := grades.filter(func(letter: String) -> bool: return letter != "")
		var total := 0
		for letter: String in graded:
			total += GRADES.size() - 1 - GRADES.find(letter)
		rank = GRADES[GRADES.size() - 1 - roundi(float(total) / graded.size())]
		# Všetko S: perfektné hodnotenie; na rozcestí len po najťažšej ceste, nie v študentskom režime.
		if graded.all(func(letter: String) -> bool: return letter == "S") and path_tier in ["", "hard"] and not Settings.student:
			rank = "P"
		Campaign.complete_mission(scene_file_path, rank)
	hud.show_results(won, rows, _data.get("result_title", "KALIBRÁCIA DOKONČENÁ"), won, rank, stats.mistakes)


func _cells_to_points(cells: Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	for cell: Array in cells:
		points.append(builder.to_world(cell))
	return points
