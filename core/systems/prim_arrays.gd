class_name PrimArrays
extends RefCounted









static func sphere(radius: float, height: float, radial: int, rings: int, hemisphere: = false) -> Array:
	var verts: = PackedVector3Array()
	var normals: = PackedVector3Array()
	var uvs: = PackedVector2Array()
	var indices: = PackedInt32Array()
	var half: = height if hemisphere else height * 0.5
	var rows: = rings + 2
	for j in rows:
		var v: = float(j) / float(rows - 1)
		var phi: = v * PI
		var y: = half * cos(phi)
		if hemisphere:

			phi = PI * 0.5 * float(mini(j, rings)) / float(rings + 1)
			y = 0.0 if j == rows - 1 else half * cos(phi)
		var w: = sin(phi)
		for i in radial + 1:
			var u: = float(i) / float(radial)
			var a: = u * TAU
			var p: = Vector3(sin(a) * w * radius, y, cos(a) * w * radius)
			verts.append(p)
			normals.append(Vector3(p.x / (radius * radius), p.y / (half * half), p.z / (radius * radius)).normalized() if p.length_squared() > 0.0 else Vector3.UP)
			uvs.append(Vector2(u, v))
	_grid(indices, rows, radial + 1)
	return _pack(verts, normals, uvs, indices)



static func cylinder(top_radius: float, bottom_radius: float, height: float, radial: int, rings: int) -> Array:
	var verts: = PackedVector3Array()
	var normals: = PackedVector3Array()
	var uvs: = PackedVector2Array()
	var indices: = PackedInt32Array()
	var rows: = rings + 2
	var slope: = (bottom_radius - top_radius) / maxf(height, 1e-06)
	for j in rows:
		var v: = float(j) / float(rows - 1)
		var y: = height * 0.5 - v * height
		var r: = lerpf(top_radius, bottom_radius, v)
		for i in radial + 1:
			var u: = float(i) / float(radial)
			var a: = u * TAU
			verts.append(Vector3(sin(a) * r, y, cos(a) * r))
			normals.append(Vector3(sin(a), slope, cos(a)).normalized())
			uvs.append(Vector2(u, v * 0.5))
	_grid(indices, rows, radial + 1)
	for cap: Array in [[top_radius, height * 0.5, 1.0], [bottom_radius, - height * 0.5, -1.0]]:
		var r: float = cap[0]
		if r <= 0.0:
			continue
		var center: = verts.size()
		verts.append(Vector3(0.0, cap[1], 0.0))
		normals.append(Vector3(0.0, cap[2], 0.0))
		uvs.append(Vector2(0.75, 0.75))
		for i in radial + 1:
			var a: = float(i) / float(radial) * TAU
			verts.append(Vector3(sin(a) * r, cap[1], cos(a) * r))
			normals.append(Vector3(0.0, cap[2], 0.0))
			uvs.append(Vector2(0.75 + sin(a) * 0.25, 0.75 + cos(a) * 0.25))
		for i in radial:
			if float(cap[2]) > 0.0:
				indices.append_array([center, center + 1 + i, center + 2 + i])
			else:
				indices.append_array([center, center + 2 + i, center + 1 + i])
	return _pack(verts, normals, uvs, indices)



static func capsule(radius: float, height: float, radial: int, rings: int) -> Array:
	var verts: = PackedVector3Array()
	var normals: = PackedVector3Array()
	var uvs: = PackedVector2Array()
	var indices: = PackedInt32Array()
	var straight: = maxf(height - radius * 2.0, 0.0) * 0.5

	var steps: = rings + 1
	var rows: = 0
	for half in 2:
		for j in steps + 1:
			var t: = float(j) / float(steps)
			var phi: = t * PI * 0.5 if half == 0 else PI * 0.5 + t * PI * 0.5
			var y: = cos(phi) * radius + (straight if half == 0 else - straight)
			var w: = sin(phi)
			for i in radial + 1:
				var u: = float(i) / float(radial)
				var a: = u * TAU
				verts.append(Vector3(sin(a) * w * radius, y, cos(a) * w * radius))
				normals.append(Vector3(sin(a) * w, cos(phi), cos(a) * w).normalized())
				uvs.append(Vector2(u, (y + height * 0.5) / maxf(height, 1e-06)))
			rows += 1
	_grid(indices, rows, radial + 1)
	return _pack(verts, normals, uvs, indices)



static func transformed(arrays: Array, xform: Transform3D) -> Array:
	var out: = arrays.duplicate(true)
	var verts: PackedVector3Array = out[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = out[Mesh.ARRAY_NORMAL]
	var turn: = xform.basis.inverse().transposed()
	for i in verts.size():
		verts[i] = xform * verts[i]
		normals[i] = (turn * normals[i]).normalized()
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	return out



static func merged(parts: Array) -> Array:
	var verts: = PackedVector3Array()
	var normals: = PackedVector3Array()
	var uvs: = PackedVector2Array()
	var indices: = PackedInt32Array()
	for part: Array in parts:
		var base: = verts.size()
		verts.append_array(part[Mesh.ARRAY_VERTEX])
		normals.append_array(part[Mesh.ARRAY_NORMAL])
		uvs.append_array(part[Mesh.ARRAY_TEX_UV])
		for i: int in part[Mesh.ARRAY_INDEX]:
			indices.append(base + i)
	return _pack(verts, normals, uvs, indices)



static func mesh(arrays: Array) -> ArrayMesh:
	var out: = ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out



static func _grid(indices: PackedInt32Array, rows: int, cols: int) -> void :
	for j in rows - 1:
		for i in cols - 1:
			var a: = j * cols + i
			var b: = a + cols
			indices.append_array([a, a + 1, b, b, a + 1, b + 1])


static func _pack(verts: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array) -> Array:
	var arrays: = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays
