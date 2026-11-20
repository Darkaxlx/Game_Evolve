@tool
extends McpTestSuite





func suite_name() -> String:
	return "body_plans"


func _tier(index: int) -> TierDef:
	for t: TierDef in ContentDB.for_phase(&"TierDef", &"micro"):
		if t.index == index:
			return t
	return null


func test_seven_tiers_with_the_shore_at_the_end() -> void :
	assert_eq(_tier(5).id, &"t5_worm")
	assert_eq(_tier(6).id, &"t6_fish")
	assert_eq(_tier(7).id, &"t7_lobe_fin")
	assert_eq(_tier(5).size_gate, 500.0, "T5 keeps its gate: a save in T5 today is a worm")
	var feature: = ContentDB.get_def(&"FeatureDef", &"emergence") as FeatureDef
	assert_eq((feature.reveal_when as PhaseValueAtLeast).amount, 7.0, "the checklist shows in T7")
	var stage: = ContentDB.get_def(&"PhaseDef", &"micro") as PhaseDef
	var size_line: = stage.exit_requirements[0] as PhaseValueAtLeast
	assert_eq(size_line.amount, 25000.0, "Emergence at Size 25 K")
	var land: = ContentDB.get_def(&"PhaseDef", &"creature") as CreaturePhaseDef
	assert_eq(land.emergence_size, size_line.amount, "the land starts a fish that just came ashore at 20 g")



func test_grow_cost_has_a_body_plan_stage() -> void :
	var def: = ContentDB.get_def(&"MicroPhaseDef", &"micro") as MicroPhaseDef
	var at: = def.body_growth_from
	assert_eq(at, 66, "from Size 500 (1.1^66)")
	assert_true(is_equal_approx(def.grow_cost(at - 5) / def.grow_cost(at - 6), def.late_cost_growth), "T4–T5: the late step")
	assert_true(is_equal_approx(def.grow_cost(at + 6) / def.grow_cost(at + 5), def.body_cost_growth), "after: the body-plan step")
	assert_true(def.body_cost_growth < def.late_cost_growth, "a gentler climb, so each new Tier takes about half an hour")


func test_a_cell_lengthens_into_a_worm() -> void :
	var plan: = BodyPlan.default_player()
	assert_true(absf(BodySculpt.aspect(plan) - 1.0) < 0.1, "a disc is as long as it is wide")
	assert_true(BodySculpt.lengthen(plan, 2.0), "it stretches")
	assert_true(BodySculpt.aspect(plan) >= 1.85, "about twice as long as wide (%.2f)" % BodySculpt.aspect(plan))
	assert_true(absf(plan.mass() - BodyPlan.mass_budget()) <= BodyPlan.mass_budget() * 0.01, "the same mass: Size doesn't change")
	assert_false(BodySculpt.lengthen(plan, 2.0), "already long enough: left alone")
	assert_true(BodyField.new(plan).distance(Vector2.ZERO) < 0.0, "still in one piece round its core")


func test_daughter_cells_become_tissues() -> void :
	var player: = track(Organism.new()) as Organism
	player.radius = 1.0
	player.size = 500.0
	var colony: = track(Colony.new()) as Colony
	colony.phase_def = load("res://content/global/phases/micro.tres") as MicroPhaseDef
	colony.player = player
	(Engine.get_main_loop() as SceneTree).root.add_child(colony)
	colony.set_count(3)
	assert_eq(colony.cells().size(), 3, "three daughters swimming")
	var rate: = colony.rate_per_cell()
	colony.become_tissues(player, 0.0)
	assert_true(colony.tissues)
	assert_eq(colony.count, 3, "they're still yours")
	assert_true(colony.cells().is_empty(), "but nothing swims beside you: they're your body now")
	assert_eq(colony.rate_per_cell(), rate, "and each still earns as before")
	assert_eq(GameState.get_phase_value(&"colony_tissues"), 1.0, "the panel says Tissues")
	colony.set_count(4)
	assert_true(colony.cells().is_empty(), "a new tissue grows inside, not beside you")



