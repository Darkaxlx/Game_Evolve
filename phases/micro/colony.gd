class_name Colony
extends Node3D














const PUBLISH_INTERVAL: = 0.25
const NIBBLE_INTERVAL: = 0.35
const MATERIAL_KEY: = &"colony"
const FRY_MATERIAL_KEY: = &"school"
const FIGHT_SHARE: = 0.12
const FIGHT_INTERVAL: = 1.2

const FIGHT_MEMORY_MS: = 4000

var phase_def: MicroPhaseDef
var player: Organism
var food_field: FoodField

var creatures: CreatureField

var diet: StringName = Diet.GENERALIST

var count: = 0

var tissues: = false


var school_from: = -1

const FRY_RATIO: = 0.3
var _cells: Array[Organism] = []
var _variant: BodyVariant
var _colors: Array = []
var _source: ColonySource
var _publish_timer: = 0.0
var _nibble_timer: = 0.0
var _merged: = false
var _foe: Organism
var _foe_until: = 0
var _fight_timer: = 0.0



class ColonySource:
	extends RefCounted
	var colony: Colony

	func get_income_source_id() -> StringName:
		return &"colony"

	func get_offline_rates() -> Dictionary:
		var r: = colony.rate()
		return {&"biomass": r} if r > 0.0 else {}

	func credits_online() -> bool:
		return true


func _ready() -> void :
	_source = ColonySource.new()
	_source.colony = self
	OfflineProgress.register_source(_source)
	EventBus.bud_requested.connect(bud)
	if creatures != null:
		creatures.harmed.connect(_on_harmed)


func _exit_tree() -> void :
	OfflineProgress.unregister_source(_source)


func unlocked() -> bool:
	return Unlocks.is_revealed(&"panel_colony")


func cap() -> int:
	return int(Stats.get_value(&"helper_cap"))


func bud_cost() -> float:
	return ColonyMath.bud_cost(count, phase_def.bud_base_cost, phase_def.bud_cost_growth) * Stats.get_value(&"bud_cost_mult")


func can_bud() -> bool:
	return unlocked() and room() > 0 and Economy.can_afford({&"biomass": bud_cost()})



func schooling() -> bool:
	return school_from >= 0



func fry() -> int:
	return maxi(count - school_from, 0) if schooling() else 0



func room() -> int:
	return cap() - (fry() if schooling() else count)



func start_school() -> void :
	if schooling():
		return
	school_from = count
	_publish()



func rate_per_cell() -> float:
	var symbiosis: = ColonyMath.symbiosis_factor(Stats.get_value(&"symbiosis_share"), 
		Stats.get_value(&"biomass_gain_mult"))
	return ColonyMath.rate(1, player.size if player != null else 0.0, phase_def.colony_base_rate, 
		phase_def.colony_size_exponent, Stats.get_value(&"helper_rate_mult"), symbiosis)


func rate() -> float:
	return rate_per_cell() * count if unlocked() else 0.0


func bud() -> bool:
	if not can_bud() or not Economy.spend({&"biomass": bud_cost()}, &"bud"):
		return false
	count += 1
	GameState.add_lifetime(&"daughters_budded", 1.0)
	if schooling():
		var fish: = _spawn_cell()
		if fish != null:

			fish.set_plane_position(player.plane_position() + Vector2.from_angle(randf() * TAU) * player.radius * 1.2)
			fish.body.scale = Vector3.ONE * 0.01
			fish.create_tween().tween_property(fish.body, "scale", Vector3.ONE * fish.radius, 0.8)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_publish()
		EventBus.colony_changed.emit(count)
		EventBus.toast_requested.emit("A clutch hatches: a fry joins your school! (+%s Biomass/s)" % NumberFormatter.format(rate_per_cell()))
		SaveManager.request_save()
		return true
	if tissues:
		_publish()
		EventBus.colony_changed.emit(count)
		EventBus.toast_requested.emit("A new tissue grows! (+%s Biomass/s)" % NumberFormatter.format(rate_per_cell()))
		SaveManager.request_save()
		return true
	var cell: = _spawn_cell()
	if cell != null:

		cell.set_plane_position(player.plane_position() + Vector2.from_angle(randf() * TAU) * player.radius * 0.8)
		cell.body.scale = Vector3.ONE * 0.01
		cell.create_tween().tween_property(cell.body, "scale", Vector3.ONE * cell.radius, 0.6)\
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_publish()
	EventBus.colony_changed.emit(count)
	EventBus.toast_requested.emit("A daughter cell buds off! (+%s Biomass/s)" % NumberFormatter.format(rate_per_cell()))
	SaveManager.request_save()
	return true



