@tool
class_name PartMath
extends RefCounted



const FALLOFF: = 0.6



static func copy_factor(copies: int) -> float:
	if copies <= 0:
		return 0.0
	return (1.0 - pow(FALLOFF, copies)) / (1.0 - FALLOFF)



static func stat_mods(part: PartDef, level: int, copies: int) -> Array:
	var mods: Array = []
	if copies <= 0 or level <= 0:
		return mods
	var factor: = copy_factor(copies)
	for e in part.effects:
		if e is StatModifierEffect:
			mods.append(scaled(e as StatModifierEffect, factor))
	if level > 1:
		for e in part.per_level_effects:
			if e is StatModifierEffect:
				mods.append(scaled(e as StatModifierEffect, factor * (level - 1)))
	return mods



static func scaled(e: StatModifierEffect, amount: float) -> Dictionary:
	var value: = pow(e.value, amount) if e.op == StatModifierEffect.Op.MULT else e.value * amount
	return {"stat": e.stat, "op": e.op, "value": value}




static func diet(copies: Dictionary, resolve: Callable) -> StringName:
	return Diet.from_mouths(mouth_tags(copies, resolve))



static func mouth_tags(copies: Dictionary, resolve: Callable) -> Array:
	var tags: Array = []
	for id in copies:
		if int(copies[id]) <= 0:
			continue
		var part: = resolve.call(id) as PartDef
		if part != null and part.diet_tag != &"" and not tags.has(part.diet_tag):
			tags.append(part.diet_tag)
	return tags
