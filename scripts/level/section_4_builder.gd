extends KitBuilder
## Navigačné tabule a svetlá nákladných palúb.

const SIGN_FONT := preload("res://assets/ui/font_bold.tres")


func build(data: Dictionary) -> void:
	super.build(data)
	for sign: Dictionary in data.get("signs", []):
		_add_sign(sign)
	for fixture: Array in data.get("fixtures", []):
		_add_fixture(fixture)


func _add_sign(spec: Dictionary) -> void:
	var panel := Node3D.new()
	panel.position = to_world(spec["at"], float(spec.get("y", 3.65)))
	panel.rotation_degrees.y = float(spec.get("rot", 0.0))
	add_child(panel)

	var title := Label3D.new()
	title.text = spec["text"]
	title.font = SIGN_FONT
	title.font_size = 82
	title.pixel_size = 0.008
	title.outline_size = 0
	title.modulate = Color(spec["color"])
	title.position.z = 0.035
	title.shaded = false
	panel.add_child(title)

	var width := title.font.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.font_size).x * title.pixel_size + 0.62
	_box(panel, Vector3(width, 0.91, 0.05), Vector3.ZERO, Color("#101924"))
	_box(panel, Vector3(width, 0.065, 0.052), Vector3(0, -0.42, 0.002), title.modulate)


## Krátke svietidlo zviditeľní odbočku a jemne nasvieti rekvizity.
func _add_fixture(spec: Array) -> void:
	var at := to_world([spec[0], spec[1]], spec[2])
	var color := Color(spec[3])
	_box(self, Vector3(0.13, 0.12, 0.94), at, color)
	var light := OmniLight3D.new()
	light.position = at + Vector3.DOWN * 0.28
	light.light_color = color
	light.light_energy = 1.35
	light.omni_range = 5.2
	add_child(light)


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var panel := MeshInstance3D.new()
	var geometry := BoxMesh.new()
	geometry.size = size
	panel.mesh = geometry
	panel.position = at
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	panel.material_override = material
	parent.add_child(panel)
