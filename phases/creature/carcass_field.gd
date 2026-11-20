class_name CarcassField
extends Node3D

















const SKIN_BITTEN: = preload("res://phases/creature/shaders/skin_bitten.gdshader")


const MAX_BITES: = 32


const BITE_RADII: = 0.55


const TOUCH_RADII: = 0.45
const REACH_UP_RADII: = 0.5


const HOME_RADII: = 1.0

const DOWN_EASE: = 0.3



const EATEN_ENOUGH: = 0.8
const DECAY_SECONDS: = 150.0
const FADE_SECONDS: = 1.2
const MAX_CARCASSES: = 10

const ROLL: = 1.4
const LIE_HEIGHT: = 0.45


const VOLUME_SAMPLES: = 3000
const BITE_SAMPLES: = 64

const SKIN_TOLERANCE: = 0.004

const SLIVER_SAMPLES: = 96
const SLIVER_HOLES: = 2


class Carcass:
	extends RefCounted
	var def: CreatureDef
	var size: = 1.0
	var radius: = 1.0


	var extent: = 1.0
	var at: = Vector2.ZERO

	var worth: = 0.0
	var left: = 1.0


	var unpaid: = 1.0
	var node: Node3D
	var body: CreatureBody

	var bites: Array[Vector4] = []

	var floor_plane: = Plane(Vector3.UP, -1000000.0)



	var volume: = 1.0
	var flesh: = PackedVector3Array()
	var flesh_ids: = PackedInt32Array()
	var flesh_total: = 1

	var spacing: = 0.1

	var sunk: = 0.0
	var age: = 0.0
	var fading: = -1.0

	var yours: = false

	var eater: = 0


	var gone: = false

	func alive() -> bool:
		return not gone and fading < 0.0 and left > 1.0 - EATEN_ENOUGH


var creatures: LandCreatureField
var height_at: Callable
var carcasses: Array[Carcass] = []

static var _insides: = {}


static var _links: = {}

const LINK_SPACINGS: = 1.8

static var _ball: = PackedVector3Array()



func add_fallen(c: Organism) -> Carcass:
	if c == null or c.creature == null or c.body == null:
		return null
	return add(c.creature, c.size, c.plane_position(), c.body.rotation.y, int(c.get_meta(&"variant", 0)))



func add(def: CreatureDef, size: float, at: Vector2, yaw: float, variant: int = 0) -> Carcass:
	if creatures == null:
		return null
	while carcasses.size() >= MAX_CARCASSES:
		_remove(carcasses[0])
	var k: = Carcass.new()
	k.def = def
	k.size = size
	k.radius = creatures._radius_for(size)
	k.at = at
	k.worth = def.biomass_value(size)
	k.node = Node3D.new()
	k.node.name = "Carcass"
	add_child(k.node)
	k.node.position = Vector3(at.x, _ground(at), at.y)
	k.node.rotation.y = yaw
	k.body = creatures.build_body(def, variant, k.node)
	k.body.ground = Callable()
	k.body.set_radius(k.radius)
	k.body.skin.shader = SKIN_BITTEN
	k.body.skin.set_shader_parameter(&"bite_count", 0)

	k.body.rotation.z = ROLL if randf() < 0.5 else - ROLL
	k.body.position.y = k.radius * LIE_HEIGHT
	k.body.set_process(false)
	_update_space(k)
	_measure(k)
	carcasses.append(k)
	return k




func gnaw(k: Carcass, share: float, from: Vector2) -> void :
	var side: = from.normalized() if from != Vector2.ZERO else Vector2.from_angle(randf() * TAU)
	var tries: = 0
	while k.left > 1.0 - share and tries < 8:
		var p: = k.at + side.rotated(randf_range(-0.6, 0.6)) * k.radius * 3.0
		bite(k, Vector3(p.x, k.node.position.y + k.radius * LIE_HEIGHT, p.y), k.radius * 0.7, true)
		tries += 1



func nearest(at: Vector2, radius: float, edible: Callable = Callable()) -> Carcass:
	var best: Carcass = null
	var best_d: = radius
	for k in carcasses:
		if not k.alive() or (edible.is_valid() and not (edible.call(k) == true)):
			continue
		var d: = k.at.distance_to(at) - k.extent
		if d < best_d:
			best_d = d
			best = k
	return best



func within(at: Vector2, radius: float, first: Carcass = null) -> Array[Carcass]:
	var out: Array[Carcass] = []
	for k in carcasses:
		if k.alive() and k.at.distance_to(at) - k.extent < radius:
			if k == first:
				out.push_front(k)
			else:
				out.append(k)
	return out




