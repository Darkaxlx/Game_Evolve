@tool
class_name BodyField
extends RefCounted






const FAR: = 1000000000.0
const ENVELOPE_INF: = 1e+20

var strokes: Array[PackedVector3Array]
var smoothing: = 0.3
var height: = 0.55
var _clay: = PackedFloat32Array()
var _clay_heights: = PackedFloat32Array()
var _clay_radii: = PackedFloat32Array()


func _init(plan: BodyPlan) -> void :
	smoothing = maxf(plan.smoothing, 0.001)
	height = plan.height
	if plan.is_clay():
		_clay = plan.clay
	else:
		strokes = plan.expanded()


func is_clay() -> bool:
	return not _clay.is_empty()



static func smin(a: float, b: float, k: float) -> float:
	var h: = maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25


static func smax(a: float, b: float, k: float) -> float:
	return - smin( - a, - b, k)



static func stroke_eval(s: PackedVector3Array, p: Vector2) -> Vector3:
	var best: = Vector3(FAR, 1.0, FAR)
	if s.size() == 1:
		var axis: = p.distance_to(Vector2(s[0].x, s[0].y))
		return Vector3(axis - s[0].z, s[0].z, axis)
	for i in s.size() - 1:
		var e: = segment_eval(p, s[i], s[i + 1])
		if e.x < best.x:
			best = e
	return best




static func segment_eval(p: Vector2, a: Vector3, b: Vector3) -> Vector3:
	var abx: = b.x - a.x
	var abz: = b.y - a.y
	var apx: = p.x - a.x
	var apz: = p.y - a.y
	var l2: = abx * abx + abz * abz
	var t: = 0.0 if l2 < 1e-10 else clampf((apx * abx + apz * abz) / l2, 0.0, 1.0)
	var dx: = apx - abx * t
	var dz: = apz - abz * t
	var axis: = sqrt(dx * dx + dz * dz)
	var r: = lerpf(a.z, b.z, t)
	var best: = Vector3(axis - r, r, axis)
	var da: = sqrt(apx * apx + apz * apz)
	if da - a.z < best.x:
		best = Vector3(da - a.z, a.z, da)
	var bpx: = p.x - b.x
	var bpz: = p.y - b.y
	var db: = sqrt(bpx * bpx + bpz * bpz)
	if db - b.z < best.x:
		best = Vector3(db - b.z, b.z, db)
	return best


func distance(p: Vector2) -> float:
	if not _clay.is_empty():
		return sample_clay(_clay, p)
	var d: = FAR
	for s in strokes:
		d = smin(d, stroke_eval(s, p).x, smoothing) if d < FAR else stroke_eval(s, p).x
	return d


func contains(p: Vector2) -> bool:
	return distance(p) < 0.0



func gradient(p: Vector2) -> Vector2:
	var e: = BodyPlan.clay_cell() * 0.5 if is_clay() else 0.004
	var g: = Vector2(distance(p + Vector2(e, 0.0)) - distance(p - Vector2(e, 0.0)), 
		distance(p + Vector2(0.0, e)) - distance(p - Vector2(0.0, e)))
	if g.length_squared() < 1e-12:
		return p.normalized() if p.length_squared() > 1e-08 else Vector2(0.0, 1.0)
	return g.normalized()






func project_to_outline(p: Vector2) -> Vector2:
	var q: = _onto_outline(p)
	if absf(distance(q)) > 0.02:
		q = outline_on_ray(p if p.length_squared() > 1e-08 else Vector2(0.0, 1.0))
	var best: = q.distance_to(p)
	var scale: = 1.0
	for i in 12:
		var normal: = gradient(q)
		var tangent: = Vector2( - normal.y, normal.x)
		var slide: = (p - q).dot(tangent) * scale
		if absf(slide) < 0.0005:
			break
		var next: = _onto_outline(q + tangent * slide)
		var d: = next.distance_to(p)
		if d < best and absf(distance(next)) < 0.02:
			q = next
			best = d
		else:
			scale *= 0.5
	return q


func _onto_outline(p: Vector2) -> Vector2:
	var q: = p
	for i in 12:
		var d: = distance(q)
		if absf(d) < 0.0005:
			break
		q -= gradient(q) * d
	return q




