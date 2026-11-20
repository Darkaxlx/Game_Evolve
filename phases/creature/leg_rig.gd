class_name LegRig
extends Node3D



























const SWING: = 0.42

const MIN_CADENCE: = 1.4
const MAX_CADENCE: = 3.4

const SETTLE: = 0.3

const STEP_HEIGHT: = 0.2

const BOB: = 0.035

const TUBE_SIDES: = 14
const TUBE_RINGS: = 5


const FIN_FLATS: Array[Vector2] = [Vector2(1.0, 1.0), Vector2(1.15, 0.8), Vector2(1.7, 0.45), Vector2(1.9, 0.4)]
const FIN_SHIN: = Vector3(1.7, 1.0, 0.45)
const FIN_FOOT: = Vector3(1.9, 1.0, 0.4)

const ARM_SWING: = 0.5
const ARM_IDLE: = 0.05






const TAIL_SWAY_IDLE: = 0.12
const TAIL_SWAY: = 0.35
const TAIL_STIFF: = 70.0
const TAIL_DAMP: = 9.0
const TAIL_HOLD: = Vector2(0.35, 0.9)
const TAIL_BOUNCE: = 0.12
const TAIL_MAX: = 1.3



const ROLL: = 0.06
const WIGGLE_WALK: = 0.04
const WIGGLE_SPRAWL: = 0.1
const WIGGLE_CRAWL: = 0.2
const LEAN: = 0.08
const NOD: = 0.025
const THUMP: = 0.025

const STRIKE_SWING: = 1.3
const STRIKE_TIME: = 0.3


class Leg:
	extends RefCounted
	var def: LegPartDef


	var hip: = Vector3.ZERO
	var knee0: = Vector3.ZERO
	var ankle0: = Vector3.ZERO
	var toe0: = Vector3.ZERO

	var thick: = Vector3(0.08, 0.06, 0.05)
	var thigh_len: = 0.5
	var shin_len: = 0.5

	var foot_vec: = Vector3.ZERO

	var pole: = Vector3.RIGHT
	var group: = 0


	var smooth: = false
	var slot: = 0
	var hip_normal: = Vector3.RIGHT

	var skirt: = {}


	var built_through: = PackedVector3Array()
	var tube_turn: = 0

	var foot: = Vector3.ZERO
	var planted: = false
	var stepping: = false
	var step_from: = Vector3.ZERO
	var step_to: = Vector3.ZERO
	var thigh: MeshInstance3D
	var shin: MeshInstance3D
	var sole: MeshInstance3D
	var paw: MeshInstance3D
	var tube: MeshInstance3D


	var free: = false
	var points0: Array[Vector3] = []
	var segs: Array[MeshInstance3D] = []

	var wag: = PackedFloat32Array()
	var wag_v: = PackedFloat32Array()

	func nodes() -> Array:
		return [thigh, shin, sole, paw, tube] + segs


	func reach() -> float:
		return thigh_len + shin_len


	func set_pose(p_hip: Vector3, p_knee: Vector3, p_ankle: Vector3, p_toe: Vector3) -> void :
		hip = p_hip
		knee0 = p_knee
		ankle0 = p_ankle
		toe0 = p_toe
		thigh_len = maxf(hip.distance_to(knee0), 0.001)
		shin_len = maxf(knee0.distance_to(ankle0), 0.001)
		foot_vec = toe0 - ankle0
		var line: = ankle0 - hip
		var bend: = knee0 - hip
		if line.length_squared() > 1e-08:
			bend -= line.normalized() * bend.dot(line.normalized())
		if bend.length_squared() < 1e-08:
			bend = Vector3(signf(hip.x) if absf(hip.x) > 0.001 else 1.0, 0.3, 0.2)
		pole = bend.normalized()


var legs: Array[Leg] = []

var lift: = 0.0

var phase: = 0.0
var pace: = 0.0

var current_bob: = 0.0

var belly_drags: = true


var ground: Callable
var _body: Node3D

var _skin_space: Node3D
var _material: Material

var _built_scale: = -1.0

var _turn_rate: = 0.0
var _last_heading: = INF
var _time: = 0.0

var _strike: = 0.0


