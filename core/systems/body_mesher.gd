@tool
class_name BodyMesher
extends RefCounted










const FAR: = 1000000000.0




static func build(plan: BodyPlan, cell: float = 0.07) -> ArrayMesh:
	var r: = clay_raster(BodyField.new(plan), plan.height) if plan.is_clay() else raster(plan, cell)
	return triangulate(r) if not r.is_empty() else ArrayMesh.new()



static func clay_raster(field: BodyField, squash: float) -> Dictionary:
	var heights: = field.clay_heights().duplicate()
	for i in heights.size():
		heights[i] *= squash
	return {
		"dist": field.clay_grid(), "heights": heights, "local_r": field.clay_radii(), 
		"origin": Vector2( - BodyPlan.CLAY_EXTENT, - BodyPlan.CLAY_EXTENT), 
		"nx": BodyPlan.CLAY_SIZE, "nz": BodyPlan.CLAY_SIZE, "cell": BodyPlan.clay_cell(), "squash": squash, 
	}




static func raster(plan: BodyPlan, cell: float) -> Dictionary:
	var strokes: = plan.expanded()
	if strokes.is_empty():
		return {}
	var k: = maxf(plan.smoothing, 0.001)
	var margin: = k + cell * 3.0
	var field_box: = BodyField.new(plan).bounds().grow(margin)
	var origin: = field_box.position
	var nx: = int(ceil(field_box.size.x / cell)) + 1
	var nz: = int(ceil(field_box.size.y / cell)) + 1
	var total: = nx * nz

	var dist: = PackedFloat32Array()
	dist.resize(total)
	dist.fill(FAR)

	var near_d: = PackedFloat32Array()
	near_d.resize(total * 3)
	near_d.fill(FAR)
	var near_r: = PackedFloat32Array()
	near_r.resize(total * 3)
	near_r.fill(1.0)
	var near_a: = PackedFloat32Array()
	near_a.resize(total * 3)
	near_a.fill(FAR)



	var sd: = PackedFloat32Array()
	var sr: = PackedFloat32Array()
	var sa: = PackedFloat32Array()
	for s in strokes:
		var box: = _stroke_box(s).grow(margin)
		var i0: = clampi(int(floor((box.position.x - origin.x) / cell)), 0, nx - 1)
		var j0: = clampi(int(floor((box.position.y - origin.y) / cell)), 0, nz - 1)
		var i1: = clampi(int(ceil((box.end.x - origin.x) / cell)), 0, nx - 1)
		var j1: = clampi(int(ceil((box.end.y - origin.y) / cell)), 0, nz - 1)
		var w: = i1 - i0 + 1
		var h: = j1 - j0 + 1
		sd.resize(w * h)
		sd.fill(FAR)
		sr.resize(w * h)
		sa.resize(w * h)
		var count: = maxi(s.size() - 1, 1)
		for e in count:
			var a: = s[e]
			var b: = s[mini(e + 1, s.size() - 1)]
			var ebox: = Rect2(minf(a.x - a.z, b.x - b.z), minf(a.y - a.z, b.y - b.z), 0.0, 0.0)
			ebox.end = Vector2(maxf(a.x + a.z, b.x + b.z), maxf(a.y + a.z, b.y + b.z))
			ebox = ebox.grow(margin)
			var ei0: = clampi(int(floor((ebox.position.x - origin.x) / cell)), i0, i1)
			var ej0: = clampi(int(floor((ebox.position.y - origin.y) / cell)), j0, j1)
			var ei1: = clampi(int(ceil((ebox.end.x - origin.x) / cell)), i0, i1)
			var ej1: = clampi(int(ceil((ebox.end.y - origin.y) / cell)), j0, j1)
			for j in range(ej0, ej1 + 1):
				var pz: = origin.y + j * cell
				var row: = (j - j0) * w
				for i in range(ei0, ei1 + 1):
					var p: = Vector2(origin.x + i * cell, pz)
					var ev: = BodyField.segment_eval(p, a, b)
					var idx: = row + i - i0
					if ev.x < sd[idx]:
						sd[idx] = ev.x
						sr[idx] = ev.y
						sa[idx] = ev.z
		for j in h:
			for i in w:
				var sidx: = j * w + i
				var d: = sd[sidx]
				if d >= FAR:
					continue
				var gidx: = (j + j0) * nx + i + i0
				var cur: = dist[gidx]
				dist[gidx] = d if cur >= FAR else BodyField.smin(cur, d, k)

				var base: = gidx * 3
				var slot: = 3
				while slot > 0 and d < near_d[base + slot - 1]:
					slot -= 1
				if slot < 3:
					for m in range(2, slot, -1):
						near_d[base + m] = near_d[base + m - 1]
						near_r[base + m] = near_r[base + m - 1]
						near_a[base + m] = near_a[base + m - 1]
					near_d[base + slot] = d
					near_r[base + slot] = sr[sidx]
					near_a[base + slot] = sa[sidx]


	var squash: = plan.height
	var heights: = PackedFloat32Array()
	heights.resize(total)
	var local_r: = PackedFloat32Array()
	local_r.resize(total)
	for idx in total:
		var base: = idx * 3
		local_r[idx] = near_r[base]
		if dist[idx] < 0.0:
			heights[idx] = BodyField.tube_height(near_a[base], near_r[base], near_a[base + 1], near_r[base + 1], 
				near_a[base + 2], near_r[base + 2], k) * squash
	return {
		"dist": dist, "heights": heights, "local_r": local_r, "origin": origin, 
		"nx": nx, "nz": nz, "cell": cell, "squash": squash, 
	}



