@tool
extends McpTestSuite





const TUNING: = "res://content/global/phases/creature.tres"


func suite_name() -> String:
	return "highlands"


func _tier(id: StringName) -> CreatureTierDef:
	return ContentDB.get_def(&"TierDef", id) as CreatureTierDef


func _species(id: StringName) -> CreatureDef:
	return ContentDB.get_def(&"CreatureDef", id) as CreatureDef



func test_the_tiers_climb_to_the_tar_pits() -> void :
	var t2: = _tier(&"t2_amphibian")
	var t3: = _tier(&"t3_amniote")
	var t4: = _tier(&"t4_ascendant")
	assert_true(t3 != null and t4 != null, "T3 and T4 exist")
	assert_eq([t3.index, t4.index], [3, 4], "in order")
	assert_eq([t3.size_gate, t4.size_gate], [3000.0, 30000.0], "3 kg and 30 kg")
	assert_true(t3.complexity >= t2.complexity and t3.organ_slots > t2.organ_slots, "a bigger body budget")
	assert_true(t3.biome_scale > t2.biome_scale and t4.biome_scale > t3.biome_scale, "the land grows with you")
	var scrub: = ContentDB.get_def(&"ZoneDef", &"highland_scrub") as ZoneDef
	var tar: = ContentDB.get_def(&"ZoneDef", &"tar_pits") as ZoneDef
	assert_eq([scrub.min_tier, tar.min_tier], [3, 4], "the Scrub opens at T3, the Tar Pits at T4")
	assert_true(tar.meat_mult >= 3.0, "carrion in the tar is worth ×3")
	assert_true(t4.plant_spawns.any( func(s: PlantSpawn) -> bool: return s.plant.id == &"tar_reed" and s.zone == &"tar_pits"), 
		"Tar Reeds grow in the Tar Pits")



func test_physiology_reaches_warm_blood() -> void :
	for row: Array in [[&"rib_breathing", 3], [&"shelled_eggs", 3], [&"diaphragm", 4], [&"four_chambered_heart", 4], [&"endothermy", 4]]:
		var up: = ContentDB.get_def(&"UpgradeDef", row[0]) as UpgradeDef
		assert_true(up != null and up.category == &"physiology", "%s is Physiology" % row[0])
		var gate: = up.reveal_when as PhaseValueAtLeast
		assert_true(gate != null and gate.key == &"tier" and gate.amount == float(row[1]), "%s shows at T%d" % [row[0], row[1]])
	var warm: = ContentDB.get_def(&"UpgradeDef", &"endothermy") as UpgradeDef
	var stops: = warm.effects.any( func(e: EffectDef) -> bool:
		return e is StatModifierEffect and (e as StatModifierEffect).stat == &"night_slowdown" and (e as StatModifierEffect).value == 0.0)
	assert_true(stops, "warm blood: no more night slowdown")
	assert_eq(CreaturePhase.SHELLED_EGGS, &"shelled_eggs", "Shelled Eggs start the migration")



func test_the_highlands_have_their_animals() -> void :
	assert_true(_species(&"burrower").herd and _species(&"headbutter").herd, "herds")
	assert_true(_species(&"night_stalker").nocturnal, "the Night Stalker comes out at night")
	assert_true(_species(&"sailback").cold_blooded, "the Sailback is cold-blooded")
	assert_true(_species(&"great_millipede").thorns and not _species(&"great_millipede").flees, "the Great Millipede: thorny and unafraid")
	assert_true(_species(&"shieldback").passive and _species(&"shieldback").hp_mult >= 3.0, "the Shieldback: never starts a fight, ×3 health")
	for id in [&"burrower", &"shieldback", &"headbutter"]:
		assert_true(_species(id).nesting, "%s nests (befriend or hunt)" % id)
	var gorgon: = _species(&"gorgon")
	assert_true(gorgon.apex and gorgon.home_zone == &"tar_pits" and gorgon.min_tier == 4, "the Gorgon: the Tar Pits' apex, T4")
	assert_true(absf(gorgon.lunge_windup - 1.1) < 0.01 and gorgon.apex_size_ratio == 1.6, "a 1.1 s telegraphed pounce, 1.6× your Mass")
	assert_true(LandCreatureField.COLD_SLOW < 1.0 and LandCreatureField.MIDDAY_FAST > 1.0, "cold blood: slow cold, fast at midday")



