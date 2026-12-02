extends Control
## Lekcia so stranami a otázkami. Prvá (prológ) vysvetlí zlomky od nuly (celok, dieliky, čitateľ
## a menovateľ, rovnaká hodnota, krátenie); ďalšie sa otvárajú z terminálov v základni (Campaign.lesson).
## Na stranách s otázkou sa odpovedá kolesom (1–4) a ďalej sa ide až po správnej
## odpovedi; zlá odpoveď nič nestojí, len ukáže radu. Strana s "demo" je interaktívna ukážka
## (FractionDemo: zlučovanie a rozrezávanie dielikov, porovnanie); ďalej sa ide, až keď ju hráč
## dokončí. Enter = ďalej, Esc = preskočiť.
const COLORS := FractionBar.COLORS
const RIGHT := Color(0.4, 1.0, 0.55)

var _pages: Array = JSON.parse_string(FileAccess.get_file_as_string(Campaign.lesson))
var _page := -1
var _solved := false
var _leaving := false


func _ready() -> void:
	Audio.music("home_base")
	%Wheel.picked.connect(_on_picked)
	%Demo.message.connect(_on_demo_message)
	%Demo.solved.connect(_on_demo_solved)
	%Next.pressed.connect(_next)
	%Skip.pressed.connect(_leave)
	_show_page(0)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		_leave()
		get_viewport().set_input_as_handled()
		return
	# Kým beží ukážka, klávesy (1–9, šípky, Enter) patria jej.
	if %Demo.visible and %Demo.running():
		if %Demo.press(event):
			get_viewport().set_input_as_handled()
		return
	match event.keycode:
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
	var demo: Dictionary = page.get("demo", {})
	var asking := not question.is_empty()
	_solved = not asking and demo.is_empty()
	%Title.text = page["title"]
	%Text.text = page["text"]
	%Feedback.text = ""
	%Feedback.visible = false
	%Page.text = "%d / %d" % [index + 1, _pages.size()]
	%Hint.visible = not _solved
	if asking:
		%Hint.text = "Vyber odpoveď šípkami a Enterom alebo klávesom 1–%d." % question["choices"].size()
	elif not demo.is_empty():
		%Hint.text = "Vyber klávesom s číslom, šípkami a Enterom alebo myšou."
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
	%Wheel.visible = asking
	%Wheel.enabled = asking
	%Demo.visible = not demo.is_empty()
	if demo.is_empty():
		%Demo.stop()
	else:
		%Demo.start(demo)
	if not _solved and %Skip.has_focus():
		%Skip.release_focus()  # inak by Enter stlačil tlačidlo namiesto odpovede
	if asking:
		var choices: Array[Fraction] = []
		for text: String in question["choices"]:
			choices.append(Fraction.parse(text))
		await get_tree().process_frame  # koleso kreslí výseky podľa svojej veľkosti
		%Wheel.set_choices(choices)
	elif _solved:
		%Next.grab_focus()
	Audio.sfx("voice")


func _on_demo_message(text: String, color: Color) -> void:
	%Feedback.visible = true
	%Feedback.modulate = color
	%Feedback.text = text


## Ukážka je hotová: hráč si pozrie výsledok a Enterom ide ďalej.
func _on_demo_solved() -> void:
	_solved = true
	%Hint.visible = false
	%Next.visible = true
	%Next.grab_focus()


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
