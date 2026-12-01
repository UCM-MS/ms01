extends Node3D
## Štvornohý mech (SK_ISO_Mech): skryje LOD1 siete a dá dielom textúru, ktorú FBX nenesie.

const SKIN := preload("res://assets/models/iso_mech/iso_mech_material.tres")


func _notification(what: int) -> void:
	if what != NOTIFICATION_SCENE_INSTANTIATED:
		return
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.visible = not mesh.name.ends_with("LOD1")
		mesh.material_override = SKIN
