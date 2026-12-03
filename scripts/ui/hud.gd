class_name Hud
extends CanvasLayer
## HUD robota: batéria, nabíjanie UCM Blastera, pole na odpoveď, hlásenia,
## úvodná obrazovka tutoriálu, pauza a výsledky.

signal answer_submitted(text: String)
signal next_target
signal ult_requested
signal intro_done
signal retry_pressed
signal continue_pressed
signal menu_pressed

const LOG_LINES := 4
const LOG_TIME := 6.0
const RANK_COLORS := {"P": Color(1.0, 0.92, 0.15), "S": Color(1.0, 0.82, 0.25), "A": Color(1.0, 0.35, 0.3), "B": Color(0.3, 0.9, 1.0), "C": Color(0.4, 1.0, 0.6), "D": Color(0.6, 0.6, 0.7)}
## Listy snímok pixelfx pre hodnotenie P: [cesta, veľkosť snímky, stĺpce, snímky, slučka, stred].
const P_SHEETS := {
	"sun": ["res://assets/ui/prank/sunburst.png", Vector2i(128, 128), 11, 120, true, Vector2i(64, 64)],
	"crit": ["res://assets/ui/prank/crit-hit.png", Vector2i(216, 136), 5, 28, false, Vector2i(86, 76)],
	"impact": ["res://assets/ui/prank/impact-frame.png", Vector2i(320, 180), 3, 10, false, Vector2i(0, 0)],
	"firework": ["res://assets/ui/prank/firework-burst.png", Vector2i(240, 248), 11, 109, false, Vector2i(120, 100)],
}
const WHEEL_SIZE := 280.0
const COLORS := FractionBar.COLORS

var camera: Camera3D

var _tags: Dictionary = {}
## Šípky na okraji obrazovky k nepriateľom mimo záberu (aj za chrbtom); čím bližšie, tým väčšie a červenšie.
var _arrows: Dictionary = {}
var _cinematic := false
var _intro_pages: Array = []
var _page := 0
var _intro_open := false
var _result_open := false
var _ult_ready := false
var _message_tween: Tween
var _sheet_frames: Dictionary = {}
var _wheel := AnswerWheel.new()
## Rozcestie: [tabuľa, bod v 3D] pre každú cestu a zameriavač v strede obrazovky.
var _paths: Array = []
var _crosshair: Label = null
## Opravovaný diel zhora: štítok s príkladom vedľa diery, nech nezakrýva káble.
var tag_beside := false
var reserve_log_space := false
## Časový limit bossa 3 (MELTDOWN) pod cieľom levelu; skrytý, kým ho level nespustí.
var meltdown := MeltdownBar.new()
## Nadpis výsledkov pri prehre (roztavený reaktor ho zmení).
var lose_title := "BATÉRIA VYBITÁ"
## Životy strážcu hore v strede: rovnaká batéria ako R-7, jeden článok = jedna správna odpoveď.
var _boss_box: VBoxContainer = null
var _boss_battery: Battery = null

