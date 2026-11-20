class_name Nest
extends Node3D





const AT_RADII: = 6.0
const COLOR: = Color(0.62, 0.5, 0.32)


var at: = Vector2.ZERO

var height_at: Callable
var food_field: FoodField

var bounds: Callable

var tuning: CreaturePhaseDef
var kin: Array[Organism] = []

const PACK_CATCH_UP: = 1.15

var player: Organism
var _radius: = 1.0
var _mound: MeshInstance3D
var _eggs: Node3D


var _look: Array = []
var _look_version: = 0


func _ready() -> void :
	set_meta(&"marker_kind", &"nest")
	add_to_group(&"hud_marker")
	_mound = MeshInstance3D.new()
	var torus: = TorusMesh.new()
	torus.inner_radius = 0.65
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 8
	_mound.mesh = torus
	_mound.scale = Vector3(1.0, 0.35, 1.0)
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = COLOR
	mat.roughness = 1.0
	_mound.material_override = mat
	add_child(_mound)
	_eggs = Node3D.new()
	add_child(_eggs)



func set_eggs(count: int) -> void :
	while _eggs.get_child_count() > count:
		var last: = _eggs.get_child(_eggs.get_child_count() - 1)
		_eggs.remove_child(last)
		last.queue_free()
	while _eggs.get_child_count() < count:
		var i: = _eggs.get_child_count()
		var egg: = MeshInstance3D.new()
		var ball: = SphereMesh.new()
		ball.radius = 0.13
		ball.height = 0.34
		egg.mesh = ball
		var shell: = StandardMaterial3D.new()
		shell.albedo_color = Color(0.95, 0.92, 0.82)
		egg.material_override = shell
		var a: = i * 2.4
		egg.position = Vector3(cos(a), 0.0, sin(a)) * (0.12 + 0.07 * i) + Vector3.UP * 0.08
		_eggs.add_child(egg)




func set_pack(members: int, leader: Organism) -> void :
	for i in kin.size():
		var k: = kin[i]
		var out: = i < members
		if out and not (k.brain is PackBrain):
			var brain: = PackBrain.new()
			brain.leader = leader
			k.set_brain(brain)
		elif not out and not (k.brain is NestBrain):
			var home: = NestBrain.new()
			home.home = at
			home.food = food_field
			k.set_brain(home)
	var pack: Array = []
	for k in kin:
		if k.brain is PackBrain:
			pack.append(k)
	for k in kin:
		if k.brain is PackBrain:
			(k.brain as PackBrain).crowd = pack + [leader]
		else:
			(k.brain as NestBrain).crowd = kin + ([player] if player != null else [])



func pack() -> Array[Organism]:
	var out: Array[Organism] = []
	for k in kin:
		if k.brain is PackBrain:
			out.append(k)
	return out



func place(p: Vector2) -> void :
	at = p
	_settle()
	for k in kin:
		if k.brain is NestBrain:
			(k.brain as NestBrain).home = at



func set_player_scale(mass: float, radius: float) -> void :
	_radius = radius
	scale = Vector3.ONE * radius * 2.2
	_settle()
	for k in kin:
		k.size = mass
		k.radius = radius * float(k.get_meta(&"scale", 1.0))
		(k.body as CreatureBody).set_radius(k.radius)



func is_near(p: Vector2) -> bool:
	return p.distance_to(at) < _radius * AT_RADII



func set_look(design: PrimBody, legs: Array, ground: float, parts: Array, colors: Array) -> void :
	_look = [design, legs, ground, parts, colors]
	_look_version += 1
	for k in kin:
		_dress(k)



func set_kin(count: int, mass: float) -> void :
	while kin.size() > count:
		kin.pop_back().queue_free()
	while kin.size() < count:
		var k: = Organism.new()
		k.set_meta(&"scale", randf_range(0.85, 1.0))
		k.stat_source = _kin_stat.bind(k)
		k.bounds = bounds
		get_parent().add_child(k)
		var body: = CreatureBody.new()
		k.add_child(body)
		body.ground = height_at
		k.body = body
		var brain: = NestBrain.new()
		brain.home = at
		brain.food = food_field
		k.set_brain(brain)
		k.set_plane_position(at + Vector2.from_angle(randf() * TAU) * _radius * randf_range(1.5, 4.0))
		k.body.rotation.y = randf() * TAU
		kin.append(k)
		_dress(k)
	for k in kin:
		if k.brain is NestBrain:
			(k.brain as NestBrain).crowd = kin + ([player] if player != null else [])
	set_player_scale(mass, _radius)



func nearest_kin(p: Vector2) -> Organism:
	var best: Organism = null
	for k in kin:
		if best == null or k.plane_position().distance_to(p) < best.plane_position().distance_to(p):
			best = k
	return best


func _dress(k: Organism) -> void :
	if _look.is_empty():
		return
	var body: = k.body as CreatureBody
	body.set_design(_look[0], _look[1], false, _look[2], "kin:%d" % _look_version)
	body.set_parts(_look[3])

	body.set_colors(CreatureBody.hued(_look[4], (float(k.get_meta(&"scale", 1.0)) - 0.925) * 0.3))
	k.shape = body.shape




func _kin_stat(stat: StringName, k: Organism) -> float:
	if player != null and k.brain is PackBrain and (stat == &"move_speed" or stat == &"thrust"):
		return player.stat(stat) * PACK_CATCH_UP
	match stat:
		&"move_speed":
			return 1.8
		&"thrust":
			return 4.5 * (tuning.ground_thrust_mult if tuning != null else 1.0)
		&"water_drag":
			return 3.0 * (tuning.ground_drag_mult if tuning != null else 1.0)
		&"turn_rate":
			return 4.0
	return 0.0


func _settle() -> void :
	position = Vector3(at.x, float(height_at.call(at)) if height_at.is_valid() else 0.0, at.y)
