class_name FoodField
extends Node3D





















const HANDLE_BITS: = 16
const HANDLE_STRIDE: = 1 << HANDLE_BITS
const MAINTAIN_INTERVAL: = 0.2
const MAX_SPAWNS_PER_PASS: = 24
const ABSORB_TIME: = 0.18
const DROP_CAPACITY: = 64

const DROP_HEADROOM: = 80

const MAX_DENSITY_MULT: = 1.5

const HASH_CELL_RADII: = 2.0
const MIN_HASH_CELL: = 2.0

const NUDGE_SPEED: = 9.0


const GRAZE_RADII: = 1.0
const GRAZE_BITE_AREA: = 0.4
const GRAZE_INTERVAL: = 0.2
const FOOD_SHADER: = preload("res://phases/micro/shaders/food.gdshader")


class FoodType:
	var def: FoodDef

	var entry: SpawnEntry

	var retired: = false
	var multimesh: MultiMesh
	var material: ShaderMaterial
	var basis: Basis

	var radius: = 0.1
	var positions: = PackedVector2Array()
	var values: = PackedFloat32Array()

	var scales: = PackedFloat32Array()
	var yaws: = PackedFloat32Array()
	var max_scale: = 1.0
	var expires_at: = PackedFloat64Array()
	var alive: = PackedByteArray()
	var free_slots: Array[int] = []
	var live_count: = 0



var center: = Vector2.ZERO

var view_radius: = 8.0
var active_radius: = 20.0
var density_mult: = 1.0
var zones: ZoneMap

var absorb_target: Node3D

var player_size: = 1.0
var player_radius: = 0.5


var fit_to_land: = false
var _shares: = {}
var _share_clock: = 0.0


var grazing: = true


var capacities: Dictionary = {}

var edible: Callable

var refused_def: FoodDef


var height_at: Callable

var darkness: = 0.0

var burrowing: = false

var _hash: = SpatialHash.new(2.0)
var _types: Array[FoodType] = []
var _type_index: Dictionary = {}
var _absorbing: Array[Dictionary] = []


var _spilling: Dictionary = {}
var _maintain_timer: = 0.0
var _material: ShaderMaterial
var _max_food_radius: = 0.0
var _clock: = 0.0

var _graze_ready: = 0.0


func _ready() -> void :
	_material = ShaderMaterial.new()
	_material.shader = FOOD_SHADER




func set_spawns(spawns: Array[SpawnEntry]) -> void :
	var wanted: = {}
	for entry in spawns:
		if entry != null and entry.food != null:
			wanted[entry.food.id] = entry
	for t in _types:
		if t.entry == null and t.def != null and not wanted.has(t.def.id):
			continue
		if wanted.has(t.def.id):
			t.entry = wanted[t.def.id]
			t.retired = false
			wanted.erase(t.def.id)
		else:
			t.retired = true
	for id in wanted:
		var entry: SpawnEntry = wanted[id]
		var cap: = maxi(int(capacities.get(id, entry.max_count)), entry.max_count)
		_add_type(entry, entry.food, ceili(cap * MAX_DENSITY_MULT) + DROP_HEADROOM)



func register_drop(def: FoodDef, capacity: int = DROP_CAPACITY) -> void :
	if not _type_index.has(def.id):
		_add_type(null, def, capacity)





func drop(def: FoodDef, p: Vector2, value: float = -1.0, lifetime: float = 0.0, item_scale: float = 1.0, 
		yaw: float = 0.0) -> bool:
	if not _type_index.has(def.id):
		register_drop(def)
	var ti: = int(_type_index[def.id])
	var slot: = _spawn(ti, p, value, item_scale, yaw)
	if slot >= 0 and lifetime > 0.0:
		_types[ti].expires_at[slot] = _clock + lifetime
	return slot >= 0





