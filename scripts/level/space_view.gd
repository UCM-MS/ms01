extends SubViewportContainer
## Kompozícia ostrej oblohy za priehľadným pixelovým viewportom interiéru.

var _interior: SubViewport
var _camera: Camera3D


func mount(view: SubViewportContainer, sky: Sky, objects: Array[Node3D], sky_yaw := 0.0) -> void:
	_interior = view.get_node("SubViewport")
	_interior.transparent_bg = true
	var world: WorldEnvironment = _interior.get_node("WorldEnvironment")
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var port := SubViewport.new()
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(port)
	view.get_parent().add_child(self)
	view.get_parent().move_child(self, view.get_index())
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.sky_rotation.y = sky_yaw
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	var background := WorldEnvironment.new()
	background.environment = env
	port.add_child(background)
	_camera = Camera3D.new()
	port.add_child(_camera)
	_camera.current = true
	for object: Node3D in objects:
		object.reparent(port)
	_sync_camera()
	RenderingServer.frame_pre_draw.connect(_sync_camera)


func _sync_camera() -> void:
	var eye := _interior.get_camera_3d()
	if eye != null:
		_camera.global_transform = eye.global_transform
		_camera.fov = eye.fov
		_camera.keep_aspect = eye.keep_aspect
		_camera.near = eye.near
		_camera.far = maxf(eye.far, 3000.0)
