@tool
extends McpTestSuite




const TUNING: = "res://content/global/phases/creature.tres"


func suite_name() -> String:
	return "land_world"


func _near(actual: float, expected: float, tolerance: float, msg: String) -> void :
	assert_true(absf(actual - expected) <= tolerance, "%s (got %.4f, expected %.4f)" % [msg, actual, expected])


func test_a_day_on_the_wall_clock() -> void :
	var day: = TimeOfDay.new(600.0, 60.0, 180.0, 60.0, 1000.0)
	_near(day.length(), 900.0, 0.001, "15 minutes from morning to morning")
	assert_eq(day.part_at(1000.0 + 10.0), TimeOfDay.Part.DAY, "it begins in the morning")
	_near(day.daylight_at(1000.0 + 300.0), 1.0, 0.0001, "full light by day")
	assert_eq(day.part_at(1000.0 + 630.0), TimeOfDay.Part.DUSK)
	_near(day.daylight_at(1000.0 + 630.0), 0.5, 0.0001, "half light halfway through dusk")
	assert_eq(day.part_at(1000.0 + 700.0), TimeOfDay.Part.NIGHT)
	_near(day.daylight_at(1000.0 + 700.0), 0.0, 0.0001, "dark at night")
	assert_eq(day.part_at(1000.0 + 870.0), TimeOfDay.Part.DAWN)
	assert_eq(day.part_at(1000.0 + 900.0 * 7.0 + 5.0), TimeOfDay.Part.DAY, "it keeps going, day after day")
	_near(day.average_daylight(), (600.0 + 60.0) / 900.0, 0.0001, "a day's light: the day plus half of dusk and dawn")
	_near(day.daylight_between(1000.0, 1000.0 + 900.0 * 3.0), day.average_daylight(), 0.002, "three whole days average out")
	_near(day.daylight_between(1000.0 + 650.0, 1000.0 + 800.0), 0.0, 0.03, "a stretch of night is dark")


func test_night_costs_sight_until_your_eyes_adapt() -> void :
	var tuning: CreaturePhaseDef = load(TUNING)
	assert_eq(CreaturePhase.sight_loss(TimeOfDay.Part.DAY, 0, tuning), 0, "the day costs nothing")
	assert_eq(CreaturePhase.sight_loss(TimeOfDay.Part.DUSK, 0, tuning), tuning.dusk_sight_loss, "dusk: one step down the ladder")
	assert_eq(CreaturePhase.sight_loss(TimeOfDay.Part.NIGHT, 0, tuning), tuning.night_sight_loss, "night: two steps")
	assert_eq(CreaturePhase.sight_loss(TimeOfDay.Part.NIGHT, 1, tuning), tuning.night_sight_loss - 1, "Eyes at level 3, or the Tapetum, win one back")
	assert_eq(CreaturePhase.sight_loss(TimeOfDay.Part.NIGHT, 2, tuning), 0, "with both, nights are clear")
	var slowdown: StatDef = load("res://content/creature/stats/night_slowdown.tres")
	_near(slowdown.base_value, 0.15, 0.0001, "cold blood: 15% slower in the dark")


func test_sunlight_works_by_day() -> void :
	var algae: PartDef = load("res://content/creature/parts/algae_skin.tres")
	var gen: GeneratorEffect = null
	for e in algae.effects:
		if e is GeneratorEffect:
			gen = e
	assert_true(gen != null and gen.needs_light, "Algae Skin needs light")
	var rates: = {&"biomass": 100.0}
	_near(float(gen.by_light(rates, 1.0)[&"biomass"]), 100.0, 0.001, "full rate by day")
	_near(float(gen.by_light(rates, 0.0)[&"biomass"]), 0.0, 0.001, "nothing at night")
	_near(float(gen.by_light(rates, 0.6)[&"biomass"]), 60.0, 0.001, "the day's share while away")
	var nucleus: PartDef = load("res://content/micro/parts/nucleus.tres")
	for e in nucleus.effects:
		if e is GeneratorEffect:
			_near(float((e as GeneratorEffect).by_light(rates, 0.0)[&"biomass"]), 100.0, 0.001, "other generators ignore the dark")
	var skin: MutationDef = load("res://content/micro/mutations/photosynthetic_skin.tres")
	var lit: = false
	for e in skin.effects:
		if e is GeneratorEffect:
			lit = (e as GeneratorEffect).needs_light
	assert_true(lit, "Photosynthetic Skin is sunlight too (the tide pool has no night, so it's unchanged there)")
	assert_eq(GameState.get_phase_value_or(&"no_such_value", 1.0), 1.0, "a stage without a day reads as full light")


