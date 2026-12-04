extends Control
## Dielňa od prvého rozdelenia celku po ekvivalentné zlomky.

const Workbench := preload("res://scripts/ui/fraction_workbench.gd")
const CYAN := Color("#78e2d4")
const GOLD := Color("#ffc989")
const MUTED := Color("#a1b7c3")
const BOLD: Font = preload("res://assets/ui/font_bold.tres")
const STAGES := ["Ukážka", "Spoločný tréning", "Samostatná úloha 1", "Samostatná úloha 2"]

var _episodes: Array
var _episode := 0
var _step := 0
var _variant := 0
var _task: Dictionary
var _review := false
var _overview := false
var _finished := false
var _retry := false
var _revealed := false
var _demo_step := 0
var _selected := -1
var _numerator := 0
var _denominator := 1
var _side: VBoxContainer
var _stage: Label
var _title: Label
var _prompt: Label
var _feedback: Label
var _notation: FractionStrip
var _display: PanelContainer
var _board: Workbench
var _choices: VBoxContainer
var _tools: HBoxContainer
var _section_choice: Label
var _confirm: Button
var _next: Button
var _back: Button
var _return_button: Button
var _prep: Button
var _choice_buttons: Array[Button] = []
var _subtract: Button
var _add: Button


func _ready() -> void:
	_episodes = Campaign.foundation_episodes()
	Audio.music("home_base")
	_build_ui()
	var active := _first_unfinished()
	if active == _episodes.size():
		_show_overview("Základy zlomkov máš prejdené.")
	else:
		var checkpoint := Campaign.learning_checkpoint
		var id: String = _episodes[active]["id"]
		var saved_step := int(checkpoint.get("step", 0)) if checkpoint.get("episode", "") == id else 0
		_enter(active, clampi(saved_step, 0, STAGES.size() - 1), maxi(int(checkpoint.get("variant", 0)), 0))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_leave()


func _leave() -> void:
	Settings.go_to(Campaign.after_learning)


func _first_unfinished() -> int:
	for index in _episodes.size():
		if _episodes[index]["id"] not in Campaign.learning_done:
			return index
	return _episodes.size()


func _enter(episode: int, step := 0, variant := 0) -> void:
	_episode = episode
	_step = step
	_variant = variant
	_review = _episodes[episode]["id"] in Campaign.learning_done
	_overview = false
	_show_task()


func _checkpoint() -> void:
	if not _review:
		Campaign.set_learning_checkpoint(_episodes[_episode]["id"], _step, _variant)


func _show_task() -> void:
	var episode: Dictionary = _episodes[_episode]
	var bank: Array = episode["steps"][_step]
	_task = bank[_variant % bank.size()]
	_finished = false
	_retry = false
	_revealed = false
	_demo_step = 0
	_selected = -1
	_numerator = 0
	_denominator = int(_task.get("denominators", [1])[0])
	_stage.text = STAGES[_step]
	_title.text = _task.get("title", episode["name"])
	_prompt.text = _task["prompt"]
	_feedback.text = ""
	_display.show()
	_prep.hide()
	_back.visible = _review
	_next.hide()
	_reset_controls()
	_show_sidebar()
	_draw_task()


func _show_overview(message: String) -> void:
	_overview = true
	_review = false
	_show_sidebar()
	_stage.text = "Základy prejdené"
	_title.text = "Dielňa zlomkov"
	_prompt.text = message + " K jednotlivým témam sa môžeš vrátiť."
	_feedback.text = ""
	_display.hide()
	_notation.items = []
	_choices.hide()
	_tools.hide()
	_confirm.hide()
	_next.hide()
	_back.hide()
	_prep.visible = Campaign.FIRST_LESSON not in Campaign.lessons_done
	(_prep if _prep.visible else _return_button).grab_focus()


