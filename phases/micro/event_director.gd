class_name EventDirector
extends Node3D






















signal player_hurt(damage: float)

signal raft_cleared(event_id: StringName)

const BLOOM_SHADER: = preload("res://phases/micro/shaders/bloom_ring.gdshader")
const MUTAGEN_SHADER: = preload("res://phases/micro/shaders/mutagen.gdshader")
const HEAT_SHADER: = preload("res://phases/micro/shaders/heat_ring.gdshader")
const SHAFT_SHADER: = preload("res://phases/micro/shaders/light_shaft.gdshader")
const POOL_SHADER: = preload("res://phases/micro/shaders/sun_pool.gdshader")
const DISTANT_SHADER: = preload("res://phases/micro/shaders/membrane_distant.gdshader")

const SUN_RAYS: = 7

const CARCASS_GIANT: = 3.0
const CARCASS_COLOR: = Color(1.0, 0.35, 0.3)
const SUN_COLOR: = Color(1.0, 0.92, 0.6)
const RAFT_COLOR: = Color(0.55, 0.85, 0.35)


const RAFT_FROND_RADII: = Vector2(2.6, 4.0)
const RAFT_PATROL: = 12.0

const SUN_REGROW: = 6.0
const SUN_SOURCE: = &"event:sunbeam"
const MUTAGEN_FLEE_RADII: = 7.0
const MUTAGEN_BURST: = 3.0
const MUTAGEN_REST: = 1.5
const HEAT_FLASH: = 0.45

var player: Organism
var food_field: FoodField
var creatures: CreatureField
var plants: PlantField
var tier: TierDef
var zones: ZoneMap


var forage_rate: Callable

var paused: = false

var bloom_active: = false
var bloom_center: = Vector2.ZERO
var bloom_radius: = 0.0

var bloom_eaten: = 0

var _defs: Dictionary = {}
var _timers: Dictionary = {}
var _bloom_left: = 0.0
var _bloom_marker: MeshInstance3D
var _mutagens: Array[Node3D] = []
var _bursts: Array[Dictionary] = []
var _mutant: Organism
var _carcass: Dictionary = {}
var _sunbeam: Dictionary = {}
var _raft: Dictionary = {}


func _ready() -> void :
	for def: EventDef in ContentDB.for_phase(&"EventDef", &"micro"):
		_defs[def.id] = def
		_timers[def.id] = randf_range(def.interval_min, def.interval_max) * 0.5


func tier_index() -> int:
	return tier.index if tier != null else 1


func in_bloom(p: Vector2) -> bool:
	return bloom_active and p.distance_to(bloom_center) <= bloom_radius


func nearest_mutagen(at: Vector2, radius: float) -> Node3D:
	var best: Node3D = null
	var best_d: = radius
	for m in _mutagens:
		var d: = Vector2(m.position.x, m.position.z).distance_to(at)
		if d < best_d:
			best_d = d
			best = m
	return best



func collect_mutagens(collector: Organism, margin: float) -> float:
	var dna: = 0.0
	var def: EventDef = _defs.get(&"mutagen")
	for i in range(_mutagens.size() - 1, -1, -1):
		var m: = _mutagens[i]
		if collector.touches(Vector2(m.position.x, m.position.z), margin + float(m.get_meta(&"radius"))):
			dna += (def.value if def != null else 5.0) * tier_index()
			_mutagens.remove_at(i)
			m.queue_free()
	return dna



func trigger(id: StringName) -> void :
	var def: EventDef = _defs.get(id)
	if def == null or player == null:
		return
	match id:
		&"nutrient_bloom":
			_start_bloom(def)
		&"mutagen":
			_spawn_mutagen(def)
		&"heat_burst":
			_spawn_heat_burst(def)
		&"mutant":
			_spawn_mutant(def)
		&"carcass_fall":
			_start_carcass(def)
		&"sunbeam":
			_start_sunbeam(def)
		&"kelp_raft", &"seagrass_meadow":
			_start_raft(def)


func shift_origin(delta: Vector2) -> void :
	var d3: = Vector3(delta.x, 0.0, delta.y)
	bloom_center -= delta
	if _bloom_marker != null:
		_bloom_marker.position -= d3
	for m in _mutagens:
		m.position -= d3
	for b in _bursts:
		b.center = (b.center as Vector2) - delta
		(b.node as Node3D).position -= d3
	if not _carcass.is_empty():
		(_carcass.marker as Node3D).position -= d3
	if not _sunbeam.is_empty():
		_sunbeam.center = (_sunbeam.center as Vector2) - delta
		(_sunbeam.node as Node3D).position -= d3
	if not _raft.is_empty():
		_raft.center = (_raft.center as Vector2) - delta
		(_raft.marker as Node3D).position -= d3


