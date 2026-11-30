extends Node3D
## A self-contained, fully procedural energy beam.
##
## Four nested tubes (body, white-hot core, halo, aura) share one radius
## envelope: tight at the muzzle, full width by the middle and slightly wider
## at the tip. They are generated at runtime and bent in the vertex shader:
## straight, wave, arc, helix, coil or whip. The muzzle emitter can be a star,
## ring, vortex, cross, burst or halo, and the tip can detonate with a
## shockwave, a flash and debris.
##
## Quick start
## [codeblock]
## var beam = preload("res://.../01_cyan_lance.tscn").instantiate()
## add_child(beam)
## beam.fire_at(target.global_position)   # aims, fires, detonates on arrival
## [/codeblock]

signal fired
signal stopped
signal impacted

@export_group("Beam")
## Outer glow colour. The core stays near-white.
@export var beam_color: Color = Color(0.22, 0.80, 1.0)
## Colour of the white-hot centre and the flares.
@export var core_color: Color = Color(1.0, 1.0, 1.0)
## Clean, Bands, Electric, Hex, Cells, Crystal, Prism, Plasma, Spiral or Beads.
@export_enum("Clean", "Bands", "Electric", "Hex", "Cells", "Crystal", "Prism", "Plasma", "Spiral", "Beads")
var style: int = 0
## Visible beam radius in metres (the glow is wider than this).
@export_range(0.02, 1.0, 0.01) var radius: float = 0.16
## Beam length in metres. It always points down the node's local -Z axis.
@export_range(0.5, 40.0, 0.1) var length: float = 6.0:
	set(value):
		length = maxf(value, 0.5)
		if _built:
			_rebuild()
## HDR emission multiplier. 3-6 reads well with glow enabled.
@export_range(0.2, 20.0, 0.1) var intensity: float = 1.4
## Pattern frequency along the beam.
@export_range(0.1, 6.0, 0.05) var pattern_scale: float = 1.6
## Scroll speed of the pattern. Negative values flow the other way.
@export_range(-12.0, 12.0, 0.1) var flow_speed: float = 2.0

@export_group("Shape")
## Straight, Wave, Arc, Helix, Coil or Whip.
@export_enum("Straight", "Wave", "Arc", "Helix", "Coil", "Whip") var motion_style: int = 0
## Thickness of the glow at the muzzle, relative to the body. The sheath starts
## tight around the core, then opens up towards the middle and the tip.
@export_range(0.1, 1.0, 0.01) var start_narrow: float = 0.30
## Extra thickness at the tip on top of the natural grow (0.14 = +14 %).
@export_range(0.0, 0.6, 0.01) var tip_flare: float = 0.14
## How far the body leaves its axis, in metres.
@export_range(0.0, 2.0, 0.01) var wave_amplitude: float = 0.0
## Number of bends / turns along the beam.
@export_range(0.2, 6.0, 0.05) var wave_frequency: float = 1.6
## How fast the bend travels. Negative values reverse it.
@export_range(-6.0, 6.0, 0.05) var wave_speed: float = 1.2
## Turns along the beam for Coil (and Helix density multiplier).
@export_range(0.0, 4.0, 0.05) var twist: float = 1.0

@export_group("Pulse")
## Radial pulses travelling down the beam (0 = smooth tube).
@export_range(0.0, 1.5, 0.01) var pulse_amplitude: float = 0.0
## Number of pulses visible along the beam at once.
@export_range(0.2, 8.0, 0.05) var pulse_frequency: float = 2.0
## Pulse travel speed. Negative values run them the other way.
@export_range(-8.0, 8.0, 0.05) var pulse_speed: float = 1.4
## Breathing of the muzzle and tip (0 = steady, 0.3 = obvious).
@export_range(0.0, 0.8, 0.01) var end_pulse: float = 0.2