var sway: = Vector3.ZERO
var hold_torso: = false
var _thump: = 0.0
var _lean: = 0.0
var _heading_delta: = 0.0
var _dt: = 0.0
var _wiggle: = WIGGLE_WALK

var _norm: = 1.0



var tube_every: = 1
var _frame: = 0

const TUBE_STILL: = 0.004






func setup(body: Node3D, placed: Array, p_lift: float, material: Material, skin_space: Node3D = null) -> void :
	_body = body
	_material = material
	_skin_space = skin_space
	top_level = true
	for leg in legs:
		for n in leg.nodes():
			if n != null:
				n.queue_free()
	legs.clear()
	belly_drags = true
	for p: Dictionary in placed:
		var leg: = Leg.new()
		leg.def = p.def
		if p.has("points"):
			leg.free = true
			leg.points0.assign(p.points)
			leg.hip = leg.points0[0]
		else:
			leg.set_pose(p.hip, p.knee, p.ankle, p.toe)
		leg.thick = p.get("thick", leg.thick)
		leg.smooth = (p.get("smooth", false) == true) and skin_space != null
		leg.slot = int(p.get("slot", 0))
		leg.hip_normal = p.get("hip_normal", Vector3.RIGHT)
		leg.skirt = p.get("skirt", {})
		leg.tube_turn = legs.size()
		legs.append(leg)
		if LegChain.is_walking(leg.def):
			belly_drags = false
	_assign_groups()
	lift = p_lift
	_built_scale = -1.0
	_norm = skin_space.scale.x if skin_space != null else 1.0
	_wiggle = WIGGLE_CRAWL if belly_drags else WIGGLE_WALK
	for leg in legs:
		if not belly_drags and String(leg.def.id).contains("sprawl"):
			_wiggle = WIGGLE_SPRAWL







func _assign_groups() -> void :
	var sides: Array = [[], []]
	for leg in legs:
		if not leg.free:
			sides[0 if leg.hip.x < -0.001 else 1].append(leg)
	for side in 2:
		var row: Array = sides[side]
		row.sort_custom( func(a: Leg, b: Leg) -> bool: return a.hip.z > b.hip.z)
		for i in row.size():
			(row[i] as Leg).group = (i + side) % 2



func update(delta: float, velocity: Vector3, ground_y: float) -> void :
	if _body == null or legs.is_empty():
		return
	var scale: = _body.global_transform.basis.get_scale().x
	if not is_equal_approx(scale, _built_scale):
		_rebuild_visuals(scale)
	var speed: = Vector2(velocity.x, velocity.z).length()
	var stride: = stride_length(scale)
	_dt = delta
	_thump = _thump * exp( - delta * 14.0)
	current_bob = bob()
	_lean = lerpf(_lean, LEAN * pace, clampf(delta * 4.0, 0.0, 1.0))
	var cycle: = TAU * phase
	sway = Vector3(_lean + NOD * pace * sin(2.0 * cycle), _wiggle * pace * sin(cycle), 
		0.0 if belly_drags else ROLL * pace * sin(cycle + PI * 0.5))


	if _skin_space != null:
		_skin_space.position.y = lift + current_bob
		if not hold_torso:
			_skin_space.rotation = sway
	_time += delta
	_frame += 1
	_strike = maxf(_strike - delta, 0.0)
	_track_turning(delta)

	var rests: Array[Vector3] = []
	var settle: = false
	for leg in legs:
		if leg.free:
			rests.append(Vector3.ZERO)
			continue
		var rest: = _rest(leg, ground_y)
		rests.append(rest)
		if not leg.planted:
			leg.foot = rest
			leg.planted = true
		elif not leg.stepping and Vector2(leg.foot.x - rest.x, leg.foot.z - rest.z).length() > SETTLE * stride:
			settle = true
	var walking: = speed > 0.04 * scale
	var swinging: = false
	for leg in legs:
		swinging = swinging or leg.stepping
	var cadence: = clampf(speed / maxf(stride, 0.0001), MIN_CADENCE, MAX_CADENCE)
	if walking or settle or swinging:
		phase = fposmod(phase + delta * cadence, 1.0)
	pace = move_toward(pace, clampf(speed / maxf(stride * MIN_CADENCE, 0.0001), 0.0, 1.0), delta * 4.0)

	var lead: = velocity * (1.0 - SWING) / cadence * 0.5
	for i in legs.size():
		var leg: = legs[i]
		if leg.free:
			_pose_free(leg)
			continue
		var local: = fposmod(phase + 0.5 * leg.group, 1.0)
		var in_air: = (walking or settle or swinging) and local < SWING
		var target: = rests[i] + lead
		target.y = _ground_y(target, ground_y)
		if in_air:
			if not leg.stepping:
				leg.stepping = true
				leg.step_from = leg.foot
			var k: = local / SWING
			leg.step_to = target
			leg.foot = leg.step_from.lerp(target, smoothstep(0.0, 1.0, k)) + Vector3.UP * sin(PI * k) * STEP_HEIGHT * leg.reach() * scale
		elif leg.stepping:
			leg.stepping = false
			leg.foot = Vector3(leg.step_to.x, _ground_y(leg.step_to, ground_y), leg.step_to.z)
			_thump = 1.0
		_pose(leg, hip_world(leg))