func _process(delta: float) -> void :
	if player == null:
		return
	if not paused:
		var rate: = Stats.get_value(&"event_rate_mult")
		for id in _defs:
			var def: EventDef = _defs[id]
			if tier_index() < def.min_tier or not _in_zone(def):
				continue
			_timers[id] = float(_timers[id]) - delta * (rate if def.damage_fraction <= 0.0 else 1.0)
			if float(_timers[id]) <= 0.0:
				_timers[id] = randf_range(def.interval_min, def.interval_max)
				trigger(id)
	if bloom_active:
		_bloom_left -= delta
		if _bloom_left <= 0.0:
			_end_bloom()
	_update_mutagens(delta)
	_update_bursts(delta)
	_update_carcass(delta)
	_update_sunbeam(delta)
	_update_raft(delta)


func _in_zone(def: EventDef) -> bool:
	return def.zone == &"" or (zones != null and zones.is_in(player.plane_position(), def.zone))






func _spawn_heat_burst(def: EventDef) -> void :
	var r: = player.radius
	var radius: = def.radius_radii * r
	var ahead: = player.plane_position() + player.velocity * 0.8
	var center: = ahead + Vector2.from_angle(randf() * TAU) * randf() * radius * 1.2
	if def.zone != &"" and zones != null and not zones.is_in(center, def.zone):
		center = player.plane_position()
	var node: = MeshInstance3D.new()
	var plane: = PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	node.mesh = plane
	var mat: = ShaderMaterial.new()
	mat.shader = HEAT_SHADER
	node.material_override = mat
	node.position = Vector3(center.x, -0.03 * r, center.y)
	add_child(node)
	_bursts.append({"node": node, "material": mat, "center": center, "radius": radius, "t": 0.0, 
		"duration": def.duration, "damage": def.damage_fraction, "done": false})


func _update_bursts(delta: float) -> void :
	for i in range(_bursts.size() - 1, -1, -1):
		var b: Dictionary = _bursts[i]
		b.t = float(b.t) + delta
		var mat: ShaderMaterial = b.material
		var duration: = float(b.duration)
		if float(b.t) < duration:
			mat.set_shader_parameter(&"progress", float(b.t) / duration)
			continue
		if not b.get("done", false):
			b.done = true
			if player.is_targetable() and player.touches(b.center, float(b.radius)):
				player_hurt.emit(float(b.damage) * player.max_hp)
		var k: = (float(b.t) - duration) / HEAT_FLASH
		mat.set_shader_parameter(&"progress", 1.0)
		mat.set_shader_parameter(&"burst", 1.0 - k)
		if k >= 1.0:
			(b.node as Node3D).queue_free()
			_bursts.remove_at(i)




func _start_bloom(def: EventDef) -> void :
	if bloom_active:
		return
	var plants: Array[SpawnEntry] = []
	for entry in tier.food_spawns:
		if entry != null and entry.food != null and entry.food.has_tag(&"plant"):
			plants.append(entry)
	if plants.is_empty():
		return
	var r: = player.radius
	bloom_radius = def.radius_radii * r
	bloom_center = player.plane_position() + Vector2.from_angle(randf() * TAU) * randf_range(18.0, 25.0) * r
	bloom_active = true
	bloom_eaten = 0
	_bloom_left = def.duration

	var total: = 0.0
	for e in plants:
		total += e.density
	for i in def.count:
		var pick: = randf() * total
		var chosen: = plants[0]
		for e in plants:
			pick -= e.density
			if pick <= 0.0:
				chosen = e
				break
		var p: = bloom_center + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * bloom_radius
		food_field.drop(chosen.food, p, -1.0, def.duration + 2.0)
	_scatter_treasure(def, bloom_center, bloom_radius)
	_bloom_marker = MeshInstance3D.new()
	var quad: = PlaneMesh.new()
	quad.size = Vector2.ONE * bloom_radius * 2.2
	_bloom_marker.mesh = quad
	var mat: = ShaderMaterial.new()
	mat.shader = BLOOM_SHADER
	_bloom_marker.material_override = mat
	_bloom_marker.position = Vector3(bloom_center.x, -0.3 * r, bloom_center.y)
	_bloom_marker.set_meta(&"marker_kind", &"bloom")
	_bloom_marker.add_to_group(&"hud_marker")
	add_child(_bloom_marker)
	if not def.toast.is_empty():
		EventBus.toast_requested.emit(tr(def.toast))
	EventBus.bloom_started.emit(_bloom_marker.position)


