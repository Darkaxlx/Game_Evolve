class_name LandPlants
extends RefCounted








static var _materials: Dictionary = {}






const BRANCH: = 1000
static var _branch: = false
static var _organ: = -1
static var _organs: = 0
static var _along: = Vector2(0.0, 1.0)

const MATTER_POINTS: = 700


static func is_land(form: PlantDef.Form) -> bool:
	return form == PlantDef.Form.HORSETAIL or form == PlantDef.Form.TREE_FERN or form == PlantDef.Form.CYCAD\
	or form == PlantDef.Form.SCALE_TREE or form == PlantDef.Form.TAR_REED






static func shape(def: PlantDef, rng: RandomNumberGenerator) -> Dictionary:
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_organ = -1
	_organs = 0
	_branch = false
	_along = Vector2(0.0, 1.0)
	var stalk: = def.stalk_color
	match def.form:
		PlantDef.Form.HORSETAIL:
			_horsetail(st, rng, stalk)
		PlantDef.Form.TREE_FERN:
			_tree_fern(st, rng, stalk)
		PlantDef.Form.CYCAD:
			_cycad(st, rng, stalk)
		PlantDef.Form.SCALE_TREE:
			_scale_tree(st, rng, stalk)
		PlantDef.Form.TAR_REED:
			_tar_reed(st, rng, stalk)
	st.generate_normals()
	var arrays: = st.commit_to_arrays()
	var mesh: = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var matter: = _scatter(arrays, rng)
	var leaves: Array = []
	var reach: = Vector2(0.2, 0.42)
	match def.form:
		PlantDef.Form.TREE_FERN:
			reach = Vector2(0.3, 0.55)
		PlantDef.Form.SCALE_TREE:
			reach = Vector2(0.15, 0.3)
		PlantDef.Form.TAR_REED:
			reach = Vector2(0.12, 0.3)
		PlantDef.Form.CYCAD:
			reach = Vector2(0.22, 0.45)
	for i in def.leaves:
		var angle: = TAU * (i + rng.randf_range(-0.3, 0.3)) / def.leaves
		var dir: = Vector2(sin(angle), cos(angle))
		leaves.append([dir * rng.randf_range(reach.x, reach.y), angle, rng.randf_range(0.85, 1.15)])
	var pod_angle: = rng.randf() * TAU
	return {"mesh": mesh, "leaves": leaves, "pod": [Vector2(sin(pod_angle), cos(pod_angle)) * reach.x * 0.6], 
		"matter": matter[0], "tags": matter[1], "organs": _organs, "extent": matter[2]}




static func _scatter(arrays: Array, rng: RandomNumberGenerator) -> Array:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var n: = index.size() if not index.is_empty() else verts.size()
	var tris: Array[PackedInt32Array] = []
	var areas: = PackedFloat32Array()
	var total: = 0.0
	for i in range(0, n - 2, 3):
		var a: = index[i] if not index.is_empty() else i
		var b: = index[i + 1] if not index.is_empty() else i + 1
		var c: = index[i + 2] if not index.is_empty() else i + 2
		if uvs[a].x < -0.5:
			continue
		var area: = (verts[b] - verts[a]).cross(verts[c] - verts[a]).length() * 0.5
		tris.append(PackedInt32Array([a, b, c]))
		areas.append(area)
		total += area
	var points: = PackedVector3Array()
	var tags: = PackedVector2Array()
	var extent: = 0.0
	if total <= 0.0:
		return [points, tags, extent]
	var carry: = 0.0
	for k in tris.size():
		carry += areas[k] / total * MATTER_POINTS
		while carry >= 1.0 or (carry > rng.randf() and carry > 0.0):
			carry -= 1.0
			var t: = tris[k]
			var u: = rng.randf()
			var v: = rng.randf()
			if u + v > 1.0:
				u = 1.0 - u
				v = 1.0 - v
			var p: = verts[t[0]] + (verts[t[1]] - verts[t[0]]) * u + (verts[t[2]] - verts[t[0]]) * v
			points.append(p)
			tags.append(Vector2(uvs[t[0]].x, uvs[t[0]].y + (uvs[t[1]].y - uvs[t[0]].y) * u + (uvs[t[2]].y - uvs[t[0]].y) * v))
			extent = maxf(extent, Vector2(p.x, p.z).length())
	return [points, tags, extent]



