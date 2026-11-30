class_name ArmHider
extends SkeletonModifier3D
## Po animácii zmenší vybrané kosti takmer na nulu, takže zničená ruka zmizne
## aj so všetkými kosťami pod ňou (model je z tuhých dielov na kostiach).
## Pri útoku zdvihne rameno `aim_bone` dopredu k hráčovi (model nemá klip mierenia).

var hidden: PackedInt32Array = []
var aim_bone := -1
## 0 = ruka visí, 1 = mieri vodorovne dopredu.
var aim := 0.0


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if aim_bone >= 0 and aim > 0.0:
		var pose := skeleton.get_bone_global_pose(aim_bone)
		# Otočenie okolo osi X kostry: ruka smerujúca dole (-Y) sa zdvihne k +Z (k hráčovi).
		pose.basis = Basis(Vector3.RIGHT, -PI / 2 * aim) * pose.basis
		skeleton.set_bone_global_pose(aim_bone, pose)
	for bone in hidden:
		skeleton.set_bone_pose_scale(bone, Vector3.ONE * 0.001)  # presná nula by rozbila normály
