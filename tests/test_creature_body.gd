@tool
extends McpTestSuite




func suite_name() -> String:
	return "creature_body"


func _near(actual: float, expected: float, tolerance: float, msg: String) -> void :
	assert_true(absf(actual - expected) <= tolerance, "%s (got %.4f, wanted %.4f)" % [msg, actual, expected])


func _one(kind: int, size: Vector3, center: = Vector3.ZERO, rotation: = Vector3.ZERO, mirror: = false) -> PrimBody:
	var b: = PrimBody.new()
	b.blend = 0.0
	b.add(kind, center, size, rotation, mirror)
	return b


func test_primitive_distances() -> void :
	var sphere: = _one(PrimBody.Kind.ELLIPSOID, Vector3.ONE)
	_near(sphere.sdf(Vector3(0, 0, 2)), 1.0, 0.001, "a ball: 1 outside its surface")
	assert_true(sphere.sdf(Vector3.ZERO) < 0.0, "negative inside")
	var box: = _one(PrimBody.Kind.BOX, Vector3.ONE)
	_near(box.sdf(Vector3(2, 0, 0)), 1.0, 0.001, "a box: exact off a face (only the edges are rounded)")
	var capsule: = _one(PrimBody.Kind.CAPSULE, Vector3(0.3, 1.0, 0.3))
	_near(capsule.sdf(Vector3(0, 1.5, 0)), 0.5, 0.001, "a capsule reaches its half-height along its own y")
	_near(capsule.sdf(Vector3(0.8, 0, 0)), 0.5, 0.001, "and its radius across")
	var cylinder: = _one(PrimBody.Kind.CYLINDER, Vector3(0.5, 0.5, 0.5))
	_near(cylinder.sdf(Vector3(0, 1.0, 0)), 0.5, 0.001, "a cylinder off its flat end")
	var stretched: = _one(PrimBody.Kind.ELLIPSOID, Vector3(2.0, 0.5, 1.0))
	assert_true(stretched.sdf(Vector3(1.9, 0, 0)) < 0.0 and stretched.sdf(Vector3(0, 0.6, 0)) > 0.0, "sized on its own x, y and z")
	var turned: = _one(PrimBody.Kind.CAPSULE, Vector3(0.2, 1.0, 0.2), Vector3.ZERO, Vector3(0, 0, PI / 2.0))
	assert_true(turned.sdf(Vector3(0.9, 0, 0)) < 0.0 and turned.sdf(Vector3(0, 0.9, 0)) > 0.0, "turned on its side")


func test_mirrored_twins_and_seamless_joins() -> void :
	var body: = _one(PrimBody.Kind.CAPSULE, Vector3(0.15, 0.5, 0.15), Vector3(0.6, 0.1, 0.2), Vector3(0.3, 0.4, 0.8), true)
	assert_true(body.sdf(Vector3(-0.6, 0.1, 0.2)) < 0.0, "a shape off the center line has a twin")
	for p in [Vector3(0.7, 0.3, 0.1), Vector3(0.5, -0.2, 0.4), Vector3(0.9, 0.0, 0.0)]:
		_near(body.sdf(p), body.sdf(Vector3( - p.x, p.y, p.z)), 0.0001, "the twin is a true mirror image, turn and all")
	body.shapes[0].mirror = false
	assert_true(body.sdf(Vector3(-0.6, 0.1, 0.2)) > 0.0, "Mirror off: no twin")
	var two: = PrimBody.new()
	two.blend = 0.0
	two.add(PrimBody.Kind.ELLIPSOID, Vector3(-0.5, 0, 0), Vector3.ONE * 0.6, Vector3.ZERO, false)
	two.add(PrimBody.Kind.ELLIPSOID, Vector3(0.5, 0, 0), Vector3.ONE * 0.6, Vector3.ZERO, false)
	var hard: = two.sdf(Vector3(0, 0.55, 0))
	two.blend = 0.3
	assert_true(two.sdf(Vector3(0, 0.55, 0)) < hard, "blending fills the seam where shapes meet")
	assert_eq(two.nearest(Vector3(0.6, 0, 0)), 1, "picking finds the shape under a point")


func test_round_trips_through_a_save() -> void :
	var body: = PrimBody.default_creature()
	body.add(PrimBody.Kind.BOX, Vector3(0.3, 0.2, -0.4), Vector3(0.2, 0.4, 0.3), Vector3(0.1, 0.2, 0.3), true)
	body.blend = 0.33
	var back: = PrimBody.from_dict(SaveCodec.decode(SaveCodec.encode({"b": body.to_dict()})).b)
	assert_eq(back.shapes.size(), body.shapes.size())
	assert_true(is_equal_approx(back.blend, 0.33))
	for p in [Vector3(0.2, 0.1, 0.0), Vector3(-0.4, 0.3, -0.5), Vector3(0, 0.6, 0.9)]:
		_near(back.sdf(p), body.sdf(p), 0.0001, "the same body after a save")
	assert_eq(PrimBody.from_dict({}).shapes.size(), 0, "nothing saved, nothing built")


