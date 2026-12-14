extends TutorialLevel

const SHIELD_COLOR := Color("#6feaff")
const DANGER_COLOR := Color("#ff8b76")
const DeckBuilder := preload("res://scripts/level/section_4_builder.gd")

var _won := false
var _shield_prompt: ShieldPrompt
var _shield_return: Enemy
var _shield_resolution: Callable
var _shield_recovering := false


func _ready() -> void:
	super._ready()
	hud.reserve_log_space = true
	# Zastávky pred kontrolným bodom už hráč prešiel.
	if _stop >= 0:
		for stop: Dictionary in _stops.slice(0, _stop + 1):
			_defeated += _count(stop)
		_update_objective()


func _process(delta: float) -> void:
	super._process(delta)
	if _shield_prompt != null and _shield_prompt.deadline <= 0.0:
		_resolve_shield(false)
	if _boss is CargoSorter and outro == null:
		if _shield_prompt != null:
			rig.look_point = _boss.chest_position().lerp(_shield_prompt.impact_point, 0.42)
		elif target == null:
			rig.look_point = _boss.chest_position()


func _prepare_enemy(enemy: Enemy) -> void:
	if enemy.is_repair() or enemy.is_meteor():
		return
	var destination := enemy.haul_to if enemy.is_hauler() else rig.global_position
	var deck := builder as DeckBuilder
	enemy.route = deck.route_to(enemy.position, destination, _clearance(enemy))
	enemy.moving_allowed = func() -> bool:
		return not enemy.route.is_empty() and _can_attack()


func _clearance(enemy: Enemy) -> float:
	return float(enemy.config().get("clearance", 0.55))


