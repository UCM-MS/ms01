extends Node
## Prejde interaktívne ukážky v lekciách ako hráč (krátenie v prológu, porovnávanie): skúsi zlé aj
## správne voľby a skontroluje, čo sa stalo s dielikmi, pásom zlomkov a spätnou väzbou.
##   godot --path . res://tests/lesson_demo_test.tscn
## Premenná ZK_SHOT_DIR = priečinok na screenshoty (pri zlučovaní a rezaní aj snímky po 0,1 s).

const LESSON_SCENE := "res://scenes/ui/prologue.tscn"
const COMPARE_LESSON := "res://data/lessons/porovnavanie.json"

var _shot_dir := OS.get_environment("ZK_SHOT_DIR")
var _errors: Array[String] = []


func _ready() -> void:
	var tree := get_tree()
	get_parent().remove_child.call_deferred(self)
	tree.root.add_child.call_deferred(self)
	await tree.process_frame
	await tree.process_frame
	tree.current_scene = null
	Campaign.save_path = "user://campaign_test.cfg"  # ako smoke test: nezmazať uloženú hru hráča
	_test_groups()
	await _test_reducing()
	await _test_comparing()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Campaign.save_path))
	print("LESSON DEMO ", "OK" if _errors.is_empty() else "CHYBY: " + str(_errors))
	get_tree().quit(0 if _errors.is_empty() else 1)


## Ktoré skupiny pri zlučovaní nejdú (neúplná na konci alebo len čiastočne nabitá).
func _test_groups() -> void:
	_check(FractionDemo.bad_groups(4, 8, 2).is_empty(), "4/8 po 2 by malo ísť")
	_check(FractionDemo.bad_groups(6, 9, 2) == [4], "6/9 po 2: neúplná má byť len posledná skupina")
	_check(FractionDemo.bad_groups(5, 6, 2) == [2], "5/6 po 2: napoly nabitá má byť tretia skupina")
	_check(FractionDemo.bad_groups(6, 9, 3).is_empty(), "6/9 po 3 by malo ísť")
	_check(FractionDemo._parts_cannot(4) == "4 dieliky sa nedajú", "Zlý tvar pre 4 dieliky")
	_check(FractionDemo._parts_cannot(9) == "9 dielikov sa nedá", "Zlý tvar pre 9 dielikov")


## Prológ, strany 8–10: zlučovanie po dvoch, zlý a správny deliteľ, postupné krátenie.
func _test_reducing() -> void:
	var lesson := await _open(Campaign.FIRST_LESSON)
	var demo: FractionDemo = lesson.get_node("%Demo")
	var feedback: Label = lesson.get_node("%Feedback")

	lesson._show_page(7)  # Krátenie = zlučovanie: 4/8, len deliteľ 2
	await _wait(0.4)
	_check(demo.visible and demo.running() and not lesson.get_node("%Wheel").visible, "Ukážka sa neukázala namiesto kolesa")
	_check(not lesson.get_node("%Next").visible, "Ďalej je vidieť pred dokončením ukážky")
	await _shot("30_merge_start")
	await _key(KEY_1)
	await _burst("31_merge", 9)
	await _idle(demo)
	_check(_fraction(demo) == [2, 4], "4/8 po 2 nedalo 2/4")
	await _key(KEY_1)
	await _idle(demo)
	_check(_fraction(demo) == [1, 2] and lesson._solved and lesson.get_node("%Next").visible, "2/4 po 2 nedalo 1/2 alebo sa nedá ísť ďalej")
	_check(feedback.text.begins_with("Hotovo! 1/2"), "Chýba hlásenie základného tvaru: " + feedback.text)
	_check(demo._labels == [": 2"], "Voľba po dokončení stratila nápis: " + str(demo._labels))
	await _shot("32_merge_done")

	await _key(KEY_ENTER)  # Čím deliť?: 6/9 s voľbami 2, 3, 5
	await _wait(0.4)
	_check(lesson.get_node("%Title").text == "Čím deliť?", "Enter neprešiel na stranu Čím deliť?")
	await _key(KEY_1)  # po 2: 9 dielikov nejde
	await _wait(0.5)
	await _shot("33_wrong_divisor")
	await _idle(demo)
	_check(_fraction(demo) == [6, 9] and 0 in demo._tried, "Zlý deliteľ 2 zmenil zlomok alebo sa neoznačil")
	_check(demo._selected == 1, "Po zlej voľbe sa výber neposunul na ďalšiu (Enter by skúšal stále :2)")
	_check(feedback.text.begins_with("9 dielikov sa nedá"), "Zlé vysvetlenie pre deliteľa 2: " + feedback.text)
	await _key(KEY_3)  # po 5: tiež nie
	await _idle(demo)
	_check(_fraction(demo) == [6, 9] and 2 in demo._tried, "Zlý deliteľ 5 zmenil zlomok")
	await _key(KEY_2)  # po 3: ide
	await _idle(demo)
	_check(_fraction(demo) == [2, 3] and lesson._solved, "6/9 po 3 nedalo 2/3")
	await _shot("34_divisor_done")

	await _key(KEY_ENTER)  # Kráť postupne: 12/18
	await _wait(0.4)
	await _key(KEY_2)  # po 3 -> 4/6
	await _idle(demo)
	_check(_fraction(demo) == [4, 6] and not lesson._solved, "12/18 po 3 nedalo 4/6 alebo skončilo priskoro")
	await _key(KEY_1)  # po 2 -> 2/3
	await _idle(demo)
	_check(_fraction(demo) == [2, 3] and lesson._solved, "4/6 po 2 nedalo 2/3")
	await _shot("35_stepwise_done")

	await _key(KEY_ENTER)  # Pripravený
	await _wait(0.3)
	await _key(KEY_ENTER)
	await _wait(1.0)
	_check(Campaign.FIRST_LESSON in Campaign.lessons_done, "Prológ sa po ukážkach nedokončil")


