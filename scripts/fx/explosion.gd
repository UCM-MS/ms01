extends Node3D
## Výbuch strážcu: biele jadro, oranžová ohnivá guľa, tmavý dym a záblesk svetla.
## Vlastný efekt, lebo balík ExplosionFXFree (Godot 4.6) sa v renderi Compatibility nevykreslí.

const LIFETIME := 2.0

var size := 3.0


func _ready() -> void:
	_ball(Color(1.0, 0.95, 0.8), 0.35, 0.25, 0.0)   # jadro
	_ball(Color(1.0, 0.45, 0.1), 0.9, 0.7, 0.05)    # ohnivá guľa
	_ball(Color(0.15, 0.1, 0.1), 1.2, 1.2, 0.5)     # dym, až keď oheň bledne
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.omni_range = size * 4.0
	add_child(light)
	var tween := create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.9).from(8.0)
	get_tree().create_timer(LIFETIME, false).timeout.connect(queue_free)


## Guľa narastie na `grow` * size a za `fade` sekúnd zmizne.
func _ball(color: Color, grow: float, fade: float, delay: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	var mesh := SphereMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 6
	var ball := MeshInstance3D.new()
	ball.mesh = mesh
	ball.material_override = mat
	ball.scale = Vector3.ONE * 0.1
	ball.position.y = size * 0.5
	add_child(ball)
	var tween := create_tween().set_parallel()
	tween.tween_property(ball, "scale", Vector3.ONE * size * grow, fade + 0.2).set_delay(delay).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, fade).set_delay(delay + 0.15)
	tween.tween_property(ball, "position:y", size * 0.9, fade + 0.2).set_delay(delay)
