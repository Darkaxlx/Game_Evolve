@tool
extends McpTestSuite



const TUNING: = "res://content/global/phases/creature.tres"


func suite_name() -> String:
	return "kin"


func _near(actual: float, expected: float, tolerance: float, msg: String) -> void :
	assert_true(absf(actual - expected) <= tolerance, "%s (got %.4f, expected %.4f)" % [msg, actual, expected])



func test_kin_come_from_your_daughter_cells() -> void :
	assert_eq(CreaturePhase.kin_for_daughters(0), 4, "at least four crawled out after you")
	assert_eq(CreaturePhase.kin_for_daughters(9), 5, "one per two daughters, rounded up")
	assert_eq(CreaturePhase.kin_for_daughters(30), 6, "at most six")



func test_the_brood_pays_and_eggs_cost() -> void :
	var t: CreaturePhaseDef = load(TUNING)
	_near(t.brood_rate_at(250.0), t.brood_rate * pow(250.0, t.brood_exponent), 0.01, "brood_rate × Mass^1.2")
	assert_true(t.brood_rate_at(1000.0) / t.brood_rate_at(250.0) > 4.0, "it grows faster than Mass")
	_near(t.egg_cost(250.0, 2) / t.egg_cost(250.0, 1), t.egg_growth, 0.0001, "each egg costs ×1.6 more")

	var payback: = t.egg_cost(250.0, 0) / t.brood_rate_at(250.0)
	assert_true(payback > 120.0 and payback < 600.0, "first egg pays back in %.0f s" % payback)


func test_the_nest_has_upgrades() -> void :
	var ids: = ContentDB.for_phase(&"UpgradeDef", &"creature").filter( func(u: UpgradeDef) -> bool: return u.category == &"nest")\
	.map( func(u: UpgradeDef) -> StringName: return u.id)
	for id in [&"bigger_nest", &"warm_nest", &"larder", &"brood_care"]:
		assert_true(ids.has(id), "%s is a nest upgrade" % id)
	var bigger: = ContentDB.get_def(&"UpgradeDef", &"bigger_nest") as UpgradeDef
	assert_true(bigger.reveal_when is FlagSet and (bigger.reveal_when as FlagSet).flag == &"creature:nest_found", 
		"they show once you've found the nest")
	for stat in [&"brood_cap_bonus", &"hatch_time_mult", &"brood_rate_mult"]:
		assert_true(ContentDB.get_def(&"StatDef", stat) != null, "%s exists" % stat)
	for action in [&"court", &"call_pack", &"attack"]:
		assert_true(InputMap.has_action(action), "%s has a key" % action)



func test_the_brain_grows_with_dna() -> void :
	assert_eq(CreaturePhase.brain_level_for(0.0), 0, "an empty brain")
	assert_eq(CreaturePhase.brain_level_for(CreaturePhase.BRAIN_LEVELS[0]), 1, "Brain 1 at the first threshold")
	assert_eq(CreaturePhase.brain_level_for(1000000000.0), 5, "five levels at most")
	assert_eq(CreaturePhase.BRAIN_VOICE.size(), 5, "a few words from the voice at each")
	for id in [&"habits", &"homing", &"pack_tactics"]:
		var up: = ContentDB.get_def(&"UpgradeDef", id) as UpgradeDef
		assert_true(up != null and up.category == &"instinct" and up.cost_resource == &"dna", "%s is a Brain upgrade (DNA)" % id)



func test_instinct_knows_the_land() -> void :
	var instinct: = InstinctBrain.new()
	assert_false(instinct.wants_ability(&"land_dash"), "no reflex without a reason")
	assert_false(instinct.wants_ability(&"attack"), "and no attack without a target in reach")
	instinct.free()