func _end_bloom() -> void :
	bloom_active = false
	GameState.max_lifetime(&"bloom_best", bloom_eaten)
	EventBus.bloom_ended.emit(bloom_eaten)
	if _bloom_marker != null:
		_bloom_marker.queue_free()
		_bloom_marker = null




func _spawn_mutagen(def: EventDef) -> void :
	var r: = player.radius
	var m: = Node3D.new()
	var size: = r * 0.38
	var shell: = MeshInstance3D.new()
	var sphere: = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	shell.mesh = sphere
	var mat: = ShaderMaterial.new()
	mat.shader = MUTAGEN_SHADER
	shell.material_override = mat
	shell.scale = Vector3.ONE * size
	m.add_child(shell)
	var core: = MeshInstance3D.new()
	var core_mesh: = SphereMesh.new()
	core_mesh.radius = 0.45
	core_mesh.height = 0.9
	core.mesh = core_mesh
	var core_mat: = StandardMaterial3D.new()
	core_mat.albedo_color = Color(1, 1, 1)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1, 1, 1)
	core_mat.emission_energy_multiplier = 1.5
	core.material_override = core_mat
	core.scale = Vector3.ONE * size
	m.add_child(core)
	var p: = player.plane_position() + Vector2.from_angle(randf() * TAU) * randf_range(14.0, 24.0) * r
	m.position = Vector3(p.x, 0.0, p.y)
	m.set_meta(&"radius", size)
	m.set_meta(&"life", def.duration)
	m.set_meta(&"burst", 0.0)
	m.set_meta(&"rest", 0.0)
	m.set_meta(&"velocity", Vector2.ZERO)
	m.set_meta(&"marker_kind", &"mutagen")
	m.add_to_group(&"hud_marker")
	add_child(m)
	_mutagens.append(m)



func _update_mutagens(delta: float) -> void :
	var pp: = player.plane_position()
	var player_speed: = player.stat(&"move_speed") * player.radius
	for i in range(_mutagens.size() - 1, -1, -1):
		var m: = _mutagens[i]
		var life: = float(m.get_meta(&"life")) - delta
		m.set_meta(&"life", life)
		if life <= 0.0:
			_mutagens.remove_at(i)
			m.queue_free()
			continue
		var p: = Vector2(m.position.x, m.position.z)
		var vel: Vector2 = m.get_meta(&"velocity")
		var burst: = float(m.get_meta(&"burst")) - delta
		var rest: = float(m.get_meta(&"rest")) - delta
		var away: = p - pp
		if burst <= 0.0 and rest <= 0.0 and away.length() < MUTAGEN_FLEE_RADII * player.radius:
			burst = MUTAGEN_BURST
			vel = away.normalized().rotated(randf_range(-0.6, 0.6)) * player_speed * 1.1
		if burst > 0.0 and burst - delta <= 0.0:
			rest = MUTAGEN_REST
		if burst <= 0.0:
			vel *= exp(-3.0 * delta)
		p += vel * delta
		m.position = Vector3(p.x, sin(Time.get_ticks_msec() * 0.004 + i) * player.radius * 0.1, p.y)
		m.set_meta(&"velocity", vel)
		m.set_meta(&"burst", burst)
		m.set_meta(&"rest", rest)

		m.scale = Vector3.ONE * clampf(life / 3.0, 0.05, 1.0)





func _spawn_mutant(def: EventDef) -> void :
	if creatures == null or (is_instance_valid(_mutant) and _mutant.has_meta(&"elite")):
		return
	var hunters: Array = []
	for c: CreatureDef in EcosystemPlanner.plane_pool(ContentDB.for_phase(&"CreatureDef", &"micro"), tier_index()):
		if c.role == CreatureDef.Role.PREDATOR and c.bite_per_size > 0.0 and not c.passive:
			hunters.append(c)
	var lo: = player.size * 0.9
	var hi: = player.size * 1.4
	var pick: Dictionary = EcosystemPlanner.pick(hunters, lo, hi, true)
	if pick.is_empty():

		var best: CreatureDef = null
		var best_gap: = INF
		for c: CreatureDef in hunters:
			var gap: = maxf(log(lo / c.size_max), log(c.size_min / hi))
			if gap < best_gap:
				best_gap = gap
				best = c
		if best == null:
			return
		pick = {"def": best, "size": sqrt(lo * hi)}
	var creature: CreatureDef = pick.def
	var r: = player.radius
	var p: = player.plane_position() + Vector2.from_angle(randf() * TAU) * randf_range(16.0, 20.0) * r
	_mutant = creatures.spawn_elite(creature, float(pick.size), p, def.duration)
	EventBus.toast_requested.emit(tr(def.toast) % creature.get_title() if def.toast.contains("%s") else tr(def.toast))
	EventBus.world_event.emit(def.id, _mutant.position)






