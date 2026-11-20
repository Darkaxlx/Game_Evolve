class_name LimbMesh
extends RefCounted














const COLLAR: = 1.1
const FILLET: = 0.9


const SKIRT_SINK: = 0.05


const SKIRT_RINGS: = 6
const SKIRT_EASE: = 1.8
const SKIRT_SETTLED: = 3

const CAP_RINGS: = 2









static func skirt(prim: PrimBody, hip: Vector3, radius: float, sides: int) -> Dictionary:
	if prim == null or prim.shapes.is_empty():
		return {}
	var n: = prim.normal(hip)
	var fillet: = radius * FILLET
	var outer: = radius + fillet
	var center: = hip + n * fillet
	var side: = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var up: = n.cross(side)
	var verts: = PackedVector3Array()
	var normals: = PackedVector3Array()
	verts.resize((SKIRT_RINGS + 1) * sides)
	normals.resize(verts.size())
	for j in sides:
		var a: = TAU * j / sides
		var dir: = side * cos(a) + up * sin(a)


		var far: = prim.snap(hip + dir * outer, 4)
		var far_n: = prim.normal(far)
		var span: = far - hip
		var t_hip: = (span - n * span.dot(n)).normalized() * span.length()
		var t_far: = (span - far_n * span.dot(far_n)).normalized() * span.length()
		for k in SKIRT_RINGS + 1:

			var theta: = PI * 0.5 * pow(float(k) / SKIRT_RINGS, SKIRT_EASE)
			var reach: = radius + fillet * (1.0 - sin(theta))
			var height: = fillet * (1.0 - cos(theta))
			if k == 0:
				height = - radius * SKIRT_SINK
			var u: = reach / outer
			var u2: = u * u
			var u3: = u2 * u
			var on_skin: = hip * (2.0 * u3 - 3.0 * u2 + 1.0) + t_hip * (u3 - 2.0 * u2 + u) + far * (3.0 * u2 - 2.0 * u3) + t_far * (u3 - u2)
			var skin_n: = n.lerp(far_n, u).normalized()
			if k == 0:
				on_skin = far
				skin_n = far_n
			elif k < SKIRT_SETTLED:

				on_skin -= skin_n * prim.sdf(on_skin)
				skin_n = prim.normal(on_skin)

			var settle: = sin(theta) * sin(theta)
			var i: = k * sides + j
			verts[i] = (on_skin + skin_n * height).lerp(hip + dir * reach + n * height, settle)
			normals[i] = (dir * sin(theta) + skin_n.lerp(n, settle) * cos(theta)).normalized()
	return {"verts": verts, "normals": normals, "center": center, "axis": n, "side": side, "radius": radius}








static func tube(points: PackedVector3Array, radii: PackedFloat32Array, slot: int, sides: int, rings_per: int, 
		mesh: ArrayMesh = null, skirt_rings: Dictionary = {}, flats: = PackedVector2Array(), thin: = Vector3.ZERO) -> ArrayMesh:
	var n: = points.size()
	var skirted: = not skirt_rings.is_empty()
	var centers: = PackedVector3Array()
	var widths: = PackedFloat32Array()
	var stretch: = PackedVector2Array()
	var flat: = flats.size() == n
	for i in n - 1:
		var p0: = points[i - 1] if i > 0 else points[0] * 2.0 - points[1]
		if i == 0 and skirted:
			p0 = points[0] - (skirt_rings.axis as Vector3) * points[0].distance_to(points[1])
		var p1: = points[i]
		var p2: = points[i + 1]
		var p3: = points[i + 2] if i + 2 < n else points[n - 1] * 2.0 - points[n - 2]
		for k in rings_per:
			var u: = float(k) / rings_per
			centers.append(_catmull(p0, p1, p2, p3, u))
			widths.append(lerpf(radii[i], radii[i + 1], smoothstep(0.0, 1.0, u)))
			stretch.append(flats[i].lerp(flats[i + 1], smoothstep(0.0, 1.0, u)) if flat else Vector2.ONE)
	centers.append(points[n - 1])
	widths.append(radii[n - 1])
	stretch.append(flats[n - 1] if flat else Vector2.ONE)
	var verts: = PackedVector3Array()
	var normals: = PackedVector3Array()
	var first: = 0
	var count: = centers.size()

	var tangent: = (centers[1] - centers[0]).normalized()
	var side: = tangent.cross(Vector3.UP if absf(tangent.y) < 0.9 else Vector3.RIGHT).normalized()
	if skirted:
		verts.append_array(skirt_rings.verts)
		normals.append_array(skirt_rings.normals)
		tangent = skirt_rings.axis
		side = skirt_rings.side

		first = 1
	var across: = thin - tangent * thin.dot(tangent)
	across = across.normalized() if across.length_squared() > 1e-08 else tangent.cross(side)
	for r in range(first, count):
		var next_t: = (centers[mini(r + 1, count - 1)] - centers[maxi(r - 1, 0)]).normalized()
		if next_t.length_squared() > 0.0:
			side = transport(side, tangent, next_t)
			across = transport(across, tangent, next_t)
			tangent = next_t
		var up: = tangent.cross(side)
		var broad: = tangent.cross(across)
		for j in sides:
			var a: = TAU * j / sides
			var dir: = side * cos(a) + up * sin(a)
			var f: = stretch[r]
			var b: = dir.dot(broad)
			var c: = dir.dot(across)
			verts.append(centers[r] + (broad * b * f.x + across * c * f.y) * widths[r])
			normals.append((broad * b / f.x + across * c / f.y).normalized())

	var end: = centers[count - 1]
	var end_w: = widths[count - 1]
	var end_f: = stretch[count - 1]
	var up_end: = tangent.cross(side)
	var broad_end: = tangent.cross(across)
	for k in range(1, CAP_RINGS + 1):
		var phi: = PI * 0.5 * k / (CAP_RINGS + 1)
		for j in sides:
			var a: = TAU * j / sides
			var dir: = side * cos(a) + up_end * sin(a)
			var b: = dir.dot(broad_end)
			var c: = dir.dot(across)
			var rim: = (broad_end * b * end_f.x + across * c * end_f.y) * cos(phi)
			verts.append(end + (rim + tangent * sin(phi) * minf(end_f.x, end_f.y)) * end_w)
			normals.append(((broad_end * b / end_f.x + across * c / end_f.y).normalized() * cos(phi) + tangent * sin(phi)).normalized())
	verts.append(end + tangent * end_w * minf(end_f.x, end_f.y))
	normals.append(tangent)
	var rings: = verts.size() / sides
	var indices: = PackedInt32Array()
	for r in rings - 1:
		for j in sides:
			var a: = r * sides + j
			var b: = r * sides + (j + 1) % sides
			indices.append_array([a, a + sides, b, b, a + sides, b + sides])
	var last: = (rings - 1) * sides
	var tip_index: = verts.size() - 1
	for j in sides:
		indices.append_array([last + j, tip_index, last + (j + 1) % sides])
	return _surface(verts, normals, indices, slot, mesh)



