@tool
extends McpTestSuite




func suite_name() -> String:
	return "body"



func _armed() -> BodyPlan:
	var plan: = BodyPlan.default_player()
	var cut: = ClayStroke.new(plan, true, true)
	cut.drag_to(Vector2(0.0, -0.75), 0.4)
	cut.drag_to(Vector2(0.9, -0.75), 0.4)
	var arm: = ClayStroke.new(plan, false, true)
	arm.drag_to(Vector2(0.85, 0.3), 0.25)
	for x: float in [1.1, 1.3, 1.5, 1.7, 1.9, 2.1]:
		arm.drag_to(Vector2(x, 0.3), 0.25)
	return plan


func _near(a: float, b: float, tolerance: float) -> bool:
	return absf(a - b) <= tolerance


func test_default_body_is_a_disc_holding_the_budget() -> void :
	var plan: = BodyPlan.default_player()
	assert_true(_near(plan.mass(), PI, PI * 0.02), "area ≈ π (%f)" % plan.mass())
	assert_true(_near(plan.free_mass(), 0.0, 0.001))
	var field: = BodyField.new(plan)
	assert_true(_near(field.distance(Vector2.ZERO), -1.0, 0.03), "center")
	assert_true(_near(field.distance(Vector2(2.0, 0.0)), 1.0, 0.03), "outside")
	assert_true(_near(field.distance(Vector2(5.0, 0.0)), 4.0, 0.05), "far outside the grid")
	assert_true(_near(field.height_at(Vector2.ZERO), plan.height, 0.05), "a dome as tall as the plan's height")


func test_removing_frees_mass_and_adding_spends_it() -> void :
	var plan: = BodyPlan.default_player()
	var budget: = BodyPlan.mass_budget()
	var cut: = ClayStroke.new(plan, true, false)
	assert_true(cut.drag_to(Vector2(0.8, 0.0), 0.35))
	var freed: = plan.free_mass()
	assert_gt(freed, 0.2, "removing frees mass")
	assert_true(_near(plan.mass() + plan.free_mass(), budget, 0.0001), "conserved")
	var add: = ClayStroke.new(plan, false, false)
	add.drag_to(Vector2(0.0, 0.9), 0.3)
	add.drag_to(Vector2(0.0, 2.0), 0.3)
	assert_true(plan.free_mass() < freed, "adding spends it")
	assert_true(plan.mass() <= budget * (1.0 + BodySculpt.MASS_TOLERANCE), "never more than the budget")


func test_no_free_mass_no_drawing() -> void :
	var plan: = BodyPlan.default_player()
	var add: = ClayStroke.new(plan, false, true)
	add.drag_to(Vector2(0.9, 0.0), 0.3)
	add.drag_to(Vector2(2.0, 0.0), 0.3)
	assert_false(add.changed, "nothing to draw with")
	assert_false(add.had_mass)
	assert_true(plan.mass() <= BodyPlan.mass_budget() * (1.0 + BodySculpt.MASS_TOLERANCE))


func test_mass_grows_out_of_the_body() -> void :
	var plan: = BodyPlan.default_player()
	ClayStroke.new(plan, true, false).drag_to(Vector2(0.0, -0.9), 0.4)
	var add: = ClayStroke.new(plan, false, false)
	assert_false(add.drag_to(Vector2(2.0, 0.0), 0.3), "can't start in open water")
	assert_false(BodyField.new(plan).contains(Vector2(2.0, 0.0)))


func test_the_core_stays() -> void :
	var plan: = BodyPlan.default_player()
	var cut: = ClayStroke.new(plan, true, false)
	for p: Vector2 in [Vector2.ZERO, Vector2(0.3, 0.3), Vector2(-0.3, -0.2)]:
		cut.drag_to(p, BodySculpt.MAX_BRUSH)
	assert_true(BodyField.new(plan).distance(Vector2.ZERO) <= - BodyPlan.CORE_RADIUS + 0.03, "core intact")
	assert_gt(plan.mass(), PI * BodyPlan.CORE_RADIUS * BodyPlan.CORE_RADIUS * 0.9)