func _show_sidebar() -> void:
	for child in _side.get_children():
		_side.remove_child(child)
		child.queue_free()
	_side.add_child(_label("DIELŇA ZLOMKOV", 20, CYAN, true))
	_side.add_child(_label("%d z %d tém hotových" % [Campaign.learning_done.size(), _episodes.size()], 17, MUTED))
	_side.add_child(HSeparator.new())
	for index in _episodes.size():
		var episode: Dictionary = _episodes[index]
		var done: bool = episode["id"] in Campaign.learning_done
		var caption: String = episode["name"]
		if done:
			caption += "  ✓"
		elif not _overview and index == _episode:
			caption += "  ›"
		var button := _button(caption)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = (not _overview and index == _episode) or (not done and index != _first_unfinished())
		button.pressed.connect(_open_episode.bind(index))
		_side.add_child(button)


func _open_episode(index: int) -> void:
	var checkpoint := Campaign.learning_checkpoint
	if checkpoint.get("episode", "") == _episodes[index]["id"] and _episodes[index]["id"] not in Campaign.learning_done:
		_enter(index, int(checkpoint["step"]), int(checkpoint["variant"]))
	else:
		_enter(index)


func _reset_controls() -> void:
	for container in [_choices, _tools]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()
	_choice_buttons.clear()
	_section_choice = null
	_subtract = null
	_add = null
	var kind: String = _task["kind"]
	_choices.visible = kind in ["partition", "choice"]
	_tools.visible = kind in ["build", "line"]
	_confirm.show()
	_confirm.disabled = _choices.visible or kind == "line"
	_confirm.text = _task["show"] if kind == "worked" else "Overiť"
	if _choices.visible:
		var options: Array = _task["options"]
		var group := ButtonGroup.new()
		for index in options.size():
			var value: Variant = options[index]
			var caption := _option_text(value, kind)
			var button := _button(caption)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.toggle_mode = true
			button.button_group = group
			button.pressed.connect(_select.bind(index))
			_choices.add_child(button)
			_choice_buttons.append(button)
		_choice_buttons[0].grab_focus()
	elif _tools.visible:
		if kind == "build":
			var units: Array = _task["denominators"]
			if units.size() > 1:
				var selector := OptionButton.new()
				for unit: Variant in units:
					selector.add_item("Dieliky 1/%d" % int(unit))
				selector.item_selected.connect(_set_unit.bind(units))
				_tools.add_child(selector)
		_subtract = _button("Späť o krok" if kind == "line" else "Odober dielik")
		_add = _button("Posuň o krok" if kind == "line" else "Pridaj dielik")
		_subtract.pressed.connect(_change_amount.bind(-1))
		_add.pressed.connect(_change_amount.bind(1))
		_tools.add_child(_subtract)
		_tools.add_child(_add)
		_section_choice = _label("", 19, MUTED)
		_tools.add_child(_section_choice)
		_add.grab_focus()
	else:
		_confirm.grab_focus()


func _set_unit(index: int, units: Array) -> void:
	_denominator = int(units[index])
	_numerator = mini(_numerator, _denominator)
	_draw_task()


func _option_text(value: Variant, kind: String) -> String:
	if kind == "partition":
		var lengths: PackedStringArray = []
		for weight: Variant in value:
			lengths.append("▬".repeat(int(weight)))
		return "    │    ".join(lengths)
	if value is Array:
		return "%d/%d" % [int(value[0]), int(value[1])]
	return value


func _select(index: int) -> void:
	_selected = index
	_confirm.disabled = false
	_draw_task()


func _set_point(interval: int) -> void:
	if _finished or _retry:
		return
	_selected = interval
	_confirm.disabled = false
	_draw_task()


func _change_amount(delta: int) -> void:
	if _task["kind"] == "line":
		_set_point(clampi(maxi(_selected, 0) + delta, 0, int(_task["answer"][1])))
	else:
		_numerator = clampi(_numerator + delta, 0, _denominator)
		_draw_task()


