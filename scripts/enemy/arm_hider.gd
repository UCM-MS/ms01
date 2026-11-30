class_name ArmHider
extends SkeletonModifier3D
## Po animácii zmenší vybrané kosti takmer na nulu, takže zničená ruka zmizne
## aj so všetkými kosťami pod ňou (model je z tuhých dielov na kostiach).

var hidden: PackedInt32Array = []


func _process_modification() -> void:
	var skeleton := get_skeleton()
	for bone in hidden:
		skeleton.set_bone_pose_scale(bone, Vector3.ONE * 0.001)  # presná nula by rozbila normály