func outline_on_ray(dir: Vector2, origin: Vector2 = Vector2.ZERO) -> Vector2:
	var n: = dir.normalized()
	var reach: = BodyPlan.MAX_REACH * 1.6
	var outside: = origin + n * reach
	var step: = 0.04
	var t: = reach
	while t > 0.0:
		var q: = origin + n * t
		if distance(q) < 0.0:
			var lo: = q
			var hi: = outside
			for i in 14:
				var mid: = (lo + hi) * 0.5
				if distance(mid) < 0.0:
					lo = mid
				else:
					hi = mid
			return (lo + hi) * 0.5
		outside = q
		t -= step
	return origin



func pull_inside(p: Vector2, margin: float) -> Vector2:
	var q: = p
	for i in 10:
		var d: = distance(q)
		if d <= - margin:
			break
		q -= gradient(q) * (d + margin)
	return q





func height_at(p: Vector2) -> float:
	if distance(p) >= 0.0:
		return 0.0
	if is_clay():
		return maxf(sample_clay(clay_heights(), p, false), 0.0) * height
	var near: Array[Vector3] = []
	for s in strokes:
		near.append(stroke_eval(s, p))
	near.sort_custom( func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	while near.size() < 3:
		near.append(Vector3(FAR, 1.0, FAR))
	return tube_height(near[0].z, near[0].y, near[1].z, near[1].y, near[2].z, near[2].y, smoothing) * height




static func tube_height(a0: float, r0: float, a1: float, r1: float, a2: float, r2: float, k: float) -> float:
	var lo: = 0.0
	if _tubes(lo, a0, r0, a1, r1, a2, r2, k) >= 0.0:
		return 0.0
	var hi: = maxf(r0, maxf(r1 if a1 < FAR else 0.0, r2 if a2 < FAR else 0.0)) + k
	var f_lo: = _tubes(lo, a0, r0, a1, r1, a2, r2, k)
	var f_hi: = _tubes(hi, a0, r0, a1, r1, a2, r2, k)
	for i in 10:
		var mid: = (lo + hi) * 0.5
		var f: = _tubes(mid, a0, r0, a1, r1, a2, r2, k)
		if f < 0.0:
			lo = mid
			f_lo = f
		else:
			hi = mid
			f_hi = f
	return lo + (hi - lo) * ( - f_lo / maxf(f_hi - f_lo, 1e-09))


static func _tubes(y: float, a0: float, r0: float, a1: float, r1: float, a2: float, r2: float, k: float) -> float:
	var y2: = y * y
	var f: = sqrt(a0 * a0 + y2) - r0
	if a1 < FAR:
		f = smin(f, sqrt(a1 * a1 + y2) - r1, k)
	if a2 < FAR:
		f = smin(f, sqrt(a2 * a2 + y2) - r2, k)
	return f



func bounds() -> Rect2:
	var r: = Rect2()
	var first: = true
	if is_clay():
		var c: = BodyPlan.clay_cell()
		for j in BodyPlan.CLAY_SIZE:
			for i in BodyPlan.CLAY_SIZE:
				if _clay[j * BodyPlan.CLAY_SIZE + i] < 0.0:
					var cellbox: = Rect2(BodyPlan.clay_point(i, j) - Vector2(c, c), Vector2(c, c) * 2.0)
					r = cellbox if first else r.merge(cellbox)
					first = false
		return r
	for s in strokes:
		for p in s:
			var box: = Rect2(p.x - p.z, p.y - p.z, p.z * 2.0, p.z * 2.0)
			r = box if first else r.merge(box)
			first = false
	return r






static func sample_clay(grid: PackedFloat32Array, p: Vector2, extend: bool = true) -> float:
	var n: = BodyPlan.CLAY_SIZE
	var c: = BodyPlan.clay_cell()
	var e: = BodyPlan.CLAY_EXTENT
	var q: = p.clamp(Vector2( - e, - e), Vector2(e, e))
	var fx: = (q.x + e) / c
	var fz: = (q.y + e) / c
	var i: = clampi(int(fx), 0, n - 2)
	var j: = clampi(int(fz), 0, n - 2)
	var tx: = fx - i
	var tz: = fz - j
	var k: = j * n + i
	var v: = lerpf(lerpf(grid[k], grid[k + 1], tx), lerpf(grid[k + n], grid[k + n + 1], tx), tz)
	return v + p.distance_to(q) if extend else v




static func area_of(dist: PackedFloat32Array, cell: float) -> float:
	var sum: = 0.0
	var inv: = 1.0 / cell
	for d in dist:
		if d < cell * 0.5:
			sum += clampf(0.5 - d * inv, 0.0, 1.0)
	return sum * cell * cell


func clay_grid() -> PackedFloat32Array:
	return _clay



func clay_heights() -> PackedFloat32Array:
	if _clay_heights.is_empty():
		var both: = sphere_union(_clay, BodyPlan.CLAY_SIZE, BodyPlan.clay_cell())
		_clay_heights = both[0]
		_clay_radii = both[1]
	return _clay_heights



func clay_radii() -> PackedFloat32Array:
	clay_heights()
	return _clay_radii







static func sphere_union(dist: PackedFloat32Array, n: int, cell: float) -> Array:
	var total: = n * n
	var f: = PackedFloat32Array()
	f.resize(total)
	for idx in total:
		var depth: = - dist[idx] / cell
		f[idx] = - depth * depth if depth > 0.0 else ENVELOPE_INF
	var line: = PackedFloat32Array()
	line.resize(n)
	var out: = PackedFloat32Array()
	out.resize(n)
	var arg: = PackedInt32Array()
	arg.resize(n)
	var v: = PackedInt32Array()
	v.resize(n)
	var z: = PackedFloat32Array()
	z.resize(n + 1)

	var g: = PackedFloat32Array()
	g.resize(total)
	var src: = PackedInt32Array()
	src.resize(total)
	for j in n:
		var row: = j * n
		for i in n:
			line[i] = f[row + i]
		_envelope(line, n, out, arg, v, z)
		for i in n:
			g[row + i] = out[i]
			src[row + i] = row + arg[i] if arg[i] >= 0 else -1

	var heights: = PackedFloat32Array()
	heights.resize(total)
	var radii: = PackedFloat32Array()
	radii.resize(total)
	for i in n:
		for j in n:
			line[j] = g[j * n + i]
		_envelope(line, n, out, arg, v, z)
		for j in n:
			var idx: = j * n + i
			if dist[idx] >= 0.0 or arg[j] < 0:
				continue
			heights[idx] = sqrt(maxf( - out[j], 0.0)) * cell
			var s: = src[arg[j] * n + i]
			radii[idx] = - dist[s] if s >= 0 else cell

	var soft: = heights.duplicate()
	for j in range(1, n - 1):
		for i in range(1, n - 1):
			var idx: = j * n + i
			if heights[idx] <= 0.0:
				continue
			var sum: = heights[idx] * 4.0
			sum += (heights[idx - 1] + heights[idx + 1] + heights[idx - n] + heights[idx + n]) * 2.0
			sum += heights[idx - n - 1] + heights[idx - n + 1] + heights[idx + n - 1] + heights[idx + n + 1]
			soft[idx] = sum / 16.0
	return [soft, radii]




static func _envelope(f: PackedFloat32Array, n: int, out: PackedFloat32Array, arg: PackedInt32Array, 
		v: PackedInt32Array, z: PackedFloat32Array) -> void :
	var k: = -1
	for q in n:
		var fq: = f[q]
		if fq >= ENVELOPE_INF:
			continue
		if k < 0:
			k = 0
			v[0] = q
			z[0] = - ENVELOPE_INF
			z[1] = ENVELOPE_INF
			continue
		var s: = ((fq + q * q) - (f[v[k]] + v[k] * v[k])) / (2.0 * (q - v[k]))
		while s <= z[k]:
			k -= 1
			s = ((fq + q * q) - (f[v[k]] + v[k] * v[k])) / (2.0 * (q - v[k]))
		k += 1
		v[k] = q
		z[k] = s
		z[k + 1] = ENVELOPE_INF
	if k < 0:
		for q in n:
			out[q] = ENVELOPE_INF
			arg[q] = -1
		return
	var j: = 0
	for q in n:
		while z[j + 1] < q:
			j += 1
		var dq: = q - v[j]
		out[q] = dq * dq + f[v[j]]
		arg[q] = v[j]
