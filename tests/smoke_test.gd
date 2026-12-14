extends Node
## Prejde menu, základňu (lekcia, výťah) aj celý tutoriál ako hráč (klávesy idú cez Input) a skontroluje pravidlá.
##   godot --path . res://tests/smoke_test.tscn
## Premenná ZK_SHOT_DIR = priečinok na screenshoty. ZK_LOSE=1 = test prehry.
## ZK_ASSIST=1 = hrá s asistenciou (koleso odpovedí).
## ZK_LEVEL=res://scenes/levels/level_1.tscn = preskočí menu a hrá rovno tento level.
## ZK_CHECKPOINT=4 = level začne z kontrolného bodu na zastávke 4 (ako "Skúsiť znova" pri strážcovi).
## ZK_PATH=0/1/2 = cesta na rozcestí (krátka, stredná, dlhá; predvolená dlhá).
## ZK_BURST=1 = po prvom zásahu 20 záberov po 0,1 s (19_pan_*): ako sa kamera otáča k ďalšiemu cieľu.

var _shot_dir := OS.get_environment("ZK_SHOT_DIR")
var _errors: Array[String] = []
var _burst_done := false


func _ready() -> void:
	var tree := get_tree()
	get_parent().remove_child.call_deferred(self)
	tree.root.add_child.call_deferred(self)
	await tree.process_frame
	await tree.process_frame
	tree.current_scene = null
	Settings.set_difficulty(Settings.Difficulty.HARD)
	Settings.approach_time = 18.0
	Settings.student = false  # súbor nastavení hráča ho mohol zapnúť
	# Vlastný súbor postupu, aby test neprepísal hráčov postup.
	Campaign.save_path = "user://campaign_test.cfg"
	Campaign.reset()
	_test_campaign()
	Campaign.reset()
	var start_level := OS.get_environment("ZK_LEVEL")
	if start_level.is_empty():
		await _menu_to_tutorial()
		if OS.get_environment("ZK_QUICK") == "1":  # rýchly beh: len menu, dielňa a základňa
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Campaign.save_path))
			print("SMOKE ", "OK" if _errors.is_empty() else "CHYBY: " + str(_errors))
			get_tree().quit(0 if _errors.is_empty() else 1)
			return
	else:
		Settings.assist = OS.get_environment("ZK_ASSIST") == "1"
		if OS.get_environment("ZK_CHECKPOINT") != "":
			var checkpoint_scene := load(start_level).instantiate() as TutorialLevel
			var path := checkpoint_scene.level_path
			checkpoint_scene.free()
			TutorialLevel._resume[path] = int(OS.get_environment("ZK_CHECKPOINT"))
			if OS.get_environment("ZK_PATH") != "":  # kontrolný bod za rozcestím: cesta podľa ZK_PATH (0 = krátka, 1 = stredná, 2 = dlhá)
				var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
				var fork: Array = data["stops"].filter(func(s: Dictionary) -> bool: return s.has("choice"))
				if not fork.is_empty():
					var tier: String = ["easy", "medium", "hard"][int(OS.get_environment("ZK_PATH"))]
					TutorialLevel._resume_path[path] = fork[0]["choice"].find_custom(func(c: Dictionary) -> bool: return c["tier"] == tier)
		Settings.go_to(start_level)
		await _wait(1.0)
	await _shot("03_intro")
	var level := _scene() as TutorialLevel
	_check(level != null, "Level sa nenačítal")
	for i in level._data["intro"].size():
		await _key(KEY_ENTER)
		await _wait(0.2)
	if level._data.has("impact") and OS.get_environment("ZK_CHECKPOINT") == "":  # záber zvonka: meteorit narazí do lode
		await _wait(1.5)
		_check(not level.rig.camera.current, "Náraz sa neukázal zvonka")
		await _shot("18_impact_ship")
		await _wait(1.0)
		await _shot("18_impact_meteor")
		await _wait(1.3)
		await _shot("18_impact_hit")
		if OS.get_environment("ZK_BURST") == "1":  # odraz meteoritu po náraze
			for frame in 4:
				await _wait(0.3)
				await _shot("18_impact_bounce_%d" % frame)
		await _wait(1.3)
		await _shot("18_impact_dark")
		await _wait(3.0)
		_check(level.rig.camera.current, "Po zábere nárazu sa kamera nevrátila do R-7")
	if level._data.has("airlock") and OS.get_environment("ZK_CHECKPOINT") == "":  # R-7 vyjde prielezom na trup
		await _wait(1.2)
		_check(not level.rig.camera.current, "Prielez sa neukázal zvonka")
		await _shot("20_airlock_open")
		await _wait(1.3)
		await _shot("20_airlock_float")
		await _wait(1.3)
		await _shot("20_airlock_clamp")
		await _wait(2.0)
		_check(level.rig.camera.current, "Po prieleze sa kamera nevrátila do R-7")
	await _wait(0.6)
	await _shot("04_walk")
	_check(not level.hud.get_node("%AnswerBox").visible, "Pole na odpoveď je vidieť bez nepriateľa")
	if OS.get_environment("ZK_LOSE") == "1":
		await _lose(level)
	else:
		await _play(level)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Campaign.save_path))
	print("SMOKE ", "OK" if _errors.is_empty() else "CHYBY: " + str(_errors))
	get_tree().quit(0 if _errors.is_empty() else 1)


func _menu_to_tutorial() -> void:
	Settings.go_to("res://scenes/ui/main_menu.tscn")
	await _wait(1.0)
	await _shot("01_menu")
	await _fractal_lab()
	(_scene().get_node("%SettingsButton") as Button).pressed.emit()
	await _wait(0.4)
	await _shot("02_settings")
	(_scene().get_node("%SettingsBack") as Button).pressed.emit()
	Settings.assist = OS.get_environment("ZK_ASSIST") == "1"
	(_scene().get_node("%PlayButton") as Button).pressed.emit()
	await _wait(0.35)
	_check(_scene().name == "FractionsWorkshop", "Hlavné tlačidlo neotvorilo dielňu")
	await _play_foundations()
	(_scene().get_node("%CampaignButton") as Button).pressed.emit()
	await _wait(0.2)
	for button: Button in _scene()._missions.find_children("*", "Button", true, false):
		if button.text == "Pozrieť príbeh":
			button.pressed.emit()
			break
	await _wait(0.6)
	_check(_scene().name == "Story", "Kampaň neotvorila príbeh")
	await _shot("03_story")
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	await _homebase()


