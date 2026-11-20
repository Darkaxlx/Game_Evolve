@tool
extends McpTestSuite




const TUNING: = "res://content/global/phases/creature.tres"
const LAND_SPECIES: = [&"sand_hopper", &"bristle_worm", &"mudskipper", &"shore_crab", &"sea_scorpion", 
	&"springtail", &"millipede", &"fern_frog", &"giant_scorpion"]


func suite_name() -> String:
	return "land_life"


func _near(actual: float, expected: float, tolerance: float, msg: String) -> void :
	assert_true(absf(actual - expected) <= tolerance, "%s (got %.4f, expected %.4f)" % [msg, actual, expected])


func _species() -> Array:
	return ContentDB.for_phase(&"CreatureDef", &"creature")


func test_every_land_species_has_a_body_that_walks() -> void :
	var ids: = _species().map( func(d: CreatureDef) -> StringName: return d.id)
	for id in LAND_SPECIES:
		assert_true(ids.has(id), "%s lives on land" % id)
	assert_false(ContentDB.for_phase(&"CreatureDef", &"micro").any( func(d: CreatureDef) -> bool: return LAND_SPECIES.has(d.id)), 
		"and only there")
	var field: = LandCreatureField.new()
	field.tuning = load(TUNING)
	for def: CreatureDef in _species():
		assert_false(def.zones.is_empty(), "%s keeps to its zones" % def.id)
		for zone in def.zones:
			assert_true(ContentDB.get_def(&"ZoneDef", zone) != null, "%s's zone %s exists" % [def.id, zone])
		var look: = field.look_of(def)
		assert_true((look.body as PrimBody).shapes.size() > 0, "%s has a body" % def.id)
		assert_true((look.legs as Array).size() > 0, "%s has limbs" % def.id)
		var body: = CreatureBody.new()
		body.set_design(look.body, look.legs, true, look.ground)
		assert_true(body.rig.legs.size() >= 2, "%s's legs hang from it (%d)" % [def.id, body.rig.legs.size()])
		for leg: LegRig.Leg in body.rig.legs:
			if not leg.free:
				_near(leg.toe0.y + body.rig.lift, 0.0, 0.001, "%s stands on the ground" % def.id)
		body.free()
	field.free()



func test_a_species_is_built_once() -> void :
	var field: = LandCreatureField.new()
	field.tuning = load(TUNING)
	var crab: = ContentDB.get_def(&"CreatureDef", &"shore_crab") as CreatureDef
	var look: = field.look_of(crab)
	var a: = CreatureBody.new()
	a.set_design(look.body, look.legs, false, look.ground, "test:crab")
	var b: = CreatureBody.new()
	b.set_design(look.body, look.legs, false, look.ground, "test:crab")
	assert_true(a.torso().mesh == b.torso().mesh, "the same mesh")
	assert_eq(a.rig.legs.size(), b.rig.legs.size(), "the same legs")
	a.free()
	b.free()
	field.free()




func test_fights_stay_fair_at_any_mass() -> void :
	var base: = func(stat: StringName) -> float: return 1.0
	for mass in [20.0, 250.0, 3000.0]:
		var hp: = MicroRules.max_hp(mass, base)
		for def: CreatureDef in _species():
			if def.role != CreatureDef.Role.PREDATOR:
				continue
			var bites: = hp / def.bite_damage(mass * 2.0)
			assert_true(bites >= 2.0 and bites <= 8.0, "%s at %d g: %.1f bites" % [def.id, mass, bites])
			if def.lunge_windup > 0.0:
				var lunge: = def.bite_dps(mass * 2.0) * def.lunge_damage_seconds
				assert_true(lunge < hp, "%s's lunge alone doesn't down you" % def.id)



