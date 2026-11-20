class_name DigField
extends Node3D





signal dug(at: Vector2)

const MAX_SPOTS: = 3


const INTERVAL: = 15.0
const SPAWN_MIN_RADII: = 7.0
const SPAWN_MAX_RADII: = 16.0
const CLEAR_RADII: = 60.0
const DIG_SECONDS: = 2.0
const SOIL: = Color(0.42, 0.3, 0.2)

var player: Organism

var height_at: Callable

var on_land: Callable

var active: = false:
	set(value):
		active = value
		if not active:
			clear()

var dig_speed: = 1.0
var _spots: Array[Dictionary] = []
var _timer: = 2.0
var _material: StandardMaterial3D
var _mesh: SphereMesh


func _ready() -> void :
	_material = StandardMaterial3D.new()
	_material.albedo_color = SOIL
	_material.roughness = 0.95
	_mesh = SphereMesh.new()
	_mesh.radius = 0.5
	_mesh.height = 0.5
	_mesh.radial_segments = 12
	_mesh.rings = 6


func _process(delta: float) -> void :
	if player == null or not active:
		return
	var at: = player.plane_position()
	var reach: = player.bound_radius() + player.radius * 0.4
	for spot in _spots.duplicate():
		var p: Vector2 = spot.at
		var d: = p.distance_to(at)
		if d > CLEAR_RADII * player.radius:
			_remove(spot)
			continue
		var node: Node3D = spot.node
		if d <= reach + node.scale.x * 0.5:
			spot.dug = float(spot.dug) + delta * dig_speed

			var left: = 1.0 - float(spot.dug) / DIG_SECONDS
			node.scale = Vector3(1.0, 0.4 + 0.6 * left, 1.0) * float(spot.size)
			node.rotation.y += delta * 6.0
			if float(spot.dug) >= DIG_SECONDS:
				_remove(spot)
				dug.emit(p)
		else:
			spot.dug = maxf(float(spot.dug) - delta * 0.5, 0.0)
	_timer -= delta
	if _timer <= 0.0:
		_timer = INTERVAL
		if _spots.size() < MAX_SPOTS:
			spawn_near(at)



func spawn_near(at: Vector2) -> Vector2:
	var r: = player.radius
	var angle: = randf() * TAU
	var spot: = at + Vector2.from_angle(angle) * randf_range(SPAWN_MIN_RADII, SPAWN_MAX_RADII) * r
	if on_land.is_valid():
		spot = on_land.call(spot, r * 2.0)
	var node: = MeshInstance3D.new()
	node.mesh = _mesh
	node.material_override = _material
	var size: = r * 1.6
	node.scale = Vector3.ONE * size
	node.position = Vector3(spot.x, float(height_at.call(spot)) if height_at.is_valid() else 0.0, spot.y)
	node.set_meta(&"marker_kind", &"dig")
	node.add_to_group(&"hud_marker")
	add_child(node)
	_spots.append({"node": node, "at": spot, "dug": 0.0, "size": size})
	return spot



func nearest(at: Vector2, radius: float) -> Vector2:
	var best: = Vector2.INF
	var best_d: = radius
	for spot in _spots:
		var d: = (spot.at as Vector2).distance_to(at)
		if d < best_d:
			best_d = d
			best = spot.at
	return best


func count() -> int:
	return _spots.size()


func clear() -> void :
	for spot in _spots.duplicate():
		_remove(spot)



func refresh_heights() -> void :
	for spot in _spots:
		var p: Vector2 = spot.at
		(spot.node as Node3D).position.y = float(height_at.call(p)) if height_at.is_valid() else 0.0


func _remove(spot: Dictionary) -> void :
	_spots.erase(spot)
	if is_instance_valid(spot.node):
		(spot.node as Node).queue_free()
