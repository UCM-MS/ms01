class_name Homebase
extends Node
## Základňa R-7 spája vyhliadku, dielňu a terminály pre tréning a kampaň.

const DATA := "res://data/homebase.json"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const HOLOGRAM: PackedScene = preload("res://scenes/ui/fractal_hologram.tscn")
const SpaceView := preload("res://scripts/level/space_view.gd")
## Hra podľa druhu úlohy v data/games.json.
const GAME_SCRIPTS := {
	"half": preload("res://scripts/ui/benchmark_game.gd"), "one": preload("res://scripts/ui/benchmark_game.gd"),
	"quantity": preload("res://scripts/ui/supply_game.gd"), "share": preload("res://scripts/ui/supply_game.gd"),
	"add": preload("res://scripts/ui/exchange_game.gd"), "subtract": preload("res://scripts/ui/exchange_game.gd"),
}
const CHALLENGE_SIZE := 5
## Miestnosti, ktoré sa po pauze oplatí zopakovať (kľúče Campaign.played).
const REVIEW_NAMES := {"observatory": "VYHLIADKA", "supply": "SKLAD", "reactor": "REAKTOR", "exchange": "SPOJOVŇA"}
const FONT: Font = preload("res://assets/ui/font_bold.tres")
const SPEED := 4.0
const TURN_SPEED := 2.4
const MOUSE_SENSITIVITY := 0.0025
const RADIUS := 0.35
## Ako blízko k terminálu musí R-7 prísť, aby ho mohol použiť (m).
const REACH := 2.4
## Okolo stola terminálu sa nedá prejsť (m).
const DESK_RADIUS := 0.9
const DONE_COLOR := Color(0.4, 1.0, 0.55)
const LOCKED_COLOR := Color(0.45, 0.45, 0.5)
## Rekvizity bez "r" v dátach majú takýto polomer (m).
const PROP_RADIUS := 0.45
## Kód tajnej skrinky: odomkne všetky lekcie.
## Kódy terminálu v tajnej skrinke (otvorí sa klávesom T pri skrinke, bez nápovedy).
const CODE_UNLOCK := "unlockall"
const CODE_GOD := "godmode"

var _data: Dictionary
var _stations: Array = []
var _props: Array = []
var _seats: Array[Vector3] = []
var _tutorial_page := -1
var _panel_body: Label
var _near: Dictionary = {}
var _yaw := 0.0
var _pitch := 0.0
var _bob := 0.0
var _last_step := 0
var _leaving := false
var _prompt: Label
var _status: Label
var _controls_hint: Label
var _hint_time := 12.0
var _panel: PanelContainer
var _panel_box: VBoxContainer
var _signs: Array = []
var _code: LineEdit
## Ďalekohľad na vyhliadke: otáča sa okolo zvislej osi, hlaveň okolo vodorovnej.
var _telescope: Node3D
var _telescope_tube: Node3D
var _telescope_marker: Label3D
var _telescope_motion: Tween
## Dvere miestností: kópie záznamov "gates" s uzlami "field", "label" a stavom "open".
var _gates: Array = []
var _toast: Label
var _challenge: Array = []
var _challenge_score := 0
## R-7 stojí pri tajnej skrinke; na začiatku true, aby sa po návrate hneď neotvorila.

@onready var builder: LevelBuilder = %LevelBuilder
@onready var rig: PlayerRig = %PlayerRig
@onready var view: SubViewportContainer = %GameView


func _ready() -> void:
	_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	_stations = _data["stations"]
	if not Campaign.visited:
		Campaign.visited = true
		Campaign.save_progress()
	_props = _data["props"].filter(func(prop: Dictionary) -> bool: return not prop.get("sky", false))
	for station: Dictionary in _stations:
		_data["props"].append_array(_station_props(station))
	builder.build(_data)
	_build_observation_deck()
	for station: Dictionary in _stations:
		_add_sign(station)
		if station.get("fractal_lab", false):
			_add_lab_hologram(station)
		if station.has("telescope"):
			_build_telescope(station["telescope"])
	for gate: Dictionary in _data.get("gates", []):
		_build_gate(gate.duplicate())
	var spot: Array = [_data["start"][0], _data["start"][1], 0.0]
	if Campaign.base_spot is Array and Campaign.base_spot.size() == 3:
		if _free(builder.to_world(Campaign.base_spot)):
			spot = Campaign.base_spot
	rig.global_position = builder.to_world([spot[0], spot[1]])
	_yaw = spot[2]
	# V základni R-7 nebojuje: bez kanóna v ruke.
	rig.right_arm.visible = false
	_build_ui()
	_update_status()
	_refresh_gates()
	suggest_review()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Audio.music("home_base")
	if Campaign.open_observatory:
		Campaign.open_observatory = false
		_open_from_workshop()
	if Campaign.base_tutorial_done:
		_hint_time = 0.0
	else:
		Campaign.base_tutorial_done = true
		Campaign.save_progress()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * MOUSE_SENSITIVITY
		_pitch = clampf(_pitch - event.relative.y * MOUSE_SENSITIVITY, -1.2, 1.2)
	elif event is InputEventMouseButton and event.pressed and not _panel.visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or _leaving:
		return
	var key := event as InputEventKey
	if key.keycode == KEY_ESCAPE:
		if _panel.visible:
			_close_panel()
		else:
			_open_pause()
	elif not _panel.visible and key.physical_keycode == KEY_T and near_secret():
		_open_secret()
	elif not _panel.visible and (key.physical_keycode == KEY_E or key.keycode in [KEY_ENTER, KEY_KP_ENTER]):
		if not _near.is_empty():
			use_station(_near)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _panel.visible and not _leaving:
		_move(delta)
		_hint_time = maxf(_hint_time - delta, 0.0)
	rig.rotation.y = _yaw
	rig.camera.rotation.x = _pitch
	_near = _nearest_station()
	var cell := rig.global_position / builder.cell_size
	var on_deck := cell.z < 6.0 and cell.x >= 8.0 and cell.x < 16.0
	_status.visible = not on_deck and not _panel.visible
	_controls_hint.visible = _hint_time > 0.0 and not on_deck and not _panel.visible
	_prompt.visible = not _near.is_empty() and not _panel.visible
	if _prompt.visible:
		_prompt.text = "[E]  %s · %s" % [_near["name"], _near["info"]]