func strike() -> void :
	_strike = STRIKE_TIME



func stride_length(scale: float) -> float:
	var total: = 0.0
	var n: = 0
	for leg in legs:
		if not leg.free:
			total += 2.0 * leg.def.stride * leg.reach()
			n += 1
	if n == 0:
		return 0.5 * scale
	return total / n * scale



func _track_turning(delta: float) -> void :
	var fwd: = _body.global_transform.basis.z
	var heading: = atan2(fwd.x, fwd.z)
	_heading_delta = 0.0
	if _last_heading != INF and delta > 0.0:
		_heading_delta = wrapf(heading - _last_heading, - PI, PI)
		var rate: = _heading_delta / delta
		_turn_rate = lerpf(_turn_rate, rate, clampf(delta * 6.0, 0.0, 1.0))
	_last_heading = heading




func _pose_free(leg: Leg) -> void :
	var xf: = _body.global_transform
	var pts: Array[Vector3] = []
	for q in leg.points0:
		pts.append(_on_torso(q))
	var side: = 1.0 if leg.hip.x >= 0.0 else -1.0
	if leg.def.style == LegPartDef.Style.ARM:
		var angle: = ARM_SWING * pace * sin(TAU * phase + (0.0 if side > 0.0 else PI)) + ARM_IDLE * sin(_time * 1.3 + side)
		if _strike > 0.0:

			angle -= STRIKE_SWING * sin(PI * (1.0 - _strike / STRIKE_TIME))
		var axis: = xf.basis.x.normalized()
		for i in range(1, pts.size()):
			pts[i] = pts[0] + (pts[i] - pts[0]).rotated(axis, angle)
	else:
		pts = _wag(leg, pts, xf)
	if leg.tube != null:
		_tube_through(leg, pts, _body.global_transform.basis.get_scale().x)
		return

	var before: = (pts[1] - pts[0]).normalized()
	var thin: = LimbMesh.facing(xf.basis.z.normalized(), xf.basis.y.normalized(), before)
	for i in leg.segs.size():
		var dir: = (pts[i + 1] - pts[i]).normalized()
		thin = LimbMesh.transport(thin, before, dir)
		before = dir
		_segment(leg.segs[i], pts[i], pts[i + 1], thin)
	if leg.paw != null:
		leg.paw.global_position = pts[pts.size() - 1]




