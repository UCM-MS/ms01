class_name CoolingTower
extends HullBreach
## Pokazená chladiaca veža reaktora (boss sekcie 3): skriňa s káblami ako uzol štítu, za ňou veža
## s prasklinou, z ktorej uniká horúca para, a červené svetlo navrchu. Po poslednom kábli para
## prestane unikať a svetlo zozelenie.

var _lamp: MeshInstance3D


func _ready() -> void:
	super._ready()
	# Veža až po zmeraní modelu (Enemy ho centruje podľa skrine), inak by skriňa odskočila nabok.
	_build_tower.call_deferred()


func fix_next() -> void:
	super.fix_next()
	if parts_left() == 0 and _lamp != null:
		_lamp.material_override = _green


func _build_tower() -> void:
	var back := -RADIUS * 2.6
	var concrete := _mat(Color(0.36, 0.35, 0.36))
	# Zúžená veža: spodok sa zužuje k pásu, vrch sa znova roztvára.
	var low := _cylinder(1.3, 2.4, concrete)
	(low.mesh as CylinderMesh).top_radius = 0.85
	low.position = Vector3(0, 1.2, back)
	var high := _cylinder(0.85, 1.6, concrete)
	(high.mesh as CylinderMesh).top_radius = 1.0
	high.position = Vector3(0, 3.2, back)
	for mesh: MeshInstance3D in [low, high]:
		(mesh.mesh as CylinderMesh).radial_segments = 12
	var rim := _cylinder(1.04, 0.12, _scorch)
	rim.position = Vector3(0, 4.0, back)
	_box(Vector3(0.12, 1.8, 0.1), Vector3(0.15, 1.6, back + 1.05), _scorch).rotation.z = 0.2  # prasklina k skrini
	_box(Vector3(0.25, 0.25, RADIUS * 1.2), Vector3(0, 0.15, back + 1.1), _metal)  # potrubie do skrine
	_lamp = _box(Vector3(0.3, 0.3, 0.3), Vector3(0, 4.25, back), _red if parts_left() > 0 else _green)
	# Para z prasliny: rovnaké obláčiky ako vzduch z diery, len väčšie a dlhšie.
	_build_air()
	_air.position = Vector3(0.15, 1.8, back + 1.1)
	_air.direction = Vector3(0, 1, 1)
	_air.lifetime = 1.2
	_air.initial_velocity_min = 0.8
	_air.initial_velocity_max = 1.6
	(_air.mesh as QuadMesh).size = Vector2(0.35, 0.35)
	_air.amount = maxi(4, 16 * parts_left() / maxi(cables, 1))
	_air.emitting = parts_left() > 0
