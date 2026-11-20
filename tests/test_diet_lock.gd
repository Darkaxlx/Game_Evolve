@tool
extends McpTestSuite





func suite_name() -> String:
	return "diet_lock"


func _part(id: StringName) -> PartDef:
	return ContentDB.get_def(&"PartDef", id) as PartDef


func test_only_your_diets_mouths_are_offered() -> void :
	var phase: = track(CreaturePhase.new()) as CreaturePhase
	var beak: = _part(&"grinding_beak")
	var jaw: = _part(&"fanged_jaw")
	var snout: = _part(&"tusked_snout")
	var horns: = _part(&"horns")
	for p in [beak, jaw, snout, horns]:
		assert_true(phase.allows_part(p), "before it's set, every mouth (%s)" % p.id)
	phase.diet_lock = Diet.CARNIVORE
	assert_true(phase.allows_part(jaw), "a carnivore keeps its jaw")
	assert_false(phase.allows_part(beak), "no beak")
	assert_false(phase.allows_part(snout), "no snout either")
	assert_true(phase.allows_part(horns), "parts that aren't mouths are for anyone")
	phase.diet_lock = Diet.HERBIVORE
	assert_true(phase.allows_part(beak))
	assert_false(phase.allows_part(jaw))
	phase.diet_lock = Diet.OMNIVORE
	for p in [beak, jaw, snout]:
		assert_true(phase.allows_part(p), "an omnivore wears any mouth and stays one (%s)" % p.id)



func test_each_diet_has_its_own_genes() -> void :
	var by_diet: = {}
	for up: UpgradeDef in ContentDB.for_phase(&"UpgradeDef", &"creature"):
		var flag: = up.reveal_when as FlagSet
		if flag == null or not String(flag.flag).begins_with("diet:"):
			continue
		var d: = String(flag.flag).trim_prefix("diet:")
		by_diet[d] = int(by_diet.get(d, 0)) + 1
		assert_eq(up.category, StringName("gene_" + d), "%s is in its diet's Genome section" % up.id)
		assert_eq(up.cost_resource, &"dna", "%s costs DNA" % up.id)
		for e in up.effects:
			var stat: = (e as StatModifierEffect).stat
			assert_true(ContentDB.get_def(&"StatDef", stat) != null, "%s changes a real stat (%s)" % [up.id, stat])
			if ContentDB.get_def(&"StatDef", stat).base_value == 0.0:
				assert_eq((e as StatModifierEffect).op, StatModifierEffect.Op.FLAT, "%s adds to a stat that starts at 0" % up.id)
	for d in ["carnivore", "herbivore", "omnivore"]:
		assert_eq(int(by_diet.get(d, 0)), 4, "four %s genes" % d)


func test_cud_and_a_mixed_diet() -> void :
	var phase: = track(CreaturePhase.new()) as CreaturePhase
	Stats.set_source(&"test:diet_genes", [{"stat": &"cud_share", "op": StatModifierEffect.Op.FLAT, "value": 0.3}, 
		{"stat": &"opportunist_bonus", "op": StatModifierEffect.Op.FLAT, "value": 0.2}])
	assert_eq(phase._after_meal(&"meat", 100.0), 100.0, "meat alone: no bonus")
	assert_true(is_equal_approx(phase._after_meal(&"plant", 100.0), 120.0), "meat and plants within a minute: +20%")
	assert_true(is_equal_approx(phase._cud, 30.0), "and 30% of the plant meal is still being chewed")
	Stats.remove_source(&"test:diet_genes")



func test_a_grove_grows_and_feeds_the_nest() -> void :
	var grove: = track(Grove.new()) as Grove
	grove.def = ContentDB.get_def(&"PhaseDef", &"creature") as CreaturePhaseDef
	var mass: = 1000.0
	assert_gt(grove.def.grove_cost(mass, 1), grove.def.grove_cost(mass, 0), "each tree costs more")
	assert_eq(grove.cap(), grove.def.grove_cap, "four trees, until Wider Grove")
	var now: = Time.get_unix_time_from_system()
	grove.trees.assign([now - 10.0, now + 100.0])
	assert_eq(grove.grown(), 1, "one bears, one is growing")
	assert_true(absf(grove.next_grown_in() - 100.0) < 2.0, "the next in about 100 s")
	assert_true(grove.rate_each(mass) > 0.0, "a grown tree feeds the nest")
	var saved: = grove.to_save()
	grove.trees.clear()
	grove.from_save(saved)
	assert_eq(grove.trees.size(), 2, "saved and loaded")

	var before: = Economy.get_amount(&"biomass")
	var paid: = grove.catch_up(mass, now - 20.0)
	assert_true(paid > 0.0 and Economy.get_amount(&"biomass") > before, "it paid for the 10 s since it grew")
	Economy.spend({&"biomass": paid}, &"debug")