func _move(delta: float) -> void:
	_yaw -= _axis(KEY_LEFT, KEY_RIGHT) * TURN_SPEED * delta
	var forward := _axis(KEY_S, KEY_W) + _axis(KEY_DOWN, KEY_UP)
	var input := Vector3(_axis(KEY_A, KEY_D), 0.0, -clampf(forward, -1.0, 1.0)).limit_length(1.0)
	if input.is_zero_approx():
		rig.camera.position.y = move_toward(rig.camera.position.y, PlayerRig.EYE_HEIGHT, delta)
		return
	var step := Basis(Vector3.UP, _yaw) * input * SPEED * delta
	var position := rig.global_position
	# Po osiach zvlášť, aby sa dalo kĺzať popri stene.
	if _free(position + Vector3(step.x, 0, 0)):
		position.x += step.x
	if _free(position + Vector3(0, 0, step.z)):
		position.z += step.z
	rig.global_position = position
	_bob += delta * 9.0
	rig.camera.position.y = PlayerRig.EYE_HEIGHT + sin(_bob) * 0.045
	if int(_bob / PI) != _last_step:
		_last_step = int(_bob / PI)
		Audio.sfx("step", randf_range(0.9, 1.1))


func _axis(negative: Key, positive: Key) -> float:
	return float(Input.is_physical_key_pressed(positive)) - float(Input.is_physical_key_pressed(negative))


func _free(point: Vector3) -> bool:
	if not builder.is_open(point, RADIUS) or _locked_at(point):
		return false
	for station: Dictionary in _stations:
		if _flat(point).distance_to(_flat(builder.to_world(station["at"]))) < DESK_RADIUS:
			return false
	for prop: Dictionary in _props:
		if _flat(point).distance_to(_flat(builder.to_world(prop["at"]))) < prop.get("r", PROP_RADIUS) + RADIUS:
			return false
	for seat in _seats:
		if absf(point.x - seat.x) < 0.55 + RADIUS and absf(point.z - seat.z) < 1.35 + RADIUS:
			return false
	return true


## R-7 stojí pri tajnej skrinke (terminál sa otvorí klávesom T).
func near_secret() -> bool:
	for prop: Dictionary in _props:
		if prop.get("secret", false) and _flat(rig.global_position).distance_to(_flat(builder.to_world(prop["at"]))) < prop.get("r", PROP_RADIUS) + RADIUS + 0.8:
			return true
	return false


func _nearest_station() -> Dictionary:
	var best: Dictionary = {}
	var best_distance := REACH
	for station: Dictionary in _stations:
		if room_locked(station.get("room", "")):
			continue  # terminál za zamknutými dverami sa nedá použiť cez stenu
		var distance := _flat(rig.global_position).distance_to(_flat(builder.to_world(station["at"])))
		if distance < best_distance:
			best = station
			best_distance = distance
	return best


func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


# ---------------------------------------------------------------- Terminály

func use_station(station: Dictionary) -> void:
	Audio.sfx("ui_select")
	if station.get("learning", false):
		_leave(Campaign.open_learning.bind(scene_file_path))
	elif station.get("mission", false):
		if is_locked(station):
			var prep := ["Uč sa zlomky", _leave.bind(Campaign.open_learning.bind(scene_file_path))]
			if Campaign.foundations_complete() or Campaign.legacy_campaign_access:
				prep = ["Precvičiť krátenie", _leave.bind(Campaign.open_lesson.bind(Campaign.FIRST_LESSON))]
			_open_panel(station["name"], [prep, ["Späť", _close_panel]], Campaign.campaign_hint())
			return
		_open_missions()
	elif station.get("fractal_lab", false):
		_leave(Campaign.open_fractal_lab.bind(scene_file_path))
	elif station.get("observatory", false):
		_open_observatory()
	elif station.has("game"):
		_open_room_log(station["game"], "")
	elif station.get("challenge", false):
		_open_challenge()
	else:
		_open_topic_station(station)