func set_count(n: int) -> void :
	count = maxi(n, 0)
	sync_cells()
	_publish()
	EventBus.colony_changed.emit(count)



func set_look(variant: BodyVariant, colors: Array) -> void :
	_variant = variant
	_colors = colors
	for cell in _cells:
		(cell.body as CellBody).set_variant(variant)
		if colors.size() == 3:
			(cell.body as CellBody).set_colors(colors[0], colors[1], colors[2])



func shown() -> int:
	if schooling():
		return fry()
	return 0 if tissues else count


func sync_cells() -> void :
	if _merged:
		return
	var want: = shown()
	while _cells.size() < want:
		var cell: = _spawn_cell()
		if cell == null:
			break
	while _cells.size() > want:
		var cell: Organism = _cells.pop_back()
		cell.queue_free()
	_resize_cells()


func cells() -> Array[Organism]:
	return _cells


func shift_origin(delta: Vector2) -> void :
	for cell in _cells:
		cell.position -= Vector3(delta.x, 0.0, delta.y)




func merge_into(target: Node3D, duration: float, on_merge: Callable = Callable()) -> void :
	_merged = true
	var step: = duration / maxf(float(_cells.size()), 1.0)
	for i in _cells.size():
		var cell: = _cells[i]
		cell.frozen = true
		var tween: = cell.create_tween()
		tween.tween_interval(step * i)
		tween.tween_method( func(k: float) -> void :
			cell.position = cell.position.lerp(target.position, k * 0.35)
			cell.body.scale = Vector3.ONE * cell.radius * (1.0 - k * 0.85), 0.0, 1.0, maxf(step * 1.6, 0.4))
		tween.tween_callback( func() -> void :
			cell.visible = false
			if on_merge.is_valid():
				on_merge.call())




func become_tissues(target: Node3D, duration: float, on_merge: Callable = Callable()) -> void :
	if tissues:
		return
	tissues = true
	_publish()
	if duration <= 0.0 or _cells.is_empty():
		sync_cells()
		return
	merge_into(target, duration, on_merge)
	get_tree().create_timer(duration * 1.6 + 0.5).timeout.connect( func() -> void :
		_merged = false
		sync_cells())



func restore() -> void :
	_merged = false
	if tissues and not schooling():
		return
	for cell in _cells:
		cell.frozen = false
		cell.visible = true
		cell.body.scale = Vector3.ONE * cell.radius
		cell.set_plane_position(player.plane_position() + Vector2.from_angle(randf() * TAU) * player.radius * 2.0)
	_resize_cells()


func _process(delta: float) -> void :
	_publish_timer += delta
	if _publish_timer >= PUBLISH_INTERVAL:
		_publish_timer = 0.0
		_publish()
		_resize_cells()
	_nibble_timer += delta
	if _nibble_timer >= NIBBLE_INTERVAL and food_field != null and not _merged:
		_nibble_timer = 0.0
		for cell in _cells:
			if not cell.frozen:
				food_field.consume(cell.plane_position(), cell.radius * 1.1, [], cell, _nibbles)
	_fight_timer += delta
	if _fight_timer >= FIGHT_INTERVAL and not _merged:
		_fight_timer = 0.0
		_nip()



