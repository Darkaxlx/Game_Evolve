@tool
extends McpTestSuite




const TUNING: = "res://content/global/phases/creature.tres"
const NESTING: Array[StringName] = [&"shore_crab", &"mudskipper", &"fern_frog", &"giant_scorpion"]


func suite_name() -> String:
	return "species"


func _near(actual: float, expected: float, tolerance: float, msg: String) -> void :
	assert_true(absf(actual - expected) <= tolerance, "%s (got %.4f, expected %.4f)" % [msg, actual, expected])


func _species(id: StringName) -> CreatureDef:
	return ContentDB.get_def(&"CreatureDef", id) as CreatureDef



func test_nesting_species_have_tastes_and_trophies() -> void :
	for id in NESTING:
		var def: = _species(id)
		assert_true(def != null and def.nesting, "%s nests" % id)
		var favorites: = NestSites.DISPLAYS.filter( func(d: StringName) -> bool: return def.liking(d) >= SocialBar.FAVORITE)
		assert_eq(favorites.size(), 1, "%s has one favorite display" % id)
		assert_true(def.nest_members.x >= 3 and def.nest_members.y <= 6, "%s: 3–6 at a nest" % id)
		assert_false(def.trophy.is_empty() or def.trophy_text.is_empty(), "%s leaves a trophy" % id)
		for mod: Dictionary in def.trophy:
			assert_true(ContentDB.get_def(&"StatDef", StringName(str(mod.stat))) != null, "%s's trophy stat %s exists" % [id, mod.stat])
	var frog: = _species(&"fern_frog")
	assert_eq(frog.liking(&"sing"), 2.0, "Fern Frogs love a song (§8.1)")
	assert_true(frog.bite_per_size > 0.0, "and a frog can bite back at a raid")
	assert_eq(_species(&"shore_crab").liking(&"pose"), 2.0, "crabs respect a pose")
	for id in [&"sand_hopper", &"sea_scorpion", &"millipede", &"springtail", &"bristle_worm"]:
		assert_false(_species(id).nesting, "%s is wildlife: never allied or wiped out" % id)



func test_trust_grows_with_your_displays() -> void :
	var frog: = _species(&"fern_frog")
	_near(NestSites.trust_gain(frog, &"sing", {&"sing": 2}), 2.0 * 2.0 * NestSites.TRUST_PER_LEVEL, 0.001, "level × liking × per level")
	assert_eq(NestSites.trust_gain(frog, &"dance", {&"sing": 2}), 0.0, "no level, no trust")

	var songs: = ceili(NestSites.TRUST_FULL / NestSites.trust_gain(frog, &"sing", {&"sing": 2}))
	assert_true(songs >= 3 and songs <= 8, "%d songs to ally a Fern Frog nest" % songs)
	assert_true(NestSites.WRONG_COST > NestSites.LATE_COST, "a wrong answer costs more than a slow one")
	assert_true(NestSites.WINDOW >= 3.0, "time to answer")



func test_displays_follow_tastes_and_your_parts() -> void :
	var frog: = _species(&"fern_frog")
	var seen: = {}
	for i in 2000:
		var d: = NestSites.pick_display(frog, {&"sing": 2, &"dance": 1})
		assert_true(NestSites.DISPLAYS.has(d), "one of the four")
		seen[d] = int(seen.get(d, 0)) + 1
	assert_true(int(seen.get(&"sing", 0)) > int(seen.get(&"dance", 0)), "their favorite more often")
	assert_true(int(seen.get(&"dance", 0)) > int(seen.get(&"pose", 0)) * 2, "and what you can answer more than what you can't")
	assert_true(int(seen.get(&"pose", 0)) > 0, "but sometimes one you can't")



func test_nests_are_where_they_were() -> void :
	var sites: = NestSites.new()
	sites.tuning = load(TUNING)
	var crab: = _species(&"shore_crab")
	var found: = 0
	var spots: Array[Vector2] = []
	for x in 10:
		for y in 10:
			var a: = sites.site_in_cell(crab, Vector2i(x, y))
			var b: = sites.site_in_cell(crab, Vector2i(x, y))
			assert_eq(a, b, "cell %d,%d gives the same answer twice" % [x, y])
			if not a.is_empty():
				found += 1
				spots.append(a.at)
				var cell: = sites.cell_size(crab)
				var at: Vector2 = a.at
				assert_true(at.x >= x * cell and at.x < (x + 1) * cell and at.y >= y * cell and at.y < (y + 1) * cell, "inside its cell")
				assert_true(int(a.full) >= crab.nest_members.x and int(a.full) <= crab.nest_members.y, "its members")

	assert_true(found > 10 and found < roundi(NestSites.CHANCE * 100.0), "some cells hold a nest, fewer than %d%% (%d)" % [roundi(NestSites.CHANCE * 100.0), found])
	var gap: = maxf(NestSites.GAP_SHARE * sites.cell_size(crab), NestSites.GAP_GATE_RADII * sites.gate_radius)
	var closest: = INF
	for i in spots.size():
		for j in range(i + 1, spots.size()):
			closest = minf(closest, spots[i].distance_to(spots[j]))
	assert_true(closest >= gap * 0.999, "no two nests closer than the gap (%.0f, gap %.0f)" % [closest, gap])
	assert_ne(NestSites.site_key(crab, Vector2i(1, 2)), NestSites.site_key(_species(&"fern_frog"), Vector2i(1, 2)), "each species has its own")
	sites.free()



