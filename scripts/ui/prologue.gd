extends Control
## Lekcia so stranami a otázkami. Prvá (prológ) vysvetlí zlomky od nuly (celok, dieliky, čitateľ
## a menovateľ, rovnaká hodnota, krátenie); ďalšie sa otvárajú z terminálov v základni (Campaign.lesson).
## Na stranách s otázkou sa odpovedá kolesom (1–4) a ďalej sa ide až po správnej
## odpovedi; zlá odpoveď nič nestojí, len ukáže radu. Enter = ďalej, Esc = preskočiť.
const COLORS := FractionBar.COLORS
const RIGHT := Color(0.4, 1.0, 0.55)

var _pages: Array = JSON.parse_string(FileAccess.get_file_as_string(Campaign.lesson))
var _page := -1
var _solved := false
var _leaving := false


func _ready() -> void:
	%Wheel.picked.connect(_on_picked)
	%Next.pressed.connect(_next)
	%Skip.pressed.connect(_leave)
	_show_page(0)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE:
			_leave()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_RIGHT:
			if _solved:
				_next()
		_:
			return
	get_viewport().set_input_as_handled()


func _show_page(index: int) -> void:
	_page = index
	var page: Dictionary = _pages[index]
	var question: Dictionary = page.get("question", {})
	_solved = question.is_empty()
	%Title.text = page["title"]
	%Text.text = page["text"]
	%Feedback.text = ""
	%Feedback.visible = false
	%Page.text = "%d / %d" % [index + 1, _pages.size()]
	%Hint.visible = not _solved
	if not _solved:
		%Hint.text = "Vyber odpoveď šípkami a Enterom alebo klávesom 1–%d." % question["choices"].size()
	%Next.visible = _solved
	%Next.text = "Dokončiť   →" if index == _pages.size() - 1 else "Ďalej   →"
	FractionBar.show_examples(%Bars, page.get("bars", []), Vector2(600, 60), _solved)
	var items: Array = []
	for item: Variant in page.get("items", []):
		if item is Array:
			items.append(FractionStrip.fraction(item[0], item[1], COLORS[item[2] if item.size() > 2 else "white"]))
		else:
			items.append(item)
	%Strip.items = items
	%Strip.visible = not items.is_empty()
	%Wheel.visible = not _solved
	%Wheel.enabled = not _solved
	if not _solved:
		if %Skip.has_focus():
			%Skip.release_focus()
		var choices: Array[Fraction] = []
		for text: String in question["choices"]:
			choices.append(Fraction.parse(text))
		await get_tree().process_frame  # koleso kreslí výseky podľa svojej veľkosti
		%Wheel.set_choices(choices)
	else:
		%Next.grab_focus()
	Audio.sfx("voice")


func _on_picked(text: String) -> void:
	if _solved or _leaving:
		return
	var index := _page
	var question: Dictionary = _pages[_page]["question"]
	%Feedback.visible = true
	# Koleso vracia zlomok ako text "a/b" (celé číslo ako "2").
	if text == str(Fraction.parse(question["choices"][question["answer"]])):
		_solved = true
		%Wheel.enabled = false
		%Feedback.modulate = RIGHT
		%Feedback.text = "Správne!"
		Audio.sfx("correct")
		await get_tree().create_timer(0.9).timeout
		if _page == index:
			_next()
	else:
		%Feedback.modulate = COLORS["red"]
		%Feedback.text = "Ešte nie. " + question["hint"]
		Audio.sfx("bzzt")


func _next() -> void:
	if _leaving:
		return
	if _page < _pages.size() - 1:
		_show_page(_page + 1)
	else:
		Campaign.complete_lesson(Campaign.lesson)
		_leave()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	%Wheel.enabled = false
	Audio.sfx("ui_select")
	var tween := create_tween()
	tween.tween_property(%Fade, "modulate:a", 1.0, 0.4)
	tween.tween_callback(Settings.go_to.bind(Campaign.after_lesson))
