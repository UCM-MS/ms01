extends Node3D
## Výbuch z balíka ExplosionFXFree (BinbunVFX): "air" (ohnivá guľa) alebo "nuke" (veľký s prstencami),
## so zvukom z audio/sfx. Častice štartuje tento skript: animácia balíka (uložená v Godot 4.6)
## ich v Godot 4.5 nespustí, preto sa vypne a častice sa reštartujú ručne.

const SCENES := {
	"air": preload("res://assets/BinbunVFX_Vol2/ExplosionFX/effects/air/vfx_air_explosion_01.tscn"),
	"nuke": preload("res://assets/BinbunVFX_Vol2/ExplosionFX/effects/nuke/vfx_nuke_explosion_01.tscn"),
}
const LIFETIME := 3.0

var kind := "air"
## Zväčšenie efektu (1 = pôvodná veľkosť, ohnivá guľa asi 4 m).
var size := 1.0
## Zvuk z audio/sfx (bez prípony); prázdny = ticho.
var sound := ""


func _ready() -> void:
	var effect: Node3D = SCENES[kind].instantiate()
	effect.autoplay = false
	effect.scale = Vector3.ONE * size
	add_child(effect)
	if sound != "":
		Audio.sfx(sound, randf_range(0.9, 1.1))
	await get_tree().process_frame  # častice sa dajú reštartovať až v strome
	for particles: GPUParticles3D in effect.find_children("*", "GPUParticles3D", false, false):
		if particles.trail_enabled:  # gl_compatibility nekreslí stopy častíc: črepiny ako natiahnuté iskry
			particles.trail_enabled = false
			particles.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
			var shard := BoxMesh.new()
			shard.size = Vector3(0.05, 0.6, 0.05)
			var glow := StandardMaterial3D.new()
			glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			glow.albedo_color = Color(1.0, 0.55, 0.15)
			shard.material = glow
			particles.draw_pass_1 = shard
			particles.material_override = null
		particles.restart()
	if size < 0.3 and effect.has_node("Smoke"):  # robot zničený zblízka: sivé gule dymu by zakryli celý obraz
		effect.get_node("Smoke").visible = false
	var light := effect.get_node("VFXOmniLightBB") as OmniLight3D
	light.omni_range *= size
	create_tween().tween_property(light, "light_energy", 0.0, 0.8)
	get_tree().create_timer(LIFETIME, false).timeout.connect(queue_free)
