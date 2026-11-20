@tool
class_name BodySculpt
extends RefCounted




const MIN_BRUSH: = 0.12
const MAX_BRUSH: = 0.8


const START_SLACK: = 0.35

const MASS_TOLERANCE: = 0.004

const AUTO_PLACE_FLAG: = &"auto_place_mass"

const MAX_STRETCH: = 4.0


static func can_start(plan: BodyPlan, p: Vector2, radius: float) -> bool:
	return BodyField.new(plan).distance(p) <= radius * START_SLACK



static func clamp_reach(p: Vector2, r: float) -> Vector2:
	return p.limit_length(maxf(BodyPlan.MAX_REACH - r, 0.0))




static func free_share(plan: BodyPlan) -> float:
	return maxf(plan.free_mass() / BodyPlan.mass_budget(), 0.0)






static func normalize(plan: BodyPlan) -> float:
	if not plan.is_clay():
		return 1.0
	var ratio: = plan.mass() / BodyPlan.mass_budget()
	if absf(ratio - 1.0) <= MASS_TOLERANCE:
		return 1.0
	var s: = 1.0 / sqrt(ratio)
	redistance(plan)
	var frames: = BodySockets.frames(plan)
	for id in plan.socket_positions.keys():
		var at: Vector2 = (frames[id] as Dictionary).at if frames.has(id) else plan.socket_positions[id]
		plan.socket_positions[id] = (at * s).limit_length(BodyPlan.MAX_REACH)
	var src: = plan.clay.duplicate()
	var n: = BodyPlan.CLAY_SIZE
	for j in n:
		for i in n:
			var p: = BodyPlan.clay_point(i, j)
			var d: = minf(BodyField.sample_clay(src, p / s) * s, BodyPlan.core_distance(p))
			plan.clay[j * n + i] = maxf(d, p.length() - BodyPlan.MAX_REACH)
	plan.touch()
	settle(plan)
	return ratio




static func placed_size(size: float, owned: float, ratio: float) -> float:
	var s: = minf(size * maxf(ratio, 1.0), owned)
	return owned if owned - s <= s * MASS_TOLERANCE else maxf(s, size)




static func prune_detached(plan: BodyPlan, base: PackedFloat32Array = PackedFloat32Array()) -> void :
	var n: = BodyPlan.CLAY_SIZE
	var grid: = plan.clay
	var reached: = PackedByteArray()
	reached.resize(grid.size())
	var mid: = int(n * 0.5)
	var stack: = PackedInt32Array([mid * n + mid])
	reached[mid * n + mid] = 1
	while not stack.is_empty():
		var idx: = stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		var i: = idx % n
		for nb: int in [idx - 1 if i > 0 else -1, idx + 1 if i < n - 1 else -1, idx - n, idx + n]:
			if nb >= 0 and nb < grid.size() and reached[nb] == 0 and grid[nb] < 0.0:
				reached[nb] = 1
				stack.append(nb)
	var outside: = BodyPlan.clay_cell()
	var cut: = false
	for idx in grid.size():
		if grid[idx] < 0.0 and reached[idx] == 0:
			grid[idx] = outside
			if not base.is_empty():
				base[idx] = maxf(base[idx], outside)
			cut = true
	if cut:
		plan.clay = grid
		plan.touch()








static func redistance(plan: BodyPlan) -> void :
	if not plan.is_clay():
		return
	var n: = BodyPlan.CLAY_SIZE
	var c: = BodyPlan.clay_cell()
	var e: = BodyPlan.CLAY_EXTENT
	var grid: = plan.clay
	var count: = grid.size()
	var near: = PackedVector2Array()
	near.resize(count)
	var dist: = PackedFloat32Array()
	dist.resize(count)
	dist.fill(INF)
	var keep: = PackedByteArray()
	keep.resize(count)

	for j in n:
		for i in n:
			var idx: = j * n + i
			var p: = Vector2( - e + i * c, - e + j * c)
			for step: int in [1, n]:
				if (step == 1 and i == n - 1) or (step == n and j == n - 1):
					continue
				var a: = grid[idx]
				var b: = grid[idx + step]
				if (a < 0.0) == (b < 0.0):
					continue
				var edge: = Vector2(c, 0.0) if step == 1 else Vector2(0.0, c)
				var q: = p + edge * (a / (a - b))
				for k: int in [0, 1]:
					var at: = idx + step * k
					keep[at] = 1
					var d: = (p + edge * k).distance_to(q)
					if d < dist[at]:
						dist[at] = d
						near[at] = q


	for dir: Vector2i in [Vector2i(1, 1), Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1)]:
		_sweep(dir, near, dist)
	for idx in count:
		if keep[idx] == 0 and dist[idx] < INF:
			grid[idx] = - dist[idx] if grid[idx] < 0.0 else dist[idx]
	plan.clay = grid
	plan.touch()




