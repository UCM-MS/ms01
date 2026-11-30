extends Node
## Kampaň a základňa: misie sa odomykajú postupne (ďalšia až po výhre predchádzajúcej),
## lekcie sa otvárajú z terminálov v základni. Postup sa ukladá do user://.

const HOMEBASE := "res://scenes/levels/homebase.tscn"
const PROLOGUE := "res://scenes/ui/prologue.tscn"
const PRACTICE := "res://scenes/ui/practice.tscn"
const ARCADE := "res://scenes/ui/arcade.tscn"
const FIRST_LESSON := "res://data/prologue.json"
const MISSIONS := [
	{"scene": "res://scenes/levels/tutorial_1.tscn", "title": "Misia 1 · Kalibrácia", "topic": "krátenie"},
	{"scene": "res://scenes/levels/level_1.tscn", "title": "Misia 2 · Hangár", "topic": "krátenie a porovnávanie"},
]
const GRADES := ["S", "A", "B", "C", "D"]

var save_path := "user://campaign.cfg"
## scéna misie -> najlepšia známka
var ranks: Dictionary = {}
var lessons_done: Array = []
## Hráč už bol v základni (Hrať potom vynechá príbeh).
var visited := false
## Návod pri prvom vstupe do základne už videl.
var base_tutorial_done := false
## téma (napr. "scitanie") -> najlepšie skóre v arkáde
var arcade_best: Dictionary = {}
## Téma, ktorú otvorí prax alebo arkáda.
var topic := "scitanie"
## Lekcia, ktorú otvorí prológ, a kam sa po nej ide.
var lesson := FIRST_LESSON
var after_lesson := HOMEBASE
## Kde R-7 stál v základni pred odchodom: [x, z, otočenie].
var base_spot: Variant = null


func _ready() -> void:
	load_progress()


func started() -> bool:
	return visited


func unlocked(index: int) -> bool:
	return index == 0 or ranks.has(MISSIONS[index - 1]["scene"])


func open_lesson(path: String) -> void:
	lesson = path
	after_lesson = HOMEBASE
	Settings.go_to(PROLOGUE)


## Prax alebo arkáda k téme terminálu; po Esc sa vráti do základne.
func open_topic(scene: String, topic_name: String) -> void:
	topic = topic_name
	Settings.go_to(scene)


func complete_lesson(path: String) -> void:
	if not path in lessons_done:
		lessons_done.append(path)
		save_progress()


func complete_mission(scene: String, rank: String) -> void:
	var old: String = ranks.get(scene, GRADES[-1])
	if not ranks.has(scene) or GRADES.find(rank) < GRADES.find(old):
		ranks[scene] = rank
	save_progress()


func reset() -> void:
	ranks = {}
	lessons_done = []
	visited = false
	base_tutorial_done = false
	arcade_best = {}
	base_spot = null


func save_progress() -> void:
	var file := ConfigFile.new()
	file.set_value("campaign", "ranks", ranks)
	file.set_value("campaign", "lessons", lessons_done)
	file.set_value("campaign", "visited", visited)
	file.set_value("campaign", "base_tutorial", base_tutorial_done)
	file.set_value("campaign", "arcade_best", arcade_best)
	file.save(save_path)


func load_progress() -> void:
	var file := ConfigFile.new()
	if file.load(save_path) != OK:
		return
	ranks = file.get_value("campaign", "ranks", {})
	lessons_done = file.get_value("campaign", "lessons", [])
	visited = file.get_value("campaign", "visited", false)
	base_tutorial_done = file.get_value("campaign", "base_tutorial", false)
	arcade_best = file.get_value("campaign", "arcade_best", {})
