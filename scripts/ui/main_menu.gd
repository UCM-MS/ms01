extends Control
## Hlavné menu: hlavný robot na podstavci (v rovnakom pixelovom štýle ako hra),
## vstup do základne, zoznam misií kampane a nastavenia obtiažnosti (čas, ťažkosť príkladov).

const ROBOT: PackedScene = preload("res://assets/models/robot.glb")
const HOLOGRAM: PackedScene = preload("res://scenes/ui/fractal_hologram.tscn")
const STORY := "res://scenes/ui/story.tscn"
const MATH_NAMES := {
	Settings.Difficulty.EASY: "ľahšie",
	Settings.Difficulty.NORMAL: "bežné",
	Settings.Difficulty.HARD: "ťažšie",
}

var _robot: Node3D
var _missions := VBoxContainer.new()

@onready var _stage: Node3D = %Stage
@onready var _settings: PanelContainer = %SettingsPanel
@onready var _time_slider: HSlider = %TimeSlider
@onready var _time_label: Label = %TimeLabel
@onready var _difficulty_buttons := {
	Settings.Difficulty.EASY: %EasyButton,
	Settings.Difficulty.NORMAL: %NormalButton,
	Settings.Difficulty.HARD: %HardButton,
}


func _ready() -> void:
	Audio.music("menu")
	_build_stage()
	%PlayButton.pressed.connect(_on_play)
	%BaseButton.pressed.connect(func() -> void: Settings.go_to(Campaign.HOMEBASE))
	%CampaignButton.pressed.connect(_open_campaign)
	%LabButton.pressed.connect(_open_lab)
	%SettingsButton.pressed.connect(_open_settings)
	%QuitButton.pressed.connect(get_tree().quit)
	%SettingsBack.pressed.connect(_close_settings)
	%ResetButton.pressed.connect(_on_reset)
	%RecordButton.pressed.connect(_on_record)
	var group := ButtonGroup.new()
	for level: int in _difficulty_buttons:
		var button: Button = _difficulty_buttons[level]
		button.button_group = group
		button.pressed.connect(_on_difficulty.bind(level))
	_time_slider.min_value = Settings.MIN_TIME
	_time_slider.max_value = Settings.MAX_TIME
	_time_slider.value_changed.connect(_on_time_changed)
	%MusicSlider.value_changed.connect(func(v: float) -> void: Settings.music_volume = v; Settings.apply_volume())
	%AssistToggle.toggled.connect(func(on: bool) -> void: Settings.assist = on)
	%StudentToggle.toggled.connect(func(on: bool) -> void: Settings.student = on)
	%MotionToggle.toggled.connect(func(on: bool) -> void: Settings.reduced_motion = on)
	%SfxSlider.value_changed.connect(func(v: float) -> void: Settings.sfx_volume = v; Settings.apply_volume())
	_missions.visible = false
	_missions.position = Vector2(60, 250)
	_missions.add_theme_constant_override("separation", 8)
	add_child(_missions)
	%PlayButton.grab_focus()


func _process(delta: float) -> void:
	if _robot != null:
		_robot.rotate_y(delta * 0.45)
		_robot.position.y = 0.85 + sin(Time.get_ticks_msec() / 700.0) * 0.03


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _settings.visible:
		_close_settings()
	elif event.is_action_pressed("ui_cancel") and _missions.visible:
		_close_campaign()


func _on_play() -> void:
	Audio.sfx("ui_select")
	Campaign.open_learning(scene_file_path)


func _open_lab() -> void:
	Audio.sfx("ui_select")
	Campaign.open_fractal_lab(scene_file_path)


## Misie kampane rovno z menu; otvorí ich lekcia sekcie a výhra predchádzajúcej misie.
func _open_campaign() -> void:
	Audio.sfx("ui_move")
	for child in _missions.get_children():
		_missions.remove_child(child)
		child.queue_free()
	var grid := MissionGrid.new()
	grid.picked.connect(func(i: int) -> void: Audio.sfx("ui_select"); Settings.go_to(Campaign.MISSIONS[i]["scene"]))
	_missions.add_child(grid)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 14)
	_missions.add_child(controls)
	var back := Button.new()
	back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	back.text = "Späť"
	back.custom_minimum_size = Vector2(170, 0)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(_close_campaign)
	controls.add_child(back)
	var story := Button.new()
	story.text = "Pozrieť príbeh"
	story.pressed.connect(Settings.go_to.bind(STORY))
	controls.add_child(story)
	if not Campaign.unlocked(0):
		var prep := Button.new()
		if Campaign.foundations_complete() or Campaign.legacy_campaign_access:
			prep.text = "Precvičiť krátenie"
			prep.pressed.connect(Campaign.open_lesson.bind(Campaign.FIRST_LESSON, scene_file_path))
		else:
			prep.text = "Uč sa zlomky"
			prep.pressed.connect(_on_play)
		controls.add_child(prep)
		_missions.add_child(_hint(Campaign.campaign_hint()))
	_missions.visible = true
	%Buttons.visible = false
	(grid.first_open() if grid.first_open() != null else back).grab_focus()


