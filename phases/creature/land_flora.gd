class_name LandFlora
extends Node3D

















const CHUNK: = 1024.0
const VARIANTS: = 3
const CHUNK_BUDGET_MS: = 3.0
const VIEW_HEIGHTS: = 70.0
const FOOD_INTERVAL: = 0.5

const MAX_FED: = 60

const DRY_M: = 2.5

const STAND_M: = 40.0

const EXTENT: = 11000.0


class Plant:
	extends RefCounted
	var def: PlantDef
	var at: = Vector2.ZERO
	var height: = 1.0
	var yaw: = 0.0
	var variant: = 0

	var base: = 0.0

	var mm: MultiMesh
	var index: = -1

	var slots: Array[Dictionary] = []
	var faded: = 0.0

	var bitten: ShaderMaterial


var species: Array[PlantDef] = []
var zones: LandMap
var food_field: FoodField

var height_at: Callable

var center: = Vector2.ZERO
var active_radius: = 300.0
var view_radius: = 100.0
var view_distance: = 4000.0
var seed_value: = 1


var _chunks: = {}
var _todo: Array[Vector2i] = []
var _nodes: = {}
var _near: Array[Plant] = []
var _food_clock: = 0.0
var _relief: = FastNoiseLite.new()
var _material: ShaderMaterial


var _solid: ShaderMaterial
static var _looks: = {}


func _init() -> void :


	_material = SeeThrough.foliage()
	_solid = ShaderMaterial.new()
	_solid.shader = SeeThrough.FOLIAGE




func setup(land: LandMap, land_seed: int, defs: Array, at: Vector2) -> void :
	zones = land
	seed_value = land_seed
	species.clear()
	for d in defs:
		var def: = d as PlantDef
		if def != null and def.height_m > 0.0 and LandPlants.is_land(def.form):
			species.append(def)
	_relief.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_relief.seed = land_seed + 71
	_relief.frequency = 1.0
	_relief.fractal_type = FastNoiseLite.FRACTAL_FBM
	_relief.fractal_octaves = 2
	for c in _nodes:
		for node: Node in _nodes[c]:
			node.queue_free()
	_nodes.clear()
	_chunks.clear()
	_near.clear()
	_todo.clear()
	if zones == null:
		return
	var mid: = zones.center
	var c0: = _chunk_of(mid - Vector2(EXTENT, EXTENT))
	var c1: = _chunk_of(mid + Vector2(EXTENT, EXTENT))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			_todo.append(Vector2i(cx, cy))
	center = at
	_sort_todo()
	ensure_around(at, maxf(active_radius, view_radius) * 1.5)



func ensure_around(at: Vector2, radius: float) -> void :
	var c0: = _chunk_of(at - Vector2(radius, radius))
	var c1: = _chunk_of(at + Vector2(radius, radius))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var c: = Vector2i(cx, cy)
			if not _chunks.has(c) and _todo.has(c):
				_todo.erase(c)
				_lay_out(c)



func is_complete() -> bool:
	return _todo.is_empty()


func plant_count() -> int:
	var n: = 0
	for c in _chunks:
		n += (_chunks[c] as Array).size()
	return n