func _cells_to_points(cells: Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	var from := rig.global_position
	for cell: Array in cells:
		var destination := builder.to_world(cell)
		var leg := (builder as DeckBuilder).route_to(from, destination, 0.45)
		if leg.is_empty():
			push_error("Section 4: blocked player waypoint %s → %s" % [from, destination])
			return points
		points.append_array(leg)
		from = destination
	return points


func _can_attack() -> bool:
	return not _finished and _shield_prompt == null and not _ult_busy and not _shield_recovering


func _select(enemy: Enemy) -> void:
	if _shield_prompt == null or enemy == _shield_prompt:
		super._select(enemy)


func _unhandled_input(event: InputEvent) -> void:
	# Žeriav sprístupňuje moduly postupne a aktívny modul vyberá automaticky.
	if not _boss is CargoSorter:
		super._unhandled_input(event)


func _fire_ult() -> void:
	if _shield_prompt == null:
		super._fire_ult()


func _on_answer(text: String) -> void:
	if _shield_prompt == null:
		super._on_answer(text)
		return
	if _finished or get_tree().paused:
		return
	var problem := _shield_prompt.problem
	if Campaign.god_mode and text.strip_edges() == SECRET_CODE:
		_resolve_shield(true)
		return
	match problem.check(text):
		SimplifyProblem.Result.CORRECT:
			_resolve_shield(true)
		SimplifyProblem.Result.NOT_REDUCED:
			hud.clear_answer()
			hud.show_notice("SKRÁŤ VÝSLEDOK", "Hodnota sedí. Zlomok ešte skráť.")
		SimplifyProblem.Result.FORMAT:
			hud.show_notice("NEPLATNÝ ZÁPIS", problem.format_hint())
		SimplifyProblem.Result.WRONG:
			stats.record(false)
			stats.mistakes.append(problem.summary())
			hud.show_error("%s\n%s" % [problem.summary(), problem.explanation()])
			_resolve_shield(false)


func _on_enemy_touched(enemy: Enemy) -> void:
	if not _data.has("shield") or enemy.is_hauler():
		super._on_enemy_touched(enemy)
		return
	_open_shield("ÚDER ROBOTA", enemy.body_position(), func(success: bool, _shield_at: Vector3) -> void:
		if not success:
			super._on_enemy_touched(enemy)
			return
		# Dotyk zastavil robota. Po odraze sa stiahne po pôvodnej trase.
		var deck := builder as DeckBuilder
		var at := enemy.global_position
		var back := deck.route_to(at, builder.to_world(enemy.spawn_entry["at"]), _clearance(enemy))
		var retreat := at if back.is_empty() else at.move_toward(back[0], 1.8)
		enemy.recover_from_contact(retreat, deck.route_to(retreat, rig.global_position, _clearance(enemy)))
		_hit(enemy)
		if target == null and enemy.is_active():
			_select(enemy)
	)


func _on_cargo_dropped(enemy: Enemy) -> void:
	if not _data.has("shield"):
		super._on_cargo_dropped(enemy)
		return
	var cargo: String = enemy.config()["drop"]["model"]
	_open_shield("PADAJÚCI NÁKLAD", enemy.body_position() + Vector3.UP * 1.6, func(success: bool, shield_at: Vector3) -> void:
		if not success:
			super._on_cargo_dropped(enemy)
			return
		var reflected: Node3D = load(cargo).instantiate()
		reflected.scale = Vector3.ONE * 0.16
		enemies_root.add_child(reflected)
		reflected.global_position = shield_at
		var flight := reflected.create_tween().set_parallel()
		flight.tween_property(reflected, "global_position", enemy.body_position(), 0.32)
		flight.tween_property(reflected, "rotation:y", 1.3, 0.32)
		flight.chain().tween_callback(reflected.queue_free)
		_hit(enemy)
	)


func _open_shield(attack: String, at: Vector3, resolution: Callable, boss_attack := false) -> void:
	_shield_return = target
	_shield_resolution = resolution
	_shield_prompt = ShieldPrompt.new()
	_shield_prompt.camera = rig.camera
	_shield_prompt.impact_point = at
	_shield_prompt.attack_name = attack
	_shield_prompt.problem = OperationProblem.make("−", 0, _rng)
	_shield_prompt.deadline = clampf(Settings.approach_time * (0.32 if boss_attack else 0.35), 6.0, 15.0)
	enemies_root.add_child(_shield_prompt)
	hud.add_tag(_shield_prompt)
	hud.clear_answer()
	_select(_shield_prompt)
	Audio.sfx("enemy_glitch")
	hud.log_line("prichádza úder · vyrieš odčítanie a zdvihni štít", DANGER_COLOR)


func _resolve_shield(success: bool) -> void:
	var prompt := _shield_prompt
	var at := rig.camera.to_global(Vector3(0, -0.15, -1.6))
	var resolution := _shield_resolution
	_shield_prompt = null
	var back := _shield_return if is_instance_valid(_shield_return) and _shield_return.is_active() else _nearest()
	_shield_resolution = Callable()
	hud.remove_tag(prompt)
	prompt.queue_free()
	hud.clear_answer()
	_select(back)
	_shield_return = null
	_shield_recovering = true
	get_tree().create_timer(0.7, false).timeout.connect(func() -> void: _shield_recovering = false)
	if success:
		stats.record(true)
		_set_ult_charge(_ult_charge + 1)
		_raise_shield()
		hud.show_correct()
		hud.log_line("štít zdvihnutý · úder odrazený", SHIELD_COLOR)
	else:
		_glitch_screen()
	resolution.call(success, at)


func _raise_shield() -> void:
	Audio.sfx("ult_ready", 1.15)
	rig.rumble(0.09)
	var shield := HexShield.new()
	shield.size = Vector2(5.1, 3.9)
	shield.scale = Vector3.ONE * 0.4
	shield.position = Vector3(0, -0.15, -1.6)
	rig.camera.add_child(shield)
	shield.close(0.07)
	var retract := shield.create_tween()
	retract.tween_interval(0.5)
	retract.tween_property(shield, "scale", Vector3.ONE * 0.01, 0.21)
	retract.tween_callback(shield.queue_free)


func _start_boss(config: Dictionary) -> void:
	_boss_config = config
	_cells = MAX_CELLS
	hud.set_cells(_cells)
	hud.log_line("kontrolný bod uložený · batéria nabitá", SHIELD_COLOR)
	Audio.music("boss")
	var sorter := CargoSorter.new()
	_boss = sorter
	rig.camera.fov = 85.0
	sorter.position = builder.to_world(config["at"])
	sorter.may_attack = _can_attack
	sorter.setup(config, rig, _rng)
	enemies_root.add_child(sorter)
	sorter.shield_requested.connect(func(attack: String, at: Vector3) -> void:
		_open_shield(attack, at, func(success: bool, shield_at: Vector3) -> void:
			sorter.resolve_attack(success, shield_at)
			if not success:
				stats.reset_streak()
				_set_ult_charge(0)
				hud.log_line("náraz nákladu · článok batérie stratený", DANGER_COLOR)
				_lose_cell()
		, true)
	)
	sorter.module_opened.connect(func(module: BossPart) -> void:
		if module not in _alive:
			_alive.append(module)
			hud.add_tag(module)
			hud.log_line("odistený modul · zasiahni ho, kým žeriav naberá náklad", SHIELD_COLOR)
		_select(module)
		_update_objective())
	sorter.part_changed.connect(func(module: BossPart) -> void:
		hud.add_tag(module)
		hud.set_target(target)
		_update_objective())
	sorter.module_closed.connect(func(module: BossPart) -> void:
		_forget(module)
		_update_objective())
	sorter.dying.connect(func() -> void: _start_outro().boss_death(sorter, 3.7))
	sorter.defeated.connect(_on_boss_defeated)
	_update_objective()


func _update_objective() -> void:
	if _boss is CargoSorter:
		var sorter := _boss as CargoSorter
		var title := "TRIEDIACI ŽERIAV"
		hud.set_boss(title, sorter.health.remaining(), 3 * sorter.health.per_part)
		var task := "odraz náklad" if not sorter.exposed else "zasiahni modul"
		hud.set_objective("%s · %d/3 · %s" % [sorter.stage_title(), sorter.phase + 1, task] if not sorter.health.dead() else "Triediaci žeriav odstavený")
		return
	super._update_objective()


func save_checkpoint() -> void:
	if not _won:
		super.save_checkpoint()


func _finish(won: bool) -> void:
	if _finished:
		return
	_won = won
	if won:
		_checkpoint = -1
	super._finish(won)
	if not won and (_checkpoint >= 0 or _boss != null):
		hud.get_node("%RetryButton").text = "Od kontrolného bodu"
