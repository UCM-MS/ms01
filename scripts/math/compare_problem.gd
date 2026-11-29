class_name CompareProblem
extends SimplifyProblem
## Príklad na porovnávanie (level 1): dva zlomky, hráč napíše <, > alebo =.
## Dedí od SimplifyProblem, aby ho nepriateľ, level aj HUD používali rovnako.

const SIGNS := ["<", "=", ">"]
## Úroveň -> najväčší menovateľ. Úroveň 0 má oba zlomky s rovnakým menovateľom.
const MAX_DEN := {0: 8, 1: 6, 2: 10, 3: 12}

var left: Fraction
var right: Fraction
var sign := "="


static func make(level: int, rng: RandomNumberGenerator) -> CompareProblem:
	var max_den: int = MAX_DEN[level]
	var den := rng.randi_range(3, max_den)
	var a := Fraction.new(rng.randi_range(1, den - 1), den)
	var b: Fraction
	if rng.randf() < 1.0 / 3.0:
		# Rovnaká hodnota, iný zápis: 1/2 = 2/4.
		var k := rng.randi_range(2, 3)
		b = Fraction.new(a.num * k, a.den * k)
	elif level == 0:
		var num := a.num
		while num == a.num:
			num = rng.randi_range(1, den - 1)
		b = Fraction.new(num, den)
	else:
		b = a
		while b.equals(a):
			var d := rng.randi_range(2, max_den)
			b = Fraction.new(rng.randi_range(1, d - 1), d)
	if rng.randf() < 0.5:
		var swap := a
		a = b
		b = swap
	var problem := CompareProblem.new()
	problem.left = a
	problem.right = b
	problem.question = a
	problem.answer = a
	var diff := a.num * b.den - b.num * a.den
	problem.sign = "<" if diff < 0 else (">" if diff > 0 else "=")
	return problem


func check(text: String) -> Result:
	var typed := text.strip_edges()
	if not typed in SIGNS:
		return Result.FORMAT
	return Result.CORRECT if typed == sign else Result.WRONG


## Znaky sú vždy tri, bez ohľadu na obtiažnosť.
func options(_count := 4) -> Array:
	return SIGNS


func solution() -> String:
	return sign


func tag_title() -> String:
	return "POROVNAJ"


func tag_items() -> Array:
	return [left, "?", right]


func format_hint() -> String:
	return "Napíš znak <, > alebo =. Čiarka je <, bodka je >."


func explanation() -> String:
	if left.den == right.den:
		return "Menovatele sú rovnaké, porovnáme čitateľov: %d %s %d,\ntakže %s %s %s." % [
			left.num, sign, right.num, left, sign, right]
	var common := left.den * right.den / Fraction.gcd(left.den, right.den)
	var a := left.num * (common / left.den)
	var b := right.num * (common / right.den)
	return "Prevedieme na spoločný menovateľ %d: %s = %d/%d a %s = %d/%d.\n%d %s %d, takže %s %s %s." % [
		common, left, a, common, right, b, common, a, sign, b, left, sign, right]


func hint() -> String:
	return "väčší čitateľ = väčší zlomok" if left.den == right.den else "nájdi spoločný menovateľ"
