class_name SimplifyProblem
extends RefCounted
## Príklad na krátenie (tutoriál 1). Vie sa sám vygenerovať, skontrolovať odpoveď
## a vysvetliť postup.

enum Result { CORRECT, NOT_REDUCED, WRONG, FORMAT }

# Úroveň -> [najmenší menovateľ, najväčší menovateľ, najmenší deliteľ, najväčší deliteľ]
const LEVELS := {
	0: [2, 4, 2, 2],
	1: [2, 6, 2, 4],
	2: [4, 10, 3, 6],
	3: [6, 12, 4, 6],
}

var question: Fraction
var answer: Fraction
var factor: int
var _choices: Array[Fraction] = []


static func generate(level: int, rng: RandomNumberGenerator) -> SimplifyProblem:
	var limits: Array = LEVELS[level]
	var den := rng.randi_range(limits[0], limits[1])
	var num := rng.randi_range(1, den - 1)
	while Fraction.gcd(num, den) != 1:
		den = rng.randi_range(limits[0], limits[1])
		num = rng.randi_range(1, den - 1)
	var problem := SimplifyProblem.new()
	problem.factor = rng.randi_range(limits[2], limits[3])
	problem.answer = Fraction.new(num, den)
	problem.question = Fraction.new(num * problem.factor, den * problem.factor)
	return problem


func check(text: String) -> Result:
	var parsed := Fraction.parse(text)
	if parsed == null:
		return Result.FORMAT
	if not parsed.equals(answer):
		return Result.WRONG
	return Result.CORRECT if parsed.is_reduced() else Result.NOT_REDUCED


## Možnosti pre asistenciu: jedna správna a zvyšok typické chyby, všetky v základnom
## tvare a s rôznou hodnotou, aby bola správna práve jedna. Raz vygenerované sa pamätajú.
func choices(rng: RandomNumberGenerator = null, count := 4) -> Array[Fraction]:
	if not _choices.is_empty():
		return _choices
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var a := answer
	var q := question
	# Krátený len čitateľ/menovateľ, prevrátený zlomok, posun o jedna.
	var mistakes := [[a.num, q.den], [q.num, a.den], [a.den, a.num], [a.num + 1, a.den],
		[a.num, a.den + 1], [a.num, a.den - 1], [a.den - a.num, a.den]]
	mistakes.shuffle()
	_choices = [a]
	for pair: Array in mistakes:
		_add_choice(pair[0], pair[1], count)
	while _choices.size() < count:
		var den := rng.randi_range(2, a.den + 4)
		_add_choice(rng.randi_range(1, den - 1), den, count)
	_choices.shuffle()
	return _choices


func _add_choice(num: int, den: int, count: int) -> void:
	# Celé čísla (1/1, 2/1) vynecháme, výsledok krátenia je tu vždy menší ako 1.
	if _choices.size() >= count or num <= 0 or den <= 0 or num % den == 0:
		return
	var option := Fraction.new(num, den).simplified()
	for other in _choices:
		if other.equals(option):
			return
	_choices.append(option)


## Postup krok za krokom, ukáže sa pri chybe.
func explanation() -> String:
	return "%d a %d sa dajú obe vydeliť číslom %d.\n%d : %d = %d,  %d : %d = %d,  takže výsledok je %s." % [
		question.num, question.den, factor,
		question.num, factor, answer.num,
		question.den, factor, answer.den,
		answer,
	]


## Nápoveda pre prvých nepriateľov v tutoriáli.
func hint() -> String:
	return "vydeľ číslom %d" % factor


# Rozhranie, ktoré CompareProblem prepisuje: koleso odpovedí, rámček nad nepriateľom, chyby.

## `count` je počet možností na kolese (3–5 podľa obtiažnosti).
func options(count := 4) -> Array:
	return choices(null, count)


func solution() -> String:
	return str(answer)


func tag_title() -> String:
	return "SKRÁŤ"


## Zlomky (Fraction) a znaky (String) do rámčeka nad nepriateľom.
func tag_items() -> Array:
	return [question]


## Vyriešený príklad v jednom riadku ("3/6 = 1/2", "3/4 > 2/3") na spätnú väzbu a zopakovanie.
func summary() -> String:
	var parts: Array = tag_items().map(func(item: Variant) -> String: return str(item))
	if parts.has("?"):
		parts[parts.find("?")] = solution()
	else:
		parts.append_array(["=", solution()])
	return " ".join(parts)


func format_hint() -> String:
	return "Napíš zlomok v tvare 3/4."