func test_the_beach_and_thicket_are_alive() -> void :
	for zone: StringName in [&"shoreline", &"fern_thicket"]:
		var pool: = EcosystemPlanner.plane_pool(_species(), 1).filter( func(d: CreatureDef) -> bool: return d.zones.has(zone))
		for mass in [20.0, 120.0]:
			for band: Array in LandCreatureField.BANDS:
				var ratio: Vector2 = band[1]
				var small: bool = band[0] == &"prey" or band[0] == &"swarm"
				var pick: = EcosystemPlanner.pick(pool, mass * ratio.x, mass * ratio.y, not small)
				assert_false(pick.is_empty(), "%s at %d g: something %s" % [zone, mass, band[0]])
	var t2: = EcosystemPlanner.plane_pool(_species(), 2).filter( func(d: CreatureDef) -> bool: return d.zones.has(&"fern_thicket"))
	assert_true(t2.any( func(d: CreatureDef) -> bool: return d.id == &"giant_scorpion"), "T2 brings the Giant Scorpion")




func test_weapon_parts_strike_from_where_they_sit() -> void :
	var jaw: = ContentDB.get_def(&"PartDef", &"fanged_jaw") as PartDef
	var horns: = ContentDB.get_def(&"PartDef", &"horns") as PartDef
	var weapons: = PlayerWeapons.new()
	weapons.rebuild_placed([
		{"def": jaw, "p": Vector3(0, 0, 1.0), "n": Vector3.BACK, "mirror": false, "level": 1}, 
		{"def": horns, "p": Vector3(0.8, 0.2, 0.2), "n": Vector3.RIGHT, "mirror": true, "level": 1, "size": 2.0}, 
	], 0.9)
	assert_eq(weapons.tips.size(), 3, "a jaw and a pair of horns")
	assert_true(weapons.tips[0].local.y > 0.9, "the jaw bites ahead")
	assert_true(weapons.tips[1].local.x > 0.7 and weapons.tips[2].local.x < -0.7, "a horn each side")
	var small: = PlayerWeapons.new()
	small.rebuild_placed([{"def": horns, "p": Vector3(0.8, 0.2, 0.2), "n": Vector3.RIGHT, "mirror": false, "level": 1}], 0.9)
	assert_true(weapons.tips[1].local.x > small.tips[0].local.x, "bigger horns reach further")


func test_land_abilities_come_from_parts() -> void :
	var abilities: = ContentDB.for_phase(&"AbilityDef", &"creature")
	var ids: = abilities.map( func(a: AbilityDef) -> StringName: return a.id)
	for pair: Array in [[&"sprawling_legs", &"land_dash"], [&"haunches", &"pounce"], [&"musk_gland", &"musk_cloud"]]:
		var part: = ContentDB.get_def(&"PartDef", pair[0]) as PartDef
		assert_eq(part.ability, pair[1], "%s gives %s" % pair)
		assert_true(ids.has(pair[1]), "%s is a land ability" % pair[1])
	for a: AbilityDef in abilities:
		assert_true(a.behavior != null and a.behavior.new() is AbilityBehavior, "%s does something" % a.id)
	assert_false(ids.has(&"dash"), "the tide pool's Dash stays there")

	var attack: = ContentDB.get_def(&"AbilityDef", &"attack") as AbilityDef
	assert_true(attack != null and ids.has(&"attack"), "Attack is a land ability")
	assert_true(InputMap.has_action(attack.input_action), "on its own key (%s)" % attack.key_hint)


func test_land_events() -> void :
	for id: StringName in [&"fruit_drop", &"glow_beetle"]:
		var def: = ContentDB.get_def(&"EventDef", id) as EventDef
		assert_true(def != null and ContentDB.phase_of(def) == &"creature", "%s is a land event" % id)
	assert_eq((ContentDB.get_def(&"EventDef", &"fruit_drop") as EventDef).min_tier, 1, "fruit from the first Tier")
	assert_eq((ContentDB.get_def(&"EventDef", &"glow_beetle") as EventDef).min_tier, 2, "the beetle from T2")
	for id: StringName in [&"fallen_fruit", &"grubs", &"scraps"]:
		assert_true(ContentDB.get_def(&"FoodDef", id) != null, "%s exists" % id)
	assert_true(Diet.digests(Diet.HERBIVORE, (ContentDB.get_def(&"FoodDef", &"scraps") as FoodDef).tags)
		and Diet.digests(Diet.CARNIVORE, (ContentDB.get_def(&"FoodDef", &"scraps") as FoodDef).tags), 
		"anyone can pick their Scraps back up")