@export_group("Emitter")
## Star, Ring, Vortex, Cross, Burst, Halo or None.
@export_enum("Star", "Ring", "Vortex", "Cross", "Burst", "Halo", "None") var emitter_style: int = 0
## Emitter rotation speed in degrees per second.
@export_range(-180.0, 180.0, 1.0) var emitter_spin: float = 18.0

@export_group("Impact")
## Detonate at the tip when fire_at() reaches its target.
@export var impact_on_hit: bool = true
## Travel speed used to time the hit (m/s). Higher = sooner.
@export_range(2.0, 120.0, 1.0) var impact_speed: float = 26.0
## Overall size of the shockwave and burst.
@export_range(0.2, 4.0, 0.05) var impact_size: float = 1.0
## Stop the beam when the impact fires.
@export var stop_on_impact: bool = false

@export_group("Motion")
## Fade-in time when fire() is called.
@export_range(0.02, 3.0, 0.01) var fade_in: float = 0.32
## Random brightness flicker (0 = perfectly steady).
@export_range(0.0, 0.5, 0.01) var flicker: float = 0.05
## Animate the pattern. Turn off for a frozen beam in still renders.
@export var animate: bool = true

@export_group("Extras")
## Bright emitter at the origin.
@export var muzzle_flash: bool = true
## Small flare at the tip.
@export var tip_flash: bool = true
## Small energy packets that travel down the beam.
@export_range(0, 12, 1) var spark_count: int = 4
## Two OmniLights (muzzle + tip) plus the impact light. Useful in lit scenes.
@export var lights: bool = false

@export_group("Playback")
## Start firing on ready. Turn off for gameplay-driven effects.
@export var autoplay: bool = true

const TUBE_SEGMENTS := 24

var _root: Node3D
var _mat: ShaderMaterial
var _halo_mat: ShaderMaterial
var _core_mat: ShaderMaterial
var _aura_mat: ShaderMaterial
var _flare_mat: ShaderMaterial
var _tip_flare_mat: ShaderMaterial
var _impact_mat: ShaderMaterial
var _shock_mat: ShaderMaterial
var _contact_mat: ShaderMaterial
var _flash_mat: StandardMaterial3D
var _sparks: Array[MeshInstance3D] = []
var _muzzle_flare: MeshInstance3D
var _tip_flare: MeshInstance3D
var _shock: MeshInstance3D
var _contact_ring: MeshInstance3D
var _impact_flare: MeshInstance3D
var _impact_sparks: Array[MeshInstance3D] = []
var _impact_dirs: Array[Vector3] = []
var _muzzle_light: OmniLight3D
var _tip_light: OmniLight3D
var _impact_light: OmniLight3D
var _built := false
var _active := false
var _energy := 0.0
var _time := 0.0
var _motion_phase := 0.0
var _impact_t := -1.0
var _pending_impact := -1.0
var _impact_local := Vector3(0.0, 0.0, -6.0)
var _impact_follow := true
var _head_boost := 0.0
var _tip_boost := 0.0
var _head_swell := 1.0
var _tip_swell := 1.0


func _ready() -> void:
	_motion_phase = float(get_instance_id() % 97) * 0.31
	if not _built:
		_build()
	if autoplay:
		_active = true
		_energy = 1.0


