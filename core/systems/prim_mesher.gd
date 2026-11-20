@tool
class_name PrimMesher
extends RefCounted








const FAR: = 1000000.0



class Result:
	extends RefCounted
	var mesh: ArrayMesh
	var volume: = 0.0
	var shape: BodyShape
	var bounds: = AABB()
	var cell: = 0.1
	var vertex_count: = 0





static func build(body: PrimBody, resolution: int = 40, slots: Dictionary = {}) -> Result:
	var out: = Result.new()
	var box: = body.bounds()
	var longest: = maxf(box.size.x, maxf(box.size.y, box.size.z))
	var cell: = longest / float(maxi(resolution, 4))
	out.cell = cell

	var origin: = box.position - Vector3.ONE * cell
	var nx: = int(ceil(box.size.x / cell)) + 3
	var ny: = int(ceil(box.size.y / cell)) + 3
	var nz: = int(ceil(box.size.z / cell)) + 3
	var grid: = PackedFloat32Array()
	grid.resize(nx * ny * nz)
	grid.fill(FAR)
	_splat(body, grid, origin, cell, nx, ny, nz)
	out.volume = _volume(grid, cell)
	out.shape = _footprint(grid, origin, cell, nx, ny, nz)
	var mesh: = _surface_nets(grid, origin, cell, nx, ny, nz, out, body, slots)
	out.mesh = mesh
	return out



static func _splat(body: PrimBody, grid: PackedFloat32Array, origin: Vector3, cell: float, 
		nx: int, ny: int, nz: int) -> void :
	var k: = body.blend
	var pad: = k + cell * 2.0
	for s in body.expanded():
		var inv: = s.basis().inverse()
		var b: = PrimBody.shape_bounds(s).grow(pad)
		var i0: = clampi(int(floor((b.position.x - origin.x) / cell)), 0, nx - 1)
		var j0: = clampi(int(floor((b.position.y - origin.y) / cell)), 0, ny - 1)
		var k0: = clampi(int(floor((b.position.z - origin.z) / cell)), 0, nz - 1)
		var i1: = clampi(int(ceil((b.end.x - origin.x) / cell)), 0, nx - 1)
		var j1: = clampi(int(ceil((b.end.y - origin.y) / cell)), 0, ny - 1)
		var k1: = clampi(int(ceil((b.end.z - origin.z) / cell)), 0, nz - 1)
		var kind: = s.kind
		var size: = s.size
		var center: = s.center



		var step_x: = inv * Vector3(cell, 0.0, 0.0)
		var step_y: = inv * Vector3(0.0, cell, 0.0)
		var step_z: = inv * Vector3(0.0, 0.0, cell)
		var q0: = inv * (origin + Vector3(i0, j0, k0) * cell - center)
		var ellipsoid: = kind == PrimBody.Kind.ELLIPSOID
		var inv_size: = Vector3.ONE / size
		var inv_size2: = inv_size * inv_size
		var deep: = - minf(size.x, minf(size.y, size.z))
		for kk in range(k0, k1 + 1):
			var qk: = q0 + step_z * float(kk - k0)
			for jj in range(j0, j1 + 1):
				var q: = qk + step_y * float(jj - j0)
				var row: = (kk * ny + jj) * nx
				for ii in range(i0, i1 + 1):
					var d: float
					if ellipsoid:
						var e0: = (q * inv_size).length()
						var e1: = (q * inv_size2).length()
						d = e0 * (e0 - 1.0) / e1 if e1 >= 1e-06 else deep
					else:
						d = PrimBody.prim_sdf(kind, q, size)
					q += step_x
					var idx: = row + ii
					var a: = grid[idx]
					if k > 0.0:
						var h: = maxf(k - absf(a - d), 0.0) / k
						grid[idx] = minf(a, d) - h * h * k * 0.25
					else:
						grid[idx] = minf(a, d)


static func _volume(grid: PackedFloat32Array, cell: float) -> float:
	var inside: = 0
	for v in grid:
		if v < 0.0:
			inside += 1
	return float(inside) * cell * cell * cell



static func _footprint(grid: PackedFloat32Array, origin: Vector3, cell: float, 
		nx: int, ny: int, nz: int) -> BodyShape:
	var flat: = PackedFloat32Array()
	flat.resize(nx * nz)
	for kk in nz:
		for ii in nx:
			var m: = FAR
			for jj in ny:
				m = minf(m, grid[(kk * ny + jj) * nx + ii])
			flat[kk * nx + ii] = m
	return BodyShape.from_grid(flat, nx, nz, Vector2(origin.x, origin.z), cell)