@onready var _root: Control = $Root
@onready var _tags_layer: Control = %Tags
@onready var _battery: Battery = %Battery
@onready var _objective: Label = %Objective
@onready var _log: VBoxContainer = %Log
@onready var _pips: HBoxContainer = %Pips
@onready var _ult_hint: Label = %UltHint
@onready var _answer: AnswerField = %Answer
@onready var _answer_box: PanelContainer = %AnswerBox
@onready var _message: PanelContainer = %Message
@onready var _message_title: Label = %MessageTitle
@onready var _message_body: Label = %MessageBody
@onready var _intro: PanelContainer = %Intro
@onready var _intro_title: Label = %IntroTitle
@onready var _intro_text: Label = %IntroText
@onready var _intro_strip: FractionStrip = %IntroStrip
@onready var _intro_page: Label = %IntroPage
@onready var _pause: PanelContainer = %Pause
@onready var _result: PanelContainer = %Result
@onready var _result_title: Label = %ResultTitle
@onready var _result_rows: GridContainer = %ResultRows


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_answer.submitted.connect(func(text: String) -> void: answer_submitted.emit(text))
	_answer.next_target.connect(func() -> void: next_target.emit())
	_wheel.picked.connect(func(text: String) -> void: answer_submitted.emit(text))
	_wheel.next_target.connect(func() -> void: next_target.emit())
	_wheel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_wheel.offset_left = -WHEEL_SIZE / 2.0
	_wheel.offset_right = WHEEL_SIZE / 2.0
	_wheel.offset_top = -WHEEL_SIZE - 8.0
	_wheel.offset_bottom = -8.0
	_wheel.visible = Settings.assist
	_answer_box.visible = false  # ukáže sa až s prvým cieľom (set_target)
	if Settings.assist:
		# Koleso je vyššie ako pole na odpoveď, hlásenie posunieme nad neho.
		_message.offset_top -= WHEEL_SIZE - 126.0
		_message.offset_bottom -= WHEEL_SIZE - 126.0
	_root.add_child(_wheel)
	_root.add_child(meltdown)
	meltdown.visibility_changed.connect(_shift_log)
	%NextButton.pressed.connect(_next_page)
	%BackButton.pressed.connect(_previous_page)
	%ResumeButton.pressed.connect(_toggle_pause)
	%PauseMenuButton.pressed.connect(func() -> void: menu_pressed.emit())
	%RetryButton.pressed.connect(func() -> void: retry_pressed.emit())
	%ContinueButton.pressed.connect(func() -> void: continue_pressed.emit())
	%MenuButton.pressed.connect(func() -> void: menu_pressed.emit())
	set_ult_charge(0, 3)


func _process(_delta: float) -> void:
	_place_tags()
	if _ult_ready:
		_ult_hint.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() / 150.0)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	if _intro_open:
		if key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_RIGHT]:
			_next_page()
		elif key.keycode == KEY_LEFT:
			_previous_page()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_ESCAPE and not _result_open:
		_toggle_pause()
		get_viewport().set_input_as_handled()
	elif key.physical_keycode == KEY_Q and not get_tree().paused and not _result_open:
		ult_requested.emit()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- Úvod tutoriálu

## Strany úvodu môžu mať vzorec (items) aj nákres článkov (bars: [dieliky, nabité, farba]).
func show_intro(pages: Array) -> void:
	_intro_pages = pages
	_page = 0
	_intro_open = true
	_intro.visible = true
	_show_page()


func _show_page() -> void:
	var page: Dictionary = _intro_pages[_page]
	_intro_title.text = page.get("title", "")
	_intro_text.text = page.get("text", "")
	var items: Array = []
	for item: Variant in page.get("items", []):
		if item is Array:
			var color: Color = COLORS.get(item[2] if item.size() > 2 else "white", COLORS["white"])
			items.append(FractionStrip.fraction(item[0], item[1], color))
		else:
			items.append(item)
	_intro_strip.items = items
	_intro_strip.visible = not items.is_empty()
	FractionBar.show_examples(%IntroBars, page.get("bars", []), Vector2(440, 36))
	_intro_page.text = "%d / %d" % [_page + 1, _intro_pages.size()]
	%BackButton.disabled = _page == 0
	%NextButton.text = "Štart" if _page == _intro_pages.size() - 1 else "Ďalej"
	Audio.sfx("voice")


func _next_page() -> void:
	if _page < _intro_pages.size() - 1:
		_page += 1
		_show_page()
		return
	_intro_open = false
	_intro.visible = false
	Audio.sfx("ui_select")
	intro_done.emit()


func _previous_page() -> void:
	if _page > 0:
		_page -= 1
		_show_page()


# ---------------------------------------------------------------- Stav hry

func set_cells(value: int, spark := false) -> void:
	_battery.set_cells(value, spark)


## Batéria strážcu (prvé volanie ju postaví); value = koľko správnych odpovedí ešte treba.
func set_boss(title: String, value: int, total: int) -> void:
	if _boss_box == null:
		_boss_box = VBoxContainer.new()
		_boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_boss_box.offset_left = -MeltdownBar.WIDTH / 2.0
		_boss_box.offset_right = MeltdownBar.WIDTH / 2.0
		_boss_box.offset_top = 50.0
		_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_boss_box.add_theme_constant_override("separation", 2)
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 20)
		label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
		_boss_box.add_child(label)
		_boss_battery = Battery.new()
		_boss_battery.bar = Vector2(MeltdownBar.WIDTH - 14.0, 16)
		_boss_battery.max_cells = total
		_boss_battery.cells = total
		_boss_box.add_child(_boss_battery)
		_root.add_child(_boss_box)
		_boss_box.visibility_changed.connect(_shift_log)
		_shift_log()
	(_boss_box.get_child(0) as Label).text = title
	if value != _boss_battery.cells:
		_boss_battery.set_cells(value)