func _process(delta: float) -> void:
	if not _built:
		return
	if animate:
		_time += delta
	_energy = move_toward(_energy, 1.0 if _active else 0.0, delta / maxf(fade_in, 0.01))
	if not animate:
		_energy = 1.0 if _active else 0.0

	var pulse := 1.0 + flicker * (sin(_time * 37.0 + length) * 0.5 + sin(_time * 23.0 + radius * 11.0) * 0.5)
	_head_boost = move_toward(_head_boost, 0.0, delta * 2.2)
	_tip_boost = move_toward(_tip_boost, 0.0, delta * 1.6)
	_head_swell = 1.32 + (0.10 + end_pulse * 0.45) * sin(_time * 3.4 + _motion_phase) + _head_boost
	_tip_swell = 1.55 + (0.16 + end_pulse * 0.55) * sin(_time * 4.2 + 1.3) + _tip_boost
	_mat.set_shader_parameter("anim_time", _time)
	_mat.set_shader_parameter("beam_color", beam_color)
	_mat.set_shader_parameter("core_color", core_color)
	_mat.set_shader_parameter("intensity", intensity * _energy * pulse)
	_mat.set_shader_parameter("core_energy", intensity * 0.25 * _energy)
	_apply_style(_mat)

	_core_mat.set_shader_parameter("anim_time", _time)
	_core_mat.set_shader_parameter("beam_color", core_color.lerp(beam_color, 0.25))
	_core_mat.set_shader_parameter("core_color", core_color)
	_core_mat.set_shader_parameter("intensity", intensity * 1.15 * _energy * pulse)
	_apply_style(_core_mat)

	_halo_mat.set_shader_parameter("anim_time", _time)
	_halo_mat.set_shader_parameter("beam_color", beam_color)
	_halo_mat.set_shader_parameter("core_color", core_color)
	_halo_mat.set_shader_parameter("intensity", intensity * 0.30 * _energy * pulse)
	_apply_style(_halo_mat)

	_aura_mat.set_shader_parameter("anim_time", _time)
	_aura_mat.set_shader_parameter("beam_color", beam_color)
	_aura_mat.set_shader_parameter("intensity", intensity * 0.07 * _energy * pulse)
	_apply_style(_aura_mat)

	for m in [_flare_mat, _tip_flare_mat]:
		m.set_shader_parameter("flare_color", beam_color)
		m.set_shader_parameter("core_color", core_color)
		m.set_shader_parameter("roll", _time * deg_to_rad(emitter_spin) + _motion_phase)
	_flare_mat.set_shader_parameter("intensity", 1.8 * _energy * pulse)
	_flare_mat.set_shader_parameter("core_energy", 2.8 * _energy)
	_tip_flare_mat.set_shader_parameter("intensity", 0.7 * _energy * pulse)
	_tip_flare_mat.set_shader_parameter("core_energy", 1.1 * _energy)

	_flash_mat.albedo_color = beam_color.lerp(core_color, 0.45) * (0.95 * _energy)
	var tip := _tip_local()
	var pop := 1.0 + (1.0 - minf(_energy, 1.0)) * 1.2
	if _muzzle_flare:
		_muzzle_flare.visible = muzzle_flash and emitter_style != 6 and _energy > 0.01
		_muzzle_flare.scale = Vector3.ONE * (pop + 0.05 * sin(_time * 26.0)) * clampf(_head_swell, 0.6, 2.6)
	if _tip_flare:
		_tip_flare.position = tip
		_tip_flare.visible = tip_flash and _energy > 0.01
		_tip_flare.scale = Vector3.ONE * (1.0 + 0.10 * sin(_time * 31.0 + 1.7)) * clampf(_tip_swell, 0.6, 3.4)
	if _contact_ring:
		# Continuous contact: a small shock ring keeps blooming where the beam hits.
		var cp := fmod(_time, 0.8) / 0.8
		_contact_ring.position = tip + Vector3(0.0, 0.0, 0.03)
		_contact_ring.scale = Vector3.ONE * (0.55 + 0.85 * cp)
		_contact_ring.visible = tip_flash and _energy > 0.04
		_contact_mat.set_shader_parameter("progress", cp)
		_contact_mat.set_shader_parameter("intensity", (1.0 - cp) * (1.0 - cp) * 1.15 * _energy)
		_contact_mat.set_shader_parameter("ring_color", beam_color)
		_contact_mat.set_shader_parameter("core_color", core_color)
		_contact_mat.set_shader_parameter("seed", float(get_instance_id() % 37) * 0.19)
	if _muzzle_light:
		_muzzle_light.light_energy = 2.2 * _energy
	if _tip_light:
		_tip_light.position = tip
		_tip_light.light_energy = 1.7 * _energy

	_root.visible = _energy > 0.005
	for i in _sparks.size():
		var s := _sparks[i]
		var speed: float = 1.15 + 0.22 * float(i % 5)
		var z := fmod(_time * speed + float(i) * 0.37, 1.0)
		var body := _motion_offset(z)
		var ang := _time * (0.5 + 0.08 * float(i)) + float(i) * 2.1
		var orbit := radius * 1.25 * _profile(z, 1.0)
		s.position = Vector3(body.x + cos(ang) * orbit, body.y + sin(ang) * orbit, -z * length)
		var size := (0.5 + 0.5 * sin(_time * 9.0 + float(i) * 1.9)) * 0.55 + 0.45
		s.scale = Vector3.ONE * size
		s.visible = _energy > 0.05

	if _pending_impact > 0.0:
		_pending_impact -= delta
		if _pending_impact <= 0.0:
			_pending_impact = -1.0
			impact()
	if _impact_t >= 0.0:
		_update_impact(delta)


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Fires the beam, resetting the fade, the pattern phase and any impact.
func fire() -> void:
	_active = true
	_head_boost = 1.1
	_energy = 0.0
	_time = 0.0
	_pending_impact = -1.0
	_clear_impact()
	if not _built:
		_build()
	_root.visible = true
	fired.emit()