func spill(def: FoodDef, from: Vector2, to: Vector2, value: float = -1.0, lifetime: float = 0.0, 
		item_scale: float = 1.0, seconds: float = 0.5) -> bool:
	if not _type_index.has(def.id):
		register_drop(def)
	var ti: = int(_type_index[def.id])
	var slot: = _spawn(ti, to, value, item_scale, randf() * TAU)
	if slot < 0:
		return false
	if lifetime > 0.0:
		_types[ti].expires_at[slot] = _clock + lifetime + seconds
	var handle: = ti * HANDLE_STRIDE + slot
	_hash.remove(handle)
	_spilling[handle] = {"from": from, "to": to, "t": 0.0, "time": maxf(seconds, 0.05), 
		"hop": _types[ti].radius * item_scale * 2.5}
	_types[ti].multimesh.set_instance_transform(slot, _transform(_types[ti], slot, from))
	return true


func _animate_spilling(delta: float) -> void :
	if _spilling.is_empty():
		return
	for handle in _spilling.keys():
		var sp: Dictionary = _spilling[handle]
		var ti: = int(handle) >> HANDLE_BITS
		var slot: = int(handle) & (HANDLE_STRIDE - 1)
		var t: = _types[ti]
		if t.alive[slot] == 0:
			_spilling.erase(handle)
			continue
		var k: = minf(float(sp.t) + delta / float(sp.time), 1.0)
		sp.t = k
		var eased: = 1.0 - (1.0 - k) * (1.0 - k)
		var p: Vector2 = (sp.from as Vector2).lerp(sp.to, eased)
		var xf: = _transform(t, slot, p)
		xf.origin.y += sin(k * PI) * float(sp.hop)
		t.multimesh.set_instance_transform(slot, xf)
		if k >= 1.0:
			_spilling.erase(handle)
			_hash.insert(int(handle), sp.to)




func initial_fill(clear_radius: float = 0.0) -> void :
	for i in _types.size():
		var t: = _types[i]
		if t.entry == null or t.retired:
			continue
		for n in _target_count(t) - t.live_count:
			var p: = _sample(t, clear_radius, active_radius)
			if p == Vector2.INF:
				break
			_spawn(i, p)






func consume(at: Vector2, reach: float, tags: Array[StringName] = [], eater: Node3D = null, 
		filter: Callable = Callable()) -> Array[Dictionary]:
	var eaten: Array[Dictionary] = []
	for handle in _hash.query_radius(at, reach + _max_food_radius):
		var ti: = handle >> HANDLE_BITS
		var slot: = handle & (HANDLE_STRIDE - 1)
		var t: = _types[ti]
		if not tags.is_empty() and not _matches(t.def, tags):
			continue
		if t.def.graze_only or _players(t.def) or (filter.is_valid() and not filter.call(t.def)):
			continue
		var p: = t.positions[slot]
		if p.distance_to(at) > reach + t.radius * t.scales[slot]:
			continue
		_hash.remove(handle)
		t.alive[slot] = 0
		t.live_count -= 1
		var from: = Vector3(p.x, _ground(p), p.y)
		_absorbing.append({"type": ti, "slot": slot, "from": from, "t": 0.0, 
			"to": eater if eater != null else absorb_target})
		eaten.append({"def": t.def, "position": from, "value": _value_of(t, slot)})
	return eaten






