@tool
class_name PrimBody
extends RefCounted










enum Kind{ELLIPSOID, BOX, CAPSULE, CYLINDER}

const KIND_NAMES: = ["Ellipsoid", "Box", "Capsule", "Cylinder"]

const EDGE_ROUND: = 0.18

const DEFAULT_BLEND: = 0.25
const MIN_SIZE: = 0.05

const DEFAULT_MATERIAL: = &"skin"
const MAX_SIZE: = 3.0





class Prim:
	extends RefCounted
	var kind: int = Kind.ELLIPSOID
	var center: = Vector3.ZERO
	var rotation: = Vector3.ZERO
	var size: = Vector3.ONE
	var mirror: = true
	var material: StringName = DEFAULT_MATERIAL

	func basis() -> Basis:
		return Basis.from_euler(rotation, EULER_ORDER_YXZ)


	func twin() -> Prim:
		if not mirror or absf(center.x) < 0.001:
			return null
		var t: = Prim.new()
		t.kind = kind
		t.center = Vector3( - center.x, center.y, center.z)

		t.rotation = Vector3(rotation.x, - rotation.y, - rotation.z)
		t.size = size
		t.mirror = false
		t.material = material
		return t

	func copy() -> Prim:
		var c: = Prim.new()
		c.kind = kind
		c.center = center
		c.rotation = rotation
		c.size = size
		c.mirror = mirror
		c.material = material
		return c

	func to_dict() -> Dictionary:
		return {"k": kind, "c": [center.x, center.y, center.z], "r": [rotation.x, rotation.y, rotation.z], 
			"s": [size.x, size.y, size.z], "m": mirror, "mat": String(material)}

	static func from_dict(d: Dictionary) -> Prim:
		var p: = Prim.new()
		p.kind = clampi(int(d.get("k", 0)), 0, Kind.size() - 1)
		p.center = PrimBody._vec(d.get("c", []), Vector3.ZERO)
		p.rotation = PrimBody._vec(d.get("r", []), Vector3.ZERO)
		var s: = PrimBody._vec(d.get("s", []), Vector3.ONE)
		p.size = Vector3(clampf(s.x, MIN_SIZE, MAX_SIZE), clampf(s.y, MIN_SIZE, MAX_SIZE), clampf(s.z, MIN_SIZE, MAX_SIZE))
		p.mirror = (d.get("m", true) == true)
		p.material = StringName(str(d.get("mat", DEFAULT_MATERIAL)))
		return p


var shapes: Array[Prim] = []

var blend: = DEFAULT_BLEND



func expanded() -> Array[Prim]:
	_prepare()
	return _drawn



func sdf(p: Vector3) -> float:
	_prepare()
	var d: = 1000000000.0
	for i in _drawn.size():
		var q: = _inverses[i] * (p - _centers[i])
		var e: float
		if _kinds[i] == Kind.ELLIPSOID:

			var size: = _sizes[i]
			var e0: = (q / size).length()
			var e1: = (q / (size * size)).length()
			e = e0 * (e0 - 1.0) / e1 if e1 >= 1e-06 else - minf(size.x, minf(size.y, size.z))
		else:
			e = prim_sdf(_kinds[i], q, _sizes[i])

		if blend <= 0.0:
			d = minf(d, e)
		else:
			var h: = maxf(blend - absf(d - e), 0.0) / blend
			d = minf(d, e) - h * h * blend * 0.25
	return d






var _drawn: Array[Prim] = []
var _kinds: = PackedInt32Array()
var _centers: = PackedVector3Array()
var _sizes: = PackedVector3Array()
var _inverses: Array[Basis] = []
var _was: = PackedVector3Array()
var _was_flags: = PackedInt32Array()