## Turns the beam on instantly, without the fade-in. Useful for loops and
## demo reels where the first rendered frame must already be at full power.
func snap_on() -> void:
	_active = true
	_head_boost = 0.0
	_energy = 1.0
	_time = 0.0
	_pending_impact = -1.0
	_clear_impact()
	if not _built:
		_build()
	_root.visible = true
	fired.emit()


## Stops the beam with a short fade-out.
func stop() -> void:
	_active = false
	stopped.emit()


## Points the beam at a world position without firing it.
func aim_at(target: Vector3) -> void:
	var dir := target - global_position
	if dir.length() < 0.05:
		return
	var up := Vector3.UP if absf(dir.normalized().dot(Vector3.UP)) < 0.98 else Vector3.BACK
	look_at(global_position + dir, up)


## Aims at a world position, resizes the beam to reach it and fires.
## With impact_on_hit enabled, the tip detonates after length / impact_speed.
func fire_at(target: Vector3) -> void:
	var dir := target - global_position
	if dir.length() < 0.05:
		return
	aim_at(target)
	length = dir.length()
	fire()
	if impact_on_hit:
		_pending_impact = length / maxf(impact_speed, 1.0)


## True while the beam is firing or fading out.
func is_firing() -> bool:
	return _active or _energy > 0.02


## Detonates at the tip of the beam right now.
func impact() -> void:
	if not _built:
		_build()
	_start_impact(_tip_local())
	_impact_follow = true


## Detonates at a world position (converted to the beam's local space).
func impact_at(world_pos: Vector3) -> void:
	if not _built:
		_build()
	_start_impact(to_local(world_pos))
	_impact_follow = false


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------

