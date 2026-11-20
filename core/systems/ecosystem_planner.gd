@tool
class_name EcosystemPlanner
extends RefCounted





const OVERGROWN_SPREAD: = 4.0








static func pick(pool: Array, lo: float, hi: float, allow_overgrown: bool, rng: RandomNumberGenerator = null) -> Dictionary:
	if pool.is_empty() or hi <= 0.0 or hi < lo:
		return {}
	var fits: Array[CreatureDef] = []
	var total: = 0.0
	for def: CreatureDef in pool:
		if def.size_max >= lo and def.size_min <= hi and def.spawn_weight > 0.0:
			fits.append(def)
			total += def.spawn_weight
	if not fits.is_empty():
		var roll: = _randf(rng) * total
		var chosen: CreatureDef = fits.back()
		for def in fits:
			roll -= def.spawn_weight
			if roll <= 0.0:
				chosen = def
				break
		var a: = maxf(lo, chosen.size_min)
		var b: = minf(hi, chosen.size_max)
		return {"def": chosen, "size": _log_uniform(a, b, rng), "overgrown": false}
	if not allow_overgrown:
		return {}


	var biggest_max: = 0.0
	for def: CreatureDef in pool:
		biggest_max = maxf(biggest_max, def.size_max)
	if biggest_max <= 0.0 or biggest_max >= lo:
		return {}
	var big: Array[CreatureDef] = []
	var big_total: = 0.0
	for def: CreatureDef in pool:
		if def.size_max * OVERGROWN_SPREAD >= biggest_max and def.spawn_weight > 0.0:
			big.append(def)
			big_total += def.spawn_weight
	var roll: = _randf(rng) * big_total
	var picked: CreatureDef = big.back()
	for def in big:
		roll -= def.spawn_weight
		if roll <= 0.0:
			picked = def
			break
	return {"def": picked, "size": _log_uniform(lo, hi, rng), "overgrown": true}




static func plane_pool(all_species: Array, tier: int) -> Array:
	var out: Array = []
	for def: CreatureDef in all_species:
		if def.min_tier <= tier and not def.apex:
			out.append(def)
	return out



static func apex_pool(all_species: Array, tier: int) -> Array:
	var out: Array = []
	for def: CreatureDef in all_species:
		if def.min_tier <= tier and def.apex:
			out.append(def)
	return out



static func band_of(ratio: float, bands: Dictionary) -> StringName:
	for id in bands:
		var span: Vector2 = bands[id]
		if ratio >= span.x and ratio < span.y:
			return id
	return &""


static func _log_uniform(a: float, b: float, rng: RandomNumberGenerator) -> float:
	if b <= a:
		return a
	return exp(lerpf(log(a), log(b), _randf(rng)))


static func _randf(rng: RandomNumberGenerator) -> float:
	return rng.randf() if rng != null else randf()