func consume_touching(eater: Organism, margin: float, tags: Array[StringName] = [], 
		digests: Callable = Callable(), delta: float = 0.0) -> Array[Dictionary]:
	var eaten: Array[Dictionary] = []
	var circles: = eater.world_circles()
	var at: = eater.plane_position()
	var bitten: = false
	for handle in _hash.query_radius(at, eater.bound_radius() + margin + _max_food_radius):
		var ti: = handle >> HANDLE_BITS
		var slot: = handle & (HANDLE_STRIDE - 1)
		var t: = _types[ti]
		if not tags.is_empty() and not _matches(t.def, tags):
			continue
		if t.def.buried != burrowing:
			continue
		var p: = t.positions[slot]
		var item_radius: = t.radius * t.scales[slot]
		if not BodyShape.touches(circles, p, margin + item_radius):
			continue
		if digests.is_valid() and not digests.call(t.def):

			if not t.def.still:
				_nudge(ti, slot, eater, delta)
			refused_def = t.def
			continue
		if grazing and t.def.has_tag(&"plant") and item_radius > eater.radius * GRAZE_RADII:
			if bitten or _clock < _graze_ready:
				continue
			bitten = true
			_graze_ready = _clock + GRAZE_INTERVAL
			eaten.append(_graze(ti, slot, eater))
			continue
		_hash.remove(handle)
		t.alive[slot] = 0
		t.live_count -= 1
		var from: = Vector3(p.x, _ground(p), p.y)
		_absorbing.append({"type": ti, "slot": slot, "from": from, "t": 0.0, "to": eater})
		eaten.append({"def": t.def, "position": from, "value": _value_of(t, slot)})
	return eaten




func _graze(ti: int, slot: int, eater: Organism) -> Dictionary:
	var t: = _types[ti]
	var p: = t.positions[slot]
	var item_radius: = t.radius * t.scales[slot]
	var share: = clampf(GRAZE_BITE_AREA * eater.radius * eater.radius / (item_radius * item_radius), 0.0, 1.0)
	var bite: = _value_of(t, slot) * share
	t.values[slot] *= 1.0 - share
	t.scales[slot] *= sqrt(1.0 - share)
	t.multimesh.set_instance_transform(slot, _transform(t, slot, p))
	var to_eater: = eater.plane_position() - p
	var edge: = p + (to_eater.normalized() * minf(item_radius * 0.8, to_eater.length()) if to_eater.length_squared() > 1e-08 else Vector2.ZERO)
	return {"def": t.def, "position": Vector3(edge.x, _ground(edge), edge.y), "value": bite, "graze": true}



func set_player_scale(size: float, radius: float) -> void :
	player_size = size
	player_radius = radius
	var cell: = maxf(radius * HASH_CELL_RADII, MIN_HASH_CELL)
	if not is_equal_approx(cell, _hash.cell_size):
		_hash = SpatialHash.new(cell)
		for ti in _types.size():
			var t: = _types[ti]
			for slot in t.positions.size():
				if t.alive[slot] == 1:
					_hash.insert(ti * HANDLE_STRIDE + slot, t.positions[slot])
	for t in _types:
		if not t.def.scales_with_player:
			continue
		t.radius = t.def.radius_at(radius)
		t.basis = _shape_basis(t.def.shape).scaled(Vector3.ONE * t.radius)
		for slot in t.positions.size():
			if t.alive[slot] == 1:
				var p: = t.positions[slot]
				t.multimesh.set_instance_transform(slot, _transform(t, slot, p))
	_update_max_radius()



func radius_of(def: FoodDef) -> float:
	if _type_index.has(def.id):
		return _types[int(_type_index[def.id])].radius
	return def.radius_at(player_radius) if def.scales_with_player else def.radius



func refresh_edibility() -> void :
	for t in _types:
		var ok: bool = not edible.is_valid() or (edible.call(t.def) == true)
		t.material.set_shader_parameter(&"dim", 0.0 if ok else 1.0)


func _value_of(t: FoodType, slot: int) -> float:
	return float(t.values[slot]) * t.def.size_factor(player_size)



func count_near(def: FoodDef, at: Vector2, radius: float) -> int:
	if not _type_index.has(def.id):
		return 0
	var ti: = int(_type_index[def.id])
	var n: = 0
	for handle in _hash.query_radius(at, radius):
		if handle >> HANDLE_BITS == ti:
			n += 1
	return n