func _hint(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color(0.6, 0.85, 0.95, 0.7))
	return label


func _close_campaign() -> void:
	Audio.sfx("ui_move")
	_missions.visible = false
	%Buttons.visible = true
	%CampaignButton.grab_focus()


func _open_settings() -> void:
	Audio.sfx("ui_move")
	_difficulty_buttons[Settings.difficulty].button_pressed = true
	_time_slider.set_value_no_signal(Settings.approach_time)
	_update_time_label()
	%MusicSlider.set_value_no_signal(Settings.music_volume)
	%SfxSlider.set_value_no_signal(Settings.sfx_volume)
	%AssistToggle.set_pressed_no_signal(Settings.assist)
	%StudentToggle.set_pressed_no_signal(Settings.student)
	%MotionToggle.set_pressed_no_signal(Settings.reduced_motion)
	%ResetButton.text = "Vymazať postup"
	%RecordButton.text = "Záznam"
	_settings.visible = true
	%Buttons.visible = false
	$Tagline.visible = false  # panel s nastaveniami siaha až pod logo
	_difficulty_buttons[Settings.difficulty].grab_focus()


func _close_settings() -> void:
	Settings.save_settings()
	Audio.sfx("ui_move")
	_settings.visible = false
	%Buttons.visible = true
	$Tagline.visible = true
	%SettingsButton.grab_focus()


## Prvé stlačenie sa pýta, druhé vymaže lekcie, misie, arkádu aj návod.
## Záznam pre učiteľa: CSV s prvými odpoveďami, priečinok sa otvorí v prieskumníkovi.
func _on_record() -> void:
	var path := Campaign.export_record()
	%RecordButton.text = "Uložené" if path else "Chyba"
	if path:
		OS.shell_show_in_file_manager(path)


func _on_reset() -> void:
	if %ResetButton.text == "Vymazať postup":
		%ResetButton.text = "Naozaj? Stlač znova"
		Audio.sfx("ui_move")
		return
	Campaign.reset()
	Campaign.save_progress()
	%ResetButton.text = "Postup vymazaný"
	Audio.sfx("ui_select")


func _on_difficulty(level: Settings.Difficulty) -> void:
	Settings.set_difficulty(level)
	_time_slider.set_value_no_signal(Settings.approach_time)
	_update_time_label()
	Audio.sfx("ui_move")


func _on_time_changed(value: float) -> void:
	Settings.approach_time = value
	_update_time_label()


func _update_time_label() -> void:
	_time_label.text = "Robot k tebe dôjde za %d s
Príklady: %s · koleso odpovedí: %d možnosti" % [
		roundi(Settings.approach_time), MATH_NAMES[Settings.difficulty], Settings.WHEEL_CHOICES[Settings.difficulty]]


## Podstavec s robotom. Svetlá majú farby robota: červená sprava, azúrová zľava.
func _build_stage() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.01, 0.01, 0.02)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.71, 0.78, 0.92)
	environment.ambient_light_energy = 0.83
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.03, 0.01, 0.05)
	environment.fog_density = 0.06
	var world := WorldEnvironment.new()
	world.environment = environment
	_stage.add_child(world)

	var camera := Camera3D.new()
	camera.position = Vector3(-1.05, 1.05, 3.7)
	camera.fov = 45.0
	_stage.add_child(camera)
	camera.look_at(Vector3(-1.05, 0.85, 0.0))

	_robot = ROBOT.instantiate()
	_robot.scale = Vector3.ONE * 1.5
	_robot.position = Vector3(0.15, 0.85, 0)
	_stage.add_child(_robot)

	var holo: MeshInstance3D = HOLOGRAM.instantiate()
	holo.position = Vector3(0.47, 1.12, -1.15)
	holo.scale = Vector3.ONE * 2.9
	_stage.add_child(holo)

	_light(Vector3(1.4, 1.6, 1.0), Color(1.0, 0.2, 0.3), 5.0)
	_light(Vector3(-1.3, 1.2, 1.2), Color(0.2, 0.85, 1.0), 4.5)
	_light(Vector3(0.15, 1.4, 2.0), Color(0.85, 0.9, 1.0), 4.0)
	_light(Vector3(0.2, 2.6, -1.4), Color(0.8, 0.85, 1.0), 3.0)

	var base := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.75
	disc.bottom_radius = 0.85
	disc.height = 0.14
	base.mesh = disc
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.08, 0.08, 0.1)
	metal.metallic = 0.7
	metal.roughness = 0.4
	base.material_override = metal
	base.position = Vector3(0.15, 0.03, 0)
	_stage.add_child(base)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.76
	torus.outer_radius = 0.8
	ring.mesh = torus
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.2, 0.9, 1.0)
	ring.material_override = glow
	ring.position = Vector3(0.15, 0.11, 0)
	_stage.add_child(ring)


func _light(pos: Vector3, color: Color, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 5.0
	_stage.add_child(light)
