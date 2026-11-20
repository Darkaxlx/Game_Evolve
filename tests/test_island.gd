@tool
extends McpTestSuite




func suite_name() -> String:
	return "island"


func _map(tier: int = 1, seed_value: int = CreaturePhase.BIOME_SEED) -> LandMap:
	return LandMap.new(seed_value, ContentDB.for_phase(&"ZoneDef", &"creature"), tier, 5.0)



func test_an_island_from_a_seed() -> void :
	var a: = _map()
	var b: = _map()
	var c: = _map(1, 77)
	var same: = true
	var differs: = false
	for p: Vector2 in [Vector2(300.0, -900.0), Vector2(-2500.0, -4000.0), Vector2(1200.0, -8000.0)]:
		same = same and is_equal_approx(a.coast_depth(p), b.coast_depth(p))
		differs = differs or absf(a.coast_depth(p) - c.coast_depth(p)) > 1.0
	assert_true(same, "the same seed, the same land")
	assert_true(differs, "another seed, another island")



func test_you_start_on_a_beach_facing_the_sea() -> void :
	for seed_value in [CreaturePhase.BIOME_SEED, 77, 123456]:
		var map: = _map(1, seed_value)
		assert_true(map.is_in(Vector2.ZERO, &"shoreline"), "seed %d: on the Shoreline" % seed_value)
		assert_true(absf(map.coast_depth(Vector2.ZERO) - 5.0) < 3.0, "seed %d: a few steps up the beach (%.1f)" % [seed_value, map.coast_depth(Vector2.ZERO)])
		assert_true(map.coast_depth(Vector2(0.0, 60.0)) < 0.0, "seed %d: the sea is behind you" % seed_value)
		assert_true(map.coast_gradient(Vector2.ZERO).normalized().dot(Vector2(0.0, -1.0)) > 0.5, "seed %d: inland is ahead" % seed_value)



func test_it_ends_and_holds_every_zone() -> void :
	var map: = _map(4)
	for i in 16:
		var far: = map.center + Vector2.from_angle(TAU * i / 16.0) * LandMap.RADIUS * 1.6
		assert_true(map.coast_depth(far) < 0.0 and map.zone_at(far) == null, "out at sea past the coast (%d)" % i)
	var last_depth: = -1.0
	for id in [&"shoreline", &"fern_thicket", &"highland_scrub", &"tar_pits"]:
		var p: = map.nearest_point(Vector2.ZERO, id, INF, 100.0)
		assert_true(p != Vector2.INF and map.is_in(p, id), "%s is on the island" % id)
		var depth: = map.zone_depth(p)
		assert_true(depth > last_depth, "%s lies further in" % id)
		last_depth = depth



func test_closed_zones_and_the_sea_keep_you_out() -> void :
	var map: = _map(1)
	var scrub: = map.nearest_point(Vector2.ZERO, &"highland_scrub", INF, 100.0)
	assert_true(map.is_in(scrub, &"highland_scrub") and not map.is_open(scrub), "the Scrub is there at T1, closed")
	assert_eq(map.weight(scrub, &"plant"), 0.0, "nothing spawns in it")
	assert_eq(map.weight(Vector2(0.0, 400.0), &"plant"), 0.0, "nor at sea")

	var p: = map.walk_to_depth(scrub, LandMap.DEPTHS[2] - 300.0, false)
	var dir: = (scrub - p).normalized()
	for i in 400:
		p = map.limit(p, p + dir * 4.0, 1.0)
	assert_true(map.is_open(p) or map.zone_depth(p) < LandMap.DEPTHS[2] + 2.0, "held at the Scrub's edge")

	var q: = Vector2.ZERO
	for i in 200:
		q = map.limit(q, q + Vector2(0.0, 1.0), 1.0)
	assert_true(map.coast_depth(q) > - LandMap.WADE_RADII * 1.0 - 1.5, "only into the shallows (%.2f)" % map.coast_depth(q))
	var opened: = _map(3)
	assert_true(opened.is_open(scrub), "at T3 the Scrub opens")
	for i in 30:
		var s: = map.sample_point(Vector2.ZERO, 50.0, 3000.0, &"plant")
		assert_true(map.is_open(s), "spawns land on open land (%s)" % s)



func test_only_the_very_small_are_swallowed() -> void :
	var tuning: = ContentDB.get_def(&"PhaseDef", &"creature") as CreaturePhaseDef
	var ratio: = MicroRules.ENGULF_RATIO * tuning.swallow_ratio_mult
	assert_true(ratio <= 0.2, "a fifth of your Mass at most (%.2f)" % ratio)
	assert_false(MicroRules.can_engulf(100.0, 30.0, ratio), "something a third your size is bitten, not swallowed")
	assert_true(MicroRules.can_engulf(100.0, 8.0, ratio), "a mite is swallowed")
	assert_true(LandCreatureField.BANDS[0][1].y <= 0.15 + 0.001, "the smallest band is what you swallow")





