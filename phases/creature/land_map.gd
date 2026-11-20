@tool
class_name LandMap
extends ZoneMap



















const DEPTHS: Array[float] = [0.0, 450.0, 2600.0, 6800.0]
const RADIUS: = 9000.0

const COAST_WOBBLE: = Vector2(1400.0, 2600.0)
const COAST_DETAIL: = Vector2(160.0, 320.0)

const BORDER_WOBBLE: = 0.22
const BORDER_MIN: = 60.0
const BORDER_SCALE: = 900.0

const WADE_RADII: = 1.5

const EPS: = 8.0
const SHARE_SAMPLES: = 32


var land_seed: = 0

var tier: = 1

var center: = Vector2.ZERO
var _rot: = 0.0
var _coast: = FastNoiseLite.new()
var _detail: = FastNoiseLite.new()
var _border: = FastNoiseLite.new()



func _init(seed_value: int = 1, all_zones: Array = [], tier_index: int = 1, start_inland: float = 5.0) -> void :
	super._init(null, [], tier_index)
	land_seed = seed_value
	tier = tier_index
	for z: ZoneDef in all_zones:
		if z != null:
			zones.append(z)
	zones.sort_custom( func(a: ZoneDef, b: ZoneDef) -> bool: return a.range_min < b.range_min)
	_setup(_coast, seed_value, 3)
	_setup(_detail, seed_value + 17, 2)
	_setup(_border, seed_value + 31, 2)
	place_start(start_inland)


static func _setup(noise: FastNoiseLite, seed_value: int, octaves: int) -> void :
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = seed_value
	noise.frequency = 1.0
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	noise.fractal_gain = 0.5




func place_start(inland: float) -> void :
	var best_rot: = 0.0
	var best_score: = - INF
	for k in 12:
		_rot = TAU * k / 12.0
		_settle_center(inland)
		var g: = coast_gradient(Vector2.ZERO)
		var facing: = g.normalized().dot(Vector2(0.0, -1.0)) if g.length_squared() > 1e-08 else -1.0
		var score: = facing + (0.5 if zone_at(Vector2.ZERO) == (zones[0] if not zones.is_empty() else null) else 0.0)
		if score > best_score:
			best_score = score
			best_rot = _rot
	_rot = best_rot
	_settle_center(inland)



func _settle_center(inland: float) -> void :
	center = Vector2(0.0, - RADIUS)
	var coast_z: = 0.0
	var t: = RADIUS * 1.6
	while t > 0.0:
		if coast_depth(center + Vector2(0.0, t)) >= 0.0:
			coast_z = center.y + t
			break
		t -= 10.0
	center.y += inland - coast_z


	for i in 8:
		var off: = coast_depth(Vector2.ZERO) - inland
		var gz: = coast_gradient(Vector2.ZERO).y
		if absf(off) < 0.25 or absf(gz) < 0.05:
			break
		center.y += clampf(off / gz, -50.0, 50.0)


func _local(p: Vector2) -> Vector2:
	return (p - center).rotated(_rot)



func coast_depth(p: Vector2) -> float:
	var q: = _local(p)
	return RADIUS - q.length() + COAST_WOBBLE.x * _coast.get_noise_2dv(q / COAST_WOBBLE.y)\
	+ COAST_DETAIL.x * _detail.get_noise_2dv(q / COAST_DETAIL.y)



func zone_depth(p: Vector2) -> float:
	return _zone_depth(p, coast_depth(p))


func _zone_depth(p: Vector2, coast: float) -> float:
	return coast + (BORDER_MIN + BORDER_WOBBLE * maxf(coast, 0.0)) * _border.get_noise_2dv(_local(p) / BORDER_SCALE)


func coast_gradient(p: Vector2) -> Vector2:
	return Vector2(coast_depth(p + Vector2(EPS, 0.0)) - coast_depth(p - Vector2(EPS, 0.0)), 
		coast_depth(p + Vector2(0.0, EPS)) - coast_depth(p - Vector2(0.0, EPS))) / (2.0 * EPS)


func zone_gradient(p: Vector2) -> Vector2:
	return Vector2(zone_depth(p + Vector2(EPS, 0.0)) - zone_depth(p - Vector2(EPS, 0.0)), 
		zone_depth(p + Vector2(0.0, EPS)) - zone_depth(p - Vector2(0.0, EPS))) / (2.0 * EPS)




func value_for_depth(depth: float) -> float:
	if zones.is_empty() or depth <= 0.0:
		return 0.0
	var n: = mini(zones.size(), DEPTHS.size())
	for i in n:
		var lo: = DEPTHS[i]
		var last: = i == n - 1
		var hi: = DEPTHS[i + 1] if not last else RADIUS + COAST_WOBBLE.x
		if depth < hi or last:
			var z: = zones[i]
			var t: = clampf((depth - lo) / maxf(hi - lo, 1.0), 0.0, 1.0)
			return lerpf(z.range_min, z.range_max - 0.0001, t)
	return 0.0