## Lekcia porovnávania: rovnaký menovateľ, rovnaký čitateľ, rozširovanie a rôzne menovatele.
func _test_comparing() -> void:
	var lesson := await _open(COMPARE_LESSON)
	var demo: FractionDemo = lesson.get_node("%Demo")
	var feedback: Label = lesson.get_node("%Feedback")

	# 3/7 ? 5/7
	_check(demo.visible and demo._step == FractionDemo.Step.SIGN, "Porovnanie s rovnakým menovateľom nezačalo znakom")
	await _key(KEY_3)  # >: zle
	await _wait(0.2)
	_check(not lesson._solved and feedback.text.begins_with("Ešte nie. Dieliky sú rovnako veľké"), "Zlý znak: " + feedback.text)
	await _key(KEY_1)  # <: správne
	await _wait(0.6)
	_check(lesson._solved and demo._sign == "<", "3/7 < 5/7 sa neuznalo")
	await _shot("40_same_denominator")

	await _key(KEY_ENTER)  # Skús to (koleso): preskočí ho test kolesa v smoke teste
	await _wait(0.3)
	lesson._show_page(2)  # 2/3 ? 2/5
	await _wait(0.3)
	await _key(KEY_1)
	await _wait(0.2)
	_check(feedback.text.contains("Ktoré sú väčšie"), "Chýba rada pre rovnaký čitateľ: " + feedback.text)
	await _key(KEY_3)
	await _wait(0.6)
	_check(lesson._solved and demo._sign == ">", "2/3 > 2/5 sa neuznalo")
	await _shot("41_same_numerator")

	await _key(KEY_ENTER)  # Rozširovanie = rozrezanie: 2/5 na 8, 10 alebo 12
	await _wait(0.4)
	await _key(KEY_1)  # na 8: nejde
	await _wait(0.4)
	await _shot("42_wrong_cut")
	await _idle(demo)
	_check(_fraction(demo) == [2, 5] and feedback.text.begins_with("5 dielikov sa nedá rozrezať na 8"), "Zlý rez: " + feedback.text)
	await _key(KEY_2)  # na 10: ide
	await _burst("43_cut", 9)
	await _idle(demo)
	_check(_fraction(demo) == [4, 10] and lesson._solved, "2/5 sa nerozšírilo na 4/10")
	await _shot("44_cut_done")

	await _key(KEY_ENTER)  # Rôzne menovatele: 3/4 ? 2/3, rezy na 7, 10 alebo 12
	await _wait(0.4)
	_check(demo._step == FractionDemo.Step.CUT, "Pri rôznych menovateľoch sa nezačalo rezaním")
	await _key(KEY_2)  # na 10: nejde (4 dieliky)
	await _idle(demo)
	_check(feedback.text.begins_with("4 dieliky sa nedajú rozrezať na 10"), "Zlý rez pri porovnaní: " + feedback.text)
	await _key(KEY_3)  # na 12: ide
	await _idle(demo)
	_check(_fraction(demo, 0) == [9, 12] and _fraction(demo, 1) == [8, 12] and demo._step == FractionDemo.Step.SIGN,
		"Rezanie na 12 nedalo 9/12 a 8/12")
	await _shot("45_common_denominator")
	await _key(KEY_3)  # >
	await _wait(0.7)
	_check(lesson._solved and feedback.text == "Správne! 9/12 > 8/12, takže 3/4 > 2/3.", "Záver porovnania: " + feedback.text)
	await _shot("46_compare_done")


func _open(path: String) -> Node:
	Campaign.lesson = path
	Campaign.after_lesson = "res://scenes/ui/main_menu.tscn"
	Settings.go_to(LESSON_SCENE)
	await _wait(0.7)
	_check(get_tree().current_scene.name == "Prologue", "Lekcia %s sa neotvorila" % path)
	return get_tree().current_scene


func _fraction(demo: FractionDemo, index := 0) -> Array:
	return [demo._bars[index].num, demo._bars[index].den]


## Počká, kým ukážka dohrá animáciu.
func _idle(demo: FractionDemo) -> void:
	for i in 60:
		await _wait(0.05)
		if not demo._busy:
			return
	_check(false, "Ukážka zostala zaseknutá v animácii")


func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	event.physical_keycode = keycode
	Input.parse_input_event(event)
	await get_tree().process_frame
	await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(condition: bool, message: String) -> void:
	if not condition:
		_errors.append(message)
		printerr("CHYBA: ", message)


func _shot(shot_name: String) -> void:
	if _shot_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shot_dir.path_join(shot_name + ".png"))


## Snímky animácie po 0,1 s.
func _burst(prefix: String, count: int) -> void:
	for frame in count:
		await _shot("%s_%d" % [prefix, frame])
		await _wait(0.1)