func _nudge(ti: int, slot: int, eater: Organism, delta: float) -> void :
	var t: = _types[ti]
	var p: = t.positions[slot]
	var away: = p - eater.plane_position()
	if away.length_squared() < 1e-08:
		away = Vector2.RIGHT
	away = away.normalized()
	var heading: = eater.velocity.normalized() if eater.velocity.length_squared() > 1e-06 else Vector2.ZERO
	var side: = away - heading * away.dot(heading)
	var dir: = side.normalized() if side.length_squared() > 0.04 else away
	p += dir * eater.radius * NUDGE_SPEED * maxf(delta, 1.0 / 60.0)
	t.positions[slot] = p
	_hash.move(ti * HANDLE_STRIDE + slot, p)
	t.multimesh.set_instance_transform(slot, _transform(t, slot, p))




func attract(at: Vector2, radius: float, speed: float, delta: float) -> void :
	for handle in _hash.query_radius(at, radius):
		var ti: = handle >> HANDLE_BITS
		var t: = _types[ti]
		if t.def.still or t.def.buried or (edible.is_valid() and not (edible.call(t.def) == true)):
			continue
		var slot: = handle & (HANDLE_STRIDE - 1)
		var p: = t.positions[slot]
		var to: = at - p
		var d: = to.length()
		if d > radius or d < 0.0001:
			continue
		p += to / d * minf(speed * delta, d)
		t.positions[slot] = p
		_hash.move(handle, p)
		t.multimesh.set_instance_transform(slot, _transform(t, slot, p))



func find_food(at: Vector2, radius: float, tags: Array[StringName]) -> Dictionary:
	var best_d2: = INF
	var best: = Vector2.ZERO
	for handle in _hash.query_radius(at, radius):
		var t: = _types[handle >> HANDLE_BITS]
		if not _matches(t.def, tags) or _players(t.def):
			continue
		var p: = t.positions[handle & (HANDLE_STRIDE - 1)]
		var d2: = p.distance_squared_to(at)
		if d2 < best_d2:
			best_d2 = d2
			best = p
	return {"found": best_d2 < INF, "position": best}





func best_food(at: Vector2, radius: float, score: Callable) -> Dictionary:
	var best_score: = 0.0
	var best: = {"found": false}
	for handle in _hash.query_radius(at, radius):
		var t: = _types[handle >> HANDLE_BITS]
		if t.def.buried != burrowing:
			continue
		var slot: = handle & (HANDLE_STRIDE - 1)
		var p: = t.positions[slot]
		var value: = _value_of(t, slot)
		var s: float = score.call(t.def, value, maxf(p.distance_to(at) - t.radius * t.scales[slot], 0.0), p)
		if s > best_score:
			best_score = s
			best = {"found": true, "position": p, "def": t.def, "value": value, "score": s, 
				"radius": t.radius * t.scales[slot]}
	return best



func shift_origin(delta: Vector2) -> void :
	center -= delta
	_hash.clear()
	for ti in _types.size():
		var t: = _types[ti]
		for slot in t.positions.size():
			if t.alive[slot] == 0:
				continue
			var p: = t.positions[slot] - delta
			t.positions[slot] = p
			if not _spilling.has(ti * HANDLE_STRIDE + slot):
				_hash.insert(ti * HANDLE_STRIDE + slot, p)
			t.multimesh.set_instance_transform(slot, _transform(t, slot, p))
	for a in _absorbing:
		a.from = (a.from as Vector3) - Vector3(delta.x, 0.0, delta.y)
	for handle in _spilling:
		var sp: Dictionary = _spilling[handle]
		sp.from = (sp.from as Vector2) - delta
		sp.to = (sp.to as Vector2) - delta



static func _players(def: FoodDef) -> bool:
	return def.player_only or def.buried


static func _matches(def: FoodDef, tags: Array[StringName]) -> bool:
	for tag in tags:
		if def.tags.has(tag):
			return true
	return false


func live_count() -> int:
	var n: = 0
	for t in _types:
		n += t.live_count
	return n