func test_a_carcass_goes_a_bite_at_a_time() -> void :
	var root: = (Engine.get_main_loop() as SceneTree).root
	var field: = LandCreatureField.new()
	field.tuning = ContentDB.get_def(&"PhaseDef", &"creature") as CreaturePhaseDef
	root.add_child(field)
	var carcasses: = CarcassField.new()
	carcasses.creatures = field
	root.add_child(carcasses)
	var def: = ContentDB.get_def(&"CreatureDef", &"mudskipper") as CreatureDef
	var k: = carcasses.add(def, 100.0, Vector2(10.0, -20.0), 0.3)
	assert_true(k != null and k.body != null, "it lies where it fell")
	assert_eq(k.body.skin.shader, CarcassField.SKIN_BITTEN, "its skin can be bitten")
	var eater_r: = field.tuning.radius_for_mass(100.0)
	var height: = k.node.position.y + k.radius * 0.6

	var far: = Vector3(k.at.x + k.radius * 3.0, height, k.at.y)
	assert_eq(carcasses.touching(k, far, eater_r), Vector3.INF, "a mouth a body away touches nothing")
	var spot: = carcasses.approach(k, far, eater_r, eater_r)
	assert_false(spot.is_empty(), "there's flesh to go to")
	var contact: Vector3 = spot.contact
	var mouth: = Vector3(contact.x, height, contact.z)
	var touch: = carcasses.touching(k, mouth, eater_r)
	assert_true(touch != Vector3.INF, "a mouth at the flank touches it")

	var off: = Vector3(touch.x, height, touch.z) + Vector3(far.x - touch.x, 0.0, far.z - touch.z).normalized() * eater_r * 0.8
	assert_false(carcasses.reaches(k, off, touch, eater_r), "a mouth a little off doesn't touch the mouthful it's after")
	assert_true(carcasses.reaches(k, off, touch, eater_r, CarcassField.HOME_RADII), "but reaches for it")
	assert_true(carcasses.touching(k, off, eater_r, CarcassField.HOME_RADII) != Vector3.INF, "and for flesh near it")
	var plan: = carcasses.plan_bite(k, touch, eater_r)
	var first: = carcasses.apply_bite(k, plan)
	assert_true(first > 0.0, "the bite took flesh (%.3f)" % first)
	var at_body: = (k.body.torso().global_transform.affine_inverse() * touch)
	var exact: = false
	for hole in k.bites:
		exact = exact or Vector3(hole.x, hole.y, hole.z).distance_to(at_body) < 0.001
	assert_true(exact, "the chunk is out of exactly where the mouth touched")
	var again: = carcasses.touching(k, mouth, eater_r)
	assert_true(again == Vector3.INF or again.distance_to(touch) > eater_r * CarcassField.BITE_RADII * 0.5, 
		"that mouthful's gone: the next is further in, or the mouth moves on")
	var next: = carcasses.approach(k, mouth, eater_r, eater_r)
	assert_false(next.is_empty(), "the next mouthful is close")
	assert_true(Vector2(next.contact.x, next.contact.z).distance_to(Vector2(mouth.x, mouth.z)) < eater_r * 1.5, 
		"a nudge away, into the hole or round it")
	var again_pay: = carcasses.apply_bite(k, carcasses.plan_bite(k, touch, eater_r))
	assert_true(again_pay < first * 0.5, "biting the hole again takes little")

	height = k.node.position.y + k.radius * 2.5
	var total: = first + again_pay
	var bites: = 2
	while k.alive() and bites < 80:
		var s: = carcasses.approach(k, mouth, eater_r, eater_r)
		if s.is_empty():
			break
		mouth = Vector3(s.contact.x, maxf(s.contact.y, height), s.contact.z)
		total += carcasses.bite(k, mouth, eater_r)
		bites += 1
	assert_false(k.alive(), "it's eaten (%d bites)" % bites)
	assert_true(bites >= 6 and bites <= 60, "a body your size goes in a few dozen mouthfuls at most (%d)" % bites)
	assert_true(is_equal_approx(total, 1.0), "the bites add up to all it's worth (%.3f)" % total)
	assert_true(k.left > 0.05 and k.left <= 1.0 - CarcassField.EATEN_ENOUGH + 0.001, 
		"done with about a fifth of it left, as scraps (%.2f)" % k.left)
	assert_eq(int(k.body.skin.get_shader_parameter(&"bite_count")), k.bites.size(), "every bite shows")

	var long: = carcasses.add(ContentDB.get_def(&"CreatureDef", &"millipede") as CreatureDef, 100.0, Vector2(-40.0, 30.0), 0.0)
	assert_true(long.extent > long.radius * 1.5, "a millipede reaches far from its middle (%.2f, %.2f)" % [long.extent, long.radius])
	var from_body: = long.body.torso().global_transform
	var middle: = Vector3(long.at.x, 0.0, long.at.y)
	for end in 2:

		var tip: = Vector3.INF
		for p in long.flesh:
			var w: = from_body * p
			if tip == Vector3.INF or Vector2(w.x - middle.x, w.z - middle.z).length() > Vector2(tip.x - middle.x, tip.z - middle.z).length():
				tip = w
		middle = Vector3(tip.x, 0.0, tip.z)
		var at_end: = Vector3(tip.x, tip.y + eater_r * 0.2, tip.z)
		assert_true(carcasses.within(Vector2(at_end.x, at_end.z), eater_r * 2.0).has(long), "a mouth at its end is near it (%d)" % end)
		assert_true(carcasses.touching(long, at_end, eater_r) != Vector3.INF, "and touches it (%d)" % end)
	var small: = carcasses.add(def, 10.0, Vector2(-10.0, -20.0), 0.0)
	var small_bites: = 0
	while small.alive() and small_bites < 10:
		carcasses.bite(small, Vector3(small.at.x + eater_r * 3.0, height, small.at.y), eater_r)
		small_bites += 1
	assert_true(small_bites <= 8, "something a tenth your size goes in a few mouthfuls (%d)" % small_bites)


	var gone: = carcasses.add(def, 100.0, Vector2(30.0, -20.0), 0.0)
	var gone_plan: = carcasses.plan_bite(gone, carcasses.flesh_near(gone, Vector3(30.0 + eater_r * 3.0, height, -20.0)), eater_r)
	carcasses.clear_far(Vector2(1000000.0, 0.0), 1.0)
	assert_eq(carcasses.apply_bite(gone, gone_plan), 0.0, "nothing to bite, and no error")
	assert_false(gone.alive(), "it's gone")
	carcasses.free()
	field.free()