## Hlásenia vpravo hore pod pás strážcu alebo MELTDOWN, nech ho dlhé riadky neprekryjú.
func _shift_log() -> void:
	var shift := 40.0 if meltdown.visible or (_boss_box != null and _boss_box.visible) else 0.0
	_log.offset_top = 56.0 + shift
	_log.offset_bottom = 180.0 + shift


func set_objective(text: String) -> void:
	_objective.text = text


func show_weapon(on: bool) -> void:
	_pips.get_parent().visible = on and not _cinematic


## Záber zvonka (náraz meteoritu): bez batérie, cieľa a blastera, hlásenia ostanú.
func set_cinematic(on: bool) -> void:
	_cinematic = on
	_battery.get_parent().visible = not on
	_objective.visible = not on
	meltdown.visible = meltdown.active and not on
	if _boss_box != null:
		_boss_box.visible = not on
	show_weapon(true)


func set_ult_charge(charge: int, needed: int) -> void:
	var pips := _pips.get_children()
	for i in pips.size():
		(pips[i] as ColorRect).color = Color(0.3, 0.75, 1.0) if i < charge else Color(0.12, 0.12, 0.16)
	_ult_ready = charge >= needed
	_ult_hint.text = "Q · VYSTRELIŤ" if _ult_ready else "ešte %d %s" % [needed - charge, "správna" if needed - charge == 1 else "správne"]  # krátke: dlhší text vbehol pod úvodný panel
	_ult_hint.add_theme_color_override("font_color", Color(0.4, 0.9, 1.0) if _ult_ready else Color(0.55, 0.58, 0.65))
	if not _ult_ready:
		_ult_hint.modulate.a = 1.0


## Riadok v logu robota vpravo hore. Občas sem pribudne aj binárna hláška.
func log_line(text: String, color := Color(0.6, 0.95, 1.0)) -> void:
	var line := Label.new()
	line.text = "> " + text
	line.add_theme_font_size_override("font_size", 18)
	line.add_theme_color_override("font_color", color)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_log.add_child(line)
	while _log.get_child_count() > LOG_LINES:
		_log.get_child(0).free()
	var tween := line.create_tween()
	tween.tween_interval(LOG_TIME)
	tween.tween_property(line, "modulate:a", 0.0, 1.0)
	tween.tween_callback(line.queue_free)


func add_tag(enemy: Enemy) -> void:
	remove_tag(enemy)
	var tag := EnemyTag.new()
	tag.enemy = enemy
	_tags_layer.add_child(tag)
	_tags[enemy] = tag


func remove_tag(enemy: Enemy) -> void:
	if _tags.has(enemy):
		_tags[enemy].queue_free()
		_tags.erase(enemy)
	if _arrows.has(enemy):
		_arrows[enemy].queue_free()
		_arrows.erase(enemy)


func set_target(enemy: Enemy) -> void:
	for other: Enemy in _tags:
		_tags[other].is_target = other == enemy
	if enemy != null and _tags.has(enemy):
		_tags_layer.move_child(_tags[enemy], -1)
	_answer.enabled = enemy != null and not _result_open and not Settings.assist
	_answer_box.visible = _answer.enabled
	_wheel.enabled = enemy != null and not _result_open and Settings.assist
	if Settings.assist:
		_wheel.set_choices(enemy.problem.options(Settings.WHEEL_CHOICES[Settings.difficulty]) if _wheel.enabled else [])


func clear_answer() -> void:
	_answer.clear()


func show_correct() -> void:
	_answer.clear()
	_show_message("SPRÁVNE", "", Color(0.35, 1.0, 0.7), 1.0)


func show_error(explanation: String) -> void:
	_answer.clear()
	_show_message("ERROR · chyba výpočtu", explanation, Color(1.0, 0.3, 0.35), 6.0)


func show_notice(title: String, body: String) -> void:
	_show_message(title, body, Color(1.0, 0.8, 0.35), 3.0)


