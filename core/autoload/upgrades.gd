extends Node





const SAVE_KEY: = &"upgrades"

var _levels: Dictionary = {}



class ProcessSource:
	extends RefCounted
	var def: UpgradeDef
	var effect: GeneratorEffect
	var upgrades: Node

	func get_income_source_id() -> StringName:
		return StringName("process:" + String(def.id))

	func get_online_rates() -> Dictionary:
		return upgrades.process_rates(def, effect)

	func get_offline_rates() -> Dictionary:
		var rates: Dictionary = upgrades.process_rates(def, effect)
		var eff: = Stats.get_value(def.offline_eff_stat) if def.offline_eff_stat != &"" else 1.0
		for res in rates:
			rates[res] = float(rates[res]) * clampf(eff, 0.0, 1.0)
		return rates

	func credits_online() -> bool:
		return true


func _ready() -> void :
	SaveManager.register(SAVE_KEY, self)

	EventBus.phase_changed.connect( func(_from: StringName, _to: StringName) -> void : reapply_all())
	for def: UpgradeDef in ContentDB.get_all(&"UpgradeDef"):
		for effect in def.effects:
			if effect is GeneratorEffect:
				var source: = ProcessSource.new()
				source.def = def
				source.effect = effect
				source.upgrades = self
				OfflineProgress.register_source(source)



func process_rates(def: UpgradeDef, effect: GeneratorEffect) -> Dictionary:
	var copies: = get_level(def.id)
	if copies <= 0 or not ContentDB.is_active(def):
		return {}
	var stat_value: = Stats.get_value(effect.mult_stat) if effect.mult_stat != &"" else 1.0
	var rate: = effect.rate(GameState.get_phase_value(&"size"), 1, float(copies), stat_value)
	return {effect.resource: rate} if rate > 0.0 else {}



func process_income(resource: StringName) -> float:
	var total: = 0.0
	for def: UpgradeDef in ContentDB.get_all(&"UpgradeDef"):
		for effect in def.effects:
			if effect is GeneratorEffect and (effect as GeneratorEffect).resource == resource:
				total += float(process_rates(def, effect).get(resource, 0.0))
	return total



func set_level(id: StringName, level: int) -> void :
	var def: = get_def(id)
	if def == null:
		return
	_levels[id] = clampi(level, 0, def.max_level if def.max_level >= 0 else level)
	_apply(def)
	EventBus.upgrade_purchased.emit(id, int(_levels[id]))


func get_def(id: StringName) -> UpgradeDef:
	return ContentDB.get_def(&"UpgradeDef", id) as UpgradeDef


func get_level(id: StringName) -> int:
	return int(_levels.get(id, 0))


func is_revealed(id: StringName) -> bool:
	return Unlocks.is_revealed(Unlocks.upgrade_key(id))


func is_unlocked(id: StringName) -> bool:
	var def: = get_def(id)
	return def != null and (def.unlock_when == null or def.unlock_when.is_met(Unlocks.ctx))




func purchase_count(id: StringName, mode: int) -> int:
	var def: = get_def(id)
	if def == null:
		return 0
	var level: = get_level(id)
	var remaining: = def.remaining_levels(level)
	if remaining <= 0:
		return 0
	if mode < 0:
		if Economy.free_purchases:
			return mini(remaining, 100)
		var affordable: = def.max_affordable(level, Economy.get_amount(def.cost_resource))
		return clampi(affordable, 1, remaining)
	return mini(mode, remaining)


func cost_of(id: StringName, count: int) -> float:
	var def: = get_def(id)
	return def.cost_for(get_level(id), count) if def != null else INF


func can_buy(id: StringName, count: int) -> bool:
	var def: = get_def(id)
	if def == null or count <= 0 or not is_unlocked(id) or not ContentDB.is_active(def):
		return false
	if count > def.remaining_levels(get_level(id)):
		return false
	return Economy.can_afford({def.cost_resource: cost_of(id, count)})


func buy(id: StringName, count: int = 1) -> bool:
	if not can_buy(id, count):
		return false
	var def: = get_def(id)
	var level: = get_level(id)
	if not Economy.spend({def.cost_resource: def.cost_for(level, count)}, StringName("upgrade:" + String(id))):
		return false
	_levels[id] = level + count
	_apply(def)
	EventBus.upgrade_purchased.emit(id, level + count)
	return true


func reapply_all() -> void :
	for def: UpgradeDef in ContentDB.get_all(&"UpgradeDef"):
		_apply(def)



static func stat_mods(def: UpgradeDef, level: int) -> Array:
	var mods: Array = []
	for effect in def.effects:
		if effect != null:
			mods.append_array(effect.get_stat_modifiers(level))
	return mods




func _apply(def: UpgradeDef) -> void :
	var mods: = stat_mods(def, get_level(def.id)) if ContentDB.is_active(def) else []
	Stats.set_source(StringName("upgrade:" + String(def.id)), mods)


func save_data() -> Dictionary:
	var out: = {}
	for id in _levels:
		out[String(id)] = _levels[id]
	return {"levels": out}


func load_data(d: Dictionary) -> void :
	_levels.clear()
	var raw: Dictionary = d.get("levels", {})
	for key in raw:
		var id: = ContentDB.resolve_id(&"UpgradeDef", StringName(str(key)))
		var level: = int(raw[key])

		var def: = get_def(id)
		if def != null and def.max_level >= 0:
			level = mini(level, def.max_level)
		_levels[id] = level
	reapply_all()