func test_the_land_is_less_crowded() -> void :
	var count: = 0
	for b in LandCreatureField.BANDS:
		count += int(b[2])
	assert_true(count <= 10, "ten wildlife around you, not twenty (%d)" % count)
	assert_true(NestSites.SPACING_RADII >= 140.0 and NestSites.GAP_SHARE > 0.0, "nests further apart, and apart from each other's")
	var t1: = ContentDB.get_def(&"TierDef", &"t1_tetrapod") as CreatureTierDef
	var loose: = 0.0
	for e: SpawnEntry in t1.food_spawns:
		assert_true(e.food.id != &"shore_carrion", "no loose meat on the ground: carcasses instead")
		loose += e.density
	assert_true(loose <= 1.6, "less food lying about (%.2f per 100 radii²)" % loose)




func test_the_island_plants_are_fixed_and_real_sized() -> void :
	var defs: = ContentDB.for_phase(&"PlantDef", &"creature")
	var a: = LandFlora.new()
	a.setup(_map(), CreaturePhase.BIOME_SEED, defs, Vector2.ZERO)
	var b: = LandFlora.new()
	b.setup(_map(), CreaturePhase.BIOME_SEED, defs, Vector2.ZERO)
	var c: = LandFlora.new()
	c.setup(_map(1, 77), 77, defs, Vector2.ZERO)
	for f in [a, b, c]:
		while not f.is_complete():
			f._lay_out(f._todo.pop_front())
	assert_true(a.plant_count() > 500, "a whole island of plants (%d)" % a.plant_count())
	assert_eq(a.plant_count(), b.plant_count(), "the same seed, the same plants")
	var probe: = a.plants_in(a.zones.nearest_point(Vector2.ZERO, &"fern_thicket", INF, 100.0), LandScale.m(60.0))
	var again: = b.plants_in(a.zones.nearest_point(Vector2.ZERO, &"fern_thicket", INF, 100.0), LandScale.m(60.0))
	assert_true(probe.size() > 0 and probe.size() == again.size() and probe[0].at == again[0].at, "in the same places")
	assert_true(a.plant_count() != c.plant_count(), "another seed, another island")
	for p: LandFlora.Plant in probe:
		var metres: = LandScale.to_m(p.height)
		assert_true(metres >= p.def.height_m * 0.74 and metres <= p.def.height_m * 1.26, "%s %.1f m tall (about %.1f m)" % [p.def.id, metres, p.def.height_m])
		assert_true(p.def.habitat.has(a.zones.zone_at(p.at).id), "%s grows where it lives" % p.def.id)
	for f in [a, b, c]:
		f.free()