func flesh_near(k: Carcass, from: Vector3, max_y: float = INF) -> Vector3:
	if not k.alive() or not is_instance_valid(k.body) or k.flesh.is_empty():
		return Vector3.INF
	var to_body: = _to_body(k)
	var from_body: = to_body.affine_inverse()
	var m: = to_body * from



	var q: = Vector3.INF
	var best: = INF
	for p in k.flesh:
		var w: = from_body * p
		if max_y != INF and w.y > max_y:
			continue
		var dy: = w.y - from.y
		var d: = (w.x - from.x) * (w.x - from.x) + (w.z - from.z) * (w.z - from.z) + (dy * dy * DOWN_EASE * DOWN_EASE if dy < 0.0 else dy * dy)
		if d < best:
			best = d
			q = p
	if q == Vector3.INF:
		return Vector3.INF
	var span: = q.distance_to(m)
	var dir: = (q - m) / maxf(span, 1e-06)
	var t: = 0.0
	var at: = q
	for i in 64:
		var p: = m + dir * t
		var d: = _solid(k, p)
		if d < SKIN_TOLERANCE:
			at = p
			break
		t += d
		if t >= span:
			break
	return from_body * at




func touching(k: Carcass, mouth: Vector3, eater_radius: float, slack_radii: = TOUCH_RADII) -> Vector3:
	var at: = flesh_near(k, mouth, reach_top(mouth, eater_radius))
	return at if reaches(k, mouth, at, eater_radius, slack_radii, false) else Vector3.INF




func reaches(k: Carcass, mouth: Vector3, contact: Vector3, eater_radius: float, slack_radii: = TOUCH_RADII, check: = true) -> bool:
	if contact == Vector3.INF or contact.y > reach_top(mouth, eater_radius):
		return false
	if Vector2(contact.x - mouth.x, contact.z - mouth.z).length() > eater_radius * slack_radii:
		return false
	return not check or has_flesh_at(k, contact)





func approach(k: Carcass, mouth: Vector3, reach: float, eater_radius: float, mouth_height: float = NAN) -> Dictionary:
	var top: = reach_top(mouth, eater_radius) if is_nan(mouth_height) else reach_top_at(k, mouth_height, eater_radius)
	var at: = flesh_near(k, mouth, top)
	if at == Vector3.INF:
		return {}
	return {"stand": stand_for(k, at, Vector2(mouth.x, mouth.z), reach), "face": Vector2(at.x, at.z), "contact": at}




func stand_for(k: Carcass, contact: Vector3, from: Vector2, reach: float) -> Vector2:
	var spot: = Vector2(contact.x, contact.z)
	var back: = from - spot
	if back.length_squared() < 1e-06:
		back = spot - k.at
	if back.length_squared() < 1e-06:
		back = Vector2.RIGHT
	return spot + back.normalized() * reach



static func reach_top(mouth: Vector3, eater_radius: float) -> float:
	return mouth.y + eater_radius * REACH_UP_RADII




func reach_top_at(k: Carcass, mouth_height: float, eater_radius: float) -> float:
	return k.node.position.y + mouth_height + eater_radius * REACH_UP_RADII




func has_flesh_at(k: Carcass, contact: Vector3) -> bool:
	if not k.alive() or not is_instance_valid(k.body) or contact == Vector3.INF:
		return false
	var p: = _to_body(k) * contact
	if _solid(k, p) > SKIN_TOLERANCE * 4.0:
		return false
	var near: = k.spacing * k.spacing * 2.25
	for q in k.flesh:
		if q.distance_squared_to(p) < near:
			return true
	return false





func bite(k: Carcass, mouth: Vector3, eater_radius: float, quiet: = false) -> float:
	var at: = flesh_near(k, mouth)
	return 0.0 if at == Vector3.INF else apply_bite(k, plan_bite(k, at, eater_radius), quiet)





func plan_bite(k: Carcass, contact: Vector3, eater_radius: float) -> Dictionary:
	if not k.alive() or not is_instance_valid(k.body) or contact == Vector3.INF:
		return {}
	var to_body: = _to_body(k)
	var scale: = to_body.basis.get_scale().x
	return {"center": to_body * contact, "r": eater_radius * BITE_RADII * scale, "world": contact}