func test_the_cells_shape_carries_over() -> void :
	var circles: = PackedVector3Array([Vector3(0, 0, 1.0), Vector3(0.8, 0.5, 0.4), Vector3(-0.8, 0.5, 0.4), Vector3(0, -1.2, 0.3)])
	var body: = PrimBody.from_circles(circles)
	assert_eq(body.shapes.size(), 3, "a mirrored pair of circles becomes one mirrored shape")
	var arm: = body.shapes[1]
	assert_true(arm.mirror and is_equal_approx(arm.center.x, 0.8) and is_equal_approx(arm.center.z, 0.5), "the arm, mirrored")
	assert_false(body.shapes[2].mirror, "a circle on the center line stays single")
	assert_true(body.sdf(Vector3(-0.8, 0.0, 0.5)) < 0.0, "both arms are there")
	var real: = BodyVariant.for_plan(BodyPlan.default_player()).shape
	assert_true(PrimBody.from_circles(real.circles).shapes.size() >= 1, "the starting cell converts")


func test_mesh_is_accurate_and_measured() -> void :
	var sphere: = _one(PrimBody.Kind.ELLIPSOID, Vector3.ONE)
	var built: = PrimMesher.build(sphere, 32)
	_near(built.volume, 4.0 / 3.0 * PI, 0.15, "volume of a unit ball")
	var arrays: = built.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var worst: = 0.0
	for v in verts:
		worst = maxf(worst, absf(v.length() - 1.0))
	assert_true(worst < built.cell * 0.5, "the skin lies on the surface (%.4f)" % worst)
	var front: = 0
	for i in range(0, idx.size(), 3):
		var face: = (verts[idx[i + 1]] - verts[idx[i]]).cross(verts[idx[i + 2]] - verts[idx[i]])
		if face.dot(normals[idx[i]]) < 0.0:
			front += 1
	assert_eq(front, idx.size() / 3, "every triangle faces out (Godot's front faces are clockwise)")
	_near(built.shape.bound, 1.0, 0.1, "the footprint reaches the ball's edge")
	var empty: = PrimMesher.build(PrimBody.new())
	assert_true(empty.mesh == null, "no shapes, no mesh")




func test_legs_and_parts_ride_with_their_shape() -> void :
	var body: = PrimBody.new()
	var torso: = body.add(PrimBody.Kind.ELLIPSOID, Vector3.ZERO, Vector3(0.8, 0.6, 1.0), Vector3.ZERO, false)
	body.add(PrimBody.Kind.ELLIPSOID, Vector3(0.0, 0.2, 1.1), Vector3(0.4, 0.4, 0.4), Vector3.ZERO, false)
	var side: Vector3 = body.raycast(Vector3(3.0, -0.2, 0.0), Vector3.LEFT)
	var where: = body.pin(side)
	assert_eq(int(where.index), 0, "pinned to the torso it sits on")
	torso.center += Vector3(0.0, 0.5, 0.0)
	var moved: = body.unpin(where, side)
	_near(moved.y - side.y, 0.5, 0.03, "up with the torso")
	_near(body.sdf(moved), 0.0, 0.002, "on the skin")
	torso.size.x = 1.2
	var wider: = body.unpin(where, side)
	assert_true(wider.x > moved.x + 0.2, "out with it when it widens (%.2f → %.2f)" % [moved.x, wider.x])
	_near(body.sdf(wider), 0.0, 0.002, "still on the skin")
	torso.rotation.y = deg_to_rad(90.0)
	var turned: = body.unpin(where, side)
	assert_true(absf(turned.z) > absf(turned.x), "round with it when it turns")
	torso.rotation = Vector3.ZERO

	var fin: = body.add(PrimBody.Kind.ELLIPSOID, Vector3(0.75, -0.35, 0.3), Vector3(0.3, 0.12, 0.22), Vector3.ZERO, true)
	var left: Vector3 = body.raycast(Vector3(-3.0, -0.35, 0.3), Vector3.RIGHT)
	var on_twin: = body.pin(left)
	assert_true(int(on_twin.index) == 2 and bool(on_twin.twin), "pinned to the mirrored twin")
	fin.center.z += 0.4
	_near(body.unpin(on_twin, left).z - left.z, 0.4, 0.05, "the twin's side moves with it")

	var head_point: Vector3 = body.raycast(Vector3(0.0, 2.0, 1.1), Vector3.DOWN)
	body.shapes.remove_at(1)
	var leg_at: = body.snap(moved + Vector3(0.4, 0.0, 0.0))
	var layout: = {"legs": [{"part": &"sprawling_legs", "p": leg_at, "mirror": true}], 
		"parts": [{"part": &"eyes", "p": head_point, "n": Vector3.UP, "mirror": false}]}
	assert_eq(CreaturePhase.settle_layout(body, layout), 1, "only the part off the skin moves")
	_near(body.sdf(layout.parts[0].p), 0.0, 0.002, "it lands on the skin")
	assert_true((layout.parts[0].n as Vector3).dot(body.normal(layout.parts[0].p)) > 0.99, "facing out from it")





