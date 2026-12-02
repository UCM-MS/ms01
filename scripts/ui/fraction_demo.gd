class_name FractionDemo
extends Control
## Interaktívna ukážka v lekcii: krátenie ako zlučovanie dielikov, rozširovanie ako ich rozrezanie
## a porovnanie dvoch článkov. Dieťa vyberá klávesmi 1–N, šípkami a Enterom alebo myšou a hneď
## vidí, čo sa s dielikmi stane. Zlá voľba nič nestojí, len ukáže prečo nejde: skupina, ktorá by
## bola napoly nabitá, zasvieti na žlto a článok sa zatrasie.
##
## Strana lekcie (data/prologue.json, data/lessons/*.json):
##   {"demo": {"type": "reduce", "fraction": [6, 9], "divisors": [2, 3, 5]}}
##   {"demo": {"type": "expand", "fraction": [2, 5], "targets": [8, 10, 12]}}
##   {"demo": {"type": "compare", "a": [3, 4], "b": [2, 3], "targets": [7, 10, 12]}}
## Pri porovnaní sú "targets" voliteľné: bez nich (alebo pri rovnakých menovateľoch) sa hneď porovnáva.

signal message(text: String, color: Color)
signal solved

enum Step { IDLE, DIVIDE, CUT, SIGN, DONE }

const FONT: Font = preload("res://assets/ui/font_bold.tres")
const COLORS := FractionBar.COLORS
const RIGHT := Color(0.4, 1.0, 0.55)
const WARN := Color(1.0, 0.72, 0.2)
const NEUTRAL := Color(0.76, 0.9, 0.96)
const SIGNS := ["<", "=", ">"]
const BAR_WIDTH := 780.0
const BAR_HEIGHT := 56.0
const BAR_GAP := 28.0
const STRIP_HEIGHT := 80.0
const OPTION := Vector2(112, 52)
const OPTION_GAP := 18.0


## Článok, ktorý sa dá plynulo zlučovať aj rozrezávať. Kreslí sa `fine` rovnakých dielikov, nabitých
## je `lit`. Hranica za každým `group`-tým dielikom je pevná, ostatné majú silu `seam`
## (0 = zlúčené, 1 = rozdelené).
class Bar:
	var num := 1
	var den := 2
	var color := Color.WHITE
	var fine := 2
	var lit := 1
	var group := 1
	var seam := 1.0
	var shake := 0.0
	var glow := 0.0
	## Skupiny po `brackets` dielikov vyznačené pod článkom (0 = žiadne) a tie z nich, čo nejdú.
	var brackets := 0
	var bad: Array[int] = []
	## Skúšobné rezy: kam by padli, keby sa článok rozrezal na `probe` dielikov (0 = žiadne).
	var probe := 0
	var numbers := false

	func _init(numerator: int, denominator: int, bar_color: Color) -> void:
		num = numerator
		den = denominator
		color = bar_color
		reset()

	func reset() -> void:
		fine = den
		lit = num
		group = 1
		seam = 1.0


var _spec: Dictionary = {}
var _type := ""
var _bars: Array[Bar] = []
var _start: Array = []  ## pôvodné zlomky [[čitateľ, menovateľ], ...]
var _step := Step.IDLE
var _options: Array = []
var _labels: Array[String] = []  ## nápisy na voľbách; ostanú aj po dokončení
var _tried: Array[int] = []
var _selected := 0
var _busy := false
var _run := 0
var _time := 0.0
var _reveal := 0.0
var _history: Array = []  ## pri krátení a rozširovaní: zlomky po krokoch
var _pending := ""  ## rozpracovaný krok na páse: ": 2" alebo "· 3"
var _sign := "?"
var _strip: FractionStrip
var _housing := _housing_style()


func _ready() -> void:
	_strip = FractionStrip.new()
	_strip.font_size = 30
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_strip)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_time += delta
		queue_redraw()