static func _tag() -> float:
	return float(_organ + BRANCH) if _branch and _organ >= 0 else float(_organ)



static func _new_organ(from: = 0.0, to: = 1.0) -> void :
	_organ = _organs
	_organs += 1
	_along = Vector2(from, to)



static func _wood() -> void :
	_organ = -1
	_along = Vector2(0.0, 1.0)


static func material(def: PlantDef) -> Material:
	if _materials.has(def.id):
		return _materials[def.id]
	var mat: = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.85
	_materials[def.id] = mat
	return mat



static func _horsetail(st: SurfaceTool, rng: RandomNumberGenerator, color: Color) -> void :
	var stems: = rng.randi_range(6, 9)
	for s in stems:
		var angle: = TAU * s / stems + rng.randf_range(-0.3, 0.3)
		var base: = Vector3(sin(angle), 0.0, cos(angle)) * rng.randf_range(0.02, 0.09)
		var height: = rng.randf_range(0.65, 1.0)
		var lean: = Vector3(sin(angle), 0.0, cos(angle)) * rng.randf_range(0.05, 0.18)
		var joints: = 6
		_new_organ()
		var stem: = _organ
		for j in joints:
			var t0: = float(j) / joints
			var t1: = float(j + 1) / joints
			var a: = base + lean * t0 * t0 + Vector3.UP * height * t0
			var b: = base + lean * t1 * t1 + Vector3.UP * height * t1
			var r: = lerpf(0.022, 0.012, t0)
			_along = Vector2(t0, t1)
			_tube(st, a, b, r, r * 0.92, color.lightened(0.1 * t0))

			_along = Vector2(t1, t1)
			_tube(st, b - Vector3.UP * 0.012, b + Vector3.UP * 0.012, r * 1.25, r * 1.25, color.darkened(0.5))
			if j > 0 and j < joints - 1:
				_branch = true
				for k in 6:
					var w: = TAU * k / 6.0 + j
					var needle: = Vector3(sin(w), -0.35, cos(w)) * 0.09 * (1.0 - t0 * 0.6)
					_tube(st, b, b + needle, 0.004, 0.002, color.darkened(0.15))
				_branch = false

		var top: = base + lean + Vector3.UP * height
		_organ = stem
		_along = Vector2(1.0, 1.0)
		_tube(st, top, top + Vector3.UP * 0.05, 0.02, 0.004, color.darkened(0.35))
	_wood()



static func _tree_fern(st: SurfaceTool, rng: RandomNumberGenerator, color: Color) -> void :
	var height: = rng.randf_range(0.55, 0.72)
	var trunk: = color.darkened(0.55).lerp(Color(0.35, 0.25, 0.16), 0.6)
	_wood()
	var segs: = 5
	for i in segs:
		var t0: = float(i) / segs
		var t1: = float(i + 1) / segs
		var bend: = Vector3(0.03, 0.0, 0.02) * sin(t1 * 2.0)
		_tube(st, Vector3.UP * height * t0 + bend * t0, Vector3.UP * height * t1 + bend, lerpf(0.06, 0.04, t0), lerpf(0.06, 0.04, t1), 
			trunk.lightened(0.08 * float(i % 2)))
	var top: = Vector3.UP * height + Vector3(0.03, 0.0, 0.02) * sin(2.0)
	var fronds: = rng.randi_range(8, 11)
	for f in fronds:
		var angle: = TAU * f / fronds + rng.randf_range(-0.2, 0.2)
		var dir: = Vector3(sin(angle), 0.0, cos(angle))
		var length: = rng.randf_range(0.45, 0.58)
		_new_organ()
		_pinnate(st, top, dir, length, 0.012, 0.11, color, 0.55, 0.95)
	_wood()





