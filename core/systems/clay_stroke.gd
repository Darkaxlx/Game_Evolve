@tool
class_name ClayStroke
extends RefCounted









var plan: BodyPlan
var erasing: = false
var mirror: = true

var changed: = false

var had_mass: = true
var _base: PackedFloat32Array
var _tool: PackedFloat32Array
var _last: = Vector2.INF


func _init(body: BodyPlan, erase: bool, mirrored: bool) -> void :
	plan = body
	erasing = erase
	mirror = mirrored
	_base = body.clay.duplicate()
	_tool = PackedFloat32Array()
	_tool.resize(body.clay.size())
	_tool.fill(BodyField.FAR)



func drag_to(p: Vector2, radius: float) -> bool:
	var r: = clampf(radius, BodySculpt.MIN_BRUSH, BodySculpt.MAX_BRUSH)
	if _last == Vector2.INF:
		return dab(p, r)
	var step: = maxf(r * 0.25, 0.03)
	var dist: = _last.distance_to(p)
	if dist < step:
		return false
	var n: = mini(int(ceil(dist / step)), 40)
	var from: = _last
	var any: = false
	for i in range(1, n + 1):
		any = dab(from.lerp(p, float(i) / n), r) or any
	return any



func dab(p: Vector2, radius: float) -> bool:
	var r: = clampf(radius, BodySculpt.MIN_BRUSH, BodySculpt.MAX_BRUSH)
	var at: = p if erasing else BodySculpt.clamp_reach(p, r)
	if not erasing and not changed and not BodySculpt.can_start(plan, at, r):
		return false
	_last = at
	var centers: Array[Vector2] = [at]
	if mirror and absf(at.x) > 0.01:
		centers.append(Vector2( - at.x, at.y))
	var region: = _region(centers, r)
	var scale: = 1.0
	if not erasing:

		var free: = plan.free_mass()
		if _apply(centers, r, region, false) > free:
			var lo: = 0.0
			var hi: = 1.0
			for i in 7:
				var mid: = (lo + hi) * 0.5
				if _apply(centers, r * mid, region, false) <= free:
					lo = mid
				else:
					hi = mid
			scale = lo
			if scale < 0.35:
				had_mass = false
				return false
	had_mass = true
	var delta: = _apply(centers, r * scale, region, true)
	if erasing:
		BodySculpt.prune_detached(plan, _base)
	if absf(delta) > 1e-06:
		changed = true
		plan.touch()
		return true
	return false



func _region(centers: Array[Vector2], r: float) -> Array[int]:
	var n: = BodyPlan.CLAY_SIZE
	var c: = BodyPlan.clay_cell()
	var reach: = r + plan.smoothing + c * 2.0
	var lo: = Vector2(INF, INF)
	var hi: = Vector2( - INF, - INF)
	for p in centers:
		lo = lo.min(p - Vector2(reach, reach))
		hi = hi.max(p + Vector2(reach, reach))
	var e: = BodyPlan.CLAY_EXTENT
	return [clampi(int(floor((lo.x + e) / c)), 0, n - 1), clampi(int(floor((lo.y + e) / c)), 0, n - 1), 
		clampi(int(ceil((hi.x + e) / c)), 0, n - 1), clampi(int(ceil((hi.y + e) / c)), 0, n - 1)]




func _apply(centers: Array[Vector2], r: float, region: Array[int], commit: bool) -> float:
	var n: = BodyPlan.CLAY_SIZE
	var c: = BodyPlan.clay_cell()
	var k: = plan.smoothing
	var inv: = 1.0 / c
	var delta: = 0.0
	for j in range(region[1], region[3] + 1):
		for i in range(region[0], region[2] + 1):
			var idx: = j * n + i
			var p: = BodyPlan.clay_point(i, j)
			var t: = _tool[idx]
			for q in centers:
				t = minf(t, p.distance_to(q) - r)
			var d: float
			if erasing:
				d = BodyField.smax(_base[idx], - t, k) if t < BodyField.FAR else _base[idx]
				d = minf(d, BodyPlan.core_distance(p))
			else:
				d = BodyField.smin(_base[idx], t, k) if t < BodyField.FAR else _base[idx]
				d = maxf(d, p.length() - BodyPlan.MAX_REACH)
			var old: = plan.clay[idx]
			delta += (clampf(0.5 - d * inv, 0.0, 1.0) - clampf(0.5 - old * inv, 0.0, 1.0)) * c * c
			if commit:
				_tool[idx] = t
				plan.clay[idx] = d
	return delta