func test_legs_are_shaped_by_their_joints() -> void :
	var def: LegPartDef = load("res://content/creature/parts/sprawling_legs.tres")
	var hip: = Vector3(0.6, -0.1, 0.3)
	var toe: = Vector3(1.3, -1.2, 0.5)
	var knee_at: = Vector3(0.4, 0.3, 0.1)
	var knee: = LegChain.joint(hip, toe, knee_at)
	assert_true(LegChain.place_of(hip, toe, knee).is_equal_approx(knee_at), "a joint's place along the leg round-trips")
	assert_true(knee.x > hip.lerp(toe, 0.4).x, "outward is away from the center line")
	var leg: = {"p": hip, "toe": toe, "knee": knee_at, "ankle": Vector3(0.85, 0.0, -0.1), "mirror": true}
	var pose: = LegChain.pose(leg, -1.2)
	var twin: = LegChain.pose(LegChain.mirrored(leg), -1.2)
	for joint in ["hip", "knee", "ankle", "toe"]:
		var a: Vector3 = pose[joint]
		var b: Vector3 = twin[joint]
		assert_true(b.is_equal_approx(Vector3( - a.x, a.y, a.z)), "the other side of the pair mirrors its %s" % joint)

	var taller: = LegChain.pose(leg, -2.0)
	_near((taller.toe as Vector3).x, toe.x, 0.0001, "the toe stays put")
	_near((taller.toe as Vector3).y, -2.0, 0.0001, "on the ground")
	assert_true(LegChain.place_of(hip, taller.toe, taller.knee).is_equal_approx(knee_at), "the knee keeps its place along the leg")
	assert_true((taller.knee as Vector3).distance_to(hip) > (pose.knee as Vector3).distance_to(hip), "so the leg stretches")

	var body: = PrimBody.default_creature()
	var fresh: = {"p": Vector3(0.6, -0.2, 0.3), "mirror": true}
	assert_true(LegChain.complete(fresh, def, body, -1.5, 1.0), "filled in")
	_near((fresh.toe as Vector3).y, -1.5, 0.0001, "its toe on the ground")
	assert_true((fresh.toe as Vector3).x > 0.6, "out to the side")
	assert_false(LegChain.complete(fresh, def, body, -1.5, 1.0), "and left alone after")
	var ground: = LegChain.default_ground([{"def": def, "p": fresh.p}], 1.0, -0.4)
	assert_true(ground < -0.4, "walking legs hold the body above the ground (%.2f)" % ground)
	var fins: LegPartDef = load("res://content/creature/parts/lobe_fins.tres")
	_near(LegChain.default_ground([{"def": fins, "p": fresh.p}], 1.0, -0.4), -0.4, 0.0001, "fins leave it on its belly")

	var creature: = CreatureBody.new()
	var legs: = [{"def": def, "p": fresh.p, "mirror": true, "toe": fresh.toe, "knee": fresh.knee, "ankle": fresh.ankle, 
		"thick": Vector3(2.0, 0.5, 1.0)}]
	creature.set_design(body, legs, true, -1.5)
	var low: = creature.rig.lift
	_near(low, 1.5 * creature.norm, 0.0001, "the body stands where the layout says")
	assert_eq(creature.rig.legs.size(), 2, "a mirrored pair")
	for rig_leg: LegRig.Leg in creature.rig.legs:
		_near(rig_leg.toe0.y + creature.rig.lift, 0.0, 0.0001, "each toe on the ground")
		_near(rig_leg.thick.x, def.thickness * 2.0, 0.0001, "a thick thigh")
		_near(rig_leg.thick.y, def.thickness * 0.5, 0.0001, "a thin shin")
	var shin_before: = creature.rig.legs[0].shin_len
	creature.set_legs(legs, -2.5)
	assert_true(creature.rig.lift > low, "raised, it stands taller")
	assert_true(creature.rig.legs[0].shin_len > shin_before, "its legs stretched to reach")
	creature.set_legs(legs, 5.0)
	_near(creature.rig.lift, creature.belly, 0.0001, "never sunk into the ground")
	creature.free()

	var layout: = {"legs": [{"part": &"sprawling_legs", "p": fresh.p, "mirror": true, "toe": fresh.toe, "knee": knee_at, 
		"ankle": fresh.ankle, "thick": Vector3(2.0, 0.5, 1.0)}], "parts": [], "organs": [], "ground": -1.5}
	var back: = CreaturePhase.layout_from_save(SaveCodec.decode(SaveCodec.encode(CreaturePhase.layout_to_save(layout))))
	_near(float(back.ground), -1.5, 0.0001, "the stand height")
	var saved: Dictionary = back.legs[0]
	assert_true((saved.knee as Vector3).is_equal_approx(knee_at) and (saved.thick as Vector3).is_equal_approx(Vector3(2.0, 0.5, 1.0)), 
		"the joints and thickness")
	_near((saved.toe as Vector3).x, (fresh.toe as Vector3).x, 0.0001, "and where the toe stands")