func _prepare() -> void :
	var n: = shapes.size()
	var fresh: = _was_flags.size() == n
	if fresh:
		for i in n:
			var s: = shapes[i]
			if s.center != _was[i * 3] or s.rotation != _was[i * 3 + 1] or s.size != _was[i * 3 + 2]\
			or s.kind * 2 + int(s.mirror) != _was_flags[i]:
				fresh = false
				break
	if fresh:
		return
	_was.resize(n * 3)
	_was_flags.resize(n)
	_drawn.clear()
	for i in n:
		var s: = shapes[i]
		_was[i * 3] = s.center
		_was[i * 3 + 1] = s.rotation
		_was[i * 3 + 2] = s.size
		_was_flags[i] = s.kind * 2 + int(s.mirror)
		_drawn.append(s)
		var t: = s.twin()
		if t != null:
			_drawn.append(t)
	_kinds.resize(_drawn.size())
	_centers.resize(_drawn.size())
	_sizes.resize(_drawn.size())
	_inverses.clear()
	for i in _drawn.size():
		var d: = _drawn[i]
		_kinds[i] = d.kind
		_centers[i] = d.center
		_sizes[i] = d.size
		_inverses.append(d.basis().inverse())



func nearest(p: Vector3) -> int:
	var best: = -1
	var best_d: = 1000000000.0
	for i in shapes.size():
		var s: = shapes[i]
		var d: = prim_sdf(s.kind, s.basis().inverse() * (p - s.center), s.size)
		var t: = s.twin()
		if t != null:
			d = minf(d, prim_sdf(t.kind, t.basis().inverse() * (p - t.center), t.size))
		if d < best_d:
			best_d = d
			best = i
	return best



func snap(p: Vector3, steps: int = 8) -> Vector3:
	for i in steps:
		var d: = sdf(p)
		if absf(d) < 0.0005:
			break
		p -= normal(p) * d
	return p





func pin(p: Vector3) -> Dictionary:
	var index: = nearest(p)
	if index < 0:
		return {}
	var s: = shapes[index]
	var t: = s.twin()
	var on_twin: = t != null and _shape_distance(t, p) < _shape_distance(s, p)
	var frame: = t if on_twin else s
	return {"index": index, "twin": on_twin, "local": (frame.basis().inverse() * (p - frame.center)) / frame.size}




func unpin(where: Dictionary, fallback: Vector3) -> Vector3:
	var index: = int(where.get("index", -1))
	if index < 0 or index >= shapes.size():
		return snap(fallback)
	var s: = shapes[index]
	var frame: = s
	if (where.get("twin", false) == true) and s.twin() != null:
		frame = s.twin()
	return snap(frame.center + frame.basis() * ((where.get("local", Vector3.ZERO) as Vector3) * frame.size))


static func _shape_distance(s: Prim, p: Vector3) -> float:
	return prim_sdf(s.kind, s.basis().inverse() * (p - s.center), s.size)



func normal(p: Vector3) -> Vector3:
	var e: = 0.01
	var n: = Vector3(sdf(p + Vector3(e, 0, 0)) - sdf(p - Vector3(e, 0, 0)), 
		sdf(p + Vector3(0, e, 0)) - sdf(p - Vector3(0, e, 0)), 
		sdf(p + Vector3(0, 0, e)) - sdf(p - Vector3(0, 0, e)))
	return n.normalized() if n.length_squared() > 0.0 else Vector3.UP



func raycast(from: Vector3, dir: Vector3, max_distance: float = 40.0) -> Variant:
	var t: = 0.0
	dir = dir.normalized()
	for i in 160:
		var d: = sdf(from + dir * t)
		if d < 0.002:
			return from + dir * t

		t += maxf(d * 0.8, 0.002)
		if t > max_distance:
			break
	return null



func bounds() -> AABB:
	var box: = AABB()
	var first: = true
	for s in expanded():
		var b: = shape_bounds(s)
		box = b if first else box.merge(b)
		first = false
	return box.grow(blend * 0.5 + 0.02)


static func shape_bounds(s: Prim) -> AABB:
	var basis: = s.basis()
	var half: = Vector3(
		absf(basis.x.x) * s.size.x + absf(basis.y.x) * s.size.y + absf(basis.z.x) * s.size.z, 
		absf(basis.x.y) * s.size.x + absf(basis.y.y) * s.size.y + absf(basis.z.y) * s.size.z, 
		absf(basis.x.z) * s.size.x + absf(basis.y.z) * s.size.y + absf(basis.z.z) * s.size.z)
	return AABB(s.center - half, half * 2.0)




