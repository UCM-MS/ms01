extends Node
## Kampaň a základňa: 6 sekcií po 3 misiách (opakovanie, level, boss), jedna sekcia na výklenok.
## Misie sekcie sa otvoria po jej lekcii v základni, potom postupne po výhre predchádzajúcej.
## Lekcie sa otvárajú z terminálov v základni. Postup sa ukladá do user://.

const HOMEBASE := "res://scenes/levels/homebase.tscn"
const BASE_DATA := "res://data/homebase.json"
const PROLOGUE := "res://scenes/ui/prologue.tscn"
const PRACTICE := "res://scenes/ui/practice.tscn"
const ARCADE := "res://scenes/ui/arcade.tscn"
const FIRST_LESSON := "res://data/prologue.json"
## Zatiaľ sekcie 1 (Základy), 2 (Porovnávanie) a 3 (Sčítanie, zatiaľ s príkladmi na krátenie a porovnávanie); ďalšie sú naplánované v PRIBEH.md.
const MISSIONS := [
	{"scene": "res://scenes/levels/tutorial_1.tscn", "title": "Základy 1 · Kalibrácia", "topic": "opakovanie krátenia", "lesson": "res://data/prologue.json"},
	{"scene": "res://scenes/levels/level_1.tscn", "title": "Základy 2 · Hangár", "topic": "krátenie", "lesson": "res://data/prologue.json"},
	{"scene": "res://scenes/levels/level_1_boss.tscn", "title": "Základy 3 · Strážca hangára", "topic": "krátenie", "lesson": "res://data/prologue.json"},
	{"scene": "res://scenes/levels/level_2_recap.tscn", "title": "Porovnávanie 1 · Kryosklad", "topic": "porovnávanie", "lesson": "res://data/lessons/porovnavanie.json"},
	{"scene": "res://scenes/levels/level_2.tscn", "title": "Porovnávanie 2 · Kryopaluba", "topic": "porovnávanie", "lesson": "res://data/lessons/porovnavanie.json"},
	{"scene": "res://scenes/levels/level_2_boss.tscn", "title": "Porovnávanie 3 · Strážca kryokomôr", "topic": "porovnávanie", "lesson": "res://data/lessons/porovnavanie.json"},
	{"scene": "res://scenes/levels/level_3_recap.tscn", "title": "Sčítanie 1 · Náraz", "topic": "sčítanie", "lesson": "res://data/lessons/scitanie.json"},
	{"scene": "res://scenes/levels/level_3.tscn", "title": "Sčítanie 2 · Trup lode", "topic": "sčítanie", "lesson": "res://data/lessons/scitanie.json"},
	{"scene": "res://scenes/levels/level_3_boss.tscn", "title": "Sčítanie 3 · Centrálny reaktor", "topic": "sčítanie", "lesson": "res://data/lessons/scitanie.json"},
]
## Mapa kampane: všetkých 6 sekcií podľa PRIBEH.md. Misie bez scény v MISSIONS sú zatiaľ zástupné dlaždice.
const SECTIONS := [
	{"name": "Základy", "titles": ["Kalibrácia", "Hangár", "Strážca hangára"]},
	{"name": "Porovnávanie", "titles": ["Kryosklad", "Kryopaluba", "Strážca kryokomôr"]},
	{"name": "Sčítanie", "titles": ["Náraz", "Trup lode", "Centrálny reaktor"]},
	{"name": "Odčítanie", "titles": ["Opakovanie", "Vrak lode", "Strážca vraku"]},
	{"name": "Násobenie", "titles": ["Opakovanie", "Povrch planéty", "Ťažobný robot"]},
	{"name": "Delenie", "titles": ["Opakovanie", "Jadro OPTIMUM", "OPTIMUM"]},
]
## P = perfektné (všetky tri známky S), lepšie ako S.
const GRADES := ["P", "S", "A", "B", "C", "D"]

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
## Kód „unlockall“ zo skrinky: všetky misie sú otvorené.
var all_unlocked := false
## Kód „godmode“ zo skrinky (na testovanie): R-7 nestráca články a UCM Blaster je stále nabitý. Neukladá sa.
var god_mode := false


func _ready() -> void:
	load_progress()


func started() -> bool:
	return visited


## Misia sa otvorí po lekcii svojej sekcie a po výhre predchádzajúcej misie.
func unlocked(index: int) -> bool:
	return all_unlocked or MISSIONS[index]["lesson"] in lessons_done and (index == 0 or ranks.has(MISSIONS[index - 1]["scene"]))


## Lekcie z terminálov základne.
func all_lessons() -> Array:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BASE_DATA))
	return data["stations"].filter(func(s: Dictionary) -> bool: return s.has("lesson")).map(func(s: Dictionary) -> String: return s["lesson"])


func lessons_complete() -> bool:
	return all_lessons().all(func(path: String) -> bool: return path in lessons_done)


## Tajný kód zo skrinky: všetky lekcie ako hotové a všetky misie otvorené.
func unlock_all() -> void:
	lessons_done = all_lessons()
	all_unlocked = true
	save_progress()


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


## Misia s hodnotením P svieti v zoznamoch na žlto.
func perfect(scene: String) -> bool:
	return ranks.get(scene, "") == "P"


## Tlačidlo misie s hodnotením P: žlté písmo vo všetkých stavoch.
static func paint_perfect(button: Button) -> void:
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color(1.0, 0.92, 0.15))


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
	all_unlocked = false
	god_mode = false


func save_progress() -> void:
	var file := ConfigFile.new()
	file.set_value("campaign", "ranks", ranks)
	file.set_value("campaign", "lessons", lessons_done)
	file.set_value("campaign", "visited", visited)
	file.set_value("campaign", "base_tutorial", base_tutorial_done)
	file.set_value("campaign", "arcade_best", arcade_best)
	file.set_value("campaign", "all_unlocked", all_unlocked)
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
	all_unlocked = file.get_value("campaign", "all_unlocked", false)
