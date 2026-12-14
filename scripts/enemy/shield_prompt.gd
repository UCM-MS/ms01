class_name ShieldPrompt
extends Enemy

var camera: Camera3D
var impact_point: Vector3
var deadline := 0.0
var attack_name := ""


func _ready() -> void:
	pass


func _process(delta: float) -> void:
	if not Settings.student:
		deadline = maxf(deadline - delta, 0.0)


func body_position() -> Vector3:
	return impact_point


func head_position() -> Vector3:
	return camera.to_global(Vector3(0, 0.8, -3.0))


func label() -> String:
	var title := "ŠTÍT · " + attack_name
	return title if Settings.student else "%s · %d s" % [title, ceili(deadline)]
