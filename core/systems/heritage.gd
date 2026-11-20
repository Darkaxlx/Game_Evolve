@tool
class_name Heritage
extends RefCounted












static func compute(defs: Array, levels: Dictionary, strength: float, bases: Dictionary) -> Dictionary:
	var block: = _block(bases)
	var rows: Array = []
	var touched: = {}
	for def: UpgradeDef in defs:
		var level: = int(levels.get(def.id, 0))
		var mods: = _mods_of(def, level)
		if level <= 0 or mods.is_empty():
			continue
		block.set_source(StringName("upgrade:" + String(def.id)), mods)
		var alone: = _block(bases)
		alone.set_source(&"alone", mods)
		var stats: = {}
		for m: Dictionary in mods:
			var stat: StringName = m.stat
			touched[stat] = true
			stats[stat] = _carried(alone, stat, strength)
		rows.append({"id": def.id, "title": def.get_title(), "level": level, "stats": stats})
	var out: Array = []
	var stat_ids: Array = touched.keys()
	stat_ids.sort_custom( func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	for stat: StringName in stat_ids:
		var base: = block.get_base(stat)
		if base != 0.0:
			out.append({"stat": stat, "op": StatModifierEffect.Op.MULT, "value": _carried(block, stat, strength)})
		else:

			out.append({"stat": stat, "op": StatModifierEffect.Op.FLAT, "value": block.get_value(stat) * strength})
	return {"mods": out, "rows": rows}



static func of_stage(phase_id: StringName, strength: float) -> Dictionary:
	var defs: Array = []
	var levels: = {}
	for def: UpgradeDef in ContentDB.get_all(&"UpgradeDef"):
		if ContentDB.phase_of(def) == phase_id and def.carry_mode() == Carry.Mode.HERITAGE:
			defs.append(def)
			levels[def.id] = Upgrades.get_level(def.id)
	var bases: = {}
	for stat: StatDef in ContentDB.get_all(&"StatDef"):
		bases[stat.id] = stat.base_value
	return compute(defs, levels, strength, bases)



static func mods_from_save(raw: Array) -> Array:
	var out: Array = []
	for m in raw:
		if m is Dictionary:
			out.append({"stat": StringName(str(m.get("stat", ""))), "op": int(m.get("op", StatModifierEffect.Op.MULT)), 
				"value": float(m.get("value", 1.0))})
	return out


static func _carried(block: StatBlock, stat: StringName, strength: float) -> float:
	var base: = block.get_base(stat)
	if base == 0.0:
		return block.get_value(stat) * strength
	var ratio: = block.get_value(stat) / base
	return pow(ratio, strength) if ratio > 0.0 else 1.0


static func _block(bases: Dictionary) -> StatBlock:
	var block: = StatBlock.new()
	for stat in bases:
		block.set_base(stat, float(bases[stat]))
	return block


static func _mods_of(def: UpgradeDef, level: int) -> Array:
	var mods: Array = []
	for effect in def.effects:
		if effect != null:
			mods.append_array(effect.get_stat_modifiers(level))
	return mods