## Spustí ukážku podľa strany lekcie.
func start(spec: Dictionary) -> void:
	_run += 1
	_spec = spec
	_type = spec.get("type", "reduce")
	_bars.clear()
	_start.clear()
	_history.clear()
	_pending = ""
	_sign = "?"
	_reveal = 0.0
	_busy = false
	var fractions: Array = [spec["fraction"]] if _type != "compare" else [spec["a"], spec["b"]]
	for i in fractions.size():
		var pair: Array = fractions[i]
		_bars.append(Bar.new(int(pair[0]), int(pair[1]), COLORS["cyan" if i == 0 else "red"]))
		_start.append([int(pair[0]), int(pair[1])])
	_history.append(_start[0].duplicate())
	custom_minimum_size = Vector2(BAR_WIDTH + 40.0, _options_y() + OPTION.y + 8.0)
	match _type:
		"reduce":
			_begin(Step.DIVIDE)
		"expand":
			_begin(Step.CUT)
		_:
			var different := _bars[0].den != _bars[1].den
			_begin(Step.CUT if different and spec.has("targets") else Step.SIGN)
	_refresh_strip()


func stop() -> void:
	_run += 1
	_step = Step.IDLE
	_busy = false


func running() -> bool:
	return _step != Step.IDLE and _step != Step.DONE


## Kláves z lekcie. Vráti true, ak ho ukážka spotrebovala.
func press(event: InputEventKey) -> bool:
	if not running():
		return false
	var index := -1
	if event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_9:
		index = event.physical_keycode - KEY_1
	elif event.keycode >= KEY_KP_1 and event.keycode <= KEY_KP_9:
		index = event.keycode - KEY_KP_1
	if index >= 0:
		_choose(index)
		return true
	match event.keycode:
		KEY_LEFT, KEY_RIGHT:
			if not _busy:
				_selected = wrapi(_selected + (1 if event.keycode == KEY_RIGHT else -1), 0, _options.size())
				Audio.sfx("ui_move")
			return true
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_choose(_selected)
			return true
	return false


func _gui_input(event: InputEvent) -> void:
	if not running():
		return
	var rects := _option_rects()
	if event is InputEventMouseMotion:
		for i in rects.size():
			if rects[i].has_point(event.position) and i != _selected and not _busy:
				_selected = i
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in rects.size():
			if rects[i].has_point(event.position):
				_choose(i)
				accept_event()


# ---------------------------------------------------------------- Kroky

func _begin(step: Step) -> void:
	_step = step
	_tried.clear()
	_selected = 0
	match step:
		Step.DIVIDE:
			_options = _ints(_spec.get("divisors", [2, 3, 5]))
			message.emit("Po koľkých dielikoch ich zlúčiš? Vyber číslo.", NEUTRAL)
		Step.CUT:
			_options = _ints(_spec.get("targets", []))
			if _type == "expand":
				message.emit("Na koľko dielikov rozrežeš článok?", NEUTRAL)
			else:
				message.emit("Dieliky sú rôzne veľké. Na koľko rovnakých rozrežeš oba články?", NEUTRAL)
		Step.SIGN:
			_options = SIGNS
			message.emit("Ktorý článok je nabitý viac? Doplň znak medzi zlomky: <, = alebo >.", NEUTRAL)
	_labels.clear()
	for option: Variant in _options:
		_labels.append(": %d" % int(option) if step == Step.DIVIDE else str(option))


func _choose(index: int) -> void:
	if _busy or not running() or index < 0 or index >= _options.size():
		return
	_selected = index
	match _step:
		Step.DIVIDE:
			_divide(int(_options[index]), index)
		Step.CUT:
			_cut(int(_options[index]), index)
		Step.SIGN:
			_compare(index)