func test_cut_off_pieces_fall_away_into_the_pool() -> void :
	var plan: = _armed()
	var field: = BodyField.new(plan)
	assert_true(field.contains(Vector2(1.6, 0.3)), "arm drawn")
	var before: = plan.free_mass()
	var cut: = ClayStroke.new(plan, true, false)
	cut.drag_to(Vector2(1.2, 0.3), 0.3)
	field = BodyField.new(plan)
	assert_false(field.contains(Vector2(1.6, 0.3)), "the cut-off tip fell away")
	assert_true(field.contains(Vector2(-1.6, 0.3)), "the other arm stays")
	assert_gt(plan.free_mass() - before, PI * 0.3 * 0.3, "the tip's mass came back too")


func test_mirrored_strokes_stay_symmetric() -> void :
	var plan: = _armed()
	var field: = BodyField.new(plan)
	for p: Vector2 in [Vector2(1.5, 0.3), Vector2(0.8, -0.7), Vector2(0.95, 0.0), Vector2(0.4, 0.9)]:
		assert_true(_near(field.distance(p), field.distance(Vector2( - p.x, p.y)), 0.01), "symmetric at %s" % p)


func test_dragging_back_and_forth_does_not_swell() -> void :
	var plan: = BodyPlan.default_player()
	ClayStroke.new(plan, true, false).drag_to(Vector2(0.0, -0.8), 0.6)
	var add: = ClayStroke.new(plan, false, false)
	add.drag_to(Vector2(0.9, 0.0), 0.2)
	add.drag_to(Vector2(1.5, 0.0), 0.2)
	var once: = plan.mass()
	add.drag_to(Vector2(0.9, 0.0), 0.2)
	add.drag_to(Vector2(1.5, 0.0), 0.2)
	assert_true(_near(plan.mass(), once, 0.005), "same path, same mass")


func test_settle_spreads_leftover_mass_evenly() -> void :
	var plan: = BodyPlan.default_player()
	ClayStroke.new(plan, true, true).drag_to(Vector2(0.8, -0.6), 0.4)
	var edge_before: = BodyField.new(plan).outline_on_ray(Vector2(0.0, 1.0))
	assert_gt(plan.free_mass(), 0.1)
	BodySculpt.settle(plan)
	assert_true(_near(plan.mass(), BodyPlan.mass_budget(), BodyPlan.mass_budget() * BodySculpt.MASS_TOLERANCE))
	var edge_after: = BodyField.new(plan).outline_on_ray(Vector2(0.0, 1.0))
	assert_gt(edge_after.y, edge_before.y, "the far edge grew outward")




func test_grow_mass_can_be_drawn_on() -> void :
	var plan: = BodyPlan.default_player()
	plan.budget = BodyPlan.mass_budget() * 1.5
	assert_true(_near(BodySculpt.free_share(plan), 0.5, 0.01), "half a body to place")
	var arm: = ClayStroke.new(plan, false, true)
	arm.drag_to(Vector2(0.85, 0.0), 0.3)
	for x: float in [1.1, 1.4, 1.7, 2.0]:
		arm.drag_to(Vector2(x, 0.0), 0.3)
	assert_true(arm.changed and arm.had_mass, "drawn from the Grow mass")
	assert_gt(plan.mass(), BodyPlan.mass_budget() * 1.1, "more than the body's own mass")
	assert_true(plan.mass() <= plan.limit() * (1.0 + BodySculpt.MASS_TOLERANCE), "never more than bought")
	assert_eq(plan.copy().budget, plan.budget, "copies (undo) keep the allowance")


