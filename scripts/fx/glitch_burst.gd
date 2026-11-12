extends Node3D
## Rozpad robota bez krvi: rozletia sa svietiace kocky a binárne číslice.

const COLORS := [Color(1.0, 0.15, 0.6), Color(0.2, 0.9, 1.0), Color(1.0, 0.95, 1.0), Color(1.0, 0.2, 0.25)]
const LIFETIME := 1.1
const GRAVITY := 7.0

var count := 26
var power := 1.0

var _pieces: Array[Node3D] = []
var _velocities: Array[Vector3] = []
var _age := 0.0


func _ready() -> void:
	var materials: Array[StandardMaterial3D] = []
	for color: Color in COLORS:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		materials.append(mat)
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * 0.09
	for i in count:
		var piece: Node3D
		if i % 5 == 0:
			var digit := Label3D.new()
			digit.text = "1" if randf() < 0.5 else "0"
			digit.font_size = 48
			digit.pixel_size = 0.006
			digit.modulate = COLORS[1]
			digit.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			digit.shaded = false
			piece = digit
		else:
			var mesh := MeshInstance3D.new()
			mesh.mesh = cube
			mesh.material_override = materials[i % materials.size()]
			mesh.scale = Vector3.ONE * randf_range(0.6, 1.6)
			piece = mesh
		add_child(piece)
		_pieces.append(piece)
		_velocities.append(Vector3(randf_range(-1, 1), randf_range(0.4, 1.8), randf_range(-1, 1)) * 2.6 * power)


func _process(delta: float) -> void:
	_age += delta
	for i in _pieces.size():
		_velocities[i].y -= GRAVITY * delta
		_pieces[i].position += _velocities[i] * delta
		_pieces[i].rotation += Vector3(3, 4, 2) * delta
		_pieces[i].scale = _pieces[i].scale.move_toward(Vector3.ZERO, delta * 1.1)
	if _age >= LIFETIME:
		queue_free()