func plants_near(def: PlantDef, at: Vector2, radius: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c0: = _chunk_of(at - Vector2(radius, radius))
	var c1: = _chunk_of(at + Vector2(radius, radius))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			for p: Plant in _chunks.get(Vector2i(cx, cy), []):
				if (def == null or p.def == def) and p.at.distance_to(at) < radius:
					out.append({"anchor": p.at, "scale": p.height, "def": p.def})
	return out



func shake(anchor: Vector2) -> void :
	for p in plants_in(anchor, 1.0):
		if p.bitten != null:
			continue
		var rest: = _transform(p)
		var sway: = func(k: float) -> void :
			p.mm.set_instance_transform(p.index, Transform3D(Basis(Vector3.RIGHT, 0.05 * sin(k * TAU * 2.0) * (1.0 - k)) * rest.basis, rest.origin))
		create_tween().tween_method(sway, 0.0, 1.0, 0.42)




func set_view_distance(distance: float) -> void :
	view_distance = distance
	for c in _nodes:
		for node: MultiMeshInstance3D in _nodes[c]:
			node.visibility_range_end = _draw_range(float(node.get_meta(&"height", 1.0)))


func _draw_range(height: float) -> float:
	return minf(view_distance, VIEW_HEIGHTS * height)


func _process(delta: float) -> void :
	if zones == null:
		return

	if not _todo.is_empty():
		var start: = Time.get_ticks_usec()
		while not _todo.is_empty() and Time.get_ticks_usec() - start < CHUNK_BUDGET_MS * 1000.0:
			_lay_out(_todo.pop_front())
	_food_clock += delta
	if _food_clock >= FOOD_INTERVAL:
		var dt: = _food_clock
		_food_clock = 0.0
		_update_food(dt)



func refresh_heights() -> void :
	for c in _chunks:
		for p: Plant in _chunks[c]:
			p.base = _ground(p.at)
			if p.mm != null:
				p.mm.set_instance_transform(p.index, _shown(p))




func fade_between(eye: Vector3, target: Vector3) -> void :
	var reach: = eye.distance_to(target)
	var mid: = Vector2(eye.x + target.x, eye.z + target.z) * 0.5
	var seen: Array[Plant] = []
	for p: Plant in plants_in(mid, reach * 0.5 + LandScale.m(12.0)):
		if PlantMeals.browsed(p.def):
			continue
		seen.append(p)
		var r: = p.height * 0.35

		var hides: = eye.y < p.base + p.height and Vector2(eye.x - p.at.x, eye.z - p.at.y).length() < maxf(p.height * 0.12, r * 0.5)
		for i in range(1, 8):
			var q: = eye.lerp(target, i / 8.0)
			if q.y < p.base + p.height and q.y > p.base and Vector2(q.x - p.at.x, q.z - p.at.y).length() < r:
				hides = true
				break
		var want: = 0.7 if hides else 0.0
		if not is_equal_approx(p.faded, want):
			p.faded = move_toward(p.faded, want, 0.08)
			p.mm.set_instance_color(p.index, Color(1, 1, 1, 1.0 - p.faded))
			if p.bitten != null:
				p.bitten.set_shader_parameter(&"fade", p.faded)

	for p in _faded:
		if not seen.has(p) and p.faded > 0.0:
			p.faded = 0.0
			p.mm.set_instance_color(p.index, Color.WHITE)
			if p.bitten != null:
				p.bitten.set_shader_parameter(&"fade", 0.0)
	_faded.clear()
	for p in seen:
		if p.faded > 0.0:
			_faded.append(p)


var _faded: Array[Plant] = []



func plants_in(at: Vector2, radius: float) -> Array[Plant]:
	var out: Array[Plant] = []
	var c0: = _chunk_of(at - Vector2(radius, radius))
	var c1: = _chunk_of(at + Vector2(radius, radius))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			for p: Plant in _chunks.get(Vector2i(cx, cy), []):
				if p.at.distance_squared_to(at) < radius * radius:
					out.append(p)
	return out




func _chunk_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))


func _sort_todo() -> void :
	var c: = center
	_todo.sort_custom( func(a: Vector2i, b: Vector2i) -> bool:
		return (Vector2(a) + Vector2(0.5, 0.5)).distance_squared_to(c / CHUNK) < (Vector2(b) + Vector2(0.5, 0.5)).distance_squared_to(c / CHUNK))




func _lay_out(c: Vector2i) -> void :
	var plants: Array[Plant] = []
	var x0: = c.x * CHUNK
	var y0: = c.y * CHUNK
	var dry: = LandScale.m(DRY_M)
	for si in species.size():
		var def: = species[si]
		var cell: = LandScale.m(def.spacing_m)
		var salt: = (seed_value * 92821 + si * 6151) & 65535
		for cy in range(floori(y0 / cell) - 1, floori((y0 + CHUNK) / cell) + 1):
			for cx in range(floori(x0 / cell) - 1, floori((x0 + CHUNK) / cell) + 1):
				var h: = _hash2(cx + salt, cy - salt)
				var p: = Vector2((cx + h.x) * cell, (cy + h.y) * cell)
				if p.x < x0 or p.x >= x0 + CHUNK or p.y < y0 or p.y >= y0 + CHUNK:
					continue
				var roll: = _hash1(cx * 7 + salt, cy * 13 - salt)
				if roll >= def.density * 1.4:
					continue
				var stand: = _relief.get_noise_2d(p.x / LandScale.m(STAND_M) + si * 31.0, p.y / LandScale.m(STAND_M)) * 0.5 + 0.5
				if roll >= def.density * smoothstep(0.2, 0.7, stand) * 1.4:
					continue
				if zones.coast_depth(p) < dry:
					continue
				var zone: = zones.zone_at(p)
				if zone == null or not def.habitat.has(zone.id):
					continue
				var plant: = Plant.new()
				plant.def = def
				plant.at = p
				plant.height = LandScale.m(def.height_m) * lerpf(0.75, 1.25, _hash1(cx - 5, cy + salt))
				plant.yaw = _hash1(cx + 19, cy - 23) * TAU
				plant.variant = int(_hash1(cy + 3, cx + salt) * VARIANTS) % VARIANTS
				plant.base = _ground(p)
				plants.append(plant)
	_chunks[c] = plants
	_draw(c, plants)