func test_normalize_turns_drawn_mass_into_size() -> void :
	var plan: = BodyPlan.default_player()
	plan.budget = BodyPlan.mass_budget() * 1.6
	var arm: = ClayStroke.new(plan, false, true)
	arm.drag_to(Vector2(0.85, 0.3), 0.3)
	for x: float in [1.2, 1.6, 2.0]:
		arm.drag_to(Vector2(x, 0.3), 0.3)
	BodySockets.move(plan, &"side_l", Vector2(2.2, 0.3), true)
	var drawn: = plan.mass() / BodyPlan.mass_budget()
	var tip: = (BodySockets.frame(plan, &"side_l").at as Vector2)
	var ratio: = BodySculpt.normalize(plan)
	assert_true(_near(ratio, drawn, 0.001), "returns how much it grew (%f)" % ratio)
	assert_true(_near(plan.mass(), BodyPlan.mass_budget(), BodyPlan.mass_budget() * BodySculpt.MASS_TOLERANCE), "back to the budget")
	var s: = 1.0 / sqrt(ratio)
	var field: = BodyField.new(plan)
	assert_true(field.contains(Vector2(1.8, 0.3) * s) and field.contains(Vector2(-1.8, 0.3) * s), "same shape, scaled")
	assert_true((BodySockets.frame(plan, &"side_l").at as Vector2).distance_to(tip * s) < 0.08, "moved sockets scale along")
	assert_eq(BodySculpt.normalize(plan), 1.0, "already normalized")




func test_redistance_repairs_a_flattened_field_and_keeps_the_shape() -> void :
	var plan: = _armed()
	BodySculpt.redistance(plan)
	var mass: = plan.mass()
	var outline: = BodyField.new(plan).outline_on_ray(Vector2(1.0, 0.3))
	for idx in plan.clay.size():
		if plan.clay[idx] > 0.3:
			plan.clay[idx] = 0.3 + (plan.clay[idx] - 0.3) * 0.1
	var started: = Time.get_ticks_usec()
	BodySculpt.redistance(plan)
	var ms: = (Time.get_ticks_usec() - started) / 1000.0
	var field: = BodyField.new(plan)
	assert_true(_near(plan.mass(), mass, mass * 0.002), "same mass")
	assert_true(field.outline_on_ray(Vector2(1.0, 0.3)).distance_to(outline) < 0.01, "same outline")
	var far: = Vector2(0.0, 2.5)
	var edge: = field.outline_on_ray(Vector2(0.0, 1.0))
	assert_true(_near(field.distance(far), far.distance_to(edge), 0.05), "true distance far out (%f)" % field.distance(far))
	var inside: = INF
	for k in 360:
		var dir: = Vector2.from_angle(TAU * k / 360.0)
		var r: = 0.0
		while field.distance(dir * r) < 0.0:
			r += 0.005
		inside = minf(inside, r)
	assert_true(_near(field.distance(Vector2.ZERO), - inside, 0.04), "and deep inside (%f vs %f)" % [field.distance(Vector2.ZERO), - inside])
	assert_true(ms < 400.0, "quick enough to run after every stroke (%.0f ms)" % ms)




func test_sockets_stay_on_the_body_when_mass_is_placed() -> void :
	var plan: = _armed()
	BodySculpt.settle(plan)
	BodySockets.move(plan, &"side_l", Vector2(2.4, 0.3), true)
	var cut: = ClayStroke.new(plan, true, true)
	cut.drag_to(Vector2(1.0, 0.3), 0.3)
	for x: float in [1.3, 1.6, 1.9, 2.2]:
		cut.drag_to(Vector2(x, 0.3), 0.3)
	BodySculpt.redistance(plan)
	plan.budget = BodyPlan.mass_budget() * 1.5
	BodySculpt.normalize(plan)
	var field: = BodyField.new(plan)
	for socket: StringName in [&"side_l", &"side_r", &"front", &"rear"]:
		var at: Vector2 = BodySockets.frame(plan, socket).at
		assert_true(absf(field.distance(at)) < 0.02, "%s on the outline (%f)" % [socket, field.distance(at)])
		assert_eq(BodySockets.tag(plan, socket), Sockets.tag_of(socket), "%s faces its usual way" % socket)
	for id in plan.socket_positions:
		assert_true((plan.socket_positions[id] as Vector2).length() <= BodyPlan.MAX_REACH + 0.001, "%s within reach" % id)
	var l: Vector2 = BodySockets.frame(plan, &"side_l").at
	var r: Vector2 = BodySockets.frame(plan, &"side_r").at
	assert_true(r.distance_to(Vector2( - l.x, l.y)) < 0.05, "mirrored sockets stay mirrored (%s vs %s)" % [l, r])


