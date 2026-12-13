extends Node
## Nastavenia hráča (analýza, kap. 8): obtiažnosť určuje čas, za ktorý nepriateľ
## dôjde k hráčovi (dá sa upraviť aj ručne), aké ťažké sú príklady a koľko možností
## má koleso odpovedí. Ukladá sa do user://.

enum Difficulty { EASY, NORMAL, HARD }

const NAMES := {
	Difficulty.EASY: "Easy",
	Difficulty.NORMAL: "Normal",
	Difficulty.HARD: "Hard",
}
const DEFAULT_TIMES := {
	Difficulty.EASY: 45.0,
	Difficulty.NORMAL: 30.0,
	Difficulty.HARD: 20.0,
}
## O koľko úrovní ťažšie príklady dostane nepriateľ oproti levelu.
const MATH_SHIFT := {
	Difficulty.EASY: -1,
	Difficulty.NORMAL: 0,
	Difficulty.HARD: 1,
}
## Počet možností na kolese odpovedí (asistencia).
const WHEEL_CHOICES := {
	Difficulty.EASY: 3,
	Difficulty.NORMAL: 4,
	Difficulty.HARD: 5,
}
const MIN_TIME := 10.0
const MAX_TIME := 90.0
const PATH := "user://settings.cfg"

var difficulty := Difficulty.NORMAL
## Sekundy, za ktoré nepriateľ prejde k hráčovi.
var approach_time := 30.0
var music_volume := 0.7
var sfx_volume := 1.0
## Asistencia: namiesto písania sa vyberá z kolesa možností.
var assist := false
## Študentský režim: roboty stoja a strážca nemá časový limit, na odpoveď je neobmedzený čas.
var student := false
## Menej pohybu: animácie skočia rovno na koniec (rovnaký výsledok, bez pohybu).
var reduced_motion := false


func _ready() -> void:
	load_settings()
	apply_volume()


func set_difficulty(value: Difficulty) -> void:
	difficulty = value
	approach_time = DEFAULT_TIMES[value]


func apply_volume() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Hudba"), linear_to_db(max(music_volume, 0.001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Efekty"), linear_to_db(max(sfx_volume, 0.001)))


func save_settings() -> void:
	var file := ConfigFile.new()
	file.set_value("game", "difficulty", difficulty)
	file.set_value("game", "approach_time", approach_time)
	file.set_value("game", "assist", assist)
	file.set_value("game", "student", student)
	file.set_value("game", "reduced_motion", reduced_motion)
	file.set_value("audio", "music", music_volume)
	file.set_value("audio", "sfx", sfx_volume)
	file.save(PATH)


func load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	difficulty = file.get_value("game", "difficulty", difficulty)
	approach_time = clampf(file.get_value("game", "approach_time", approach_time), MIN_TIME, MAX_TIME)
	assist = file.get_value("game", "assist", assist)
	student = file.get_value("game", "student", student)
	reduced_motion = file.get_value("game", "reduced_motion", reduced_motion)
	music_volume = file.get_value("audio", "music", music_volume)
	sfx_volume = file.get_value("audio", "sfx", sfx_volume)


func go_to(scene_path: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(scene_path)
