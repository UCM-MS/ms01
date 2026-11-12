class_name FractionStrip
extends Control
## Nakreslí rad zlomkov a znakov vedľa seba, zlomky pod sebou ako v škole.
## Položka je buď text ("=", "→"), alebo slovník {"num": "6 : 3", "den": "9 : 3", "color": Color}.

const FONT: Font = preload("res://assets/ui/font_bold.tres")

@export var font_size := 34
@export var color := Color(0.92, 0.96, 1.0)

var items: Array = []:
	set(value):
		items = value
		update_minimum_size()
		queue_redraw()


func _get_minimum_size() -> Vector2:
	var width := 0.0
	for item: Variant in items:
		width += _item_width(item) + _gap()
	return Vector2(maxf(width - _gap(), 0.0), font_size * 2.6)


func _draw() -> void:
	var x := (size.x - _get_minimum_size().x) / 2.0
	var middle := size.y / 2.0
	for item: Variant in items:
		var width := _item_width(item)
		if item is Dictionary:
			var item_color: Color = item.get("color", color)
			_centered(str(item["num"]), x, width, middle - 6.0, item_color)
			draw_rect(Rect2(x, middle - 2.0, width, 4.0), item_color)
			_centered(str(item["den"]), x, width, middle + 6.0 + FONT.get_ascent(font_size), item_color)
		else:
			_centered(str(item), x, width, middle + FONT.get_ascent(font_size) * 0.38, color)
		x += width + _gap()


func _centered(text: String, x: float, width: float, baseline: float, text_color: Color) -> void:
	var text_width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(FONT, Vector2(x + (width - text_width) / 2.0, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)


func _item_width(item: Variant) -> float:
	if item is Dictionary:
		var a := FONT.get_string_size(str(item["num"]), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var b := FONT.get_string_size(str(item["den"]), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		return maxf(a, b) + 12.0
	return FONT.get_string_size(str(item), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _gap() -> float:
	return font_size * 0.45


static func fraction(num: Variant, den: Variant, item_color := Color(0.92, 0.96, 1.0)) -> Dictionary:
	return {"num": _text(num), "den": _text(den), "color": item_color}


## JSON vracia čísla ako float (2.0), na obrazovke chceme 2.
static func _text(value: Variant) -> String:
	if value is float and is_equal_approx(value, roundf(value)):
		return str(int(value))
	return str(value)