func _wag(leg: Leg, pts: Array[Vector3], xf: Transform3D) -> Array[Vector3]:
	var n: = pts.size() - 1
	if leg.wag.size() != n:
		leg.wag.resize(n)
		leg.wag_v.resize(n)
		leg.wag.fill(0.0)
		leg.wag_v.fill(0.0)
	var amp: = TAIL_SWAY_IDLE + TAIL_SWAY * pace
	var wave: = TAU * phase + _time * 1.4
	var up: = xf.basis.y.normalized()
	var side: = xf.basis.x.normalized()
	var out: Array[Vector3] = [pts[0]]
	for i in n:
		var k: = float(i + 1) / n
		leg.wag[i] -= _heading_delta * lerpf(TAIL_HOLD.x, TAIL_HOLD.y, k)

		var target: = amp * k * sin(wave - k * 1.8) - sway.y * (1.0 + 1.5 * k)
		var stiff: = TAIL_STIFF * (1.0 - 0.6 * k)
		leg.wag_v[i] += ((target - leg.wag[i]) * stiff - leg.wag_v[i] * TAIL_DAMP) * _dt
		leg.wag[i] = clampf(leg.wag[i] + leg.wag_v[i] * _dt, - TAIL_MAX, TAIL_MAX)
		var seg: = (pts[i + 1] - pts[i]).rotated(up, leg.wag[i])
		seg = seg.rotated(side, TAIL_BOUNCE * pace * k * sin(2.0 * TAU * phase - k * 1.5))
		out.append(out[i] + seg)
	return out




func _on_torso(q: Vector3) -> Vector3:
	if _skin_space != null:
		return _skin_space.global_transform * (q / maxf(_norm, 1e-05))
	return _body.global_transform * (q + Vector3(0.0, lift + current_bob, 0.0))




func bob() -> float:
	if belly_drags:
		return 0.0
	return - absf(sin(phase * TAU)) * BOB * pace - THUMP * _thump * pace



func hip_world(leg: Leg) -> Vector3:
	return _on_torso(leg.hip)



func _rest(leg: Leg, ground_y: float) -> Vector3:
	var p: = _body.global_transform * (leg.toe0 + Vector3(0.0, lift, 0.0))
	p.y = _ground_y(p, ground_y)
	return p


func _ground_y(p: Vector3, fallback: float) -> float:
	return float(ground.call(Vector2(p.x, p.z))) if ground.is_valid() else fallback




func _pose(leg: Leg, hip: Vector3) -> void :
	var basis: = _body.global_transform.basis
	var scale: = basis.get_scale().x
	var ankle: = leg.foot - basis * leg.foot_vec
	var pole: = (basis * leg.pole).normalized()
	var knee: = knee_position(hip, ankle, leg.thigh_len * scale, leg.shin_len * scale, pole)


	if leg.tube != null:
		_tube_through(leg, [hip, knee, ankle, leg.foot], scale)
		return
	var thigh_dir: = (knee - hip).normalized()
	var shin_dir: = (ankle - knee).normalized()
	var thigh_flat: = LimbMesh.facing(basis.z.normalized(), basis.y.normalized(), thigh_dir)
	var shin_flat: = LimbMesh.transport(thigh_flat, thigh_dir, shin_dir)
	_segment(leg.thigh, hip, knee, thigh_flat)
	_segment(leg.shin, knee, ankle, shin_flat)
	_segment(leg.sole, ankle, leg.foot, LimbMesh.transport(shin_flat, shin_dir, (leg.foot - ankle).normalized()))
	if leg.paw != null:
		leg.paw.global_position = leg.foot





func _tube_through(leg: Leg, pts: Array, scale: float) -> void :
	var inv: = _skin_space.global_transform.affine_inverse()
	var local_scale: = maxf(_skin_space.global_transform.basis.get_scale().x, 1e-05)
	var t: = leg.thick * scale / local_scale
	var fin: = leg.def.style == LegPartDef.Style.FIN
	var points: = PackedVector3Array()
	var radii: = PackedFloat32Array()
	var flats: = PackedVector2Array()
	if leg.skirt.is_empty():
		var into: = (_body.global_transform.basis * leg.hip_normal).normalized()
		points.append(inv * ((pts[0] as Vector3) - into * leg.thick.x * scale * 1.3))
		points.append(inv * (pts[0] as Vector3))
		radii.append_array([t.x * 1.7, t.x * 1.3])
		flats.append(Vector2.ONE)
	else:
		points.append(leg.skirt.center)
		radii.append(leg.skirt.radius)
	for i in range(1, pts.size()):
		points.append(inv * (pts[i] as Vector3))
	radii.append_array([(t.x + t.y) * 0.5 * 0.95, t.y * 0.8, t.z * 0.75])
	if fin:
		flats.append_array(PackedVector2Array(FIN_FLATS))
	else:
		flats.clear()

	if not leg.built_through.is_empty():
		if tube_every > 1 and (_frame + leg.tube_turn) % tube_every != 0:
			return
		var moved: = leg.built_through.size() != points.size()
		for i in points.size():
			if moved:
				break
			moved = points[i].distance_squared_to(leg.built_through[i]) > TUBE_STILL * TUBE_STILL
		if not moved:
			return
	leg.built_through = points
	var out: = (leg.skirt.axis as Vector3) if not leg.skirt.is_empty() else points[1] - points[0]
	var thin: = LimbMesh.facing(Vector3.BACK, Vector3.UP, out)
	LimbMesh.tube(points, radii, leg.slot, TUBE_SIDES, TUBE_RINGS, leg.tube.mesh as ArrayMesh, leg.skirt, flats, thin)