static func _sweep(dir: Vector2i, near: PackedVector2Array, dist: PackedFloat32Array) -> void :
	var n: = BodyPlan.CLAY_SIZE
	var c: = BodyPlan.clay_cell()
	var e: = BodyPlan.CLAY_EXTENT
	var j: = 0 if dir.y > 0 else n - 1
	while j >= 0 and j < n:
		var row: = j - dir.y
		var i: = 0 if dir.x > 0 else n - 1
		while i >= 0 and i < n:
			var p: = Vector2( - e + i * c, - e + j * c)
			var idx: = j * n + i
			if row >= 0 and row < n:
				for k: int in [-1, 0, 1]:
					if i + k >= 0 and i + k < n:
						_relax(idx, row * n + i + k, p, near, dist)
			var prev: = i - dir.x
			if prev >= 0 and prev < n:
				_relax(idx, j * n + prev, p, near, dist)
			i += dir.x
		j += dir.y


static func _relax(idx: int, from: int, p: Vector2, near: PackedVector2Array, dist: PackedFloat32Array) -> void :
	if dist[from] == INF:
		return
	var d: = p.distance_to(near[from])
	if d < dist[idx]:
		dist[idx] = d
		near[idx] = near[from]





static func settle(plan: BodyPlan) -> void :
	if not plan.is_clay():
		return
	redistance(plan)
	var budget: = BodyPlan.mass_budget()
	for attempt in 3:
		if absf(plan.mass() - budget) <= budget * MASS_TOLERANCE:
			return
		var original: = plan.clay.duplicate()
		var lo: = -0.8
		var hi: = 0.8
		for i in 18:
			var mid: = (lo + hi) * 0.5
			_offset(plan, original, mid)
			if plan.mass() < budget:
				lo = mid
			else:
				hi = mid
		_offset(plan, original, (lo + hi) * 0.5)
		prune_detached(plan)
	plan.touch()




static func _offset(plan: BodyPlan, original: PackedFloat32Array, delta: float) -> void :
	var n: = BodyPlan.CLAY_SIZE
	for j in n:
		for i in n:
			var idx: = j * n + i
			var p: = BodyPlan.clay_point(i, j)
			var d: = minf(original[idx] - delta, BodyPlan.core_distance(p))
			plan.clay[idx] = maxf(d, p.length() - BodyPlan.MAX_REACH)



static func aspect(plan: BodyPlan) -> float:
	if not plan.is_clay():
		return 1.0
	var lo: = Vector2(INF, INF)
	var hi: = Vector2( - INF, - INF)
	var n: = BodyPlan.CLAY_SIZE
	for j in n:
		for i in n:
			if plan.clay[j * n + i] < 0.0:
				var p: = BodyPlan.clay_point(i, j)
				lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
				hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	if lo.x == INF:
		return 1.0
	var c: = BodyPlan.clay_cell()
	return (hi.y - lo.y + c) / maxf(hi.x - lo.x + c, c)






static func lengthen(plan: BodyPlan, target: float) -> bool:
	var now: = aspect(plan)
	if not plan.is_clay() or now >= target * 0.97:
		return false
	var k: = sqrt(minf(target / now, MAX_STRETCH))
	redistance(plan)
	for id in plan.socket_positions.keys():
		var at: Vector2 = plan.socket_positions[id]
		plan.socket_positions[id] = Vector2(at.x / k, at.y * k).limit_length(BodyPlan.MAX_REACH)
	var src: = plan.clay.duplicate()
	var n: = BodyPlan.CLAY_SIZE
	for j in n:
		for i in n:
			var p: = BodyPlan.clay_point(i, j)


			var d: = minf(BodyField.sample_clay(src, Vector2(p.x * k, p.y / k)) / k, BodyPlan.core_distance(p))
			plan.clay[j * n + i] = maxf(d, p.length() - BodyPlan.MAX_REACH)
	plan.touch()
	settle(plan)
	return true



static func reset_shape(plan: BodyPlan) -> void :
	plan.clay = BodyPlan.default_player().clay
	plan.touch()