func test_placed_size_never_passes_what_grow_bought() -> void :
	assert_true(_near(BodySculpt.placed_size(10.0, 20.0, 1.5), 15.0, 0.0001))
	assert_eq(BodySculpt.placed_size(10.0, 20.0, 3.0), 20.0, "capped at the owned Size")
	assert_eq(BodySculpt.placed_size(10.0, 20.0, INF), 20.0, "all of it")
	assert_eq(BodySculpt.placed_size(10.0, 20.0, 0.5), 10.0, "never shrinks")
	assert_eq(BodySculpt.placed_size(10.0, 15.02, 1.5), 15.02, "a sliver short counts as all")


func test_default_sockets_keep_their_tags() -> void :
	var plan: = BodyPlan.default_player()
	for socket: StringName in Sockets.EXTERNAL_ORDER:
		assert_eq(BodySockets.tag(plan, socket), Sockets.tag_of(socket), "%s keeps its tag" % socket)
	assert_eq(BodySockets.tag(plan, &"int_2"), &"internal")
	var front: Dictionary = BodySockets.frame(plan, &"front")
	assert_true((front.at as Vector2).distance_to(Vector2(0.0, 1.0)) < 0.03, "front sits on the outline")


func test_unmoved_sockets_ride_a_drawn_tail() -> void :
	var plan: = BodyPlan.default_player()
	ClayStroke.new(plan, true, true).drag_to(Vector2(0.7, 0.4), 0.4)
	var tail: = ClayStroke.new(plan, false, false)
	tail.drag_to(Vector2(0.0, -0.95), 0.25)
	tail.drag_to(Vector2(0.0, -1.9), 0.25)
	var rear: Dictionary = BodySockets.frame(plan, &"rear")
	assert_true((rear.at as Vector2).y < -1.6, "rear socket moved to the tail tip (%s)" % rear.at)
	assert_eq(rear.tag, &"rear")


func test_moving_sockets_with_mirror() -> void :
	var plan: = _armed()
	BodySockets.move(plan, &"side_l", Vector2(2.4, 0.3), true)
	var l: Dictionary = BodySockets.frame(plan, &"side_l")
	var r: Dictionary = BodySockets.frame(plan, &"side_r")
	assert_true((l.at as Vector2).x > 1.7, "side_l at the arm's tip (%s)" % l.at)
	assert_true((r.at as Vector2).distance_to(Vector2( - (l.at as Vector2).x, (l.at as Vector2).y)) < 0.03, "side_r mirrored")
	assert_eq(l.tag, &"side")
	BodySockets.move(plan, &"int_0", Vector2(5.0, 5.0), false)
	assert_true(BodyField.new(plan).distance(BodySockets.frame(plan, &"int_0").at) < -0.2, "organelles stay inside")


func test_turned_sockets_shed_parts_that_no_longer_fit() -> void :
	var loadout: = PartLoadout.new()
	var flagellum: = PartDef.new()
	flagellum.id = &"flagellum"
	flagellum.socket_tags.assign([&"rear", &"side"])
	loadout.unlock(&"flagellum")
	assert_true(loadout.place(&"rear", flagellum, Sockets.available(3, 0)))
	BodySockets.move(loadout.body, &"rear", Vector2(0.2, 1.5), false)
	assert_eq(loadout.tag_of(&"rear"), &"front", "the rear socket now faces forward")
	var removed: = loadout.enforce_fits( func(id: StringName) -> PartDef: return flagellum if id == &"flagellum" else null)
	assert_eq(removed, [&"flagellum"] as Array[StringName])
	assert_eq(loadout.part_at(&"rear"), &"", "taken off (still unlocked)")
	assert_true(loadout.is_unlocked(&"flagellum"))


