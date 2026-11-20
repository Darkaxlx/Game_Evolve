@tool
extends McpTestSuite


func suite_name() -> String:
	return "micro_rules"


func test_engulf_threshold() -> void :
	assert_true(MicroRules.can_engulf(10.0, 7.9), "below 0.8× is food")
	assert_false(MicroRules.can_engulf(10.0, 8.0), "0.8× exactly is not")


func test_relations_are_symmetric() -> void :
	assert_eq(MicroRules.relation(10.0, 5.0), MicroRules.Relation.CAN_ENGULF)
	assert_eq(MicroRules.relation(5.0, 10.0), MicroRules.Relation.ENGULFED_BY)
	assert_eq(MicroRules.relation(10.0, 9.0), MicroRules.Relation.EVEN)
	assert_eq(MicroRules.relation(9.0, 10.0), MicroRules.Relation.EVEN)


func test_gdd_danger_bands() -> void :

	assert_eq(MicroRules.relation(7.0, 9.0), MicroRules.Relation.ENGULFED_BY)
	assert_eq(MicroRules.relation(8.0, 9.0), MicroRules.Relation.EVEN)
	assert_eq(MicroRules.relation(11.3, 9.0), MicroRules.Relation.CAN_ENGULF)


func test_radius_for_size() -> void :
	assert_true(is_equal_approx(MicroRules.radius_for_size(1.0), 0.5))
	assert_true(is_equal_approx(MicroRules.radius_for_size(25.0), 2.5))


func _zones() -> Array:
	var shallows: = ZoneDef.new()
	shallows.id = &"shallows"
	shallows.range_min = 0.0
	shallows.range_max = 0.45
	shallows.predator_mult = 0.25
	var mat: = ZoneDef.new()
	mat.id = &"algae_mat"
	mat.range_min = 0.45
	mat.range_max = 0.8
	mat.plant_mult = 2.0
	var vents: = ZoneDef.new()
	vents.id = &"vents"
	vents.range_min = 0.8
	vents.range_max = 1.0
	vents.min_tier = 4
	return [vents, mat, shallows]


func test_biome_field_is_seamless_and_normalized() -> void :
	var field: = BiomeField.new(200.0, 42, 64)
	var lo: = 1.0
	var hi: = 0.0
	for i in 200:
		var p: = Vector2(randf_range(-5000, 5000), randf_range(-5000, 5000))
		var v: = field.sample(p)
		lo = minf(lo, v)
		hi = maxf(hi, v)
		assert_true(absf(v - field.sample(p + Vector2(200.0, -400.0))) < 0.0001, "repeats every tile")
	assert_true(lo >= 0.0 and hi <= 1.0, "values stay in 0..1")
	assert_gt(hi - lo, 0.5, "values use most of the range (normalized)")


func test_zone_map_tier_filter_falls_back_to_nearest() -> void :
	var field: = BiomeField.new(300.0, 7, 64)
	var early: = ZoneMap.new(field, _zones(), 2)
	var late: = ZoneMap.new(field, _zones(), 4)
	assert_eq(early.zones.size(), 2, "vents need tier 4")
	var saw_vents: = false
	for i in 400:
		var p: = Vector2(i * 7.3, i * -3.1)
		var v: = late.value_at(p)
		var z_late: = late.zone_at(p)
		var z_early: = early.zone_at(p)
		assert_true(z_early != null and z_late != null, "every point has a zone")
		if v >= 0.8:
			saw_vents = true
			assert_eq(z_late.id, &"vents")
			assert_eq(z_early.id, &"algae_mat", "locked vents fall back to the nearest zone")
		elif v < 0.45:
			assert_eq(z_early.id, &"shallows")
	assert_true(saw_vents, "the sample walk crossed a vents patch")


func test_floating_origin_offset_keeps_world_positions() -> void :
	var field: = BiomeField.new(300.0, 7, 64)
	var a: = ZoneMap.new(field, _zones(), 2)
	var b: = ZoneMap.new(field, _zones(), 2)
	b.offset_x = 2048.0
	b.offset_y = -4096.0
	var world: = Vector2(2100.0, -4000.0)
	assert_true(is_equal_approx(a.value_at(world), b.value_at(world - Vector2(2048.0, -4096.0))), 
		"the same world point reads the same value after an origin shift")


func test_zone_weights() -> void :
	var map: = ZoneMap.new(null, _zones(), 2)
	assert_eq(map.max_weight(&"plant"), 2.0)
	assert_eq(map.max_weight(&"predator"), 1.0)


func test_sampled_points_favor_weighted_zones() -> void :
	var field: = BiomeField.new(300.0, 7, 64)
	var map: = ZoneMap.new(field, _zones(), 2)
	var rng: = RandomNumberGenerator.new()
	rng.seed = 7
	var in_mat: = 0
	var plain: = 0
	for i in 400:
		var p: = map.sample_point(Vector2.ZERO, 10.0, 400.0, &"plant", rng)
		var d: = p.length()
		assert_true(d >= 9.9 and d <= 400.1, "inside the annulus")
		if map.zone_at(p).id == &"algae_mat":
			in_mat += 1
		var q: = Vector2.from_angle(rng.randf() * TAU) * sqrt(lerpf(100.0, 160000.0, rng.randf()))
		if map.zone_at(q).id == &"algae_mat":
			plain += 1
	assert_gt(in_mat, plain, "plants favour the algae mat (%d vs %d unbiased)" % [in_mat, plain])
