@tool
class_name BodyPlan
extends Resource













const FLAG_MIRROR: = 1

const FLAG_OPTIONAL: = 2

const MAX_REACH: = 3.6
const MIN_RADIUS: = 0.05
const MAX_RADIUS: = 1.6



const CLAY_SIZE: = 101
const CLAY_EXTENT: = 3.8

const CORE_RADIUS: = 0.4

const SAVE_STEP: = 0.02

static var _budget: = -1.0


@export var strokes: Array[PackedVector3Array] = []
@export var stroke_flags: PackedInt32Array = PackedInt32Array()

@export var clay: PackedFloat32Array = PackedFloat32Array()

@export var height: float = 0.55

@export var smoothing: float = 0.3

@export var socket_positions: Dictionary = {}

@export var decorations: Array[BodyDecoration] = []



var budget: = 0.0

var revision: = 0
var frames_cache: Dictionary = {}
var frames_revision: = -1



static func default_player() -> BodyPlan:
	var plan: = BodyPlan.new()
	plan.clay.resize(CLAY_SIZE * CLAY_SIZE)
	for j in CLAY_SIZE:
		for i in CLAY_SIZE:
			plan.clay[j * CLAY_SIZE + i] = clay_point(i, j).length() - 1.0
	return plan



static func mass_budget() -> float:
	if _budget < 0.0:
		_budget = default_player().mass()
	return _budget


static func clay_cell() -> float:
	return 2.0 * CLAY_EXTENT / (CLAY_SIZE - 1)


static func clay_point(i: int, j: int) -> Vector2:
	var c: = clay_cell()
	return Vector2( - CLAY_EXTENT + i * c, - CLAY_EXTENT + j * c)



static func core_distance(p: Vector2) -> float:
	return p.length() - CORE_RADIUS


func is_clay() -> bool:
	return not clay.is_empty()


func touch() -> void :
	revision += 1



func mass() -> float:
	return BodyField.area_of(clay, clay_cell()) if is_clay() else 0.0




func free_mass() -> float:
	return limit() - mass() if is_clay() else 0.0



func limit() -> float:
	return budget if budget > 0.0 else mass_budget()


func flags_of(index: int) -> int:
	return stroke_flags[index] if index < stroke_flags.size() else 0


func is_mirrored(index: int) -> bool:
	return flags_of(index) & FLAG_MIRROR != 0




func expanded() -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	for i in strokes.size():
		var s: = strokes[i]
		if s.is_empty():
			continue
		out.append(s)
		if is_mirrored(i) and not on_center_line(s):
			out.append(mirrored(s))
	return out


static func mirrored(s: PackedVector3Array) -> PackedVector3Array:
	var m: = PackedVector3Array()
	m.resize(s.size())
	for i in s.size():
		m[i] = Vector3( - s[i].x, s[i].y, s[i].z)
	return m


static func on_center_line(s: PackedVector3Array) -> bool:
	for p in s:
		if absf(p.x) > maxf(p.z * 0.25, 0.02):
			return false
	return true



func extent() -> float:
	var r: = 0.0
	if is_clay():
		for j in CLAY_SIZE:
			for i in CLAY_SIZE:
				if clay[j * CLAY_SIZE + i] < 0.0:
					r = maxf(r, clay_point(i, j).length())
		return r + clay_cell() * 0.5
	for s in expanded():
		for p in s:
			r = maxf(r, Vector2(p.x, p.y).length() + p.z)
	return r




func scaled(s: float) -> BodyPlan:
	var out: = copy()
	out.smoothing *= s
	for k in out.strokes.size():
		var src: = out.strokes[k]
		for i in src.size():
			src[i] = src[i] * s
		out.strokes[k] = src
	for d in out.decorations:
		d.at *= s
		d.size *= s
	out.touch()
	return out


func copy() -> BodyPlan:
	var plan: = BodyPlan.new()
	for s in strokes:
		plan.strokes.append(s.duplicate())
	plan.stroke_flags = stroke_flags.duplicate()
	plan.clay = clay.duplicate()
	plan.budget = budget
	plan.height = height
	plan.smoothing = smoothing
	plan.socket_positions = socket_positions.duplicate()
	for d in decorations:
		plan.decorations.append(d.duplicate() as BodyDecoration)
	return plan



func to_dict() -> Dictionary:
	var sockets: = {}
	for id in socket_positions:
		var p: Vector2 = socket_positions[id]
		sockets[String(id)] = [snappedf(p.x, 0.0001), snappedf(p.y, 0.0001)]
	var bytes: = PackedByteArray()
	bytes.resize(clay.size())
	for i in clay.size():
		bytes[i] = clampi(roundi(clay[i] / SAVE_STEP), -127, 127) + 128
	return {
		"clay": Marshalls.raw_to_base64(bytes.compress(FileAccess.COMPRESSION_DEFLATE)), 
		"size": CLAY_SIZE, "extent": CLAY_EXTENT, "height": height, "sockets": sockets, 
	}





