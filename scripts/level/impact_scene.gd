class_name ImpactScene
extends Node3D
## Úvod sekcie 3 (Náraz): kamera zvonka ukáže loď Erizon vo vesmíre, priletí horiaci meteorit,
## zasiahne trup, výbuch otrasie obrazom a svetlá lode blikajú a zhasnú. Potom späť do hlavy R-7.
## Scéna stojí ďaleko pod levelom, aby kamera nevidela chodby lode zvnútra.

const SHIP: PackedScene = preload("res://assets/models/erizon/programme_erizon.glb")
const METEOR: PackedScene = preload("res://assets/models/space_kit_kenney/meteor.glb")
const EXPLOSION := preload("res://scripts/fx/explosion.gd")
const SPOT := Vector3(0, -4000, 0)
const SHIP_SCALE := 2.0
## Miesto zásahu na chrbte lode (v súradniciach scény, model zväčšený 2x).
const HIT := Vector3(0, 15, 110)
const FLIGHT := 2.6

var camera := Camera3D.new()
var _focus := Vector3.ZERO
var _shake := 0.0
var _lights: Array[BaseMaterial3D] = []
var _sun := DirectionalLight3D.new()


func _ready() -> void:
	position = SPOT
	var ship: Node3D = SHIP.instantiate()
	ship.scale = Vector3.ONE * SHIP_SCALE
	add_child(ship)
	# Svetlá lode (svietiace materiály): vlastné kópie, aby zhasnutie nezmenilo loď v iných leveloch.
	for mesh: MeshInstance3D in ship.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			var base := mesh.get_active_material(i) as BaseMaterial3D
			if base != null and base.emission_enabled:
				var lit := base.duplicate() as BaseMaterial3D
				mesh.set_surface_override_material(i, lit)
				_lights.append(lit)
	_sun.rotation_degrees = Vector3(-35, 50, 0)
	_sun.light_energy = 2.0
	add_child(_sun)  # zmizne so scénou; chodby levelu ďaleko hore záber nevidí
	camera.far = 6000.0
	camera.fov = 55.0
	camera.set_cull_mask_value(2, false)  # bez rúk R-7
	add_child(camera)


func _process(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * 1.5)
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 6.0
	camera.look_at(global_position + _focus + jitter)


## Celý záber; `fade` je čierny obdĺžnik cez obraz (stmavenie a biely záblesk), `say` vypíše hlášku.
func play(fade: ColorRect, say: Callable) -> void:
	camera.position = Vector3(260, 70, 330)
	_focus = Vector3(0, 10, 20)
	camera.current = true
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(fade, "color:a", 0.0, 0.8).from(1.0)
	tween.parallel().tween_property(camera, "position", Vector3(85, 50, 185), FLIGHT + 2.6)
	tween.parallel().tween_property(self, "_focus", HIT, FLIGHT + 1.0).set_delay(0.6)
	say.call("Erizon · kolonizačná loď na ceste k novej planéte")  # náraz ohlási level (_impact)
	await get_tree().create_timer(1.0, false).timeout
	await _meteor()
	_hit(fade)
	await get_tree().create_timer(2.2, false).timeout
	var out := create_tween()
	out.tween_property(fade, "color", Color(0, 0, 0, 1), 0.5)
	await out.finished


## Rozžeravený meteorit priletí zhora spredu, otáča sa a svieti na loď oranžovým svetlom.
func _meteor() -> void:
	var rock: Node3D = METEOR.instantiate()
	rock.scale = Vector3.ONE * 30.0
	var hot := StandardMaterial3D.new()
	hot.albedo_color = Color(0.35, 0.15, 0.08)
	hot.emission_enabled = true
	hot.emission = Color(1.0, 0.45, 0.1)
	hot.emission_energy_multiplier = 4.0
	for mesh: MeshInstance3D in rock.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = hot
	add_child(rock)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.5, 0.15)
	glow.light_energy = 6.0
	glow.omni_range = 4.0  # v jednotkách meteoritu (x30 = 120 m)
	rock.add_child(glow)
	rock.position = HIT + Vector3(-260, 220, 260)
	var flight := create_tween()
	flight.tween_property(rock, "position", HIT, FLIGHT).set_ease(Tween.EASE_IN)
	flight.parallel().tween_property(rock, "rotation", Vector3(4.0, 7.0, 2.0), FLIGHT)
	await flight.finished
	rock.queue_free()


## Zásah: veľký výbuch na trupe, biely záblesk a otras, potom menšie výbuchy a požiar;
## svetlá lode blikajú a zhasnú a loď stmavne (výpadok prúdu).
func _hit(fade: ColorRect) -> void:
	_boom("nuke", 14.0, HIT, "explosion_large_01")
	for i in 3:  # dohra: menšie výbuchy okolo miesta nárazu
		get_tree().create_timer(0.5 + i * 0.4, false).timeout.connect(
			_boom.bind("air", 6.0, HIT + Vector3(randf_range(-12, 12), 4, randf_range(-16, 16)), "explosion_small_01" if i == 1 else ""))
	var fire := OmniLight3D.new()  # požiar v diere
	fire.light_color = Color(1.0, 0.45, 0.12)
	fire.omni_range = 90.0
	fire.position = HIT + Vector3.UP * 6.0
	add_child(fire)
	var flicker := fire.create_tween().set_loops()
	flicker.tween_property(fire, "light_energy", 5.0, 0.12)
	flicker.tween_property(fire, "light_energy", 2.5, 0.18)
	_shake = 1.0
	fade.color = Color(1, 1, 1, 0.85)
	create_tween().tween_property(fade, "color:a", 0.0, 0.5)
	var blink := create_tween()
	for i in 6:
		blink.tween_callback(_set_lights.bind(i % 2 == 1)).set_delay(0.12 + i * 0.03)
	blink.tween_callback(_set_lights.bind(false)).set_delay(0.2)
	create_tween().tween_property(_sun, "light_energy", 0.5, 1.2).set_delay(0.4)


func _boom(kind: String, size: float, at: Vector3, sound: String) -> void:
	var boom := EXPLOSION.new()
	boom.kind = kind
	boom.size = size
	boom.sound = sound
	add_child(boom)
	boom.position = at


func _set_lights(on: bool) -> void:
	for mat in _lights:
		mat.emission_energy_multiplier = 1.0 if on else 0.0