func _open_topic_station(station: Dictionary) -> void:
	var ready: bool = station["lesson"] in Campaign.lessons_done
	_open_panel(station["name"], [
		["Lekcia", _leave.bind(Campaign.open_lesson.bind(station["lesson"]))],
		["Prax", _leave.bind(Campaign.open_topic.bind(Campaign.PRACTICE, station["topic"])), not ready],
		["Arkáda", _leave.bind(Campaign.open_topic.bind(Campaign.ARCADE, station["topic"])), not ready],
		["Späť", _close_panel],
	], "" if ready else "Prax a arkádu otvoríš po lekcii.")


## Výťah čaká na prvú misiu.
func is_locked(station: Dictionary) -> bool:
	if station.get("mission", false):
		return not Campaign.unlocked(0)
	return false


func start_mission(index: int) -> void:
	if Campaign.unlocked(index):
		_leave(Settings.go_to.bind(Campaign.MISSIONS[index]["scene"]))


## Stôl s monitorom a počítačom; `rot` je smer, ktorým sa monitor pozerá do miestnosti.
func _station_props(station: Dictionary) -> Array:
	var rot: float = station.get("rot", 0.0)
	var side := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(rot)) * 0.25
	var at: Array = station["at"]
	if station.get("fractal_lab", false):
		return [
			{"model": "metal_desk", "at": at, "rot": rot + 180.0},
			{"model": "desk_radio", "at": at, "rot": rot, "y": 0.78},
		]
	return [
		{"model": "metal_desk", "at": at, "rot": rot + 180.0},
		{"model": "crt_monitor", "at": at, "rot": rot, "y": 0.78},
		{"model": "pc_tower", "at": [at[0] + side.x, at[1] + side.z], "rot": rot, "y": 0.78},
	]


## Nápis nad terminálom vo farbe svetla jeho miestnosti; hotová lekcia svieti nazeleno.
func _add_sign(station: Dictionary) -> void:
	if station.get("observatory", false):
		return  # nápis by zakryl okno; hotovú opravu ukáže značka pozorovania
	var label := Label3D.new()
	var facing := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(station.get("rot", 0.0)))
	var small: bool = station.has("lesson")
	label.position = builder.to_world(station["at"], 1.85 if small else 2.35) + facing * 0.4
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.font = FONT
	label.font_size = 44 if small else 64
	label.pixel_size = 0.0045
	label.outline_size = 12
	var done: bool = station.has("lesson") and station["lesson"] in Campaign.lessons_done
	var locked := is_locked(station)
	label.text = station["name"] + ("\nhotovo" if done else ("\nzamknuté" if locked else ""))
	if station.get("fractal_lab", false) or station.get("learning", false):
		label.modulate = Color("#82f3ff")
	elif done:
		label.modulate = DONE_COLOR
	elif locked:
		label.modulate = LOCKED_COLOR
	else:
		label.modulate = builder.light_at(label.position).lerp(Color.WHITE, 0.4)
	builder.add_child(label)
	_signs.append(label)


func _add_lab_hologram(station: Dictionary) -> void:
	var hologram: MeshInstance3D = HOLOGRAM.instantiate()
	hologram.position = builder.to_world(station["at"], 1.55)
	hologram.rotation_degrees.y = station["rot"]
	hologram.scale = Vector3.ONE * 1.5
	builder.add_child(hologram)


func _build_observation_deck() -> void:
	var config: Dictionary = _data["observation_window"]
	var width: float = config["width"]
	var height: float = config["height"]
	var center := builder.to_world(config["at"])
	var frame := Color("#343d49")
	var amber := Color("#ebb375")
	var teal := Color("#7ae1d2")
	_fixture(center + Vector3(0, 0.012, 6.0), Vector3(7.5, 0.024, 11.6), Color("#49555b"))
	for x in [-3.65, 3.65]:
		_fixture(center + Vector3(x, 0.028, 6.0), Vector3(0.06, 0.015, 11.6), Color("#8c8173"))
	_fixture(center + Vector3(0, 3.84, 5.85), Vector3(11.9, 0.19, 8.5), Color("#777677"))
	for x in [-5.64, 5.64]:
		_fixture(center + Vector3(x, 3.72, 5.85), Vector3(0.16, 0.05, 8.3), Color("#f0c998"), true)
	var glazing := _fixture(center + Vector3(0, height / 2.0, -0.02), Vector3(width, height, 0.024), Color(0.58, 0.76, 0.86, 0.04))
	var glass := glazing.material_override as StandardMaterial3D
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glazing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for y in [0.16, height - 0.15]:
		_fixture(center + Vector3(0, y, 0.10), Vector3(width + 0.16, 0.29, 0.42), frame)
	for fraction in [-0.5, -0.27, 0.27, 0.5]:
		_fixture(center + Vector3(width * fraction, height / 2.0, 0.10), Vector3(0.13, height, 0.36), frame)
	_fixture(center + Vector3(0, 0.22, 0.33), Vector3(width, 0.035, 0.04), amber, true)
	_fixture(center + Vector3(0, height - 0.22, 0.33), Vector3(width, 0.035, 0.04), amber, true)
	for x in [-6.4, 6.4]:
		_fixture(center + Vector3(x, 0.04, 4.0), Vector3(0.07, 0.06, 7.4), amber, true)
		_deck_light(center + Vector3(x, 3.65, 3.0), amber, 1.6, 9.0)
	for direction in [-1, 1]:
		var seat := center + Vector3(direction * 7.13, 0.0, 5.5)
		_seats.append(seat)
		_fixture(seat + Vector3(0, 0.23, 0), Vector3(0.80, 0.46, 2.45), frame)
		_fixture(seat + Vector3(0, 0.49, 0), Vector3(0.94, 0.16, 2.60), Color("#916251"))
		_fixture(seat + Vector3(direction * 0.39, 0.74, 0), Vector3(0.15, 0.55, 2.60), Color("#916251"))
		var cladding := center + Vector3(direction * 7.91, 1.68, 5.8)
		_fixture(cladding, Vector3(0.13, 3.30, 7.1), Color("#555861"))
		_fixture(cladding + Vector3(-direction * 0.08, 0.32, 0), Vector3(0.06, 1.65, 5.35), Color("#6a6471"))
		_fixture(cladding + Vector3(-direction * 0.15, 1.22, 0), Vector3(0.08, 0.055, 5.50), amber, true)
	for z in [8.4, 13.7]:
		_fixture(builder.to_world([12, z], 3.89), Vector3(10.0, 0.18, 0.64), frame)
		_fixture(builder.to_world([12, z], 3.78), Vector3(7.5, 0.05, 0.14), Color("#e8d8c0"), true)
		_deck_light(builder.to_world([12, z], 3.62), Color("#ffe4bd"), 1.3, 10.0)
	for offset in [-1.4, 1.4]:
		_fixture(builder.to_world([18.6, 10.1], 3.90) + Vector3(0, 0, offset), Vector3(8.7, 0.06, 0.10), teal, true)
	_deck_light(builder.to_world([18.6, 10.1], 3.55), teal, 1.1, 10.0)
	_wayfinding("VYHLIADKA", [12, 5.85], amber)
	_wayfinding("DIELŇA  ›", [14.5, 7.65], teal)
	_wayfinding("‹  TRÉNING", [9.5, 7.65], Color("#afc3df"))
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = load(_data["sky"])
	var sky := Sky.new()
	sky.sky_material = panorama
	SpaceView.new().mount(view, sky, builder.space_nodes, PI / 2.0)