func test_arms_and_tails_are_limbs_too() -> void :
	var tail: LegPartDef = load("res://content/creature/parts/tail.tres")
	var arms: LegPartDef = load("res://content/creature/parts/arms.tres")
	var legs_def: LegPartDef = load("res://content/creature/parts/sprawling_legs.tres")
	assert_eq(tail.style, LegPartDef.Style.TAIL, "the Tail is a tail limb")
	assert_eq(arms.style, LegPartDef.Style.ARM, "Arms are an arm limb")
	assert_true(arms.find_when != null, "found in skeletons")
	var body: = PrimBody.default_creature()
	var back: Vector3 = body.raycast(Vector3(0.0, 0.0, -3.0), Vector3.BACK)
	var t: = {"part": &"tail", "p": back, "mirror": false}
	LegChain.complete(t, tail, body, -1.0, 1.0)
	var tail_points: = LegChain.free_points(t)
	assert_eq(tail_points.size(), 4, "a base and three joints")
	assert_true(tail_points[3].z < tail_points[0].z - 0.5, "it trails behind")
	var side: Vector3 = body.raycast(Vector3(3.0, 0.1, 0.4), Vector3.LEFT)
	var a: = {"part": &"arms", "p": side, "mirror": true}
	LegChain.complete(a, arms, body, -1.0, 1.0)
	var arm_points: = LegChain.free_points(a)
	assert_true(arm_points[3].y < arm_points[0].y and arm_points[3].z > arm_points[0].z, "an arm hangs down, hand forward")
	var twin: = LegChain.free_points(LegChain.mirrored(a))
	assert_true(twin[2].is_equal_approx(Vector3( - arm_points[2].x, arm_points[2].y, arm_points[2].z)), "and its pair mirrors it")

	var creature: = CreatureBody.new()
	var walking: = [{"def": legs_def, "p": Vector3(0.6, -0.2, 0.3), "mirror": true}]
	creature.set_design(body, walking, true)
	var lift: = creature.rig.lift
	var tuning: CreaturePhaseDef = load("res://content/global/phases/creature.tres")
	var speed: = float(CreaturePhase.gait(walking, tuning).speed)
	var all: = walking + [{"def": tail, "p": back, "mirror": false}, {"def": arms, "p": side, "mirror": true}]
	creature.set_design(body, all, true)
	_near(creature.rig.lift, lift, 0.0001, "arms and tails don't hold the body up")
	_near(float(CreaturePhase.gait(all, tuning).speed), speed, 0.0001, "nor change its speed")
	var free: = creature.rig.legs.filter( func(l: LegRig.Leg) -> bool: return l.free)
	assert_eq(free.size(), 3, "a tail and a pair of arms hang from the rig")
	_near(creature.rig.stride_length(1.0), 2.0 * legs_def.stride * creature.rig.legs[0].reach(), 0.0001, "only the legs step")
	creature.free()

	t["style"] = LegChain.JOINTED
	var layout: = {"legs": [t, a], "parts": [], "organs": []}
	var saved: = CreaturePhase.layout_from_save(SaveCodec.decode(SaveCodec.encode(CreaturePhase.layout_to_save(layout))))
	assert_true((saved.legs[0].joints[2] as Vector3).is_equal_approx(t.joints[2]), "a tail's joints are saved")
	assert_false(LegChain.is_smooth(saved.legs[0]), "and that it's jointed")
	assert_true(LegChain.is_smooth(saved.legs[1]), "limbs are smooth unless made jointed")

	var old: = {"legs": [], "parts": [{"part": &"tail", "p": back, "n": Vector3.BACK, "mirror": false}, 
		{"part": &"horns", "p": side, "n": Vector3.RIGHT, "mirror": true}], "organs": []}
	assert_eq(CreaturePhase.limbs_out_of_parts(old), 1, "the Tail moves to the limbs")
	assert_eq([(old.legs as Array).size(), (old.parts as Array).size()], [1, 1], "the Horns stay a part")


