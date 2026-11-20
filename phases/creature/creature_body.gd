class_name CreatureBody
extends Node3D





const SKIN: = preload("res://phases/creature/shaders/skin.gdshader")

const RESOLUTION: = 40
const DRAFT_RESOLUTION: = 22

const PART_SIZE_MIN: = 0.4
const PART_SIZE_MAX: = 2.5


const BITE_WINDUP: = 0.07
const BITE_STRIKE: = 0.08
const BITE_HOLD: = 0.06
const BITE_RECOVER: = 0.2
const BITE_MAX: = 1.3

const BITE_TURN: = 0.6

const GROUND_SPAN: = 0.9
const GROUND_LEAN: = 0.7

var prim: PrimBody

var shape: BodyShape

var norm: = 1.0

var belly: = 0.5
var rig: LegRig
var skin: ShaderMaterial


var ground: Callable:
	set(value):
		ground = value
		rig.ground = value
var _torso: MeshInstance3D
var _parts_root: Node3D
var _pulse_tween: Tween
var _perform_tween: Tween
var _bite_tween: Tween
var _bend: = 0.0

var primary: = false
const OTHERS_TUBE_EVERY: = 3

var _turn: = 0.0
var _bite_landed: = true

var mouth_local: = Vector3(0.0, 0.0, 1.0)
var _flash: = 0.0

var hop: = 0.0


static var _shared: = {}


func _init() -> void :
	skin = ShaderMaterial.new()
	skin.shader = SKIN
	apply_materials(skin)
	_torso = MeshInstance3D.new()
	_torso.name = "Torso"
	_torso.material_override = skin
	add_child(_torso)
	_parts_root = Node3D.new()
	_parts_root.name = "Parts"
	_torso.add_child(_parts_root)
	rig = LegRig.new()
	rig.name = "Legs"
	add_child(rig)





func set_design(design: PrimBody, legs: Array = [], draft: = false, ground: float = NAN, shared_key: = "") -> void :
	prim = design
	var cached: Dictionary = _shared.get(shared_key, {}) if shared_key != "" else {}
	var built: PrimMesher.Result = cached.get("built")
	if built == null:
		built = PrimMesher.build(design, DRAFT_RESOLUTION if draft else RESOLUTION, material_slots())
		if shared_key != "":
			_shared[shared_key] = {"built": built}
	norm = pow(4.0 / 3.0 * PI / maxf(built.volume, 0.0001), 1.0 / 3.0)
	_torso.mesh = built.mesh
	_torso.scale = Vector3.ONE * norm
	shape = BodyShape.new()
	for c in built.shape.circles:
		shape.circles.append(c * norm)
	shape.bound = built.shape.bound * norm
	belly = maxf( - built.bounds.position.y * norm, 0.05) if built.mesh != null else 0.5
	set_legs(legs, ground, shared_key)



func bottom() -> float:
	return - belly / maxf(norm, 1e-05)




func set_legs(legs: Array, ground: float = NAN, shared_key: = "") -> void :
	var walking: = false
	for l: Dictionary in legs:
		walking = walking or LegChain.is_walking(l.get("def") as LegPartDef)
	var g: = ground
	if is_nan(g):
		g = LegChain.default_ground(legs, norm, bottom())
	g = minf(g, bottom()) if walking else bottom()
	var cached: Dictionary = _shared.get(shared_key, {}) if shared_key != "" else {}
	if cached.has("placed"):
		rig.setup(self, cached.placed, - g * norm, skin, _torso)
		_torso.position.y = rig.lift
		return
	var placed: Array = []
	for l: Dictionary in legs:
		var def: = l.get("def") as LegPartDef
		if def == null:
			continue
		var leg: = l.duplicate()
		LegChain.complete(leg, def, prim, g, norm)
		placed.append(_hang(def, leg, g))
		var p: Vector3 = leg.get("p", Vector3.ZERO)
		if (leg.get("mirror", true) == true) and absf(p.x) > 0.02:
			placed.append(_hang(def, LegChain.mirrored(leg), g))
	if not cached.is_empty():
		cached["placed"] = placed
	rig.setup(self, placed, - g * norm, skin, _torso)
	_torso.position.y = rig.lift




