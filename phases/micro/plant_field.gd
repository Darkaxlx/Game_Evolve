class_name PlantField
extends Node3D










const MAINTAIN_INTERVAL: = 0.5
const MAX_SPAWNS_PER_PASS: = 2
const VARIANTS: = 3

const STALK_DEPTH: = -0.06


class Plant:
	extends RefCounted
	var def: PlantDef
	var node: MeshInstance3D
	var anchor: = Vector2.ZERO

	var scale: = 1.0

	var slots: Array[Dictionary] = []


var food_field: FoodField
var zones: ZoneMap

var center: = Vector2.ZERO

var boost_at: = Vector2.ZERO
var boost_radius: = 0.0
var boost_mult: = 1.0
var view_radius: = 10.0
var active_radius: = 30.0
var player_radius: = 0.5

var height_at: Callable

var _spawns: Array[PlantSpawn] = []
var _plants: Array[Plant] = []
var _timer: = 0.0

var _growing: Dictionary = {}

static var _shapes: Dictionary = {}
static var _materials: Dictionary = {}




static func food_capacities(tiers: Array) -> Dictionary:
	var out: = {}
	for tier: TierDef in tiers:
		for s in tier.plant_spawns:
			if s == null or s.plant == null:
				continue
			for pair in [[s.plant.leaf, s.plant.leaves], [s.plant.seed_pod, 1]]:
				var food: = pair[0] as FoodDef
				if food != null:
					var n: = int(pair[1]) * s.count * 2 + 8
					out[food] = maxi(int(out.get(food, 0)), n)
	return out


func set_spawns(spawns: Array[PlantSpawn]) -> void :
	_spawns = spawns
	_growing.clear()
	for s in spawns:
		if s != null and s.plant != null:
			_growing[s.plant] = true


func set_player_scale(radius: float) -> void :
	player_radius = radius



func initial_fill(clear_radius: float) -> void :
	for s in _spawns:
		for n in s.count - _count_of(s.plant):
			_spawn(s, clear_radius, active_radius)


func shift_origin(delta: Vector2) -> void :
	center -= delta
	var d3: = Vector3(delta.x, 0.0, delta.y)
	for p in _plants:
		p.anchor -= delta
		p.node.position -= d3
		for slot in p.slots:
			slot.pos = (slot.pos as Vector2) - delta


func live_count() -> int:
	return _plants.size()




func fade_between(eye: Vector3, target: Vector3) -> void :
	for p in _plants:
		if not LandPlants.is_land(p.def.form):
			continue
		var base: = p.node.position
		var reach: = p.scale * 0.5
		var hides: = false
		for i in range(1, 8):
			var q: = eye.lerp(target, i / 8.0)
			if q.y < base.y + p.scale and Vector2(q.x - base.x, q.z - base.z).length() < reach:
				hides = true
				break
		var want: = 0.75 if hides else 0.0
		if not is_equal_approx(p.node.transparency, want):
			p.node.transparency = move_toward(p.node.transparency, want, 0.08)



func refresh_heights() -> void :
	for p in _plants:
		p.node.position.y = _ground(p.anchor)


func _ground(p: Vector2) -> float:
	return float(height_at.call(p)) if height_at.is_valid() else 0.0


func _process(delta: float) -> void :
	_timer += delta
	if _timer < MAINTAIN_INTERVAL:
		return
	var dt: = _timer
	_timer = 0.0
	var despawn_r2: = pow(active_radius * 1.3, 2.0)
	for i in range(_plants.size() - 1, -1, -1):
		var p: = _plants[i]
		if p.anchor.distance_squared_to(center) > despawn_r2:
			p.node.queue_free()
			_plants.remove_at(i)
			continue
		if _growing.has(p.def):
			_regrow(p, dt)
	for s in _spawns:
		for n in mini(_wanted(s) - _count_of(s.plant), MAX_SPAWNS_PER_PASS):
			_spawn(s, view_radius * 1.05, active_radius)




func _regrow(p: Plant, dt: float) -> void :
	var rate: = Stats.get_value(&"plant_regrow_mult")
	if boost_radius > 0.0 and p.anchor.distance_to(boost_at) < boost_radius:
		rate *= boost_mult
	dt *= rate
	for slot in p.slots:
		var food: FoodDef = slot.food
		var size: float = slot.size
		if food_field.count_near(food, slot.pos, size * 0.25) > 0:
			slot.missing = -1.0
			continue
		var missing: float = slot.missing
		slot.missing = 0.0 if missing < 0.0 else missing + dt
		var wait: = p.def.seed_regrow_seconds if food == p.def.seed_pod else p.def.regrow_seconds
		if float(slot.missing) >= wait:
			if food_field.drop(food, slot.pos, -1.0, 0.0, size, slot.yaw):
				slot.missing = -1.0