func test_smooth_limbs_are_one_tube_of_skin() -> void :
	var points: = PackedVector3Array([Vector3(0, 0.2, 0), Vector3(0, 0, 0), Vector3(0.3, -0.4, 0.1), Vector3(0.35, -0.8, 0.0), Vector3(0.5, -0.9, 0.2)])
	var radii: = PackedFloat32Array([0.2, 0.15, 0.1, 0.08, 0.06])
	var mesh: = LimbMesh.tube(points, radii, 5, 8, 4)
	var arrays: = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	assert_eq(verts.size(), (4 * 4 + 1) * 8 + LimbMesh.CAP_RINGS * 8 + 1, "rings along the curve, a rounded end and a tip")
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	assert_true(uv[0].is_equal_approx(Vector2(0, 1)) and colors[0].is_equal_approx(Color(0, 0, 0, 0)), 
		"it wears material slot 5 (the shape it grows from)")
	assert_eq(_inward_faces(arrays), 0, "every face looks outward")


	var flat_points: = PackedVector3Array([Vector3(0, 0.2, 0), Vector3(0, 0, 0), Vector3(0.3, -0.4, 0), Vector3(0.35, -0.8, 0), Vector3(0.5, -0.9, 0)])
	var flats: = PackedVector2Array([Vector2.ONE, Vector2.ONE, Vector2(1.0, 1.0), Vector2(1.8, 0.4), Vector2(1.8, 0.4)])
	var paddle: = LimbMesh.tube(flat_points, radii, 0, 8, 4, null, {}, flats, Vector3.RIGHT).surface_get_arrays(0)
	var pv: PackedVector3Array = paddle[Mesh.ARRAY_VERTEX]
	var ring: = (4 * 4) * 8
	var flat: = 0.0
	var wide: = 0.0
	for j in 8:
		wide = maxf(wide, absf(pv[ring + j].z))
		flat = maxf(flat, Vector2(pv[ring + j].x - flat_points[4].x, pv[ring + j].y - flat_points[4].y).length())
	assert_true(flat < 0.06 * 0.5 and wide > 0.06 * 1.6, "flat in the plane it bends in, wide across it (%.3f, %.3f)" % [flat, wide])
	assert_eq(_inward_faces(paddle), 0, "it bends flat-wise, so it doesn't fold over")





func test_a_moving_limb_is_rewritten_in_place() -> void :
	var points: = PackedVector3Array([Vector3(0, 0.2, 0), Vector3(0, 0, 0), Vector3(0.3, -0.4, 0.1), Vector3(0.35, -0.8, 0.0)])
	var radii: = PackedFloat32Array([0.2, 0.15, 0.1, 0.08])
	var limb: = LimbMesh.tube(points, radii, 2, 8, 4)
	var rid: = limb.get_rid()
	var moved: = points.duplicate()
	moved[3] = Vector3(-0.4, -0.5, 0.6)
	moved[2] = Vector3(-0.1, -0.4, 0.3)
	assert_eq(LimbMesh.tube(moved, radii, 2, 8, 4, limb), limb, "the same mesh")
	assert_eq(limb.get_rid(), rid, "and the same surface on the graphics card")
	var fresh: = LimbMesh.tube(moved, radii, 2, 8, 4)
	var arrays: = fresh.surface_get_arrays(0)
	var mine: = LimbMesh.packed(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL])
	var theirs: PackedByteArray = RenderingServer.mesh_get_surface(fresh.get_rid(), 0).vertex_data
	var n: = fresh.surface_get_array_len(0)
	assert_eq(mine.size(), theirs.size(), "the renderer's layout")
	assert_eq(mine.slice(0, n * 12), theirs.slice(0, n * 12), "the points byte for byte")
	var off_normal: = 0
	for i in n:

		var at: = n * 12 + i * 8
		var a: = Vector3.octahedron_decode(Vector2(mine.decode_u16(at), mine.decode_u16(at + 2)) / 65535.0)
		var b: = Vector3.octahedron_decode(Vector2(theirs.decode_u16(at), theirs.decode_u16(at + 2)) / 65535.0)
		if a.angle_to(b) > 0.001:
			off_normal += 1
	assert_eq(off_normal, 0, "and the normals")
	var box: = limb.custom_aabb
	for p in fresh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		assert_true(box.grow(0.0001).has_point(p), "its bounds hold the moved limb")
	var other: = LimbMesh.tube(moved, radii, 4, 8, 4, limb)
	assert_true(other.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV][0].is_equal_approx(Vector2(1, 0)), "another slot is built afresh")