func _draw_task() -> void:
	var strips: Array = _task.get("bars", []).duplicate()
	var axis: Array = _task.get("line", []).duplicate()
	var overlay: Array = []
	var items: Array = []
	var kind: String = _task["kind"]
	if kind == "worked":
		strips = _task.get("after", []) if _revealed else _task.get("before", [])
		if _task.has("sequence") and not _revealed:
			var preview: int = int(_task["sequence"][_demo_step - 1]) if _demo_step > 0 else 0
			if axis.is_empty() and _demo_step > 0:
				strips = [[preview, int(_task["notation"][1])]]
			elif not axis.is_empty():
				axis[1] = preview
		elif not _revealed:
			axis = []
		if _revealed and _task.get("overlay", false):
			overlay = _task["partition"]
		if _revealed and _task.has("notation"):
			items = [_fraction_item(_task["notation"])]
		if _revealed and _task.has("equation"):
			items = [_fraction_item(_task["equation"][0]), "=", _fraction_item(_task["equation"][1])]
	elif kind == "partition":
		var cuts: Array = [1] if _selected < 0 else _task["options"][_selected]
		strips = [{"cuts": cuts, "filled": 0}]
		if _selected >= 0:
			overlay = cuts
	elif kind == "build":
		strips.append([_numerator, _denominator])
		if _task.get("show_target", false):
			items = [_fraction_item(_task["answer"])]
	elif kind == "line":
		axis = [int(_task["answer"][1]), _selected]
		items = [_fraction_item(_task["answer"])]
	_board.show_model(strips, axis, overlay, kind == "line" and not _finished and not _retry)
	_notation.items = items
	if is_instance_valid(_section_choice) and not _finished and not _retry:
		var amount := maxi(_selected, 0) if kind == "line" else _numerator
		_section_choice.text = "%d %s" % [amount, "krokov" if kind == "line" else "pridaných"]
		_subtract.disabled = amount == 0
		var maximum := int(_task["answer"][1]) if kind == "line" else _denominator
		_add.disabled = amount == maximum
		if _add.disabled and _add.has_focus():
			_confirm.grab_focus()
		if _subtract.disabled and _subtract.has_focus():
			_add.grab_focus()


func _fraction_item(pair: Array) -> Dictionary:
	return FractionStrip.fraction(int(pair[0]), int(pair[1]), CYAN)


func _verify() -> void:
	if _finished or _retry:
		return
	if _task["kind"] == "worked":
		_demo_step += 1
		if _demo_step < _task.get("sequence", []).size():
			_draw_task()
			return
		_revealed = true
		_accept(_task["result"])
		return
	if _matches():
		_accept("Správne. Oprava je hotová.")
		return
	_feedback.text = _task["hint"]
	_feedback.modulate = GOLD
	if _step >= 2:
		_retry = true
		_variant += 1
		_checkpoint()
		_freeze("Skús podobnú úlohu")


func _matches() -> bool:
	var answer: Variant = _task["answer"]
	match _task["kind"]:
		"build":
			return Fraction.new(_numerator, _denominator).equals(Fraction.new(int(answer[0]), int(answer[1])))
		"line":
			return _selected == int(answer[0])
		_:
			return _selected == int(answer)


func _accept(message: String) -> void:
	_finished = true
	_feedback.text = message
	_feedback.modulate = CYAN
	Audio.sfx("correct")
	if _step == STAGES.size() - 1 and not _review:
		Campaign.complete_foundation(_episodes[_episode]["id"])
	elif not _review:
		Campaign.set_learning_checkpoint(_episodes[_episode]["id"], _step + 1, 0)
	_freeze("Dokončiť tému" if _step == STAGES.size() - 1 else "Ďalej")


func _freeze(caption: String) -> void:
	for button in _choice_buttons:
		button.disabled = true
	for control in _tools.get_children():
		if control is BaseButton:
			control.disabled = true
	_confirm.hide()
	_next.text = caption
	_next.show()
	_next.grab_focus()
	_draw_task()