func apply_bite(k: Carcass, plan: Dictionary, quiet: = false) -> float:
	if plan.is_empty() or not k.alive() or not is_instance_valid(k.body):
		return 0.0
	var center: Vector3 = plan.center
	var r: = float(plan.r)
	var share: = _flesh_in(k, center, r) * 4.0 / 3.0 * PI * r * r * r / k.volume
	share += _cut(k, Vector4(center.x, center.y, center.z, r))

	_clear_slivers(k, center, r)
	share += _drop_loose(k, quiet)
	share = minf(share, k.left)
	k.left -= share

	var pay: = minf(share / EATEN_ENOUGH, k.unpaid)
	if k.flesh.is_empty() or k.left <= 1.0 - EATEN_ENOUGH:
		pay = k.unpaid
	k.unpaid -= pay
	k.age = 0.0
	_apply_bites(k)
	_settle(k)
	if not quiet:
		_spray(k, plan.world, r / _to_body(k).basis.get_scale().x)
		_jiggle(k)
	if not k.alive() or k.flesh.is_empty():
		_fade(k)
	return pay





func _drop_loose(k: Carcass, quiet: = false) -> float:
	var n: = k.flesh.size()
	if n == 0:
		return 0.0
	var links: Array = _links[k.def.id]
	var starts: PackedInt32Array = links[0]
	var near: PackedInt32Array = links[1]

	var left: = PackedInt32Array()
	left.resize(starts.size())
	left.fill(-1)
	for i in n:
		left[k.flesh_ids[i]] = i
	var from_body: = _to_body(k).affine_inverse()
	var step: = k.spacing / _to_body(k).basis.get_scale().x

	var heights: = PackedFloat32Array()
	heights.resize(n)
	var lowest: = INF
	for i in n:
		heights[i] = (from_body * k.flesh[i]).y
		lowest = minf(lowest, heights[i])
	var ground: = lowest + step * 1.5

	var held: = PackedByteArray()
	held.resize(n)
	var queue: = PackedInt32Array()
	for i in n:
		if heights[i] < ground:
			held[i] = 1
			queue.append(i)
	var head: = 0
	while head < queue.size():
		var s: = k.flesh_ids[queue[head]]
		head += 1
		for e in range(starts[s - 1] if s > 0 else 0, starts[s]):
			var j: = left[near[e]]
			if j >= 0 and held[j] == 0:
				held[j] = 1
				queue.append(j)
	if queue.size() == n:
		return 0.0

	var loose: = PackedInt32Array()
	var kept: = PackedVector3Array()
	var kept_ids: = PackedInt32Array()
	for i in n:
		if held[i] == 0:
			loose.append(i)
		else:
			kept.append(k.flesh[i])
			kept_ids.append(k.flesh_ids[i])
	var center: = Vector3.ZERO
	for i in loose:
		center += k.flesh[i]
	center /= loose.size()
	var reach: = 0.0
	for i in loose:
		reach = maxf(reach, k.flesh[i].distance_to(center))
	k.flesh = kept
	k.flesh_ids = kept_ids

	var room: = reach + k.spacing
	for p in kept:
		room = minf(room, p.distance_to(center) - k.spacing * 0.5)
	if room > k.spacing * 0.5:
		_cut(k, Vector4(center.x, center.y, center.z, room))
	_apply_bites(k)
	if not quiet:
		_spray(k, from_body * center, (reach + k.spacing) / _to_body(k).basis.get_scale().x)
	return float(loose.size()) / k.flesh_total




func _clear_slivers(k: Carcass, center: Vector3, r: float) -> void :
	var rng: = RandomNumberGenerator.new()
	var clear: = k.spacing * k.spacing * 4.0
	var size: = minf(k.spacing, r * 0.5)
	var made: = 0
	for i in SLIVER_SAMPLES:
		var p: = center + Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * r * 2.2
		if _solid(k, p) >= 0.0:
			continue
		var fleshy: = false
		for q in k.flesh:
			if q.distance_squared_to(p) < clear:
				fleshy = true
				break
		if fleshy:
			continue
		_cut(k, Vector4(p.x, p.y, p.z, size))
		made += 1
		if made >= SLIVER_HOLES:
			return





func _settle(k: Carcass) -> void :
	if k.flesh.is_empty() or not is_instance_valid(k.body):
		return
	var from_body: = _to_body(k).affine_inverse()
	var low: = INF
	for p in k.flesh:
		low = minf(low, (from_body * p).y)

	var step: = k.spacing / _to_body(k).basis.get_scale().x
	var gap: = low - step * 0.5 - k.node.position.y
	if gap < step:
		return
	k.sunk += gap - step * 0.25
	var to_y: = k.radius * LIE_HEIGHT - k.sunk
	k.body.position.y = to_y
	k.floor_plane = _to_body(k) * Plane(Vector3.UP, k.node.position.y)
	_update_space(k)





