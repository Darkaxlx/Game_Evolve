class_name SkeletonField
extends Node3D






signal found(part: PartDef)
signal golden_found()

const MAX_ALIVE: = 2

const SPAWN_MIN_RADII: = 14.0
const SPAWN_MAX_RADII: = 26.0
const CLEAR_RADII: = 80.0

const INTERVAL: = 25.0
const BONE: = Color(0.93, 0.9, 0.82)

var player: Organism

var height_at: Callable

var on_land: Callable

var _bones: Array[Node3D] = []
var _timer: = 3.0
var _material: StandardMaterial3D
var _gold: StandardMaterial3D
var _t: = 0.0


func _ready() -> void :
	_material = StandardMaterial3D.new()
	_material.albedo_color = BONE
	_material.roughness = 0.75
	_material.emission_enabled = true
	_material.emission = Color(1.0, 0.97, 0.85)
	_material.emission_energy_multiplier = 0.15
	_gold = StandardMaterial3D.new()
	_gold.albedo_color = Color(1.0, 0.8, 0.3)
	_gold.metallic = 0.8
	_gold.roughness = 0.35
	_gold.emission_enabled = true
	_gold.emission = Color(1.0, 0.75, 0.25)
	_gold.emission_energy_multiplier = 0.8



static func findable(ctx: GameContext) -> Array[PartDef]:
	var out: Array[PartDef] = []
	for def: PartDef in ContentDB.active(&"PartDef"):
		if def.find_when == null or GameState.has_flag(found_flag(def.id)):
			continue
		if def.find_when.is_met(ctx):
			out.append(def)
	return out


static func found_flag(id: StringName) -> StringName:
	return StringName("found:%s" % id)


func _process(delta: float) -> void :
	if player == null:
		return
	_t += delta

	_material.emission_energy_multiplier = 0.15 + 0.35 * pow(maxf(sin(_t * 1.7), 0.0), 8.0)
	var at: = player.plane_position()
	var reach: = player.bound_radius() + player.radius * 0.6
	for bones in _bones.duplicate():
		var p: = Vector2(bones.position.x, bones.position.z)
		var d: = p.distance_to(at)
		if d <= reach + float(bones.get_meta(&"size", 1.0)):
			_bones.erase(bones)
			if bones.has_meta(&"golden"):
				golden_found.emit()
			else:
				found.emit(bones.get_meta(&"part"))
			bones.queue_free()
		elif d > CLEAR_RADII * player.radius and not bones.has_meta(&"golden"):
			_bones.erase(bones)
			bones.queue_free()
	_timer -= delta
	if _timer <= 0.0:
		_timer = INTERVAL
		if _bones.filter( func(b: Node3D) -> bool: return not b.has_meta(&"golden")).size() < MAX_ALIVE:
			spawn_near(at)



func spawn_near(at: Vector2) -> Node3D:
	var angle: = randf() * TAU
	var dist: = randf_range(SPAWN_MIN_RADII, SPAWN_MAX_RADII) * player.radius
	return spawn_at(Vector2(at.x + cos(angle) * dist, at.y + sin(angle) * dist))



func _pick_part() -> PartDef:
	var held: = {}
	for bones in _bones:
		if bones.has_meta(&"part"):
			held[(bones.get_meta(&"part") as PartDef).id] = true
	var options: Array[PartDef] = []
	for def in findable(Unlocks.ctx):
		if not held.has(def.id):
			options.append(def)
	return options[randi() % options.size()] if not options.is_empty() else null




func spawn_at(spot: Vector2) -> Node3D:
	var def: = _pick_part()
	if def == null:
		return null
	var r: = player.radius
	var bones: = _build(r * 1.4)
	if on_land.is_valid():
		spot = on_land.call(spot, r * 2.0)
	bones.position = Vector3(spot.x, _ground(spot), spot.y)
	bones.rotation.y = randf() * TAU
	bones.set_meta(&"part", def)
	bones.set_meta(&"size", r * 1.4)

	bones.set_meta(&"marker_kind", &"skeleton")
	bones.set_meta(&"needs_parts", [&"eyes", &"nose"])
	bones.add_to_group(&"hud_marker")
	add_child(bones)
	_bones.append(bones)
	return bones



func nearest(at: Vector2, radius: float) -> Vector2:
	var best: = Vector2.INF
	var best_d: = radius
	for bones in _bones:
		if not is_instance_valid(bones):
			continue
		var p: = Vector2(bones.position.x, bones.position.z)
		if p.distance_to(at) < best_d:
			best_d = p.distance_to(at)
			best = p
	return best


func count() -> int:
	return _bones.size()




func spawn_golden(at: Vector2, size: float) -> Node3D:
	var bones: = _build(size, _gold)
	bones.position = Vector3(at.x, _ground(at), at.y)
	bones.rotation.y = randf() * TAU
	bones.set_meta(&"golden", true)
	bones.set_meta(&"size", size)
	bones.set_meta(&"marker_kind", &"golden")
	bones.add_to_group(&"hud_marker")
	add_child(bones)
	_bones.append(bones)
	return bones



func refresh_heights() -> void :
	for bones in _bones:
		bones.position.y = _ground(Vector2(bones.position.x, bones.position.z))


func _ground(p: Vector2) -> float:
	return float(height_at.call(p)) if height_at.is_valid() else 0.0



func _build(size: float, material: StandardMaterial3D = null) -> Node3D:
	var mat: = material if material != null else _material
	var root: = Node3D.new()
	root.name = "Skeleton"
	var segments: = 7
	for i in segments:
		var k: = float(i) / float(segments - 1)
		var z: = lerpf(-0.5, 0.45, k) * size
		var x: = sin(k * PI * 1.3) * 0.08 * size
		_bone(root, Vector3(x, 0.03 * size, z), Vector3(90, 0, 0), 0.035 * size, 0.12 * size, mat)
		if i >= 2 and i <= 4:
			for side: float in [-1.0, 1.0]:
				_bone(root, Vector3(x + side * 0.12 * size, 0.06 * size, z), Vector3(0, 0, side * 70.0), 0.022 * size, 0.24 * size, mat)
	var skull: = MeshInstance3D.new()
	var ball: = SphereMesh.new()
	ball.radius = 0.11 * size
	ball.height = 0.22 * size
	ball.radial_segments = 10
	ball.rings = 6
	skull.mesh = ball
	skull.material_override = mat
	skull.position = Vector3(0.0, 0.07 * size, 0.58 * size)
	skull.scale = Vector3(1.0, 0.8, 1.35)
	root.add_child(skull)
	return root


func _bone(parent: Node3D, at: Vector3, rot_degrees: Vector3, radius: float, length: float, mat: StandardMaterial3D) -> void :
	var mi: = MeshInstance3D.new()
	var capsule: = CapsuleMesh.new()
	capsule.radius = radius
	capsule.height = maxf(length, radius * 2.0)
	capsule.radial_segments = 8
	capsule.rings = 2
	mi.mesh = capsule
	mi.material_override = mat
	mi.position = at
	mi.rotation_degrees = rot_degrees
	parent.add_child(mi)