## Riadky: [názov, číslo, druh ("percent" | "time" | "count"), známka S–D alebo ""].
## Riadky naskakujú po jednom, číslo sa napočíta a pri ňom sa vrazí známka.
## `can_continue` ukáže tlačidlo Pokračovať; `rank` je celkové hodnotenie na konci.
func show_results(won: bool, rows: Array, win_title := "KALIBRÁCIA DOKONČENÁ", can_continue := false, rank := "", mistakes: Array[String] = []) -> void:
	_result_open = true
	_answer.enabled = false
	_answer_box.visible = false
	_wheel.visible = false
	_message.visible = false
	_tags_layer.visible = false
	_result.visible = true
	meltdown.visible = false
	if _boss_box != null:
		_boss_box.visible = false
	_result_title.text = win_title if won else lose_title
	_result_title.add_theme_color_override("font_color", Color(0.35, 1.0, 0.75) if won else Color(1.0, 0.35, 0.4))
	var rank_label: Label = %Rank
	rank_label.visible = not rank.is_empty()
	# Text hneď, aby sa rozloženie ustálilo skôr, než písmeno dopadne (kontajner by zrušil jeho zväčšenie).
	rank_label.text = rank
	rank_label.add_theme_color_override("font_color", RANK_COLORS.get(rank, Color.WHITE))
	rank_label.modulate.a = 0.0
	%ContinueButton.visible = can_continue
	if not mistakes.is_empty():  # zopakovanie: posledné chyby so správnym výsledkom
		var review := Label.new()
		review.text = "Zopakuj si:  " + "   ·   ".join(mistakes.slice(-3))
		review.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		review.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		review.add_theme_font_size_override("font_size", 17)
		review.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
		%ContinueButton.get_parent().add_child(review)
		review.get_parent().move_child(review, %ContinueButton.get_index())
	(%ContinueButton if can_continue else %RetryButton).grab_focus()
	var tween := create_tween()
	for row: Array in rows:
		var cells: Array[Label] = [_row_cell(row[0], 22, HORIZONTAL_ALIGNMENT_LEFT), _row_cell("", 22, HORIZONTAL_ALIGNMENT_RIGHT), _row_cell("", 26, HORIZONTAL_ALIGNMENT_CENTER)]
		tween.tween_interval(0.15)
		tween.tween_callback(func() -> void:
			for cell in cells:
				cell.modulate.a = 1.0
			Audio.sfx("tick"))
		tween.tween_method(func(value: float) -> void: cells[1].text = _stat_text(value, row[2]), 0.0, float(row[1]), 0.4)
		if not str(row[3]).is_empty():
			tween.tween_callback(func() -> void:
				cells[2].text = row[3]
				cells[2].add_theme_color_override("font_color", RANK_COLORS.get(row[3], Color.WHITE))
				Audio.sfx("tick", 0.6))
	if not rank.is_empty():
		tween.tween_interval(0.45)
		tween.tween_callback(_stamp_p if rank == "P" else _stamp_rank.bind(rank))


func _row_cell(text: String, font_size: int, align: HorizontalAlignment) -> Label:
	var cell := Label.new()
	cell.text = text
	cell.horizontal_alignment = align
	cell.custom_minimum_size.x = 40 if align == HORIZONTAL_ALIGNMENT_CENTER else 0
	cell.add_theme_font_size_override("font_size", font_size)
	cell.modulate.a = 0.0
	_result_rows.add_child(cell)
	return cell


func _stat_text(value: float, kind: String) -> String:
	var whole := roundi(value)
	match kind:
		"percent":
			return "%d %%" % whole
		"time":
			return "%d:%02d" % [whole / 60, whole % 60]
	return str(whole)


func _stamp_rank(rank: String) -> void:
	var label: Label = %Rank
	label.pivot_offset = label.size / 2.0
	label.scale = Vector2.ONE * 6.0
	label.rotation = -0.35
	# Písmeno spadne z obrovskej veľkosti a pri dopade otrasie panelom.
	var tween := label.create_tween().set_parallel().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tween.tween_property(label, "scale", Vector2.ONE, 0.16)
	tween.tween_property(label, "rotation", -0.12, 0.16)
	tween.tween_property(label, "modulate:a", 1.0, 0.08)
	# Stred písmena: bod otáčania sa pri zväčšení ani otočení nehýbe (get_global_rect by zväčšenie ignoroval).
	tween.chain().tween_callback(_rank_impact.bind(label.get_global_transform() * label.pivot_offset, RANK_COLORS.get(rank, Color.WHITE)))


