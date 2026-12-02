class_name MissionGrid
extends GridContainer
## Mapa kampane: 6 sekcií po 3 misiách v mriežke, aby sa zmestila na obrazovku.
## Stav misie ukazuje len vzhľad: zamknutá je tmavá, prejdená má známku v rohu, P svieti na žlto.
## Misie, ktoré ešte nie sú hotové, sú tmavé zástupné dlaždice.

signal picked(index: int)

const TILE := Vector2(196, 52)
const CYAN := Color(0.2, 0.9, 1.0)
const GOLD := Color(1.0, 0.92, 0.15)
const GRADE_COLORS := {"P": GOLD, "S": Color(0.3, 1.0, 0.75), "A": CYAN, "B": Color(0.55, 0.7, 1.0), "C": Color(0.85, 0.6, 1.0), "D": Color(1.0, 0.45, 0.5)}

var _pulse: Array[StyleBoxFlat] = []


func _ready() -> void:
	columns = 4
	add_theme_constant_override("h_separation", 10)
	add_theme_constant_override("v_separation", 8)
	for s in Campaign.SECTIONS.size():
		var section: Dictionary = Campaign.SECTIONS[s]
		var heading := Label.new()
		heading.text = "%d  %s" % [s + 1, section["name"].to_upper()]
		heading.custom_minimum_size = Vector2(170, TILE.y)
		heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		heading.add_theme_font_size_override("font_size", 18)
		var open := s * 3 < Campaign.MISSIONS.size() and Campaign.unlocked(s * 3)
		heading.add_theme_color_override("font_color", CYAN if open else Color(0.45, 0.5, 0.6))
		add_child(heading)
		for slot in 3:
			add_child(_tile(s * 3 + slot, section["titles"][slot]))
	var tween := create_tween().set_loops()
	tween.tween_method(_glow, 0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE)
	tween.tween_method(_glow, 1.0, 0.0, 0.9).set_trans(Tween.TRANS_SINE)


## Prvá dlaždica, ktorú sa dá zvoliť (pre fokus klávesnicou).
func first_open() -> Button:
	for child in get_children():
		if child is Button and not child.disabled:
			return child
	return null


func _tile(index: int, title: String) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = TILE
	button.clip_text = true
	button.focus_mode = Control.FOCUS_ALL
	var wide := button.get_theme_font("font").get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > TILE.x - 24
	button.add_theme_font_size_override("font_size", 15 if wide else 17)  # dlhý názov (Strážca kryokomôr) by sa orezal
	var real := index < Campaign.MISSIONS.size()
	var scene: String = Campaign.MISSIONS[index]["scene"] if real else ""
	var rank: String = Campaign.ranks.get(scene, "")
	button.disabled = not real or not Campaign.unlocked(index)
	var accent: Color = GRADE_COLORS.get(rank, CYAN)
	var normal := _box(Color(0.03, 0.05, 0.09, 0.9), Color(accent, 0.35 if rank.is_empty() else 0.8))
	if not rank.is_empty():
		normal.border_width_left = 6
	var hover := _box(Color(0.06, 0.12, 0.18, 0.95), accent)
	hover.shadow_color = Color(accent, 0.45)
	hover.shadow_size = 8
	var locked := _box(Color(0.02, 0.02, 0.04, 0.9), Color(0.3, 0.32, 0.4, 0.25 if real else 0.12))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("disabled", locked)
	button.add_theme_color_override("font_disabled_color", Color(0.4, 0.43, 0.5, 0.6 if real else 0.45))
	if rank == "P":
		Campaign.paint_perfect(button)
		_pulse.append(normal)
	if not rank.is_empty():
		var badge := Label.new()
		badge.text = rank
		badge.add_theme_font_size_override("font_size", 14)
		badge.add_theme_color_override("font_color", accent)
		badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		badge.position += Vector2(-16, 2)
		button.add_child(badge)
	button.pivot_offset = TILE / 2.0
	button.focus_entered.connect(_pop.bind(button, 1.06))
	button.focus_exited.connect(_pop.bind(button, 1.0))
	button.mouse_entered.connect(func() -> void: if not button.disabled: button.grab_focus())
	button.pressed.connect(func() -> void: picked.emit(index))
	return button


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(2)
	box.content_margin_left = 14
	box.content_margin_right = 22
	return box


func _pop(button: Button, to: float) -> void:
	if to > 1.0:
		Audio.sfx("ui_move")
	button.create_tween().tween_property(button, "scale", Vector2.ONE * to, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Misie s P pomaly pulzujú zlatou žiarou.
func _glow(t: float) -> void:
	for box in _pulse:
		box.shadow_color = Color(GOLD, 0.15 + 0.35 * t)
		box.shadow_size = int(2 + 6 * t)