static func prim_sdf(kind: int, q: Vector3, size: Vector3) -> float:
	match kind:
		Kind.BOX:
			var r: = EDGE_ROUND * minf(size.x, minf(size.y, size.z))
			var b: = q.abs() - size + Vector3(r, r, r)
			return Vector3(maxf(b.x, 0.0), maxf(b.y, 0.0), maxf(b.z, 0.0)).length()\
			+ minf(maxf(b.x, maxf(b.y, b.z)), 0.0) - r
		Kind.CAPSULE:

			var r: = minf(size.x, size.z)
			var p: = Vector3(q.x * r / size.x, q.y, q.z * r / size.z)
			var half: = maxf(size.y - r, 0.0)
			p.y -= clampf(p.y, - half, half)
			return p.length() - r
		Kind.CYLINDER:
			var r: = minf(size.x, size.z)
			var e: = EDGE_ROUND * minf(r, size.y)
			var flat: = Vector2(q.x * r / size.x, q.z * r / size.z).length()
			var d: = Vector2(flat - r + e, absf(q.y) - size.y + e)
			return minf(maxf(d.x, d.y), 0.0) + Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length() - e

	var k0: = (q / size).length()
	var k1: = (q / (size * size)).length()
	if k1 < 1e-06:
		return - minf(size.x, minf(size.y, size.z))
	return k0 * (k0 - 1.0) / k1



static func smin(a: float, b: float, k: float) -> float:
	if k <= 0.0:
		return minf(a, b)
	var h: = maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25




func add(kind: int, center: Vector3, size: Vector3, rotation: = Vector3.ZERO, mirror: = true) -> Prim:
	var p: = Prim.new()
	p.kind = kind
	p.center = center
	p.size = size
	p.rotation = rotation
	p.mirror = mirror
	shapes.append(p)
	return p


func copy() -> PrimBody:
	var b: = PrimBody.new()
	b.blend = blend
	for s in shapes:
		b.shapes.append(s.copy())
	return b



static func default_creature() -> PrimBody:
	var b: = PrimBody.new()
	b.add(Kind.ELLIPSOID, Vector3(0, 0, -0.1), Vector3(0.7, 0.5, 0.95), Vector3.ZERO, false)
	b.add(Kind.ELLIPSOID, Vector3(0, 0.15, 0.85), Vector3(0.42, 0.38, 0.4), Vector3.ZERO, false)
	return b





static func from_circles(circles: PackedVector3Array, flatten: float = 0.75) -> PrimBody:
	var b: = PrimBody.new()
	var used: = {}
	for i in circles.size():
		if used.has(i):
			continue
		var c: = circles[i]
		var mirrored: = false
		if absf(c.x) > 0.05:
			for j in range(i + 1, circles.size()):
				var o: = circles[j]
				if not used.has(j) and absf(o.x + c.x) < 0.06 and absf(o.y - c.y) < 0.06 and absf(o.z - c.z) < 0.06:
					used[j] = true
					mirrored = true
					break
		used[i] = true
		var x: = absf(c.x) if mirrored else c.x
		b.add(Kind.ELLIPSOID, Vector3(x, 0.0, c.y), Vector3(c.z, c.z * flatten, c.z), Vector3.ZERO, mirrored)
	if b.shapes.is_empty():
		return default_creature()
	return b


func to_dict() -> Dictionary:
	var list: Array = []
	for s in shapes:
		list.append(s.to_dict())
	return {"shapes": list, "blend": blend}


static func from_dict(d: Dictionary) -> PrimBody:
	var b: = PrimBody.new()
	b.blend = clampf(float(d.get("blend", DEFAULT_BLEND)), 0.0, 1.0)
	for raw in d.get("shapes", []):
		if raw is Dictionary:
			b.shapes.append(Prim.from_dict(raw))
	return b


static func _vec(raw: Variant, fallback: Vector3) -> Vector3:
	if raw is Array and (raw as Array).size() >= 3:
		return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	return fallback