## Dopad písmena: zvuk, záblesk cez obrazovku, rázová vlna a otras panela výsledkov.
func _rank_impact(center: Vector2, color: Color) -> void:
	Audio.sfx("rank")
	var flash := ColorRect.new()
	flash.color = Color(color, 0.45)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(flash)
	var ring := Control.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.draw.connect(func() -> void:
		var t: float = ring.get_meta("t", 0.0)
		for i in 2:
			ring.draw_arc(center - ring.global_position, 30.0 + 260.0 * t * (1.0 - 0.3 * i), 0, TAU, 64, Color(color, (1.0 - t) * (0.9 - 0.4 * i)), 10.0 * (1.0 - t) + 1.0))
	_root.add_child(ring)
	var home := _result.position
	var tween := create_tween().set_parallel()
	tween.tween_property(flash, "color:a", 0.0, 0.35)
	tween.tween_method(func(t: float) -> void:
		ring.set_meta("t", t)
		ring.queue_redraw(), 0.0, 1.0, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_method(func(t: float) -> void:
		_result.position = home + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 14.0 * (1.0 - t), 0.0, 1.0, 0.35)
	tween.chain().tween_callback(func() -> void:
		_result.position = home
		flash.queue_free()
		ring.queue_free())


## P (perfektné, všetko S): obrazovka stmavne, písmeno sa roztočí z obrovskej veľkosti a dopadne
## s anime zábleskom a kritickým zásahom, za ním sa točí zlaté slnko, okolo vybuchujú ohňostroje
## a pod ním pulzuje PERFEKTNÉ. Efekty sú listy snímok z pixelfx.
func _stamp_p() -> void:
	var label: Label = %Rank
	var color: Color = RANK_COLORS["P"]
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_root.move_child(dim, _result.get_index())  # pod panel výsledkov
	Audio.sfx("ult_charge")
	await create_tween().tween_property(dim, "color:a", 0.7, 0.6).finished
	label.pivot_offset = label.size / 2.0
	label.scale = Vector2.ONE * 10.0
	label.rotation = -TAU
	var drop := label.create_tween().set_parallel().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	drop.tween_property(label, "scale", Vector2.ONE, 0.35)
	drop.tween_property(label, "rotation", -0.12, 0.35)
	drop.tween_property(label, "modulate:a", 1.0, 0.1)
	await drop.finished
	var center := label.get_global_transform() * label.pivot_offset
	Audio.sfx("explosion_boss")
	_rank_impact(center, color)
	var screen := _root.size
	_sheet("impact", _root, Vector2.ZERO, screen.x / 320.0)
	_sheet("crit", _root, center, 3.0)
	# Zlaté slnko za písmenom, pomaly sa otáča.
	var sun := _sheet("sun", label, label.pivot_offset, 3.2)
	sun.show_behind_parent = true
	sun.create_tween().set_loops().tween_property(sun, "rotation", TAU, 14.0).as_relative()
	label.create_tween().set_loops().tween_property(label, "modulate", Color(1.5, 1.5, 1.2), 0.5).from(Color.WHITE).set_trans(Tween.TRANS_SINE)
	var caption := Label.new()
	caption.text = "PERFEKTNÉ"
	caption.add_theme_font_size_override("font_size", 36)
	caption.add_theme_color_override("font_color", color)
	caption.add_theme_color_override("font_outline_color", Color(0.35, 0.15, 0.0))
	caption.add_theme_constant_override("outline_size", 10)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(caption)
	caption.position = center + Vector2(-caption.get_minimum_size().x / 2.0, label.size.y * 0.42)
	caption.pivot_offset = caption.get_minimum_size() / 2.0
	caption.create_tween().tween_property(caption, "scale", Vector2.ONE, 0.25).from(Vector2.ONE * 2.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.35, false).timeout
	Audio.sfx("rank", 1.3)
	_rank_impact(center, Color.WHITE)
	# Ohňostroje okolo panela, jeden po druhom.
	for spot: Vector2 in [Vector2(0.2, 0.3), Vector2(0.8, 0.25), Vector2(0.3, 0.75), Vector2(0.75, 0.7)]:
		await get_tree().create_timer(0.3, false).timeout
		var firework := _sheet("firework", _root, screen * spot, 2.0)
		_root.move_child(firework, _result.get_index())  # za panelom, nech text ostane čitateľný
		Audio.sfx("explosion_small_01", randf_range(1.2, 1.5))


## Animácia z listu snímok pixelfx; jednorazová sa po dohraní zmaže.
func _sheet(id: String, parent: Node, at: Vector2, size: float) -> AnimatedSprite2D:
	var info: Array = P_SHEETS[id]
	if not _sheet_frames.has(id):
		var texture: Texture2D = load(info[0])
		var cell: Vector2i = info[1]
		var frames := SpriteFrames.new()
		frames.set_animation_loop(&"default", info[4])
		frames.set_animation_speed(&"default", 30.0)
		for i: int in info[3]:
			var frame := AtlasTexture.new()
			frame.atlas = texture
			frame.region = Rect2(Vector2(i % info[2], i / info[2]) * Vector2(cell), cell)
			frames.add_frame(&"default", frame)
		_sheet_frames[id] = frames
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = _sheet_frames[id]
	sprite.centered = false
	sprite.offset = -Vector2(info[5])
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = at
	sprite.scale = Vector2.ONE * size
	parent.add_child(sprite)
	sprite.play(&"default")
	if not info[4]:
		sprite.animation_finished.connect(sprite.queue_free)
	return sprite


func _show_message(title: String, body: String, color: Color, duration: float) -> void:
	_message.visible = true
	_message_title.text = title
	_message_title.add_theme_color_override("font_color", color)
	_message.self_modulate = color.lerp(Color.WHITE, 0.4)  # rámik v farbe hlásenia
	_message_body.text = body
	_message_body.visible = not body.is_empty()
	if _message_tween != null:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(duration)
	_message_tween.tween_callback(func() -> void: _message.visible = false)


func _toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	_pause.visible = get_tree().paused
	var paused := get_tree().paused
	_answer.set_process_input(not paused)
	_wheel.set_process_input(not paused)
	# Počas pauzy sa nedá odpovedať: koleso aj pole schováme, po pauze sa vrátia.
	_wheel.visible = Settings.assist and not paused and not _result_open
	_answer_box.visible = _answer.enabled and not paused
	if get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # pri rozhliadaní na rozcestí je myš zachytená
		%ResumeButton.grab_focus()


## Tabule ciest na rozcestí: `paths` = [{"point": Vector3, "title": String, "info": String}].
func show_paths(paths: Array) -> void:
	for path: Dictionary in paths:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.01, 0.01, 0.02, 0.88)
		style.set_content_margin_all(10)
		var board := PanelContainer.new()
		board.mouse_filter = Control.MOUSE_FILTER_IGNORE
		board.add_theme_stylebox_override("panel", style)
		var text := Label.new()
		text.text = "%s\n%s" % [path["title"], path["info"]]
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.add_theme_font_size_override("font_size", 18)
		board.add_child(text)
		_tags_layer.add_child(board)
		_paths.append([board, path["point"]])
	_crosshair = Label.new()
	_crosshair.text = "+"
	_crosshair.add_theme_font_size_override("font_size", 34)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_crosshair)
	highlight_path(-1)


