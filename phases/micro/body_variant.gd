class_name BodyVariant
extends RefCounted




const MESH_CACHE_SIZE: = 8


static var _cache: Dictionary = {}
static var _cache_order: Array[int] = []

var plan: BodyPlan
var field: BodyField
var mesh: ArrayMesh

var shape: BodyShape

var decorations: Array[Dictionary] = []

var hue_shift: = 0.0
var value_mult: = 1.0
var index: = 0
var _mouth: = Vector2.INF




static func build(body: BodyPlan, cell: float = 0.07, with_shape: bool = true) -> BodyVariant:
	var v: = BodyVariant.new()
	v.plan = body
	v.field = BodyField.new(body)
	var r: = BodyMesher.clay_raster(v.field, body.height) if body.is_clay() else BodyMesher.raster(body, cell)
	v.mesh = BodyMesher.triangulate(r) if not r.is_empty() else ArrayMesh.new()
	v.shape = BodyShape.from_grid(r.dist, r.nx, r.nz, r.origin, r.cell) if with_shape and not r.is_empty()\
	else BodyShape.disc()
	v._resolve_decorations()
	return v




static func for_plan(body: BodyPlan) -> BodyVariant:
	var key: = hash([body.clay, body.height])
	if not _cache.has(key):
		var built: = build(body)
		_cache[key] = [built.mesh, built.shape]
		_cache_order.append(key)
		if _cache_order.size() > MESH_CACHE_SIZE:
			_cache.erase(_cache_order.pop_front())
	var v: = BodyVariant.new()
	v.plan = body
	v.field = BodyField.new(body)
	v.mesh = _cache[key][0]
	v.shape = _cache[key][1]
	v._resolve_decorations()
	return v




func socket_transform(socket: StringName) -> Dictionary:
	var f: = BodySockets.frame(plan, socket)
	var at: Vector2 = f.at
	if Sockets.is_internal(socket):
		var h: = field.height_at(at)
		return {"position": Vector3(at.x, maxf(h - 0.12, h * 0.55), at.y), "normal": Vector3.UP, "tag": f.tag}
	if Sockets.is_top(socket):

		return {"position": Vector3(at.x, field.height_at(at) - 0.04, at.y), "normal": Vector3.UP, "tag": f.tag}
	var n: Vector2 = f.normal
	return {"position": Vector3(at.x, 0.0, at.y), "normal": Vector3(n.x, 0.0, n.y), "tag": f.tag}




func mouth_point() -> Vector2:
	if _mouth == Vector2.INF:
		_mouth = field.outline_on_ray(Vector2(0.0, 1.0))
		for d in decorations:
			if int(d.visual) == PartDef.Visual.JAW:
				var p: Vector3 = d.position
				var n: Vector3 = d.normal
				_mouth = Vector2(p.x, p.z) + Vector2(n.x, n.z) * PartVisuals.tip_reach(PartDef.Visual.JAW) * float(d.size)
				break
	return _mouth



func surface_point(at: Vector2) -> Vector3:
	return Vector3(at.x, field.height_at(at), at.y)


func _resolve_decorations() -> void :
	decorations.clear()
	for d in plan.decorations:
		_add_decoration(d, d.at, d.direction)
		if d.mirror:
			_add_decoration(d, Vector2( - d.at.x, d.at.y), Vector2( - d.direction.x, d.direction.y))


func _add_decoration(d: BodyDecoration, at: Vector2, dir: Vector2) -> void :
	var entry: = {"visual": d.visual, "size": d.size, "color": d.color, "on_top": d.on_top}
	if d.on_top:
		var h: = field.height_at(at)
		entry.position = Vector3(at.x, maxf(h - 0.06 * d.size, h * 0.6), at.y)
		var facing: = dir if dir != Vector2.ZERO else Vector2(0.0, 1.0)
		entry.normal = Vector3(facing.x, 0.0, facing.y).normalized()
	else:
		var p: = field.project_to_outline(at)
		var n: = dir.normalized() if dir != Vector2.ZERO else field.gradient(p)
		entry.position = Vector3(p.x, 0.0, p.y)
		entry.normal = Vector3(n.x, 0.0, n.y)
	decorations.append(entry)
