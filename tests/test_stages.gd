@tool
extends McpTestSuite



func suite_name() -> String:
	return "stages"


func test_legacy_merge_keeps_newest_and_records_the_stage() -> void :
	var legacy: = Legacy.merge({}, {&"diet": {"value": "carnivore", "label": "Carnivore"}, 
		&"colony_bond": {"value": 8, "label": "8 daughter cells"}}, &"micro")
	assert_eq(Legacy.value(legacy, &"diet"), "carnivore")
	assert_eq(Legacy.label(legacy, &"colony_bond"), "8 daughter cells")
	assert_eq(Legacy.from_phase(legacy, &"micro"), ["diet", "colony_bond"] as Array[String], "first-recorded order")

	var later: = Legacy.merge(legacy, {&"diet": {"value": "omnivore", "label": "Omnivore"}}, &"creature")
	assert_eq(Legacy.value(later, &"diet"), "omnivore")
	assert_eq(Legacy.from_phase(later, &"micro"), ["colony_bond"] as Array[String])
	assert_eq(Legacy.value(legacy, &"diet"), "carnivore", "merge doesn't modify its input")
	assert_eq(Legacy.value(later, &"missing", 3), 3, "default for unknown traits")


func test_legacy_survives_json() -> void :
	var legacy: = Legacy.merge({}, {&"diet": "carnivore", &"colony_bond": 8, 
		&"hue": {"value": {"shift": 0.25, "colors": ["ff00ff"]}, "label": "Magenta"}}, &"micro")
	var round_trip: Dictionary = SaveCodec.decode(SaveCodec.encode({"legacy": legacy})).legacy
	assert_eq(Legacy.label(round_trip, &"hue"), "Magenta")
	assert_eq(Legacy.from_phase(round_trip, &"micro"), ["diet", "colony_bond", "hue"] as Array[String], 
		"the stage's order survives a save, whose keys are sorted")
	assert_true(is_equal_approx(float((Legacy.value(round_trip, &"hue") as Dictionary).shift), 0.25))


func test_exit_requirements_and_labels() -> void :
	var def: = PhaseDef.new()
	assert_false(def.exit_ready(DictGameContext.new()), "no requirements = can't complete")
	var size: = PhaseValueAtLeast.new()
	size.key = &"size"
	size.amount = 500.0
	size.label = "Reach Size 500"
	var loco: = PartLevelAtLeast.new()
	loco.any_of = [&"flagellum", &"cilia"]
	loco.level = 3
	def.exit_requirements = [size, loco]
	var ctx: = DictGameContext.new()
	ctx.phase_values[&"size"] = 600.0
	ctx.part_levels[&"cilia"] = 2
	assert_false(def.exit_ready(ctx))
	assert_true(is_equal_approx(loco.progress(ctx), 2.0 / 3.0))
	ctx.part_levels[&"flagellum"] = 3
	assert_true(def.exit_ready(ctx))
	assert_eq(size.text(), "Reach Size 500", "label wins")
	assert_eq(loco.text(), "Flagellum or Cilia at level 3", "describe() when unlabelled")


func test_ability_cooldown_stacks_stats() -> void :
	var def: = AbilityDef.new()
	def.cooldown = 12.0
	def.cooldown_stats = [&"ability_cooldown_mult", &"toxin_cooldown_mult"]
	var stats: = {&"ability_cooldown_mult": 0.5, &"toxin_cooldown_mult": 0.8}
	assert_true(is_equal_approx(def.cooldown_for( func(s: StringName) -> float: return stats[s]), 4.8))


func test_every_stage_ability_has_a_behavior() -> void :
	for def: AbilityDef in ContentDB.get_all(&"AbilityDef"):
		assert_true(def.behavior != null, "%s has a behavior" % def.id)
		var b: Variant = def.behavior.new()
		assert_true(b is AbilityBehavior, "%s's behavior extends AbilityBehavior" % def.id)
		assert_true(InputMap.has_action(def.input_action), "%s's key (%s) exists" % [def.id, def.input_action])


func test_content_belongs_to_its_stage() -> void :
	var dash: = ContentDB.get_def(&"AbilityDef", &"dash")
	assert_eq(ContentDB.phase_of(dash), &"micro")
	assert_eq(ContentDB.phase_of(ContentDB.get_def(&"ResourceDef", &"biomass")), &"", "currencies are shared")
	assert_true(ContentDB.for_phase(&"AbilityDef", &"micro").has(dash))
	assert_false(ContentDB.for_phase(&"AbilityDef", &"creature").has(dash), "another stage doesn't see it")
	assert_true(ContentDB.for_phase(&"ResourceDef", &"creature").size() > 0, "but does see shared content")


func test_micro_stage_completes_into_the_next() -> void :
	var micro: = ContentDB.get_def(&"PhaseDef", &"micro") as PhaseDef
	assert_eq(micro.next_phase, &"creature")
	assert_false(micro.exit_requirements.is_empty(), "Emergence has requirements")
	for c in micro.exit_requirements:
		assert_false(c.text().is_empty(), "every requirement reads well")
	assert_true(ContentDB.get_def(&"FeatureDef", micro.exit_feature) != null, "the checklist's feature exists")


func test_creature_stage_follows_and_is_kept_out_of_releases() -> void :
	var creature: = ContentDB.get_def(&"PhaseDef", &"creature") as CreaturePhaseDef
	assert_true(creature != null, "the Creature stage exists")
	assert_true(ResourceLoader.exists(creature.scene_path), "with its scene")
	assert_true(creature.hud_script != null, "and its own HUD")
	assert_false(creature.debug_only, "released as an alpha in 0.9.0 (the user, 2026-10-29)")
	assert_false(creature.arrival_notice.is_empty(), "behind a notice that it's an early alpha, with bugs and rough balance")
	assert_true(is_equal_approx(creature.heritage_strength, 0.5), "Adaptations carry at half strength")
	assert_eq(ContentDB.playable_phase(&"creature"), creature, "playable in a release too")
	assert_eq(ContentDB.playable_phase(&"tribe"), null, "the stage after isn't built: Awakening leads to a sandbox")
	assert_eq(ContentDB.phase_of(ContentDB.get_def(&"FoodDef", &"mushroom")), &"creature")


func test_currencies_carry_across_stages() -> void :
	for id in [&"biomass", &"dna"]:
		var res: = ContentDB.get_def(&"ResourceDef", id) as ResourceDef
		assert_eq(res.scope, ResourceDef.Scope.GLOBAL, "%s carries into the next stage (it isn't archived)" % id)
