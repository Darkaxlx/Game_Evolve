@tool
class_name BodyShape
extends RefCounted




const MAX_CIRCLES: = 16

const COVERAGE: = 0.97


var circles: = PackedVector3Array()

var bound: = 1.0



static func disc() -> BodyShape:
	var s: = BodyShape.new()
	s.circles.append(Vector3(0.0, 0.0, 1.0))
	return s




static func from_grid(dist: PackedFloat32Array, nx: int, nz: int, origin: Vector2, cell: float) -> BodyShape:
	var shape: = BodyShape.new()
	var inside: = PackedInt32Array()
	for idx in dist.size():
		if dist[idx] < 0.0:
			inside.append(idx)
	if inside.is_empty():
		return disc()
	var covered: = PackedByteArray()
	covered.resize(dist.size())
	var covered_count: = 0
	var goal: = int(ceil(inside.size() * COVERAGE))
	var bound: = 0.0
	while covered_count < goal and shape.circles.size() < MAX_CIRCLES:
		var best: = -1
		var best_depth: = 0.0
		for idx in inside:
			if covered[idx] == 0 and - dist[idx] > best_depth:
				best_depth = - dist[idx]
				best = idx
		if best < 0:
			break
		var bi: = best % nx
		@warning_ignore("integer_division")
		var bj: = best / nx
		var center: = origin + Vector2(bi, bj) * cell
		var r: = best_depth + cell * 0.5
		shape.circles.append(Vector3(center.x, center.y, r))
		bound = maxf(bound, center.length() + r)
		var span: = int(ceil(r / cell))
		for j in range(maxi(bj - span, 0), mini(bj + span, nz - 1) + 1):
			for i in range(maxi(bi - span, 0), mini(bi + span, nx - 1) + 1):
				var idx: = j * nx + i
				if covered[idx] == 0 and dist[idx] < 0.0 and Vector2(i - bi, j - bj).length() * cell <= r:
					covered[idx] = 1
					covered_count += 1
	shape.bound = bound
	return shape



func world(center: Vector2, yaw: float, scale: float) -> PackedVector3Array:
	var out: = PackedVector3Array()
	out.resize(circles.size())
	var cs: = cos(yaw)
	var sn: = sin(yaw)
	for i in circles.size():
		var c: = circles[i]
		out[i] = Vector3(center.x + (c.x * cs + c.y * sn) * scale, center.y + ( - c.x * sn + c.y * cs) * scale, c.z * scale)
	return out



static func point_to_world(local: Vector2, center: Vector2, yaw: float, scale: float) -> Vector2:
	var cs: = cos(yaw)
	var sn: = sin(yaw)
	return Vector2(center.x + (local.x * cs + local.y * sn) * scale, center.y + ( - local.x * sn + local.y * cs) * scale)



static func touches(world_circles: PackedVector3Array, p: Vector2, extra: float) -> bool:
	for c in world_circles:
		var dx: = p.x - c.x
		var dz: = p.y - c.y
		var reach: = c.z + extra
		if dx * dx + dz * dz <= reach * reach:
			return true
	return false




static func overlap(a: PackedVector3Array, b: PackedVector3Array) -> Vector3:
	var best: = Vector3(0.0, 0.0, - INF)
	for ca in a:
		for cb in b:
			var dx: = cb.x - ca.x
			var dz: = cb.y - ca.y
			var d2: = dx * dx + dz * dz
			var touch: = ca.z + cb.z
			if d2 >= touch * touch:
				continue
			var d: = sqrt(d2)
			var depth: = touch - d
			if depth > best.z:
				best = Vector3(dx / d, dz / d, depth) if d > 1e-06 else Vector3(1.0, 0.0, depth)
	return best