func _fixture(at: Vector3, dimensions: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.86
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = mat
	builder.add_child(node)
	return node


func _deck_light(at: Vector3, color: Color, energy: float, distance: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = distance
	builder.add_child(light)


func _wayfinding(caption: String, at: Array, color: Color) -> void:
	var sign := Label3D.new()
	sign.text = caption
	sign.font = FONT
	sign.font_size = 58
	sign.pixel_size = 0.008
	sign.outline_size = 13
	sign.modulate = color
	sign.position = builder.to_world(at, 3.25)
	builder.add_child(sign)


# ---------------------------------------------------------------- Rozhranie

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	_status = Label.new()
	_status.position = Vector2(24, 18)
	_status.add_theme_font_size_override("font_size", 20)
	root.add_child(_status)

	_prompt = Label.new()
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_left = -400
	_prompt.offset_right = 400
	_prompt.offset_top = -90
	_prompt.offset_bottom = -50
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 24)
	_prompt.add_theme_color_override("font_color", Color(0.4, 0.95, 1.0))
	root.add_child(_prompt)

	_controls_hint = Label.new()
	_controls_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_controls_hint.offset_left = 24
	_controls_hint.offset_top = -40
	_controls_hint.add_theme_font_size_override("font_size", 18)
	_controls_hint.add_theme_constant_override("outline_size", 6)
	_controls_hint.text = "WASD / šípky · myš · E terminál · Esc menu"
	root.add_child(_controls_hint)

	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_left = -420
	_toast.offset_right = 420
	_toast.offset_top = 70
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 28)
	_toast.add_theme_color_override("font_color", Color("#ffc989"))
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.visible = false
	root.add_child(_toast)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.custom_minimum_size = Vector2(560, 0)
	_panel.visible = false
	root.add_child(_panel)
	_panel_box = VBoxContainer.new()
	_panel_box.add_theme_constant_override("separation", 12)
	_panel.add_child(_panel_box)


func _update_status() -> void:
	_status.text = _data["title"]
	_status.add_theme_constant_override("outline_size", 6)


## Panel s nadpisom, textom a tlačidlami: [[text, akcia, zamknuté]]; `extra` ide pod text.
func _open_panel(title: String, entries: Array, body := "", extra: Control = null) -> void:
	for child in _panel_box.get_children():
		_panel_box.remove_child(child)
		child.queue_free()
	var heading := Label.new()
	heading.text = title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 30)
	_panel_box.add_child(heading)
	_panel_body = Label.new()
	_panel_body.text = body
	_panel_body.visible = not body.is_empty()
	_panel_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_body.custom_minimum_size = Vector2(620, 0)
	_panel_body.add_theme_font_size_override("font_size", 20)
	_panel_box.add_child(_panel_body)
	var first: Button = null
	for entry: Array in entries:
		var button := Button.new()
		button.text = entry[0]
		button.disabled = entry.size() > 2 and entry[2]
		button.pressed.connect(entry[1])
		_panel_box.add_child(button)
		if first == null and not button.disabled:
			first = button
	# Obsah musí byť v paneli pred zobrazením, inak opätovne otvorený panel nezistí novú výšku.
	if extra != null:
		_panel_box.add_child(extra)
		_panel_box.move_child(extra, 2)
	_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	first.grab_focus()