func test_there_is_always_something_bigger() -> void :
	var predators: = ContentDB.for_phase(&"CreatureDef", &"creature").filter( func(d: CreatureDef) -> bool:
		return d.role == CreatureDef.Role.PREDATOR and not d.apex and not d.passive)
	for mass: float in [3000.0, 8000.0, 20000.0, 50000.0]:
		var tier: = 4 if mass >= 30000.0 else 3
		var threats: = predators.filter( func(d: CreatureDef) -> bool:
			return d.min_tier <= tier and d.size_max >= mass * 1.3 and d.size_min <= mass * 3.5)
		assert_false(threats.is_empty(), "a predator 1.3–3.5× your Mass at %.0f kg" % (mass / 1000.0))



func test_scale_trees_and_tar_reeds() -> void :
	var tree: = ContentDB.get_def(&"PlantDef", &"scale_tree") as PlantDef
	var reed: = ContentDB.get_def(&"PlantDef", &"tar_reed") as PlantDef
	assert_true(LandPlants.is_land(tree.form) and LandPlants.is_land(reed.form), "both stand up on land")
	assert_eq(tree.leaves, 0, "nothing lies at a Scale Tree's foot until it's rammed")
	assert_true(CreaturePhase.RAM_SPEED < 1.0 and CreaturePhase.SHAKE_COOLDOWN > 0.0, "ram it at speed; it takes a while to refill")
	var shape: = LandPlants.shape(tree, RandomNumberGenerator.new())
	assert_true(shape.mesh != null, "it has a trunk and a crown")
	assert_true((ContentDB.get_def(&"FoodDef", &"scale_seed") as FoodDef).dna > 0.0, "its seeds are DNA")



func test_the_highland_events() -> void :
	var rock: = ContentDB.get_def(&"EventDef", &"warm_rock") as EventDef
	var stampede: = ContentDB.get_def(&"EventDef", &"stampede") as EventDef
	var seep: = ContentDB.get_def(&"EventDef", &"tar_seep") as EventDef
	assert_true(rock != null and rock.min_tier == 3, "Warm Rocks from T3")
	assert_true(stampede != null and stampede.zone == &"highland_scrub" and stampede.damage_fraction == 0.2, 
		"Stampedes in the Scrub, trampling for 20% of your health")
	assert_true(seep != null and seep.zone == &"tar_pits" and seep.min_tier == 4 and seep.damage_fraction > 0.0, "Tar Seeps in the Tar Pits")
	assert_true(LandEvents.STAMPEDE_WARNING >= 2.0, "you see the lane coming")



func test_the_migration_goes_inland() -> void :
	var t3: = _tier(&"t3_amniote")
	var map: = LandMap.new(CreaturePhase.BIOME_SEED, ContentDB.for_phase(&"ZoneDef", &"creature"), 3, 5.0)
	var from: = map.walk_to_depth(Vector2(150.0, 0.0), 20.0)
	var r: = 7.0
	var a: = CreaturePhase.inland_site(from, map, r)
	assert_eq(a, CreaturePhase.inland_site(from, map, r), "always the same place")
	assert_true(map.coast_depth(a) > map.coast_depth(from) + 1000.0, "inland, away from the sea")
	assert_true(a.distance_to(from) >= CreaturePhase.MIGRATE_MIN_RADII * r * 0.99, "a real walk")
	assert_true(map.is_in(a, &"highland_scrub") or map.is_in(a, &"fern_thicket"), "into the Scrub or the Thicket")