static func triangulate(r: Dictionary) -> ArrayMesh:
	var mesh: = ArrayMesh.new()
	var dist: PackedFloat32Array = r.dist
	var heights: PackedFloat32Array = r.heights
	var local_r: PackedFloat32Array = r.local_r
	var origin: Vector2 = r.origin
	var nx: int = r.nx
	var nz: int = r.nz
	var cell: float = r.cell
	var squash: float = r.squash
	var total: = nx * nz
	var verts: = PackedVector3Array()
	var normals: = PackedVector3Array()
	var top: = PackedInt32Array()
	var corner_vert: = PackedInt32Array()
	corner_vert.resize(total)
	corner_vert.fill(-1)
	var hedge_vert: = PackedInt32Array()
	hedge_vert.resize(total)
	hedge_vert.fill(-1)
	var vedge_vert: = PackedInt32Array()
	vedge_vert.resize(total)
	vedge_vert.fill(-1)
	var rim: = PackedByteArray()

	for j in nz - 1:
		for i in nx - 1:
			var c0: = j * nx + i
			var c1: = c0 + 1
			var c2: = c0 + nx + 1
			var c3: = c0 + nx
			var d0: = dist[c0]
			var d1: = dist[c1]
			var d2: = dist[c2]
			var d3: = dist[c3]
			if d0 >= 0.0 and d1 >= 0.0 and d2 >= 0.0 and d3 >= 0.0:
				continue


			var corners: = [c0, c1, c2, c3]
			var ds: = [d0, d1, d2, d3]
			var poly: = PackedInt32Array()
			var crossing: = PackedInt32Array([-1, -1, -1, -1])
			for e in 4:
				var ca: int = corners[e]
				var da: float = ds[e]
				var db: float = ds[(e + 1) % 4]
				if da < 0.0:
					poly.append(_corner_vertex(ca, nx, origin, cell, heights, dist, local_r, corner_vert, verts, normals, rim, squash))
				if (da < 0.0) != (db < 0.0):
					var v: = _edge_vertex(e, i, j, nx, origin, cell, dist, hedge_vert, vedge_vert, verts, normals, rim)
					crossing[e] = v
					poly.append(v)
			var saddle: = (d0 < 0.0) == (d2 < 0.0) and (d1 < 0.0) == (d3 < 0.0) and (d0 < 0.0) != (d1 < 0.0)
			if saddle and (d0 + d1 + d2 + d3) * 0.25 >= 0.0:

				var inside: = 0 if d0 < 0.0 else 1
				for corner: int in [inside, inside + 2]:
					var cv: = corner_vert[corners[corner]]
					top.append_array([crossing[(corner + 3) % 4], cv, crossing[corner]])
				continue
			for t in range(1, poly.size() - 1):
				top.append_array([poly[0], poly[t], poly[t + 1]])


	var below: = PackedInt32Array()
	below.resize(verts.size())
	var top_count: = verts.size()
	for v in top_count:
		if rim[v] == 1:
			below[v] = v
		else:
			below[v] = verts.size()
			var p: = verts[v]
			var n: = normals[v]
			verts.append(Vector3(p.x, - p.y, p.z))
			normals.append(Vector3(n.x, - n.y, n.z))
	var indices: = top.duplicate()
	for t in range(0, top.size(), 3):
		indices.append_array([below[top[t]], below[top[t + 2]], below[top[t + 1]]])

	var arrays: = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	if not indices.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _stroke_box(s: PackedVector3Array) -> Rect2:
	var box: = Rect2(s[0].x - s[0].z, s[0].y - s[0].z, s[0].z * 2.0, s[0].z * 2.0)
	for p in s:
		box = box.merge(Rect2(p.x - p.z, p.y - p.z, p.z * 2.0, p.z * 2.0))
	return box




