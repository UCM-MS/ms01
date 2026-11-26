extends SceneTree
## Testy matematiky bez grafiky:
##   godot --headless --path . --script res://tests/test_math.gd

var _checks := 0
var _failures := 0


func _init() -> void:
	_test_parse()
	_test_problems()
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
		var level := i % 3
		var problem := SimplifyProblem.generate(level, rng)
		_expect(not problem.question.is_reduced(), "príklad sa dá krátiť")
		_expect(problem.answer.is_reduced(), "výsledok je v základnom tvare")
		_expect(problem.answer.num < problem.answer.den, "výsledok je menší ako 1")
		_expect(problem.question.den <= 60, "čísla sú primerane malé")
		var options := problem.choices(rng)
		var right := 0
		for option in options:
			_expect(option.is_reduced(), "možnosť je v základnom tvare")
			if problem.check(str(option)) == SimplifyProblem.Result.CORRECT:
				right += 1
		_expect(options.size() == 4 and right == 1, "4 možnosti, práve jedna správna")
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