func _wanted(s: PlantSpawn) -> int:
	if food_field == null or not food_field.fit_to_land or zones == null or not zones.has_method(&"open_share"):
		return s.count
	return roundi(s.count * float(zones.call(&"open_share", center, active_radius, s.zone)))


func _count_of(def: PlantDef) -> int:
	var n: = 0
	for p in _plants:
		if p.def == def:
			n += 1
	return n


func _spawn(s: PlantSpawn, r_min: float, r_max: float) -> void :
	if food_field == null or s.plant == null or s.plant.leaf == null:
		return
	var length: = s.plant.length_radii * player_radius
	var at: = Vector2.INF
	for attempt in 6:
		var p: Vector2
		if s.zone != &"":
			p = zones.sample_in_zone(center, r_min, r_max, s.zone, 4) if zones != null else Vector2.INF
		elif zones != null:
			p = zones.sample_point(center, r_min, r_max, &"plant")
		else:
			p = center + Vector2.from_angle(randf() * TAU) * randf_range(r_min, r_max)
		if p != Vector2.INF and not _crowded(p, length):
			at = p
			break
	if at == Vector2.INF:
		return
	var plant: = Plant.new()
	plant.def = s.plant
	plant.anchor = at
	plant.scale = length
	var shape: = _shape(s.plant, randi() % VARIANTS)
	var yaw: = randf() * TAU
	var node: = MeshInstance3D.new()
	node.mesh = shape.mesh
	node.material_override = LandPlants.material(s.plant) if LandPlants.is_land(s.plant.form) else _material(s.plant)
	node.position = Vector3(at.x, _ground(at), at.y)
	node.basis = Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * length)
	add_child(node)
	plant.node = node
	var leaf_size: = s.plant.leaf_scale * length / maxf(s.plant.leaf.radius, 0.001)
	for leaf: Array in shape.leaves:
		_add_slot(plant, s.plant.leaf, leaf[0], float(leaf[1]) + yaw, leaf_size * float(leaf[2]), yaw)
	if s.plant.seed_pod != null and not (shape.pod as Array).is_empty():
		var pod_size: = s.plant.leaf_scale * 0.7 * length / maxf(s.plant.seed_pod.radius, 0.001)
		_add_slot(plant, s.plant.seed_pod, shape.pod[0], 0.0, pod_size, yaw)
	_plants.append(plant)


func _add_slot(plant: Plant, food: FoodDef, local: Vector2, leaf_yaw: float, size: float, yaw: float) -> void :
	var world: = plant.anchor + local.rotated( - yaw) * plant.scale
	var slot: = {"food": food, "pos": world, "yaw": leaf_yaw, "size": size, "missing": -1.0}
	plant.slots.append(slot)
	food_field.drop(food, world, -1.0, 0.0, size, leaf_yaw)