func _build() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = _shader("energy_beam.gdshader")
	_mat.set_shader_parameter("beam_length", length)
	_mat.set_shader_parameter("thickness_power", 1.85)
	_mat.set_shader_parameter("motion_phase", _motion_phase)

	_core_mat = _mat.duplicate() as ShaderMaterial
	_core_mat.set_shader_parameter("thickness_power", 0.75)
	_core_mat.set_shader_parameter("core_energy", 1.4)
	_core_mat.set_shader_parameter("intensity", 1.1)

	_halo_mat = _mat.duplicate() as ShaderMaterial
	_halo_mat.set_shader_parameter("thickness_power", 0.5)
	_halo_mat.set_shader_parameter("core_energy", 0.0)

	_aura_mat = _mat.duplicate() as ShaderMaterial
	_aura_mat.set_shader_parameter("thickness_power", 0.28)
	_aura_mat.set_shader_parameter("core_energy", 0.0)

	_flare_mat = ShaderMaterial.new()
	_flare_mat.shader = _shader("beam_flare.gdshader")
	_flare_mat.set_shader_parameter("style", emitter_style)
	_flare_mat.set_shader_parameter("spikes", 6.0)
	_tip_flare_mat = _flare_mat.duplicate() as ShaderMaterial
	_tip_flare_mat.set_shader_parameter("style", 0)

	_impact_mat = _flare_mat.duplicate() as ShaderMaterial
	_impact_mat.set_shader_parameter("style", 0)
	_shock_mat = ShaderMaterial.new()
	_shock_mat.shader = _shader("impact_shock.gdshader")
	_contact_mat = ShaderMaterial.new()
	_contact_mat.shader = _shader("impact_shock.gdshader")

	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.albedo_color = beam_color.lerp(core_color, 0.45) * 1.35
	_flash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_root = Node3D.new()
	_root.name = "Beam"
	add_child(_root)

	# The four layers share one radius envelope: narrow at the muzzle, full
	# width by the middle, a little wider at the tip. The outer layers use a
	# stronger exponent so they hug the core at the start instead of blooming.
	_add_tube(_mat, radius * 0.62, 32, TUBE_SEGMENTS)
	_add_tube(_core_mat, radius * 0.34, 30, 20, 0.65)
	_add_tube(_halo_mat, radius * 1.55, 26, TUBE_SEGMENTS, 1.60, 0.0)
	_add_tube(_aura_mat, radius * 1.70, 22, 20, 1.45, 0.0)

	if muzzle_flash:
		_muzzle_flare = _flare(radius * 3.0, 0.0, _flare_mat)
	if tip_flash:
		_tip_flare = _flare(radius * 2.4, -length, _tip_flare_mat)

	_contact_ring = MeshInstance3D.new()
	var contact_quad := QuadMesh.new()
	contact_quad.size = Vector2(radius * 4.2, radius * 4.2)
	_contact_ring.mesh = contact_quad
	_contact_ring.material_override = _contact_mat
	_contact_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_contact_ring.visible = false
	_root.add_child(_contact_ring)

	_shock = MeshInstance3D.new()
	_shock.mesh = QuadMesh.new()
	_shock.material_override = _shock_mat
	_shock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shock.visible = false
	_root.add_child(_shock)

	_impact_flare = _flare(radius * 4.5, -length, _impact_mat)
	_impact_flare.visible = false

	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = radius * 0.16
	spark_mesh.height = radius * 0.32
	spark_mesh.radial_segments = 8
	spark_mesh.rings = 4
	for i in spark_count:
		var s := MeshInstance3D.new()
		s.mesh = spark_mesh
		s.material_override = _flash_mat
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(s)
		_sparks.append(s)

	var debris_mesh := SphereMesh.new()
	debris_mesh.radius = radius * 0.10
	debris_mesh.height = radius * 0.20
	debris_mesh.radial_segments = 6
	debris_mesh.rings = 3
	var golden := PI * (3.0 - sqrt(5.0))
	for i in 10:
		var d := MeshInstance3D.new()
		d.mesh = debris_mesh
		d.material_override = _flash_mat
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.visible = false
		_root.add_child(d)
		_impact_sparks.append(d)
		var z := 1.0 - 2.0 * (float(i) + 0.5) / 10.0
		var rr := sqrt(maxf(0.0, 1.0 - z * z))
		var a := float(i) * golden
		_impact_dirs.append(Vector3(cos(a) * rr, z, sin(a) * rr))

	if lights:
		_muzzle_light = _light(beam_color, radius * 18.0)
		_tip_light = _light(beam_color, radius * 14.0)
		_impact_light = _light(beam_color, radius * 26.0)
		_impact_light.light_energy = 0.0

	_built = true