func test_body_save_round_trip() -> void :
	var plan: = _armed()
	BodySculpt.settle(plan)
	BodySockets.move(plan, &"side_l", Vector2(2.4, 0.3), true)
	var json: = JSON.stringify(plan.to_dict())
	assert_true(json.length() < 6000, "compact (%d chars)" % json.length())
	var back: = BodyPlan.from_dict(JSON.parse_string(json))
	var worst: = 0.0
	for i in plan.clay.size():
		if absf(plan.clay[i]) < 2.4:
			worst = maxf(worst, absf(plan.clay[i] - back.clay[i]))
	assert_true(worst <= BodyPlan.SAVE_STEP * 0.5 + 0.0001, "distances kept (%f)" % worst)
	assert_true((BodySockets.frame(back, &"side_r").at as Vector2).distance_to(BodySockets.frame(plan, &"side_r").at) < 0.03)
	var loadout: = PartLoadout.new()
	loadout.from_dict({"levels": {}})
	assert_true(_near(loadout.body.mass(), BodyPlan.mass_budget(), 0.02), "old saves get the default body")
	assert_true(_near(BodyPlan.from_dict({"clay": "garbage", "size": BodyPlan.CLAY_SIZE, "extent": BodyPlan.CLAY_EXTENT}).mass(), PI, 0.07), "garbage → default")



func test_bodies_saved_on_the_old_smaller_grid_convert() -> void :
	var n: = 81
	var e: = 2.6
	var c: = 2.0 * e / (n - 1)
	var bytes: = PackedByteArray()
	bytes.resize(n * n)
	for j in n:
		for i in n:
			var p: = Vector2( - e + i * c, - e + j * c)

			var d: = minf(p.length() - 0.9, maxf(absf(p.y) - 0.25, maxf( - p.x, p.x - 2.0)))
			bytes[j * n + i] = clampi(roundi(d / BodyPlan.SAVE_STEP), -127, 127) + 128
	var saved: = {"clay": Marshalls.raw_to_base64(bytes.compress(FileAccess.COMPRESSION_DEFLATE)), "size": n, "extent": e}
	var plan: = BodyPlan.from_dict(saved)
	assert_eq(plan.clay.size(), BodyPlan.CLAY_SIZE * BodyPlan.CLAY_SIZE, "on the current grid")
	var field: = BodyField.new(plan)
	assert_true(field.contains(Vector2(1.8, 0.0)), "the arm kept")
	assert_true(field.contains(Vector2.ZERO), "the core kept")
	assert_false(field.contains(Vector2(0.0, 1.2)), "no new mass")
	assert_gt(BodyPlan.MAX_REACH, 3.0, "more room to draw than before (2.4)")


func test_stroke_bodies_from_older_saves_convert() -> void :
	var legacy: = {"strokes": [[0.0, -0.1, 1.0, 0.0, 0.1, 1.0], [0.8, 0.0, 0.3, 2.0, 0.0, 0.3]], "flags": [0, 1], "locked": 1}
	var loadout: = PartLoadout.new()
	loadout.from_dict({"body": legacy})
	var field: = BodyField.new(loadout.body)
	assert_true(field.contains(Vector2(1.8, 0.0)) and field.contains(Vector2(-1.8, 0.0)), "arms kept")
	assert_true(_near(loadout.body.mass(), BodyPlan.mass_budget(), BodyPlan.mass_budget() * BodySculpt.MASS_TOLERANCE * 1.5), 
		"settled to the budget")


func test_clay_mesh_matches_the_field() -> void :
	var plan: = _armed()
	var mesh: = BodyMesher.build(plan)
	assert_eq(mesh.get_surface_count(), 1)
	var arrays: = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	assert_gt(indices.size(), 300)
	var box: = AABB(verts[0], Vector3.ZERO)
	for v in verts:
		box = box.expand(v)
	var bounds: = BodyField.new(plan).bounds()
	assert_true(_near(box.size.x, bounds.size.x, 0.3), "spans the arms (%f vs %f)" % [box.size.x, bounds.size.x])
	assert_true(box.end.y > plan.height * 0.6 and box.end.y < plan.height * 1.1, "rounded top (%f)" % box.end.y)
	assert_true(is_equal_approx(box.position.y, - box.end.y), "mirrored below the plane")
	for n in normals:
		assert_true(n.is_finite() and is_equal_approx(n.length(), 1.0), "unit normals")
	var up: = 0
	for t in range(0, indices.size(), 3):
		var a: = verts[indices[t]]
		var b: = verts[indices[t + 1]]
		var c: = verts[indices[t + 2]]
		if (a.y + b.y + c.y) > 0.3 and (a - c).cross(a - b).y > 0.0:
			up += 1
	assert_gt(up, 20, "upper surface faces up")