func test_a_long_body_bends_as_it_swims() -> void :
	var body: = track(CellBody.new()) as CellBody
	body.setup(Color.WHITE, Color.WHITE, Color.WHITE, false)
	var plan: = BodyPlan.default_player()
	BodySculpt.lengthen(plan, 2.0)
	body.set_variant(BodyVariant.for_plan(plan))
	var front: = body._bend_front
	var length: = body._bend_length
	assert_eq(body._bend_at(front, 1.0, 1.3), 0.0, "the head doesn't move")
	var tail: = 0.0
	for phase in [0.0, 0.8, 1.6, 2.4]:
		tail = maxf(tail, absf(body._bend_at(front - length, 1.0, phase)))
	assert_gt(tail, 0.3, "the tail swings")
	assert_true(absf(body._bend_at(front - length * 0.25, 1.0, 0.8)) < tail, "less toward the head")
	body.bend_enabled = false




func test_every_worm_can_burrow() -> void :
	var burrow: = ContentDB.get_def(&"AbilityDef", &"burrow") as AbilityDef
	assert_true(burrow != null, "Burrow exists")
	assert_eq(burrow.from_tier, 5, "every body has it from the Worm on, no part needed")
	assert_true(InputMap.has_action(burrow.input_action), "it has a key (%s)" % burrow.key_hint)
	for other: AbilityDef in ContentDB.for_phase(&"AbilityDef", &"micro"):
		if other != burrow:
			assert_ne(other.input_action, burrow.input_action, "its own key, not %s's" % other.id)
	var body: = track(Organism.new()) as Organism
	assert_true(body.is_targetable())
	body.burrowed = true
	assert_false(body.is_targetable(), "under the sediment nothing sees or bites it")




func test_buried_food_is_for_burrowers() -> void :
	var field: = track(FoodField.new()) as FoodField
	(Engine.get_main_loop() as SceneTree).root.add_child(field)
	var buried: = ContentDB.get_def(&"FoodDef", &"buried_detritus") as FoodDef
	var speck: = ContentDB.get_def(&"FoodDef", &"speck") as FoodDef
	var mat: = ContentDB.get_def(&"FoodDef", &"algal_mat") as FoodDef
	assert_true(buried.buried and mat.player_only)
	field.drop(buried, Vector2(0.1, 0.0))
	field.drop(speck, Vector2(-0.1, 0.0))
	field.drop(mat, Vector2(0.0, 0.1))
	var ids: = func(items: Array) -> Array: return items.map( func(i: Dictionary) -> StringName: return i.def.id)
	assert_eq(ids.call(field.consume(Vector2.ZERO, 2.0)), [&"speck"], "a creature takes the speck and leaves the rest")
	field.drop(speck, Vector2(-0.1, 0.0))
	var eater: = track(Organism.new()) as Organism
	eater.radius = 0.5
	var up: Array = ids.call(field.consume_touching(eater, 0.2))
	assert_true(up.has(&"speck") and not up.has(&"buried_detritus"), "above ground, the speck: %s" % [up])
	field.drop(speck, Vector2(-0.1, 0.0))
	field.burrowing = true
	var down: Array = ids.call(field.consume_touching(eater, 0.2))
	assert_eq(down, [&"buried_detritus"], "burrowed, only the buried mound")


func test_tissue_upgrades() -> void :
	var ids: = [&"muscle_tissue", &"gut_lining", &"nerve_cord", &"skin_tissue", &"through_gut"]
	for id: StringName in ids:
		var up: = ContentDB.get_def(&"UpgradeDef", id) as UpgradeDef
		assert_true(up != null, "%s exists" % id)
		if up == null:
			continue
		assert_eq(up.category, &"tissue", "%s is in the Tissues panel" % id)
		assert_eq((up.reveal_when as PhaseValueAtLeast).amount, 5.0, "%s shows from the Worm" % id)
		assert_eq(up.carry_mode(), Carry.Mode.HERITAGE, "%s comes ashore as heritage, like an Adaptation" % id)
	var echo: = ContentDB.get_def(&"StatDef", &"gut_echo_share") as StatDef
	assert_true(echo != null and echo.base_value == 0.0, "no second digestion before the Through-Gut")


