@tool
extends McpTestSuite



func suite_name() -> String:
	return "colony"


func test_colony_rate_matches_the_gdd() -> void :

	var r: = ColonyMath.rate(3, 100.0, 2.0, 1.5, 1.2, 1.1)
	assert_true(is_equal_approx(r, 3.0 * 2.0 * 1000.0 * 1.2 * 1.1), "got %f" % r)
	assert_eq(ColonyMath.rate(0, 100.0, 2.0, 1.5), 0.0)


func test_symbiosis_shares_eating_bonuses() -> void :
	assert_true(is_equal_approx(ColonyMath.symbiosis_factor(0.0, 3.0), 1.0), "no share, no bonus")
	assert_true(is_equal_approx(ColonyMath.symbiosis_factor(0.3, 3.0), 1.6))
	assert_true(is_equal_approx(ColonyMath.symbiosis_factor(0.5, 0.8), 1.0), "never below 1")


func test_bud_cost_grows() -> void :
	assert_true(is_equal_approx(ColonyMath.bud_cost(0, 100000.0, 1.6), 100000.0))
	assert_true(is_equal_approx(ColonyMath.bud_cost(2, 100000.0, 1.6), 256000.0))


func test_colony_is_an_offline_source() -> void :

	var rate: = ColonyMath.rate(8, 300.0, 2.0, 1.5)
	var report: = OfflineCalculator.compute([{"id": &"colony", "rates": {&"biomass": rate}}], 3600.0, 12.0 * 3600.0)
	assert_true(is_equal_approx(float(report.gains[&"biomass"]), rate * 3600.0))


func test_legacy_traits() -> void :
	var t: = MicroLegacy.compute({"diet": "Carnivore", "hunted": 6000.0, "grazed": 4000.0, 
		"flagellum": 2, "cilia": 4, "colony": 8, "hue": 0.0, 
		"colors": [Color(0.1, 0.4, 0.4), Color(0.55, 1.0, 0.85), Color(0.4, 1.0, 0.9)]})
	assert_eq((t.diet as Dictionary).value, "carnivore")
	assert_eq((t.temperament as Dictionary).value, "predatory")
	assert_eq((t.locomotion as Dictionary).value, "agile")
	assert_eq((t.colony_bond as Dictionary).value, 8)
	assert_eq((t.hue as Dictionary).label, "Teal")
	assert_eq(((t.hue as Dictionary).value as Dictionary).colors.size(), 3)


func test_legacy_defaults() -> void :
	var t: = MicroLegacy.compute({"diet": "Undetermined", "hunted": 100.0, "grazed": 9000.0})
	assert_eq((t.diet as Dictionary).value, "omnivore", "no mouth counts as omnivore (GDD §8.5)")
	assert_eq((t.temperament as Dictionary).value, "peaceful")
	assert_eq((t.locomotion as Dictionary).value, "drifter")
	var balanced: = MicroLegacy.compute({"hunted": 3000.0, "grazed": 7000.0, "flagellum": 3, "cilia": 3})
	assert_eq((balanced.temperament as Dictionary).value, "balanced")
	assert_eq((balanced.locomotion as Dictionary).value, "swift", "ties go to the Flagellum")

	var old: = MicroLegacy.compute({"hunts": 900.0, "meals": 10000.0})
	assert_eq((old.temperament as Dictionary).value, "predatory")


func test_vents_can_be_found_and_sampled() -> void :
	var zones: = ZoneMap.new(BiomeField.new(4000.0, 1337), ContentDB.for_phase(&"ZoneDef", &"micro"), 4)
	var p: = zones.nearest_point(Vector2.ZERO, &"thermal_vents", 4000.0, 100.0)
	assert_true(p != Vector2.INF, "there are vents within a tile")
	assert_true(zones.is_in(p, &"thermal_vents"))
	var inside: = zones.sample_in_zone(p, 0.0, 30.0, &"thermal_vents", 40)
	assert_true(inside == Vector2.INF or zones.is_in(inside, &"thermal_vents"), "samples land in the zone")
	var early: = ZoneMap.new(BiomeField.new(4000.0, 1337), ContentDB.for_phase(&"ZoneDef", &"micro"), 3)
	assert_eq(early.nearest_point(Vector2.ZERO, &"thermal_vents", 4000.0, 100.0), Vector2.INF, "no vents before tier 4")


func test_apex_never_fills_bands() -> void :
	var all: = ContentDB.for_phase(&"CreatureDef", &"micro")
	var plane: = EcosystemPlanner.plane_pool(all, 5)
	var apex: = EcosystemPlanner.apex_pool(all, 5)
	var leviathan: = ContentDB.get_def(&"CreatureDef", &"vent_leviathan") as CreatureDef
	assert_false(plane.has(leviathan), "bands never pick the Leviathan")
	assert_true(apex.has(leviathan))
	assert_true(EcosystemPlanner.apex_pool(all, 3).is_empty(), "no apex before tier 4")

	var pick: = EcosystemPlanner.pick(plane, 40000.0, 90000.0, true)
	assert_false(pick.is_empty(), "the largest species still get overgrown")


func test_leviathan_is_a_fight() -> void :
	var lev: = ContentDB.get_def(&"CreatureDef", &"vent_leviathan") as CreatureDef
	assert_true(lev.apex_size_ratio > 1.0 / MicroRules.ENGULF_RATIO, "it spawns too big to engulf")
	assert_true(lev.lunge_windup > 0.0, "its lunge is telegraphed")
	assert_true(lev.lunge_reach(1.0) > 2.0, "the lunge carries")
	assert_eq(lev.home_zone, &"thermal_vents")
	var hydra: = ContentDB.get_def(&"CreatureDef", &"hydra_polyp") as CreatureDef
	assert_eq(hydra.role, CreatureDef.Role.HAZARD)
	assert_true(hydra.sting_reach > 1.0, "the Hydra stings beyond its body")
