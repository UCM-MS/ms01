extends SceneTree
## Testy matematiky bez grafiky:
##   godot --headless --path . --script res://tests/test_math.gd

var _checks := 0
var _failures := 0


func _init() -> void:
	_test_parse()
	_test_problems()
	_test_compare()
	for path: String in ["res://data/tutorial_1.json", "res://data/level_1.json", "res://data/level_1_boss.json"]:
		_test_level(path)
	_test_lessons()
	_test_operations()
	_test_boss_health()
	_test_summary()
	print("Kontroly: %d, chyby: %d" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("ZLYHALO: ", label)


func _test_parse() -> void:
	for text: String in ["3/4", " 3 / 4 ", "12/16"]:
		_expect(Fraction.parse(text) != null, "platný zápis " + text)
	_expect(Fraction.parse("5").den == 1, "celé číslo")
	for text: String in ["", "3//4", "/4", "3/", "3/0", "a/b", "1234567/2", "1 1/2"]:
		_expect(Fraction.parse(text) == null, "neplatný zápis '%s'" % text)


func _test_problems() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 3000:
		var level := i % SimplifyProblem.LEVELS.size()
		var problem := SimplifyProblem.generate(level, rng)
		_expect(not problem.question.is_reduced(), "príklad sa dá krátiť")
		_expect(problem.answer.is_reduced(), "výsledok je v základnom tvare")
		_expect(problem.answer.num < problem.answer.den, "výsledok je menší ako 1")
		_expect(problem.question.den <= 72, "čísla sú primerane malé")
		var count := 3 + i % 3  # koleso má 3, 4 alebo 5 možností podľa obtiažnosti
		var options := problem.choices(rng, count)
		var right := 0
		for option in options:
			_expect(option.is_reduced(), "možnosť je v základnom tvare")
			if problem.check(str(option)) == SimplifyProblem.Result.CORRECT:
				right += 1
		_expect(options.size() == count and right == 1, "%d možnosti, práve jedna správna" % count)
		_expect(problem.choices() == options, "možnosti sa nemenia")
		_expect(problem.check(str(problem.answer)) == SimplifyProblem.Result.CORRECT, "správna odpoveď")
		_expect(problem.check(str(problem.question)) == SimplifyProblem.Result.NOT_REDUCED, "neskrátená odpoveď")
		_expect(problem.check("x") == SimplifyProblem.Result.FORMAT, "neplatný zápis")
		var wrong := Fraction.new(problem.answer.num + 1, problem.answer.den)
		_expect(problem.check(str(wrong)) == SimplifyProblem.Result.WRONG, "zlá odpoveď")
	var fixed := SimplifyProblem.new()
	fixed.question = Fraction.new(6, 9)
	fixed.answer = Fraction.new(2, 3)
	fixed.factor = 3
	_expect(fixed.explanation().contains("2/3"), "vysvetlenie obsahuje výsledok")


func _test_compare() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var seen := {}
	for i in 3000:
		var level := i % CompareProblem.MAX_DEN.size()
		var problem := CompareProblem.make(level, rng)
		var a := problem.left
		var b := problem.right
		_expect(a.num > 0 and a.num < a.den and b.num > 0 and b.num < b.den, "zlomky sú menšie ako 1")
		_expect(a.num != b.num or a.den != b.den, "dva rovnaké zápisy")
		_expect(a.den <= 36 and b.den <= 36, "čísla sú primerane malé")
		if level == 0 and problem.sign != "=":
			_expect(a.den == b.den, "úroveň 0 má rovnaký menovateľ")
		var value := float(a.num) / a.den - float(b.num) / b.den
		var expected := "=" if is_zero_approx(value) else ("<" if value < 0 else ">")
		_expect(problem.sign == expected, "správny znak pre %s a %s" % [a, b])
		_expect(problem.check(" %s " % expected) == SimplifyProblem.Result.CORRECT, "správna odpoveď")
		_expect(problem.check("1/2") == SimplifyProblem.Result.FORMAT, "zlomok nie je znak")
		for other: String in CompareProblem.SIGNS:
			if other != expected:
				_expect(problem.check(other) == SimplifyProblem.Result.WRONG, "zlý znak")
		_expect(problem.explanation().contains(expected), "vysvetlenie obsahuje znak")
		seen[problem.sign] = true
	_expect(seen.size() == 3, "padnú všetky tri znaky")


## Každá bunka, kam hráč ide, kam sa pozerá a kde je nepriateľ alebo rekvizita, je podlaha.
func _test_level(path: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var map: Array = data["map"]
	for row: String in map:
		_expect(row.length() == map[0].length(), "%s: riadky mapy majú rovnakú dĺžku" % path)
	var cells: Array = [data["start"]] + data.get("exit", [])
	_expect(data.has("exit") or data["stops"][-1].has("boss"), "%s: level bez východu končí bossom" % path)
	if data.has("elevator"):
		var lift: Dictionary = data["elevator"]
		cells.append(lift["door"])
		if data.has("exit"):  # bez východu sú to len dvere do arény, nie výťah
			cells += [lift["inside"], lift["look"]]
	for stop: Dictionary in data["stops"]:
		cells += stop["path"] + [stop["look"]]
		if stop.has("boss"):
			cells.append(stop["boss"]["at"])
		for wave: Array in stop["waves"]:
			for entry: Dictionary in wave:
				cells.append(entry["at"])
				_expect(data["enemies"].has(entry["type"]), "%s: neznámy nepriateľ %s" % [path, entry["type"]])
	for prop: Dictionary in data.get("props", []):
		cells.append(prop["at"])
		_expect(FileAccess.file_exists("res://assets/models/psx_industrial/%s.glb" % prop["model"]), "%s: chýba model %s" % [path, prop["model"]])
	for cell: Array in cells:
		var x := floori(cell[0])
		var y := floori(cell[1])
		var symbol: String = map[y][x] if y >= 0 and y < map.size() and x >= 0 and x < map[y].length() else "#"
		_expect(data["rooms"].has(symbol), "%s: bunka %s nie je podlaha" % [path, cell])


## Generátor praxe a arkády: výsledok sedí s výpočtom, je v základnom tvare, kladný
## a medzi možnosťami je práve raz; správna odpoveď prejde kontrolou.
func _test_operations() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 4000:
		var op: String = OperationProblem.OPS[i % 4]
		var problem := OperationProblem.make(op, (i / 4) % 3, rng)
		var a := problem.left
		var b := problem.right
		var expected: Fraction = {
			"+": Fraction.new(a.num * b.den + b.num * a.den, a.den * b.den),
			"−": Fraction.new(a.num * b.den - b.num * a.den, a.den * b.den),
			"·": Fraction.new(a.num * b.num, a.den * b.den),
			":": Fraction.new(a.num * b.den, a.den * b.num),
		}[op]
		_expect(problem.answer.equals(expected) and problem.answer.is_reduced() and problem.answer.num > 0, "%s %s %s = %s" % [a, op, b, problem.answer])
		_expect(problem.check(problem.solution()) == SimplifyProblem.Result.CORRECT, "riešenie prejde: " + problem.solution())
		_expect(a.is_reduced() and b.is_reduced(), "zadanie v základnom tvare: %s %s %s" % [a, op, b])
		if op in ["+", "−"]:  # bez papiera: spoločný menovateľ je väčší z dvoch, najviac 12
			var big := maxi(a.den, b.den)
			_expect(big % mini(a.den, b.den) == 0 and big <= 12 and (a.den == b.den or (i / 4) % 3 > 0), "priateľské menovatele: %s %s %s" % [a, op, b])
		var options := problem.options(i % 3 + 3)
		_expect(options.size() == i % 3 + 3, "počet možností %s" % op)
		var right := options.filter(func(o: Fraction) -> bool: return o.equals(problem.answer)).size()
		_expect(right == 1, "správna možnosť práve raz: %s" % [options])
		for option: Fraction in options:
			_expect(option.num > 0 and option.den > 0, "kladná možnosť %s" % option)
			_expect(options.filter(func(o: Fraction) -> bool: return o.equals(option)).size() == 1, "rôzne možnosti %s" % [options])
	for topic: String in OperationProblem.TOPIC_NAMES:
		_expect(OperationProblem.for_topic(topic, 1, rng) != null, "téma " + topic)


## Každý terminál v základni má lekciu, ktorá sa dá prečítať, a každá otázka má
## 4 rôzne platné zlomky a index správnej odpovede v rozsahu.
func _test_lessons() -> void:
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/homebase.json"))
	for station: Dictionary in base["stations"]:
		if not station.has("lesson"):
			continue
		var pages: Variant = JSON.parse_string(FileAccess.get_file_as_string(station["lesson"]))
		_expect(pages is Array and not pages.is_empty(), "lekcia sa načíta: " + station["lesson"])
		if not pages is Array:
			continue
		for page: Dictionary in pages:
			if not page.has("question"):
				continue
			var question: Dictionary = page["question"]
			var seen: Array[String] = []
			for choice: String in question["choices"]:
				_expect(Fraction.parse(choice) != null, "%s: platná možnosť %s" % [station["lesson"], choice])
				seen.append(str(Fraction.parse(choice)))
			_expect(question["choices"].size() == 4, "%s: 4 možnosti" % station["lesson"])
			_expect(int(question["answer"]) >= 0 and int(question["answer"]) < question["choices"].size(), "%s: index odpovede" % station["lesson"])
			for text in seen:
				_expect(seen.count(text) == 1, "%s: možnosť %s je dvakrát" % [station["lesson"], text])


## Boss: ruky N, trup 3N, zničená ruka uberie trupu N (Easy 2, Normal 2, Hard 3).
func _test_boss_health() -> void:
	_expect(BossHealth.PER_PART[Settings.Difficulty.EASY] == 2, "boss easy 2")
	_expect(BossHealth.PER_PART[Settings.Difficulty.NORMAL] == 2, "boss normal 2")
	_expect(BossHealth.PER_PART[Settings.Difficulty.HARD] == 3, "boss hard 3")
	var boss := BossHealth.new(2)
	boss.hit(&"left")
	_expect(boss.remaining() == 5, "batéria strážcu: zásah ruky uberie článok")
	boss.hit(&"left")
	_expect(boss.remaining() == 4, "batéria strážcu: padnutá ruka sa neráta dvakrát")
	_expect(not boss.alive(&"left") and boss.torso == 4, "ruka padla, trup -N")
	boss.hit(&"right")
	boss.hit(&"right")
	_expect(boss.torso == 2, "druhá ruka padla, trup -N")
	boss.hit(&"torso")
	_expect(not boss.dead(), "trup ešte žije")
	boss.hit(&"torso")
	_expect(boss.dead(), "N + N + N zásahov zabije bossa")
	_expect(boss.remaining() == 0, "batéria mŕtveho strážcu je prázdna")
	boss = BossHealth.new(3)
	for i in 8:
		boss.hit(&"torso")
	_expect(not boss.dead(), "trup má 3N")
	boss.hit(&"torso")
	_expect(boss.dead(), "3N zásahov do trupu zabije")
	boss = BossHealth.new(2)
	for i in 5:
		boss.hit(&"left")
	_expect(boss.torso == 4 and boss.left == 0, "zásah mŕtvej ruky nič nerobí")
	boss = BossHealth.new(2)
	for i in 5:
		boss.hit(&"torso")
	boss.hit(&"left")
	boss.hit(&"left")
	_expect(boss.dead() and boss.torso == 0, "trup nejde pod nulu")


func _test_summary() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var simple := SimplifyProblem.generate(1, rng)
	_expect(simple.summary() == "%s = %s" % [simple.question, simple.answer], "zhrnutie krátenia: " + simple.summary())
	var compare := CompareProblem.make(1, rng)
	_expect(str(Fraction.new(2, 1)) == "2" and str(Fraction.new(3, 4)) == "3/4", "celé číslo bez /1")
	_expect(compare.summary() == "%s %s %s" % [compare.left, compare.sign, compare.right], "zhrnutie porovnania: " + compare.summary())