func test_standing_on_a_dig_spot_digs_it_up() -> void :
	var digs: = track(DigField.new()) as DigField
	var player: = track(Organism.new()) as Organism
	player.radius = 1.0
	digs.player = player
	(Engine.get_main_loop() as SceneTree).root.add_child(digs)
	digs.active = true
	var spot: = digs.spawn_near(Vector2.ZERO)
	assert_eq(digs.count(), 1)
	var found: = []
	digs.dug.connect( func(at: Vector2) -> void : found.append(at))
	player.set_plane_position(spot)
	digs._process(DigField.DIG_SECONDS * 0.5)
	assert_true(found.is_empty(), "not dug yet")
	digs.dig_speed = 2.0
	digs._process(DigField.DIG_SECONDS * 0.3)
	assert_eq(found.size(), 1, "Digging Claws finish it sooner")
	assert_eq(digs.count(), 0, "and it's gone")
	digs.spawn_near(Vector2.ZERO)
	digs.active = false
	assert_eq(digs.count(), 0, "no digging for any other diet")



func test_parts_to_find_in_every_tier_and_diet() -> void :
	var ctx: = DictGameContext.new()
	var found_at: = func(id: StringName, grams: float, diet: String) -> bool:
		ctx.phase_values = {&"size": grams}
		ctx.flags = {StringName("diet:" + diet): true} if diet != "" else {}
		return (_part(id).find_when as ConditionDef).is_met(ctx)
	for tier_find: Array in [[&"webbed_feet", 600.0], [&"sail", 5000.0], [&"tail_club", 40000.0]]:
		assert_false(found_at.call(tier_find[0], tier_find[1] * 0.5, ""), "%s: not yet" % tier_find[0])
		assert_true(found_at.call(tier_find[0], tier_find[1], ""), "%s: in a later Tier's skeletons" % tier_find[0])
	assert_true(found_at.call(&"shearing_teeth", 1000.0, "carnivore"), "a carnivore finds Shearing Teeth")
	assert_false(found_at.call(&"shearing_teeth", 1000.0, "herbivore"), "nobody else does")
	assert_true(found_at.call(&"grinding_molars", 1000.0, "herbivore"))
	assert_true(found_at.call(&"digging_snout", 1000.0, "omnivore"))
	assert_false(found_at.call(&"digging_snout", 1000.0, "carnivore"))
	var phase: = track(CreaturePhase.new()) as CreaturePhase
	phase.diet_lock = Diet.HERBIVORE
	assert_true(phase.allows_part(_part(&"grinding_molars")), "a herbivore can wear its molars")
	assert_false(phase.allows_part(_part(&"shearing_teeth")))



func test_a_quarry_is_wildlife() -> void :
	var events: = track(LandEvents.new()) as LandEvents
	for t in range(1, 5):
		events.tier = t
		for def in events._quarry_species():
			assert_false(def.nesting, "T%d: %s isn't a nesting species" % [t, def.id])
			assert_eq(def.role, CreatureDef.Role.PREY, "a quarry is prey")
	events.tier = 2
	assert_false(events._quarry_species().is_empty(), "there's something to hunt from T2")



func test_a_fossil_grows_past_its_cap() -> void :
	var horns: = _part(&"horns")
	var before: = Evolution.max_level_of(horns)
	GameState.set_flag(Evolution.fossil_flag(horns.id))
	assert_eq(Evolution.max_level_of(horns), before + Evolution.FOSSIL_LEVELS)
	GameState.set_flag(Evolution.fossil_flag(horns.id), false)
	assert_eq(Evolution.max_level_of(horns), before, "only while it's a fossil")


func test_a_carnivores_strikes_slow_prey() -> void :
	var phase: = track(CreaturePhase.new()) as CreaturePhase
	var prey: = track(Organism.new()) as Organism
	phase.diet = Diet.HERBIVORE
	phase._on_player_struck(prey, 1.0, PartDef.Weapon.BITE)
	assert_eq(prey.boost_time, 0.0, "only a carnivore's")
	phase.diet = Diet.CARNIVORE
	phase._on_player_struck(prey, 1.0, PartDef.Weapon.BITE)
	assert_eq(prey.boost, CreaturePhase.CARNIVORE_SLOW, "slowed")
	assert_eq(prey.boost_time, CreaturePhase.CARNIVORE_SLOW_SECONDS, "for a while")
