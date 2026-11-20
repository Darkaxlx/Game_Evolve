class_name LandTerrain
extends Node3D


























const GRID: = 96

const BIOME_STEP: = 4
const LUT_SIZE: = 256




const SIZE_RADII: = 600.0
const STEP_CELLS: = 8
const RECENTER_AT: = 0.75

const REBUILD_ROWS: = 12

const ZONE_BLEND: = 0.035



const UNDERGROWTH: = {
	&"sprout": {"cell_m": 0.14, "size_m": Vector2(0.04, 0.09), "patch": 0.5, 
		"zones": {&"shoreline": 0.25, &"fern_thicket": 0.6, &"highland_scrub": 0.55, &"tar_pits": 0.2}}, 
	&"grass": {"cell_m": 0.7, "size_m": Vector2(0.25, 0.55), "patch": 0.8, 
		"zones": {&"shoreline": 0.35, &"fern_thicket": 0.35, &"highland_scrub": 0.8, &"tar_pits": 0.15}}, 
	&"fern": {"cell_m": 1.5, "size_m": Vector2(0.55, 1.1), "patch": 0.6, 
		"zones": {&"fern_thicket": 0.65, &"highland_scrub": 0.05, &"tar_pits": 0.05}}, 
}
const PATCH_M: = 7.0
const UNDERGROWTH_REACH_RADII: = 70.0
const UNDERGROWTH_REACH_CELLS: = 34.0

const MESH_HEIGHT: = {&"sprout": 0.6, &"grass": 0.6, &"fern": 0.45}
const SHADER: = preload("res://phases/creature/shaders/land_ground.gdshader")






const RELIEF_WAVE: = 1400.0
const RELIEF_OCTAVES: = 7
const RELIEF_SLOPE: = 0.04

const RIDGE: = 0.45
const ZONE_RELIEF: = [0.3, 0.65, 1.0, 0.55]
const RISE: = Vector3(5.0, 20.0, -13.0)
const BIG_RAMP: = 320.0
const ZONE_BLEND_DEPTH: = 250.0

var zones: ZoneMap

var hill_height: = 1.5
var hill_spacing: = 50.0




var coast: Callable


var zone_depth: Callable
var shore_z: = INF
var shore_run: = 6.0
var shore_depth: = 2.0


var radius: = 1.0
var gate_radius: = 1.0

var undergrowth: Dictionary = {}

var _noise: = FastNoiseLite.new()
var _relief: = FastNoiseLite.new()
var _mesh: MeshInstance3D
var _material: ShaderMaterial
var _center: = Vector2.INF

var _pending: = Vector2.INF
var _job: = 0
var _built_radius: = -1.0
var _tint_lut: = PackedColorArray()

var _biome_grid: = PackedFloat32Array()
var _biome_origin: = Vector2.ZERO
var _biome_cell: = 1.0
var _biome_n: = 0

var _layers: = {}
var _grown_at: = {}

var _cells: = {}

var _follow_at: = Vector2.INF
var _plant_material: ShaderMaterial


func _init() -> void :
	set_seed(4242)
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.seed = 4242
	_noise.frequency = 1.0
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 3
	_noise.fractal_gain = 0.45
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_mesh = MeshInstance3D.new()
	_mesh.name = "Ground"
	_mesh.material_override = _material
	add_child(_mesh)


	_plant_material = SeeThrough.foliage()
	_layers[&"fern"] = _undergrowth_layer(_fern_mesh())
	_layers[&"grass"] = _undergrowth_layer(_grass_mesh())
	_layers[&"sprout"] = _undergrowth_layer(_grass_mesh())


func _undergrowth_layer(mesh: Mesh) -> MultiMeshInstance3D:
	var mm: = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	var node: = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _plant_material
	add_child(node)
	return node



func configure(tier: CreatureTierDef, zone_map: ZoneMap, p_gate_radius: float) -> void :
	zones = zone_map
	gate_radius = maxf(p_gate_radius, 0.001)
	hill_height = tier.hill_height_radii * gate_radius
	hill_spacing = maxf(tier.hill_spacing_radii * gate_radius, 0.001)
	undergrowth = tier.undergrowth
	_build_tint_lut()
	_center = Vector2.INF



func set_radius(r: float) -> void :
	radius = maxf(r, 0.001)
	_material.set_shader_parameter(&"unit_m", 1.0 / LandScale.UNITS_PER_M)
	_material.set_shader_parameter(&"waterline", 0.0)
	_material.set_shader_parameter(&"wet_band", LandScale.m(0.12))
	if _built_radius < 0.0 or not is_equal_approx(cell(), _built_radius):
		_center = Vector2.INF