## Radius envelope shared by every tube. 0 = muzzle, 1 = tip. `power` makes a
## layer hug the core harder at the start; `tip_gain` scales the tip flare (the
## soft halo and aura keep their own width at the tip instead of ballooning).
func _profile(t: float, power: float = 1.0, tip_gain: float = 1.0) -> float:
	var grow := smoothstep(0.0, 0.62, t)
	var width := lerpf(start_narrow, 1.0, grow)
	width *= 1.0 + tip_flare * tip_gain * smoothstep(0.62, 1.0, t)
	return pow(width, power)


## Shaders sit next to this script, so an effect folder can be copied as a
## whole into any project without rewriting resource paths.
func _shader(file: String) -> Shader:
	var script_path: String = (get_script() as Script).resource_path
	var base: String = script_path.get_base_dir()
	var path: String = base.path_join("shaders").path_join(file)
	var sh: Shader = load(path)
	if sh == null:
		push_error("ENERGY BEAMS FX: cannot load shader %s" % path)
	return sh


func _add_tube(mat: ShaderMaterial, base_radius: float, rings: int, segments: int, profile_power: float = 1.0, tip_gain: float = 1.0) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in rings + 1:
		var t := float(i) / float(rings)
		var z := -t * length
		var r := base_radius * _profile(t, profile_power, tip_gain)
		for j in segments + 1:
			var a := TAU * float(j) / float(segments)
			verts.append(Vector3(cos(a) * r, sin(a) * r, z))
			normals.append(Vector3(cos(a), sin(a), 0.0))
			uvs.append(Vector2(float(j) / float(segments), t))
	for i in rings:
		for j in segments:
			var a := i * (segments + 1) + j
			var b := a + 1
			var c := a + segments + 1
			var d := c + 1
			indices.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	if OS.has_environment("VFX_TUBE_DEBUG"):
		var dm := StandardMaterial3D.new()
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.albedo_color = Color(1.0, 0.0, 0.0)
		mi.material_override = dm
		print("TUBE ", mesh.get_surface_count(), " aabb=", mesh.get_aabb())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mi)