func test_three_nests_decide_a_fate() -> void :
	var sites: = NestSites.new()
	var crab: = _species(&"shore_crab")
	var frog: = _species(&"fern_frog")
	sites.states = {"shore_crab:0:0": {"state": "raided"}, "shore_crab:1:0": {"state": "raided"}, 
		"fern_frog:0:0": {"state": "allied"}, "fern_frog:3:1": {"trust": 40.0, "seen": true}}
	assert_false(sites.is_extinct(crab), "two raided: not yet")
	sites.states["shore_crab:5:5"] = {"state": "raided"}
	assert_true(sites.is_extinct(crab), "three raided: extinct")
	assert_false(sites.is_allied_species(frog), "one allied nest isn't the species")
	assert_eq(sites.allied_counts(), {&"fern_frog": 1}, "allied nests by species")
	assert_eq(sites.state_of("fern_frog:3:1").trust, 40.0, "trust kept")
	assert_eq(sites.state_of("nowhere:0:0").left, -1, "a nest you've never been to is whole")
	var copy: = NestSites.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(sites.to_dict())))
	assert_true(copy.is_extinct(crab), "extinction survives a save")
	assert_eq(copy.state_of("fern_frog:3:1").trust, 40.0, "and trust")
	sites.free()
	copy.free()



func test_allies_share_their_food() -> void :
	var t: CreaturePhaseDef = load(TUNING)
	_near(t.ally_rate_at(300.0), t.ally_rate * pow(300.0, t.brood_exponent), 0.01, "ally_rate × Mass^1.2")
	_near(t.ally_rate_at(300.0, true) / t.ally_rate_at(300.0), 1.0 + t.allied_species_bonus, 0.0001, "the species allied: more")
	var members: = t.ally_rate_at(300.0) / t.brood_rate_at(300.0)
	assert_true(members >= 1.5 and members <= 4.0, "one allied nest is worth %.1f brood members" % members)



func test_a_nest_keeps_the_peace_until_attacked() -> void :
	var frog: = _species(&"fern_frog")
	var brain: = CreatureAIBrain.new()
	brain.reset(frog, null, null)
	assert_false(brain.calm or brain.defends, "wildlife by default")
	brain.calm = true
	brain.defends = true
	brain.leash = Vector2(5.0, 5.0)
	brain.leash_radius = 3.0
	var you: = Organism.new()
	brain.on_hit(you)
	assert_false(brain.calm, "attacked by you: no longer calm")
	assert_eq(brain.mode, CreatureAIBrain.Mode.HUNT, "a defender fights back, even a frog")
	assert_true(brain.is_provoked(), "provoked")
	brain.reset(frog, null, null)
	assert_true(brain.leash == Vector2.INF and not brain.defends, "reset for the pool")
	brain.free()
	you.free()



func test_rogues_epics_and_sociable() -> void :
	var rogue: = ContentDB.get_def(&"EventDef", &"rogue") as EventDef
	var epic: = ContentDB.get_def(&"EventDef", &"epic") as EventDef
	assert_true(rogue != null and rogue.min_tier == 2 and rogue.value > 0.0, "the Rogue, from T2, worth DNA")
	assert_true(epic != null and epic.min_tier == 3 and epic.value > rogue.value, "the Epic, from T3, worth more")
	assert_eq(LandEvents.EPIC_MASS, 5.0, "an Epic is five times your Mass (§12)")
	var clutch: = ContentDB.get_def(&"FoodDef", &"egg_clutch") as FoodDef
	assert_true(clutch != null and clutch.has_tag(&"meat") and clutch.dna > 0.0, "an Egg Clutch is meat and DNA")
	var sociable: = ContentDB.get_def(&"UpgradeDef", &"sociable") as UpgradeDef
	assert_true(sociable != null and sociable.category == &"instinct" and sociable.cost_resource == &"dna", "Sociable is a Brain upgrade")
	assert_true(ContentDB.get_def(&"StatDef", &"instinct_sociable") != null, "its stat")
	var t: CreaturePhaseDef = load(TUNING)
	assert_true(t.sociable_delay < NestSites.WINDOW, "Instinct answers in time")
	assert_true(t.sociable_delay - t.sociable_per_level * 2.0 > 0.5, "and never instantly")
	for i in range(1, 5):
		assert_true(InputMap.has_action(StringName("social_%d" % i)), "key %d answers a display" % i)




func test_carrion_pays_the_body_once() -> void :
	var frog: = _species(&"fern_frog")
	var carrion: = ContentDB.get_def(&"FoodDef", &"shore_carrion") as FoodDef
	assert_true(carrion.scales_with_player and carrion.value_exponent > 0.0, "carrion grows with you")
	for mass: float in [30.0, 300.0, 3000.0]:
		var chunk: = CreaturePhase.carrion_chunk(frog, 300.0, 5, carrion, mass)
		_near(chunk * carrion.size_factor(mass) * 5.0, frog.biomass_value(300.0), 1.0, "eaten at %.0f g: five chunks are one frog" % mass)