func set_camera_clearance(near: float) -> void :
	_plant_material.set_shader_parameter(&"near_fade", near)




func cell() -> float:
	return pow(2.0, roundf(log(SIZE_RADII * radius / GRID) / log(2.0)))


func set_darkness(amount: float) -> void :
	_material.set_shader_parameter(&"darkness", clampf(amount, 0.0, 1.0))



func set_seed(seed_value: int) -> void :
	_relief.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_relief.seed = seed_value + 23
	_relief.frequency = 1.0
	_relief.fractal_type = FastNoiseLite.FRACTAL_NONE
	_center = Vector2.INF



func height_at(p: Vector2) -> float:
	if zone_depth.is_valid() and coast.is_valid():
		return _island_height(p)
	var hills: = (_noise.get_noise_2d(p.x / hill_spacing, p.y / hill_spacing) * 0.5 + 0.5) * hill_height
	if not coast.is_valid() and shore_z == INF:
		return hills
	var inland: = inland_of(p)
	return hills * smoothstep(0.0, 2.0 * shore_run, inland)\
	+ maxf(minf(inland, 0.0) * shore_depth / maxf(shore_run, 0.001), -4.0 * shore_depth)




func _island_height(p: Vector2, known_inland: = NAN) -> float:
	var inland: = float(coast.call(p)) if is_nan(known_inland) else known_inland

	var sea: = maxf(minf(inland, 0.0) * shore_depth / maxf(shore_run * 2.5, 0.001), -4.0 * shore_depth)
	if inland <= 0.0:
		return sea
	var d: = float(zone_depth.call(p))

	var bands: Array = LandMap.DEPTHS
	var w: = [0.0, 0.0, 0.0, 0.0]
	var into: = 1.0
	for i in range(3, 0, -1):
		var t: = smoothstep(float(bands[i]) - ZONE_BLEND_DEPTH, float(bands[i]) + ZONE_BLEND_DEPTH, d) * into
		w[i] = t
		into -= t
	w[0] = into
	var amp: = 0.0
	for i in 4:
		amp += float(ZONE_RELIEF[i]) * float(w[i])
	var rise: = RISE.x * (1.0 - float(w[0])) + RISE.y * (float(w[2]) + float(w[3])) + RISE.z * float(w[3])
	var rugged: = float(w[2])
	var land: = rise * smoothstep(0.0, BIG_RAMP, inland)
	var wave: = RELIEF_WAVE
	for octave in RELIEF_OCTAVES:
		var lod: = _lod(wave)
		if lod <= 0.0:
			break


		var n: = _relief.get_noise_2dv(p / wave + Vector2(octave * 17.3, octave * -9.1))
		n = lerpf(n * 0.5 + 0.5, (1.0 - n * n) * RIDGE, rugged)
		var rises: = smoothstep(0.0, maxf(minf(wave * 0.3, BIG_RAMP), 2.0 * shore_run), inland)
		land += n * RELIEF_SLOPE * wave * amp * lod * rises
		wave *= 0.5
	return land + sea




func _lod(wavelength: float) -> float:
	return smoothstep(3.0, 6.0, wavelength / maxf(cell(), 0.0001))



func normal_at(p: Vector2) -> Vector3:
	var e: = maxf(radius * 0.4, 0.05) if zone_depth.is_valid() else hill_spacing * 0.02
	var dx: = height_at(p + Vector2(e, 0.0)) - height_at(p - Vector2(e, 0.0))
	var dz: = height_at(p + Vector2(0.0, e)) - height_at(p - Vector2(0.0, e))
	return Vector3( - dx, 2.0 * e, - dz).normalized()



func inland_of(p: Vector2) -> float:
	if coast.is_valid():
		return float(coast.call(p))
	return shore_z - p.y if shore_z != INF else INF



func wetness_at(p: Vector2) -> float:
	if not coast.is_valid() and shore_z == INF:
		return 0.0
	return 1.0 - smoothstep(0.0, 0.8 * shore_run, inland_of(p))



func tint_at(p: Vector2) -> Color:
	if zones == null or zones.zones.is_empty():
		return Color(0.82, 0.74, 0.58)
	return tint_for_value(zones.value_at(p))



