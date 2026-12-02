class_name MeltdownBar
extends VBoxContainer
## Časový limit bossa 3 pod cieľom levelu: "MELTDOWN 4:32" a batéria, ktorá sa míňa.
## Pri nule vyšle `melted`. Beží len viditeľný (nie počas záberu ani pauzy); v študentskom režime stojí.

signal melted

const WIDTH := 420.0
const WARN := 30.0

var active := false
var _left := 0.0
var _label := Label.new()
var _max := 1.0
## Rovnaká batéria ako R-7 a strážca; jeden článok = minúta.
var _bar := Battery.new()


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
	_bar.bar = Vector2(WIDTH - 14.0, 16)
	add_child(_label)
	add_child(_bar)
	visible = false


## Nový rozpočet času (kontrolný bod ho obnoví, nech pokračovanie nezačne pri nule).
func start(seconds: float) -> void:
	active = true
	_left = seconds
	_max = seconds
	_bar.max_cells = maxi(ceili(seconds / 60.0), 1)
	visible = true
	_draw_time()


func add(seconds: float) -> void:
	_left += seconds
	_max = maxf(_max, _left)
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
	_bar.set_charge(_left / _max)
	var hot := _left <= WARN and not Settings.student
	var color := Color(1.0, 0.25, 0.2) if hot else Color(1.0, 0.7, 0.3)
	_label.add_theme_color_override("font_color", color)
	_label.modulate.a = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() / 160.0)) if hot else 1.0