static func _cycad(st: SurfaceTool, rng: RandomNumberGenerator, color: Color) -> void :
	var height: = rng.randf_range(0.22, 0.3)
	var bark: = Color(0.42, 0.33, 0.22)
	_wood()
	var rings: = 6
	for i in rings:
		var t0: = float(i) / rings
		var t1: = float(i + 1) / rings
		_tube(st, Vector3.UP * height * t0, Vector3.UP * height * t1, lerpf(0.1, 0.075, t0) * (1.06 if i % 2 == 0 else 1.0), 
			lerpf(0.1, 0.075, t1), bark.darkened(0.15 * float(i % 2)))
	var top: = Vector3.UP * height
	_tube(st, top, top + Vector3.UP * 0.1, 0.06, 0.025, Color(0.75, 0.55, 0.25))

	var leaves: = rng.randi_range(12, 15)
	for l in leaves:
		var angle: = TAU * l / leaves + rng.randf_range(-0.15, 0.15)
		var dir: = Vector3(sin(angle), 0.0, cos(angle))
		var young: = l % 2 == 0
		_new_organ()
		_pinnate(st, top, dir, rng.randf_range(0.5, 0.62) * (0.85 if young else 1.0), 0.01, 0.075, color.lightened(0.06 if young else 0.0), 
			1.25 if young else 0.75, 1.0 if young else 1.05)
	_wood()




static func _scale_tree(st: SurfaceTool, rng: RandomNumberGenerator, color: Color) -> void :
	var height: = rng.randf_range(0.78, 0.92)
	var bark: = Color(0.4, 0.36, 0.26)
	_wood()
	var segs: = 10
	for i in segs:
		var t0: = float(i) / segs
		var t1: = float(i + 1) / segs
		var r0: = lerpf(0.055, 0.035, t0)
		var r1: = lerpf(0.055, 0.035, t1)
		_tube(st, Vector3.UP * height * t0, Vector3.UP * height * t1, r0, r1, bark.darkened(0.18 * float(i % 2)))

		for k in 5:
			var w: = TAU * (k + 0.5 * float(i % 2)) / 5.0
			var at: = Vector3.UP * height * (t0 + t1) * 0.5 + Vector3(sin(w), 0.0, cos(w)) * r0
			_tube(st, at, at + Vector3(sin(w), 0.0, cos(w)) * 0.012, 0.012, 0.004, bark.darkened(0.35))
	var top: = Vector3.UP * height
	var forks: = 4
	for f in forks:
		var angle: = TAU * f / forks + rng.randf_range(-0.3, 0.3)
		var out: = Vector3(sin(angle), 0.0, cos(angle))
		var mid: = top + out * 0.1 + Vector3.UP * 0.06
		_tube(st, top, mid, 0.03, 0.022, bark)
		for g in 2:
			var a2: = angle + (g - 0.5) * 0.9
			var tip: = mid + Vector3(sin(a2), 0.0, cos(a2)) * 0.09 + Vector3.UP * 0.07
			_tube(st, mid, tip, 0.02, 0.014, bark)

			for l in 9:
				var la: = TAU * l / 9.0
				var dir: = Vector3(sin(la), 0.0, cos(la))
				_new_organ()
				_frond(st, tip, dir, rng.randf_range(0.08, 0.12), 0.008, color, 0.5, 1.4)
			_wood()



static func _tar_reed(st: SurfaceTool, rng: RandomNumberGenerator, color: Color) -> void :
	var reeds: = rng.randi_range(9, 13)
	for r in reeds:
		var angle: = rng.randf() * TAU
		var base: = Vector3(sin(angle), 0.0, cos(angle)) * rng.randf_range(0.0, 0.12)
		var height: = rng.randf_range(0.6, 1.0)
		var lean: = Vector3(sin(angle), 0.0, cos(angle)) * rng.randf_range(0.02, 0.1)
		var top: = base + lean + Vector3.UP * height
		_new_organ()
		_tube(st, base, top, 0.008, 0.004, color.darkened(rng.randf_range(0.0, 0.25)))
		if rng.randf() < 0.6:
			_along = Vector2(1.0 - 0.12 / height, 1.0 - 0.02 / height)
			_branch = true
			_tube(st, top - Vector3.UP * 0.12, top - Vector3.UP * 0.02, 0.016, 0.016, Color(0.36, 0.22, 0.12))
			_branch = false
	_wood()



