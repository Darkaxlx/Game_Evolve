@tool
class_name ZoneMap
extends RefCounted




var biome: BiomeField
var zones: Array[ZoneDef] = []

var offset_x: = 0.0
var offset_y: = 0.0


func _init(field: BiomeField = null, all_zones: Array = [], tier_index: int = 1) -> void :
	biome = field
	for z: ZoneDef in all_zones:
		if z != null and z.min_tier <= tier_index:
			zones.append(z)
	zones.sort_custom( func(a: ZoneDef, b: ZoneDef) -> bool: return a.range_min < b.range_min)


func value_at(p: Vector2) -> float:
	if biome == null:
		return 0.0
	var t: = biome.tile_size
	return biome.sample(Vector2(fposmod(p.x + offset_x, t), fposmod(p.y + offset_y, t)))



func zone_at(p: Vector2) -> ZoneDef:
	return zone_for_value(value_at(p))



func zone_for_value(v: float) -> ZoneDef:
	if zones.is_empty():
		return null
	var best: ZoneDef = null
	var best_gap: = INF
	for z in zones:
		if v >= z.range_min and v < z.range_max:
			return z
		var gap: = minf(absf(v - z.range_min), absf(v - z.range_max))
		if gap < best_gap:
			best_gap = gap
			best = z
	return best


func is_in(p: Vector2, zone_id: StringName) -> bool:
	var z: = zone_at(p)
	return z != null and z.id == zone_id




func nearest_point(center: Vector2, zone_id: StringName, max_radius: float, step: float) -> Vector2:
	if is_in(center, zone_id):
		return center
	var r: = step
	while r <= max_radius:
		var n: = clampi(int(TAU * r / step), 16, 96)
		for i in n:
			var p: = center + Vector2.from_angle(TAU * i / n) * r
			if is_in(p, zone_id):
				return p
		r += step
	return Vector2.INF




func sample_in_zone(center: Vector2, r_min: float, r_max: float, zone_id: StringName, attempts: int = 16, 
		rng: RandomNumberGenerator = null) -> Vector2:
	for attempt in attempts:
		var r: = sqrt(lerpf(r_min * r_min, r_max * r_max, _randf(rng)))
		var p: = center + Vector2.from_angle(_randf(rng) * TAU) * r
		if is_in(p, zone_id):
			return p
	return Vector2.INF



func weight(p: Vector2, kind: StringName) -> float:
	var z: = zone_at(p)
	return z.mult_for(kind) if z != null else 1.0


func max_weight(kind: StringName) -> float:
	var best: = 0.0
	for z in zones:
		best = maxf(best, z.mult_for(kind))
	return best if best > 0.0 else 1.0




func sample_point(center: Vector2, r_min: float, r_max: float, kind: StringName, rng: RandomNumberGenerator = null) -> Vector2:
	var best_weight: = max_weight(kind)
	var p: = center
	for attempt in 10:
		var r: = sqrt(lerpf(r_min * r_min, r_max * r_max, _randf(rng)))
		p = center + Vector2.from_angle(_randf(rng) * TAU) * r
		if _randf(rng) * best_weight <= weight(p, kind):
			return p
	return p


static func _randf(rng: RandomNumberGenerator) -> float:
	return rng.randf() if rng != null else randf()