func _process(delta: float) -> void :
	_clock += delta
	_animate_absorbing(delta)
	_animate_spilling(delta)
	_maintain_timer += delta
	if _maintain_timer >= MAINTAIN_INTERVAL:
		_maintain_timer = 0.0
		_maintain()


func _maintain() -> void :
	var despawn_r2: = pow(active_radius * 1.3, 2.0)
	for i in _types.size():
		var t: = _types[i]
		for slot in t.positions.size():
			if t.alive[slot] == 0:
				continue
			var expired: = t.expires_at[slot] > 0.0 and _clock >= t.expires_at[slot]
			if expired or t.positions[slot].distance_squared_to(center) > despawn_r2:
				_despawn(i, slot)
		if t.entry == null or t.retired:
			continue
		var deficit: = mini(_target_count(t) - t.live_count, MAX_SPAWNS_PER_PASS)
		for n in deficit:
			var p: = _sample(t, view_radius, active_radius)
			if p == Vector2.INF:
				break
			_spawn(i, p)


func _share(t: FoodType) -> float:
	if not fit_to_land or zones == null or not zones.has_method(&"open_share"):
		return 1.0
	var key: = t.entry.zone
	if not _shares.has(key) or _clock - _share_clock > 1.0:
		if _clock - _share_clock > 1.0:
			_shares.clear()
			_share_clock = _clock
		_shares[key] = float(zones.call(&"open_share", center, active_radius, key))
	return float(_shares[key])


func _target_count(t: FoodType) -> int:
	var area: = PI * active_radius * active_radius
	if t.def.scales_with_player:
		area /= maxf(player_radius * player_radius, 1e-06)
	var wanted: = t.entry.density / 100.0 * area * density_mult * _share(t)
	var cap: = int(t.entry.max_count * clampf(density_mult, 0.0, MAX_DENSITY_MULT))

	return mini(int(wanted), mini(cap, t.positions.size() - DROP_HEADROOM))




func _sample(t: FoodType, r_min: float, r_max: float) -> Vector2:
	var kind: StringName = t.def.tags[0] if not t.def.tags.is_empty() else &"plant"
	if t.entry != null and t.entry.zone != &"":
		return zones.sample_in_zone(center, r_min, r_max, t.entry.zone, 6) if zones != null else Vector2.INF
	if zones != null:
		return zones.sample_point(center, r_min, r_max, kind)
	var r: = sqrt(lerpf(r_min * r_min, r_max * r_max, randf()))
	return center + Vector2.from_angle(randf() * TAU) * r



func _spawn(ti: int, p: Vector2, value: float = -1.0, item_scale: float = 1.0, yaw: float = 0.0) -> int:
	var t: = _types[ti]
	if t.free_slots.is_empty():
		return -1
	var slot: int = t.free_slots.pop_back()
	t.positions[slot] = p
	t.values[slot] = value if value >= 0.0 else t.def.value
	t.scales[slot] = item_scale
	t.yaws[slot] = yaw
	if item_scale > t.max_scale:
		t.max_scale = item_scale
		_update_max_radius()
	t.expires_at[slot] = _clock + t.def.lifetime if t.def.lifetime > 0.0 else 0.0
	t.alive[slot] = 1
	t.live_count += 1
	_hash.insert(ti * HANDLE_STRIDE + slot, p)
	t.multimesh.set_instance_transform(slot, _transform(t, slot, p))
	return slot


func _despawn(ti: int, slot: int) -> void :
	var t: = _types[ti]
	_hash.remove(ti * HANDLE_STRIDE + slot)
	_spilling.erase(ti * HANDLE_STRIDE + slot)
	t.alive[slot] = 0
	t.live_count -= 1
	_hide(t, slot)
	t.free_slots.append(slot)


