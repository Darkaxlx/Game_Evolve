@tool
extends McpTestSuite




func suite_name() -> String:
	return "food_scaling"


func test_speck_scales_with_the_player() -> void :
	var speck: = load("res://content/micro/foods/speck.tres") as FoodDef
	assert_true(speck.scales_with_player)
	assert_true(speck.has_tag(&"plankton"), "every diet can eat specks")
	assert_eq(speck.radius_at(10.0), speck.size_ratio * 10.0)
	assert_gt(speck.value_at(500.0), speck.value_at(5.0) * 50.0, "worth far more at a bigger Size")


func test_fixed_food_stays_fixed() -> void :
	var detritus: = load("res://content/micro/foods/detritus.tres") as FoodDef
	assert_eq(detritus.value_at(1.0), detritus.value_at(1000.0))
	assert_eq(detritus.radius_at(50.0), detritus.radius)


func test_specks_spawn_in_every_tier() -> void :
	for path in ["t1_protocell", "t2_prokaryote", "t3_eukaryote", "t4_colonial", "t5_worm", "t6_fish", "t7_lobe_fin"]:
		var tier: = load("res://content/micro/tiers/%s.tres" % path) as TierDef
		var found: = false
		for e in tier.food_spawns:
			found = found or (e.food != null and e.food.id == &"speck")
		assert_true(found, "%s keeps specks around" % path)


func test_plants_feed_herbivores_from_tier_2() -> void :
	for path in ["t2_prokaryote", "t3_eukaryote", "t4_colonial", "t5_worm", "t6_fish", "t7_lobe_fin"]:
		var tier: = load("res://content/micro/tiers/%s.tres" % path) as TierDef
		assert_false(tier.plant_spawns.is_empty(), "%s has plants" % path)
		for s in tier.plant_spawns:
			assert_true(s.plant != null and s.plant.leaf != null)
			assert_true(s.plant.leaf.has_tag(&"plant"), "leaves are plant food")
			assert_true(s.plant.leaf.still, "leaves don't spin off their stalk")
			assert_gt(s.plant.leaf.value_exponent, 0.0, "leaves keep their worth as you grow")




func test_herbivores_have_dna_in_every_tier() -> void :
	for path in ["t2_prokaryote", "t3_eukaryote", "t4_colonial", "t5_worm", "t6_fish", "t7_lobe_fin"]:
		var tier: = load("res://content/micro/tiers/%s.tres" % path) as TierDef
		var pods: = 0
		for s in tier.plant_spawns:
			if s.plant.seed_pod != null and s.plant.seed_pod.dna > 0.0:
				pods += 1
		assert_gt(pods, 0, "%s has seed pods" % path)
	var lettuce: = load("res://content/micro/plants/sea_lettuce.tres") as PlantDef
	assert_true(lettuce.seed_pod != null, "sea lettuce has its spores")
	assert_eq(MicroRules.seed_dna(2.0, 2), 2.0, "T2: the pod's own DNA")
	assert_eq(MicroRules.seed_dna(2.0, 4), 4.0, "T4: ×2")
	assert_eq(MicroRules.seed_dna(2.0, 1), 2.0, "never below ×1")


func test_plant_capacities_cover_every_tier() -> void :
	var tiers: Array = []
	for path in ["t2_prokaryote", "t3_eukaryote", "t4_colonial", "t5_worm", "t6_fish", "t7_lobe_fin"]:
		tiers.append(load("res://content/micro/tiers/%s.tres" % path))
	var caps: = PlantField.food_capacities(tiers)
	var kelp: = load("res://content/micro/plants/kelp_frond.tres") as PlantDef
	assert_true(caps.has(kelp.leaf))
	assert_true(int(caps[kelp.leaf]) >= kelp.leaves * 4, "room for every frond's blades")
	assert_true(caps.has(kelp.seed_pod), "seed pods are registered too")
	assert_gt(kelp.seed_pod.dna, 0.0, "seed pods give DNA")
