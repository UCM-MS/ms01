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
const MENU := "res://scenes/ui/main_menu.tscn"
const LEARNING := "res://scenes/ui/fractions_workshop.tscn"
const FOUNDATIONS_DATA := "res://data/lessons/foundations.json"
## Zatiaľ sekcie 1 (Základy), 2 (Porovnávanie), 3 (Sčítanie) a 4 (Odčítanie); ďalšie sú naplánované v PRIBEH.md. Názvy misií sú v SECTIONS.
const MISSIONS := [
	{"scene": "res://scenes/levels/tutorial_1.tscn", "lesson": "res://data/prologue.json"},
	{"scene": "res://scenes/levels/level_1.tscn", "lesson": "res://data/prologue.json"},
	{"scene": "res://scenes/levels/level_1_boss.tscn", "lesson": "res://data/prologue.json"},
	{"scene": "res://scenes/levels/level_2_recap.tscn", "lesson": "res://data/lessons/porovnavanie.json"},
	{"scene": "res://scenes/levels/level_2.tscn", "lesson": "res://data/lessons/porovnavanie.json"},
	{"scene": "res://scenes/levels/level_2_boss.tscn", "lesson": "res://data/lessons/porovnavanie.json"},
	{"scene": "res://scenes/levels/level_3_recap.tscn", "lesson": "res://data/lessons/scitanie.json"},
	{"scene": "res://scenes/levels/level_3.tscn", "lesson": "res://data/lessons/scitanie.json"},
	{"scene": "res://scenes/levels/level_3_boss.tscn", "lesson": "res://data/lessons/scitanie.json"},
	{"scene": "res://scenes/levels/level_4_recap.tscn", "lesson": "res://data/lessons/odcitanie.json"},
	{"scene": "res://scenes/levels/level_4.tscn", "lesson": "res://data/lessons/odcitanie.json"},
	{"scene": "res://scenes/levels/level_4_boss.tscn", "lesson": "res://data/lessons/odcitanie.json"},
]
## Mapa kampane: všetkých 6 sekcií podľa PRIBEH.md. Misie bez scény v MISSIONS sú zatiaľ zástupné dlaždice.
const SECTIONS := [
	{"name": "Základy", "titles": ["Kalibrácia", "Hangár", "Strážca hangára"]},
	{"name": "Porovnávanie", "titles": ["Kryosklad", "Kryopaluba", "Strážca kryokomôr"]},
	{"name": "Sčítanie", "titles": ["Náraz", "Trup lode", "Centrálny reaktor"]},
	{"name": "Odčítanie", "titles": ["Zásoby", "Kyslíková stanica", "Strážca zásob"]},
	{"name": "Násobenie", "titles": ["Montáž", "Továreň", "Replikátor"]},
	{"name": "Finále", "titles": ["Uzávera", "Jadro OPTIMUM", "OPTIMUM"]},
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
var after_fractal_lab := "res://scenes/ui/main_menu.tscn"
## Kde R-7 stál v základni pred odchodom: [x, z, otočenie].
var base_spot: Variant = null
var after_learning := MENU
var _foundations: Array = JSON.parse_string(FileAccess.get_file_as_string(FOUNDATIONS_DATA))
var learning_done: Array = []
var learning_checkpoint: Dictionary = {}
var legacy_campaign_access := false
## Kód „unlockall“ zo skrinky: všetky misie sú otvorené.
var all_unlocked := false
## Kód „godmode“ zo skrinky (na testovanie): R-7 nestráca články a UCM Blaster je stále nabitý. Neukladá sa.
var god_mode := false
## Oprava vyhliadky: 0 = prvá priehradka nedokončená, 1 = jeden celok postavený, 2 = ďalekohľad beží.
var observatory := 0
## Dielňa poslala hráča rovno k ďalekohľadu (jednorazovo, neukladá sa).
var open_observatory := false
## Hotové opravy na vyhliadke: id úlohy -> prvý test bol správny bez pomoci (záznam pre pilot).
var repairs: Dictionary = {}
## Miestnosti základne, ktorých dvere sa už otvorili (animácia otvorenia len raz).
var rooms_seen: Array = []
## Najlepší výsledok vo Výzvach: koľko z piatich úloh prešlo na prvý pokus.
var challenge_best := 0
## Miestnosť -> deň (unix čas / 86400), kedy v nej hráč naposledy vyriešil úlohu.
var played: Dictionary = {}


func _ready() -> void:
	load_progress()


## Misia sa otvorí po lekcii svojej sekcie a po výhre predchádzajúcej misie.
func unlocked(index: int) -> bool:
	return all_unlocked or (
		(legacy_campaign_access or foundations_complete()) and FIRST_LESSON in lessons_done
		and MISSIONS[index]["lesson"] in lessons_done
		and (index == 0 or ranks.has(MISSIONS[index - 1]["scene"]))
	)


func foundations_complete() -> bool:
	return _foundations.all(func(episode: Dictionary) -> bool: return episode["id"] in learning_done)


func foundation_episodes() -> Array:
	return _foundations


func open_learning(return_scene: String) -> void:
	after_learning = return_scene
	Settings.go_to(LEARNING)


func set_learning_checkpoint(episode: String, step: int, variant: int) -> void:
	learning_checkpoint = {"episode": episode, "step": step, "variant": variant}
	save_progress()


func complete_foundation(episode: String) -> void:
	if episode not in learning_done:
		learning_done.append(episode)
	learning_checkpoint.clear()
	save_progress()


## Postup vyhliadky len rastie, aby opakovanie nezmazalo hotovú opravu.
func reach_observatory(stage: int) -> void:
	if stage > observatory:
		observatory = mini(stage, 2)
		save_progress()


## Podmienka dverí miestnosti z data/homebase.json, napr. "episode:comparison" alebo "rooms:supply,reactor".
func room_open(needs: String) -> bool:
	if all_unlocked or legacy_campaign_access:
		return true
	var arg := needs.substr(needs.find(":") + 1)  # cesta lekcie sama obsahuje "res://"
	match needs.get_slice(":", 0):
		"observatory":
			return observatory == 2
		"episode":
			return arg in learning_done
		"lesson":
			return arg in lessons_done
		"rooms":
			return Array(arg.split(",")).all(room_done)
	return false


## Všetky úlohy hry v miestnosti (data/games.json) sú hotové.
func room_done(room: String) -> bool:
	return RoomGame.games()[room]["jobs"].all(func(job: Dictionary) -> bool: return repairs.has(job["id"]))


static func today() -> int:
	return int(Time.get_unix_time_from_system() / 86400.0)


func mark_played(room: String) -> void:
	played[room] = today()
	save_progress()


## Záznam pre učiteľa (CSV so ;): prvé odpovede bez pomoci a súhrn. Bez mena žiaka.
func export_record(path := "user://zaznam_ziaka.csv") -> String:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_line("uloha;prvy_pokus_bez_pomoci")
	for id: String in repairs:
		file.store_line("%s;%s" % [id, "ano" if repairs[id] else "nie"])
	file.store_line("zaklady_hotove;%d/%d" % [learning_done.size(), _foundations.size()])
	file.store_line("vyzvy_najlepsie;%d/5" % challenge_best)
	return ProjectSettings.globalize_path(path)


## Zapíše len prvé dokončenie, aby opakovanie neprepísalo samostatnú odpoveď.
func record_repair(id: String, independent: bool) -> void:
	if not repairs.has(id):
		repairs[id] = independent
		save_progress()


func campaign_hint() -> String:
	if not all_unlocked and not legacy_campaign_access and not foundations_complete():
		return "Najprv prejdi dielňu zlomkov. Potom si vyskúšaj krátenie pred prvou misiou."
	if FIRST_LESSON not in lessons_done:
		return "Pred prvou misiou si precvič krátenie zlomkov."
	return ""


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


func open_lesson(path: String, return_scene := HOMEBASE) -> void:
	lesson = path
	after_lesson = return_scene
	Settings.go_to(PROLOGUE)


func open_fractal_lab(return_scene: String) -> void:
	after_fractal_lab = return_scene
	Settings.go_to("res://scenes/ui/fractal_lab.tscn")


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
	learning_done = []
	learning_checkpoint = {}
	legacy_campaign_access = false
	all_unlocked = false
	god_mode = false
	observatory = 0
	open_observatory = false
	repairs = {}
	rooms_seen = []
	challenge_best = 0
	played = {}


func save_progress() -> void:
	var file := ConfigFile.new()
	file.set_value("campaign", "ranks", ranks)
	file.set_value("campaign", "lessons", lessons_done)
	file.set_value("campaign", "visited", visited)
	file.set_value("campaign", "base_tutorial", base_tutorial_done)
	file.set_value("campaign", "arcade_best", arcade_best)
	file.set_value("campaign", "all_unlocked", all_unlocked)
	file.set_value("learning", "completed", learning_done)
	file.set_value("learning", "checkpoint", learning_checkpoint)
	file.set_value("learning", "legacy_campaign_access", legacy_campaign_access)
	file.set_value("observatory", "stage", observatory)
	file.set_value("observatory", "repairs", repairs)
	file.set_value("base", "rooms_seen", rooms_seen)
	file.set_value("base", "challenge_best", challenge_best)
	file.set_value("base", "played", played)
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
	learning_done = file.get_value("learning", "completed", [])
	learning_checkpoint = file.get_value("learning", "checkpoint", {})
	var stage: Variant = file.get_value("observatory", "stage", 0)
	observatory = clampi(stage, 0, 2) if stage is int else 0
	var done: Variant = file.get_value("observatory", "repairs", {})
	repairs = done if done is Dictionary else {}
	var seen: Variant = file.get_value("base", "rooms_seen", [])
	rooms_seen = seen if seen is Array else []
	var best: Variant = file.get_value("base", "challenge_best", 0)
	challenge_best = clampi(best, 0, 5) if best is int else 0
	var days: Variant = file.get_value("base", "played", {})
	played = days if days is Dictionary else {}
	legacy_campaign_access = file.get_value(
		"learning", "legacy_campaign_access",
		not file.has_section("learning") and (FIRST_LESSON in lessons_done or not ranks.is_empty())
	)