func _hang(def: LegPartDef, leg: Dictionary, ground: float) -> Dictionary:
	if LegChain.is_free(def):
		return _hang_free(def, leg)
	var pose: = LegChain.pose(leg, ground)
	var t: Vector3 = leg.get("thick", Vector3.ONE)
	var thick: = Vector3(clampf(t.x, LegChain.THICK_MIN, LegChain.THICK_MAX), clampf(t.y, LegChain.THICK_MIN, LegChain.THICK_MAX), 
		clampf(t.z, LegChain.THICK_MIN, LegChain.THICK_MAX)) * def.thickness
	var hip: Vector3 = pose.hip
	var normal: = prim.normal(hip) if prim != null else Vector3.RIGHT
	var slot: = _slot_at(hip)
	var skirt: = _skirt(leg, hip, thick)
	if prim != null:

		hip -= normal * thick.x / norm * 0.6
	return {"def": def, "hip": hip * norm, "knee": (pose.knee as Vector3) * norm, "ankle": (pose.ankle as Vector3) * norm, 
		"toe": (pose.toe as Vector3) * norm, "thick": thick, "smooth": LegChain.is_smooth(leg), "slot": slot, 
		"hip_normal": normal, "skirt": skirt}


func _hang_free(def: LegPartDef, leg: Dictionary) -> Dictionary:
	var t: Vector3 = leg.get("thick", Vector3.ONE)
	var thick: = Vector3(clampf(t.x, LegChain.THICK_MIN, LegChain.THICK_MAX), clampf(t.y, LegChain.THICK_MIN, LegChain.THICK_MAX), 
		clampf(t.z, LegChain.THICK_MIN, LegChain.THICK_MAX)) * def.thickness
	var points: = LegChain.free_points(leg)
	var normal: = prim.normal(points[0]) if prim != null else Vector3.BACK
	var slot: = _slot_at(points[0])
	var skirt: = _skirt(leg, points[0], thick)
	if prim != null:
		points[0] -= normal * thick.x / norm * 0.6
	var scaled: Array[Vector3] = []
	for q in points:
		scaled.append(q * norm)
	return {"def": def, "points": scaled, "thick": thick, "smooth": LegChain.is_smooth(leg), "slot": slot, 
		"hip_normal": normal, "skirt": skirt}



func _slot_at(p: Vector3) -> int:
	if prim == null:
		return 0
	var where: = prim.pin(p)
	if where.is_empty():
		return 0
	return int(material_slots().get(prim.shapes[int(where.index)].material, 0))




func _skirt(leg: Dictionary, base: Vector3, thick: Vector3) -> Dictionary:
	if prim == null or not LegChain.is_smooth(leg):
		return {}
	return LimbMesh.skirt(prim, base, thick.x / norm * LimbMesh.COLLAR, LegRig.TUBE_SIDES)






func set_parts(placed: Array) -> void :
	for child in _parts_root.get_children():
		_parts_root.remove_child(child)
		child.queue_free()
	_part_rest.clear()
	mouth_local = _front_point()
	var found_mouth: = false
	for entry: Dictionary in placed:
		var def: = entry.get("def") as PartDef
		if def == null or def.is_internal():
			continue
		var p: Vector3 = entry.get("p", Vector3.ZERO)
		if def.diet_tag != &"" and not found_mouth:
			mouth_local = p
			found_mouth = true
		var n: Vector3 = entry.get("n", Vector3.UP)
		var level: = int(entry.get("level", 1))
		var size: = clampf(float(entry.get("size", 1.0)), PART_SIZE_MIN, PART_SIZE_MAX)
		var spin: = float(entry.get("spin", 0.0))
		var index: = int(entry.get("index", -1))
		_add_part(def, p, n, level, size, spin, index, false)
		if (entry.get("mirror", false) == true) and absf(p.x) > 0.02:
			_add_part(def, Vector3( - p.x, p.y, p.z), Vector3( - n.x, n.y, n.z), level, size, - spin, index, true)