func _apply_style(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("style", style)
	mat.set_shader_parameter("pattern_scale", pattern_scale)
	mat.set_shader_parameter("flow_speed", flow_speed)
	mat.set_shader_parameter("seed", float(get_instance_id() % 997) * 0.01)
	mat.set_shader_parameter("motion_style", motion_style)
	mat.set_shader_parameter("wave_amp", wave_amplitude)
	mat.set_shader_parameter("wave_freq", wave_frequency)
	mat.set_shader_parameter("wave_speed", wave_speed)
	mat.set_shader_parameter("twist", twist)
	mat.set_shader_parameter("motion_phase", _motion_phase)
	mat.set_shader_parameter("pulse_amp", pulse_amplitude)
	mat.set_shader_parameter("pulse_freq", pulse_frequency)
	mat.set_shader_parameter("pulse_speed", pulse_speed)
	mat.set_shader_parameter("head_swell", _head_swell)
	mat.set_shader_parameter("tip_swell", _tip_swell)


func _motion_offset(t: float) -> Vector2:
	if wave_amplitude <= 0.0001:
		return Vector2.ZERO
	var wave := t * wave_frequency * TAU - _time * wave_speed + _motion_phase
	match motion_style:
		1:
			return Vector2(sin(wave), cos(wave * 1.27 + 0.6) * 0.55) * wave_amplitude * sin(t * PI)
		2:
			return Vector2(sin(t * PI) * 0.18, t * t) * wave_amplitude
		3:
			return Vector2(cos(wave), sin(wave)) * wave_amplitude * t
		5:
			return Vector2(sin(wave), sin(wave * 0.7 + 1.2) * 0.6) * wave_amplitude * t
	return Vector2.ZERO


func _tip_local() -> Vector3:
	var off := _motion_offset(1.0)
	return Vector3(off.x, off.y, -length)


func _flare(size: float, z: float, mat: ShaderMaterial) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var flare := MeshInstance3D.new()
	flare.mesh = quad
	flare.material_override = mat
	flare.position = Vector3(0.0, 0.0, z)
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(flare)
	return flare


func _light(color: Color, range_m: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.omni_range = range_m
	l.omni_attenuation = 1.4
	l.light_energy = 0.0
	_root.add_child(l)
	return l


func _start_impact(at: Vector3) -> void:
	_impact_local = at
	_impact_t = 0.0
	_tip_boost = 2.1
	_shock.position = at
	_shock.visible = true
	_impact_flare.position = at
	_impact_flare.visible = true
	_impact_mat.set_shader_parameter("intensity", 3.4)
	_impact_mat.set_shader_parameter("core_energy", 4.0)
	for i in _impact_sparks.size():
		_impact_sparks[i].position = at
		_impact_sparks[i].visible = true
	if _impact_light:
		_impact_light.position = at
	impacted.emit()
	if stop_on_impact:
		stop()


func _update_impact(delta: float) -> void:
	_impact_t += delta
	var k := clampf(_impact_t / 0.65, 0.0, 1.0)
	var ease := 1.0 - pow(1.0 - k, 3.0)
	var at := _tip_local() if _impact_follow else _impact_local
	if _shock:
		_shock.position = at
		_shock.visible = k < 1.0
		_shock.scale = Vector3.ONE * (0.30 + 1.9 * ease) * impact_size
		_shock_mat.set_shader_parameter("progress", k)
		_shock_mat.set_shader_parameter("intensity", (1.0 - k) * 1.5)
		_shock_mat.set_shader_parameter("ring_color", beam_color)
		_shock_mat.set_shader_parameter("core_color", core_color)
		_shock_mat.set_shader_parameter("seed", float(get_instance_id() % 41) * 0.17)
	if _impact_flare:
		_impact_flare.position = at
		_impact_flare.visible = k < 0.9
		_impact_flare.scale = Vector3.ONE * (1.0 + 1.8 * ease) * impact_size
		_impact_mat.set_shader_parameter("flare_color", beam_color)
		_impact_mat.set_shader_parameter("core_color", core_color)
		_impact_mat.set_shader_parameter("intensity", pow(1.0 - k, 2.0) * 3.4)
		_impact_mat.set_shader_parameter("roll", k * 2.4)
	for i in _impact_sparks.size():
		var d := _impact_dirs[i]
		var s := _impact_sparks[i]
		s.position = at + d * (k * 2.2 * impact_size) + Vector3(0.0, -0.45 * k * k, 0.0)
		s.scale = Vector3.ONE * maxf(0.03, 1.0 - k)
		s.visible = k < 1.0
	if _impact_light:
		_impact_light.position = at
		_impact_light.light_energy = (1.0 - k) * 6.0
	if k >= 1.0:
		_impact_t = -1.0
		_clear_impact()


func _clear_impact() -> void:
	_impact_t = -1.0
	if _shock:
		_shock.visible = false
	if _contact_ring:
		_contact_ring.visible = false
	if _impact_flare:
		_impact_flare.visible = false
	for s in _impact_sparks:
		s.visible = false
	if _impact_light:
		_impact_light.light_energy = 0.0


func _rebuild() -> void:
	if _root:
		_root.free()
	_root = null
	_mat = null
	_halo_mat = null
	_core_mat = null
	_aura_mat = null
	_flare_mat = null
	_tip_flare_mat = null
	_impact_mat = null
	_shock_mat = null
	_contact_mat = null
	_contact_ring = null
	_sparks.clear()
	_muzzle_flare = null
	_tip_flare = null
	_shock = null
	_impact_flare = null
	_impact_sparks.clear()
	_impact_dirs.clear()
	_muzzle_light = null
	_tip_light = null
	_impact_light = null
	_built = false
	_build()
