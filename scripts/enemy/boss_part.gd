class_name BossPart
extends Enemy
## Časť strážcu: ľavá ruka, pravá ruka, trup alebo odraz útoku. Pre level je to nepriateľ
## s príkladom a štítkom, ale nechodí a správna odpoveď ide bossovi ako zásah.

const NAMES := {&"left": "ĽAVÁ RUKA", &"right": "PRAVÁ RUKA", &"torso": "TRUP"}

var part: StringName
var boss: Boss
var anchor: Node3D
## Pri odraze: sekundy do úderu.
var deadline := 0.0


func _ready() -> void:
	pass  # bez modelu robota, telo je mech bossa


func _process(delta: float) -> void:
	if part == &"parry" and is_active() and not Settings.student:
		deadline = maxf(deadline - delta, 0.0)


## Miesto štítku: ruky ďaleko do strán, trup nad hlavou, odraz na mieste štítku útočiacej ruky
## (ten sa počas odrazu schová). Odstupy rastú s veľkosťou mecha, ale pomalšie,
## lebo štítok má stálu veľkosť na obrazovke a väčší mech stojí ďalej.
func head_position() -> Vector3:
	if part == &"torso":
		return anchor.global_position + Vector3.UP * 1.6 * boss.size
	var out := (anchor.global_position - boss.chest_position()) * Vector3(1, 0, 1)
	return anchor.global_position + out.normalized() * (1.4 + 1.2 * boss.size) + Vector3.UP * 0.4 * boss.size


func body_position() -> Vector3:
	return anchor.global_position


func destroy(big := false) -> void:
	if is_active():
		boss.on_part_hit(self, big)


## Časť skončila: ruka zničená alebo odraz vyriešený.
func finish() -> void:
	_state = State.GONE


func label() -> String:
	if part == &"parry":
		if Settings.student:
			return "PRERUŠ NABÍJANIE" if boss.charge else "ODRAZ"
		return ("PRERUŠ NABÍJANIE · %d s" if boss.charge else "ODRAZ · %d s") % ceili(deadline)
	var hp: int = boss.health.get(part)
	var full: int = boss.health.per_part * (3 if part == &"torso" else 1)
	return "%s %s%s" % [boss.part_names().get(part, NAMES[part]), "●".repeat(hp), "○".repeat(full - hp)]
