@tool
class_name StatBlock
extends RefCounted




signal stat_changed(stat: StringName, value: float)

var _base: Dictionary = {}
var _sources: Dictionary = {}
var _cache: Dictionary = {}
var _dirty: Dictionary = {}


func set_base(stat: StringName, value: float) -> void :
	_base[stat] = value
	_mark(stat)
	_flush()


func get_base(stat: StringName) -> float:
	return float(_base.get(stat, 0.0))


func has_stat(stat: StringName) -> bool:
	return _base.has(stat)


func stat_ids() -> Array:
	return _base.keys()



func set_source(source: StringName, mods: Array) -> void :
	var old: Array = _sources.get(source, [])
	for m: Dictionary in old:
		_mark(m.get("stat", &""))
	if mods.is_empty():
		_sources.erase(source)
	else:
		_sources[source] = mods.duplicate(true)
		for m: Dictionary in mods:
			_mark(m.get("stat", &""))
	_flush()


func remove_source(source: StringName) -> void :
	if _sources.has(source):
		set_source(source, [])


func has_source(source: StringName) -> bool:
	return _sources.has(source)


func clear_sources() -> void :
	for source in _sources.keys():
		for m: Dictionary in _sources[source]:
			_mark(m.get("stat", &""))
	_sources.clear()
	_flush()


func get_value(stat: StringName) -> float:
	if _cache.has(stat):
		return _cache[stat]
	var v: = _compute(stat)
	_cache[stat] = v
	return v


func _compute(stat: StringName) -> float:
	var flat: = 0.0
	var add_pct: = 0.0
	var mult: = 1.0
	for source in _sources:
		for m: Dictionary in _sources[source]:
			if m.get("stat", &"") != stat:
				continue
			var v: float = m.get("value", 0.0)
			match int(m.get("op", StatModifierEffect.Op.ADD_PCT)):
				StatModifierEffect.Op.FLAT:
					flat += v
				StatModifierEffect.Op.MULT:
					mult *= v
				_:
					add_pct += v
	return (get_base(stat) + flat) * (1.0 + add_pct) * mult


func _mark(stat: StringName) -> void :
	_cache.erase(stat)
	_dirty[stat] = true


func _flush() -> void :
	var dirty: = _dirty.keys()
	_dirty.clear()
	for stat in dirty:
		stat_changed.emit(stat, get_value(stat))
