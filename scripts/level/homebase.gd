class_name Homebase
extends Node
## Základňa R-7: hráč tu chodí voľne (WASD/šípky, myš). Najľahšie témy sú pri vchode. V každom výklenku je jedna operácia
## so zlomkami: lekcia, prax (generátor príkladov) a arkáda; prax a arkáda sa odomknú po lekcii.
## Z výťahu sa spúšťajú misie kampane. Pri prvom vstupe sa ukáže návod.

const DATA := "res://data/homebase.json"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const HOLOGRAM: PackedScene = preload("res://scenes/ui/fractal_hologram.tscn")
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
var _panel: PanelContainer
var _panel_box: VBoxContainer
var _signs: Array = []
var _code: LineEdit
## R-7 stojí pri tajnej skrinke; na začiatku true, aby sa po návrate hneď neotvorila.

@onready var builder: LevelBuilder = %LevelBuilder
@onready var rig: PlayerRig = %PlayerRig


func _ready() -> void:
	_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	_stations = _data["stations"]
	if not Campaign.visited:
		Campaign.visited = true
		Campaign.save_progress()
	_props = _data["props"].duplicate()  # stoly terminálov majú vlastnú zrážku (DESK_RADIUS)
	for station: Dictionary in _stations:
		_data["props"].append_array(_station_props(station))
	builder.build(_data)
	for station: Dictionary in _stations:
		_add_sign(station)
		if station.get("fractal_lab", false):
			_add_lab_hologram(station)
	var spot: Array = Campaign.base_spot if Campaign.base_spot != null else [_data["start"][0], _data["start"][1], 0.0]
	rig.global_position = builder.to_world([spot[0], spot[1]])
	_yaw = spot[2]
	# V základni R-7 nebojuje: bez kanóna v ruke.
	rig.right_arm.visible = false
	_build_ui()
	_update_status()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Audio.music("home_base")
	if not Campaign.base_tutorial_done:
		show_tutorial()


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
	rig.rotation.y = _yaw
	rig.camera.rotation.x = _pitch
	_near = _nearest_station()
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
	if not builder.is_open(point, RADIUS):
		return false
	for station: Dictionary in _stations:
		if _flat(point).distance_to(_flat(builder.to_world(station["at"]))) < DESK_RADIUS:
			return false
	for prop: Dictionary in _props:
		if _flat(point).distance_to(_flat(builder.to_world(prop["at"]))) < prop.get("r", PROP_RADIUS) + RADIUS:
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
	if is_locked(station):
		var why := "Najprv prejdi všetky lekcie v základni. Potom sa kampaň odomkne." if station.get("mission", false) else "Najprv prejdi lekciu v tomto výklenku. Potom sa odomkne."
		_open_panel(station["name"], [["Späť", _close_panel]], why)
	elif station.get("mission", false):
		_open_missions()
	elif station.get("fractal_lab", false):
		_leave(Campaign.open_fractal_lab.bind(scene_file_path))
	elif station.has("practice"):
		_leave(Campaign.open_topic.bind(Campaign.PRACTICE, station["practice"]))
	elif station.has("arcade"):
		_leave(Campaign.open_topic.bind(Campaign.ARCADE, station["arcade"]))
	else:
		_leave(Campaign.open_lesson.bind(station["lesson"]))