static func from_dict(d: Dictionary) -> BodyPlan:
	var plan: = BodyPlan.new()
	var saved_size: = int(d.get("size", 0))
	var saved_extent: = float(d.get("extent", 0.0))
	if d.get("clay") is String and saved_size >= 3 and saved_size <= 401 and is_finite(saved_extent)\
	and saved_extent > 0.5 and saved_extent < 20.0:
		var n: = saved_size * saved_size
		var packed: = Marshalls.base64_to_raw(d.clay)
		var bytes: = packed.decompress(n, FileAccess.COMPRESSION_DEFLATE) if not packed.is_empty() else PackedByteArray()
		if bytes.size() == n:
			var grid: = PackedFloat32Array()
			grid.resize(n)
			for i in n:
				grid[i] = (int(bytes[i]) - 128) * SAVE_STEP
			if saved_size == CLAY_SIZE and is_equal_approx(saved_extent, CLAY_EXTENT):
				plan.clay = grid
			else:
				plan.clay = _resampled(grid, saved_size, saved_extent)
	elif d.get("strokes") is Array:
		var legacy: = _legacy_strokes(d)
		if legacy != null:
			plan.clay = clay_from(legacy)
	var mid: = int(CLAY_SIZE * 0.5)
	if not plan.is_clay() or plan.clay[mid * CLAY_SIZE + mid] >= 0.0:
		plan = default_player()
	var h: = float(d.get("height", 0.55))
	plan.height = clampf(h, 0.2, 1.2) if is_finite(h) else 0.55
	var raw_sockets: Dictionary = d.get("sockets", {}) if d.get("sockets") is Dictionary else {}
	for key in raw_sockets:
		var v: Array = raw_sockets[key] if raw_sockets[key] is Array else []
		if v.size() == 2 and is_finite(float(v[0])) and is_finite(float(v[1])):
			plan.socket_positions[StringName(str(key))] = Vector2(float(v[0]), float(v[1])).limit_length(MAX_REACH)
	plan.touch()
	return plan





static func _resampled(src: PackedFloat32Array, n: int, half: float) -> PackedFloat32Array:
	var c: = 2.0 * half / (n - 1)
	var out: = PackedFloat32Array()
	out.resize(CLAY_SIZE * CLAY_SIZE)
	for j in CLAY_SIZE:
		for i in CLAY_SIZE:
			var p: = clay_point(i, j)
			var q: = p.clamp(Vector2( - half, - half), Vector2(half, half))
			var fx: = (q.x + half) / c
			var fz: = (q.y + half) / c
			var a: = clampi(int(fx), 0, n - 2)
			var b: = clampi(int(fz), 0, n - 2)
			var tx: = fx - a
			var tz: = fz - b
			var k: = b * n + a
			var v: = lerpf(lerpf(src[k], src[k + 1], tx), lerpf(src[k + n], src[k + n + 1], tx), tz)
			out[j * CLAY_SIZE + i] = maxf(v + p.distance_to(q), p.length() - MAX_REACH)
	return out



static func clay_from(body: BodyPlan) -> PackedFloat32Array:
	var field: = BodyField.new(body)
	var out: = PackedFloat32Array()
	out.resize(CLAY_SIZE * CLAY_SIZE)
	for j in CLAY_SIZE:
		for i in CLAY_SIZE:
			var p: = clay_point(i, j)
			out[j * CLAY_SIZE + i] = maxf(minf(field.distance(p), core_distance(p)), p.length() - MAX_REACH)
	return out


static func _legacy_strokes(d: Dictionary) -> BodyPlan:
	var plan: = BodyPlan.new()
	var raw_flags: Array = d.get("flags", []) if d.get("flags") is Array else []
	var raw: Array = d.strokes
	for k in raw.size():
		var flat: Array = raw[k] if raw[k] is Array else []
		var s: = PackedVector3Array()
		for j in range(0, flat.size() - 2, 3):
			var x: = float(flat[j])
			var z: = float(flat[j + 1])
			var r: = float(flat[j + 2])
			if is_finite(x) and is_finite(z) and is_finite(r):
				var p: = Vector2(x, z).limit_length(MAX_REACH)
				s.append(Vector3(p.x, p.y, clampf(r, MIN_RADIUS, MAX_RADIUS)))
		if not s.is_empty():
			plan.strokes.append(s)
			plan.stroke_flags.append(int(raw_flags[k]) if k < raw_flags.size() else 0)
	return plan if not plan.strokes.is_empty() else null
