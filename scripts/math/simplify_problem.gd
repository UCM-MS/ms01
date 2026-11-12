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
}

var question: Fraction
var answer: Fraction
var factor: int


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
