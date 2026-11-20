@tool
extends McpTestSuite







func suite_name() -> String:
	return "plant_path"


func _near(actual: float, expected: float, tolerance: float, msg: String) -> void :
	assert_true(absf(actual - expected) <= tolerance, "%s (got %.4f, expected %.4f)" % [msg, actual, expected])


func _field() -> FoodField:
	var field: = FoodField.new()
	field._ready()
	field.set_player_scale(1.0, 1.0)
	return field


func test_a_plant_bigger_than_you_is_grazed_a_bite_at_a_time() -> void :
	var field: = _field()
	var frond: = ContentDB.get_def(&"FoodDef", &"raft_kelp") as FoodDef
	var me: = Organism.new()
	me.radius = 1.0
	me.set_plane_position(Vector2(5.0, 0.0))
	field.drop(frond, Vector2(5.0, 0.0), 100.0, 0.0, 3.0)
	var first: = field.consume_touching(me, 0.0)
	assert_eq(first.size(), 1, "one bite")
	assert_true(bool(first[0].get("graze", false)), "a grazing bite, not the whole frond")
	_near(float(first[0].value), 100.0 * FoodField.GRAZE_BITE_AREA / 9.0, 0.001, "a bite's share of its area")
	assert_eq(field.consume_touching(me, 0.0).size(), 0, "then a pause before the next bite")
	var total: = float(first[0].value)
	var bites: = 1
	var swallowed: = false
	for i in 200:
		field._process(FoodField.GRAZE_INTERVAL + 0.001)
		for item in field.consume_touching(me, 0.0):
			total += float(item.value)
			bites += 1
			swallowed = not bool(item.get("graze", false))
		if swallowed:
			break
	assert_true(swallowed, "once it's smaller than you, the rest goes down whole")
	_near(total, 100.0, 0.01, "every bit of it is paid for")
	assert_true(bites > 10, "a frond three times your width takes a while (%d bites)" % bites)
	me.free()
	field.free()


func test_food_your_size_or_smaller_is_still_swallowed_whole() -> void :
	var field: = _field()
	var blade: = ContentDB.get_def(&"FoodDef", &"kelp_blade") as FoodDef
	var me: = Organism.new()
	me.radius = 1.0
	field.drop(blade, Vector2(0.5, 0.0), 4.0, 0.0, 0.9)
	var eaten: = field.consume_touching(me, 0.0)
	assert_eq(eaten.size(), 1, "eaten")
	assert_false(bool(eaten[0].get("graze", false)), "in one go")
	me.free()
	field.free()


func test_creatures_leave_the_kelp_raft_to_you() -> void :
	var field: = _field()
	var frond: = ContentDB.get_def(&"FoodDef", &"raft_kelp") as FoodDef
	assert_true(frond.graze_only and frond.has_tag(&"plant"), "a plant, only ever grazed")
	field.drop(frond, Vector2.ZERO, 50.0, 0.0, 3.0)
	assert_eq(field.consume(Vector2.ZERO, 2.0).size(), 0, "a creature can't swallow it")
	field.free()


func test_the_kelp_raft_comes_once_plants_matter() -> void :
	var raft: = ContentDB.get_def(&"EventDef", &"kelp_raft") as EventDef
	assert_true(raft != null, "the Kelp Raft exists")
	assert_eq(raft.min_tier, 2, "from Tier 2, when the Filter Mouth arrives")
	assert_true(raft.count > 0 and raft.value > 0.0 and raft.duration >= 60.0, "several fronds, a while to graze them")


	assert_true(raft.value >= 30.0, "worth at least half a minute of your foraging (%.0f s)" % raft.value)


func test_herbivores_settle_in_better() -> void :
	var stat: = func(id: StringName) -> float:
		var def: = ContentDB.get_def(&"StatDef", id) as StatDef
		return def.base_value if def != null else 0.0
	assert_true(float(stat.call(&"graze_bonus")) > 0.0, "grazing in one place pays more for anyone")
	var perks: = MicroRules.diet_perks(Diet.HERBIVORE, stat)
	assert_true(perks.any( func(m: Dictionary) -> bool: return m.stat == &"graze_bonus" and float(m.value) > 0.0), 
		"and more for a herbivore")
	assert_true(MicroRules.diet_perk_text(Diet.HERBIVORE, stat).contains("graze"), "it says so")
	assert_false(MicroRules.diet_perks(Diet.CARNIVORE, stat).any( func(m: Dictionary) -> bool: return m.stat == &"graze_bonus"), 
		"carnivores don't")


func test_a_predator_stung_badly_backs_off() -> void :
	var me: = Organism.new()
	var ai: = CreatureAIBrain.new()
	ai.reset(ContentDB.get_def(&"CreatureDef", &"nematode"), null, null)
	assert_eq(ai.def.role, CreatureDef.Role.PREDATOR, "a predator")
	ai.on_hit(me)
	assert_eq(ai.mode, CreatureAIBrain.Mode.HUNT, "one sting: it turns on you")
	ai.back_off(me)
	assert_eq(ai.mode, CreatureAIBrain.Mode.FLEE, "stung badly: it runs")
	assert_true(ai.is_wary(), "and keeps away")
	ai.on_hit(me)
	assert_eq(ai.mode, CreatureAIBrain.Mode.FLEE, "stung again while wary: still running, not fighting")
	var apex: = CreatureAIBrain.new()
	apex.reset(ContentDB.get_def(&"CreatureDef", &"nematode"), null, null)
	apex.roaming = true
	apex.back_off(me)
	assert_false(apex.is_wary(), "an apex out hunting you doesn't give up")
	apex.free()
	ai.free()
	me.free()