func test_smooth_limbs_grow_out_of_the_skin() -> void :
	var body: = PrimBody.default_creature()
	var hip: Vector3 = body.raycast(Vector3(3.0, -0.1, 0.3), Vector3.LEFT)
	var radius: = 0.15
	var skirt: = LimbMesh.skirt(body, hip, radius, 10)
	var verts: PackedVector3Array = skirt.verts
	var normals: PackedVector3Array = skirt.normals
	assert_eq(verts.size(), (LimbMesh.SKIRT_RINGS + 1) * 10, "rings from the skin to the collar")
	for j in 10:
		var d: = body.sdf(verts[j])
		assert_true(d < 0.0 and d > - radius * 0.2, "its outer ring lies just under the skin (%.3f)" % d)
		assert_true(normals[j].dot(body.normal(verts[j])) > 0.97, "facing as the skin faces")
		assert_true(verts[j].distance_to(hip) > radius * 1.5, "spread out all round the hip (%.3f)" % verts[j].distance_to(hip))

	for j in 10:
		for k in range(1, LimbMesh.SKIRT_RINGS + 1):
			assert_true(body.sdf(verts[k * 10 + j]) > -0.004, "ring %d stays out of the body (%.4f)" % [k, body.sdf(verts[k * 10 + j])])
	var collar: = LimbMesh.SKIRT_RINGS * 10
	for j in 10:
		_near(verts[collar + j].distance_to(skirt.center), radius, 0.0001, "the collar is the limb's width")
	assert_true(body.sdf(skirt.center) > 0.0, "and stands off the skin")
	var points: = PackedVector3Array([skirt.center, hip + Vector3(0.3, -0.5, 0.1), hip + Vector3(0.35, -0.9, 0.0), hip + Vector3(0.5, -1.0, 0.2)])
	var radii: = PackedFloat32Array([radius, 0.1, 0.08, 0.06])
	var arrays: = LimbMesh.tube(points, radii, 0, 10, 4, null, skirt).surface_get_arrays(0)
	assert_eq(_inward_faces(arrays), 0, "skirt and tube, every face looks outward")
	var next_ring: = (LimbMesh.SKIRT_RINGS + 1) * 10
	assert_true((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[next_ring + 3].distance_to(verts[collar + 3]) < radius, 
		"the tube carries on from the collar")

	var legs_def: LegPartDef = load("res://content/creature/parts/sprawling_legs.tres")
	var fins: LegPartDef = load("res://content/creature/parts/lobe_fins.tres")
	var creature: = CreatureBody.new()
	creature.set_design(body, [{"def": legs_def, "p": hip, "mirror": true}, 
		{"def": fins, "p": body.raycast(Vector3(3.0, -0.1, -0.5), Vector3.LEFT), "mirror": false, "style": LegChain.JOINTED}], true)
	var smooth: Array = creature.rig.legs.filter( func(l: LegRig.Leg) -> bool: return l.smooth)
	assert_eq(smooth.size(), 2, "a smooth pair")
	for l: LegRig.Leg in smooth:
		assert_false(l.skirt.is_empty(), "each with its skirt")
	var jointed: Array = creature.rig.legs.filter( func(l: LegRig.Leg) -> bool: return not l.smooth)
	assert_true(jointed.size() == 1 and jointed[0].skirt.is_empty(), "a jointed fin without")
	creature.set_design(body, [{"def": fins, "p": hip, "mirror": false}], true)
	assert_true(creature.rig.legs[0].smooth, "fins can be smooth too (the user's lobe fins)")
	creature.free()





func test_bent_joints_dont_turn_limbs_over() -> void :
	var shin: = Vector3.DOWN
	var thin: = Vector3.LEFT.cross(Vector3.DOWN).normalized()
	var last: = LimbMesh.segment_basis(Vector3.ZERO, shin, thin)
	var worst: = 0.0
	for step in range(1, 171):

		var angle: = deg_to_rad(step)
		var foot: = shin.rotated(Vector3.RIGHT, - angle)
		var carried: = LimbMesh.transport(thin, shin, foot)
		var basis: = LimbMesh.segment_basis(shin, shin + foot, carried)
		worst = maxf(worst, rad_to_deg(basis.z.angle_to(last.z)))
		last = basis
	assert_true(worst < 2.0, "its flat side turns a little at a time (at most %.2f° a degree)" % worst)

	var bent: = LimbMesh.transport(Vector3.RIGHT, Vector3.DOWN, Vector3.BACK)
	assert_true(bent.is_equal_approx(Vector3.RIGHT), "across the bend, it doesn't move")


	var before: = LimbMesh.facing(Vector3.BACK, Vector3.UP, Vector3.DOWN)
	var jump: = 0.0
	for step in range(1, 181):
		var along: = Vector3.DOWN.rotated(Vector3.RIGHT, - deg_to_rad(step))
		var start: = LimbMesh.facing(Vector3.BACK, Vector3.UP, along)
		_near(start.dot(along), 0.0, 0.0001, "square to the limb")

		jump = maxf(jump, rad_to_deg(acos(clampf(absf(start.dot(before)), 0.0, 1.0))))
		before = start
	assert_true(jump < 6.0, "it turns a little at a time (at most %.2f° a degree)" % jump)




func _inward_faces(arrays: Array) -> int:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var wrong: = 0
	for i in range(0, indices.size(), 3):
		var a: = verts[indices[i]]
		var b: = verts[indices[i + 1]]
		var c: = verts[indices[i + 2]]
		var outward: = normals[indices[i]] + normals[indices[i + 1]] + normals[indices[i + 2]]
		var face: = (c - a).cross(b - a)
		if face.length_squared() > 1e-12 and face.normalized().dot(outward.normalized()) < -0.3:
			wrong += 1
	return wrong




func test_parts_can_be_sized_and_turned() -> void :
	var body: = PrimBody.default_creature()
	var horns: PartDef = load("res://content/creature/parts/horns.tres")
	var side: Vector3 = body.raycast(Vector3(3.0, 0.2, 0.3), Vector3.LEFT)
	var n: = body.normal(side)
	var creature: = CreatureBody.new()
	creature.set_design(body, [], true)
	var torso: = creature.torso()
	var parts_root: = torso.get_child(torso.get_child_count() - 1)
	creature.set_parts([{"def": horns, "p": side, "n": n, "mirror": true, "level": 1, "index": 0}])
	var plain: Array = parts_root.get_children().filter( func(c: Node) -> bool: return not c.is_queued_for_deletion())
	assert_eq(plain.size(), 2, "a pair")
	var usual: = (plain[0] as Node3D).transform.basis.get_scale().x
	creature.set_parts([{"def": horns, "p": side, "n": n, "mirror": true, "level": 1, "size": 2.0, "spin": 0.6, "index": 3}])
	var shown: Array = parts_root.get_children()
	assert_eq(shown.size(), 2, "the old ones are gone at once")
	var one: = shown[0] as Node3D
	var twin: = shown[1] as Node3D
	_near(one.transform.basis.get_scale().x, usual * 2.0, 0.001, "twice the size")
	assert_eq([int(one.get_meta(&"index")), bool(twin.get_meta(&"twin"))], [3, true], "each knows its place in the layout")

	var still: = LandPartVisuals.basis_for(n)
	_near(one.transform.basis.z.normalized().dot(n), 1.0, 0.001, "still pointing out of the skin")
	_near(still.y.signed_angle_to(one.transform.basis.y.normalized(), n), 0.6, 0.001, "turned")
	var m: = Vector3( - n.x, n.y, n.z)
	_near(LandPartVisuals.basis_for(m).y.signed_angle_to(twin.transform.basis.y.normalized(), m), -0.6, 0.001, "its twin turned the mirror way")
	creature.free()

	var layout: = {"legs": [], "parts": [{"part": &"horns", "p": side, "n": n, "mirror": true, "size": 1.6, "spin": -0.4}], "organs": []}
	var back: = CreaturePhase.layout_from_save(SaveCodec.decode(SaveCodec.encode(CreaturePhase.layout_to_save(layout))))
	_near(float(back.parts[0].size), 1.6, 0.0001, "its size")
	_near(float(back.parts[0].spin), -0.4, 0.0001, "and turn")
	var shown_parts: = CreaturePhase.parts_with_defs(back.parts)
	_near(float(shown_parts[0].size), 1.6, 0.0001, "reach the body")



func test_shapes_without_a_twin_stay_on_the_center_line() -> void :
	var body: = PrimBody.new()
	var torso: = body.add(PrimBody.Kind.ELLIPSOID, Vector3(0.4, 0.0, 0.0), Vector3(0.8, 0.6, 1.0), Vector3.ZERO, false)
	var fin: = body.add(PrimBody.Kind.ELLIPSOID, Vector3(0.9, -0.2, 0.0), Vector3(0.3, 0.1, 0.2), Vector3.ZERO, true)
	var top: Vector3 = body.raycast(Vector3(0.4, 3.0, 0.2), Vector3.DOWN)
	var layout: = {"legs": [], "parts": [{"part": &"crest", "p": top, "n": Vector3.UP, "mirror": false}], "organs": []}
	assert_eq(CreaturePhase.center_unmirrored(body, [layout]), 1, "the drifted body moves back")
	_near(torso.center.x, 0.0, 0.0001, "onto the center line")
	_near(fin.center.x, 0.9, 0.0001, "a mirrored shape stays where it is")
	_near((layout.parts[0].p as Vector3).x, top.x - 0.4, 0.02, "what's on it comes along")
	_near(body.sdf(layout.parts[0].p), 0.0, 0.002, "still on the skin")
	assert_eq(CreaturePhase.center_unmirrored(body, [layout]), 0, "and once there, it stays")


func test_legs_bend_and_hold_the_body_up() -> void :
	var hip: = Vector3(0, 1, 0)
	var foot: = Vector3(0.5, 0, 0.2)
	var knee: = LegRig.knee_position(hip, foot, 0.6, 0.6, Vector3(1, 1, 0).normalized())
	_near(knee.distance_to(hip), 0.6, 0.001, "the thigh keeps its length")
	_near(knee.distance_to(foot), 0.6, 0.001, "and the shin")
	assert_true(knee.x > 0.25, "the knee bends out, toward the pole")
	var far: = LegRig.knee_position(hip, Vector3(0, -3, 0), 0.5, 0.5, Vector3.RIGHT)
	assert_true(far.y < hip.y - 0.49, "a foot out of reach pulls the leg straight")
	var body: = CreatureBody.new()
	body.set_design(PrimBody.default_creature(), [{"def": load("res://content/creature/parts/lobe_fins.tres"), 
		"p": Vector3(0.6, -0.2, 0.3), "mirror": true}], true)
	_near(body.rig.lift, body.belly, 0.0001, "fins don't lift the body: it lies on its belly")
	assert_true(body.rig.belly_drags, "and drags it")
	body.free()




func test_a_bite_turns_to_its_mouthful() -> void :
	var body: = CreatureBody.new()
	body.set_design(PrimBody.default_creature(), [], true)
	(Engine.get_main_loop() as SceneTree).root.add_child(body)
	body._setup_bend()
	var pivot: Vector3 = body.skin.get_shader_parameter(&"bend_pivot")
	assert_true(body._turn_for(pivot + Vector3(0.5, 0.0, 1.0)) > 0.3, "flesh off to the right: the head turns right")
	assert_true(body._turn_for(pivot + Vector3(-0.5, 0.0, 1.0)) < -0.3, "and left")
	_near(body._turn_for(pivot + Vector3(5.0, 0.0, 0.1)), CreatureBody.BITE_TURN, 0.0001, "only so far")
	assert_false(body.bite_pending(), "no bite yet")
	var landed: = [false]
	var to_impact: = body.bite_at(body.mouth_world() + Vector3.DOWN * 0.1, func() -> void : landed[0] = true, 2.5)
	assert_true(body.bite_pending(), "a bite on its way")
	assert_true(to_impact < CreaturePhase.CARCASS_BITE / 2.5, "a Frenzy's bite lands before the next is due (%.3f)" % to_impact)
	body.free()


func test_diagonal_legs_step_together() -> void :
	var rig: = LegRig.new()
	var spots: = {"fl": Vector3(-0.5, 0, 0.6), "fr": Vector3(0.5, 0, 0.6), "bl": Vector3(-0.5, 0, -0.6), "br": Vector3(0.5, 0, -0.6)}
	var by: = {}
	for key in spots:
		var leg: = LegRig.Leg.new()
		leg.def = load("res://content/creature/parts/sprawling_legs.tres")
		leg.hip = spots[key]
		rig.legs.append(leg)
		by[key] = leg
	rig._assign_groups()
	assert_eq(by.fl.group, by.br.group, "front-left with back-right (a trot)")
	assert_eq(by.fr.group, by.bl.group)
	assert_true(by.fl.group != by.fr.group, "the two sides alternate")


	for x in [-0.6, 0.6]:
		var arm: = LegRig.Leg.new()
		arm.def = load("res://content/creature/parts/arms.tres")
		arm.free = true
		arm.hip = Vector3(x, 0.2, 0.1)
		rig.legs.append(arm)
	rig._assign_groups()
	assert_eq(by.fl.group, by.br.group, "still a trot with arms between the pairs")
	assert_true(by.fl.group != by.bl.group, "a side's front and back legs never move together")

	var mid_l: = LegRig.Leg.new()
	mid_l.def = by.fl.def
	mid_l.hip = Vector3(-0.5, 0, 0.0)
	var mid_r: = LegRig.Leg.new()
	mid_r.def = by.fl.def
	mid_r.hip = Vector3(0.5, 0, 0.0)
	rig.legs.append_array([mid_l, mid_r])
	rig._assign_groups()
	assert_true(by.fl.group == mid_r.group and mid_r.group == by.bl.group, "a tripod: left front, right middle, left back")
	assert_true(by.fr.group == mid_l.group and mid_l.group == by.br.group, "and the other three")
	rig.free()


func test_legs_set_the_gait() -> void :
	var tuning: = ContentDB.get_def(&"PhaseDef", &"creature") as CreaturePhaseDef
	var fins: LegPartDef = load("res://content/creature/parts/lobe_fins.tres")
	var walk: LegPartDef = load("res://content/creature/parts/sprawling_legs.tres")
	_near(float(CreaturePhase.gait([], tuning).speed), tuning.legless_speed, 0.0001, "no legs: you slither")
	_near(float(CreaturePhase.gait([{"def": fins, "mirror": true}, {"def": fins, "mirror": true}], tuning).speed), 
		fins.land_speed, 0.0001, "fins drag you along")
	var one_pair: = float(CreaturePhase.gait([{"def": walk, "mirror": true}], tuning).speed)
	var three: = float(CreaturePhase.gait([{"def": walk, "mirror": true}, {"def": walk, "mirror": true}, {"def": walk, "mirror": true}], tuning).speed)
	_near(one_pair, walk.land_speed, 0.0001, "walking legs carry you at their speed")
	_near(three, walk.land_speed * (1.0 + tuning.extra_pair_speed * 2.0), 0.0001, "each extra pair a little faster")
	var body: = PrimBody.default_creature()
	var legs: = CreaturePhase.default_legs(body)
	assert_eq(legs.size(), 2, "the proto-limbs: a front pair and a back pair")
	for l: Dictionary in legs:
		assert_true(bool(l.mirror) and (l.p as Vector3).x > 0.0, "mirrored, placed on the right")
		assert_true(absf(body.sdf(l.p)) < 0.01, "on the skin")
