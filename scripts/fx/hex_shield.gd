class_name HexShield
extends Node3D
## Holografický štít cez dieru v trupe: plocha `size` (šírka x výška) z malých azúrových
## šesťuholníkov. close() ich rozsvieti od stredu k okrajom, potom štít jemne pulzuje.
## Plocha leží v rovine XY uzla (normála +Z).

const HEX := 1.3
const COLOR := Color(0.25, 0.85, 1.0)

var size := Vector2(8, 4)
var _cells: Array[MeshInstance3D] = []
var _glow := StandardMaterial3D.new()


func _ready() -> void:
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glow.albedo_color = Color(COLOR, 0.35)
	var hex := CylinderMesh.new()  # šesťhranný hranol = šesťuholník
	hex.radial_segments = 6
	hex.top_radius = HEX * 0.4  # medzery medzi bunkami, aby bolo vidieť šesťuholníky
	hex.bottom_radius = HEX * 0.4
	hex.height = 0.04
	var step := Vector2(HEX * 0.8, HEX * 0.7)
	var columns := int(size.x / step.x) + 1
	var rows := int(size.y / step.y) + 1
	for row in rows:
		for column in columns:
			var cell := MeshInstance3D.new()
			cell.mesh = hex
			cell.material_override = _glow
			cell.rotation_degrees.x = 90.0  # os hranola do +Z, šesťuholník leží v rovine štítu
			cell.position = Vector3(-size.x / 2.0 + column * step.x + (step.x / 2.0 if row % 2 else 0.0), -size.y / 2.0 + row * step.y, 0)
			cell.scale = Vector3.ONE * 0.001
			cell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(cell)
			_cells.append(cell)


## Šesťuholníky sa rozsvietia od stredu k okrajom za `seconds`, s iskrou na čele vlny.
func close(seconds: float) -> void:
	var reach := Vector2(size.x / 2.0, size.y / 2.0).length()
	for cell in _cells:
		var delay := seconds * Vector2(cell.position.x, cell.position.y).length() / reach
		var tween := cell.create_tween()
		tween.tween_interval(delay)
		tween.tween_property(cell, "scale", Vector3.ONE * 1.25, 0.12)
		tween.tween_property(cell, "scale", Vector3.ONE, 0.15)
	await get_tree().create_timer(seconds + 0.3, false).timeout
	var pulse := create_tween().set_loops()
	pulse.tween_property(_glow, "albedo_color:a", 0.2, 0.8).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(_glow, "albedo_color:a", 0.4, 0.8).set_trans(Tween.TRANS_SINE)
