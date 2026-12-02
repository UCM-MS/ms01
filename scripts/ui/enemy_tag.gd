class_name EnemyTag
extends PanelContainer
## Rámček s príkladom nad nepriateľom. Je v HUD, nie v 3D, takže je vždy ostrý
## a čitateľný aj cez pixelový filter a hmlu.

const Practice := preload("res://scripts/ui/practice.gd")
const TARGET := Color(0.16, 0.9, 1.0)
const IDLE := Color(0.45, 0.48, 0.55)
const PARRY := Color(1.0, 0.3, 0.25)

var enemy: Enemy
var is_target := false:
	set(value):
		is_target = value
		_restyle()

var _style := StyleBoxFlat.new()
var _was_danger := false
var _strip := FractionStrip.new()
var _title := Label.new()
var _hint := Label.new()
## Životy časti strážcu ako malá batéria (null pri ostatných).
var _lives: Battery = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false  # HUD ho ukáže, až keď ho postaví nad nepriateľa (inak prvú snímku svieti v rohu)
	_style.bg_color = Color(0.01, 0.01, 0.02, 0.9)
	_style.set_border_width_all(2)
	_style.set_content_margin_all(8)
	add_theme_stylebox_override("panel", _style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	add_child(box)
	_title.text = enemy.problem.tag_title()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 16)
	box.add_child(_title)
	if enemy is BossPart and (enemy as BossPart).part != &"parry":
		var part := enemy as BossPart
		_lives = Battery.new()
		_lives.bar = Vector2(110, 12)
		_lives.max_cells = part.boss.health.per_part * (3 if part.part == &"torso" else 1)
		_lives.cells = _lives.max_cells
		_lives.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(_lives)
	_strip.font_size = 32
	_strip.items = Practice.strip_items(enemy.problem, false)
	box.add_child(_strip)
	# Strážca vo fázach: časti ukazujú len životy, príklad má iba nabíjanie.
	_strip.visible = not (enemy is BossPart and (enemy as BossPart).boss.phased and (enemy as BossPart).part != &"parry")
	if enemy.show_hint:
		_hint.text = enemy.problem.hint()
		_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hint.add_theme_font_size_override("font_size", 15)
		_hint.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3))
		box.add_child(_hint)
	_restyle()


## Časti bossa majú v nadpise životy a odraz odpočet.
func _process(_delta: float) -> void:
	if not is_instance_valid(enemy):
		return
	if enemy is BossPart:
		_title.text = (enemy as BossPart).label()
		if _lives != null and _lives.cells != (enemy as BossPart).boss.health.get((enemy as BossPart).part):
			_lives.set_cells((enemy as BossPart).boss.health.get((enemy as BossPart).part))
	elif enemy.is_hauler():  # zásobovač: koľko metrov mu zostáva k prielezu
		_title.text = "ODVÁŽA ZÁSOBY · %d m" % ceili(Vector2(enemy.haul_to.x - enemy.global_position.x, enemy.haul_to.z - enemy.global_position.z).length())
		_title.add_theme_color_override("font_color", PARRY if enemy.danger() > 0.5 else (TARGET if is_target else IDLE))
	elif enemy.config().has("drop"):  # nákladný robot: zásahy, pri nabíjaní červený odpočet
		var charging := enemy.charge >= 0.0
		_title.text = "NÁKLAD PADÁ · %d s" % ceili(enemy.charge) if charging else "%s · %d×" % [enemy.problem.tag_title(), enemy.hits_left]
		_title.add_theme_color_override("font_color", PARRY if charging else (TARGET if is_target else IDLE))
	# Blízko hráča rámček bliká načerveno: o chvíľu dotyk a článok batérie.
	var danger := enemy.danger()
	if danger > 0.0:
		_style.border_color = (TARGET if is_target else IDLE).lerp(PARRY, danger * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)))
	elif _was_danger:
		_restyle()
	_was_danger = danger > 0.0


func _restyle() -> void:
	var active := PARRY if enemy is BossPart and (enemy as BossPart).part == &"parry" else TARGET
	_style.border_color = active if is_target else IDLE
	_style.set_border_width_all(3 if is_target else 1)
	_title.add_theme_color_override("font_color", active if is_target else IDLE)
	modulate.a = 1.0 if is_target else 0.75