func _start_carcass(def: EventDef) -> void :
	if not _carcass.is_empty() or food_field == null:
		return
	var carrion: = ContentDB.get_def(&"FoodDef", &"carrion") as FoodDef

	if carrion != null and food_field.edible.is_valid() and not (food_field.edible.call(carrion) == true):
		var raft: EventDef = _defs.get(&"kelp_raft")
		if raft != null and tier_index() >= raft.min_tier:
			_start_raft(raft)
		return
	var fragment: = ContentDB.get_def(&"FoodDef", &"gene_fragment") as FoodDef
	var pick: = _giant()
	if carrion == null or pick.is_empty():
		return
	var giant: CreatureDef = pick.def
	var r: = player.radius
	var radius: = def.radius_radii * r
	var center: = player.plane_position() + Vector2.from_angle(randf() * TAU) * randf_range(15.0, 20.0) * r
	var total: = giant.biomass_value(player.size * CARCASS_GIANT) * def.value
	for i in def.count:
		var at: = center + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * radius
		food_field.drop(carrion, at, total / def.count, def.duration, randf_range(1.0, 1.8), randf() * TAU)
	if fragment != null:
		for i in 2:
			food_field.drop(fragment, center + Vector2.from_angle(randf() * TAU) * randf() * radius * 0.6, -1.0, def.duration)
	var marker: = _ring(center, radius * 1.1, CARCASS_COLOR, &"carcass")
	var body: = _carcass_body(giant, player.size * CARCASS_GIANT)
	marker.add_child(body)
	_carcass = {"marker": marker, "left": def.duration, "duration": def.duration, "body": body}
	if creatures != null:
		creatures.attract(center, r * 30.0, &"meat")
	EventBus.toast_requested.emit(tr(def.toast) % giant.get_title() if def.toast.contains("%s") else tr(def.toast))
	EventBus.world_event.emit(def.id, marker.position)


func _update_carcass(delta: float) -> void :
	if _carcass.is_empty():
		return
	_carcass.left = float(_carcass.left) - delta

	var k: = clampf(float(_carcass.left) / float(_carcass.duration), 0.0, 1.0)
	var body: MeshInstance3D = _carcass.body
	(body.material_override as ShaderMaterial).set_shader_parameter(&"fade", minf(k * 1.4, 1.0) * 0.8)
	if float(_carcass.left) <= 0.0:
		(_carcass.marker as Node3D).queue_free()
		_carcass = {}






func _start_sunbeam(def: EventDef) -> void :
	if not _sunbeam.is_empty():
		return
	var r: = player.radius
	var radius: = def.radius_radii * r
	var center: = player.plane_position() + Vector2.from_angle(randf() * TAU) * randf_range(12.0, 18.0) * r
	var node: = Node3D.new()
	node.set_meta(&"marker_kind", &"sunbeam")
	node.add_to_group(&"hud_marker")
	add_child(node)

	var rays: Array[MeshInstance3D] = []
	var ray_mat: = ShaderMaterial.new()
	ray_mat.shader = SHAFT_SHADER
	ray_mat.set_shader_parameter(&"color", SUN_COLOR)
	ray_mat.set_shader_parameter(&"fade", 0.0)
	for i in SUN_RAYS:
		var ray: = MeshInstance3D.new()
		var quad: = QuadMesh.new()
		quad.size = Vector2(randf_range(1.0, 2.2) * r, randf_range(18.0, 26.0) * r)
		ray.mesh = quad
		var mat: = ray_mat.duplicate() as ShaderMaterial
		mat.set_shader_parameter(&"phase", randf() * TAU)
		ray.material_override = mat
		var at: = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * radius * 0.8
		ray.position = Vector3(at.x, quad.size.y * 0.5, at.y)
		node.add_child(ray)
		rays.append(ray)
	var pool: = MeshInstance3D.new()
	var plane: = PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	pool.mesh = plane
	var pool_mat: = ShaderMaterial.new()
	pool_mat.shader = POOL_SHADER
	pool_mat.set_shader_parameter(&"color", SUN_COLOR)
	pool_mat.set_shader_parameter(&"strength", 0.0)
	pool.material_override = pool_mat
	pool.position = Vector3(0.0, -0.3 * r, 0.0)
	node.add_child(pool)
	node.position = Vector3(center.x, 0.0, center.y)
	_scatter_treasure(def, center, radius * 0.85)
	_sunbeam = {"center": center, "velocity": Vector2.from_angle(randf() * TAU) * 0.3 * r, "radius": radius, 
		"left": def.duration, "duration": def.duration, "node": node, "rays": rays, "pool": pool_mat, 
		"mult": def.value, "inside": false}
	if not def.toast.is_empty():
		EventBus.toast_requested.emit(tr(def.toast))
	EventBus.world_event.emit(def.id, node.position)