## Krátenie: pod článkom sa vyznačia skupiny po `d` dielikov. Keď je každá skupina celá nabitá alebo
## celá prázdna, vnútorné hranice zmiznú a z každej skupiny je jeden väčší dielik.
func _divide(d: int, index: int) -> void:
	var bar := _bars[0]
	var run := _run
	_busy = true
	Audio.sfx("ui_select")
	bar.brackets = d
	bar.bad = bad_groups(bar.num, bar.den, d)
	await _wait(0.45)
	if run != _run:
		return
	if not bar.bad.is_empty():
		await _refuse(bar, index, _why_not_divide(bar.num, bar.den, d), run)
		if run == _run:
			bar.brackets = 0
			bar.bad.clear()
		return
	_pending = ": %d" % d
	_refresh_strip()
	Audio.sfx("spark")
	bar.group = d
	await _tween(bar, "seam", 0.0, 0.6)
	if run != _run:
		return
	bar.num /= d
	bar.den /= d
	bar.brackets = 0
	bar.reset()
	_pending = ""
	_history.append([bar.num, bar.den])
	_refresh_strip()
	_tried.clear()
	if Fraction.gcd(bar.num, bar.den) == 1:
		_finish("Hotovo! %d/%d sa už nedá krátiť. To je základný tvar." % [bar.num, bar.den])
	else:
		message.emit("Zlúčené po %d. Nabité je stále rovnako veľa. Dá sa ešte?" % d, NEUTRAL)
		_busy = false