func _solid(k: Carcass, p: Vector3) -> float:
	var d: = k.body.prim.sdf(p)
	d = maxf(d, - k.floor_plane.distance_to(p))
	for b in k.bites:
		d = maxf(d, b.w - Vector3(b.x, b.y, b.z).distance_to(p))
	return d



func _flesh_in(k: Carcass, center: Vector3, r: float) -> float:
	if _ball.is_empty():
		var rng: = RandomNumberGenerator.new()
		rng.seed = 7
		while _ball.size() < BITE_SAMPLES:
			var u: = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
			if u.length_squared() <= 1.0:
				_ball.append(u)
	var inside: = 0
	for u in _ball:
		if _solid(k, center + u * r) < 0.0:
			inside += 1
	return float(inside) / _ball.size()



func _measure(k: Carcass) -> void :
	var to_body: = _to_body(k)
	var from_body: = to_body.affine_inverse()
	k.floor_plane = to_body * Plane(Vector3.UP, k.node.position.y)
	var prim: = k.body.prim
	var box: = prim.bounds()
	var side: = pow(box.get_volume() / VOLUME_SAMPLES, 1.0 / 3.0)
	var cell: = side * side * side
	if not _insides.has(k.def.id):

		var rng: = RandomNumberGenerator.new()
		rng.seed = hash(k.def.id)
		var points: = PackedVector3Array()
		var n: = Vector3i((box.size / side).ceil())
		for x in n.x:
			for y in n.y:
				for z in n.z:
					var jitter: = Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25))
					var p: = box.position + (Vector3(x, y, z) + Vector3.ONE * 0.5 + jitter) * side
					if prim.sdf(p) < 0.0:
						points.append(p)
		_insides[k.def.id] = points
		_links[k.def.id] = _link(points, side * LINK_SPACINGS)
	var floor_y: = k.node.position.y
	var all: PackedVector3Array = _insides[k.def.id]
	for i in all.size():
		if (from_body * all[i]).y > floor_y:
			k.flesh.append(all[i])
			k.flesh_ids.append(i)
	k.volume = maxf(k.flesh.size() * cell, 1e-06)
	k.flesh_total = maxi(k.flesh.size(), 1)
	k.spacing = side

	var far: = 0.0
	for p in k.flesh:
		var w: = from_body * p
		far = maxf(far, Vector2(w.x, w.z).distance_to(k.at))
	k.extent = maxf(far + side / to_body.basis.get_scale().x, k.radius)




static func _link(points: PackedVector3Array, link: float) -> Array:
	var link2: = link * link
	var cells: = {}
	for i in points.size():
		var key: = Vector3i((points[i] / link).floor())
		var cell: PackedInt32Array = cells.get(key, PackedInt32Array())
		cell.append(i)
		cells[key] = cell
	var starts: = PackedInt32Array()
	starts.resize(points.size())
	var near: = PackedInt32Array()
	for i in points.size():
		var p: = points[i]
		var key: = Vector3i((p / link).floor())
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					var cell: Variant = cells.get(key + Vector3i(dx, dy, dz))
					if cell == null:
						continue
					for j in cell as PackedInt32Array:
						if j != i and points[j].distance_squared_to(p) <= link2:
							near.append(j)
		starts[i] = near.size()
	return [starts, near]






func _cut(k: Carcass, b: Vector4) -> float:
	k.bites.append(b)
	_carve(k, b)
	if k.bites.size() <= MAX_BITES:
		return 0.0
	var best_i: = 0
	var best_j: = 1
	var best: = Vector4.ZERO
	var growth: = INF
	for i in k.bites.size():
		for j in range(i + 1, k.bites.size()):
			var e: = _enclosing(k.bites[i], k.bites[j])
			var g: = e.w - maxf(k.bites[i].w, k.bites[j].w)
			if g < growth:
				growth = g
				best = e
				best_i = i
				best_j = j
	k.bites[best_i] = best
	k.bites.remove_at(best_j)
	return float(_carve(k, best)) / k.flesh_total



static func _enclosing(a: Vector4, b: Vector4) -> Vector4:
	var ca: = Vector3(a.x, a.y, a.z)
	var cb: = Vector3(b.x, b.y, b.z)
	var d: = ca.distance_to(cb)
	if d + b.w <= a.w:
		return a
	if d + a.w <= b.w:
		return b
	var r: = (d + a.w + b.w) * 0.5
	var c: = ca + (cb - ca) / maxf(d, 1e-09) * (r - a.w)
	return Vector4(c.x, c.y, c.z, r)