func test_the_ground_does_not_shift_under_you() -> void :
	var map: = _map(2)
	var terrain: = LandTerrain.new()
	terrain.coast = map.coast_depth
	terrain.zone_depth = map.zone_depth
	terrain.set_seed(CreaturePhase.BIOME_SEED)
	for r in [1.4, 7.0, 27.0, 85.0]:
		terrain.set_radius(r)
		var cell: = terrain.cell()
		assert_true(is_equal_approx(pow(2.0, roundf(log(cell) / log(2.0))), cell), "a power-of-two spacing (%.2f)" % cell)
		var step: = LandTerrain.STEP_CELLS * cell
		assert_true(is_equal_approx(fmod(step * 0.5 / cell + 1000.0, 1.0), 0.0) or is_equal_approx(fmod(LandTerrain.GRID * 0.5, 1.0), 0.0), 
			"re-centering keeps the points on the lattice")
	terrain.free()




func test_the_ground_recenters_once_you_are_well_past() -> void :
	var step: = 100.0
	for x in [0.45, 0.55, 0.7, -0.7]:
		assert_false(LandTerrain.needs_recenter(Vector2(step * x, 0.0), Vector2.ZERO, step), "at %.2f of a step: stays" % x)
	assert_true(LandTerrain.needs_recenter(Vector2(step * 0.8, 0.0), Vector2.ZERO, step), "well past: re-centers")
	assert_true(LandTerrain.needs_recenter(Vector2(0.0, - step * 0.8), Vector2.ZERO, step), "either way")
	assert_eq(LandTerrain.STEP_CELLS % LandTerrain.BIOME_STEP, 0, "the biome samples stay on a lattice fixed in the world")





func test_flesh_cut_loose_falls_away() -> void :
	var root: = (Engine.get_main_loop() as SceneTree).root
	var field: = LandCreatureField.new()
	field.tuning = ContentDB.get_def(&"PhaseDef", &"creature") as CreaturePhaseDef
	root.add_child(field)
	var carcasses: = CarcassField.new()
	carcasses.creatures = field
	root.add_child(carcasses)
	var k: = carcasses.add(ContentDB.get_def(&"CreatureDef", &"mudskipper") as CreatureDef, 100.0, Vector2.ZERO, 0.0)
	var from_body: = k.body.torso().global_transform
	var per_world: = from_body.affine_inverse().basis.get_scale().x
	var link: = k.spacing * CarcassField.LINK_SPACINGS
	var ys: Array[float] = []
	for p in k.flesh:
		ys.append((from_body * p).y)
	var sorted: = ys.duplicate()
	sorted.sort()
	var mid: float = sorted[sorted.size() / 2]

	var flesh: = PackedVector3Array()
	var ids: = PackedInt32Array()
	for i in k.flesh.size():
		if absf(ys[i] - mid) > link / per_world:
			flesh.append(k.flesh[i])
			ids.append(k.flesh_ids[i])
	k.flesh = flesh
	k.flesh_ids = ids
	var held: = _held_afresh(k.flesh, from_body, link, k.spacing / per_world)
	carcasses._drop_loose(k, true)
	assert_true(held < flesh.size(), "the top half is loose (%d of %d held)" % [held, flesh.size()])
	assert_eq(k.flesh.size(), held, "what falls is what joining the points afresh finds")
	assert_eq(k.flesh_ids.size(), k.flesh.size(), "each point keeps its neighbours")
	for p in k.flesh:
		assert_true((from_body * p).y < mid, "only flesh below the cut stays")
	carcasses.free()
	field.free()



static func _held_afresh(flesh: PackedVector3Array, from_body: Transform3D, link: float, step: float) -> int:
	var lowest: = INF
	for p in flesh:
		lowest = minf(lowest, (from_body * p).y)
	var held: = {}
	var queue: Array[int] = []
	for i in flesh.size():
		if (from_body * flesh[i]).y < lowest + step * 1.5:
			held[i] = true
			queue.append(i)
	while not queue.is_empty():
		var i: int = queue.pop_back()
		for j in flesh.size():
			if not held.has(j) and flesh[j].distance_to(flesh[i]) <= link:
				held[j] = true
				queue.append(j)
	return held.size()