func tint_for_value(v: float) -> Color:
	if zones == null or zones.zones.is_empty():
		return Color(0.82, 0.74, 0.58)
	var here: = zones.zone_for_value(v)
	var color: = here.floor_tint
	for z in zones.zones:
		if z == here:
			continue
		var edge: = z.range_min if absf(v - z.range_min) < absf(v - z.range_max) else z.range_max
		var gap: = absf(v - edge)
		if gap < ZONE_BLEND and (absf(edge - here.range_min) < 0.0001 or absf(edge - here.range_max) < 0.0001):
			color = color.lerp(z.floor_tint, 0.5 * (1.0 - gap / ZONE_BLEND))
	return color


func _build_tint_lut() -> void :
	_tint_lut.resize(LUT_SIZE)
	for i in LUT_SIZE:
		_tint_lut[i] = tint_for_value(float(i) / (LUT_SIZE - 1))


func _lut(v: float) -> Color:
	if _tint_lut.is_empty():
		return Color(0.82, 0.74, 0.58)
	return _tint_lut[clampi(roundi(v * (LUT_SIZE - 1)), 0, LUT_SIZE - 1)]



func _biome_value(p: Vector2) -> float:
	if _biome_n == 0:
		return zones.value_at(p) if zones != null else 0.0
	var f: = (p - _biome_origin) / _biome_cell
	var i: = clampi(floori(f.x), 0, _biome_n - 2)
	var j: = clampi(floori(f.y), 0, _biome_n - 2)
	var tx: = clampf(f.x - i, 0.0, 1.0)
	var ty: = clampf(f.y - j, 0.0, 1.0)
	var a: = lerpf(_biome_grid[j * _biome_n + i], _biome_grid[j * _biome_n + i + 1], tx)
	var b: = lerpf(_biome_grid[(j + 1) * _biome_n + i], _biome_grid[(j + 1) * _biome_n + i + 1], tx)
	return lerpf(a, b, ty)


func _sample_biome(origin: Vector2, size: float) -> void :
	if zones == null:
		_biome_n = 0
		return
	_biome_n = GRID / BIOME_STEP + 1
	_biome_cell = size / (_biome_n - 1)
	_biome_origin = origin
	_biome_grid.resize(_biome_n * _biome_n)
	for j in _biome_n:
		for i in _biome_n:
			_biome_grid[j * _biome_n + i] = zones.value_at(origin + Vector2(i * _biome_cell, j * _biome_cell))






func follow(center: Vector2, force: bool = false) -> void :
	_follow_at = center
	var step: = STEP_CELLS * cell()
	var snapped: = Vector2(roundf(center.x / step) * step, roundf(center.y / step) * step)
	if force or _center == Vector2.INF:
		_rebuild(snapped)
	elif needs_recenter(center, _center, step) and snapped != _pending:
		_pending = snapped
		_rebuild(snapped, true)


	if _center == Vector2.INF:
		return
	for kind: StringName in UNDERGROWTH:
		var at: Vector2 = _grown_at.get(kind, Vector2.INF)
		if at == Vector2.INF or at.distance_to(center) > _reach_of(kind) * 0.3:
			_grown_at[kind] = center
			_place_layer(kind, center)



static func needs_recenter(at: Vector2, built: Vector2, step: float) -> bool:
	var off: = at - built
	return maxf(absf(off.x), absf(off.y)) > RECENTER_AT * step



func _reach_of(kind: StringName) -> float:
	return minf(UNDERGROWTH_REACH_RADII * radius, UNDERGROWTH_REACH_CELLS * LandScale.m(float(UNDERGROWTH[kind].cell_m)))