func _carve(k: Carcass, b: Vector4, own: = Vector4.ZERO) -> int:
	var at: = Vector3(b.x, b.y, b.z)
	var r2: = b.w * b.w
	var own_at: = Vector3(own.x, own.y, own.z)
	var own_r2: = own.w * own.w
	var extra: = 0
	var kept: = PackedVector3Array()
	var kept_ids: = PackedInt32Array()
	for i in k.flesh.size():
		var p: = k.flesh[i]
		if p.distance_squared_to(at) > r2:
			kept.append(p)
			kept_ids.append(k.flesh_ids[i])
		elif p.distance_squared_to(own_at) > own_r2:
			extra += 1
	k.flesh = kept
	k.flesh_ids = kept_ids
	return extra



func _spray(k: Carcass, at: Vector3, size: float) -> void :
	var bits: = CPUParticles3D.new()
	bits.one_shot = true
	bits.emitting = false
	bits.amount = 10
	bits.lifetime = 0.55
	bits.explosiveness = 0.95
	bits.local_coords = false
	var mesh: = SphereMesh.new()
	mesh.radius = size * 0.16
	mesh.height = size * 0.3
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.13, 0.11)
	mat.roughness = 0.35
	mesh.material = mat
	bits.mesh = mesh
	bits.direction = Vector3.UP
	bits.spread = 70.0
	bits.initial_velocity_min = size * 2.5
	bits.initial_velocity_max = size * 5.0
	bits.gravity = Vector3(0.0, - size * 22.0, 0.0)
	bits.scale_amount_min = 0.5
	bits.scale_amount_max = 1.2
	var fade: = Curve.new()
	fade.add_point(Vector2(0.0, 1.0))
	fade.add_point(Vector2(0.75, 0.9))
	fade.add_point(Vector2(1.0, 0.0))
	bits.scale_amount_curve = fade
	add_child(bits)
	bits.global_position = at
	bits.emitting = true
	get_tree().create_timer(bits.lifetime + 0.2).timeout.connect(bits.queue_free)



func _jiggle(k: Carcass) -> void :
	if not is_instance_valid(k.body):
		return
	var squash: = func(t: float) -> void :
		if is_instance_valid(k.body):
			k.body.scale = Vector3(1.0 + 0.07 * t, 1.0 - 0.08 * t, 1.0 + 0.07 * t) * k.radius
			_update_space(k)
	k.body.create_tween().tween_method(squash, 1.0, 0.0, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)



func _to_body(k: Carcass) -> Transform3D:
	return k.body.torso().global_transform.affine_inverse()


func _update_space(k: Carcass) -> void :
	k.body.skin.set_shader_parameter(&"to_body", _to_body(k))
	k.body.skin.set_shader_parameter(&"from_body", k.body.torso().global_transform)


func _apply_bites(k: Carcass) -> void :
	var arr: Array[Vector4] = []
	arr.assign(k.bites)
	while arr.size() < MAX_BITES:
		arr.append(Vector4.ZERO)
	k.body.skin.set_shader_parameter(&"bites", arr)
	k.body.skin.set_shader_parameter(&"bite_count", k.bites.size())

	var parts: = k.body.torso().get_node_or_null(^"Parts")
	if parts == null:
		return
	var to_body: = _to_body(k)
	for part in parts.get_children():
		var p: Vector3 = to_body * (part as Node3D).global_position
		for b in k.bites:
			if p.distance_to(Vector3(b.x, b.y, b.z)) < b.w * 1.1:
				(part as Node3D).visible = false


func _process(delta: float) -> void :
	for k in carcasses.duplicate():
		if k.fading >= 0.0:
			k.fading += delta
			var t: = clampf(k.fading / FADE_SECONDS, 0.0, 1.0)
			k.body.scale = Vector3.ONE * k.radius * (1.0 - 0.6 * t)
			k.body.position.y = (k.radius * LIE_HEIGHT - k.sunk) * (1.0 - t) - k.radius * 0.3 * t
			_update_space(k)
			if t >= 1.0:
				_remove(k)
			continue
		k.age += delta
		if k.age > DECAY_SECONDS:
			_fade(k)


func _fade(k: Carcass) -> void :
	if k.fading < 0.0:
		k.fading = 0.0


func _remove(k: Carcass) -> void :
	k.gone = true
	carcasses.erase(k)
	if is_instance_valid(k.node):
		k.node.queue_free()



func clear_far(center: Vector2, radius: float) -> void :
	for k in carcasses.duplicate():
		if k.at.distance_to(center) > radius:
			_remove(k)


func _ground(p: Vector2) -> float:
	return float(height_at.call(p)) if height_at.is_valid() else 0.0



func refresh_heights() -> void :
	for k in carcasses:
		k.node.position.y = _ground(k.at)
		_update_space(k)