func _draw(c: Vector2i, plants: Array[Plant]) -> void :
	var looks: = {}
	for p in plants:
		var key: = "%s:%d" % [p.def.id, p.variant]
		if not looks.has(key):
			looks[key] = []
		(looks[key] as Array).append(p)
	var nodes: Array[MultiMeshInstance3D] = []
	for key: String in looks:
		var group: Array = looks[key]
		var first: Plant = group[0]
		var mm: = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _look(first.def, first.variant).mesh
		mm.instance_count = group.size()
		var tallest: = 0.0
		for i in group.size():
			var p: Plant = group[i]
			p.mm = mm
			p.index = i
			mm.set_instance_transform(i, _transform(p))
			mm.set_instance_color(i, Color.WHITE)
			tallest = maxf(tallest, p.height)
		var node: = MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = _solid if PlantMeals.browsed(first.def) else _material
		node.set_meta(&"height", tallest)
		node.visibility_range_end = _draw_range(tallest)
		add_child(node)
		nodes.append(node)
	_nodes[c] = nodes


func _transform(p: Plant) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, p.yaw).scaled(Vector3.ONE * p.height), Vector3(p.at.x, p.base, p.at.y))



func transform_of(p: Plant) -> Transform3D:
	return _transform(p)



func _shown(p: Plant) -> Transform3D:
	return _transform(p) if p.bitten == null else Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), _transform(p).origin)



func set_bitten(p: Plant, material: ShaderMaterial) -> void :
	p.bitten = material
	if material != null:
		material.set_shader_parameter(&"fade", p.faded)
	if p.mm != null:
		p.mm.set_instance_transform(p.index, _shown(p))



static func look(def: PlantDef, variant: int) -> Dictionary:
	return _look(def, variant)



func solid_material() -> ShaderMaterial:
	return _solid


static func _look(def: PlantDef, variant: int) -> Dictionary:
	var key: = "%s:%d" % [def.id, variant]
	if not _looks.has(key):
		var rng: = RandomNumberGenerator.new()
		rng.seed = hash(key)
		_looks[key] = LandPlants.shape(def, rng)
	return _looks[key]





func _update_food(dt: float) -> void :
	if food_field == null:
		return
	var keep: Array[Plant] = []
	var c: = center
	var near: = plants_in(center, active_radius).filter( func(p: Plant) -> bool: return p.def.leaf != null)
	near.sort_custom( func(a: Plant, b: Plant) -> bool: return a.at.distance_squared_to(c) < b.at.distance_squared_to(c))
	for p: Plant in near.slice(0, MAX_FED):
		if p.slots.is_empty():
			_set_slots(p)
		keep.append(p)
	for p in _near:
		if not keep.has(p):
			p.slots.clear()
	_near = keep
	var rate: = Stats.get_value(&"plant_regrow_mult")
	for p in _near:
		for slot in p.slots:
			var food: FoodDef = slot.food
			if food_field.count_near(food, slot.pos, float(slot.reach)) > 0:
				slot.missing = -1.0
				continue
			slot.missing = 0.0 if float(slot.missing) < 0.0 else float(slot.missing) + dt * rate
			var wait: = p.def.seed_regrow_seconds if food == p.def.seed_pod else p.def.regrow_seconds
			if float(slot.missing) >= wait:
				_put(slot)



func _set_slots(p: Plant) -> void :
	var look: = _look(p.def, p.variant)
	for leaf: Array in look.leaves:
		_add_slot(p, p.def.leaf, leaf[0], float(leaf[1]) + p.yaw, p.def.leaf_scale * float(leaf[2]))
	if p.def.seed_pod != null and not (look.pod as Array).is_empty():
		_add_slot(p, p.def.seed_pod, look.pod[0], 0.0, p.def.leaf_scale * 0.7)


func _add_slot(p: Plant, food: FoodDef, local: Vector2, yaw: float, share: float) -> void :
	var size: = share * p.height
	var slot: = {"food": food, "pos": p.at + local.rotated( - p.yaw) * p.height, "yaw": yaw, "size": size, 
		"reach": size * 0.25, "missing": -1.0}
	p.slots.append(slot)
	if food_field.count_near(food, slot.pos, float(slot.reach)) == 0:
		_put(slot)


func _put(slot: Dictionary) -> void :
	var food: FoodDef = slot.food
	var scale: = float(slot.size) / maxf(food_field.radius_of(food) * 2.0, 0.0001)
	if food_field.drop(food, slot.pos, -1.0, 0.0, scale, float(slot.yaw)):
		slot.missing = -1.0


func _ground(p: Vector2) -> float:
	return float(height_at.call(p)) if height_at.is_valid() else 0.0


static func _hash1(x: int, y: int) -> float:
	var h: = (x * 374761393 + y * 668265263) & 2147483647
	h = ((h ^ (h >> 13)) * 1274126177) & 2147483647
	return float(h % 100000) / 100000.0


static func _hash2(x: int, y: int) -> Vector2:
	return Vector2(_hash1(x, y), _hash1(y + 101, x - 37))