static func _corner_vertex(c: int, nx: int, origin: Vector2, cell: float, heights: PackedFloat32Array, 
		dist: PackedFloat32Array, local_r: PackedFloat32Array, corner_vert: PackedInt32Array, 
		verts: PackedVector3Array, normals: PackedVector3Array, rim: PackedByteArray, squash: float) -> int:
	if corner_vert[c] >= 0:
		return corner_vert[c]
	var i: = c % nx
	@warning_ignore("integer_division")
	var j: = c / nx
	var h: = heights[c]
	var total: = heights.size()
	var l: = c - 1 if i > 0 else c
	var r: = c + 1 if i < nx - 1 else c
	var u: = c - nx if c - nx >= 0 else c
	var dn: = c + nx if c + nx < total else c

	var dhdx: = (heights[r] - heights[l]) / (cell * float(r - l))
	var dhdz: = (heights[dn] - heights[u]) / (cell * (2.0 if u != c and dn != c else 1.0))
	var n_grid: = Vector3( - dhdx, 1.0, - dhdz).normalized()


	var g: = Vector2(dist[r] - dist[l], dist[dn] - dist[u])
	g = g.normalized() if g.length_squared() > 1e-12 else Vector2.ZERO
	var depth: = - dist[c]
	var a: = local_r[c]
	var q: = h / maxf(squash, 0.001)
	var slope: = squash * maxf(a - depth, 0.0)
	var n_rim: = Vector3(slope * g.x, q, slope * g.y).normalized()
	var w: = clampf((depth - cell) / (cell * 2.0), 0.0, 1.0)
	var n: = n_rim.lerp(n_grid, w).normalized()
	var v: = verts.size()
	verts.append(Vector3(origin.x + i * cell, h, origin.y + j * cell))
	normals.append(n if n.is_finite() and n.length_squared() > 0.5 else Vector3.UP)
	rim.append(0)
	corner_vert[c] = v
	return v



static func _edge_vertex(e: int, i: int, j: int, nx: int, origin: Vector2, cell: float, 
		dist: PackedFloat32Array, hedge_vert: PackedInt32Array, vedge_vert: PackedInt32Array, 
		verts: PackedVector3Array, normals: PackedVector3Array, rim: PackedByteArray) -> int:
	var a: int
	var b: int
	var table: PackedInt32Array
	var key: int
	match e:
		0:
			a = j * nx + i
			b = a + 1
			table = hedge_vert
			key = a
		1:
			a = j * nx + i + 1
			b = a + nx
			table = vedge_vert
			key = a
		2:
			a = (j + 1) * nx + i + 1
			b = a - 1
			table = hedge_vert
			key = b
		_:
			a = (j + 1) * nx + i
			b = a - nx
			table = vedge_vert
			key = b
	if table[key] >= 0:
		return table[key]
	var da: = dist[a]
	var db: = dist[b]
	var t: = clampf(da / (da - db), 0.0, 1.0)
	@warning_ignore("integer_division")
	var pa: = Vector2(origin.x + (a % nx) * cell, origin.y + (a / nx) * cell)
	@warning_ignore("integer_division")
	var pb: = Vector2(origin.x + (b % nx) * cell, origin.y + (b / nx) * cell)
	var p: = pa.lerp(pb, t)
	var g: = _grid_gradient(a, nx, dist).lerp(_grid_gradient(b, nx, dist), t)
	g = g.normalized() if g.length_squared() > 1e-12 else Vector2(0.0, 1.0)
	var v: = verts.size()
	verts.append(Vector3(p.x, 0.0, p.y))
	normals.append(Vector3(g.x, 0.0, g.y))
	rim.append(1)
	table[key] = v
	return v


static func _grid_gradient(c: int, nx: int, dist: PackedFloat32Array) -> Vector2:
	var total: = dist.size()
	var i: = c % nx
	var l: = c - 1 if i > 0 else c
	var r: = c + 1 if i < nx - 1 else c
	var u: = c - nx if c - nx >= 0 else c
	var dn: = c + nx if c + nx < total else c
	var g: = Vector2(dist[r] - dist[l], dist[dn] - dist[u])
	return g.normalized() if g.length_squared() > 1e-12 else Vector2.ZERO
