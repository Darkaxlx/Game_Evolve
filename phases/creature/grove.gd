class_name Grove
extends Node3D







const RING_RADII: = 7.0
const HEIGHT_RADII: = 5.0

var def: CreaturePhaseDef

var trees: Array[float] = []
var nest_at: = Vector2.ZERO
var player_radius: = 1.0

var height_at: Callable
var material: Material
var _source: = GroveSource.new()
var _nodes: Array[MeshInstance3D] = []
var _plant: PlantDef



class GroveSource:
	extends RefCounted
	var grove: Grove
	var mass: = 0.0

	func get_income_source_id() -> StringName:
		return &"grove"

	func get_online_rates() -> Dictionary:
		var r: = grove.rate_each(mass) * grove.grown()
		return {&"biomass": r} if r > 0.0 else {}

	func get_offline_rates() -> Dictionary:
		return get_online_rates()

	func credits_online() -> bool:
		return true


func _ready() -> void :
	_plant = ContentDB.get_def(&"PlantDef", &"tree_fern") as PlantDef
	_source.grove = self
	OfflineProgress.register_source(_source)


func _exit_tree() -> void :
	OfflineProgress.unregister_source(_source)


func cap() -> int:
	return def.grove_cap + int(Stats.get_value(&"grove_cap_bonus"))


func grown() -> int:
	var now: = Time.get_unix_time_from_system()
	return trees.filter( func(at: float) -> bool: return at <= now).size()



func rate_each(mass: float) -> float:
	return def.grove_rate_at(mass) * Stats.get_value(&"plant_mult")


func cost(mass: float) -> float:
	return def.grove_cost(mass, trees.size())


func can_plant(mass: float) -> bool:
	return trees.size() < cap() and Economy.can_afford({&"biomass": cost(mass)})



func plant(mass: float) -> bool:
	if not can_plant(mass) or not Economy.spend({&"biomass": cost(mass)}, &"grove"):
		return false
	trees.append(Time.get_unix_time_from_system() + def.grove_grow_seconds)
	GameState.add_lifetime(&"grove_planted", 1.0)
	refresh()
	return true



func next_grown_in() -> float:
	var now: = Time.get_unix_time_from_system()
	var soonest: = INF
	for at in trees:
		if at > now:
			soonest = minf(soonest, at)
	return soonest - now if soonest != INF else INF




func catch_up(mass: float, left_at: float) -> float:
	var now: = Time.get_unix_time_from_system()
	var earned: = 0.0
	for at in trees:
		if at > left_at and at <= now:
			earned += rate_each(mass) * minf(now - at, OfflineProgress.cap_seconds())
	if earned > 0.0:
		Economy.add(&"biomass", earned, &"grove")
	return earned



func set_mass(mass: float, radius: float) -> void :
	_source.mass = mass
	if not is_equal_approx(radius, player_radius):
		player_radius = radius
		refresh()



func refresh() -> void :
	while _nodes.size() < trees.size():
		var node: = MeshInstance3D.new()
		if _plant != null:
			node.mesh = LandFlora.look(_plant, _nodes.size() % LandFlora.VARIANTS).mesh
		node.material_override = material
		add_child(node)
		_nodes.append(node)
	while _nodes.size() > trees.size():
		_nodes.pop_back().queue_free()
	var now: = Time.get_unix_time_from_system()
	for i in _nodes.size():
		var angle: = TAU * float(i) / maxf(float(cap()), 1.0) + 0.4
		var at: = nest_at + Vector2.from_angle(angle) * player_radius * RING_RADII
		var grown_share: = clampf(1.0 - (trees[i] - now) / def.grove_grow_seconds, 0.15, 1.0)
		var node: = _nodes[i]
		node.scale = Vector3.ONE * player_radius * HEIGHT_RADII * grown_share
		node.position = Vector3(at.x, float(height_at.call(at)) if height_at.is_valid() else 0.0, at.y)
		node.rotation.y = angle * 3.0


func _process(_delta: float) -> void :

	if Engine.get_process_frames() % 20 == 0 and next_grown_in() != INF:
		refresh()


func to_save() -> Array:
	return trees.duplicate()


func from_save(saved: Array) -> void :
	trees.clear()
	for at in saved:
		trees.append(float(at))
	refresh()