func test_cambrian_species() -> void :
	var all: = ContentDB.for_phase(&"CreatureDef", &"micro")
	var pool: = EcosystemPlanner.plane_pool(all, 5).map( func(d: CreatureDef) -> StringName: return d.id)
	for id: StringName in [&"marrella", &"hallucigenia", &"wiwaxia", &"opabinia", &"moon_jelly"]:
		assert_true(pool.has(id), "%s lives in the Worm's pool" % id)
		assert_false(EcosystemPlanner.plane_pool(all, 4).any( func(d: CreatureDef) -> bool: return d.id == id), "%s isn't in T4's" % id)
	var apexes: = EcosystemPlanner.apex_pool(all, 5).map( func(d: CreatureDef) -> StringName: return d.id)
	assert_true(apexes.has(&"anomalocaris"), "Anomalocaris hunts from T5")
	var anomalocaris: = ContentDB.get_def(&"CreatureDef", &"anomalocaris") as CreatureDef
	assert_eq(anomalocaris.home_zone, &"algae_mat", "at home in the Algae Mat, as the Leviathan is in the Vents")
	assert_true((ContentDB.get_def(&"CreatureDef", &"moon_jelly") as CreatureDef).role == CreatureDef.Role.HAZARD, "the jelly stings, it doesn't chase")
	var tier: = _tier(5)
	var foods: = tier.food_spawns.map( func(e: SpawnEntry) -> StringName: return e.food.id)
	assert_true(foods.has(&"buried_detritus") and foods.has(&"algal_mat"), "the Worm's floor has detritus to sift and mats to graze")




func _part(id: StringName) -> PartDef:
	return ContentDB.get_def(&"PartDef", id) as PartDef



func test_fish_sockets() -> void :
	var plan: = BodyPlan.default_player()
	BodySculpt.lengthen(plan, 2.6)
	assert_eq(BodySockets.tag(plan, &"fin_l"), &"side")
	assert_eq(BodySockets.mirror_of(&"fin_l"), &"fin_r", "the pectorals are a pair")
	assert_eq(BodySockets.tag(plan, &"dorsal"), &"top")
	assert_true(absf((BodySockets.frame(plan, &"dorsal").at as Vector2).x) < 0.01, "the dorsal sits on the center line")
	BodySockets.move(plan, &"dorsal", Vector2(0.4, -0.6), true)
	assert_true(absf((BodySockets.frame(plan, &"dorsal").at as Vector2).x) < 0.01, "and stays on it when moved mirrored")
	var loadout: = PartLoadout.new()
	loadout.body = plan
	var all: = Sockets.available(11, 4)
	for id: StringName in [&"pectoral_fin", &"dorsal_fin", &"tail_fin", &"hinged_jaw"]:
		loadout.unlock(id)
	assert_true(loadout.place(&"dorsal", _part(&"dorsal_fin"), all), "the dorsal fin goes on the back")
	assert_false(loadout.place(&"side_l", _part(&"dorsal_fin"), all), "and nowhere else")
	assert_false(loadout.place(&"dorsal", _part(&"pectoral_fin"), all), "nothing else goes on the back")
	assert_true(loadout.place(&"fin_l", _part(&"pectoral_fin"), all))
	assert_false(Sockets.available(8, 4).has(&"dorsal"), "the Worm has none of these")
	assert_true(Sockets.available(11, 4).has(&"dorsal"))



func test_fish_parts() -> void :
	var tail: = _part(&"tail_fin")
	var jaw: = _part(&"hinged_jaw")
	assert_eq(tail.ancestor, &"flagellum")
	assert_eq(tail.ability, &"dash", "Dash comes with it, as with the Flagellum")
	assert_eq(jaw.ancestor, &"jaw")
	assert_eq(jaw.diet_tag, &"meat")
	assert_eq(jaw.weapon, PartDef.Weapon.BITE)
	assert_gt(jaw.hold_time, 0.0, "it holds what it bites")
	assert_true(jaw.max_level >= _part(&"jaw").max_level and tail.max_level >= _part(&"flagellum").max_level, 
		"room for the levels they bring")
	for id: StringName in [&"pectoral_fin", &"dorsal_fin", &"tail_fin", &"hinged_jaw"]:
		var part: = _part(id)
		assert_eq((part.reveal_when as PhaseValueAtLeast).amount, 6.0, "%s shows from the Fish" % id)
	assert_true(_part(&"dorsal_fin").fits(&"top") and not _part(&"dorsal_fin").fits(&"side"))
	var dash_mult: = ContentDB.get_def(&"StatDef", &"dash_mult") as StatDef
	assert_true(dash_mult != null and dash_mult.base_value == 1.0, "Dash as it was until a Dorsal Fin")
	assert_true(MicroPhase.FISH_ASPECT > MicroPhase.WORM_ASPECT, "a fish is longer than a worm")



