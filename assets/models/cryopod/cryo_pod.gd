extends Node3D
## Kryokomora (cryopod.glb) so spiacim kolonistom (PSX Characters, No-Rig). Sklo smeruje k +Z.
## Kolonistu vyberie podľa polohy, aby vedľa seba nestáli dvaja rovnakí.

const COLONISTS := ["Character_30", "Character_06", "Character_29_Female", "Character_Female_05"]
const DIR := "res://assets/models/colonists/"


func _ready() -> void:
	# Celá komora je v priehľadnom priechode; predprechod hĺbky ju triedi správne.
	for mesh: MeshInstance3D in $Pivot/Pod.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i).duplicate() as StandardMaterial3D
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			mesh.set_surface_override_material(i, mat)
	var pick: String = COLONISTS[absi(roundi(position.x * 3.0 + position.z * 7.0)) % COLONISTS.size()]
	var body: Node3D = load(DIR + pick + ".fbx").instantiate()
	var skin := StandardMaterial3D.new()
	skin.albedo_texture = load(DIR + pick + ".png")
	skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = skin
	$Pivot/Pod/Sleeper.add_child(body)