func _animate_absorbing(delta: float) -> void :
	if _absorbing.is_empty():
		return
	var i: = _absorbing.size() - 1
	while i >= 0:
		var a: Dictionary = _absorbing[i]
		var t: = _types[int(a.type)]
		var slot: = int(a.slot)
		var k: = minf(float(a.t) + delta / ABSORB_TIME, 1.0)
		a.t = k
		if k >= 1.0:
			_hide(t, slot)
			t.free_slots.append(slot)
			_absorbing.remove_at(i)
		else:
			var to: Variant = a.get("to")
			var target: Vector3 = (to as Node3D).position if to != null and is_instance_valid(to) else a.from
			var pos: = (a.from as Vector3).lerp(target, k * k)
			t.multimesh.set_instance_transform(slot, Transform3D(t.basis * (float(t.scales[slot]) * (1.0 - k * 0.8)), pos))
		i -= 1


func _hide(t: FoodType, slot: int) -> void :
	t.multimesh.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


func _add_type(entry: SpawnEntry, def: FoodDef, capacity: int) -> void :
	var t: = FoodType.new()
	t.def = def
	t.entry = entry
	t.radius = def.radius_at(player_radius)
	t.basis = _shape_basis(def.shape).scaled(Vector3.ONE * t.radius)
	t.positions.resize(capacity)
	t.values.resize(capacity)
	t.scales.resize(capacity)
	t.scales.fill(1.0)
	t.yaws.resize(capacity)
	t.expires_at.resize(capacity)
	t.alive.resize(capacity)
	for slot in range(capacity - 1, -1, -1):
		t.free_slots.append(slot)

	var mm: = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _shape_mesh(def.shape)
	mm.instance_count = capacity
	for slot in capacity:
		mm.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		mm.set_instance_color(slot, def.color.lerp(Color.WHITE, randf() * 0.15))
	t.multimesh = mm

	t.material = _material.duplicate() as ShaderMaterial
	t.material.set_shader_parameter(&"spin_speed", 0.0 if def.still else 1.0)
	t.material.set_shader_parameter(&"glow", def.glow + def.night_glow * darkness)
	var ok: bool = not edible.is_valid() or (edible.call(def) == true)
	t.material.set_shader_parameter(&"dim", 0.0 if ok else 1.0)
	var mmi: = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = t.material
	mmi.custom_aabb = AABB(Vector3(-5000, -50, -5000), Vector3(10000, 100, 10000))
	add_child(mmi)
	_type_index[def.id] = _types.size()
	_types.append(t)
	_update_max_radius()


func _update_max_radius() -> void :
	_max_food_radius = 0.0
	for t in _types:
		_max_food_radius = maxf(_max_food_radius, t.radius * t.max_scale)


func _transform(t: FoodType, slot: int, p: Vector2) -> Transform3D:
	var s: = float(t.scales[slot])
	var b: = t.basis if s == 1.0 else t.basis * s
	var yaw: = float(t.yaws[slot])
	if yaw != 0.0:
		b = Basis(Vector3.UP, yaw) * b

	var item_radius: = t.radius * s
	var y: = -0.12 * item_radius if grazing and item_radius > player_radius * GRAZE_RADII else 0.0
	return Transform3D(b, Vector3(p.x, _ground(p) + y, p.y))


func _ground(p: Vector2) -> float:
	return float(height_at.call(p)) if height_at.is_valid() else 0.0



func refresh_heights() -> void :
	for ti in _types.size():
		var t: = _types[ti]
		for slot in t.positions.size():
			if t.alive[slot] == 1 and not _spilling.has(ti * HANDLE_STRIDE + slot):
				t.multimesh.set_instance_transform(slot, _transform(t, slot, t.positions[slot]))



func set_darkness(amount: float) -> void :
	darkness = clampf(amount, 0.0, 1.0)
	for t in _types:
		if t.def.night_glow > 0.0:
			t.material.set_shader_parameter(&"glow", t.def.glow + t.def.night_glow * darkness)