## Zvýrazní cestu pod zameriavačom (-1 = žiadna).
func highlight_path(index: int) -> void:
	for i in _paths.size():
		var board: PanelContainer = _paths[i][0]
		var on := i == index
		var style := board.get_theme_stylebox("panel") as StyleBoxFlat
		style.border_color = EnemyTag.TARGET if on else EnemyTag.IDLE
		style.set_border_width_all(3 if on else 1)
		board.get_child(0).add_theme_color_override("font_color", EnemyTag.TARGET if on else EnemyTag.IDLE.lightened(0.3))
		board.modulate.a = 1.0 if on else 0.8
	if _crosshair != null:
		_crosshair.add_theme_color_override("font_color", EnemyTag.TARGET if index >= 0 else Color(1, 1, 1, 0.7))


func hide_paths() -> void:
	for path: Array in _paths:
		path[0].queue_free()
	_paths.clear()
	if _crosshair != null:
		_crosshair.queue_free()
		_crosshair = null


func _place_tags() -> void:
	if camera == null:
		return
	var view := camera.get_viewport().get_visible_rect().size
	var to_hud := _root.size / view
	for path: Array in _paths:
		var board: PanelContainer = path[0]
		board.visible = not camera.is_position_behind(path[1])
		board.position = camera.unproject_position(path[1]) * to_hud - board.size / 2.0
	if _crosshair != null:
		_crosshair.position = (_root.size - _crosshair.size) / 2.0
	# Cieľ ide prvý, ostatné štítky sa od neho (a od seba) odsunú bokom, aby sa príklady neprekrývali.
	var order: Array = _tags.keys()
	order.sort_custom(func(a: Enemy, b: Enemy) -> bool: return _tags[a].is_target and not _tags[b].is_target)
	var placed: Array[Rect2] = []
	for enemy: Enemy in order:
		var tag: EnemyTag = _tags[enemy]
		var head := enemy.head_position()
		var behind := camera.is_position_behind(head)
		var point := camera.unproject_position(head) * to_hud
		# Hlava kúsok nad okrajom (blízky vysoký robot) sa ešte ráta: štítok sa pritlačí k okraju.
		var off := behind or not Rect2(-_root.size * 0.25, _root.size * 1.5).has_point(point)
		_point_arrow(enemy, head, off and not get_tree().paused)
		tag.visible = not off  # mimo záberu ukáže smer šípka (štítok pri okraji by zakryl HUD)
		if not tag.visible:
			continue
		var pos := point - Vector2(tag.size.x / 2.0, tag.size.y)
		if tag_beside and enemy.is_repair():
			pos = point + Vector2(_root.size.y * 0.3, -tag.size.y / 2.0)
		var bottom := WHEEL_SIZE + 20.0 if Settings.assist else 170.0
		var low := Vector2(8, 110 if meltdown.visible or (_boss_box != null and _boss_box.visible) else 70)  # pod batériu strážcu / MELTDOWN
		var high := _root.size - tag.size - Vector2(8, bottom)
		pos = pos.clamp(low, high)
		if reserve_log_space and _log.get_child_count() > 0:
			var last_line := _log.get_child(-1) as Label
			var log_area := _log.get_global_rect()
			log_area.end.y = last_line.get_global_rect().end.y
			if Rect2(pos, tag.size).intersects(log_area):
				pos.y = minf(log_area.end.y + 8.0, high.y)
		for other in placed:  # shortcut: jeden prechod, pri troch a viac štítkoch na kope sa môžu ešte dotýkať
			var rect := Rect2(pos, tag.size)
			if rect.intersects(other):
				pos.x = other.end.x + 6.0 if rect.get_center().x >= other.get_center().x else other.position.x - tag.size.x - 6.0
		tag.position = pos.clamp(low, high)
		placed.append(Rect2(tag.position, tag.size))