func test_a_school_after_tissues() -> void :
	var player: = track(Organism.new()) as Organism
	player.radius = 1.0
	player.size = 2500.0
	var colony: = track(Colony.new()) as Colony
	colony.phase_def = load("res://content/global/phases/micro.tres") as MicroPhaseDef
	colony.player = player
	(Engine.get_main_loop() as SceneTree).root.add_child(colony)
	colony.set_count(3)
	colony.become_tissues(player, 0.0)
	var cost: = colony.bud_cost()
	colony.start_school()
	assert_true(colony.schooling())
	assert_eq(colony.fry(), 0)
	assert_eq(colony.room(), colony.cap(), "the school has the whole cap to fill")
	assert_eq(colony.bud_cost(), cost, "the cost goes on from the count")
	colony.set_count(5)
	assert_eq(colony.fry(), 2)
	assert_eq(colony.cells().size(), 2, "two fry swim beside you; the tissues don't")
	assert_eq(colony.count, 5, "tissues and fry all count, and earn (rate = per cell × count)")
	assert_eq(colony.cells()[0].radius, player.radius * Colony.FRY_RATIO, "small copies of you")
	assert_eq(GameState.get_phase_value(&"school_size"), 2.0)


func test_gills_and_the_lateral_line() -> void :
	var gills: = ContentDB.get_def(&"UpgradeDef", &"gills") as UpgradeDef
	assert_eq(gills.category, &"tissue", "Gills grow with the tissues")
	assert_eq((gills.reveal_when as PhaseValueAtLeast).amount, 6.0)
	var lateral: = ContentDB.get_def(&"UpgradeDef", &"lateral_line") as UpgradeDef
	assert_eq(lateral.category, &"sense", "a Sense")
	assert_eq(lateral.carry_mode(), Carry.Mode.HERITAGE, "ashore, footsteps felt through the ground")
	var jelly: = ContentDB.get_def(&"CreatureDef", &"moon_jelly") as CreatureDef
	var trilobite: = ContentDB.get_def(&"CreatureDef", &"trilobite") as CreatureDef
	var scorpion: = ContentDB.get_def(&"CreatureDef", &"eurypterus") as CreatureDef
	var apex: = ContentDB.get_def(&"CreatureDef", &"jaekelopterus") as CreatureDef
	assert_false(LateralLine.is_danger(trilobite, 9000.0, 3000.0), "prey is prey at any size")
	assert_true(LateralLine.is_danger(scorpion, 3000.0, 3000.0), "a hunter your Size is danger")
	assert_false(LateralLine.is_danger(scorpion, 600.0, 3000.0), "a small one isn't")
	assert_true(LateralLine.is_danger(jelly, 3000.0, 3000.0), "a stinger is")
	assert_true(LateralLine.is_danger(apex, 100.0, 3000.0), "an apex always is")


func test_ordovician_species() -> void :
	var all: = ContentDB.for_phase(&"CreatureDef", &"micro")
	var pool: = EcosystemPlanner.plane_pool(all, 6).map( func(d: CreatureDef) -> StringName: return d.id)
	for id: StringName in [&"pikaia", &"arandaspis", &"trilobite", &"orthocone", &"eurypterus"]:
		assert_true(pool.has(id), "%s lives in the Fish's pool" % id)
		assert_false(EcosystemPlanner.plane_pool(all, 5).any( func(d: CreatureDef) -> bool: return d.id == id), "%s isn't in T5's" % id)
	var apexes: = EcosystemPlanner.apex_pool(all, 6).map( func(d: CreatureDef) -> StringName: return d.id)
	assert_true(apexes.has(&"jaekelopterus"), "Jaekelopterus hunts from T6")
	assert_true(apexes.has(&"vent_leviathan"), "the Leviathan still comes, taking turns at the vents")
	assert_eq((ContentDB.get_def(&"CreatureDef", &"jaekelopterus") as CreatureDef).home_zone, &"thermal_vents")




func _zone(id: StringName) -> ZoneDef:
	return ContentDB.get_def(&"ZoneDef", id) as ZoneDef



func test_the_warm_shallows() -> void :
	var warm: = _zone(MicroPhase.SHORE_ZONE)
	var shallows: = _zone(&"shallows")
	assert_eq(warm.min_tier, 7)
	assert_eq(warm.range_min, 0.0)
	assert_eq(shallows.range_min, warm.range_max, "it takes the bottom of the Shallows' slice")
	assert_eq(warm.predator_mult, 0.0, "no big predators")
	assert_gt(warm.plant_mult, shallows.plant_mult, "rich in food")
	var all: = ContentDB.for_phase(&"ZoneDef", &"micro")
	assert_eq(ZoneMap.new(null, all, 6).zone_for_value(warm.range_max * 0.5).id, &"shallows", "before the Lobe-fin it's the Shallows")
	assert_eq(ZoneMap.new(null, all, 7).zone_for_value(warm.range_max * 0.5).id, MicroPhase.SHORE_ZONE)
	assert_eq(ZoneMap.new(null, all, 7).zone_for_value(0.3).id, &"shallows")