static func _surface_nets(grid: PackedFloat32Array, origin: Vector3, cell: float, 
		nx: int, ny: int, nz: int, out: Result, body: PrimBody, slots: Dictionary) -> ArrayMesh:
	var cells: = PackedInt32Array()
	cells.resize(nx * ny * nz)
	cells.fill(-1)
	var verts: = PackedVector3Array()
	var normals: = PackedVector3Array()
	var sx: = 1
	var sy: = nx
	var sz: = nx * ny
	var lo: = Vector3.ONE * FAR
	var hi: = - Vector3.ONE * FAR

	var offs: = PackedInt32Array([0, sx, sy, sx + sy, sz, sx + sz, sy + sz, sx + sy + sz])
	var corner_at: = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), 
		Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(0, 1, 1), Vector3(1, 1, 1)])
	var edge_a: = PackedInt32Array([0, 2, 4, 6, 0, 1, 4, 5, 0, 1, 2, 3])
	var edge_b: = PackedInt32Array([1, 3, 5, 7, 2, 3, 6, 7, 4, 5, 6, 7])




	var clear: = cell * 3.0
	var vals: = PackedFloat32Array()
	vals.resize(8)
	for kk in nz - 1:
		for jj in ny - 1:
			var row: = (kk * ny + jj) * nx
			for ii in nx - 1:
				var base: = row + ii
				if absf(grid[base]) > clear:
					continue
				var neg: = 0
				for c in 8:
					var v: = grid[base + offs[c]]
					vals[c] = v
					if v < 0.0:
						neg += 1
				if neg == 0 or neg == 8:
					continue
				var sum: = Vector3.ZERO
				var count: = 0
				for e in 12:
					var a: = vals[edge_a[e]]
					var b: = vals[edge_b[e]]
					if (a < 0.0) != (b < 0.0):
						sum += corner_at[edge_a[e]].lerp(corner_at[edge_b[e]], a / (a - b))
						count += 1
				var p: = origin + (Vector3(ii, jj, kk) + sum / float(count)) * cell
				cells[base] = verts.size()
				verts.append(p)
				normals.append(_gradient(grid, origin, cell, nx, ny, nz, p))
				lo = lo.min(p)
				hi = hi.max(p)
	var indices: = PackedInt32Array()

	for kk in range(1, nz - 1):
		for jj in range(1, ny - 1):
			for ii in range(1, nx - 1):
				var idx: = (kk * ny + jj) * nx + ii
				if absf(grid[idx]) > clear:
					continue
				var inside: = grid[idx] < 0.0

				if (grid[idx + sx] < 0.0) != inside:
					_quad(indices, cells, idx, idx - sy, idx - sy - sz, idx - sz, inside)
				if (grid[idx + sy] < 0.0) != inside:
					_quad(indices, cells, idx, idx - sz, idx - sz - sx, idx - sx, inside)
				if (grid[idx + sz] < 0.0) != inside:
					_quad(indices, cells, idx, idx - sx, idx - sx - sy, idx - sy, inside)
	out.vertex_count = verts.size()
	if verts.is_empty() or indices.is_empty():
		return null
	out.bounds = AABB(lo, hi - lo)
	var arrays: = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var weights: = material_weights(body, verts, slots, maxf(body.blend * 0.35, cell))
	arrays[Mesh.ARRAY_COLOR] = weights[0]
	arrays[Mesh.ARRAY_TEX_UV] = weights[1]
	arrays[Mesh.ARRAY_TEX_UV2] = weights[2]
	var mesh: = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _quad(indices: PackedInt32Array, cells: PackedInt32Array, a: int, b: int, c: int, d: int, 
		flip: bool) -> void :
	var va: = cells[a]
	var vb: = cells[b]
	var vc: = cells[c]
	var vd: = cells[d]
	if va < 0 or vb < 0 or vc < 0 or vd < 0:
		return

	if flip:
		indices.append_array([va, vc, vb, va, vd, vc])
	else:
		indices.append_array([va, vb, vc, va, vc, vd])