func _close_panel() -> void:
	Audio.sfx("ui_move")
	if is_instance_valid(_code):
		_code.release_focus()
	_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Neúspešný náhľad sa nesmie uložiť: ďalekohľad sa vráti do uloženej polohy.
	_pose_telescope()


func _open_missions() -> void:
	var grid := MissionGrid.new()
	grid.picked.connect(start_mission)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	margin.add_child(grid)
	_open_panel("KAMPAŇ", [["Späť", _close_panel]], "", margin)
	if grid.first_open() != null:
		grid.first_open().grab_focus()


# ---------------------------------------------------------------- Vyhliadka

## Kým ďalekohľad nebeží, terminál otvorí rovno jeho opravu; potom záznam všetkých opráv.
func _open_observatory() -> void:
	if Campaign.observatory < 2:
		_open_repair(ObservatoryRepair.jobs()[0])
	else:
		_open_repair_log("")


func _open_repair(job: Dictionary) -> void:
	var repair := ObservatoryRepair.new()
	repair.job = job
	repair.previewed.connect(_preview_telescope)
	repair.activated.connect(_repair_done.bind(job))
	_open_panel("%s · OŽIV VYHLIADKU" % job["title"], [["Späť", _close_panel]], "", repair)
	repair.add_button.grab_focus()


## Záznam opráv: hotové majú ✓, každú sa dá zopakovať; „Hotovo“ je rovnako jasný odchod.
func _open_repair_log(message: String) -> void:
	var entries: Array = []
	for job: Dictionary in ObservatoryRepair.jobs():
		entries.append([job["title"] + ("  ✓" if _repaired(job) else ""), _open_repair.bind(job)])
	entries.append(["Hotovo", _close_panel])
	_open_panel("VYHLIADKA · ZÁZNAM OPRÁV", entries, (message + " " if message else "") + "Vyber ďalšiu opravu alebo skonči.")


func _repair_done(job: Dictionary) -> void:
	_telescope_marker.text = job["marker"]
	_telescope_online()
	var offer := create_tween()
	offer.tween_interval(1.6)
	offer.tween_callback(func() -> void:
		if not _panel.visible and not _leaving:
			_open_repair_log("Oprava hotová."))


## Staršie uloženia majú hotový ďalekohľad len v stave vyhliadky.
func _repaired(job: Dictionary) -> bool:
	return Campaign.repairs.has(job["id"]) or (job["id"] == "telescope" and Campaign.observatory == 2)


## Text značky podľa poslednej hotovej opravy v poradí z dát.
func _latest_marker() -> String:
	var marker := ""
	for job: Dictionary in ObservatoryRepair.jobs():
		if _repaired(job):
			marker = job["marker"]
	return marker


## Pozvánka z dielne: R-7 stojí pri ďalekohľade a oprava je otvorená.
func _open_from_workshop() -> void:
	var station: Dictionary = _stations.filter(func(s: Dictionary) -> bool: return s.get("observatory", false))[0]
	var center := builder.to_world(station["at"])
	var spot := center + Vector3.BACK.rotated(Vector3.UP, deg_to_rad(station["rot"])) * 1.6
	if _free(spot):
		rig.global_position = spot
		_yaw = atan2(spot.x - center.x, spot.z - center.z)
		_pitch = 0.0
	use_station(station)


func _build_telescope(at: Array) -> void:
	_props.append({"at": at, "r": 0.5})
	_telescope = Node3D.new()
	_telescope.position = builder.to_world(at)
	builder.add_child(_telescope)
	var steel := Color("#7d8791")
	var base := MeshInstance3D.new()
	var foot := CylinderMesh.new()
	foot.top_radius = 0.12
	foot.bottom_radius = 0.42
	foot.height = 1.1
	base.mesh = foot
	base.position.y = 0.55
	base.material_override = _material(Color("#3c4550"))
	_telescope.add_child(base)
	_telescope_tube = Node3D.new()
	_telescope_tube.position.y = 1.25
	_telescope.add_child(_telescope_tube)
	var barrel := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.17
	tube.bottom_radius = 0.24
	tube.height = 1.7
	barrel.mesh = tube
	barrel.rotation.x = -PI / 2.0  # hlaveň mieri po -z, ako R-7 pri nulovom otočení
	barrel.position.z = -0.35
	barrel.material_override = _material(steel)
	_telescope_tube.add_child(barrel)
	var lens := MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = 0.2
	ring.bottom_radius = 0.2
	ring.height = 0.05
	lens.mesh = ring
	lens.rotation.x = -PI / 2.0
	lens.position.z = -1.21
	lens.material_override = _material(Color("#82f3ff"), true)
	_telescope_tube.add_child(lens)
	_telescope_marker = Label3D.new()
	_telescope_marker.text = _latest_marker()
	_telescope_marker.font = FONT
	_telescope_marker.font_size = 52
	_telescope_marker.pixel_size = 0.0075
	_telescope_marker.outline_size = 12
	_telescope_marker.modulate = Color("#82f3ff")
	_telescope_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_telescope_marker.position = builder.to_world(at, 3.3) + Vector3(0, 0, -0.6)
	builder.add_child(_telescope_marker)
	_pose_telescope()


func _material(color: Color, glow := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.7
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


## Dĺžka pohybu; pri Menej pohybu skočí rovno na koniec.
func _motion(seconds: float) -> float:
	return 0.0 if Settings.reduced_motion else seconds


## Uložená poloha: kým ďalekohľad nebeží, hlaveň visí nadol a natočená nabok.
func _telescope_pose(online: bool) -> Vector2:
	return Vector2(0.03, 0.2) if online else Vector2(0.55, -0.35)


func _pose_telescope() -> void:
	if _telescope == null:
		return
	if _telescope_motion != null:
		_telescope_motion.kill()
	var pose := _telescope_pose(Campaign.observatory == 2)
	_telescope.rotation.y = pose.x
	_telescope_tube.rotation.x = pose.y
	_telescope_marker.visible = Campaign.observatory == 2


## Náhľad: ďalekohľad sa pootočí podľa nabitia (málo = nedotočí, priveľa = pretočí) a vráti sa späť.
func _preview_telescope(count: int, target: int) -> void:
	var rest := _telescope_pose(Campaign.observatory == 2)
	var aim := _telescope_pose(true)
	var reach := float(count) / target
	_pose_telescope()
	_telescope_motion = create_tween().set_trans(Tween.TRANS_SINE)
	_telescope_motion.tween_property(_telescope, "rotation:y", lerpf(rest.x, aim.x, reach), _motion(0.45))
	_telescope_motion.parallel().tween_property(_telescope_tube, "rotation:x", lerpf(rest.y, aim.y, minf(reach, 1.0)), _motion(0.45))
	if count != target:
		_telescope_motion.tween_interval(_motion(0.25))
		_telescope_motion.tween_property(_telescope, "rotation:y", rest.x, _motion(0.4))
		_telescope_motion.parallel().tween_property(_telescope_tube, "rotation:x", rest.y, _motion(0.4))


## Postup je už uložený; ďalekohľad sa dotočí (z náhľadu), rozsvieti značku a R-7 sa pozrie von.
func _telescope_online() -> void:
	# Zatvorenie panelu vracia uloženú polohu; dotáčanie pokračuje odtiaľ, kam došiel náhľad.
	var turned := Vector2(_telescope.rotation.y, _telescope_tube.rotation.x)
	_close_panel()
	_telescope.rotation.y = turned.x
	_telescope_tube.rotation.x = turned.y
	Audio.sfx("telescope_on")
	var aim := _telescope_pose(true)
	_telescope_marker.visible = true
	_telescope_motion = create_tween().set_trans(Tween.TRANS_SINE)
	_telescope_motion.tween_property(_telescope, "rotation:y", aim.x, _motion(0.6))
	_telescope_motion.parallel().tween_property(_telescope_tube, "rotation:x", aim.y, _motion(0.6))
	_telescope_motion.parallel().tween_property(self, "_yaw", _yaw + angle_difference(_yaw, aim.x), _motion(0.6))
	_telescope_motion.parallel().tween_property(self, "_pitch", 0.15, _motion(0.6))
	_refresh_gates()


# ---------------------------------------------------------------- Miestnosti

## Silové pole cez bunky dverí a nápis nad nimi; stav nastaví `_refresh_gates`.
func _build_gate(gate: Dictionary) -> void:
	var cells: Array = gate["cells"]
	var first := builder.to_world(cells[0])
	var last := builder.to_world(cells[-1])
	var center := (first + last) / 2.0 + Vector3.ONE * builder.cell_size / 2.0
	var field := _fixture(Vector3(center.x, 1.5, center.z), Vector3(last.x - first.x + builder.cell_size, 3.0, 0.12), Color(1.0, 0.3, 0.3, 0.35), true)
	var mat := field.material_override as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var label := Label3D.new()
	label.position = Vector3(center.x, 3.3, center.z)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font = FONT
	label.font_size = 48
	label.pixel_size = 0.006
	label.outline_size = 12
	builder.add_child(label)
	gate["field"] = field
	gate["label"] = label
	gate["open"] = false
	_gates.append(gate)


## Otvorí dvere, ktorých podmienka sa splnila; nové otvorenie sa raz ukáže a ohlási.
func _refresh_gates() -> void:
	for gate: Dictionary in _gates:
		var open := Campaign.room_open(gate["needs"])
		var field: MeshInstance3D = gate["field"]
		var label: Label3D = gate["label"]
		label.text = gate["name"] + ("" if open else "\nzamknuté")
		label.modulate = Color("#82f3ff") if open else Color("#ff8a8a")
		if open and not gate["open"] and gate["room"] not in Campaign.rooms_seen:
			Campaign.rooms_seen.append(gate["room"])
			Campaign.save_progress()
			Audio.sfx("door")
			show_toast("Otvorila sa nová miestnosť: " + gate["name"])
			var fade := create_tween()
			fade.tween_property(field, "scale:y", 0.01, 0.0 if Settings.reduced_motion else 1.0)
			fade.tween_callback(field.hide)
		else:
			field.visible = not open
		gate["open"] = open


## Po aspoň dni pauzy ponúkne zopakovať miestnosť, v ktorej hráč nebol najdlhšie.
## shortcut: jedna výzva po každej pauze ≥ 1 deň, nie rozvrh 1 deň a 7 dní; spresniť po pilote.
func suggest_review() -> void:
	if _toast.visible:
		return
	var oldest := ""
	for room: String in Campaign.played:
		if room in REVIEW_NAMES and (oldest.is_empty() or Campaign.played[room] < Campaign.played[oldest]):
			oldest = room
	var days := Campaign.today() - int(Campaign.played.get(oldest, Campaign.today()))
	if days >= 1:
		show_toast("Čas zopakovať: %s (naposledy pred %d %s)" % [REVIEW_NAMES[oldest], days, "dňom" if days == 1 else "dňami"])


func show_toast(message: String) -> void:
	_toast.text = message
	_toast.modulate.a = 1.0
	_toast.visible = true
	var fade := create_tween()
	fade.tween_interval(3.0)
	fade.tween_property(_toast, "modulate:a", 0.0, _motion(0.6))
	fade.tween_callback(_toast.hide)


func room_locked(room: String) -> bool:
	for gate: Dictionary in _gates:
		if gate["room"] == room:
			return not gate["open"]
	return false


## Bod (s polomerom R-7) zasahuje do buniek zamknutých dverí.
func _locked_at(point: Vector3) -> bool:
	for gate: Dictionary in _gates:
		if gate["open"]:
			continue
		for cell: Array in gate["cells"]:
			var area := Rect2(float(cell[0]) * builder.cell_size, float(cell[1]) * builder.cell_size, builder.cell_size, builder.cell_size).grow(RADIUS)
			if area.has_point(_flat(point)):
				return true
	return false


## Zoznam úloh hry v miestnosti; hotové majú ✓ a dajú sa zopakovať.
func _open_room_log(room: String, message: String) -> void:
	var game: Dictionary = RoomGame.games()[room]
	var jobs: Array = game["jobs"]
	var entries: Array = []
	var done := 0
	for index in jobs.size():
		var job: Dictionary = jobs[index]
		var finished := Campaign.repairs.has(job["id"])
		done += int(finished)
		entries.append(["Úloha %d%s" % [index + 1, "  ✓" if finished else ""], _open_game.bind(job, game["title"], _open_room_log.bind(room, "Úloha hotová.")) ])
	entries.append(["Hotovo", _close_panel])
	_open_panel(game["title"], entries, (message + " " if message else "") + "Hotové %d z %d úloh." % [done, jobs.size()])


func _open_game(job: Dictionary, title: String, after: Callable, no_help := false) -> RoomGame:
	var game: RoomGame = GAME_SCRIPTS[job["kind"]].new()
	game.job = job
	game.no_help = no_help
	if after.is_valid():
		game.solved.connect(_game_solved.bind(after, game))
	_open_panel(title, [["Späť", _close_panel]], "", game)
	game.first_control().grab_focus()
	return game


## Výsledok ostane chvíľu na obrazovke, potom pokračuje `after` (zoznam úloh alebo ďalšia výzva).
func _game_solved(after: Callable, game: RoomGame) -> void:
	_refresh_gates()
	var wait := create_tween()
	wait.tween_interval(0.2 if Settings.reduced_motion else 1.6)
	wait.tween_callback(func() -> void:
		# Len ak hráč medzitým neotvoril iný panel.
		if is_instance_valid(game) and game.is_inside_tree() and _panel.visible and not _leaving:
			after.call())


func _open_challenge() -> void:
	var best := "Najlepšie: %d z %d na prvý pokus." % [Campaign.challenge_best, CHALLENGE_SIZE]
	_open_panel("VÝZVY", [["Začať výzvu", start_challenge], ["Späť", _close_panel]], "Päť zmiešaných úloh zo skladu, reaktora a spojovne, bez pomoci. " + best)


func start_challenge() -> void:
	_challenge = RoomGame.all_jobs()
	_challenge.shuffle()
	_challenge.resize(CHALLENGE_SIZE)
	_challenge_score = 0
	_next_challenge(false)


## `scored`: predošlá úloha prešla na prvý pokus (uzol hry už môže byť uvoľnený).
func _next_challenge(scored: bool) -> void:
	_challenge_score += int(scored)
	if _challenge.is_empty():
		var record := _challenge_score > Campaign.challenge_best
		Campaign.challenge_best = maxi(Campaign.challenge_best, _challenge_score)
		Campaign.save_progress()
		_open_panel("VÝZVA HOTOVÁ", [["Znova", start_challenge], ["Hotovo", _close_panel]],
			"Na prvý pokus: %d z %d.%s" % [_challenge_score, CHALLENGE_SIZE, " Nový rekord!" if record else ""])
		return
	var job: Dictionary = _challenge.pop_front()
	var number := CHALLENGE_SIZE - _challenge.size()
	var game := _open_game(job, "VÝZVA %d / %d" % [number, CHALLENGE_SIZE], Callable(), true)
	game.solved.connect(func() -> void: _game_solved(_next_challenge.bind(game._independent == true), game))


## Terminál v tajnej skrinke: správny kód označí všetky lekcie za hotové.
func _open_secret() -> void:
	Audio.sfx("ui_select")
	_code = LineEdit.new()
	_code.max_length = 16
	_code.add_theme_font_size_override("font_size", 36)
	# Odložene: panel sa prestavia a pole zmizne, kým ešte spracúva Enter.
	_code.text_submitted.connect(_on_secret_code, CONNECT_DEFERRED)
	_open_panel("SKRINKA · TERMINÁL", [["Späť", _close_panel]], "Zadaj prístupový kód a Enter.", _code)
	_code.keep_editing_on_text_submit = true
	_code.grab_focus()
	_code.edit()


func _on_secret_code(text: String) -> void:
	_code.clear()
	var code := text.strip_edges().to_lower().replace(" ", "")
	if code == CODE_GOD:
		Campaign.god_mode = true
		Audio.sfx("ult_ready")
		_open_panel("GODMODE", [["Späť", _close_panel]], "R-7 nestráca články batérie a UCM Blaster je stále nabitý (do vypnutia hry).")
		return
	if code != CODE_UNLOCK:
		Audio.sfx("ui_move")
		_panel_body.text = "Nesprávny kód."
		_code.grab_focus()
		return
	Campaign.unlock_all()
	for label: Label3D in _signs:
		label.queue_free()
	_signs.clear()
	for station: Dictionary in _stations:
		_add_sign(station)
	_update_status()
	_refresh_gates()
	_open_panel("PRÍSTUP POVOLENÝ", [["Späť", _close_panel]], "Všetky lekcie sú hotové a prax, arkády aj všetky misie kampane sú odomknuté.")


func _open_pause() -> void:
	Audio.sfx("ui_move")
	_open_panel("ZÁKLADŇA", [["Pokračovať", _close_panel], ["Návod", show_tutorial], ["Hlavné menu", _leave.bind(Settings.go_to.bind(MENU_SCENE))]])


# ---------------------------------------------------------------- Návod

const TUTORIAL := [
	["VITAJ V ZÁKLADNI", "Toto je základňa R-7. Chodíš klávesmi WASD alebo šípkami, rozhliadaš sa myšou. Ku každému terminálu prídi a stlač E."],
	["TERMINÁLY", "Dielňa vpravo ťa prevedie zlomkami od začiatku. Tréningové terminály vľavo ponúkajú lekcie, prax a arkádu. Prax a arkáda sa odomknú po lekcii."],
	["KAMPAŇ", "Výťah pri vstupe otvorí zoznam misií. Na prvú misiu sa pripravíš v dielni a v lekcii o krátení. Poškodené roboty sa v misiách približujú. Chyba alebo dotyk robota stojí jeden z troch článkov batérie."],
	["AKO ODPOVEDAŤ", "Odpoveď píšeš do terminálu, napríklad 3/4 a Enter. Ak chceš, zapni asistenciu: koleso ti ponúkne možnosti a vyberieš šípkami alebo číslom. Zmeniť to môžeš aj neskôr v Nastaveniach."],
	["ŠTUDENTSKÝ REŽIM", "Chceš sa najprv učiť bez stresu? V študentskom režime roboty stoja na mieste a strážca nemá časový limit, takže na odpoveď máš neobmedzený čas. Zmeniť to môžeš aj neskôr v Nastaveniach."],
	["UCM BLASTER 9000", "Tri správne odpovede za sebou nabijú blaster v ľavej ruke. Stlač Q a cieľ je preč. Tab prepína medzi robotmi, Esc hru pozastaví."],
]


func show_tutorial() -> void:
	_tutorial_page = 0
	_show_tutorial_page()


func _show_tutorial_page() -> void:
	var page: Array = TUTORIAL[_tutorial_page]
	var title := "%s  %d / %d" % [page[0], _tutorial_page + 1, TUTORIAL.size()]
	if page[0] == "AKO ODPOVEDAŤ":
		# Aktuálne nastavenie je prvé, aby ho Enter nechal tak.
		var typing := ["Písať odpoveď", _set_assist.bind(false)]
		var wheel := ["Asistencia · koleso možností", _set_assist.bind(true)]
		_open_panel(title, [wheel, typing] if Settings.assist else [typing, wheel], page[1])
	elif page[0] == "ŠTUDENTSKÝ REŽIM":
		var off := ["Hrať s časom", _set_student.bind(false)]
		var on := ["Študentský režim · bez časového limitu", _set_student.bind(true)]
		_open_panel(title, [on, off] if Settings.student else [off, on], page[1])
	else:
		var last := _tutorial_page == TUTORIAL.size() - 1
		_open_panel(title, [["Rozumiem" if last else "Ďalej", _next_tutorial_page]], page[1])
	Audio.sfx("voice")


func _set_assist(on: bool) -> void:
	Settings.assist = on
	Settings.save_settings()
	_next_tutorial_page()


func _set_student(on: bool) -> void:
	Settings.student = on
	Settings.save_settings()
	_next_tutorial_page()


func _next_tutorial_page() -> void:
	_tutorial_page += 1
	if _tutorial_page < TUTORIAL.size():
		_show_tutorial_page()
		return
	Campaign.base_tutorial_done = true
	Campaign.save_progress()
	_close_panel()


## Zapamätá si miesto, stmaví obraz a potom zavolá `then` (zmena scény).
func _leave(then: Callable) -> void:
	if _leaving:
		return
	_leaving = true
	_panel.visible = false
	Campaign.base_spot = [rig.global_position.x / builder.cell_size, rig.global_position.z / builder.cell_size, _yaw]
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.get_parent().add_child(fade)
	var tween := create_tween()
	tween.tween_property(fade, "color:a", 1.0, _motion(0.4))
	tween.tween_callback(then)
