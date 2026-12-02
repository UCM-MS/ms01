class_name OperationProblem
extends SimplifyProblem
## Príklad na sčítanie, odčítanie, násobenie alebo delenie zlomkov (prax a arkáda v základni).
## Výsledok sa čaká v základnom tvare; kontrolu odpovede dedí od SimplifyProblem.

const OPS := ["+", "−", "·", ":"]
const TOPIC_NAMES := {"zaklady": "Krátenie", "porovnavanie": "Porovnávanie", "scitanie": "Sčítanie",
	"odcitanie": "Odčítanie", "nasobenie": "Násobenie", "delenie": "Delenie"}
## Úroveň -> najväčší menovateľ zadania
const MAX_DEN := {0: 6, 1: 8, 2: 12}

var op := "+"
var left: Fraction
var right: Fraction


## Príklad k téme terminálu: krátenie, porovnávanie alebo jedna zo štyroch operácií.
static func for_topic(topic: String, level: int, rng: RandomNumberGenerator) -> SimplifyProblem:
	match topic:
		"zaklady":
			return SimplifyProblem.generate(clampi(level, 0, SimplifyProblem.LEVELS.size() - 1), rng)
		"porovnavanie":
			return CompareProblem.make(clampi(level, 0, 3), rng)
		"scitanie":
			return make("+", level, rng)
		"odcitanie":
			return make("−", level, rng)
		"nasobenie":
			return make("·", level, rng)
	return make(":", level, rng)


static func make(operation: String, level: int, rng: RandomNumberGenerator) -> OperationProblem:
	var problem := OperationProblem.new()
	problem.op = operation
	var top: int = MAX_DEN[clampi(level, 0, 2)]
	var a := _proper(rng, top)
	var b := _proper(rng, top)
	if operation in ["+", "−"]:
		var dens := _dens(rng, top, level)
		a = _proper(rng, top, dens[0])
		b = _proper(rng, top, dens[1])
		# Rozdiel nesmie byť 0; pri menovateli 2 by rovnaký menovateľ dal len 1/2 − 1/2.
		while operation == "−" and a.num * b.den == b.num * a.den:
			dens = _dens(rng, top, level)
			a = _proper(rng, top, dens[0])
			b = _proper(rng, top, dens[1])
	if operation == "−":
		if a.num * b.den < b.num * a.den:
			var swap := a
			a = b
			b = swap
	problem.left = a
	problem.right = b
	problem.question = a
	problem.answer = _result(operation, a, b).simplified()
	return problem


## Menovatele pre sčítanie a odčítanie bez papiera: na úrovni 0 rovnaké, inak "priateľská dvojica"
## (jeden delí druhý, napr. 3 a 6), takže spoločný menovateľ je ten väčší a nikdy nie je nad `top`.
static func _dens(rng: RandomNumberGenerator, top: int, level: int) -> Array:
	if level == 0:
		var d := rng.randi_range(2, top)
		return [d, d]
	var pairs: Array = []
	for small in range(2, top / 2 + 1):
		for big in range(small * 2, top + 1, small):
			pairs.append([small, big] if rng.randf() < 0.5 else [big, small])
	return pairs[rng.randi() % pairs.size()]


## Pravý zlomok v základnom tvare (zadanie nemá byť samo osebe na krátenie).
static func _proper(rng: RandomNumberGenerator, top: int, den := 0) -> Fraction:
	var d := den if den > 0 else rng.randi_range(2, top)
	var n := rng.randi_range(1, d - 1)
	while Fraction.gcd(n, d) != 1:
		n = rng.randi_range(1, d - 1)
	return Fraction.new(n, d)


static func _result(operation: String, a: Fraction, b: Fraction) -> Fraction:
	match operation:
		"+":
			return Fraction.new(a.num * b.den + b.num * a.den, a.den * b.den)
		"−":
			return Fraction.new(a.num * b.den - b.num * a.den, a.den * b.den)
		"·":
			return Fraction.new(a.num * b.num, a.den * b.den)
	return Fraction.new(a.num * b.den, a.den * b.num)


## Správna odpoveď a typické chyby (sčítané aj menovatele, neprevrátený deliteľ...),
## všetky kladné, v základnom tvare a s rôznou hodnotou.
func choices(rng: RandomNumberGenerator = null, count := 4) -> Array[Fraction]:
	if not _choices.is_empty():
		return _choices
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var a := left
	var b := right
	var mistakes := [
		[a.num + b.num, a.den + b.den], [absi(a.num - b.num), absi(a.den - b.den)],
		[a.num * b.num, a.den * b.den], [a.num * b.den, a.den * b.num], [a.den * b.num, a.num * b.den],
		[a.num + b.num, a.den * b.den], [answer.num + 1, answer.den], [answer.num, answer.den + 1],
		[answer.den, answer.num], [maxi(answer.num - 1, 1), answer.den + 2],
	]
	mistakes.shuffle()
	_choices = [answer]
	for pair: Array in mistakes:
		if _choices.size() >= count:
			break
		if pair[0] <= 0 or pair[1] <= 0:
			continue
		var wrong := Fraction.new(pair[0], pair[1]).simplified()
		if _choices.all(func(c: Fraction) -> bool: return not c.equals(wrong)):
			_choices.append(wrong)
	while _choices.size() < count:
		var extra := Fraction.new(rng.randi_range(1, 11), rng.randi_range(2, 12)).simplified()
		if _choices.all(func(c: Fraction) -> bool: return not c.equals(extra)):
			_choices.append(extra)
	_choices.shuffle()
	return _choices


func solution() -> String:
	return str(answer.num) if answer.den == 1 else str(answer)


func tag_title() -> String:
	return {"+": "SČÍTAJ", "−": "ZOSTANE?", "·": "VYNÁSOB", ":": "VYDEĽ"}[op]


func tag_items() -> Array:
	return [left, op, right]


func explanation() -> String:
	var raw := _result(op, left, right)
	match op:
		"+", "−":
			var common := left.den * right.den / Fraction.gcd(left.den, right.den)
			var x := left.num * (common / left.den)
			var y := right.num * (common / right.den)
			return "Spoločný menovateľ %d: %d/%d %s %d/%d = %d/%d, v základnom tvare %s." % [
				common, x, common, op, y, common, x + y if op == "+" else x - y, common, solution()]
		"·":
			return "Čitateľ krát čitateľ, menovateľ krát menovateľ: %s, v základnom tvare %s." % [raw, solution()]
	return "Deliť = násobiť prevráteným: %s · %d/%d = %s, v základnom tvare %s." % [left, right.den, right.num, raw, solution()]


func hint() -> String:
	if op in ["+", "−"] and left.den == right.den:
		return "%s čitateľov, menovateľ ostáva" % ("sčítaj" if op == "+" else "odčítaj")
	return {"+": "spoločný menovateľ", "−": "spoločný menovateľ", "·": "čitateľ · čitateľ", ":": "násob prevráteným"}[op]