static func capsule(radius: float, height: float, slot: int) -> ArrayMesh:

	return _worn(PrimArrays.capsule(radius, maxf(height, radius * 2.0), 10, 3), slot)



static func ball(radius: float, slot: int) -> ArrayMesh:
	return _worn(PrimArrays.sphere(radius, radius * 2.0, 10, 5), slot)




static func transport(v: Vector3, from: Vector3, to: Vector3) -> Vector3:
	var axis: = from.cross(to)
	var out: = v
	if axis.length_squared() > 1e-12:
		out = v.rotated(axis.normalized(), from.angle_to(to))
	out -= to * out.dot(to)
	return out.normalized() if out.length_squared() > 1e-10 else v




static func facing(front: Vector3, up: Vector3, along: Vector3) -> Vector3:
	var a: = along.normalized()
	var ref: = front.lerp(up, smoothstep(0.7, 0.95, absf(a.dot(front))))
	ref -= a * ref.dot(a)
	return ref.normalized() if ref.length_squared() > 1e-10 else up




static func segment_basis(from: Vector3, to: Vector3, thin: Vector3) -> Basis:
	var y: = (to - from).normalized()
	var z: = thin - y * thin.dot(y)
	if z.length_squared() < 1e-08:
		z = y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD)
	z = z.normalized()
	return Basis(y.cross(z), y, z)


static func _worn(arrays: Array, slot: int) -> ArrayMesh:
	var count: = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	_weigh(arrays, count, slot)
	var mesh: = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh



static func _weigh(arrays: Array, count: int, slot: int) -> void :
	var colors: = PackedColorArray()
	colors.resize(count)
	colors.fill(Color(float(slot == 0), float(slot == 1), float(slot == 2), float(slot == 3)))
	var uv: = PackedVector2Array()
	uv.resize(count)
	uv.fill(Vector2(float(slot == 4), float(slot == 5)))
	var uv2: = PackedVector2Array()
	uv2.resize(count)
	uv2.fill(Vector2(float(slot == 6), float(slot == 7)))
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2


static func _surface(verts: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, slot: int, 
		mesh: ArrayMesh) -> ArrayMesh:
	var arrays: = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	_weigh(arrays, verts.size(), slot)
	var out: = mesh if mesh != null else ArrayMesh.new()
	if out.get_surface_count() == 1 and out.surface_get_array_len(0) == verts.size()\
	and out.surface_get_array_index_len(0) == indices.size() and out.get_meta(&"slot", -1) == slot:



		_rewrite(out, verts, normals)
		return out
	out.clear_surfaces()
	out.custom_aabb = AABB()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.set_meta(&"slot", slot)
	return out



static func _rewrite(mesh: ArrayMesh, verts: PackedVector3Array, normals: PackedVector3Array) -> void :
	RenderingServer.mesh_surface_update_vertex_region(mesh.get_rid(), 0, 0, packed(verts, normals))
	var lo: = verts[0]
	var hi: = verts[0]
	for p: Vector3 in verts:
		lo = lo.min(p)
		hi = hi.max(p)
	mesh.custom_aabb = AABB(lo, hi - lo)





static func packed(verts: PackedVector3Array, normals: PackedVector3Array) -> PackedByteArray:
	var n: = verts.size()
	var bytes: = verts.to_byte_array()
	bytes.resize(n * 20)
	var off: = n * 12
	for no: Vector3 in normals:
		var o: = no.octahedron_encode()
		bytes.encode_u16(off, clampi(roundi(o.x * 65535.0), 0, 65535))
		bytes.encode_u16(off + 2, clampi(roundi(o.y * 65535.0), 0, 65535))
		var t: = Vector3(no.z, - no.x, no.y).cross(no).normalized().octahedron_encode()
		bytes.encode_u16(off + 4, clampi(int(t.x * 65535.0), 0, 65535))
		bytes.encode_u16(off + 6, clampi(int((t.y * 0.5 + 0.5) * 65535.0), 0, 65535))
		off += 8
	return bytes


static func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u: float) -> Vector3:
	var u2: = u * u
	var u3: = u2 * u
	return 0.5 * ((2.0 * p1) + (p2 - p0) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * u3)