## Prax a arkáda čakajú na lekciu svojho výklenku, výťah na prvú misiu.
func is_locked(station: Dictionary) -> bool:
	if station.get("mission", false):
		return not Campaign.unlocked(0)
	return station.has("needs") and not station["needs"] in Campaign.lessons_done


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
	var label := Label3D.new()
	var facing := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(station.get("rot", 0.0)))
	var small: bool = station.has("needs")
	label.position = builder.to_world(station["at"], 1.85 if small else 2.35) + facing * 0.4
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.font = FONT
	label.font_size = 44 if small else 64
	label.pixel_size = 0.006
	label.outline_size = 12
	var done: bool = station.has("lesson") and station["lesson"] in Campaign.lessons_done
	var locked := is_locked(station)
	label.text = station["name"] + ("\nhotovo" if done else ("\nzamknuté" if locked else ""))
	if station.get("fractal_lab", false):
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

	var hint := Label.new()
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 24
	hint.offset_top = -40
	hint.add_theme_font_size_override("font_size", 16)
	hint.modulate.a = 0.6
	hint.text = "WASD / šípky = pohyb · myš = rozhliadanie · E = terminál · Esc = menu"
	root.add_child(hint)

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
	var lessons := 0
	for station: Dictionary in _stations:
		if station.has("lesson") and station["lesson"] in Campaign.lessons_done:
			lessons += 1
	var missions := 0
	for mission: Dictionary in Campaign.MISSIONS:
		missions += int(Campaign.ranks.has(mission["scene"]))
	var total := _stations.filter(func(s: Dictionary) -> bool: return s.has("lesson")).size()
	_status.text = "%s\nlekcie %d / %d · misie %d / %d" % [_data["title"], lessons, total, missions, Campaign.MISSIONS.size()]


## Panel s nadpisom, textom a tlačidlami: [[text, akcia, zamknuté]].
func _open_panel(title: String, entries: Array, body := "") -> void:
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
	_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	first.grab_focus()


func _close_panel() -> void:
	Audio.sfx("ui_move")
	if is_instance_valid(_code):
		_code.release_focus()
	_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _open_missions() -> void:
	_open_panel("KAMPAŇ", [["Späť", _close_panel]])
	var grid := MissionGrid.new()
	grid.picked.connect(start_mission)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	margin.add_child(grid)
	_panel_box.add_child(margin)
	_panel_box.move_child(margin, 2)
	if grid.first_open() != null:
		grid.first_open().grab_focus()


## Terminál v tajnej skrinke: správny kód označí všetky lekcie za hotové.
func _open_secret() -> void:
	Audio.sfx("ui_select")
	_open_panel("SKRINKA · TERMINÁL", [["Späť", _close_panel]], "Zadaj prístupový kód a Enter.")
	_code = LineEdit.new()
	_code.max_length = 16
	_code.add_theme_font_size_override("font_size", 36)
	# Odložene: panel sa prestavia a pole zmizne, kým ešte spracúva Enter.
	_code.text_submitted.connect(_on_secret_code, CONNECT_DEFERRED)
	_panel_box.add_child(_code)
	_panel_box.move_child(_code, 2)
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
	_open_panel("PRÍSTUP POVOLENÝ", [["Späť", _close_panel]], "Všetky lekcie sú hotové a prax, arkády aj všetky misie kampane sú odomknuté.")


func _open_pause() -> void:
	Audio.sfx("ui_move")
	_open_panel("ZÁKLADŇA", [["Pokračovať", _close_panel], ["Návod", show_tutorial], ["Hlavné menu", _leave.bind(Settings.go_to.bind(MENU_SCENE))]])


# ---------------------------------------------------------------- Návod

const TUTORIAL := [
	["VITAJ V ZÁKLADNI", "Toto je základňa R-7. Chodíš klávesmi WASD alebo šípkami, rozhliadaš sa myšou. Ku každému terminálu prídi a stlač E."],
	["TERMINÁLY", "Každý výklenok patrí jednej operácii so zlomkami. Uprostred je LEKCIA, po stranách PRAX s generátorom príkladov a ARKÁDA. Prax a arkáda sa odomknú, keď prejdeš lekciu."],
	["KAMPAŇ", "Výťah na konci haly ťa vezie na misie. Poškodené roboty idú k tebe a kým dôjdu, musíš ich prepočítať. Máš 3 články batérie: chyba alebo dotyk robota stojí jeden. Kampaň sa odomkne, keď prejdeš všetky lekcie, a misie potom idú postupne."],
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
	tween.tween_property(fade, "color:a", 1.0, 0.4)
	tween.tween_callback(then)