func test_the_blur_fades_as_you_grow() -> void :
	var def: = ContentDB.get_def(&"PhaseDef", &"creature") as CreaturePhaseDef
	var at: = func(grams: float) -> float: return LandDof.strength_for(LandScale.to_m(4.0 * def.radius_for_mass(grams)))
	var was: = Settings.depth_of_field
	Settings.depth_of_field = true
	assert_true(float(at.call(20.0)) > 2.5, "a mouse sees a close blur (%.2f)" % float(at.call(20.0)))
	assert_true(float(at.call(300.0)) < float(at.call(20.0)) and float(at.call(3000.0)) < float(at.call(300.0)), "weaker as you grow")
	assert_true(LandDof.shows(float(at.call(3000.0))), "still there at 3 kg")
	assert_false(LandDof.shows(float(at.call(70000.0))), "off at human size")
	assert_false(LandDof.shows(float(at.call(150000.0))), "off for a gorilla")
	Settings.depth_of_field = false
	assert_false(LandDof.shows(float(at.call(20.0))), "the setting turns it off")
	Settings.depth_of_field = was




func test_cpu_shapes_match_godots() -> void :
	var pairs: = [
		[PrimArrays.sphere(1.0, 2.0, 9, 5), _godot_arrays( func() -> PrimitiveMesh:
			var m: = SphereMesh.new();m.radius = 1.0;m.height = 2.0;m.radial_segments = 9;m.rings = 5;return m)], 
		[PrimArrays.sphere(1.0, 1.1, 10, 4, true), _godot_arrays( func() -> PrimitiveMesh:
			var m: = SphereMesh.new();m.radius = 1.0;m.height = 1.1;m.is_hemisphere = true;m.radial_segments = 10;m.rings = 4;return m)], 
		[PrimArrays.cylinder(0.25, 0.75, 2.0, 8, 4), _godot_arrays( func() -> PrimitiveMesh:
			var m: = CylinderMesh.new();m.top_radius = 0.25;m.bottom_radius = 0.75;m.height = 2.0;m.radial_segments = 8;m.rings = 4;return m)], 
		[PrimArrays.capsule(0.3, 1.5, 10, 3), _godot_arrays( func() -> PrimitiveMesh:
			var m: = CapsuleMesh.new();m.radius = 0.3;m.height = 1.5;m.radial_segments = 10;m.rings = 3;return m)], 
	]
	for pair: Array in pairs:
		var mine: Array = pair[0]
		var theirs: Array = pair[1]
		var a: = _bounds(mine[Mesh.ARRAY_VERTEX])
		var b: = _bounds(theirs[Mesh.ARRAY_VERTEX])
		assert_true(a.position.is_equal_approx(b.position) and a.size.is_equal_approx(b.size), "same bounds: %s vs %s" % [a, b])
		assert_eq((mine[Mesh.ARRAY_INDEX] as PackedInt32Array).size() % 3, 0, "whole triangles")
		assert_eq(_facing(mine), _facing(theirs), "triangles face the same way as Godot's")


func _godot_arrays(make: Callable) -> Array:
	var m: PrimitiveMesh = make.call()
	return m.get_mesh_arrays()


func _bounds(verts: PackedVector3Array) -> AABB:
	var box: = AABB(verts[0], Vector3.ZERO)
	for v in verts:
		box = box.expand(v)
	return box



func _facing(arrays: Array) -> int:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var score: = 0
	for t in range(0, idx.size(), 3):
		var n: = (verts[idx[t + 1]] - verts[idx[t]]).cross(verts[idx[t + 2]] - verts[idx[t]])
		if n.length_squared() < 1e-12:
			continue
		score += 1 if n.dot(normals[idx[t]] + normals[idx[t + 1]] + normals[idx[t + 2]]) > 0.0 else -1
	return signi(score)




func test_nothing_hides_you() -> void :
	var flora: = LandFlora.new()
	var terrain: = LandTerrain.new()
	for mat: ShaderMaterial in [flora._material, terrain._plant_material]:
		assert_eq(mat.shader, SeeThrough.FOLIAGE, "drawn with the window")
	SeeThrough.update(Vector3(1.0, 2.0, 3.0), 5.0)
	assert_eq(float(flora._material.get_shader_parameter(&"see_size")), 5.0, "the plants follow it")
	assert_eq(terrain._plant_material.get_shader_parameter(&"see_world"), Vector3(1.0, 2.0, 3.0), "and the undergrowth")
	var solid: Variant = flora._solid.get_shader_parameter(&"see_size")
	assert_true(solid == null or float(solid) == 0.0, "but not the plants you can bite (you'd lose sight of how much is left)")
	SeeThrough.update(Vector3.ZERO, 0.0)
	flora.free()
	terrain.free()