func test_instinct_basks_in_a_sunbeam() -> void :
	var brain: = InstinctBrain.new()
	var algae: = FoodDef.new()
	algae.tags = [&"plankton"]
	var outside: float = brain.call(&"_food_score", algae, 1.0, 2.0, Vector2(20.0, 0.0), false)
	assert_true(outside > 0.0, "not basking: food anywhere will do")
	brain.set(&"_bask", {"center": Vector2.ZERO, "radius": 7.0})
	assert_eq(brain.call(&"_food_score", algae, 1.0, 2.0, Vector2(20.0, 0.0), false), 0.0, 
		"basking: food outside the light isn't worth leaving it for")
	assert_true(brain.call(&"_food_score", algae, 1.0, 2.0, Vector2(3.0, 0.0), false) > 0.0, "food inside it is")
	brain.free()


func test_growing_makes_a_herbivore_safe() -> void :
	var t2: = ContentDB.get_def(&"TierDef", &"t2_prokaryote") as TierDef
	assert_true(t2.get_description().contains("can't hurt you"), "Tier 2 says what size means for every diet")




func test_predators_your_size_or_bigger_bite_harder() -> void :
	_near(MicroRules.size_bite_mult(70.0, 100.0), 1.0, 0.001, "a smaller predator: no change")
	_near(MicroRules.size_bite_mult(80.0, 100.0), 1.0, 0.001, "from 0.8× your Size")
	_near(MicroRules.size_bite_mult(100.0, 100.0), MicroRules.BIG_BITE, 0.001, "your Size: the full amount")
	_near(MicroRules.size_bite_mult(300.0, 100.0), MicroRules.BIG_BITE, 0.001, "and no more for bigger ones")
	assert_true(MicroRules.BIG_BITE > 1.0 and MicroRules.BIG_BITE <= 2.0, "harder, not deadly")
	var field: = CreatureField.new()
	field.player = Organism.new()
	field.player.size = 100.0
	var big: = Organism.new()
	big.creature = ContentDB.get_def(&"CreatureDef", &"nematode")
	big.size = 150.0
	var small: = Organism.new()
	small.creature = big.creature
	small.size = 85.0
	assert_true(field.bite_mult(big) > field.bite_mult(small), "a bigger Nematode bites harder than a smaller one")
	_near(field.bite_mult(big), field.predator_bite_mult * MicroRules.BIG_BITE, 0.001, "it all goes through bite_mult")
	small.free()
	big.free()
	field.player.free()
	field.free()




func test_instinct_forgets_a_dash_it_no_longer_needs() -> void :
	var brain: = InstinctBrain.new()
	brain.set(&"_want_dash", true)
	var me: = Organism.new()
	me.radius = 1.0
	brain.call(&"_decide", me)
	assert_false(brain.wants_ability(&"dash"), "a new decision with nothing to flee: no Dash")
	me.free()
	brain.free()



func test_instinct_holds_its_ground_while_grazing_a_raft() -> void :
	var brain: = InstinctBrain.new()
	var me: = Organism.new()
	me.radius = 1.0
	var big: = Organism.new()
	big.creature = ContentDB.get_def(&"CreatureDef", &"nematode")
	var ai: = CreatureAIBrain.new()
	big.brain = ai
	assert_true(brain.call(&"_should_flee", me, big, 1.0, 10.0, 0.0), "off the raft: keep away from it")
	assert_false(brain.call(&"_should_flee", me, big, 1.0, 10.0, 0.0, true), "grazing: it isn't after you, stay")
	ai.set(&"_target", me)
	ai.mode = CreatureAIBrain.Mode.HUNT
	assert_false(brain.call(&"_should_flee", me, big, 6.0, 10.0, 0.0, true), "grazing: hunting you, but not close yet")
	assert_true(brain.call(&"_should_flee", me, big, 1.0, 10.0, 0.0, true), "hunting you and right beside you: go")
	ai.free()
	big.free()
	me.free()
	brain.free()




func test_basking_in_a_sunbeam_is_worth_sitting_still() -> void :
	var forage: = 12500.0
	var bask: = MicroRules.bask_rate(forage, 625.0, 976.0)
	assert_true(bask > forage, "a half-invested photosynthesizer out-earns swimming in the light (%.0f/s)" % bask)
	assert_true(MicroRules.bask_rate(forage, 976.0, 976.0) >= 2.0 * forage * 0.99, "fully invested: about twice")
	assert_true(MicroRules.bask_rate(forage, 5000.0, 976.0) <= forage * MicroRules.BASK_SHARE * MicroRules.BASK_MAX_RATIO, 
		"capped")
	assert_eq(MicroRules.bask_rate(forage, 0.0, 976.0), 0.0, "no photosynthesis, no basking")
