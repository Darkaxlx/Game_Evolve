@tool
extends McpTestSuite



func suite_name() -> String:
	return "diet"


func test_diet_from_mouths() -> void :
	assert_eq(Diet.from_mouths([]), Diet.GENERALIST)
	assert_eq(Diet.from_mouths([&"plant"]), Diet.HERBIVORE)
	assert_eq(Diet.from_mouths([&"meat"]), Diet.CARNIVORE)
	assert_eq(Diet.from_mouths([&"meat", &"plant"]), Diet.OMNIVORE)


func test_what_each_diet_digests() -> void :
	var plant: Array[StringName] = [&"plant"]
	var meat: Array[StringName] = [&"meat"]
	var carrion: Array[StringName] = [&"meat", &"prey"]
	var plankton: Array[StringName] = [&"plankton"]
	var orb: Array[StringName] = [&"special"]
	assert_false(Diet.digests(Diet.CARNIVORE, plant), "carnivores can't digest plants")
	assert_true(Diet.digests(Diet.CARNIVORE, carrion))
	assert_false(Diet.digests(Diet.HERBIVORE, meat), "herbivores can't digest meat")
	assert_false(Diet.digests(Diet.HERBIVORE, carrion))
	assert_true(Diet.digests(Diet.HERBIVORE, plant))
	for d in [Diet.GENERALIST, Diet.HERBIVORE, Diet.CARNIVORE, Diet.OMNIVORE]:
		assert_true(Diet.digests(d, plankton), "plankton feeds every diet (%s)" % d)
		assert_true(Diet.digests(d, orb), "Rupture orbs are never refused (%s)" % d)
	assert_true(Diet.digests(Diet.OMNIVORE, plant) and Diet.digests(Diet.OMNIVORE, meat))


func test_engulf_and_multipliers() -> void :
	assert_false(Diet.can_engulf(Diet.HERBIVORE), "herbivores bump cells instead of swallowing them")
	assert_true(Diet.can_engulf(Diet.CARNIVORE))
	assert_true(Diet.can_engulf(Diet.GENERALIST))
	assert_eq(Diet.mult(Diet.OMNIVORE, 0.75), 0.75, "omnivores pay for eating everything")
	assert_eq(Diet.mult(Diet.CARNIVORE, 0.75), 1.0)


func test_food_mult_includes_the_diet() -> void :
	var stat: = func(id: StringName) -> float: return 2.0 if id == &"biomass_gain_mult" else 1.5
	var tags: Array[StringName] = [&"meat"]
	assert_eq(MicroRules.food_mult(tags, stat), 3.0)
	assert_eq(MicroRules.food_mult(tags, stat, 0.75), 2.25)


func test_mouths_in_content_declare_their_diet() -> void :
	var jaw: = load("res://content/micro/parts/jaw.tres") as PartDef
	var filter: = load("res://content/micro/parts/filter_mouth.tres") as PartDef
	assert_eq(jaw.diet_tag, &"meat")
	assert_eq(jaw.weapon, PartDef.Weapon.BITE, "the carnivorous mouth also bites")
	assert_eq(filter.diet_tag, &"plant")
	assert_eq(filter.weapon, PartDef.Weapon.NONE, "a filter mouth doesn't fight")
	for e in jaw.effects:
		assert_ne((e as StatModifierEffect).stat, &"plant_mult", "no leftover plant penalty: plants are simply off the menu")