static func _frond(st: SurfaceTool, from: Vector3, dir: Vector3, length: float, width: float, color: Color, 
		rise: float = 0.6, droop: float = 0.9) -> void :
	var side: = dir.cross(Vector3.UP).normalized()
	var segs: = 7
	for s in segs:
		var t0: = float(s) / segs
		var t1: = float(s + 1) / segs
		var a: = from + dir * length * t0 + Vector3.UP * length * (rise * t0 - droop * t0 * t0)
		var b: = from + dir * length * t1 + Vector3.UP * length * (rise * t1 - droop * t1 * t1)
		var w0: = width * (1.0 - t0 * 0.75)
		var w1: = width * (1.0 - t1 * 0.75)
		var shade: = color.darkened(0.2 * (1.0 - t0)).lightened(0.08 * t0)
		var u0: = lerpf(_along.x, _along.y, t0)
		var u1: = lerpf(_along.x, _along.y, t1)
		for k in 6:
			var v: Vector3 = [a - side * w0, a + side * w0, b + side * w1, a - side * w0, b + side * w1, b - side * w1][k]
			st.set_color(shade)
			st.set_uv(Vector2(_tag(), u0 if k in [0, 1, 3] else u1))
			st.add_vertex(v)




static func _pinnate(st: SurfaceTool, from: Vector3, dir: Vector3, length: float, rib: float, leaflet: float, color: Color, 
		rise: float = 0.6, droop: float = 0.9) -> void :
	_frond(st, from, dir, length, rib, color.darkened(0.15), rise, droop)
	var side: = dir.cross(Vector3.UP).normalized()
	var pairs: = 9
	for k in pairs:
		var t: = 0.15 + 0.8 * float(k) / (pairs - 1)
		var at: = from + dir * length * t + Vector3.UP * length * (rise * t - droop * t * t)
		var ahead: = (dir + Vector3.UP * (rise - 2.0 * droop * t)).normalized()
		var reach: = leaflet * length * 4.0 * sin(PI * clampf(t * 0.95 + 0.05, 0.0, 1.0))
		var shade: = color.darkened(0.18 * (1.0 - t)).lightened(0.06 * t)
		for sgn: float in [-1.0, 1.0]:
			var out: = (side * sgn * 0.8 + ahead * 0.45 + Vector3.DOWN * 0.15).normalized()
			var tip: = at + out * reach
			var w: = ahead * reach * 0.12
			_branch = true
			for v: Vector3 in [at - w, at + w, tip]:
				st.set_color(shade)
				st.set_uv(Vector2(_tag(), lerpf(_along.x, _along.y, t)))
				st.add_vertex(v)
			_branch = false



static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, color: Color) -> void :
	var axis: = b - a
	if axis.length_squared() < 1e-10:
		return
	var n: = axis.normalized()
	var u: = n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD).normalized()
	var v: = n.cross(u)
	var sides: = 6
	for i in sides:
		var a0: = TAU * i / sides
		var a1: = TAU * (i + 1) / sides
		var d0: = u * cos(a0) + v * sin(a0)
		var d1: = u * cos(a1) + v * sin(a1)
		for k in 6:
			var p: Vector3 = [a + d0 * ra, b + d0 * rb, b + d1 * rb, a + d0 * ra, b + d1 * rb, a + d1 * ra][k]
			st.set_color(color)
			st.set_uv(Vector2(_tag(), _along.x if k in [0, 3, 5] else _along.y))
			st.add_vertex(p)