func value_at(p: Vector2) -> float:
	return value_for_depth(zone_depth(p))



func zone_at(p: Vector2) -> ZoneDef:
	var coast: = coast_depth(p)
	if coast < 0.0:
		return null
	return zone_for_value(value_for_depth(_zone_depth(p, coast)))


func is_open_zone(z: ZoneDef) -> bool:
	return z != null and z.min_tier <= tier



func is_open(p: Vector2) -> bool:
	return is_open_zone(zone_at(p))



func open_limit() -> float:
	for i in mini(zones.size(), DEPTHS.size()):
		if not is_open_zone(zones[i]):
			return DEPTHS[i]
	return INF



func closed_zone_at(p: Vector2) -> ZoneDef:
	var z: = zone_at(p)
	return z if z != null and not is_open_zone(z) else null


func weight(p: Vector2, kind: StringName) -> float:
	var z: = zone_at(p)
	return z.mult_for(kind) if is_open_zone(z) else 0.0


func max_weight(kind: StringName) -> float:
	var best: = 0.0
	for z in zones:
		if is_open_zone(z):
			best = maxf(best, z.mult_for(kind))
	return best if best > 0.0 else 1.0



func sample_point(center_p: Vector2, r_min: float, r_max: float, kind: StringName, rng: RandomNumberGenerator = null) -> Vector2:
	var best_weight: = max_weight(kind)
	var fallback: = Vector2.INF
	for attempt in 16:
		var r: = sqrt(lerpf(r_min * r_min, r_max * r_max, ZoneMap._randf(rng)))
		var p: = center_p + Vector2.from_angle(ZoneMap._randf(rng) * TAU) * r
		var w: = weight(p, kind)
		if w > 0.0 and fallback == Vector2.INF:
			fallback = p
		if ZoneMap._randf(rng) * best_weight <= w and w > 0.0:
			return p
	return fallback if fallback != Vector2.INF else settle(center_p, 0.0)




func nearest_point(center_p: Vector2, zone_id: StringName, max_radius: float, step: float) -> Vector2:
	if is_in(center_p, zone_id):
		return center_p
	for i in mini(zones.size(), DEPTHS.size()):
		if zones[i].id != zone_id:
			continue
		var lo: = DEPTHS[i]
		var hi: = DEPTHS[i + 1] if i + 1 < DEPTHS.size() else lo + 1600.0
		var p: = walk_to_depth(center_p, lerpf(lo, hi, 0.35 if i > 0 else 0.5), false)
		if is_in(p, zone_id) and p.distance_to(center_p) <= max_radius:
			return p
	return super.nearest_point(center_p, zone_id, max_radius, step)




func walk_to_depth(p: Vector2, target: float, coast: = true) -> Vector2:
	for i in 24:
		var d: = coast_depth(p) if coast else zone_depth(p)
		var gap: = target - d
		if absf(gap) < 2.0:
			return p
		var g: = coast_gradient(p) if coast else zone_gradient(p)
		if g.length_squared() < 1e-06:
			return p
		p += g.normalized() * clampf(gap / g.length(), -3000.0, 3000.0)
	return p




func settle(p: Vector2, margin: float) -> Vector2:
	if coast_depth(p) < margin:
		p = walk_to_depth(p, margin + 1.0)
	var limit: = open_limit()
	if limit < INF and zone_depth(p) > limit - margin:
		p = walk_to_depth(p, limit - margin - 1.0, false)
	return p






func open_share(center_p: Vector2, radius: float, zone_id: StringName = &"") -> float:
	var hits: = 0
	for i in SHARE_SAMPLES:
		var r: = radius * sqrt((i + 0.5) / SHARE_SAMPLES)
		var p: = center_p + Vector2.from_angle(i * 2.39996) * r
		var z: = zone_at(p)
		if is_open_zone(z) and (zone_id == &"" or z.id == zone_id):
			hits += 1
	return float(hits) / SHARE_SAMPLES




func limit(from: Vector2, to: Vector2, radius: float) -> Vector2:
	var wade: = - WADE_RADII * radius
	var coast: = coast_depth(to)
	if coast < wade:
		var g: = coast_gradient(to)
		if g.length_squared() > 1e-08:
			to += g.normalized() * (wade - coast) / maxf(g.length(), 0.2)
	var open: = open_limit()
	if open < INF:
		var depth: = zone_depth(to)
		if depth > open:
			var g: = zone_gradient(to)
			if g.length_squared() > 1e-08:
				to -= g.normalized() * (depth - open) / maxf(g.length(), 0.2)
	if coast_depth(to) < wade - radius or (open < INF and zone_depth(to) > open + radius):
		return from
	return to