static func knee_position(hip: Vector3, foot: Vector3, a: float, b: float, pole: Vector3) -> Vector3:
	var to: = foot - hip
	var d: = clampf(to.length(), absf(a - b) + 0.0001, a + b - 0.0001)
	var dir: = to.normalized() if to.length_squared() > 0.0 else Vector3.DOWN
	var x: = (a * a - b * b + d * d) / (2.0 * d)
	var y: = sqrt(maxf(a * a - x * x, 0.0))
	var side: = pole - dir * pole.dot(dir)
	if side.length_squared() < 0.0001:
		side = dir.cross(Vector3.RIGHT)
	return hip + dir * x + side.normalized() * y




func _segment(node: MeshInstance3D, from: Vector3, to: Vector3, thin: Vector3) -> void :
	if node == null:
		return
	if (to - from).length_squared() < 1e-06:
		return
	node.global_transform = Transform3D(LimbMesh.segment_basis(from, to, thin) * Basis.from_scale(node.get_meta(&"scale", Vector3.ONE)), 
		(from + to) * 0.5)


func _rebuild_visuals(scale: float) -> void :
	_built_scale = scale
	for leg in legs:
		for n in leg.nodes():
			if n != null:
				n.queue_free()
		leg.tube = null
		leg.built_through = PackedVector3Array()
		leg.segs.clear()
		leg.planted = false
		leg.stepping = false
		_build_visual(leg, scale)


func _build_visual(leg: Leg, scale: float) -> void :
	if leg.smooth:
		leg.thigh = null
		leg.shin = null
		leg.sole = null
		leg.paw = null
		leg.tube = MeshInstance3D.new()
		leg.tube.mesh = ArrayMesh.new()
		leg.tube.material_override = _material

		leg.tube.extra_cull_margin = 16384.0
		_skin_space.add_child(leg.tube)
		return
	if leg.free:

		for i in leg.points0.size() - 1:
			var radius: = float(leg.thick[mini(i, 2)]) * scale
			leg.segs.append(_capsule(radius, leg.points0[i].distance_to(leg.points0[i + 1]) * scale + radius, leg.slot))
		if leg.def.style == LegPartDef.Style.ARM:
			leg.paw = _ball(leg.thick.z * scale * 1.3, leg.slot)
		return
	var t: = leg.thick * scale
	leg.thigh = _capsule(t.x, leg.thigh_len * scale + t.x, leg.slot)
	leg.shin = _capsule(t.y, leg.shin_len * scale + t.y, leg.slot)
	leg.sole = _capsule(t.z, leg.foot_vec.length() * scale + t.z, leg.slot)
	if not LegChain.is_walking(leg.def):

		leg.shin.set_meta(&"scale", FIN_SHIN)
		leg.sole.set_meta(&"scale", FIN_FOOT)
	leg.paw = _ball(t.z * 1.15, leg.slot)
	leg.paw.scale = Vector3(1.0, 0.6, 1.0)


func _capsule(radius: float, height: float, slot: int) -> MeshInstance3D:
	var node: = MeshInstance3D.new()
	node.mesh = LimbMesh.capsule(radius, height, slot)
	node.material_override = _material
	add_child(node)
	return node


func _ball(radius: float, slot: int) -> MeshInstance3D:
	var node: = MeshInstance3D.new()
	node.mesh = LimbMesh.ball(radius, slot)
	node.material_override = _material
	add_child(node)
	return node