func _rebuild(center: Vector2, sliced: = false) -> void :
	_job += 1
	var job: = _job
	if not sliced:
		_pending = Vector2.INF
	var cell: = cell()
	var built_radius: = cell
	var size: = cell * GRID
	var n: = GRID + 1
	var heights: = PackedFloat32Array()
	heights.resize(n * n)
	var colors: = PackedColorArray()
	colors.resize(n * n)
	var wet: = PackedFloat32Array()
	wet.resize(n * n)
	var verts: = PackedVector3Array()
	verts.resize(n * n)
	var normals: = PackedVector3Array()
	normals.resize(n * n)
	var origin: = center - Vector2(size, size) * 0.5
	_sample_biome(origin, size)
	var island: = zone_depth.is_valid() and coast.is_valid()

	for j in n + 1:
		if sliced and j % REBUILD_ROWS == REBUILD_ROWS - 1:
			await get_tree().process_frame
			if job != _job:
				return
		if j < n:
			for i in n:
				var p: = origin + Vector2(i * cell, j * cell)
				var k: = j * n + i
				var c: = _lut(_biome_value(p))
				if island:
					var inland: = float(coast.call(p))
					heights[k] = _island_height(p, inland)
					c.a = 1.0 - smoothstep(0.0, 0.8 * shore_run, inland)
				else:
					heights[k] = height_at(p)
					c.a = wetness_at(p)
				colors[k] = c
				wet[k] = c.a
		var row: = j - 1
		if row < 0:
			continue
		var up: = mini(row + 1, n - 1) * n
		var down: = maxi(row - 1, 0) * n
		for i in n:
			var k: = row * n + i
			verts[k] = Vector3(origin.x + i * cell, heights[k], origin.y + row * cell)
			var hl: = heights[row * n + maxi(i - 1, 0)]
			var hr: = heights[row * n + mini(i + 1, n - 1)]
			normals[k] = Vector3(hl - hr, 2.0 * cell, heights[down + i] - heights[up + i]).normalized()
	var arrays: = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = _indices()
	var mesh: = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if sliced:
		await get_tree().process_frame
		if job != _job:
			return
	_mesh.mesh = mesh
	_center = center



	if not sliced or not is_equal_approx(built_radius, _built_radius):
		_cells.clear()
	_built_radius = built_radius
	_wet = wet
	_wet_origin = origin
	_wet_cell = cell
	_wet_n = n
	_pending = Vector2.INF
	_place_undergrowth(_follow_at if _follow_at != Vector2.INF else center)


static var _grid_indices: = PackedInt32Array()



static func _indices() -> PackedInt32Array:
	if not _grid_indices.is_empty():
		return _grid_indices
	var n: = GRID + 1
	_grid_indices.resize(GRID * GRID * 6)
	var w: = 0
	for j in GRID:
		for i in GRID:
			var a: = j * n + i
			var b: = a + 1
			var c: = a + n
			var d: = c + 1
			for idx in [a, b, c, b, d, c]:
				_grid_indices[w] = idx
				w += 1
	return _grid_indices




func _place_undergrowth(center: Vector2) -> void :
	for kind: StringName in UNDERGROWTH:
		_grown_at[kind] = center
		_place_layer(kind, center)


func _place_layer(kind: StringName, center: Vector2) -> void :
	var spec: Dictionary = UNDERGROWTH[kind]
	var cell: = LandScale.m(float(spec.cell_m))
	var reach: = _reach_of(kind)
	var xfs: Array[Transform3D] = []
	var colors: Array[Color] = []
	if zones == null:
		_fill((_layers[kind] as MultiMeshInstance3D).multimesh, xfs, colors)
		return
	var sizes: Vector2 = spec.size_m
	var per_unit: = LandScale.UNITS_PER_M / float(MESH_HEIGHT[kind])
	var zone_odds: Dictionary = spec.zones
	var patchy: = float(spec.patch)
	var salt: = int(cell * 7.0) + kind.length() * 131
	if not _cells.has(kind):
		_cells[kind] = {}
	var known: Dictionary = _cells[kind]
	var c0: = Vector2i(floori((center.x - reach) / cell), floori((center.y - reach) / cell))
	var c1: = Vector2i(floori((center.x + reach) / cell), floori((center.y + reach) / cell))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var key: = Vector2i(cx, cy)
			var grown: Array = known.get(key, _NOT_YET)
			if grown == _NOT_YET:
				grown = _grow(kind, spec, cx, cy, cell, salt, per_unit, zone_odds, patchy, sizes)
				known[key] = grown
			if grown.is_empty():
				continue
			var xf: Transform3D = grown[0]
			if Vector2(xf.origin.x, xf.origin.z).distance_squared_to(center) > reach * reach:
				continue
			xfs.append(xf)
			colors.append(grown[1])

	if known.size() > 4 * xfs.size() + 4096:
		for key: Vector2i in known.keys():
			if (Vector2(key) * cell).distance_to(center) > reach * 2.0:
				known.erase(key)
	_fill((_layers[kind] as MultiMeshInstance3D).multimesh, xfs, colors)


const _NOT_YET: = [null]


var _wet: = PackedFloat32Array()
var _wet_origin: = Vector2.ZERO
var _wet_cell: = 1.0
var _wet_n: = 0


func _wet_value(p: Vector2) -> float:
	if _wet_n == 0:
		return wetness_at(p)
	var f: = (p - _wet_origin) / _wet_cell
	var i: = floori(f.x)
	var j: = floori(f.y)
	if i < 0 or j < 0 or i >= _wet_n - 1 or j >= _wet_n - 1:
		return wetness_at(p)
	var tx: = f.x - i
	var ty: = f.y - j
	var a: = lerpf(_wet[j * _wet_n + i], _wet[j * _wet_n + i + 1], tx)
	var b: = lerpf(_wet[(j + 1) * _wet_n + i], _wet[(j + 1) * _wet_n + i + 1], tx)
	return lerpf(a, b, ty)



