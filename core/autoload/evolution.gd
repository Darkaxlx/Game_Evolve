extends Node





const SAVE_KEY: = &"evolution"
const SWAP_COOLDOWN: = 5.0

var loadout: = PartLoadout.new()
var swap_cooldown: = 0.0


var copies_provider: Callable



class GeneratorSource:
	extends RefCounted
	var part: PartDef
	var effect: GeneratorEffect
	var evolution: Node

	func get_income_source_id() -> StringName:
		return StringName("gen:" + String(part.id))



	func get_online_rates() -> Dictionary:
		return effect.by_light(evolution.generator_rates(part, effect), GameState.get_phase_value_or(&"daylight", 1.0))

	func get_offline_rates() -> Dictionary:
		return effect.by_light(evolution.generator_rates(part, effect), GameState.get_phase_value_or(&"daylight_avg", 1.0))

	func credits_online() -> bool:
		return true


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveManager.register(SAVE_KEY, self)
	EventBus.sockets_changed.connect(apply)
	EventBus.phase_changed.connect( func(_from: StringName, _to: StringName) -> void : apply())
	for part: PartDef in ContentDB.get_all(&"PartDef"):
		for effect in part.effects:
			if effect is GeneratorEffect:
				var source: = GeneratorSource.new()
				source.part = part
				source.effect = effect
				source.evolution = self
				OfflineProgress.register_source(source)


func _process(delta: float) -> void :
	swap_cooldown = maxf(swap_cooldown - delta, 0.0)


func get_part(id: StringName) -> PartDef:
	return ContentDB.get_def(&"PartDef", id) as PartDef


func is_revealed(id: StringName) -> bool:
	return Unlocks.is_revealed(StringName("part:" + String(id))) or loadout.is_unlocked(id)


func available_sockets() -> Array[StringName]:
	return Sockets.available(int(GameState.get_phase_value(&"external_sockets")), 
		int(GameState.get_phase_value(&"internal_slots")))


func copies() -> Dictionary:
	if copies_provider.is_valid():
		return copies_provider.call()
	return loadout.copies(available_sockets())


func count_placed(id: StringName) -> int:
	if copies_provider.is_valid():
		return int((copies_provider.call() as Dictionary).get(id, 0))
	return loadout.count_placed(id, available_sockets())




func can_unlock(id: StringName) -> bool:
	var part: = get_part(id)
	return part != null and is_revealed(id) and not loadout.is_unlocked(id)\
	and Economy.can_afford({&"dna": part.unlock_cost})



func unlock(id: StringName) -> bool:
	if not can_unlock(id):
		return false
	var part: = get_part(id)
	if not Economy.spend({&"dna": part.unlock_cost}, StringName("unlock:" + String(id))):
		return false
	loadout.unlock(id)
	_auto_place(part)
	_changed()
	return true


func level_up_cost(id: StringName) -> float:
	var part: = get_part(id)
	return part.level_cost(loadout.level_of(id)) if part != null else INF




func max_level_of(part: PartDef) -> int:
	if part == null:
		return 0

	var fossil: = FOSSIL_LEVELS if GameState.has_flag(fossil_flag(part.id)) else 0
	return part.max_level + maxi(int(Stats.get_value(&"part_level_bonus")), 0) + fossil



const FOSSIL_LEVELS: = 2


static func fossil_flag(id: StringName) -> StringName:
	return StringName("fossil:%s" % id)


func can_level_up(id: StringName) -> bool:
	var part: = get_part(id)
	return part != null and loadout.is_unlocked(id) and loadout.level_of(id) < max_level_of(part)\
	and Economy.can_afford({&"dna": level_up_cost(id)})


func level_up(id: StringName) -> bool:
	if not can_level_up(id):
		return false
	if not Economy.spend({&"dna": level_up_cost(id)}, StringName("level:" + String(id))):
		return false
	loadout.set_level(id, loadout.level_of(id) + 1)
	_changed()
	return true



func grant(id: StringName) -> void :
	var part: = get_part(id)
	if part == null:
		return
	loadout.unlock(id)
	_auto_place(part)
	_changed()




func place(socket: StringName, id: StringName) -> bool:
	if not loadout.place(socket, get_part(id), available_sockets()):
		return false
	_changed()
	return true


func remove(socket: StringName) -> void :
	loadout.remove(socket)
	_changed()




func swap_layout(force: bool = false) -> bool:
	if swap_cooldown > 0.0 and not force:
		return false
	loadout.swap()
	swap_cooldown = SWAP_COOLDOWN
	_changed()
	EventBus.layout_swapped.emit(loadout.equipped)
	return true


func copy_layout_to_other() -> void :
	loadout.copy_to_other()
	SaveManager.request_save()




func set_body(plan: BodyPlan) -> Array[StringName]:
	loadout.body = plan
	var detached: = loadout.enforce_fits(get_part)
	if not detached.is_empty():
		var names: Array[String] = []
		for id in detached:
			names.append(get_part(id).get_title())
		EventBus.toast_requested.emit("Detached: %s (its socket now faces another way)" % ", ".join(names))
	apply()
	EventBus.body_changed.emit()
	SaveManager.request_save()
	return detached


func set_hue(hue: float) -> void :
	loadout.hue = fposmod(hue, 1.0)
	EventBus.parts_changed.emit()
	SaveManager.request_save()




func has_ability(ability: StringName) -> bool:
	var current: = copies()
	for id in current:
		var part: = get_part(id)
		if part != null and part.ability == ability:
			return true
	return false



func diet() -> StringName:
	return PartMath.diet(copies(), get_part)


func diet_label() -> String:
	return Diet.label(diet())



func mouth_tags() -> Array:
	return PartMath.mouth_tags(copies(), get_part)



func generator_rates(part: PartDef, effect: GeneratorEffect) -> Dictionary:
	if not ContentDB.is_active(part):
		return {}
	var placed: = count_placed(part.id)
	if placed <= 0:
		return {}
	var stat_value: = Stats.get_value(effect.mult_stat) if effect.mult_stat != &"" else 1.0
	var rate: = effect.rate(GameState.get_phase_value(&"size"), loadout.level_of(part.id), 
		PartMath.copy_factor(placed), stat_value)
	return {effect.resource: rate} if rate > 0.0 else {}




func apply() -> void :
	var current: = copies()
	for part: PartDef in ContentDB.get_all(&"PartDef"):
		var count: = int(current.get(part.id, 0)) if ContentDB.is_active(part) else 0
		var mods: = PartMath.stat_mods(part, loadout.level_of(part.id), count)
		Stats.set_source(StringName("part:" + String(part.id)), mods)
	EventBus.parts_changed.emit()


func _auto_place(part: PartDef) -> void :
	var socket: = loadout.first_free_socket(part, available_sockets())
	if socket != &"":
		loadout.place(socket, part, available_sockets())


func _changed() -> void :
	apply()
	SaveManager.request_save()


func save_data() -> Dictionary:
	return loadout.to_dict()


func load_data(d: Dictionary) -> void :
	loadout = PartLoadout.new()
	loadout.from_dict(d)
	loadout.enforce_fits(get_part)
	swap_cooldown = 0.0
	apply()
	EventBus.body_changed.emit()
