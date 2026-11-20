@tool
extends McpTestSuite


func suite_name() -> String:
	return "ecosystem"


func _species(id: StringName, lo: float, hi: float, tier: int, weight: float = 1.0) -> CreatureDef:
	var c: = CreatureDef.new()
	c.id = id
	c.size = sqrt(lo * hi)
	c.size_min = lo
	c.size_max = hi
	c.min_tier = tier
	c.spawn_weight = weight
	return c


func _pool() -> Array:
	return [_species(&"small", 1.0, 4.0, 1), _species(&"mid", 6.0, 14.0, 2), _species(&"big", 28.0, 80.0, 3)]


func test_picks_a_species_that_fits_and_sizes_inside_the_overlap() -> void :
	var rng: = RandomNumberGenerator.new()
	rng.seed = 3
	for i in 50:
		var pick: = EcosystemPlanner.pick(_pool(), 8.0, 20.0, false, rng)
		assert_eq((pick.def as CreatureDef).id, &"mid")
		var s: = float(pick.size)
		assert_true(s >= 8.0 - 0.001 and s <= 14.0 + 0.001, "size %f in overlap 8..14" % s)
		assert_false(pick.overgrown)


func test_overgrown_fills_bands_beyond_every_species() -> void :
	var pick: = EcosystemPlanner.pick(_pool(), 168.0, 387.0, true)
	assert_eq((pick.def as CreatureDef).id, &"big", "the largest species is scaled up")
	assert_true(pick.overgrown)
	assert_true(float(pick.size) >= 168.0 and float(pick.size) <= 387.0)
	assert_true(EcosystemPlanner.pick(_pool(), 168.0, 387.0, false).is_empty(), "no overgrowing for prey")


func test_overgrown_mixes_the_largest_species() -> void :
	var pool: = [_species(&"tiny", 1.0, 3.0, 1), _species(&"grazer", 9.0, 24.0, 3), _species(&"hunter", 28.0, 80.0, 3)]
	var rng: = RandomNumberGenerator.new()
	rng.seed = 5
	var seen: = {}
	for i in 100:
		seen[(EcosystemPlanner.pick(pool, 200.0, 400.0, true, rng).def as CreatureDef).id] = true
	assert_true(seen.has(&"grazer") and seen.has(&"hunter"), "both big species get overgrown")
	assert_false(seen.has(&"tiny"), "small species don't")


func test_weights_bias_the_choice() -> void :
	var pool: = [_species(&"common", 1.0, 10.0, 1, 9.0), _species(&"rare", 1.0, 10.0, 1, 1.0)]
	var rng: = RandomNumberGenerator.new()
	rng.seed = 11
	var common: = 0
	for i in 500:
		if (EcosystemPlanner.pick(pool, 2.0, 5.0, false, rng).def as CreatureDef).id == &"common":
			common += 1
	assert_true(common > 400 and common < 490, "≈90%% common, got %d/500" % common)


func test_plane_pool_respects_tiers() -> void :
	assert_eq(EcosystemPlanner.plane_pool(_pool(), 1).size(), 1)
	assert_eq(EcosystemPlanner.plane_pool(_pool(), 3).size(), 3)


func test_band_of() -> void :
	var bands: = {&"prey": Vector2(0.15, 0.75), &"threat": Vector2(1.3, 3.0)}
	assert_eq(EcosystemPlanner.band_of(0.5, bands), &"prey")
	assert_eq(EcosystemPlanner.band_of(2.0, bands), &"threat")
	assert_eq(EcosystemPlanner.band_of(1.0, bands), &"")


func test_size_scaled_rewards() -> void :
	var c: = _species(&"amoeba", 28.0, 80.0, 3)
	c.size = 45.0
	c.dna = 10.0
	assert_true(c.biomass_value(90.0) > c.biomass_value(), "bigger individuals are worth more")
	assert_eq(c.dna_value(45.0), 10.0)
	assert_eq(c.dna_value(180.0), 10.0, "kill DNA is flat (GDD §14.2): discoveries reward variety, not farming")
	assert_true(is_equal_approx(c.max_hp(90.0), 2.0 * c.max_hp()))
