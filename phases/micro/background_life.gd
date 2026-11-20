class_name BackgroundLife
extends Node3D





signal risen(def: CreatureDef, size: float, plane_position: Vector2, variant: int, yaw: float)

const DISTANT_SHADER: = preload("res://phases/micro/shaders/membrane_distant.gdshader")
const RISE_TIME: = 2.5
const FADE_TIME: = 2.0
const HAZE: = Color(0.03, 0.1, 0.11)

var player: Organism
var phase_def: MicroPhaseDef
var view_radius: = 10.0
var _pool: Array = []
var _giants: Array[Dictionary] = []



func set_tier(tier_index: int) -> void :
	_pool = EcosystemPlanner.plane_pool(ContentDB.for_phase(&"CreatureDef", &"micro"), 
		tier_index + phase_def.giant_tier_lookahead)



func check_rising() -> void :
	for g in _giants:
		if g.rising < 0.0 and float(g.size) / player.size < phase_def.giant_band.x:
			g.rising = 0.0


func shift_origin(delta: Vector2) -> void :
	for g in _giants:
		(g.node as Node3D).position -= Vector3(delta.x, 0.0, delta.y)


func count() -> int:
	return _giants.size()


func _process(delta: float) -> void :
	if player == null or phase_def == null:
		return
	var depth: = phase_def.giant_depth_radii * player.radius
	var pp: = player.plane_position()


	var leash: = view_radius * 1.9
	for i in range(_giants.size() - 1, -1, -1):
		var g: Dictionary = _giants[i]
		var node: Node3D = g.node
		var mat: ShaderMaterial = g.material
		var p: = Vector2(node.position.x, node.position.z)
		if float(g.rising) >= 0.0:
			g.rising = float(g.rising) + delta / RISE_TIME
			var k: = minf(float(g.rising), 1.0)
			node.position.y = lerpf( - depth, 0.0, k * k)
			mat.set_shader_parameter(&"clarity", k)
			if k >= 1.0:
				_giants.remove_at(i)
				node.queue_free()
				risen.emit(g.def, float(g.size), p, int(g.variant), node.rotation.y)
			continue

		g.turn = float(g.turn) - delta
		var vel: Vector2 = g.velocity
		if float(g.turn) <= 0.0:
			g.turn = randf_range(3.0, 7.0)
			var toward: = (pp - p).normalized() if p.distance_to(pp) > view_radius * 0.9 else Vector2.ZERO
			vel = (vel.normalized().rotated(randf_range(-0.8, 0.8)) + toward * 0.6).normalized() * float(g.speed)
		p += vel * delta
		g.velocity = vel
		node.position = Vector3(p.x, - depth, p.y)
		if vel.length_squared() > 0.0001:
			node.rotation.y = lerp_angle(node.rotation.y, atan2(vel.x, vel.y), 1.0 - exp(-1.5 * delta))
		g.fade = minf(float(g.fade) + delta / FADE_TIME, 1.0)
		if p.distance_to(pp) > leash:
			g.fade = -1.0
		mat.set_shader_parameter(&"fade", maxf(float(g.fade), 0.0))
		if float(g.fade) < 0.0:
			_giants.remove_at(i)
			node.queue_free()
	while _giants.size() < phase_def.giant_count:
		if not _spawn(depth):
			break


func _spawn(depth: float) -> bool:
	var lo: = player.size * phase_def.giant_band.x
	var hi: = player.size * phase_def.giant_band.y
	var pick: Dictionary = EcosystemPlanner.pick(_pool, lo, hi, true)
	if pick.is_empty():
		return false
	var def: CreatureDef = pick.def
	var size: = float(pick.size)
	var index: = BodyLibrary.random_index(def)
	var variant: = BodyLibrary.get_variant(def, index)
	var node: = Node3D.new()
	var mat: = ShaderMaterial.new()
	mat.shader = DISTANT_SHADER
	mat.set_shader_parameter(&"body_color", BodyLibrary.tint(def.body_color, variant))
	mat.set_shader_parameter(&"inner_color", BodyLibrary.tint(def.inner_color, variant))
	mat.set_shader_parameter(&"haze_color", HAZE)
	mat.set_shader_parameter(&"seed", randf() * 100.0)
	mat.set_shader_parameter(&"fade", 0.0)
	var mesh: = MeshInstance3D.new()
	mesh.mesh = variant.mesh
	mesh.material_override = mat
	node.add_child(mesh)

	for d in variant.decorations:
		var deco: = PartVisuals.build_visual(d.visual, Color.WHITE, float(d.size))
		CellBody.seat(deco, d.position, d.normal, ("on_top" in d and d.on_top == true))
		_haze(deco, mat)
		node.add_child(deco)
	node.scale = Vector3.ONE * MicroRules.radius_for_size(size)

	var p: = player.plane_position() + Vector2.from_angle(randf() * TAU) * randf_range(0.4, 1.3) * view_radius
	node.position = Vector3(p.x, - depth, p.y)
	node.rotation.y = randf() * TAU
	add_child(node)
	_giants.append({
		"node": node, "material": mat, "def": def, "size": size, "variant": index, 
		"velocity": Vector2.from_angle(randf() * TAU) * def.speed * 0.35 * player.radius, 
		"speed": def.speed * 0.35 * player.radius, 
		"turn": randf_range(1.0, 4.0), "fade": 0.0, "rising": -1.0, 
	})
	return true


static func _haze(node: Node, mat: Material) -> void :
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for child in node.get_children():
		_haze(child, mat)