func test_hills_are_what_feet_stand_on() -> void :
	var terrain: = LandTerrain.new()
	var tier: CreatureTierDef = load("res://content/creature/tiers/t1_tetrapod.tres")
	terrain.configure(tier, null, 1.0)
	terrain.set_radius(1.0)
	var a: = terrain.height_at(Vector2(12.5, -40.0))
	_near(terrain.height_at(Vector2(12.5, -40.0)), a, 0.0, "the same place is always the same height")
	var lowest: = INF
	var highest: = - INF
	for i in 200:
		var h: = terrain.height_at(Vector2(i * 7.3, - i * 3.1))
		lowest = minf(lowest, h)
		highest = maxf(highest, h)
	assert_true(lowest >= 0.0 and highest <= terrain.hill_height + 0.0001, "inland the hills stay between the waterline and their height")
	assert_true(highest - lowest > terrain.hill_height * 0.3, "and they're hills, not a flat plane (%.2f..%.2f)" % [lowest, highest])
	terrain.shore_z = 10.0
	terrain.shore_run = 6.0
	terrain.shore_depth = 2.0
	assert_true(terrain.height_at(Vector2(0.0, 30.0)) < -1.0, "past the shore the beach slopes under the sea")
	_near(terrain.height_at(Vector2(3.0, 10.0)), 0.0, 0.0001, "the waterline is at the shore")
	assert_true(terrain.normal_at(Vector2(5.0, -20.0)).y > 0.5, "hills are gentle")
	terrain.follow(Vector2(3.0, -2.0), true)
	var mesh: = (terrain.get_child(0) as MeshInstance3D).mesh as ArrayMesh
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var worst: = 0.0
	for i in range(0, verts.size(), 97):
		var v: = verts[i]
		worst = maxf(worst, absf(v.y - terrain.height_at(Vector2(v.x, v.z))))
	_near(worst, 0.0, 0.0001, "the ground you see is the ground you stand on")
	var rig: = LegRig.new()
	rig.ground = terrain.height_at
	_near(rig._ground_y(Vector3(4.0, 9.0, -6.0), 0.0), terrain.height_at(Vector2(4.0, -6.0)), 0.0001, "feet plant on the hill under them")
	rig.free()
	var food: = FoodField.new()
	food.height_at = terrain.height_at
	_near(food._ground(Vector2(4.0, -6.0)), terrain.height_at(Vector2(4.0, -6.0)), 0.0001, "food lies on the ground")
	food.free()
	terrain.free()


func test_the_land_has_zones_and_starts_on_the_beach() -> void :
	var zones: = ContentDB.for_phase(&"ZoneDef", &"creature")
	var ids: = zones.map( func(z: ZoneDef) -> StringName: return z.id)
	for id in [&"shoreline", &"fern_thicket", &"highland_scrub", &"tar_pits"]:
		assert_true(ids.has(id), "%s exists" % id)
	assert_false(ContentDB.for_phase(&"ZoneDef", &"micro").any( func(z: ZoneDef) -> bool: return ContentDB.phase_of(z) == &"creature"), 
		"the tide pool keeps to its own zones")
	var tier: CreatureTierDef = load("res://content/creature/tiers/t1_tetrapod.tres")
	var map: = LandMap.new(CreaturePhase.BIOME_SEED, zones, tier.index, 5.0)
	assert_eq(map.zones.filter(map.is_open_zone).size(), 2, "T1 opens the Shoreline and the Fern Thicket")
	assert_true(map.is_in(Vector2.ZERO, &"shoreline"), "you crawl ashore onto a beach")
	var terrain: = LandTerrain.new()
	terrain.zones = map
	assert_true(terrain.tint_at(Vector2.ZERO).is_equal_approx(map.zone_at(Vector2.ZERO).floor_tint)\
	or terrain.tint_at(Vector2.ZERO).r > 0.5, "the beach is sand-colored")
	terrain.free()


func test_the_land_tiers_grow_the_body_budget() -> void :
	var t1: CreatureTierDef = load("res://content/creature/tiers/t1_tetrapod.tres")
	var t2: CreatureTierDef = load("res://content/creature/tiers/t2_amphibian.tres")
	var tuning: CreaturePhaseDef = load(TUNING)
	assert_true(t1.size_gate <= tuning.mass_start_g, "T1 is where you begin")
	_near(t2.size_gate, 250.0, 0.001, "T2 at 250 g")
	assert_true(t2.complexity > t1.complexity and t2.organ_slots > t1.organ_slots, "a bigger body carries more")
	assert_eq([t1.complexity, t1.organ_slots, t2.complexity, t2.organ_slots], [20, 4, 26, 5], "§5.4")
	var micro_tiers: = ContentDB.for_phase(&"TierDef", &"micro")
	assert_false(micro_tiers.has(t1), "the tide pool keeps to its own tiers")
	assert_true((t2.undergrowth.get(&"fern_thicket", {}) as Dictionary).get("fern", 0.0)\
	> (t1.undergrowth.get(&"fern_thicket", {}) as Dictionary).get("fern", 0.0), "the Thicket is dense from T2")


func test_land_plants_stand_and_feed_you_around_their_base() -> void :
	for id in [&"horsetail", &"tree_fern", &"cycad"]:
		var plant: PlantDef = load("res://content/creature/plants/%s.tres" % id)
		assert_true(LandPlants.is_land(plant.form), "%s stands up" % id)
		var rng: = RandomNumberGenerator.new()
		rng.seed = 7
		var shape: = LandPlants.shape(plant, rng)
		var mesh: = shape.mesh as ArrayMesh
		assert_true(mesh != null and mesh.get_surface_count() == 1, "%s has a mesh" % id)
		var top: = mesh.get_aabb().end.y
		assert_true(top > 0.3 and top < 1.4, "%s stands about its height tall (%.2f)" % [id, top])
		assert_eq((shape.leaves as Array).size(), plant.leaves, "%s's food lies around it" % id)
		for leaf: Array in shape.leaves:
			var d: = (leaf[0] as Vector2).length()
			assert_true(d > 0.1 and d < 0.6, "%s's leaves lie within reach of its base" % id)
		assert_true(plant.seed_pod != null and plant.seed_pod.dna > 0.0, "%s has a DNA cone or spores" % id)
	var mushroom: FoodDef = load("res://content/creature/foods/mushroom.tres")
	assert_true(mushroom.night_glow > 0.0 and mushroom.has_tag(&"plankton"), "mushrooms glow at night, and every diet eats them")