func _grow(kind: StringName, _spec: Dictionary, cx: int, cy: int, cell: float, salt: int, per_unit: float, 
		zone_odds: Dictionary, patchy: float, sizes: Vector2) -> Array:
	var roll: = _hash1(cx * 7 + 3 + salt, cy * 13 + 1)
	if roll > 0.8:
		return []
	var h: = _hash2(cx + salt, cy - salt)
	var p: = Vector2((cx + h.x) * cell, (cy + h.y) * cell)
	var zone: = zones.zone_for_value(_biome_value(p))
	if zone == null:
		return []
	var odds: = float(zone_odds.get(zone.id, 0.0))
	if odds <= 0.0:
		return []

	var patch: = _relief.get_noise_2d(p.x / LandScale.m(PATCH_M) + salt, p.y / LandScale.m(PATCH_M)) * 0.5 + 0.5
	odds *= lerpf(1.0, smoothstep(0.25, 0.75, patch) * 1.6, patchy)
	if roll >= odds or _wet_value(p) > 0.5:
		return []
	var yaw: = _hash1(cx + 11, cy - 5) * TAU
	var size: = lerpf(sizes.x, sizes.y, _hash1(cx - 3, cy + 9)) * per_unit
	var xf: = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), Vector3(p.x, height_at(p), p.y))
	var base: = Color(0.28, 0.5, 0.22) if kind == &"fern" else Color(0.5, 0.62, 0.28)
	return [xf, base.lerp(zone.floor_tint, 0.15 if kind == &"fern" else 0.3).lightened(_hash1(cy, cx) * 0.15)]


static func _fill(mm: MultiMesh, xfs: Array[Transform3D], colors: Array[Color]) -> void :
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, colors[i])


func undergrowth_count() -> int:
	var n: = 0
	for kind in _layers:
		n += (_layers[kind] as MultiMeshInstance3D).multimesh.instance_count
	return n



func undergrowth_of(kind: StringName) -> int:
	return (_layers[kind] as MultiMeshInstance3D).multimesh.instance_count if _layers.has(kind) else 0


static func _hash1(x: int, y: int) -> float:
	var h: = (x * 374761393 + y * 668265263) & 2147483647
	h = ((h ^ (h >> 13)) * 1274126177) & 2147483647
	return float(h % 100000) / 100000.0


static func _hash2(x: int, y: int) -> Vector2:
	return Vector2(_hash1(x, y), _hash1(y + 101, x - 37))



static func _fern_mesh() -> Mesh:
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fronds: = 7
	for f in fronds:
		var angle: = TAU * f / fronds + 0.3 * sin(f * 2.1)
		var dir: = Vector3(sin(angle), 0.0, cos(angle))
		var side: = dir.cross(Vector3.UP).normalized()
		var length: = 1.0 + 0.25 * sin(f * 1.7)
		var segs: = 6
		for s in segs:
			var t0: = float(s) / segs
			var t1: = float(s + 1) / segs
			var a: = _frond_point(dir, length, t0)
			var b: = _frond_point(dir, length, t1)
			var w0: = 0.16 * (1.0 - t0 * 0.8)
			var w1: = 0.16 * (1.0 - t1 * 0.8)
			var shade: = Color(1, 1, 1).darkened(0.25 * (1.0 - t0))
			_quad(st, a - side * w0, a + side * w0, b + side * w1, b - side * w1, shade)
	st.generate_normals()
	return st.commit()


static func _frond_point(dir: Vector3, length: float, t: float) -> Vector3:

	return dir * length * t * 0.9 + Vector3.UP * length * (1.1 * t - 0.75 * t * t)



static func _grass_mesh() -> Mesh:
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 9:
		var angle: = TAU * b / 9.0 + 0.4 * sin(b * 3.3)
		var lean: = Vector3(sin(angle), 0.0, cos(angle)) * 0.18
		var side: = Vector3(cos(angle), 0.0, - sin(angle)) * 0.035
		var height: = 0.45 + 0.2 * sin(b * 2.3)
		var base: = lean * 0.4
		var tip: = base + lean + Vector3.UP * height
		_quad(st, base - side, base + side, tip + side * 0.1, tip - side * 0.1, Color(1, 1, 1).darkened(0.1 * (b % 3)))
	st.generate_normals()
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void :
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_color(color)
		st.add_vertex(v)