func foe() -> Organism:
	if _foe == null or not is_instance_valid(_foe) or Time.get_ticks_msec() > _foe_until:
		return null
	if creatures == null or not creatures.is_live(_foe) or _foe.hp <= 0.0:
		return null
	return _foe


func _on_harmed(c: Organism) -> void :
	_foe = c
	_foe_until = Time.get_ticks_msec() + FIGHT_MEMORY_MS



func _nip() -> void :
	var c: = foe()
	if c == null:
		return
	var damage: = hit_damage()
	if damage <= 0.0:
		return
	for cell in _cells:
		if cell.frozen or not is_instance_valid(c):
			continue
		if cell.plane_position().distance_to(c.plane_position()) <= (cell.radius + c.radius) * 1.15:
			if creatures.helper_hit(c, damage, cell.plane_position()):
				return



func hit_damage() -> float:
	if player == null:
		return 0.0
	var best: = 0.0
	for kind in [PartDef.Weapon.BITE, PartDef.Weapon.RAM, PartDef.Weapon.PIERCE, PartDef.Weapon.ZAP]:
		best = maxf(best, player.stat(PartDef.damage_stat(kind)))
	return FIGHT_SHARE * best * player.size * player.stat(&"weapon_damage_mult")




func _nibbles(def: FoodDef) -> bool:
	return def.apply_multipliers and not def.has_tag(&"prey") and Diet.digests(diet, def.tags)


func _publish() -> void :
	GameState.set_phase_value(&"colony_size", count)
	GameState.set_phase_value(&"colony_tissues", 1.0 if tissues else 0.0)
	GameState.set_phase_value(&"school_size", fry())
	GameState.set_phase_value(&"colony_school", 1.0 if schooling() else 0.0)
	GameState.set_phase_value(&"colony_cap", cap())
	GameState.set_phase_value(&"colony_rate", rate())
	GameState.set_phase_value(&"bud_cost", bud_cost())


func _spawn_cell() -> Organism:
	if player == null:
		return null
	var cell: = Organism.new()
	cell.name = ("Fry%d" if schooling() else "Daughter%d") % _cells.size()
	var r: = player.radius * _ratio()
	cell.radius = r
	cell.size = player.size * _ratio() * _ratio()

	var leader: = player
	cell.stat_source = func(stat: StringName) -> float:
		var v: = Stats.get_value(stat)
		if stat == &"move_speed" or stat == &"thrust":
			return v * 1.15 * leader.radius / maxf(cell.radius, 0.001)
		return v
	add_child(cell)
	var body: = CellBody.new()
	cell.add_child(body)
	var colors: Array = _colors if _colors.size() == 3 else [Color(0.08, 0.45, 0.42), Color(0.55, 1.0, 0.85), Color(0.4, 1.0, 0.9)]
	body.setup(colors[0], colors[1], colors[2], not schooling(), FRY_MATERIAL_KEY if schooling() else MATERIAL_KEY)
	if _variant != null:
		body.set_variant(_variant)
	if schooling():

		body.set_tissue(1.0)
		body.bend_species(CellBody.BEND_SHARE * 0.5, CellBody.BEND_WAVES, CellBody.BEND_RATE * 2.0)
	body.scale = Vector3.ONE * r
	cell.body = body
	var brain: = HelperBrain.new()
	brain.leader = player
	brain.food = food_field
	brain.fight = foe
	cell.set_brain(brain)
	cell.set_plane_position(player.plane_position() + Vector2.from_angle(randf() * TAU) * player.radius * randf_range(2.0, 4.0))
	_cells.append(cell)
	return cell



func _resize_cells() -> void :
	if player == null or _merged:
		return
	var r: = player.radius * _ratio()
	for cell in _cells:
		if not is_equal_approx(cell.radius, r):
			cell.radius = r
			cell.size = player.size * _ratio() * _ratio()
			cell.body.scale = Vector3.ONE * r



func _ratio() -> float:
	return FRY_RATIO if schooling() else phase_def.daughter_radius_ratio