func in_sunbeam(p: Vector2) -> bool:
	return not _sunbeam.is_empty() and p.distance_to(_sunbeam.center) <= float(_sunbeam.radius)



func sunbeam_mult() -> float:
	return float(_sunbeam.mult) if not _sunbeam.is_empty() else 1.0



func sunbeam_area() -> Dictionary:
	if _sunbeam.is_empty() or float(_sunbeam.left) <= 0.0:
		return {}
	return {"center": _sunbeam.center, "radius": _sunbeam.radius}


func _update_sunbeam(delta: float) -> void :
	if _sunbeam.is_empty():
		return
	_sunbeam.left = float(_sunbeam.left) - delta
	var left: = float(_sunbeam.left)
	var center: Vector2 = (_sunbeam.center as Vector2) + (_sunbeam.velocity as Vector2) * delta
	_sunbeam.center = center
	(_sunbeam.node as Node3D).position = Vector3(center.x, 0.0, center.y)

	var k: = clampf(minf((float(_sunbeam.duration) - left) / 2.0, left / 3.0), 0.0, 1.0)
	var cam: = get_viewport().get_camera_3d()
	for ray: MeshInstance3D in _sunbeam.rays:
		(ray.material_override as ShaderMaterial).set_shader_parameter(&"fade", k)
		if cam != null:
			var to: = cam.global_position - ray.global_position
			ray.rotation.y = atan2(to.x, to.z)
	(_sunbeam.pool as ShaderMaterial).set_shader_parameter(&"strength", 0.32 * k)
	var inside: = left > 0.0 and in_sunbeam(player.plane_position())
	if inside != (_sunbeam.get("inside", false) == true):
		_sunbeam.inside = inside
		if inside:
			Stats.set_source(SUN_SOURCE, [{"stat": &"chloroplast_mult", "op": StatModifierEffect.Op.MULT, 
				"value": float(_sunbeam.mult)}])
		else:
			Stats.remove_source(SUN_SOURCE)
	if inside:
		GameState.add_lifetime(&"sunbeam_seconds", delta)
	if plants != null:
		plants.boost_at = center
		plants.boost_radius = float(_sunbeam.radius) if left > 0.0 else 0.0
		plants.boost_mult = SUN_REGROW
	if left <= 0.0:
		Stats.remove_source(SUN_SOURCE)
		(_sunbeam.node as Node3D).queue_free()
		_sunbeam = {}