func _add_part(def: PartDef, p: Vector3, n: Vector3, level: int, size: float, spin: float, index: int, twin: bool) -> void :
	var visual: = LandPartVisuals.build(def, level)


	var basis: = LandPartVisuals.basis_for(n) * Basis(Vector3.BACK, spin) * Basis.from_scale(visual.scale * size)
	visual.transform = Transform3D(basis, p - n.normalized() * 0.03 * size)
	visual.set_meta(&"index", index)
	visual.set_meta(&"twin", twin)
	_parts_root.add_child(visual)




func _lean_with_ground(organism: Organism, delta: float) -> void :
	var p: = organism.plane_position()
	var yaw: = rotation.y
	var fwd: = Vector2(sin(yaw), cos(yaw)) * organism.radius * GROUND_SPAN
	var side: = Vector2(cos(yaw), - sin(yaw)) * organism.radius * GROUND_SPAN
	var span: = 2.0 * organism.radius * GROUND_SPAN
	var front: = float(ground.call(p + fwd))
	var back: = float(ground.call(p - fwd))
	var right: = float(ground.call(p + side))
	var left: = float(ground.call(p - side))
	var pitch: = - atan2(front - back, span) * GROUND_LEAN
	var roll: = atan2(right - left, span) * GROUND_LEAN
	var k: = clampf(delta * 8.0, 0.0, 1.0)
	rotation.x = lerpf(rotation.x, pitch, k)
	rotation.z = lerpf(rotation.z, roll, k)



func _front_point() -> Vector3:
	if prim == null:
		return Vector3(0.0, 0.0, 1.0)
	var hit: Variant = prim.raycast(Vector3(0.0, 0.0, 40.0), Vector3.FORWARD)
	return hit if hit != null else Vector3(0.0, 0.0, 1.0)










