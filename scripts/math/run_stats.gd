class_name RunStats
extends RefCounted
## Štatistiky jedného prechodu levelom.

var correct := 0
var wrong := 0
var streak := 0
var best_streak := 0
var ult_kills := 0
## Zle vyriešené príklady so správnym výsledkom, na záverečnú obrazovku (čo si zopakovať).
var mistakes: Array[String] = []

var _start_msec := 0


func start() -> void:
	_start_msec = Time.get_ticks_msec()


func record(is_correct: bool) -> void:
	if is_correct:
		correct += 1
		streak += 1
		best_streak = maxi(best_streak, streak)
	else:
		wrong += 1
		streak = 0


func reset_streak() -> void:
	streak = 0


func accuracy() -> float:
	var total := correct + wrong
	return float(correct) / total if total > 0 else 1.0


## Čas, ktorý sa nepočíta (rozhliadanie na rozcestí).
func skip(msec: int) -> void:
	_start_msec += msec


func seconds() -> float:
	return (Time.get_ticks_msec() - _start_msec) / 1000.0