func test_lobe_fins_and_breath() -> void :
	var fins: = _part(&"lobe_fin")
	assert_true(fins.fits(&"side"))
	assert_eq((fins.reveal_when as PhaseValueAtLeast).amount, 7.0)
	var push: = ContentDB.get_def(&"StatDef", &"shore_push") as StatDef
	assert_true(push != null and push.base_value == 0.0, "no push in the shallows without them")
	var breath: = ContentDB.get_def(&"StatDef", &"breath_seconds") as StatDef
	assert_gt(breath.base_value, 0.0, "a fish holds out a few seconds")
	var air_sac: = ContentDB.get_def(&"UpgradeDef", &"air_sac") as UpgradeDef
	assert_eq(air_sac.category, &"tissue")
	assert_eq((air_sac.reveal_when as PhaseValueAtLeast).amount, 7.0)



func test_emergence_asks_for_a_lobe_fin() -> void :
	var def: = ContentDB.get_def(&"PhaseDef", &"micro") as MicroPhaseDef
	var ctx: = DictGameContext.new()
	ctx.phase_values = {&"size": 25000.0, &"school_size": 8.0, &"colony_size": 20.0}
	ctx.part_levels = {&"lobe_fin": 3}
	ctx.upgrade_levels = {&"air_sac": 1}
	ctx.lifetime = {&"meadows_cleared": 1.0}
	var met: = func() -> bool: return def.exit_requirements.all( func(c: ConditionDef) -> bool: return c.is_met(ctx))
	assert_true(met.call(), "a school of 8, Lobe Fins L3, an Air Sac and a meadow grazed clean")
	ctx.lifetime = {&"defeated_dunkleosteus": 1.0}
	assert_true(met.call(), "or a Dunkleosteus defeated")
	ctx.lifetime = {&"defeated_vent_leviathan": 1.0, &"rafts_cleared_t7": 1.0}
	assert_false(met.call(), "the Leviathan and the Kelp Raft no longer do")
	ctx.lifetime = {&"meadows_cleared": 1.0}
	ctx.phase_values[&"school_size"] = 7.0
	assert_false(met.call(), "eight tissues and seven fry aren't a school of 8")
	ctx.phase_values[&"school_size"] = 8.0
	ctx.upgrade_levels = {}
	assert_false(met.call(), "not without an Air Sac")
	var meadow: = ContentDB.get_def(&"EventDef", &"seagrass_meadow") as EventDef
	assert_true(meadow.treasure != null and meadow.treasure.graze_only, "a meadow is grazed, not swallowed")
	assert_eq(meadow.min_tier, 7)


func test_devonian_species() -> void :
	var all: = ContentDB.for_phase(&"CreatureDef", &"micro")
	var pool: = EcosystemPlanner.plane_pool(all, 7).map( func(d: CreatureDef) -> StringName: return d.id)
	for id: StringName in [&"bothriolepis", &"ammonite", &"cladoselache", &"coelacanth"]:
		assert_true(pool.has(id), "%s lives in the Lobe-fin's pool" % id)
	var dunk: = ContentDB.get_def(&"CreatureDef", &"dunkleosteus") as CreatureDef
	assert_true(dunk.apex and dunk.min_tier == 7)
	assert_eq(dunk.home_zone, &"shallows", "it hunts open water")



func test_legacy_from_a_fish() -> void :
	var run: = {"school": 9, "colony": 17, "flagellum": 3, "tail_fin": 5, "cilia": 0, "pectoral_fin": 2, "lobe_fin": 3}
	var legacy: = MicroLegacy.compute(run)
	assert_eq(legacy.colony_bond.value, 9, "the school, not the tissues")
	assert_eq(legacy.locomotion.value, "swift")
	assert_eq(legacy.locomotion.label, "Swift (Tail Fin)")
	run.lobe_fin = 6
	assert_eq(MicroLegacy.compute(run).locomotion.value, "agile", "fins levelled past the tail")
	assert_eq(MicroLegacy.compute({"colony": 4}).colony_bond.value, 4, "a save without a school: its daughters")