func test_collision_shape_follows_the_body() -> void :
	var disc: = BodyVariant.build(BodyPlan.default_player()).shape
	assert_true(disc.circles.size() >= 1 and disc.circles[0].z > 0.95, "one big circle for a disc")
	assert_true(_near(disc.bound, 1.0, 0.06))
	var plan: = _armed()
	var shape: = BodyVariant.build(plan).shape
	var tip: = Vector2(1.7, 0.3)
	assert_true(BodyShape.touches(shape.world(Vector2.ZERO, 0.0, 1.0), tip, 0.0), "the arm is solid")
	assert_true(BodyShape.touches(shape.world(Vector2.ZERO, 0.0, 1.0), Vector2( - tip.x, tip.y), 0.0), "both arms")
	assert_false(BodyShape.touches(shape.world(Vector2.ZERO, 0.0, 1.0), Vector2(0.0, 1.9), 0.0), "open water isn't")
	assert_gt(shape.bound, 1.7)

	var turned: = shape.world(Vector2(10.0, 0.0), PI * 0.5, 2.0)
	assert_true(BodyShape.touches(turned, Vector2(10.0, 0.0) + Vector2(0.3, -1.7) * 2.0, 0.05), "rotated arm")
	var a: = PackedVector3Array([Vector3(0.0, 0.0, 1.0)])
	var b: = PackedVector3Array([Vector3(1.5, 0.0, 1.0)])
	var hit: = BodyShape.overlap(a, b)
	assert_true(_near(hit.z, 0.5, 0.001) and _near(hit.x, 1.0, 0.001), "overlap depth and normal")


func test_variation_is_seeded_and_keeps_symmetry() -> void :
	var template: = BodyPlan.new()
	template.strokes.append(PackedVector3Array([Vector3(0.0, -0.1, 1.0), Vector3(0.0, 0.1, 1.0)]))
	template.strokes.append(PackedVector3Array([Vector3(0.8, 0.0, 0.3), Vector3(2.0, 0.0, 0.3)]))
	template.stroke_flags = PackedInt32Array([0, BodyPlan.FLAG_MIRROR])
	var deco: = BodyDecoration.new()
	deco.at = Vector2(2.0, 0.0)
	deco.mirror = true
	template.decorations.append(deco)
	var rng: = RandomNumberGenerator.new()
	rng.seed = 7
	var a: = BodyVariator.vary(template, rng, 0.5)
	rng.seed = 7
	var b: = BodyVariator.vary(template, rng, 0.5)
	assert_eq(a.strokes, b.strokes, "same seed, same individual")
	assert_ne(a.strokes, template.strokes, "but not the template")
	assert_true(a.is_mirrored(1), "mirrored arms stay mirrored")
	var arm_tip: = a.strokes[1][a.strokes[1].size() - 1]
	assert_true(a.decorations[0].at.distance_to(Vector2(arm_tip.x, arm_tip.y)) < 0.3, "decoration rides its arm")
	assert_eq(BodyVariator.vary(template, rng, 0.0).strokes[1], template.strokes[1], "amount 0 = the template")


func test_every_species_has_a_body_with_the_same_mass() -> void :
	for def: CreatureDef in ContentScanner.scan().by_type.get(&"CreatureDef", {}).values():
		if not def.land_body.is_empty():
			continue
		assert_true(def.body_plan != null and not def.body_plan.strokes.is_empty(), "%s has a body" % def.id)
		var rng: = RandomNumberGenerator.new()
		var plan: = BodyLibrary.normalized(BodyVariator.vary(def.body_plan, rng, def.body_variation))
		var r: = BodyMesher.raster(plan, 0.05)
		var area: = BodyField.area_of(r.dist, 0.05)
		assert_true(_near(area, PI, PI * 0.04), "%s area ≈ π (%f)" % [def.id, area])
		assert_eq(BodyMesher.triangulate(r).get_surface_count(), 1, "%s meshes" % def.id)