## Rozširovanie: najprv sa ukáže, kam by padli rezy. Rovnaké dieliky vzniknú, len keď nové rezy
## sedia na starých hraniciach; potom sa každý dielik rozreže na rovnaké menšie.
func _cut(target: int, index: int) -> void:
	var run := _run
	_busy = true
	Audio.sfx("ui_select")
	var wrong: Array[Bar] = []
	for bar in _bars:
		bar.probe = target
		if target % bar.den != 0:
			wrong.append(bar)
	await _wait(0.55)
	if run != _run:
		return
	if not wrong.is_empty():
		var why := "%s rozrezať na %d rovnakých. Rezy nesedia na hranice dielikov." % [
			_parts_cannot(wrong[0].den), target]
		await _refuse(wrong[0], index, why, run, wrong)
		if run == _run:
			for bar in _bars:
				bar.probe = 0
		return
	_pending = "· "
	for bar in _bars:
		var m := target / bar.den
		bar.probe = 0
		bar.fine = target
		bar.lit = bar.num * m
		bar.group = m
		bar.seam = 0.0
	_refresh_strip()
	Audio.sfx("spark")
	for bar in _bars:
		create_tween().tween_property(bar, "seam", 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	await _wait(0.65)
	if run != _run:
		return
	for bar in _bars:
		bar.num *= target / bar.den
		bar.den = target
		bar.reset()
	_pending = ""
	if _type == "expand":
		_history.append([_bars[0].num, _bars[0].den])
		_refresh_strip()
		_finish("Každý dielik je rozrezaný: %d/%d = %d/%d. Nabité je stále rovnako veľa." % [
			_start[0][0], _start[0][1], _bars[0].num, _bars[0].den])
		return
	_refresh_strip()
	_begin(Step.SIGN)
	message.emit("Teraz majú oba články %d rovnakých dielikov. Doplň znak: <, = alebo >." % target, NEUTRAL)
	_busy = false


func _compare(index: int) -> void:
	var a := _bars[0]
	var b := _bars[1]
	var truth := 1 + signi(a.num * b.den - b.num * a.den)
	if index != truth:
		_mark_tried(index)
		Audio.sfx("bzzt")
		message.emit("Ešte nie. " + _compare_hint(), COLORS["red"])
		return
	_busy = true
	_sign = SIGNS[truth]
	_refresh_strip()
	for bar in _bars:
		bar.numbers = true
	create_tween().tween_property(self, "_reveal", 1.0, 0.45)
	if truth != 1:
		var bigger := a if truth == 2 else b
		create_tween().tween_property(bigger, "glow", 1.0, 0.45)
	var text := "Správne! %d/%d %s %d/%d" % [a.num, a.den, _sign, b.num, b.den]
	if a.den != _start[0][1] or b.den != _start[1][1]:
		text += ", takže %d/%d %s %d/%d." % [_start[0][0], _start[0][1], _sign, _start[1][0], _start[1][1]]
	_finish(text)


func _refuse(bar: Bar, index: int, why: String, run: int, shaking: Array[Bar] = []) -> void:
	_mark_tried(index)
	Audio.sfx("bzzt")
	var targets: Array[Bar] = [bar]
	if not shaking.is_empty():
		targets = shaking
	for target in targets:
		target.shake = 1.0
		create_tween().tween_property(target, "shake", 0.0, 0.5)
	message.emit(why, COLORS["red"])
	await _wait(1.0)
	if run == _run:
		_busy = false


## Zlá voľba sa prečiarkne a výber sa posunie na ďalšiu neskúšanú, aby Enter neskúšal stále to isté.
func _mark_tried(index: int) -> void:
	if not index in _tried:
		_tried.append(index)
	for step in range(1, _options.size()):
		var next := (index + step) % _options.size()
		if not next in _tried:
			_selected = next
			return


func _finish(text: String) -> void:
	_step = Step.DONE
	_busy = false
	Audio.sfx("correct")
	message.emit(text, RIGHT)
	solved.emit()


# ---------------------------------------------------------------- Texty

## Skupiny, ktoré pri zlučovaní po `d` nejdú: neúplná na konci alebo len čiastočne nabitá.
static func bad_groups(num: int, den: int, d: int) -> Array[int]:
	var bad: Array[int] = []
	for g in ceili(float(den) / d):
		var first := g * d
		var count := mini(d, den - first)
		var charged := clampi(num - first, 0, count)
		if count < d or (charged > 0 and charged < count):
			bad.append(g)
	return bad


static func _why_not_divide(num: int, den: int, d: int) -> String:
	if den % d != 0:
		return "%s rozdeliť na skupiny po %d. Niečo zvýši." % [_parts_cannot(den), d]
	return "Jedna skupina by bola nabitá len sčasti: %d sa nedá vydeliť číslom %d." % [num, d]


## "9 dielikov sa nedá", "4 dieliky sa nedajú", "1 dielik sa nedá" – číslo aj sloveso v správnom tvare.
static func _parts_cannot(count: int) -> String:
	if count >= 2 and count <= 4:
		return "%d dieliky sa nedajú" % count
	return "%d %s sa nedá" % [count, "dielik" if count == 1 else "dielikov"]


func _compare_hint() -> String:
	var a := _bars[0]
	var b := _bars[1]
	if a.den == b.den:
		return "Dieliky sú rovnako veľké, rozhoduje, koľko ich svieti."
	if a.num == b.num:
		return "Svieti rovnako veľa dielikov. Ktoré sú väčšie?"
	return "Pozri, ktorý článok je nabitý ďalej doprava."


func _refresh_strip() -> void:
	var items: Array = []
	if _type == "compare":
		var a := _bars[0]
		var b := _bars[1]
		var cut: bool = a.den != _start[0][1] or b.den != _start[1][1] or _pending != ""
		if cut:
			items.append(FractionStrip.fraction(_start[0][0], _start[0][1]))
			items.append("=")
		items.append(_side(a, _start[0], COLORS["cyan"]))
		items.append(_sign)
		items.append(_side(b, _start[1], COLORS["red"]))
		if cut:
			items.append("=")
			items.append(FractionStrip.fraction(_start[1][0], _start[1][1]))
	else:
		for i in _history.size():
			if i > 0:
				items.append("=")
			var last := i == _history.size() - 1 and _pending == ""
			var color: Color = (RIGHT if _step == Step.DONE else COLORS["cyan"]) if last else COLORS["white"]
			items.append(FractionStrip.fraction(_history[i][0], _history[i][1], color))
		if _pending != "":
			var bar := _bars[0]
			items.append("=")
			if _type == "reduce":
				items.append({"num": "%d %s" % [bar.num, _pending], "den": "%d %s" % [bar.den, _pending],
					"color": COLORS["cyan"]})
			else:
				var m := bar.fine / bar.den
				items.append({"num": "%d · %d" % [bar.num, m], "den": "%d · %d" % [bar.den, m], "color": COLORS["cyan"]})
	_strip.items = items


## Zlomok na páse pri porovnaní: počas rezania ukáže násobenie, inak aktuálny tvar.
func _side(bar: Bar, original: Array, color: Color) -> Dictionary:
	if _pending != "" and bar.fine != bar.den:
		var m := bar.fine / bar.den
		return {"num": "%d · %d" % [bar.num, m], "den": "%d · %d" % [bar.den, m], "color": color}
	return FractionStrip.fraction(bar.num, bar.den, color)


# ---------------------------------------------------------------- Kreslenie

func _draw() -> void:
	_strip.position = Vector2.ZERO
	_strip.size = Vector2(size.x, STRIP_HEIGHT)
	for i in _bars.size():
		_draw_bar(_bars[i], _bar_rect(i))
	if _type == "compare" and _reveal > 0.0:
		_draw_guides()
	_draw_options()


func _bar_rect(index: int) -> Rect2:
	return Rect2((size.x - BAR_WIDTH) / 2.0, STRIP_HEIGHT + 6.0 + index * (BAR_HEIGHT + BAR_GAP), BAR_WIDTH, BAR_HEIGHT)


func _chamber(rect: Rect2) -> Rect2:
	return Rect2(rect.position + Vector2(12, 0), Vector2(rect.size.x - 24, rect.size.y)).grow(-6.0)


func _draw_bar(bar: Bar, base: Rect2) -> void:
	var rect := base
	rect.position.x += sin(_time * 48.0) * 9.0 * bar.shake
	var case := Rect2(rect.position + Vector2(12, 0), Vector2(rect.size.x - 24, rect.size.y))
	for x in [rect.position.x + 2.0, rect.end.x - 16.0]:
		draw_rect(Rect2(x, rect.position.y + rect.size.y * 0.30, 14, rect.size.y * 0.40), Color("#365571"))
	draw_style_box(_housing, case)
	var chamber := case.grow(-6.0)
	draw_rect(chamber, Color("#0c1727"))

	var width := chamber.size.x / bar.fine
	var dark := bar.color.darkened(0.83)
	var charge := bar.color.darkened(0.14).lerp(bar.color.lightened(0.35), bar.glow)
	for i in bar.fine:
		# Pevné hranice majú medzeru 2 px, ostatné sa pri zlučovaní stiahnu na nulu.
		var left := 2.0 if i % bar.group == 0 else 2.0 * bar.seam
		var right := 2.0 if (i + 1) % bar.group == 0 else 2.0 * bar.seam
		var cell := Rect2(chamber.position.x + i * width + left, chamber.position.y + 2.0,
			width - left - right, chamber.size.y - 4.0)
		draw_rect(cell, dark)
		if i < bar.lit:
			draw_rect(cell, charge)
			draw_rect(Rect2(cell.position, Vector2(cell.size.x, 5)), bar.color.lightened(0.55))
			draw_rect(Rect2(cell.position + Vector2(0, cell.size.y - 5), Vector2(cell.size.x, 5)), bar.color.darkened(0.33))
	# Obrysy: celé skupiny naplno, vnútorné hranice podľa sily švu.
	for g in ceili(float(bar.fine) / bar.group):
		var x0 := chamber.position.x + g * bar.group * width + 2.0
		var x1 := chamber.position.x + mini((g + 1) * bar.group, bar.fine) * width - 2.0
		draw_rect(Rect2(x0, chamber.position.y + 2.0, x1 - x0, chamber.size.y - 4.0), bar.color.darkened(0.45), false, 1.5)
	if bar.group > 1:
		var seam_color := bar.color.darkened(0.2)
		seam_color.a = bar.seam
		for i in range(1, bar.fine):
			if i % bar.group != 0:
				var x := chamber.position.x + i * width
				draw_line(Vector2(x, chamber.position.y + 3.0), Vector2(x, chamber.end.y - 3.0), seam_color, 2.0)
	if bar.numbers:
		_draw_numbers(bar, chamber, width)
	if bar.brackets > 0:
		_draw_brackets(bar, chamber, width)
	if bar.probe > 0:
		_draw_probe(bar, chamber)


## Skupiny pod článkom. Tie, čo nejdú, blikajú na žlto aj v samotnom článku.
func _draw_brackets(bar: Bar, chamber: Rect2, width: float) -> void:
	var pulse := 0.28 + 0.18 * sin(_time * 12.0)
	for g in ceili(float(bar.fine) / bar.brackets):
		var x0 := chamber.position.x + g * bar.brackets * width + 4.0
		var x1 := chamber.position.x + mini((g + 1) * bar.brackets, bar.fine) * width - 4.0
		var wrong := g in bar.bad
		var color := WARN if wrong else Color(0.92, 0.96, 1.0, 0.85)
		var y0 := chamber.end.y + 10.0
		var y1 := y0 + 9.0
		draw_polyline(PackedVector2Array([Vector2(x0, y0), Vector2(x0, y1), Vector2(x1, y1), Vector2(x1, y0)]), color, 3.0)
		if wrong:
			draw_rect(Rect2(x0 - 2.0, chamber.position.y, x1 - x0 + 4.0, chamber.size.y), Color(WARN, pulse))


## Kam by padli nové rezy. Zelené sedia na hranici dielikov, žlté nie.
func _draw_probe(bar: Bar, chamber: Rect2) -> void:
	for k in range(1, bar.probe):
		var x := chamber.position.x + chamber.size.x * k / bar.probe
		var on_edge := (k * bar.den) % bar.probe == 0
		var fits := bar.probe % bar.den == 0
		var color := RIGHT if fits else (Color(1, 1, 1, 0.35) if on_edge else WARN)
		draw_dashed_line(Vector2(x, chamber.position.y - 4.0), Vector2(x, chamber.end.y + 4.0), color, 2.0, 5.0)


func _draw_numbers(bar: Bar, chamber: Rect2, width: float) -> void:
	var font_size := int(clampf(width * 0.5, 12.0, 22.0))
	for i in bar.lit:
		var text := str(i + 1)
		var text_width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var x := chamber.position.x + (i + 0.5) * width - text_width / 2.0
		draw_string(FONT, Vector2(x, chamber.get_center().y + font_size * 0.36), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#0c1727"))


## Po porovnaní: zvislá čiara na konci nabitej časti každého článku, aby bolo vidno, ktorý siaha ďalej.
func _draw_guides() -> void:
	var top := _bar_rect(0).position.y - 4.0
	var bottom := _bar_rect(_bars.size() - 1).end.y + 4.0
	for bar_index in _bars.size():
		var bar := _bars[bar_index]
		var chamber := _chamber(_bar_rect(bar_index))
		var x := chamber.position.x + chamber.size.x * float(bar.num) / bar.den
		var color := bar.color
		color.a = _reveal
		draw_line(Vector2(x, top), Vector2(x, bottom), color, 3.0)


func _draw_options() -> void:
	var rects := _option_rects()
	for i in rects.size():
		var rect := rects[i]
		var tried := i in _tried
		var chosen := i == _selected and running()
		var alpha := 0.35 if tried else (0.55 if _step == Step.DONE else 1.0)
		draw_rect(rect, Color(0.05, 0.09, 0.15, 0.95 * alpha))
		var border: Color = COLORS["cyan"] if chosen else Color("#50758c")
		draw_rect(rect, Color(border, alpha), false, 3.0 if chosen else 2.0)
		draw_string(FONT, rect.position + Vector2(8, 18), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 15,
			Color(0.6, 0.85, 0.95, 0.7 * alpha))
		var label := _labels[i] if i < _labels.size() else ""
		var label_width := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		draw_string(FONT, Vector2(rect.get_center().x - label_width / 2.0, rect.get_center().y + 11.0), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.92, 0.96, 1.0, alpha))
		if tried:
			draw_line(rect.position + Vector2(10, 10), rect.end - Vector2(10, 10), Color(COLORS["red"], 0.7), 2.0)


func _options_y() -> float:
	return STRIP_HEIGHT + 6.0 + _bars.size() * (BAR_HEIGHT + BAR_GAP) + 4.0


func _option_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if not running() and _step != Step.DONE:
		return rects
	var count := _options.size()
	var total := count * OPTION.x + (count - 1) * OPTION_GAP
	var x := (size.x - total) / 2.0
	for i in count:
		rects.append(Rect2(Vector2(x + i * (OPTION.x + OPTION_GAP), _options_y()), OPTION))
	return rects


# ---------------------------------------------------------------- Pomocné

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _tween(target: Object, property: String, value: float, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(target, property, value, seconds).set_trans(Tween.TRANS_SINE)
	await tween.finished


static func _ints(values: Array) -> Array:
	return values.map(func(value: Variant) -> int: return int(value))


static func _housing_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#172a40")
	style.border_color = Color("#50758c")
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	return style
