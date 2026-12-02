class_name MeltdownBar
extends VBoxContainer
## Časový limit bossa 3 pod cieľom levelu: "MELTDOWN 4:32" a pás, ktorý sa míňa.
## Pri nule vyšle `melted`. Beží len viditeľný (nie počas záberu ani pauzy); v študentskom režime stojí.

signal melted

const WIDTH := 420.0
const WARN := 30.0

var active := false
var _left := 0.0
var _label := Label.new()
var _bar := ProgressBar.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -WIDTH / 2.0
	offset_right = WIDTH / 2.0
	offset_top = 50.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 2)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 20)
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 12.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1.0, 0.55, 0.15)
	_bar.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.12, 0.05, 0.05, 0.8)
	_bar.add_theme_stylebox_override("background", back)
	add_child(_label)
	add_child(_bar)
	visible = false


## Nový rozpočet času (kontrolný bod ho obnoví, nech pokračovanie nezačne pri nule).
func start(seconds: float) -> void:
	active = true
	_left = seconds
	_bar.max_value = seconds
	visible = true
	_draw_time()


func add(seconds: float) -> void:
	_left += seconds
	_bar.max_value = maxf(_bar.max_value, _left)
	_draw_time()


func stop() -> void:
	active = false
	visible = false


func _process(delta: float) -> void:
	if not active or not visible or Settings.student:
		return
	_left = maxf(_left - delta, 0.0)
	_draw_time()
	if _left <= 0.0:
		active = false
		melted.emit()


func _draw_time() -> void:
	var seconds := ceili(_left)
	_label.text = "MELTDOWN  %d:%02d%s" % [seconds / 60, seconds % 60, "  · stojí" if Settings.student else ""]
	_bar.value = _left
	var hot := _left <= WARN and not Settings.student
	var color := Color(1.0, 0.25, 0.2) if hot else Color(1.0, 0.7, 0.3)
	_label.add_theme_color_override("font_color", color)
	(_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = color
	_label.modulate.a = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() / 160.0)) if hot else 1.0