static func _gradient(grid: PackedFloat32Array, origin: Vector3, cell: float, 
		nx: int, ny: int, nz: int, p: Vector3) -> Vector3:
	var h: = cell * 0.5
	var n: = Vector3(
		_sample(grid, origin, cell, nx, ny, nz, p + Vector3(h, 0, 0)) - _sample(grid, origin, cell, nx, ny, nz, p - Vector3(h, 0, 0)), 
		_sample(grid, origin, cell, nx, ny, nz, p + Vector3(0, h, 0)) - _sample(grid, origin, cell, nx, ny, nz, p - Vector3(0, h, 0)), 
		_sample(grid, origin, cell, nx, ny, nz, p + Vector3(0, 0, h)) - _sample(grid, origin, cell, nx, ny, nz, p - Vector3(0, 0, h)))
	return n.normalized() if n.length_squared() > 0.0 else Vector3.UP


static func _sample(grid: PackedFloat32Array, origin: Vector3, cell: float, 
		nx: int, ny: int, nz: int, p: Vector3) -> float:
	var g: = (p - origin) / cell
	var i: = clampi(int(floor(g.x)), 0, nx - 2)
	var j: = clampi(int(floor(g.y)), 0, ny - 2)
	var k: = clampi(int(floor(g.z)), 0, nz - 2)
	var f: = Vector3(clampf(g.x - i, 0.0, 1.0), clampf(g.y - j, 0.0, 1.0), clampf(g.z - k, 0.0, 1.0))
	var sy: = nx
	var sz: = nx * ny
	var base: = (k * ny + j) * nx + i
	var c00: = lerpf(minf(grid[base], 1.0), minf(grid[base + 1], 1.0), f.x)
	var c10: = lerpf(minf(grid[base + sy], 1.0), minf(grid[base + sy + 1], 1.0), f.x)
	var c01: = lerpf(minf(grid[base + sz], 1.0), minf(grid[base + sz + 1], 1.0), f.x)
	var c11: = lerpf(minf(grid[base + sz + sy], 1.0), minf(grid[base + sz + sy + 1], 1.0), f.x)
	return lerpf(lerpf(c00, c10, f.y), lerpf(c01, c11, f.y), f.z)





static func material_weights(body: PrimBody, verts: PackedVector3Array, slots: Dictionary, softness: float) -> Array:
	var shapes: = body.expanded()
	var inverses: Array[Basis] = []
	var shape_slots: = PackedInt32Array()
	for s in shapes:
		inverses.append(s.basis().inverse())
		shape_slots.append(clampi(int(slots.get(s.material, 0)), 0, 7))
	var colors: = PackedColorArray()
	var uv: = PackedVector2Array()
	var uv2: = PackedVector2Array()
	colors.resize(verts.size())
	uv.resize(verts.size())
	uv2.resize(verts.size())

	var one: = true
	for i in shape_slots.size():
		one = one and shape_slots[i] == shape_slots[0]
	if one:
		var all: = PackedFloat32Array()
		all.resize(8)
		all[shape_slots[0] if not shape_slots.is_empty() else 0] = 1.0
		colors.fill(Color(all[0], all[1], all[2], all[3]))
		uv.fill(Vector2(all[4], all[5]))
		uv2.fill(Vector2(all[6], all[7]))
		return [colors, uv, uv2]
	var centers: = PackedVector3Array()
	var sizes: = PackedVector3Array()
	var ellipsoid: = PackedByteArray()
	for s in shapes:
		centers.append(s.center)
		sizes.append(s.size)
		ellipsoid.append(1 if s.kind == PrimBody.Kind.ELLIPSOID else 0)
	var dist: = PackedFloat32Array()
	dist.resize(shapes.size())
	var w: = PackedFloat32Array()
	w.resize(8)
	for vi in verts.size():
		var p: = verts[vi]
		var nearest: = 1000000000.0
		for i in shapes.size():
			var q: = inverses[i] * (p - centers[i])
			if ellipsoid[i] == 1:
				var size: = sizes[i]
				var e0: = (q / size).length()
				var e1: = (q / (size * size)).length()
				dist[i] = e0 * (e0 - 1.0) / e1 if e1 >= 1e-06 else - minf(size.x, minf(size.y, size.z))
			else:
				dist[i] = PrimBody.prim_sdf(shapes[i].kind, q, sizes[i])
			nearest = minf(nearest, dist[i])
		w.fill(0.0)
		var total: = 0.0
		for i in shapes.size():
			var k: = exp( - (dist[i] - nearest) / softness)
			w[shape_slots[i]] += k
			total += k
		for j in 8:
			w[j] /= total
		colors[vi] = Color(w[0], w[1], w[2], w[3])
		uv[vi] = Vector2(w[4], w[5])
		uv2[vi] = Vector2(w[6], w[7])
	return [colors, uv, uv2]