func _advance() -> void:
	if _retry:
		_show_task()
	elif _step < STAGES.size() - 1:
		_enter(_episode, _step + 1)
	else:
		_resume()


func _resume() -> void:
	var index := _first_unfinished()
	if index == _episodes.size():
		_show_overview("Vieš zlomok zostaviť, nájsť na čiare, porovnať a zapísať iným spôsobom.")
	else:
		_open_episode(index)


func _open_prep() -> void:
	Campaign.open_lesson(Campaign.FIRST_LESSON, Campaign.after_learning)


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("#0c151d")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top", "bottom", "left", "right"]:
		outer.add_theme_constant_override("margin_" + side, 30)
	add_child(outer)
	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 20)
	outer.add_child(layout)
	var navigation := _panel(Color("#15232d"), Color("#354754"))
	navigation.custom_minimum_size.x = 272
	layout.add_child(navigation)
	var navigation_col := VBoxContainer.new()
	navigation_col.add_theme_constant_override("separation", 14)
	navigation.add_child(navigation_col)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 11)
	_side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	navigation_col.add_child(_side)
	_return_button = _button("Späť  ·  Esc")
	_return_button.pressed.connect(_leave)
	navigation_col.add_child(_return_button)
	var content := _panel(Color("#172631"), Color("#354754"))
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(content)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	content.add_child(column)
	_stage = _label("", 17, CYAN, true)
	_title = _label("", 36, Color("#f3f5ef"), true)
	_prompt = _label("", 21, Color("#e0ebed"))
	column.add_child(_stage)
	column.add_child(_title)
	column.add_child(_prompt)
	_display = _panel(Color("#101e27"), Color("#394e5b"))
	_display.custom_minimum_size.y = 236
	column.add_child(_display)
	var display_row := HBoxContainer.new()
	_display.add_child(display_row)
	_board = Workbench.new()
	_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board.point_selected.connect(_set_point)
	display_row.add_child(_board)
	_notation = FractionStrip.new()
	_notation.custom_minimum_size.x = 150
	_notation.font_size = 30
	display_row.add_child(_notation)
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 4)
	column.add_child(_choices)
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 10)
	column.add_child(_tools)
	_feedback = _label("", 20, Color.WHITE)
	_feedback.custom_minimum_size.y = 46
	column.add_child(_feedback)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	column.add_child(foot)
	_confirm = _button("Overiť", true)
	_confirm.pressed.connect(_verify)
	foot.add_child(_confirm)
	_next = _button("Ďalej", true)
	_next.pressed.connect(_advance)
	foot.add_child(_next)
	_back = _button("Späť k učeniu")
	_back.pressed.connect(_resume)
	foot.add_child(_back)
	_prep = _button("Krátenie pred kampaňou", true)
	_prep.pressed.connect(_open_prep)
	foot.add_child(_prep)


func _label(caption: String, font_size: int, color: Color, bold := false) -> Label:
	var label := Label.new()
	label.text = caption
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if bold:
		label.add_theme_font_override("font", BOLD)
	return label


func _style(bg: Color, edge: Color, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	for side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
		style.set_content_margin(side, margin)
	return style


func _panel(bg: Color, edge: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(bg, edge, 16))
	return panel


func _button(caption: String, primary := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 40
	if primary:
		button.custom_minimum_size.x = 150
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_stylebox_override("normal", _style(Color("#23534f") if primary else Color("#1b303c"), Color("#4b6d74"), 7))
	button.add_theme_stylebox_override("hover", _style(Color("#2b4854"), CYAN, 7))
	button.add_theme_stylebox_override("pressed", _style(Color("#326c62"), CYAN, 7))
	button.add_theme_stylebox_override("disabled", _style(Color("#15232d"), Color("#3d5059"), 7))
	var focus := _style(Color.TRANSPARENT, GOLD, 7)
	focus.set_border_width_all(2)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	return button
