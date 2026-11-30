class_name Homebase
extends Node
## Základňa R-7: hráč tu chodí voľne (WASD/šípky, myš), pri termináloch sa učí
## operácie so zlomkami (lekcie z prológu) a z výťahu spúšťa misie kampane.

const DATA := "res://data/homebase.json"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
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

var _data: Dictionary
var _stations: Array = []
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

@onready var builder: LevelBuilder = %LevelBuilder
@onready var rig: PlayerRig = %PlayerRig


func _ready() -> void:
	_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	_stations = _data["stations"]
	if not Campaign.visited:
		Campaign.visited = true
		Campaign.save_progress()
	for station: Dictionary in _stations:
		_data["props"].append_array(_station_props(station))
	builder.build(_data)
	for station: Dictionary in _stations:
		_add_sign(station)
	var spot: Array = Campaign.base_spot if Campaign.base_spot != null else [_data["start"][0], _data["start"][1], 0.0]
	rig.global_position = builder.to_world([spot[0], spot[1]])
	_yaw = spot[2]
	_build_ui()
	_update_status()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Audio.music("menu")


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
	return true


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
	if station.get("mission", false):
		_open_missions()
	else:
		_leave(Campaign.open_lesson.bind(station["lesson"]))


func start_mission(index: int) -> void:
	if Campaign.unlocked(index):
		_leave(Settings.go_to.bind(Campaign.MISSIONS[index]["scene"]))


## Stôl s monitorom a počítačom; `rot` je smer, ktorým sa monitor pozerá do miestnosti.
func _station_props(station: Dictionary) -> Array:
	var rot: float = station.get("rot", 0.0)
	var side := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(rot)) * 0.25
	var at: Array = station["at"]
	return [
		{"model": "metal_desk", "at": at, "rot": rot + 180.0},
		{"model": "crt_monitor", "at": at, "rot": rot, "y": 0.78},
		{"model": "pc_tower", "at": [at[0] + side.x, at[1] + side.z], "rot": rot, "y": 0.78},
	]


## Nápis nad terminálom vo farbe svetla jeho miestnosti; hotová lekcia svieti nazeleno.
func _add_sign(station: Dictionary) -> void:
	var label := Label3D.new()
	var facing := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(station.get("rot", 0.0)))
	label.position = builder.to_world(station["at"], 2.35) + facing * 0.4
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.font = FONT
	label.font_size = 64
	label.pixel_size = 0.006
	label.outline_size = 12
	var done: bool = station.has("lesson") and station["lesson"] in Campaign.lessons_done
	label.text = station["name"] + ("\nhotovo" if done else "")
	label.modulate = DONE_COLOR if done else builder.light_at(label.position).lerp(Color.WHITE, 0.4)
	builder.add_child(label)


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
	_status.text = "%s\nlekcie %d / %d · misie %d / %d" % [_data["title"], lessons, _stations.size() - 1, missions, Campaign.MISSIONS.size()]


## Panel s nadpisom a tlačidlami: [[text, akcia, zamknuté]].
func _open_panel(title: String, entries: Array) -> void:
	for child in _panel_box.get_children():
		child.queue_free()
	var heading := Label.new()
	heading.text = title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 30)
	_panel_box.add_child(heading)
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
	_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _open_missions() -> void:
	var entries: Array = []
	for i in Campaign.MISSIONS.size():
		var mission: Dictionary = Campaign.MISSIONS[i]
		var text: String = "%s · %s" % [mission["title"], mission["topic"]]
		if Campaign.ranks.has(mission["scene"]):
			text += " · najlepšie %s" % Campaign.ranks[mission["scene"]]
		elif not Campaign.unlocked(i):
			text += " · zamknuté"
		entries.append([text, start_mission.bind(i), not Campaign.unlocked(i)])
	entries.append(["Späť", _close_panel])
	_open_panel("KAMPAŇ", entries)


func _open_pause() -> void:
	Audio.sfx("ui_move")
	_open_panel("ZÁKLADŇA", [["Pokračovať", _close_panel], ["Hlavné menu", _leave.bind(Settings.go_to.bind(MENU_SCENE))]])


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