func _play_foundations() -> void:
	var workshop := _scene()
	_check(workshop._confirm.has_focus(), "Ukážka nemá vstupný fokus")
	await _shot("01_workshop_whole")
	await _hold(KEY_ENTER, 0.06)
	_check(workshop._revealed and workshop._next.has_focus(), "Enter neukázal rozdelenie")
	await _shot("01_workshop_split")
	await _hold(KEY_ENTER, 0.06)
	_check(workshop._step == 1, "Enter neotvoril spoločný tréning")
	workshop._select(0)
	workshop._verify()
	_check(not workshop._finished and workshop._board.overlay.size() == 3, "Nerovnaké diely prešli alebo chýba porovnanie")
	workshop._select(1)
	workshop._verify()
	workshop._advance()
	workshop._select(0)
	workshop._verify()
	_check(not workshop._retry and workshop._missed and not workshop._confirm.disabled, "Po zlej odpovedi sa úloha nedá opraviť")
	workshop._select(int(workshop._task["answer"]))
	workshop._verify()
	_check(workshop._retry and Campaign.learning_checkpoint.get("variant") == 1, "Po oprave neprišla nová podobná úloha")
	_check(Campaign.repairs.get("dielna:equal_parts:2:0") == false, "Zlá prvá odpoveď v dielni sa nezapísala")
	await _key(KEY_ESCAPE)
	await _wait(0.35)
	Campaign.load_progress()
	_scene().get_node("%PlayButton").pressed.emit()
	await _wait(0.35)
	workshop = _scene()
	_check(workshop._step == 2 and workshop._variant == 1, "Dielňa nepokračovala na novej úlohe")
	var photographed: Array[int] = []
	var drag_tested := false
	for attempt in 30:
		if workshop._overview:
			break
		if not workshop._episode in photographed:
			photographed.append(workshop._episode)
			await _shot("01_workshop_theme_%d" % workshop._episode)
		match workshop._task["kind"]:
			"worked":
				var actions: int = workshop._task.get("sequence", []).size()
				for action in maxi(actions, 1):
					workshop._verify()
			"build":
				var target: Array = workshop._task["answer"]
				var units: Array = workshop._task["denominators"]
				if units.size() > 1:
					workshop._tools.get_child(0).item_selected.emit(units.find(target[1]))
				var count := roundi(float(target[0]) * workshop._denominator / float(target[1]))
				var dragged := 0
				if not drag_tested and count > 0:
					var board: Control = workshop._board
					_check(board.draggable, "Pri skladaní chýba podnos s dielikom")
					var press := InputEventMouseButton.new()
					press.button_index = MOUSE_BUTTON_LEFT
					press.pressed = true
					press.position = board._tray_rect().get_center()
					board._gui_input(press)
					var release := press.duplicate() as InputEventMouseButton
					release.pressed = false
					release.position = board._last_bar_rect().get_center()
					board._gui_input(release)
					_check(workshop._numerator == 1, "Pretiahnutý dielik sa nepridal")
					await _shot("01_workshop_drag")
					drag_tested = true
					dragged = 1
				for piece in count - dragged:
					workshop._add.pressed.emit()
				await _check_workshop_counter(workshop, "build")
				workshop._verify()
			"line":
				var count := int(workshop._task["answer"][0])
				if workshop._step == 2:
					var click := InputEventMouseButton.new()
					click.button_index = MOUSE_BUTTON_LEFT
					click.pressed = true
					click.position.x = 32.0 + (workshop._board.size.x - 64.0) * count / workshop._task["answer"][1]
					workshop._board._gui_input(click)
					_check(workshop._selected == -1, "Klik mimo osi zmenil odpoveď")
					click.position.y = workshop._board._axis_y()
					workshop._board._gui_input(click)
				else:
					for interval in count:
						workshop._add.pressed.emit()
				await _check_workshop_counter(workshop, "line")
				workshop._verify()
			_:
				if workshop._task.has("equation"):
					_check(workshop._notation.visible and workshop._notation.items.size() == 3, "Pri rovnakej hodnote chýba zápis zlomkov")
				workshop._choice_buttons[int(workshop._task["answer"])].pressed.emit()
				workshop._verify()
		_check(workshop._finished, "Správna odpoveď v dielni neprešla")
		workshop._advance()
		await get_tree().process_frame
	_check(workshop._overview and Campaign.foundations_complete(), "Dielňa neuložila všetkých päť tém")
	Settings.reduced_motion = true
	workshop._board.show_model([[3, 4]], [4, 3], [], false)
	_check(workshop._board._shown[0] == 3.0 and workshop._board._shown_point == 3.0, "Menej pohybu nevyplo animáciu")
	Settings.reduced_motion = false
	await _shot("01_workshop_completed")
	workshop._open_episode(0)
	_check(workshop._review and Campaign.learning_checkpoint.is_empty(), "Opakovanie prepísalo postup")
	await _key(KEY_ESCAPE)
	await _wait(0.35)