static func _shape_mesh(shape: FoodDef.Shape) -> Mesh:
	match shape:
		FoodDef.Shape.FLAKE:
			var box: = BoxMesh.new()
			box.size = Vector3(1.7, 0.35, 1.0)
			return box
		FoodDef.Shape.CLUSTER:
			var lumpy: = SphereMesh.new()
			lumpy.radius = 1.0
			lumpy.height = 1.6
			lumpy.radial_segments = 5
			lumpy.rings = 3
			return lumpy
		FoodDef.Shape.MAT:

			var mat: = SphereMesh.new()
			mat.radius = 1.0
			mat.height = 2.0
			mat.radial_segments = 28
			mat.rings = 6
			return mat
		FoodDef.Shape.DISC:
			var disc: = CylinderMesh.new()
			disc.top_radius = 1.0
			disc.bottom_radius = 1.0
			disc.height = 0.3
			disc.radial_segments = 10
			disc.rings = 1
			return disc
		FoodDef.Shape.POD:
			var pod: = CapsuleMesh.new()
			pod.radius = 0.55
			pod.height = 2.0
			pod.radial_segments = 8
			pod.rings = 2
			return pod
		FoodDef.Shape.LEAF:

			var blade: = SphereMesh.new()
			blade.radius = 1.0
			blade.height = 2.0
			blade.radial_segments = 10
			blade.rings = 5
			return blade
		FoodDef.Shape.STAR:
			var star: = CylinderMesh.new()
			star.top_radius = 1.0
			star.bottom_radius = 0.6
			star.height = 0.4
			star.radial_segments = 5
			star.rings = 1
			return star
		FoodDef.Shape.CHUNK:



			var arrays: = PrimArrays.sphere(1.0, 2.0, 9, 5)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for i in verts.size():
				var v: = verts[i]
				verts[i] = v * (1.0 + 0.24 * sin(v.x * 3.1 + 0.7) * cos(v.z * 2.6 - 0.4) + 0.12 * sin(v.y * 4.0 + v.x * 2.0))
			arrays[Mesh.ARRAY_VERTEX] = verts
			var lump: = ArrayMesh.new()
			lump.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			return lump
		FoodDef.Shape.MUSHROOM:

			var cap: = PrimArrays.sphere(1.0, 1.1, 10, 4, true)
			var stem: = PrimArrays.cylinder(0.32, 0.42, 0.9, 8, 1)
			return PrimArrays.mesh(PrimArrays.merged([
				PrimArrays.transformed(stem, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, 0.0))), 
				PrimArrays.transformed(cap, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8, 0.0)))]))
		FoodDef.Shape.CONE:

			var arrays: = PrimArrays.cylinder(0.25, 0.75, 2.0, 8, 4)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for i in verts.size():
				var v: = verts[i]
				var ring: = 1.0 + 0.18 * absf(sin(v.y * 7.0))
				verts[i] = Vector3(v.x * ring, v.y + 1.0, v.z * ring)
			arrays[Mesh.ARRAY_VERTEX] = verts
			var scaled: = ArrayMesh.new()
			scaled.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			return scaled
	var orb: = SphereMesh.new()
	orb.radius = 1.0
	orb.height = 2.0
	orb.radial_segments = 8
	orb.rings = 4
	return orb


static func _shape_basis(shape: FoodDef.Shape) -> Basis:
	match shape:
		FoodDef.Shape.POD:
			return Basis(Vector3.RIGHT, PI / 2.0)
		FoodDef.Shape.LEAF:
			return Basis.from_scale(Vector3(0.45, 0.16, 1.0))
		FoodDef.Shape.MAT:
			return Basis.from_scale(Vector3(1.0, 0.1, 0.8))
		FoodDef.Shape.CHUNK:
			return Basis.from_scale(Vector3(1.0, 0.55, 0.8))
	return Basis.IDENTITY