func plants_near(def: PlantDef, at: Vector2, radius: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in _plants:
		if p.def == def and p.anchor.distance_to(at) < radius:
			out.append({"anchor": p.anchor, "scale": p.scale, "node": p.node})
	return out


func _crowded(p: Vector2, length: float) -> bool:
	for other in _plants:
		if other.anchor.distance_to(p) < (length + other.scale) * 0.7:
			return true
	return false






static func _shape(def: PlantDef, variant: int) -> Dictionary:
	var key: = "%s:%d" % [def.id, variant]
	if _shapes.has(key):
		return _shapes[key]
	var rng: = RandomNumberGenerator.new()
	rng.seed = hash(key)
	if LandPlants.is_land(def.form):
		_shapes[key] = LandPlants.shape(def, rng)
		return _shapes[key]
	var stalks: Array = []
	var leaves: Array = []
	var pod: Array = []
	match def.form:
		PlantDef.Form.FILAMENT:
			var pts: = _curve(rng, 0.12, 2.5)
			stalks.append([pts, 0.035, 0.02])
			for i in def.leaves:
				var t: = (i + 0.5) / def.leaves
				leaves.append([_at(pts, t), 0.0, 1.0])
			pod = [pts[pts.size() - 1]]
		PlantDef.Form.FROND:
			var pts: = _curve(rng, 0.08, 1.2)
			stalks.append([pts, 0.05, 0.015])
			for i in def.leaves:
				var t: = 0.18 + 0.72 * float(i) / maxf(def.leaves - 1, 1)
				var side: = 1.0 if i % 2 == 0 else -1.0
				var p: = _at(pts, t)
				var tangent: = (_at(pts, minf(t + 0.02, 1.0)) - _at(pts, maxf(t - 0.02, 0.0))).normalized()
				var normal: = Vector2(tangent.y, - tangent.x) * side
				var dir: = (normal * 1.0 + tangent * 0.7).normalized()
				var size: = lerpf(1.0, 0.65, t)
				leaves.append([p + dir * def.leaf_scale * size * 1.1, atan2(dir.x, dir.y), size])
			pod = [pts[pts.size() - 1]]
		PlantDef.Form.LETTUCE:
			for i in def.leaves:
				var angle: = lerpf(-1.3, 1.3, float(i) / maxf(def.leaves - 1, 1)) + rng.randf_range(-0.15, 0.15)
				var dir: = Vector2(sin(angle), cos(angle))
				var reach: = rng.randf_range(0.42, 0.6)
				stalks.append([PackedVector2Array([Vector2.ZERO, dir * reach * 0.6]), 0.04, 0.02])
				leaves.append([dir * reach, angle, rng.randf_range(0.85, 1.15)])
			pod = [Vector2.ZERO]
		PlantDef.Form.TUFT:
			for i in def.leaves:
				var angle: = rng.randf() * TAU
				var dir: = Vector2(sin(angle), cos(angle))
				var reach: = rng.randf_range(0.25, 0.5)
				stalks.append([PackedVector2Array([Vector2.ZERO, dir * reach * 0.5, dir.rotated(rng.randf_range(-0.4, 0.4)) * reach]), 0.035, 0.015])
				leaves.append([dir * reach, angle, rng.randf_range(0.8, 1.1)])
			pod = [Vector2.ZERO]
	var shape: = {"mesh": _stalk_mesh(stalks, def.stalk_color), "leaves": leaves, "pod": pod}
	_shapes[key] = shape
	return shape



static func _curve(rng: RandomNumberGenerator, amplitude: float, waves: float) -> PackedVector2Array:
	var pts: = PackedVector2Array()
	var phase: = rng.randf() * TAU
	var amp: = amplitude * rng.randf_range(0.7, 1.3)
	for i in 13:
		var t: = i / 12.0
		pts.append(Vector2(sin(t * waves * PI + phase) * amp * t, t))
	return pts



static func _at(pts: PackedVector2Array, t: float) -> Vector2:
	var f: = clampf(t, 0.0, 1.0) * (pts.size() - 1)
	var i: = mini(floori(f), pts.size() - 2)
	return pts[i].lerp(pts[i + 1], f - i)



static func _stalk_mesh(stalks: Array, color: Color) -> ArrayMesh:
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: Array in stalks:
		var pts: PackedVector2Array = s[0]
		_ribbon(st, pts, float(s[1]) * 1.6, float(s[2]) * 1.6, STALK_DEPTH - 0.01, color.darkened(0.55))
		_ribbon(st, pts, float(s[1]), float(s[2]), STALK_DEPTH, color)
	st.generate_normals()
	return st.commit()


static func _ribbon(st: SurfaceTool, pts: PackedVector2Array, w0: float, w1: float, y: float, color: Color) -> void :
	for i in pts.size() - 1:
		var a: = pts[i]
		var b: = pts[i + 1]
		var dir: = (b - a).normalized()
		var n: = Vector2(dir.y, - dir.x)
		var wa: = lerpf(w0, w1, float(i) / (pts.size() - 1))
		var wb: = lerpf(w0, w1, float(i + 1) / (pts.size() - 1))
		var c: = color.lightened(0.15 * float(i) / pts.size())
		var quad: = [Vector3(a.x + n.x * wa, y, a.y + n.y * wa), Vector3(a.x - n.x * wa, y, a.y - n.y * wa), 
			Vector3(b.x + n.x * wb, y, b.y + n.y * wb), Vector3(b.x - n.x * wb, y, b.y - n.y * wb)]
		for idx in [0, 2, 1, 1, 2, 3]:
			st.set_color(c)
			st.set_normal(Vector3.UP)
			st.add_vertex(quad[idx])


static func _material(def: PlantDef) -> Material:
	if _materials.has(def.id):
		return _materials[def.id]
	var mat: = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.8
	mat.emission_enabled = true
	mat.emission = def.stalk_color * 0.25
	_materials[def.id] = mat
	return mat
