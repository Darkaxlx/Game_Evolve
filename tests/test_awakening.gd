@tool
extends McpTestSuite




func suite_name() -> String:
	return "awakening"



func test_the_checklist() -> void :
	var stage: = ContentDB.get_def(&"PhaseDef", &"creature") as PhaseDef
	assert_eq(stage.exit_feature, &"awakening", "the checklist is the awakening feature")
	var feature: = ContentDB.get_def(&"FeatureDef", &"awakening") as FeatureDef
	var gate: = feature.reveal_when as PhaseValueAtLeast
	assert_true(gate != null and gate.key == &"tier" and gate.amount == 4.0, "it shows at T4")
	var keys: = {}
	for c in stage.exit_requirements:
		if c is PhaseValueAtLeast:
			keys[(c as PhaseValueAtLeast).key] = (c as PhaseValueAtLeast).amount
		elif c is LifetimeStatAtLeast:
			keys[(c as LifetimeStatAtLeast).stat] = (c as LifetimeStatAtLeast).amount
		assert_false(c.text().is_empty(), "each says what it wants")
	assert_eq(keys.get(&"size"), 50000.0, "Mass 50 kg")
	assert_eq(keys.get(&"brain_level"), 5.0, "Brain 5")
	assert_eq(keys.get(&"pack_out"), 5.0, "a pack of five following you")
	assert_eq(keys.get(&"fates"), 2.0, "two species' fates decided")
	assert_eq(keys.get(&"defeated_gorgon"), 1.0, "the Gorgon defeated")
	assert_true(stage.exit_requirements.size() == 5, "five things")



func test_land_mutations() -> void :
	var pool: = ContentDB.for_phase(&"MutationDef", &"creature")
	assert_true(pool.size() >= 12, "a pool of land Mutations (%d)" % pool.size())
	for m: MutationDef in pool:
		for e in m.effects:
			var mod: = e as StatModifierEffect
			assert_true(mod != null and ContentDB.get_def(&"StatDef", mod.stat) != null, "%s changes a real stat" % m.id)
	var stage: = ContentDB.get_def(&"PhaseDef", &"creature") as PhaseDef
	assert_eq(stage.mutation_picks.size(), 5, "five picks through the stage")
	var last: = 0.0
	for c in stage.mutation_picks:
		var at: = (c as PhaseValueAtLeast).amount
		assert_true(at > last, "each later than the last")
		last = at
	assert_true(last < 50000.0, "all before Awakening")



func test_the_words() -> void :
	var lines: Array = AwakeningSequence.REFLECT_LINES.map( func(l: Array) -> String: return l[0])
	assert_true(lines.has("It is you."), "the reflection")
	var last: Array = AwakeningSequence.RISE_LINES.map( func(l: Array) -> String: return l[0])
	assert_eq(last, ["You are.", "You know that you are."], "You are. You know that you are.")



func test_the_legacy() -> void :
	var base: = {"diet": Diet.HERBIVORE, "allied": 3, "raided": 0, "brood": 7, "generations": 12, 
		"lived": {"day": 3000.0, "night": 400.0, "twilight": 100.0}, 
		"shares": {"day": 10.0 / 15.0, "night": 3.0 / 15.0, "twilight": 2.0 / 15.0}, 
		"nest": {&"shoreline": 600.0, &"highland_scrub": 2400.0}, "hue": 0.2, "colors": [Color.RED, Color.GREEN, Color.BLUE]}
	var traits: = CreatureLegacy.compute(base)
	for id in ["diet", "temperament", "pack", "generations", "activity", "homeland", "hue"]:
		assert_true(traits.has(id), "hands on %s" % id)
	assert_eq(traits.diet.value, "herbivore", "the mouths at Awakening")
	assert_eq(traits.temperament.value, "social", "only allied: Social")
	assert_eq(traits.pack.value, 7, "the brood")
	assert_eq(traits.generations.label, "12 generations", "generations")
	assert_eq(traits.homeland.value, "highland", "where the nest stood longest")
	assert_eq(traits.activity.value, "diurnal", "mostly by day")
	var hunter: = base.duplicate(true)
	hunter.allied = 0
	hunter.raided = 4
	assert_eq(CreatureLegacy.compute(hunter).temperament.value, "predator", "only raided: Predator")
	hunter.allied = 1
	assert_eq(CreatureLegacy.compute(hunter).temperament.value, "adaptable", "both: Adaptable")

	var owl: = base.duplicate(true)
	owl.lived = {"day": 2000.0, "night": 1000.0, "twilight": 0.0}
	assert_eq(CreatureLegacy.compute(owl).activity.value, "nocturnal", "a third of your time at night is a lot of the night")
