class_name Fraction
extends RefCounted
## Zlomok ako dvojica celých čísel.

const MAX_DIGITS := 6

static var _simple := RegEx.create_from_string("^(\\d+)\\s*/\\s*(\\d+)$")
static var _integer := RegEx.create_from_string("^(\\d+)$")

var num: int
var den: int


func _init(numerator: int = 0, denominator: int = 1) -> void:
	assert(denominator != 0, "Menovateľ nesmie byť nula.")
	num = numerator
	den = denominator


static func gcd(a: int, b: int) -> int:
	a = absi(a)
	b = absi(b)
	while b != 0:
		var rest := a % b
		a = b
		b = rest
	return a


## Prečíta zápis hráča: 3/4 alebo celé číslo. Neplatný zápis vráti null.
static func parse(text: String) -> Fraction:
	var input := text.strip_edges()
	var m := _simple.search(input)
	if m != null:
		return _make(m.get_string(1), m.get_string(2))
	m = _integer.search(input)
	if m != null:
		return _make(m.get_string(1), "1")
	return null


static func _make(numerator: String, denominator: String) -> Fraction:
	if numerator.length() > MAX_DIGITS or denominator.length() > MAX_DIGITS:
		return null
	var d := denominator.to_int()
	return Fraction.new(numerator.to_int(), d) if d != 0 else null


func simplified() -> Fraction:
	var divisor := gcd(num, den)
	return Fraction.new(num / divisor, den / divisor) if divisor > 1 else Fraction.new(num, den)


func is_reduced() -> bool:
	return gcd(num, den) == 1


func equals(other: Fraction) -> bool:
	return num * other.den == other.num * den


## Celé číslo bez "/1" (koleso odpovedí ukazovalo 1/1 a 2/1 pri 1/2 + 1/2).
func _to_string() -> String:
	return str(num) if den == 1 else "%d/%d" % [num, den]