func _check_workshop_counter(workshop: Node, kind: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var counter: Label = workshop._section_choice
	_check(counter.get_line_count() == 1 and counter.size.x >= counter.get_minimum_size().x, "Počítadlo sa zalomilo alebo odrezalo: " + kind)
	_check_on_screen("dielňa " + kind)


func _base_station(base: Homebase, id: String) -> Dictionary:
	return base._stations.filter(func(station: Dictionary) -> bool: return station["id"] == id)[0]


func _approach_station(base: Homebase, station: Dictionary) -> Vector3:
	var center := base.builder.to_world(station["at"])
	for angle in 8:
		var distance := 1.45 if station.get("secret", false) else 1.65
		var candidate := center + Vector3.FORWARD.rotated(Vector3.UP, angle * TAU / 8.0) * distance
		if base._free(candidate):
			base.rig.global_position = candidate
			base._yaw = atan2(candidate.x - center.x, candidate.z - center.z)
			return candidate
	_check(false, "Nedá sa prísť k terminálu " + station["id"])
	return center


## Základňa: prístup k vyhliadke, dielni a ostatným častiam cez normálne vstupy.
func _homebase() -> void:
	var base := _scene() as Homebase
	_check(base != null, "Po príbehu sa nespustila základňa")
	if base == null:
		return
	await _wait(0.3)
	_check(not base._panel.visible, "Vstup do základne zakryl návod")
	_check(not base.rig.right_arm.visible, "V základni je vidieť zbraň")
	var start := base.rig.global_position
	await _shot("03_homebase_arrival")
	var workshop := _base_station(base, "workshop")
	var workshop_spot := _approach_station(base, workshop)
	await _wait(0.25)
	await _shot("03_homebase_workshop")
	await _key(KEY_E)
	await _wait(0.65)
	_check(_scene().name == "FractionsWorkshop", "Terminál neotvoril dielňu")
	await _key(KEY_ESCAPE)
	await _wait(0.55)
	base = _scene() as Homebase
	_check(base != null and base.rig.global_position.is_equal_approx(workshop_spot), "Dielňa nevrátila R-7 k terminálu")
	var lab := _base_station(base, "lab")
	var lab_spot := _approach_station(base, lab)
	await _wait(0.25)
	_check(base._near == lab and base._prompt.visible, "Základňa neukázala výzvu pri laboratóriu")
	await _shot("03_homebase_lab")
	await _key(KEY_E)
	await _wait(0.65)
	_check(_scene().name == "FractalLab", "E pri projektore neotvorilo laboratórium")
	await _key(KEY_ESCAPE)
	await _wait(0.55)
	base = _scene() as Homebase
	_check(base != null and base.rig.global_position.is_equal_approx(lab_spot), "Laboratórium nevrátilo R-7 k projektoru")
	base.rig.global_position = start
	base._yaw = 0.0
	_check(not base._free(base.builder.to_world(base._props[0]["at"])), "Rekvizita nemá zrážku")
	await _hold(KEY_W, 0.8)
	_check(base.rig.global_position.distance_to(start) > 1.0, "W nepohlo R-7 dopredu")
	await _hold(KEY_W, 6.5)
	var window: Dictionary = base._data["observation_window"]
	var sill := base.builder.to_world(window["at"])
	_check(base.rig.global_position.z >= sill.z and base.rig.global_position.z < sill.z + 1.0, "R-7 neprišiel až k sklu alebo prešiel cez sklo")
	_check(not base._free(sill), "Okno neblokuje pohyb")
	for side: int in [-1, 1]:
		base.rig.global_position = sill + Vector3(side * 4.5, 0, 3.2)
		base._yaw = side * 0.42
		await _wait(0.25)
		await _shot("03_homebase_view_%d" % side)
	base = await _observatory(base)
	base = await _rooms(base)
	var topic := _base_station(base, "add")
	_approach_station(base, topic)
	base.use_station(topic)
	var actions := base._panel_box.find_children("*", "Button", true, false)
	_check(actions[1].disabled and actions[2].disabled, "Prax alebo arkáda je odomknutá bez lekcie")
	actions[0].pressed.emit()
	await _wait(0.75)
	_check(_scene().name == "Prologue" and _scene().get_node("%Title").text == "Rovnaký menovateľ", "Terminál neotvoril lekciu sčítania")
	await _shot("03_lesson")
	await _key(KEY_ESCAPE)
	await _wait(0.75)
	base = _scene() as Homebase
	_check(base != null, "Z lekcie sa R-7 nevrátil do základne")
	Campaign.complete_lesson(topic["lesson"])
	base.use_station(topic)
	base._panel_box.find_children("*", "Button", true, false)[1].pressed.emit()
	await _wait(0.75)
	_check(_scene().name == "Practice", "Terminál neotvoril prax")
	var drill := _scene()
	if not Settings.assist:
		await _type(drill.problem.solution())
		await _key(KEY_ENTER)
		await _wait(0.2)
		_check(drill.correct == 1, "Správna odpoveď v praxi sa nezapočítala")
	await _shot("03_practice")
	await _key(KEY_ESCAPE)
	await _wait(0.75)
	base = _scene() as Homebase
	base.use_station(topic)
	base._panel_box.find_children("*", "Button", true, false)[2].pressed.emit()
	await _wait(0.75)
	_check(_scene().name == "Arcade", "Terminál neotvoril arkádu")
	await _key(KEY_SPACE)
	await _wait(0.5)
	await _shot("03_arcade")
	await _key(KEY_ESCAPE)
	await _wait(0.75)
	base = _scene() as Homebase
	_check(base != null, "Z arkády sa R-7 nevrátil do základne")
	var lift := _base_station(base, "lift")
	_approach_station(base, lift)
	_check(not Campaign.unlocked(0), "Kampaň je otvorená bez krátenia")
	Campaign.complete_lesson(Campaign.FIRST_LESSON)
	await _wait(0.25)
	await _shot("03_homebase_lift")
	await _key(KEY_E)
	await _wait(0.25)
	_check(base._panel.visible, "E pri výťahu neotvoril zoznam misií")
	await _shot("03_missions")
	_check(Campaign.unlocked(0) and not Campaign.unlocked(1), "Krátenie neotvorilo len prvú misiu sekcie")
	await _key(KEY_ESCAPE)
	var locker: Dictionary = base._props.filter(func(prop: Dictionary) -> bool: return prop.get("secret", false))[0]
	_approach_station(base, locker)
	await _wait(0.25)
	_check(not base._panel.visible and not base._prompt.visible, "Skrinka sa prezradila sama")
	await _key(KEY_T)
	await _wait(0.2)
	_check(base._panel.visible and base._code.has_focus(), "T pri skrinke neotvorilo terminál")
	await _type("123")
	await _key(KEY_ENTER)
	_check(not Campaign.lessons_complete() and base._panel_body.text == "Nesprávny kód.", "Zlý kód niečo odomkol")
	await _type(Homebase.CODE_GOD)
	await _key(KEY_ENTER)
	_check(Campaign.god_mode, "Kód godmode nezapol nesmrteľnosť")
	Campaign.god_mode = false
	await _key(KEY_ESCAPE)
	await _key(KEY_T)
	await _wait(0.2)
	await _type(Homebase.CODE_UNLOCK)
	await _key(KEY_ENTER)
	await _shot("03_secret")
	_check(Campaign.lessons_complete() and Campaign.unlocked(Campaign.MISSIONS.size() - 1), "Kód unlockall neodomkol misie")
	base.start_mission(0)
	await _wait(1.2)


## Oprava vyhliadky: pozvánka z dielne, hranice 0 a 8, náhľad 4/5/6, zrušenie náhľadu po úprave a uloženie.
func _observatory(base: Homebase) -> Homebase:
	_approach_station(base, _base_station(base, "workshop"))
	await _wait(0.25)
	await _key(KEY_E)
	await _wait(0.65)
	var workshop := _scene()
	_check(workshop._observatory.visible, "Dielňa neponúkla opravu vyhliadky")
	workshop._observatory.pressed.emit()
	await _wait(0.65)
	base = _scene() as Homebase
	_check(base._panel.visible and not Campaign.open_observatory and base._near.get("id") == "observatory", "Pozvánka neotvorila ďalekohľad")
	var repair := base._panel_box.get_child(2) as ObservatoryRepair
	_check(repair.add_button.has_focus(), "Oprava nemá fokus")
	_check(ObservatoryRepair.pieces(3) == "tri štvrtiny" and ObservatoryRepair.pieces(5) == "päť štvrtín" and ObservatoryRepair.pieces(7, 6) == "sedem šestín", "Zlý slovenský tvar dielikov")
	await _shot("21_observatory_start")
	repair.change(-1)
	_check(repair.count == 0, "Počet dielikov klesol pod nulu")
	for piece in 4:
		await _key(KEY_ENTER)
	_check(repair.count == 4 and Campaign.observatory == 1, "Enter nepridal dieliky alebo sa neuložil prvý celok")
	repair.test()
	_check(repair.launch_button.disabled and repair._feedback.text.begins_with("Chýba jedna štvrtina"), "Štyri štvrtiny prešli")
	await _key(KEY_ESCAPE)
	var rest := base._telescope_pose(false)
	_check(not base._panel.visible and is_equal_approx(base._telescope.rotation.y, rest.x), "Zrušený náhľad nevrátil ďalekohľad")
	await _wait(0.2)
	base.use_station(_base_station(base, "observatory"))
	repair = base._panel_box.get_child(2) as ObservatoryRepair
	_check(repair.count == 4, "Oprava nepokračovala od jedného celku")
	await _shot("21_observatory_reopen")
	for piece in 5:
		repair.change(1)
	_check(repair.count == 8, "Počet dielikov prešiel cez dve priehradky")
	repair.change(-2)
	repair.test()
	_check(repair._feedback.text.begins_with("Jedna štvrtina je navyše"), "Šesť štvrtín sa neohlásilo ako navyše")
	repair.launch()
	_check(Campaign.observatory == 1, "Ďalekohľad sa spustil bez správneho náhľadu")
	repair.change(-1)
	repair.test()
	_check(not repair.launch_button.disabled, "Päť štvrtín neprešlo")
	await _shot("21_observatory_aligned")
	repair.change(1)
	repair.change(-1)
	repair.launch()
	_check(repair.launch_button.disabled and Campaign.observatory == 1, "Úprava po úspechu nezrušila náhľad")
	repair.test()
	base._yaw += TAU * 3.0  # hráč sa predtým veľakrát otočil
	repair.launch_button.pressed.emit()
	Campaign.load_progress()
	_check(Campaign.observatory == 2 and not base._panel.visible and base._telescope_marker.visible, "Spustenie sa neuložilo alebo neukázalo výhľad")
	await _wait(0.8)
	await _shot("21_observatory_online")
	_check(absf(base._yaw - TAU * 3.0 - base._telescope_pose(true).x) < 1.0, "Odhalenie roztočilo kameru")
	_check(Campaign.repairs.get("telescope") == false, "Prvá zlá odpoveď sa zapísala ako samostatná")
	await _wait(1.0)
	_check(base._panel.visible and _panel_button(base, "PRIBLÍŽENIE") != null and _panel_button(base, "Hotovo") != null, "Po oprave sa neponúkla ďalšia oprava a odchod")
	await _shot("21_observatory_log")
	_panel_button(base, "ĎALEKOHĽAD").pressed.emit()
	repair = base._panel_box.get_child(2) as ObservatoryRepair
	_check(repair.count == 5, "Hotová oprava sa neobnovila")
	repair.bundle()
	_check(repair._board.bars[0] is Dictionary and repair._board.bars[0]["cuts"][0] == 4 and repair.count == 5, "Zviazanie zmenilo množstvo alebo nezviazalo celok")
	await _key(KEY_ESCAPE)
	# Pridanie: z 3/4 na 5/4.
	base.use_station(_base_station(base, "observatory"))
	_panel_button(base, "PRIBLÍŽENIE").pressed.emit()
	repair = base._panel_box.get_child(2) as ObservatoryRepair
	_check(repair.count == 3, "Priblíženie nezačalo od troch štvrtín")
	repair.test()
	_check(repair._feedback.text.begins_with("Chýbajú dve štvrtiny"), "Zlý text pri chýbajúcich dvoch štvrtinách")
	repair.change(1)
	repair.change(1)
	repair.test()
	_check(repair._feedback.text.begins_with("3/4 + 2/4 = 5/4"), "Chýba zápis sčítania")
	repair.launch()
	_check(Campaign.repairs.get("zoom") == false and base._telescope_marker.text.begins_with("POZOROVANIE 2"), "Priblíženie sa nezapísalo")
	await _wait(1.8)
	await _key(KEY_ESCAPE)
	# Odobratie s pomocou: zo 6/4 na 3/4, tretí krok pomoci ukáže jeden pohyb.
	base.use_station(_base_station(base, "observatory"))
	_panel_button(base, "FILTER").pressed.emit()
	repair = base._panel_box.get_child(2) as ObservatoryRepair
	repair.show_step()
	_check(repair._board.marks == [[0, 4]], "Prvá pomoc nevyznačila jeden celok")
	repair.show_step()
	repair.show_step()
	_check(repair.count == 5, "Ukážka neodobrala jeden dielik")
	repair.change(-2)
	repair.test()
	repair.launch()
	_check(Campaign.repairs.get("filter") == false, "Odpoveď po pomoci sa zapísala ako samostatná")
	await _wait(1.8)
	# Kalibrácia: šestiny, os bez značky 1.
	_panel_button(base, "KALIBRÁCIA").pressed.emit()
	repair = base._panel_box.get_child(2) as ObservatoryRepair
	_check(not repair._board.show_wholes and not repair.bundle_button.visible, "Kalibrácia prezradila jeden celok")
	for piece in 7:
		repair.change(1)
	repair.test()
	_check(repair._feedback.text.begins_with("7/6 = 1 + 1/6"), "Kalibrácia neprijala sedem šestín")
	await _shot("21_observatory_calibrate")
	repair.launch()
	_check(Campaign.repairs.get("calibrate") == true, "Samostatná odpoveď sa nezapísala")
	await _wait(1.8)
	await _key(KEY_ESCAPE)
	Campaign.load_progress()
	_check(ObservatoryRepair.jobs().all(func(job: Dictionary) -> bool: return Campaign.repairs.has(job["id"])), "Záznam opráv sa neuložil")
	return base


## Miestnosti: zamknuté dvere blokujú, hry v sklade, reaktore a spojovni, potom výzvy.
func _rooms(base: Homebase) -> Homebase:
	_check(not base.room_locked("reactor") and not base.room_locked("supply"), "Reaktor alebo sklad sa neotvorili po dielni a ďalekohľade")
	_check(base.room_locked("exchange") and base.room_locked("challenge"), "Spojovňa alebo výzvy sú otvorené bez postupu")
	var gate: Dictionary = base._gates.filter(func(g: Dictionary) -> bool: return g["room"] == "exchange")[0]
	_check(not base._free(base.builder.to_world(gate["cells"][0]) + Vector3.ONE), "Zamknuté dvere sa dajú prejsť")
	_check(base._nearest_station().get("room", "") != "exchange", "Terminál za zamknutými dverami je dostupný")
	base.rig.global_position = base.builder.to_world([2, 11.2])
	base._yaw = PI
	await _wait(0.3)
	await _shot("23_gate_exchange_locked")
	await _hold(KEY_W, 1.2)
	_check(base.rig.global_position.z < 13.0 * base.builder.cell_size, "R-7 prešiel zamknutými dverami")
	base.rig.global_position = base.builder.to_world([2, 7.4])
	base._yaw = 0.0
	await _wait(0.3)
	await _shot("23_gate_supply_open")
	await _hold(KEY_W, 2.0)
	_check(base.rig.global_position.z < 4.8 * base.builder.cell_size, "R-7 neprešiel otvorenými dverami do skladu: %s" % (base.rig.global_position / base.builder.cell_size))
	await _shot("23_room_supply")
	# Reaktor cez terminál: zlý a potom dobrý odhad.
	var reactor := _base_station(base, "reactor")
	_approach_station(base, reactor)
	await _wait(0.25)
	await _shot("22_room_reactor")
	await _key(KEY_E)
	await _wait(0.2)
	_panel_button(base, "Úloha 1").pressed.emit()
	var game := base._panel_box.get_child(2) as RoomGame
	_check(game.first_control().has_focus(), "Hra v reaktore nemá fokus")
	game._picked = 0
	game.check()
	_check(not game._done and game._feedback.text.begins_with("4/9 je pod polovicou"), "Zlá kazeta prešla")
	game._picked = 1
	game.check()
	_check(game._done and Campaign.repairs.get("reactor_half_1") == false, "Reaktor nezapísal úlohu")
	await _shot("22_reactor_solved")
	await _wait(1.8)
	_check(base._panel.visible and _panel_button(base, "Úloha 1  ✓") != null, "Po úlohe sa nevrátil zoznam úloh")
	await _key(KEY_ESCAPE)
	# Sklad: nerovnaké priečinky, potom správne.
	var data := RoomGame.games()
	game = base._open_game(data["supply"]["jobs"][0], "SKLAD", Callable())
	game.trays = 5
	game.sent = 3
	game.check()
	_check(game._feedback.text.contains("nerozdelí"), "Nerovnaké priečinky prešli")
	game._refresh()
	await _shot("22_supply_uneven")
	# Spojovňa: spojenie rôznych dielikov a nemožné rozmenenie.
	game = base._open_game(data["exchange"]["jobs"][0], "SPOJOVŇA", Callable())
	game.check()
	_check(game._feedback.text.contains("2/6"), "Spojenie rôznych dielikov neukázalo 2/6")
	await _shot("22_exchange_naive")
	game = base._open_game(data["exchange"]["jobs"][2], "SPOJOVŇA", Callable())
	game._unit = 4
	game.exchange()
	_check(game._feedback.text.begins_with("1/3 sa na 1/4 rozmeniť nedá"), "Tretina sa rozmenila na štvrtiny")
	game._unit = 8
	game.exchange()
	game._unit = 6
	game.exchange()
	game.check()
	_check(game._done and game._independent == false, "Rozmenenie sa nedalo vrátiť alebo sa nezapočítal pokus")
	await _key(KEY_ESCAPE)
	for room: String in ["reactor", "supply", "exchange"]:
		for job: Dictionary in data[room]["jobs"]:
			game = base._open_game(job, room, Callable())
			_solve(game)
			_check(game._done, "Úloha %s neprešla správnou odpoveďou" % job["id"])
	await _key(KEY_ESCAPE)
	Campaign.complete_lesson("res://data/lessons/scitanie.json")
	base._refresh_gates()
	_check(not base.room_locked("exchange") and not base.room_locked("challenge") and base._free(base.builder.to_world(gate["cells"][0]) + Vector3.ONE), "Dvere sa po splnení neotvorili")
	base.rig.global_position = base.builder.to_world([2, 11.2])
	base._yaw = PI
	await _hold(KEY_W, 1.4)
	_check(base.rig.global_position.z > 13.5 * base.builder.cell_size, "R-7 neprešiel otvorenými dverami do spojovne")
	await _shot("23_room_exchange")
	# Ďalšia časť testu čaká lekciu sčítania nespravenú.
	Campaign.lessons_done.erase("res://data/lessons/scitanie.json")
	base._refresh_gates()
	await _wait(1.2)
	# Výzvy: päť úloh bez pomoci.
	base.rig.global_position = base.builder.to_world([25, 15.2])
	base._yaw = PI
	await _wait(0.3)
	await _shot("22_room_challenge")
	base.start_challenge()
	for round in Homebase.CHALLENGE_SIZE:
		game = base._panel_box.get_child(2) as RoomGame
		_check(not game.help_button.visible, "Výzva ukazuje pomoc")
		_solve(game)
		await _wait(1.9)
	_check(Campaign.challenge_best == Homebase.CHALLENGE_SIZE and _panel_button(base, "Znova") != null, "Výzva sa nedokončila alebo neuložila rekord")
	await _shot("22_challenge_done")
	await _key(KEY_ESCAPE)
	Campaign.played["reactor"] = Campaign.today() - 2
	base._toast.visible = false
	base.suggest_review()
	_check(base._toast.text.begins_with("Čas zopakovať: REAKTOR (naposledy pred 2 dňami)"), "Po pauze sa neponúklo opakovanie")
	var record := Campaign.export_record("user://zaznam_test.csv")
	var csv := FileAccess.get_file_as_string("user://zaznam_test.csv")
	_check(not record.is_empty() and csv.contains("reactor_half_1;nie") and csv.contains("dielna:equal_parts:2:0;nie") and csv.contains("calibrate;ano"), "Záznam pre učiteľa nemá prvé odpovede")
	DirAccess.remove_absolute(record)
	return base


## Správna odpoveď pre ľubovoľnú hru v miestnosti.
func _solve(game: RoomGame) -> void:
	var job := game.job
	match job["kind"]:
		"half", "one":
			game._picked = game._best()
		"quantity":
			game.trays = int(job["fraction"][1])
			game.sent = int(job["fraction"][0])
		"share":
			game._picked = job["options"].find([job["strips"], job["receivers"]])
		_:
			var a: int = job["pieces"][0][1]
			var b: int = job["pieces"][1][1]
			game._unit = a * b / Fraction.gcd(a, b)
			game.exchange()
	game.check()


func _panel_button(base: Homebase, prefix: String) -> Button:
	for button: Button in base._panel_box.find_children("*", "Button", true, false):
		if button.text.begins_with(prefix):
			return button
	return null


func _fractal_lab() -> void:
	_scene().get_node("%LabButton").pressed.emit()
	await _wait(0.4)
	var lab := _scene()
	_check(lab.name == "FractalLab", "Menu neotvorilo laboratórium")
	if lab.name != "FractalLab":
		return
	var diagram: Control = lab.get_node("%Diagram")
	var previous: Button = lab.get_node("%Previous")
	var next: Button = lab.get_node("%Next")
	var counts := {"Triangle": 243, "Snowflake": 769, "Tree": 62}
	for pattern: String in counts:
		var tab: Button = lab.get_node("%" + pattern)
		tab.grab_focus()
		await _hold(KEY_ENTER, 0.05)
		_check(tab.button_pressed, "Vzor sa nedá vybrať klávesnicou: " + pattern)
		_check(previous.disabled and not next.disabled, "Vzor nezačína krokom 0")
		for i in 4:
			next.pressed.emit()
		_check(next.disabled and diagram._current.size() == counts[pattern], "Nesprávny počet bodov fraktálu: " + pattern)
		await _wait(0.45)
		await _shot("01_lab_" + pattern.to_lower())
		previous.pressed.emit()
		_check(not next.disabled and lab.get_node("%Progress").value == 3, "Nedá sa vrátiť o jeden krok")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_check(_scene().name == "MainMenu", "Esc z laboratória sa nevrátilo do menu")


func _play(level: TutorialLevel) -> void:
	var answered := 0
	var tested_wrong := false
	var tested_ult := false
	var shot_heavy := false
	var shot_lift := false
	var tested_boss := false
	var shot_arm := false
	var shot_death := false
	var timeout := 900.0
	var shot_stop := -1
	var tested_choice := false
	var tested_spider := false
	var shot_outro := false
	var shot_airlock := false
	var tested_meteor := false
	var tested_cargo := false
	var tested_hauler := false
	var tested_repair := false
	var shot_meltdown := false
	var shot_tower := false
	var shot_towers: Array[int] = []
	while timeout > 0.0 and not level.hud.get_node("%Result").visible:
		if not level._choices.is_empty() and not tested_choice:
			tested_choice = true
			await _test_choice(level)
			continue
		if level._boss != null and level._boss.phased and level.target != null and not level.target is BossPart:
			tested_spider = true
		if level._spider_timer != null and level.target is BossPart and level.target != level._boss.parry \
				and level._alive.any(func(e: Enemy) -> bool: return not e is BossPart):
			await _key(KEY_S)  # pavúky pri strážcovi majú prednosť
			_check(not level.target is BossPart, "S nevybralo pavúka")
			if not tested_spider:
				tested_spider = true
				await _shot("12_spider")
		if level._stop != shot_stop and level._wave >= 0:
			shot_stop = level._stop
			await _shot("04_stop_%d" % shot_stop)  # pohľad na každej zastávke (napr. okno do vesmíru)
		if level.outro != null and not shot_outro and not level._riding and level._boss == null:
			shot_outro = true
			await _wait(1.6)
			await _shot("15_victory")
			if not level._reactor.is_empty():
				await _wait(2.2)
				await _shot("17_hole_sealed")  # záplaty cez dieru v trupe
			continue
		if level.hud.meltdown.visible and not shot_meltdown:
			shot_meltdown = true
			await _shot("21_meltdown")
		if not level._stop in shot_towers and level.rig.is_walking and level._stop >= 3 and level._data.has("meltdown_bonus"):
			shot_towers.append(level._stop)
			await _wait(1.2)
			await _shot("21_towers_walk_%d" % level._stop)
		if not shot_tower and level.target != null and level.target._inner is CoolingTower:
			shot_tower = true
			await _wait(0.5)
			await _shot("21_tower")
		if level._leaving and level._impact_playing and not shot_airlock:  # návrat prielezom do lode
			shot_airlock = true
			await _wait(1.4)
			await _shot("21_airlock_open")
			await _wait(1.0)
			await _shot("21_airlock_float")
			await _wait(1.0)
			await _shot("21_airlock_sink")
			continue
		if level._riding and not shot_lift:
			shot_lift = true
			await _shot("09_lift_door")
			await _wait(4.0)
			await _shot("09_lift_closed")
			await _wait(1.6)
			await _shot("09_lift_ride")
			continue
		if level._boss != null and not tested_boss:
			tested_boss = true
			if level._boss is CargoSorter:
				_check(level._cells == TutorialLevel.MAX_CELLS, "Kontrolný bod pri žeriave nenabil batériu")
				await _shot("11_boss")
			else:
				await _test_boss(level)
			continue
		if tested_boss and not shot_arm and not level._boss.health.alive(&"right"):
			shot_arm = true
			await _wait(0.4)
			await _shot("12_arm_lost")
		if tested_boss and level._boss.health.dead() and not shot_death:
			shot_death = true
			if not level._boss is CargoSorter:
				_check(OS.get_environment("ZK_CHECKPOINT") == "" or level._defeated == 0, "Kontrolný bod nepreskočil zastávky pred strážcom")
			await _wait(0.8)
			await _shot("13_boss_glitch")
			await _wait(Boss.DEATH_GLITCH - 0.4)
			await _shot("13_boss_chain")
			await _wait(Boss.CHAIN * 0.2)
			await _shot("13_boss_explosion")
			await _wait(0.5)
			await _shot("13_boss_explosion_2")
		if tested_repair and level.target != null and level.target.is_repair():
			var foes := level._alive.filter(func(e: Enemy) -> bool: return not e.is_repair())
			if not foes.is_empty():
				level._select(foes[0])  # hráč prepne Tabom na útočníka, ktorý ide po ňom
		var target := level.target
		if target == null or not is_instance_valid(target) or not target.is_active():
			await _wait(0.25)
			timeout -= 0.25
			continue
		await _wait(0.7)
		timeout -= 0.7
		if not is_instance_valid(target) or not target.is_active():
			continue
		if not tested_wrong and not target is BossPart and not target.is_repair() and level._boss == null and level._reactor.is_empty():  # pri diere útočník dôjde k R-7 počas testu pauzy  # pri strážcovi môže odpoveď zjesť odraz  # z kontrolného bodu sú hneď len časti strážcu
			tested_wrong = true
			await _check_pause(level)
			await _shot("05_enemy")
			while is_instance_valid(target) and target.global_position.distance_to(level.rig.global_position) > 5.5 					and not _other_close(level, target):
				await _wait(0.2)
			await _shot("05_enemy_close")
			if Settings.assist:
				await _key((KEY_1 + _wrong_choice(target.problem)) as Key)
			else:
				await _type(_wrong_sign(target.problem) if target.problem is CompareProblem else "9/1")
				await _key(KEY_ENTER)
			await _wait(0.15)
			await _shot("06_error")
			_check(level.stats.wrong == 1, "Zlá odpoveď sa nezapočítala")
			_check(level.hud.get_node("%Battery").cells == 2, "Zlá odpoveď neubrala článok")
			await _wait(0.6)
			if not Settings.assist and not target.problem is CompareProblem:
				await _type("%d/%d" % [target.problem.answer.num * 2, target.problem.answer.den * 2])  # neskrátený správny tvar
				await _key(KEY_ENTER)
				_check(level.stats.wrong == 1, "Neskrátený tvar nemá brať článok")
			continue
		if target.is_meteor() and not tested_meteor:
			tested_meteor = true
			await _wait(0.4)
			_check(level.rig.meteor_mode and level.rig.meteor_arm.visible, "Na meteorit sa nezdvihla plazmová puška")
			await _shot("16_meteor_gun")
		if target.is_repair() and not tested_repair and not Settings.assist:
			tested_repair = true
			if level._stops[level._stop].has("circuit"):
				var later := level._stops.slice(level._stop + 1).filter(func(s: Dictionary) -> bool: return s.has("circuit"))
				_check(later.all(func(s: Dictionary) -> bool: return level._holes.has(s["circuit"])), "Ďalšie diery v trupe nie sú na lodi od začiatku")
			await _shot("16_repair")
			if level._reactor.get("top_view", false) and not level._alive.any(func(e: Enemy) -> bool: return not e.is_repair() and e.is_active()):
				await _wait(2.5)
				var over := level.rig.camera.global_position - target.global_position
				_check(Vector2(over.x, over.z).length() < 1.0 and over.y > 2.0, "Pri spájaní káblov kamera nie je nad dierou")
				var along := Vector3(target.global_basis.z.x, 0.0, target.global_basis.z.z).normalized()
				_check(level.rig.global_basis.z.normalized().dot(along) > 0.99, "Káble nie sú zhora zvislé")
				_check(level.rig.camera.global_basis.z.y > 0.9, "Kamera sa pri spájaní káblov nepozerá kolmo dole")
				await _shot("16_cables_top")
			var meteor_due: bool = level._reactor.get("attackers", []).any(func(a: Dictionary) -> bool: return a["type"] == "meteorit") and not tested_meteor
			for i in (160 if meteor_due else 0):  # pri diere počkaj na útočníka (meteorit), ktorý ide po R-7
				if level._reactor.is_empty() or level._alive.any(func(e: Enemy) -> bool: return e.is_meteor()):
					break
				await _wait(0.25)
			var meteors := level._alive.filter(func(e: Enemy) -> bool: return e.is_meteor())
			if not meteors.is_empty():  # Tab na meteorit: zdvihne sa plazmová puška
				level._select(meteors[0])
				await _wait(0.5)
				_check(level.rig.meteor_mode, "Na meteorit sa nezdvihla puška")
				tested_meteor = true
				await _shot("16_meteor_gun")
				await _type(meteors[0].problem.solution())
				await _key(KEY_ENTER)
				await _wait(0.5)
				level._select(target)
				await _wait(0.6)
			if level._reactor.get("top_view", false):
				_check(level._top_view and level.rig.camera.position.y > 2.0, "Pri oprave diery chýba pohľad zhora")
			var hits := target.hits_left
			for i in hits * 3:  # obvod má viac príkladov (hits); útočník môže prebrať cieľ počas písania
				if not target.is_active():
					break
				level._select(target)
				level.hud.clear_answer()
				await _type(target.problem.solution())
				if level.target != target:
					continue  # zmenil sa cieľ: napíše sa znova
				await _key(KEY_ENTER)
				await _wait(0.5)
				if target.hits_left == hits - 3 and is_instance_valid(target):
					await _shot("16_box_fixing")  # skriňa s opravenými dielmi zblízka
			_check(is_instance_valid(target) and not target.is_active(), "Opravený diel nemá zostať stáť")
			await _shot("16_repaired")
			continue
		if target.height > 2.5 and not shot_heavy and not target is BossPart and not target.is_repair():
			while is_instance_valid(target) and target.global_position.distance_to(level.rig.global_position) > 8.0 					and not _other_close(level, target) and not level._finished:
				await _wait(0.2)
			shot_heavy = true
			await _shot("09_heavy")
		if level.rig.left_arm.visible and not tested_ult and not level.target is ShieldPrompt:
			tested_ult = true
			await _wait(0.5)
			await _shot("07_ult_ready")
			await _key(KEY_Q)
			await _wait(0.42)
			await _shot("08_ult_fire")
			await _wait(0.6)
			_check(level.stats.ult_kills == 1, "UCM Blaster nezabil cieľ")
			continue
		if level.target.is_hauler() and not tested_hauler:  # zásobovač letí k prielezu, nie k hráčovi
			tested_hauler = true
			var hauler := level.target
			var before := hauler.global_position.distance_to(hauler.haul_to)
			await _wait(1.0)
			_check(not hauler.is_active() or hauler.global_position.distance_to(hauler.haul_to) < before, "Zásobovač neletí k prielezu")
			await _shot("21_hauler")
			continue
		if level.target.config().has("drop") and not tested_cargo:  # nákladný robot: nabíja zhodenie, zásah ho preruší
			tested_cargo = true
			var cargo := level.target
			var waited := 0.0
			while cargo.is_active() and cargo.charge < 0.0 and waited < 15.0:
				await _wait(0.2)
				waited += 0.2
			_check(cargo.charge >= 0.0 and cargo.hits_left == 3, "Nákladný robot nenabíja zhodenie alebo nemá 3 zásahy")
			await _shot("20_cargo_charge")
			level._on_answer(cargo.problem.solution())
			_check(cargo.charge < 0.0 and cargo.hits_left == 2, "Zásah neprerušil nabíjanie nákladu")
			continue
		if Settings.assist:
			# Šípkou doprava po kruhu k správnemu výseku a Enter (výseky idú od vrchu v smere hodín).
			var options := level.target.problem.options().size()
			_check(options == Settings.WHEEL_CHOICES[Settings.difficulty] or level.target.problem is CompareProblem, "Koleso nemá počet možností podľa obtiažnosti")
			await _key(KEY_UP)
			for step in _right_choice(level.target.problem):
				await _key(KEY_RIGHT)
			await _key(KEY_ENTER)
		else:
			_check(level.hud.get_node("%AnswerBox").visible, "Pole na odpoveď chýba pri nepriateľovi")
			await _type(level.target.problem.solution())  # cieľ sa mohol zmeniť (odraz bossa)
			var burst := OS.get_environment("ZK_BURST") == "1" and not _burst_done and answered >= 1
			_burst_done = _burst_done or burst
			await _key(KEY_ENTER)
			if burst:  # ZK_BURST=1: séria záberov, ako sa kamera otáča k ďalšiemu cieľu
				for frame in 20:
					await _shot("19_pan_%02d" % frame)
					await _wait(0.1)
		answered += 1
		await _wait(0.1)
	_check(timeout > 0.0, "Tutoriál sa neskončil včas")
	_check(shot_airlock or (level.outro != null and level.outro.camera.current), "Chýba animovaný koniec levelu")
	_check(tested_ult or OS.get_environment("ZK_CHECKPOINT") != "", "UCM Blaster sa nenabil")  # z kontrolného bodu ostáva málo cieľov
	if level._data["stops"].any(func(s: Dictionary) -> bool: return s.has("choice")):
		var fork: int = level._data["stops"].find_custom(func(st: Dictionary) -> bool: return st.has("choice"))
		if OS.get_environment("ZK_CHECKPOINT") == "" or int(OS.get_environment("ZK_CHECKPOINT")) <= fork:
			_check(tested_choice, "Rozcestie sa neotestovalo")
		else:  # kontrolný bod za rozcestím: cesta sa obnovila bez výberu
			_check(level.path_tier == ["easy", "medium", "hard"][int(OS.get_environment("ZK_PATH"))], "Kontrolný bod za rozcestím neobnovil cestu")
	if level._data["stops"].any(func(s: Dictionary) -> bool: return s.get("boss", {}).has("spiders")):
		_check(tested_spider, "Pri strážcovi neprišiel pavúk")
	if level._data.has("enemies") and level._data["enemies"].has("meteorit") and not Settings.assist:
		_check(tested_meteor or OS.get_environment("ZK_CHECKPOINT") != "", "Neprišiel meteorit")  # za štítmi bossa meteority už nejdú
	var reactor: Array = level._data["stops"].filter(func(s: Dictionary) -> bool: return s.has("reactor"))
	if not reactor.is_empty():
		_check(level._repaired == int(reactor[0]["reactor"]["count"]), "Reaktor sa neopravil")
		_check(TutorialLevel._resume.is_empty(), "Kontrolný bod zostal po výhre")
	if level._data.has("meltdown_bonus"):
		_check(shot_meltdown, "MELTDOWN sa neukázal")
		_check(shot_tower, "Chladiaca veža sa neopravovala")
		_check(not level.hud.meltdown.active, "MELTDOWN beží aj po výhre")
	if tested_boss:
		_check(level._boss.health.dead(), "Strážca neumrel")
		_check(shot_arm, "Strážca nestratil pravú ruku")
		_check(shot_death, "Chýba smrť strážcu")
		_check(TutorialLevel._resume.is_empty(), "Kontrolný bod zostal po výhre")
	if level._checkpoint >= 0:  # "Skúsiť znova" by začalo od posledného kontrolného bodu so zvolenou cestou
		level.save_checkpoint()
		_check(TutorialLevel._resume.get(level.level_path, -1) == level._checkpoint, "Kontrolný bod sa neuložil pre Skúsiť znova")
		_check(TutorialLevel._resume_path.get(level.level_path, -1) == level._path_index, "Cesta sa neuložila s kontrolným bodom")
		TutorialLevel._resume.clear()
		TutorialLevel._resume_path.clear()
	var rank: Label = level.hud.get_node("%Rank")
	for i in 600:
		if rank.modulate.a >= 1.0 and rank.scale.is_equal_approx(Vector2.ONE):
			break
		await get_tree().process_frame
	await _wait(0.06)
	await _shot("10_rank_impact")
	await _wait(4.0)
	await _shot("10_result")
	_check(level.hud.get_node("%Rank").text in ["P", "S", "A", "B", "C", "D"], "Chýba hodnotenie")
	_check(level.path_tier in ["", "hard"] or level.hud.get_node("%Rank").text != "P", "P mimo najťažšej cesty")
	_check(level.hud.get_node("%ResultTitle").text == level._data.get("result_title", "KALIBRÁCIA DOKONČENÁ"), "Hráč mal vyhrať")
	_check(level.hud.get_node("%ContinueButton").visible, "Po výhre chýba návrat do základne")
	_check(Campaign.ranks.has(level.scene_file_path) and (Campaign.unlocked(1) or not Campaign.lessons_complete()), "Výhra sa nezapísala do kampane")
	print("Výsledok: správne %d, zle %d, UCM %d, čas %.0f s" % [level.stats.correct, level.stats.wrong, level.stats.ult_kills, level.stats.seconds()])


## Rozcestie: myš otáča pohľad, mierenie na tabuľu ju zvýrazní a Enter vyberie cestu ZK_PATH.
func _test_choice(level: TutorialLevel) -> void:
	await _wait(1.3)  # R-7 sa najprv otočí k oknu
	await _shot("14_window")
	var videos := level.builder.find_children("*", "VideoStreamPlayer", true, false)
	_check(videos.is_empty() or (videos[0].is_playing() and videos[0].stream_position > 0.5), "Video za oknom nehrá")
	_check(level.rig.free_look and level.target == null, "Na rozcestí nie je voľný pohľad")
	_check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Na rozcestí nie je zachytená myš")
	var yaw := level.rig.rotation.y
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(-300, 0)
	Input.parse_input_event(motion)
	await _wait(0.2)
	_check(not is_equal_approx(level.rig.rotation.y, yaw), "Myš neotočila pohľad")
	await _shot("14_window_left")
	var tier: String = ["easy", "medium", "hard"][int(OS.get_environment("ZK_PATH")) if OS.get_environment("ZK_PATH") != "" else 2]
	var index := level._choices.find_custom(func(c: Dictionary) -> bool: return c["tier"] == tier)
	var choice: Dictionary = level._choices[index]
	level.rig.face(level.builder.to_world(choice["sign"], 1.6))
	level.rig._pitch = 0.0
	await _wait(0.3)
	await _shot("14_paths")
	_check(level._aimed == index, "Mierenie na cestu %d ju nezvýraznilo (%d)" % [index, level._aimed])
	var seconds := level.stats.seconds()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	await _wait(0.1)
	_check(level._choices.is_empty() and level.path_tier == choice["tier"], "Klik nevybral cestu")
	_check(level.stats.seconds() < seconds - 1.0, "Rozhliadanie na rozcestí sa započítalo do času")
	_check(not level.rig.free_look and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Po výbere zostal voľný pohľad")


## Boss: D vyberie pravú ruku, odraz sa stane cieľom, zmeškaný odraz uberie presne
## jeden článok a potom sa cieľ vráti na pravú ruku. Vo fázach: najprv vlna pavúkov, nabíjanie až po nej.
func _test_boss(level: TutorialLevel) -> void:
	var boss: Boss = level._boss
	_check(level._cells == TutorialLevel.MAX_CELLS, "Kontrolný bod nenabil batériu")
	await _wait(0.5)
	await _shot("11_boss")
	if boss.phased:
		await _test_phases(level)
		return
	await _key(KEY_D)
	_check(level.target == boss.parts[&"right"], "D nevybralo pravú ruku")
	while boss.parry == null:
		await _wait(0.2)
	await _wait(0.3)
	await _shot("11_parry")
	_check(level.target == boss.parry, "Odraz sa nestal cieľom")
	_check(not boss.charge or boss._orb != null, "Strážca nenabíja guľu")
	await _check_student(boss.parry)
	var cells: int = level._cells
	while boss.parry != null:
		await _wait(0.2)
	_check(level._cells == cells - 1, "Zmeškaný odraz neubral presne jeden článok")
	_check(level.target == boss.parts[&"right"], "Po odraze sa cieľ nevrátil na pravú ruku")
	if not level._boss_config.has("spiders"):
		return
	# Test zámerne minul odpoveď aj odraz; pri pavúkoch by mu potom chýbali články na zvyšok súboja.
	level._cells = TutorialLevel.MAX_CELLS
	level.hud.set_cells(level._cells)


func _test_phases(level: TutorialLevel) -> void:
	var boss: Boss = level._boss
	await _key(KEY_D)
	_check(level.target == null or not level.target is BossPart, "Vo fázach sa dá zamerať časť strážcu")
	while level.target == null:
		await _wait(0.2)
	var spider := level.target
	_check(not spider is BossPart and boss.parry == null, "Súboj nezačal vlnou pavúkov")
	await _check_student(spider)
	# Pavúky test zlikviduje hneď, nabíjanie musí prísť až po poslednom.
	while boss.parry == null:
		if level.target != null and level.target.is_active() and not level.target is BossPart:
			if Settings.assist:  # s asistenciou sa nepíše, odpoveď ide rovno (koleso testuje iná časť)
				level._on_answer(level.target.problem.solution())
			else:
				await _type(level.target.problem.solution())
				await _key(KEY_ENTER)
		await _wait(0.4)
	_check(level._alive.all(func(e: Enemy) -> bool: return e is BossPart), "Strážca nabíja, kým žijú pavúky")
	_check(level.target == boss.parry and boss._orb != null, "Nabíjanie sa nestalo cieľom")
	_check(boss.parry.deadline > Settings.approach_time * 0.6, "Nabíjanie nemá dlhší čas")
	await _wait(0.3)
	await _shot("11_parry")
	await _check_student(boss.parry)
	var cells: int = level._cells
	while boss.parry != null:
		await _wait(0.2)
	_check(level._cells == cells - 1, "Zmeškané nabíjanie neubralo presne jeden článok")
	_check(boss.health.left == boss.health.per_part and boss.health.right == boss.health.per_part, "Zmeškané nabíjanie poškodilo strážcu")
	level._cells = TutorialLevel.MAX_CELLS
	level.hud.set_cells(level._cells)
	# Ďalšie kolo: pavúky a prerušené nabíjanie zničí celé delá.
	while boss.parry == null:
		if level.target != null and level.target.is_active() and not level.target is BossPart:
			if Settings.assist:  # s asistenciou sa nepíše, odpoveď ide rovno (koleso testuje iná časť)
				level._on_answer(level.target.problem.solution())
			else:
				await _type(level.target.problem.solution())
				await _key(KEY_ENTER)
		await _wait(0.4)
	var arm := boss.parry_arm
	await _wait(0.6)
	if Settings.assist:
		level._on_answer(boss.parry.problem.solution())
	else:
		await _type(boss.parry.problem.solution())
		await _key(KEY_ENTER)
	await _wait(0.3)
	_check(boss.parry == null and not boss.health.alive(arm), "Prerušené nabíjanie nezničilo nabíjajúce delá")


## Študentský režim: robot stojí a odpočet nabíjania sa zastaví.
func _check_student(enemy: Enemy) -> void:
	Settings.student = true
	var at := enemy.global_position
	var deadline := (enemy as BossPart).deadline if enemy is BossPart else 0.0
	await _wait(1.0)
	_check(enemy.global_position.is_equal_approx(at), "V študentskom režime sa robot hýbe")
	_check(not enemy is BossPart or is_equal_approx((enemy as BossPart).deadline, deadline), "V študentskom režime beží odpočet")
	Settings.student = false


## Pauza schová koleso aj pole na odpoveď a odpoveď počas nej sa nezapočíta.
func _check_pause(level: TutorialLevel) -> void:
	var answered := level.stats.correct + level.stats.wrong
	await _key(KEY_ESCAPE)
	_check(get_tree().paused, "Esc nepozastavil hru")
	_check(not level.hud._wheel.visible and not level.hud.get_node("%AnswerBox").visible, "Počas pauzy je vidieť koleso alebo pole")
	level._on_answer(level.target.problem.solution())
	await _key(KEY_1)
	_check(level.stats.correct + level.stats.wrong == answered, "Počas pauzy sa dalo odpovedať")
	await _shot("05_pause")
	await _key(KEY_ESCAPE)
	_check(not get_tree().paused, "Druhý Esc nezrušil pauzu")
	_check(level.hud._wheel.visible == Settings.assist and level.hud.get_node("%AnswerBox").visible != Settings.assist, "Po pauze sa nevrátilo koleso alebo pole")


## Nikto neodpovedá: roboty sa dotýkajú hráča, kým sa nevybije batéria.
func _lose(level: TutorialLevel) -> void:
	var timeout := 200.0
	var seen_replacement := false
	while timeout > 0.0 and not level.hud.get_node("%Result").visible:
		await _wait(0.5)
		timeout -= 0.5
		if level.hud.get_node("%Battery").cells == 2 and level.target != null:
			seen_replacement = true
	_check(seen_replacement, "Po dotyku neprišiel nový nepriateľ")
	await _shot("11_lose")
	_check(level.hud.get_node("%ResultTitle").text == "BATÉRIA VYBITÁ", "Chýba obrazovka prehry")


func _right_choice(problem: SimplifyProblem) -> int:
	return problem.options().find_custom(func(option: Variant) -> bool: return str(option) == problem.solution())


func _wrong_choice(problem: SimplifyProblem) -> int:
	return (_right_choice(problem) + 1) % problem.options().size()


func _wrong_sign(problem: SimplifyProblem) -> String:
	return CompareProblem.SIGNS[(CompareProblem.SIGNS.find(problem.solution()) + 1) % 3]


func _type(text: String) -> void:
	for symbol in text:
		var event := InputEventKey.new()
		event.pressed = true
		event.unicode = symbol.unicode_at(0)
		if symbol.is_valid_int():
			event.physical_keycode = (KEY_0 + symbol.to_int()) as Key
		Input.parse_input_event(event)
		await get_tree().process_frame


func _hold(keycode: Key, seconds: float) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	event.physical_keycode = keycode
	Input.parse_input_event(event)
	await _wait(seconds)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await get_tree().process_frame


## Iný robot je skoro pri hráčovi: čakanie na snímku by stálo článok batérie.
func _other_close(level: TutorialLevel, target: Node3D) -> bool:
	return level._alive.any(func(e: Node3D) -> bool:
		return e != target and e.global_position.distance_to(level.rig.global_position) < Enemy.REACH + 3.0)


func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	event.physical_keycode = keycode
	Input.parse_input_event(event)
	await get_tree().process_frame
	event = event.duplicate()
	event.pressed = false  # inak šípky zostanú "držané" a otáčajú voľný pohľad
	Input.parse_input_event(event)
	await get_tree().process_frame


## Odomykanie misií a najlepšia známka (postup dieťaťa sa nesmie zhoršiť ani zamknúť).
func _test_campaign() -> void:
	var first: String = Campaign.MISSIONS[0]["scene"]
	_check(not Campaign.unlocked(0), "Misia je otvorená bez lekcie")
	Campaign.complete_lesson(Campaign.MISSIONS[0]["lesson"])
	_check(not Campaign.unlocked(0), "Samotné krátenie obišlo dielňu")
	for episode: Dictionary in Campaign.foundation_episodes():
		Campaign.complete_foundation(episode["id"])
	_check(Campaign.unlocked(0) and not Campaign.unlocked(1), "Po dielni a krátení sa má otvoriť len prvá misia")
	Campaign.complete_mission(first, "B")
	Campaign.complete_mission(first, "C")
	_check(Campaign.ranks[first] == "B", "Horšia známka prepísala lepšiu")
	Campaign.complete_mission(first, "P")
	_check(Campaign.ranks[first] == "P" and Campaign.unlocked(1), "Lepšia známka sa neuložila alebo sa neotvorila ďalšia misia")
	var legacy := ConfigFile.new()
	legacy.set_value("campaign", "lessons", [Campaign.FIRST_LESSON])
	legacy.set_value("campaign", "ranks", {first: "P"})
	legacy.save(Campaign.save_path)
	Campaign.reset()
	Campaign.load_progress()
	_check(Campaign.learning_done.is_empty() and Campaign.unlocked(1) and Campaign.ranks[first] == "P", "Starý postup sa nezachoval")
	_check(Campaign.observatory == 0, "Starý postup bez vyhliadky nezačal od nuly")
	legacy.set_value("observatory", "stage", "zlé")
	legacy.save(Campaign.save_path)
	Campaign.load_progress()
	_check(Campaign.observatory == 0, "Neplatný stav vyhliadky prešiel")
	legacy.set_value("observatory", "stage", 9)
	legacy.save(Campaign.save_path)
	Campaign.load_progress()
	_check(Campaign.observatory == 2, "Stav vyhliadky mimo rozsahu sa neobmedzil")
	Campaign.reach_observatory(1)
	_check(Campaign.observatory == 2, "Opakovanie znížilo postup vyhliadky")
	Campaign.reset()
	_check(Campaign.observatory == 0, "Nová hra nezmazala vyhliadku")
	_check(not Campaign.room_open("episode:comparison") and not Campaign.room_open("rooms:supply"), "Miestnosť je otvorená bez postupu")
	Campaign.all_unlocked = true
	_check(Campaign.room_open("rooms:supply,reactor,exchange"), "Kód unlockall neotvoril miestnosti")
	Campaign.reset()


func _scene() -> Node:
	return get_tree().current_scene


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(condition: bool, message: String) -> void:
	if not condition:
		_errors.append(message)
		printerr("CHYBA: ", message)


func _shot(shot_name: String) -> void:
	_check_on_screen(shot_name)
	if _shot_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shot_dir.path_join(shot_name + ".png"))


## Žiadne viditeľné tlačidlo nesmie trčať mimo obrazovky 1280×720 (orezané UI na menších displejoch).
func _check_on_screen(shot_name: String) -> void:
	var screen := get_viewport().get_visible_rect().grow(1.0)
	for button: BaseButton in get_tree().root.find_children("*", "BaseButton", true, false):
		if button.is_visible_in_tree() and not screen.encloses(button.get_global_rect()):
			_check(false, "%s: tlačidlo „%s“ je mimo obrazovky %s" % [shot_name, button.name, button.get_global_rect()])