func _point_arrow(enemy: Enemy, head: Vector3, show: bool) -> void:
	var arrow: Polygon2D = _arrows.get(enemy)
	if arrow == null:
		if not show:
			return
		arrow = Polygon2D.new()
		arrow.polygon = PackedVector2Array([Vector2(16, 0), Vector2(-9, -11), Vector2(-4, 0), Vector2(-9, 11)])
		_tags_layer.add_child(arrow)
		_arrows[enemy] = arrow
	arrow.visible = show
	if not show:
		return
	var local := camera.to_local(head)
	var dir := Vector2(local.x, -local.y)
	if local.z > 0.0 and absf(dir.x) < 0.01:  # presne za chrbtom: šípka dole
		dir = Vector2.DOWN
	dir = dir.normalized()
	var half := _root.size / 2.0 - Vector2(36, 90)
	var reach := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	arrow.position = _root.size / 2.0 + dir * reach
	arrow.rotation = dir.angle()
	var near := enemy.danger()
	arrow.scale = Vector2.ONE * lerpf(1.2, 2.0, near)
	arrow.color = (EnemyTag.TARGET if _tags.has(enemy) and _tags[enemy].is_target else EnemyTag.IDLE.lerp(EnemyTag.PARRY, near))
	arrow.modulate.a = 1.0 if near < 0.6 else 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.008))