func _start_raft(def: EventDef) -> void :
	var frond: = def.treasure if def.treasure != null else ContentDB.get_def(&"FoodDef", &"raft_kelp") as FoodDef
	if not _raft.is_empty() or food_field == null or frond == null:
		return
	var meadow: = def.treasure != null
	var at_zone: = Vector2.INF
	if meadow:

		if zones == null or (food_field.edible.is_valid() and not (food_field.edible.call(frond) == true)):
			return
		var r0: = player.radius

		var near: = zones.nearest_point(player.plane_position(), MicroPhase.SHORE_ZONE, r0 * 500.0, r0 * 8.0)
		if near == Vector2.INF:
			return
		at_zone = zones.sample_in_zone(near, 0.0, r0 * 8.0, MicroPhase.SHORE_ZONE)
		if at_zone == Vector2.INF:
			at_zone = near
	var total: = def.value * float(forage_rate.call()) if forage_rate.is_valid() else 0.0
	if total <= 0.0:
		var pick: = _giant()
		if pick.is_empty():
			return
		total = (pick.def as CreatureDef).biomass_value(player.size * CARCASS_GIANT)
	var r: = player.radius
	var radius: = def.radius_radii * r
	var center: = at_zone if meadow else player.plane_position() + Vector2.from_angle(randf() * TAU) * randf_range(14.0, 18.0) * r
	var fronds: = 0
	for i in def.count:

		var at: = center + Vector2.from_angle(TAU * (i + randf() * 0.5) / def.count) * radius * randf_range(0.35, 0.75)
		if food_field.drop(frond, at, total / def.count, def.duration, randf_range(RAFT_FROND_RADII.x, RAFT_FROND_RADII.y)
				/ maxf(frond.size_ratio, 0.01), randf() * TAU):
			fronds += 1
	var marker: = _ring(center, radius * 1.15, RAFT_COLOR, &"raft")
	_raft = {"marker": marker, "center": center, "radius": radius, "left": def.duration, "patrol": 0.0 if not meadow else INF, 
		"fronds": fronds, "id": def.id}
	if not def.toast.is_empty():
		EventBus.toast_requested.emit(tr(def.toast))
	EventBus.world_event.emit(def.id, marker.position)


func _update_raft(delta: float) -> void :
	if _raft.is_empty():
		return
	_raft.left = float(_raft.left) - delta
	_raft.patrol = float(_raft.patrol) - delta
	if float(_raft.patrol) <= 0.0 and creatures != null:
		_raft.patrol = RAFT_PATROL
		creatures.attract(_raft.center, player.radius * 30.0, &"meat")
	if float(_raft.left) <= 0.0:
		(_raft.marker as Node3D).queue_free()
		_raft = {}



func frond_eaten() -> void :
	if _raft.is_empty() or int(_raft.fronds) <= 0:
		return
	_raft.fronds = int(_raft.fronds) - 1
	if int(_raft.fronds) == 0:
		raft_cleared.emit(StringName(_raft.id))



func raft_area() -> Dictionary:
	if _raft.is_empty():
		return {}
	return {"center": _raft.center, "radius": _raft.radius}




func _giant() -> Dictionary:
	var pool: = EcosystemPlanner.plane_pool(ContentDB.for_phase(&"CreatureDef", &"micro"), tier_index() + 2)
	return EcosystemPlanner.pick(pool, player.size * CARCASS_GIANT, player.size * 5.0, true)



func _carcass_body(giant: CreatureDef, size: float) -> MeshInstance3D:
	var variant: = BodyLibrary.get_variant(giant, BodyLibrary.random_index(giant))
	var mat: = ShaderMaterial.new()
	mat.shader = DISTANT_SHADER
	mat.set_shader_parameter(&"body_color", giant.body_color.darkened(0.3))
	mat.set_shader_parameter(&"inner_color", giant.inner_color.darkened(0.2))
	mat.set_shader_parameter(&"haze_color", Color(0.12, 0.05, 0.04))
	mat.set_shader_parameter(&"seed", randf() * 100.0)
	mat.set_shader_parameter(&"fade", 0.8)
	mat.set_shader_parameter(&"clarity", 0.5)
	var body: = MeshInstance3D.new()
	body.mesh = variant.mesh
	body.material_override = mat
	var r: = MicroRules.radius_for_size(size)

	body.scale = Vector3.ONE * r
	body.position = Vector3(0.0, 0.1 * player.radius, 0.0)
	body.rotation.y = randf() * TAU
	return body



func _scatter_treasure(def: EventDef, center: Vector2, radius: float) -> void :
	if def.treasure == null or food_field == null:
		return
	for i in def.treasure_count:
		var p: = center + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * radius
		food_field.drop(def.treasure, p, -1.0, def.duration + 2.0, randf_range(0.85, 1.2), randf() * TAU)



func _ring(center: Vector2, radius: float, color: Color, kind: StringName) -> MeshInstance3D:
	var marker: = MeshInstance3D.new()
	var quad: = PlaneMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	marker.mesh = quad
	var mat: = ShaderMaterial.new()
	mat.shader = BLOOM_SHADER
	mat.set_shader_parameter(&"color", Vector3(color.r, color.g, color.b))
	marker.material_override = mat
	marker.position = Vector3(center.x, -0.3 * player.radius, center.y)
	marker.set_meta(&"marker_kind", kind)
	marker.add_to_group(&"hud_marker")
	add_child(marker)
	return marker
