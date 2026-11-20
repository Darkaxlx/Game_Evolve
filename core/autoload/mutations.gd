extends Node







const SAVE_KEY: = &"mutations"
const CHECK_INTERVAL: = 0.5

var _owned: Array[StringName] = []

var _pending: Array = []

var _gates: Dictionary = {}
var _rerolls: = 0
var _timer: = 0.0



class GeneratorSource:
	extends RefCounted
	var def: MutationDef
	var effect: GeneratorEffect
	var mutations: Node

	func get_income_source_id() -> StringName:
		return StringName("mutation:" + String(def.id))


	func get_online_rates() -> Dictionary:
		return effect.by_light(mutations.generator_rates(def, effect), GameState.get_phase_value_or(&"daylight", 1.0))

	func get_offline_rates() -> Dictionary:
		return effect.by_light(mutations.generator_rates(def, effect), GameState.get_phase_value_or(&"daylight_avg", 1.0))

	func credits_online() -> bool:
		return true


func _ready() -> void :
	SaveManager.register(SAVE_KEY, self)
	EventBus.phase_changed.connect( func(_from: StringName, _to: StringName) -> void : reapply_all())
	for def: MutationDef in ContentDB.get_all(&"MutationDef"):
		for effect in def.effects:
			if effect is GeneratorEffect:
				var source: = GeneratorSource.new()
				source.def = def
				source.effect = effect
				source.mutations = self
				OfflineProgress.register_source(source)


func _process(delta: float) -> void :
	_timer += delta
	if _timer >= CHECK_INTERVAL:
		_timer = 0.0
		check_gates()


func get_def(id: StringName) -> MutationDef:
	return ContentDB.get_def(&"MutationDef", id) as MutationDef


func owned() -> Array[StringName]:
	return _owned.duplicate()


func has(id: StringName) -> bool:
	return _owned.has(id)


func pending_count() -> int:
	return _pending.size()



func current_offer() -> Array[MutationDef]:
	var out: Array[MutationDef] = []
	if _pending.is_empty():
		return out
	for id in _pending[0]:
		var def: = get_def(StringName(str(id)))
		if def != null:
			out.append(def)
	return out


func reroll_cost() -> float:
	var phase: = _phase()
	if phase == null:
		return INF
	return phase.mutation_reroll_cost * pow(phase.mutation_reroll_growth, _rerolls)


func can_reroll() -> bool:
	return not _pending.is_empty() and Economy.can_afford({&"dna": reroll_cost()})



func reroll() -> bool:
	if not can_reroll() or not Economy.spend({&"dna": reroll_cost()}, &"mutation_reroll"):
		return false
	_rerolls += 1
	_pending[0] = _roll()
	EventBus.mutation_offered.emit()
	SaveManager.request_save()
	return true



func choose(id: StringName) -> bool:
	if _pending.is_empty() or not (_pending[0] as Array).has(id) or has(id):
		return false
	var def: = get_def(id)
	if def == null:
		return false
	_pending.pop_front()
	_owned.append(id)
	_apply(def)
	_refresh_pending()
	GameState.add_lifetime(&"mutations_chosen", 1.0)
	EventBus.mutation_chosen.emit(id)
	SaveManager.request_save()
	return true



func grant_pick() -> bool:
	var offer: = _roll()
	if offer.is_empty():
		return false
	_pending.append(offer)
	GameState.add_lifetime(&"mutation_picks", 1.0)
	EventBus.mutation_offered.emit()
	SaveManager.request_save()
	return true



func check_gates() -> void :
	var phase: = _phase()
	if phase == null:
		return
	for i in phase.mutation_picks.size():
		var key: = "%s:%d" % [phase.id, i]
		var c: ConditionDef = phase.mutation_picks[i]
		if _gates.has(key) or c == null or not c.is_met(Unlocks.ctx):
			continue
		_gates[key] = true
		grant_pick()



func generator_rates(def: MutationDef, effect: GeneratorEffect) -> Dictionary:
	if not has(def.id) or not ContentDB.is_active(def):
		return {}
	var stat_value: = Stats.get_value(effect.mult_stat) if effect.mult_stat != &"" else 1.0
	var rate: = effect.rate(GameState.get_phase_value(&"size"), 1, 1.0, stat_value)
	return {effect.resource: rate} if rate > 0.0 else {}




