class_name BossHealth
extends RefCounted
## Životy bossa: každá ruka N zásahov, trup 3N. Zničená ruka uberie trupu N,
## takže poradie ruka, ruka, trup je vždy N + N + N správnych odpovedí.

const PER_PART := {
	Settings.Difficulty.EASY: 2,
	Settings.Difficulty.NORMAL: 2,
	Settings.Difficulty.HARD: 3,
}

var per_part: int
var left: int
var right: int
var torso: int


func _init(n: int) -> void:
	per_part = n
	left = n
	right = n
	torso = 3 * n


func hit(part: StringName) -> void:
	if not alive(part):
		return
	match part:
		&"left":
			left -= 1
			if left == 0:
				torso = maxi(torso - per_part, 0)
		&"right":
			right -= 1
			if right == 0:
				torso = maxi(torso - per_part, 0)
		&"torso":
			torso -= 1


func alive(part: StringName) -> bool:
	match part:
		&"left":
			return left > 0 and not dead()
		&"right":
			return right > 0 and not dead()
	return not dead()


func dead() -> bool:
	return torso <= 0