func bite_at(target: Vector3, impact: Callable = Callable(), speed: = 1.0) -> float:
	if _bite_tween != null:
		_bite_tween.kill()
	_setup_bend()
	var local: = _torso.global_transform.affine_inverse() * target
	var aim: = _bend_for(local)
	var turn: = _turn_for(local)
	var from_turn: = _turn
	var t: = create_tween()
	_bite_tween = t
	_bite_landed = false
	var s: = 1.0 / maxf(speed, 0.1)
	t.tween_method(_set_bend, _bend, -0.18, BITE_WINDUP * s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_method( func(x: float) -> void : _turn = x, from_turn, turn, BITE_WINDUP * s)
	t.tween_method(_set_bend, -0.18, aim, BITE_STRIKE * s).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback( func() -> void :
		_bite_landed = true
		_flash = maxf(_flash, 0.18)
		_torso.scale = Vector3(1.04, 0.94, 1.04) * norm
		if impact.is_valid():
			impact.call())
	t.tween_interval(BITE_HOLD * s)
	t.tween_property(_torso, "scale", Vector3.ONE * norm, BITE_RECOVER * 0.6 * s).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_method(_set_bend, aim, 0.0, BITE_RECOVER * s).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_method( func(x: float) -> void : _turn = x, turn, 0.0, BITE_RECOVER * s).set_trans(Tween.TRANS_SINE)
	return (BITE_WINDUP + BITE_STRIKE) * s



func bite_pending() -> bool:
	return not _bite_landed and is_biting()



func mouth_world() -> Vector3:
	return _torso.global_transform * mouth_local



func is_biting() -> bool:
	return _bite_tween != null and _bite_tween.is_running()




func _setup_bend() -> void :
	var m: = mouth_local
	var pivot: = Vector3(0.0, m.y * 0.45, m.z * 0.4)
	skin.set_shader_parameter(&"bend_pivot", pivot)
	skin.set_shader_parameter(&"bend_span", Vector2(pivot.z - 0.1, pivot.z + maxf((m.z - pivot.z) * 0.55, 0.15)))
	skin.set_shader_parameter(&"bend_floor", minf(pivot.y, m.y) - 0.35)
	if not _part_rest.is_empty():
		return
	for part in _parts_root.get_children():
		_part_rest[part] = (part as Node3D).transform


var _part_rest: = {}




func _bend_for(local: Vector3) -> float:
	var pivot: Vector3 = skin.get_shader_parameter(&"bend_pivot")
	var d: = mouth_local - pivot
	var r: = Vector2(d.y, d.z).length()
	if r < 0.0001:
		return 0.0
	var phi: = atan2(d.y, d.z)
	var a: = phi - asin(clampf((local.y - pivot.y) / r, -1.0, 1.0))
	return clampf(a, -0.3, BITE_MAX)



func _turn_for(local: Vector3) -> float:
	var pivot: Vector3 = skin.get_shader_parameter(&"bend_pivot")
	var ahead: = local.z - pivot.z
	if ahead < 0.001:
		return 0.0
	return clampf(atan2(local.x - pivot.x, ahead), - BITE_TURN, BITE_TURN)




func _set_bend(angle: float) -> void :
	_bend = angle
	skin.set_shader_parameter(&"bend_angle", angle)
	skin.set_shader_parameter(&"bend_turn", _turn)
	var pivot: Vector3 = skin.get_shader_parameter(&"bend_pivot")
	var span: Vector2 = skin.get_shader_parameter(&"bend_span")
	var floor_y: float = skin.get_shader_parameter(&"bend_floor")
	for part in _part_rest:
		if not is_instance_valid(part):
			continue
		var rest: Transform3D = _part_rest[part]
		var w: = smoothstep(span.x, span.y, rest.origin.z) * smoothstep(floor_y - 0.25, floor_y + 0.25, rest.origin.y)
		var bent: = Basis(Vector3.UP, _turn * w) * Basis(Vector3.RIGHT, angle * w)
		var turn: = Transform3D(bent, pivot) * Transform3D(Basis(), - pivot)
		(part as Node3D).transform = turn * rest



func part_at(from: Vector3, dir: Vector3) -> Dictionary:
	var best: = {}
	var nearest: = INF
	var d: = dir.normalized()
	for child in _parts_root.get_children():
		var visual: = child as Node3D
		if visual == null or int(visual.get_meta(&"index", -1)) < 0:
			continue
		var box: = _bounds_of(visual)
		if box.size == Vector3.ZERO:
			continue
		var to: = box.get_center() - from
		var along: = to.dot(d)
		if along <= 0.0:
			continue

		if (to - d * along).length() < box.size.length() * 0.35 and along < nearest:
			nearest = along
			best = {"index": int(visual.get_meta(&"index")), "twin": visual.get_meta(&"twin", false) == true}
	return best


static func _bounds_of(root: Node3D) -> AABB:
	var box: = AABB()
	var first: = true
	for node in [root] + root.find_children("*", "MeshInstance3D", true, false):
		var mi: = node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box




static func facing_tag(n: Vector3) -> StringName:
	var d: = n.normalized()
	if d.y > 0.7:
		return &"top"
	if d.y < -0.7:
		return &"bottom"
	var angle: = absf(rad_to_deg(atan2(d.x, d.z)))
	if angle <= 45.0:
		return &"front"
	if angle >= 135.0:
		return &"rear"
	return &"side"



static func material_slots() -> Dictionary:
	var out: = {}
	for m: SkinMaterialDef in ContentDB.get_all(&"SkinMaterialDef"):
		out[m.id] = m.slot
	return out



static func apply_materials(material: ShaderMaterial) -> void :
	var tints: Array[Vector4] = []
	var looks: Array[Vector4] = []
	var speculars: = PackedFloat32Array()
	for i in 8:
		tints.append(Vector4(1, 1, 1, 0))
		looks.append(Vector4(0, 5, 0.3, 0.6))
		speculars.append(0.35)
	for m: SkinMaterialDef in ContentDB.get_all(&"SkinMaterialDef"):
		var i: = clampi(m.slot, 0, 7)
		tints[i] = Vector4(m.tint.r, m.tint.g, m.tint.b, m.glow)
		looks[i] = Vector4(float(m.pattern), m.pattern_scale, m.pattern_strength, m.roughness)
		speculars[i] = m.specular
	material.set_shader_parameter(&"mat_tint", tints)
	material.set_shader_parameter(&"mat_look", looks)
	material.set_shader_parameter(&"mat_specular", speculars)




func torso() -> Node3D:
	return _torso


func set_radius(r: float) -> void :
	scale = Vector3.ONE * r



static func hued(colors: Array, shift: float) -> Array:
	var out: Array = []
	for c: Color in colors:
		out.append(Color.from_hsv(fposmod(c.h + shift, 1.0), c.s, c.v, c.a))
	return out


func set_colors(colors: Array) -> void :
	var base: Color = colors[0]
	var inner: Color = colors[1]
	var rim: Color = colors[2]
	skin.set_shader_parameter(&"back_color", base.lerp(inner, 0.3))
	skin.set_shader_parameter(&"belly_color", inner.lerp(Color(1.0, 0.97, 0.88), 0.55))
	skin.set_shader_parameter(&"rim_color", rim)



func hit_flash() -> void :
	_flash = maxf(_flash, 0.6)



func set_elite(on: bool) -> void :
	skin.set_shader_parameter(&"rim_strength", 1.2 if on else 0.3)



func pulse() -> void :
	if _pulse_tween != null:
		_pulse_tween.kill()
	_torso.scale = Vector3.ONE * norm * 1.05
	_flash = 0.35
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(_torso, "scale", Vector3.ONE * norm, 0.25).set_trans(Tween.TRANS_SINE)




func perform(kind: StringName, seconds: float = 1.6) -> void :
	if _perform_tween != null:
		_perform_tween.kill()
	_torso.rotation = Vector3.ZERO
	_torso.scale = Vector3.ONE * norm
	hop = 0.0
	rig.hold_torso = true
	var t: = create_tween()
	_perform_tween = t
	var beat: = seconds / 3.0
	match kind:
		&"sing":
			for i in 3:
				t.tween_property(_torso, "scale", Vector3(1.04, 1.14, 1.1) * norm, beat * 0.35).set_trans(Tween.TRANS_SINE)
				t.tween_property(_torso, "scale", Vector3.ONE * norm, beat * 0.65).set_trans(Tween.TRANS_SINE)
		&"dance":
			for i in 3:
				var side: = 0.4 if i % 2 == 0 else -0.4
				t.tween_property(self, "hop", scale.x * 0.35, beat * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				t.parallel().tween_property(_torso, "rotation:y", side, beat * 0.45)
				t.tween_property(self, "hop", 0.0, beat * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		&"charm":
			var rim: float = skin.get_shader_parameter(&"rim_strength") if skin.get_shader_parameter(&"rim_strength") != null else 0.3
			for i in 3:
				t.tween_callback( func() -> void : _flash = 0.5)
				t.tween_method( func(v: float) -> void : skin.set_shader_parameter(&"rim_strength", v), rim, 1.6, beat * 0.4)
				t.tween_method( func(v: float) -> void : skin.set_shader_parameter(&"rim_strength", v), 1.6, rim, beat * 0.6)
		&"pose":
			t.tween_property(_torso, "rotation:x", -0.42, beat * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			t.parallel().tween_property(_torso, "scale", Vector3(1.08, 1.08, 1.0) * norm, beat * 0.6)
			t.tween_interval(beat * 1.6)
			t.tween_property(_torso, "rotation:x", 0.0, beat * 0.8).set_trans(Tween.TRANS_SINE)
			t.parallel().tween_property(_torso, "scale", Vector3.ONE * norm, beat * 0.8)
	t.tween_callback( func() -> void :
		_torso.rotation = Vector3.ZERO
		rig.hold_torso = false
		hop = 0.0)


func _process(delta: float) -> void :
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 2.0, 0.0)
		skin.set_shader_parameter(&"flash", _flash)
	var organism: = get_parent() as Organism
	var velocity: = Vector3.ZERO
	if organism != null:
		velocity = Vector3(organism.velocity.x, 0.0, organism.velocity.y)
		if ground.is_valid():
			position.y = float(ground.call(organism.plane_position())) + hop
			_lean_with_ground(organism, delta)



		rig.tube_every = 1 if primary else OTHERS_TUBE_EVERY
		if not primary:
			var camera: = get_viewport().get_camera_3d()
			if camera != null and not camera.is_position_in_frustum(global_position)\
			and not camera.is_position_in_frustum(global_position + Vector3.UP * organism.radius * 2.0):
				return
	rig.update(delta, velocity, global_position.y if organism != null else 0.0)
	_torso.position.y = rig.lift + rig.current_bob
	skin.set_shader_parameter(&"to_body", _torso.global_transform.affine_inverse())
	skin.set_shader_parameter(&"from_body", _torso.global_transform)