func available() -> Array[MutationDef]:
	var out: Array[MutationDef] = []
	for def: MutationDef in ContentDB.for_phase(&"MutationDef", GameState.current_phase):
		if has(def.id) or (def.offer_when != null and not def.offer_when.is_met(Unlocks.ctx)):
			continue
		if not _blocked_by_owned(def):
			out.append(def)
	return out



func _blocked_by_owned(def: MutationDef) -> bool:
	for other in _owned:
		var o: = get_def(other)
		if def.excludes.has(other) or (o != null and o.excludes.has(def.id)):
			return true
	return false







func _refresh_pending(top_up: = true) -> void :
	var phase: = _phase()
	var n: = phase.mutation_offers if phase != null else 3
	var allowed: Array[MutationDef] = []
	if top_up:
		allowed = available()
	for i in range(_pending.size() - 1, -1, -1):
		var kept: Array[MutationDef] = []
		for id in _pending[i]:
			var def: = get_def(StringName(str(id)))
			if def != null and not has(def.id) and not _blocked_by_owned(def) and not _excluded_by(def, kept):
				kept.append(def)
		var pool: = allowed.duplicate()
		pool.shuffle()
		for def: MutationDef in pool:
			if kept.size() >= n:
				break
			if not kept.has(def) and not _excluded_by(def, kept):
				kept.append(def)
		if kept.is_empty():
			_pending.remove_at(i)
			continue
		var ids: Array = []
		for def in kept:
			ids.append(def.id)
		_pending[i] = ids



func _roll() -> Array:
	var pool: = available()
	pool.shuffle()
	var phase: = _phase()
	var n: = phase.mutation_offers if phase != null else 3
	var picked: Array[MutationDef] = []
	var kinds: = {}
	for def in pool:
		if picked.size() >= n:
			break
		if not kinds.has(def.kind) and not _excluded_by(def, picked):
			picked.append(def)
			kinds[def.kind] = true
	for def in pool:
		if picked.size() >= n:
			break
		if not picked.has(def) and not _excluded_by(def, picked):
			picked.append(def)
	var ids: Array = []
	for def in picked:
		ids.append(def.id)
	return ids


static func _excluded_by(def: MutationDef, others: Array[MutationDef]) -> bool:
	for o in others:
		if o.excludes.has(def.id) or def.excludes.has(o.id):
			return true
	return false


func _phase() -> PhaseDef:
	return ContentDB.get_def(&"PhaseDef", GameState.current_phase) as PhaseDef


func _apply(def: MutationDef) -> void :
	var mods: Array = []
	if has(def.id) and ContentDB.is_active(def):
		for effect in def.effects:
			if effect != null:
				mods.append_array(effect.get_stat_modifiers(1))
	Stats.set_source(StringName("mutation:" + String(def.id)), mods)


func reapply_all() -> void :
	for def: MutationDef in ContentDB.get_all(&"MutationDef"):
		_apply(def)


func save_data() -> Dictionary:
	var owned_ids: Array[String] = []
	for id in _owned:
		owned_ids.append(String(id))
	var pending: Array = []
	for offer: Array in _pending:
		var ids: Array[String] = []
		for id in offer:
			ids.append(String(id))
		pending.append(ids)
	return {"owned": owned_ids, "pending": pending, "gates": _gates.keys(), "rerolls": _rerolls}


func load_data(d: Dictionary) -> void :
	_owned.clear()
	_pending.clear()
	_gates.clear()
	for key in d.get("owned", []):
		var id: = ContentDB.resolve_id(&"MutationDef", StringName(str(key)))
		if get_def(id) != null and not _owned.has(id):
			_owned.append(id)
	for offer in d.get("pending", []):
		if not offer is Array:
			continue
		var ids: Array = []
		for key in offer:
			var id: = ContentDB.resolve_id(&"MutationDef", StringName(str(key)))
			if get_def(id) != null and not _owned.has(id):
				ids.append(id)
		if not ids.is_empty():
			_pending.append(ids)
	for key in d.get("gates", []):
		_gates[str(key)] = true
	_rerolls = maxi(int(d.get("rerolls", 0)), 0)
	reapply_all()

	_refresh_pending(false)
