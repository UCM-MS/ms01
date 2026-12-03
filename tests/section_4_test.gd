extends Node
## godot --headless --path . res://tests/section_4_test.tscn

const DeckLevel := preload("res://scripts/level/section_4_level.gd")
const DeckBuilder := preload("res://scripts/level/section_4_builder.gd")
const LEVELS := ["level_4_recap", "level_4", "level_4_boss"]
var _failures := 0
var _shots := OS.get_environment("ZK_SHOT_DIR")


func _ready() -> void:
	Campaign.save_path = "user://section_4_test.cfg"
	Campaign.god_mode = false
	Settings.difficulty = Settings.Difficulty.NORMAL
	Settings.approach_time = 10.0
	Settings.assist = false
	Settings.student = false
	await get_tree().process_frame
	for name_of_level: String in LEVELS:
		Settings.assist = name_of_level == "level_4_boss"
		var level := load("res://scenes/levels/%s.tscn" % name_of_level).instantiate() as DeckLevel
		add_child(level)
		_check_routes(level)
		if OS.get_environment("ZK_LAYOUT_ONLY") != "1":
			Engine.time_scale = 3.0
			await _play(level, name_of_level)
		level.queue_free()
		await get_tree().process_frame
	print("Section 4 finished with %d failures." % _failures)
	get_tree().quit(1 if _failures else 0)


func _check_routes(level: DeckLevel) -> void:
	var deck := level.builder as DeckBuilder
	var last := deck.to_world(level._data["start"])
	for stop: Dictionary in level._stops:
		for cell: Array in stop["path"]:
			var point := deck.to_world(cell)
			_check_route(deck, last, point, 0.45, "%s player" % level.level_path)
			last = point
		for wave: Array in stop.get("waves", []):
			for enemy: Dictionary in wave:
				_enemy_route(level, enemy, last)
		for enemy: Dictionary in stop.get("circuit", {}).get("attackers", []):
			_enemy_route(level, enemy, last)


func _enemy_route(level: DeckLevel, enemy: Dictionary, player: Vector3) -> void:
	var deck := level.builder as DeckBuilder
	var finish := deck.to_world(enemy["to"]) if enemy.has("to") else player
	var clearance := float(level._data["enemies"][enemy["type"]].get("clearance", 0.55))
	_check_route(deck, deck.to_world(enemy["at"]), finish, clearance, "%s %s %s" % [level.level_path, enemy["type"], enemy["at"]])


func _check_route(deck: DeckBuilder, from: Vector3, to: Vector3, radius: float, description: String) -> void:
	var route := deck.route_to(from, to, radius)
	_check(not route.is_empty(), "%s: no route from %s to %s (start %s, finish %s)" % [
		description, from, to, deck.is_open(from, radius), deck.is_open(to, radius)])
	for point in route:
		_check(deck.clear_segment(from, point, radius), description + ": route intersects wall or prop")
		from = point


func _play(level: DeckLevel, name_of_level: String) -> void:
	print("Playing ", name_of_level)
	for i in level._data["intro"].size():
		level.hud._next_page()
	var elapsed := 0.0
	var checked_contact := false
	var checked_heavy := false
	var checked_drop := false
	var checked_timeout := false
	var checked_wrong := false
	var core_attacks: Dictionary = {}
	while elapsed < 210.0 and not level._finished:
		var prompt := level._shield_prompt
		if prompt != null:
			var cells := level._cells
			level._cycle_target()
			level._fire_ult()
			_check(level.target == prompt, "parry keeps focus against target cycling and Q")
			if level._boss == null:
				var dropped := prompt.attack_name == "PADAJÚCI NÁKLAD"
				checked_contact = checked_contact or not dropped
				checked_drop = checked_drop or dropped
				var deadline := prompt.deadline
				_press(KEY_ESCAPE)
				await _wait_wall_clock(0.25)
				_check(get_tree().paused and is_equal_approx(prompt.deadline, deadline), "pause freezes the shield countdown")
				_press(KEY_ESCAPE)
				Settings.student = true
				await _wait(0.5)
				_check(is_equal_approx(prompt.deadline, deadline), "student freezes the shield countdown")
				Settings.student = false
				_submit(level, prompt.problem.solution())
				_check(level._cells == cells, "successful parry preserves the battery")
				if dropped:
					checked_heavy = true
					_check(level.target.hits_left == 2, "reflected cargo deals one of the three hits")
			else:
				var boss := level._boss as CargoSorter
				if not checked_timeout:
					checked_timeout = true
					await _shot("crane_warning")
					prompt.deadline = 0.12
					await _wait(0.35)
					_check(level._cells == cells - 1 and not boss.exposed, "timeout costs exactly one cell and keeps the module locked")
				elif boss.phase == 1 and not checked_wrong:
					checked_wrong = true
					level._on_answer("0")
					_check(level._cells == cells - 1 and not boss.exposed, "wrong parry answer costs exactly one cell")
				else:
					if boss.phase == 2:
						core_attacks[prompt.attack_name] = true
					_check(level.hud._wheel.enabled and level.hud._wheel.visible, "parry supports the answer wheel")
					_submit(level, prompt.problem.solution())
					_check(level._cells == cells, "reflected cargo preserves the battery")
					await _shot("crane_reflect_%d_%d" % [boss.phase, core_attacks.size()])
					await _wait(1.0)
					_check(boss.exposed and level.target is BossPart, "reflected cargo exposes a module")
		elif level.target != null and level.target.is_active():
			var victim := level.target
			if name_of_level == "level_4" and not checked_contact:
				await _wait(0.22)
			elif name_of_level == "level_4" and victim.config().has("drop") and not checked_drop:
				await _wait(0.22)
			elif victim.config().has("drop") and not checked_heavy:
				checked_heavy = true
				_check(victim.hits_left == 3 and victim._anim != null, "cargo guard has an animated three-hit model")
				await _shot("%s_heavy" % name_of_level)
				for hits in [2, 1, 0]:
					_submit(level, victim.problem.solution())
					_check(victim.is_active() == (hits > 0) and (hits == 0 or victim.hits_left == hits), "heavy guard needs three hits")
			else:
				_submit(level, victim.problem.solution())
		await _wait(0.26)
		elapsed += 0.35
	_check(level._won, "%s reaches victory" % name_of_level)
	if name_of_level == "level_4":
		_check(checked_contact and checked_drop and level._circuits_done == 1, "oxygen station exercises contact, cargo parries and the regulator")
	elif name_of_level == "level_4_boss":
		_check(checked_timeout and checked_wrong and core_attacks.size() == 2, "all three crane phases, both core locks and both failed-parry outcomes run")
		_check(level._boss.health.dead(), "crane health reaches zero")
	level.save_checkpoint()
	_check(not TutorialLevel._resume.has(level.level_path), "winning clears the retry checkpoint")


func _shot(file_name: String) -> void:
	if _shots.is_empty():
		return
	await get_tree().create_timer(0.17, false).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(file_name + ".png"))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _wait_wall_clock(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _submit(level: DeckLevel, answer: String) -> void:
	if Settings.assist:
		var option := level.hud._wheel._options.find(answer)
		_check(option >= 0, "answer wheel contains %s" % answer)
		if option >= 0:
			_press((KEY_1 + option) as Key)
		return
	for character: String in answer:
		_press(KEY_SLASH if character == "/" else (KEY_0 + character.to_int()) as Key)
	_press(KEY_ENTER)


func _press(keycode: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.physical_keycode = keycode
	key.pressed = true
	get_viewport().push_input(key)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("TEST FAIL: " + message)
