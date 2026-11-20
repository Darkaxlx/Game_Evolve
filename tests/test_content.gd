@tool
extends McpTestSuite


var _scan: Dictionary


func suite_name() -> String:
	return "content"


func suite_setup(_ctx: Dictionary) -> void :
	_scan = ContentScanner.scan()


func _all(type: StringName) -> Array:
	return (_scan.by_type.get(type, {}) as Dictionary).values()



func _by_stage(type: StringName) -> Dictionary:
	var out: = {}
	for def: BaseDef in _all(type):
		var stage: = ContentDB.phase_of(def)
		if not out.has(stage):
			out[stage] = []
		out[stage].append(def)
	return out


func _stat_ids() -> Dictionary:
	var ids: = {}
	for def: StatDef in _all(&"StatDef"):
		ids[def.id] = true
	return ids


func test_scan_has_no_errors() -> void :
	assert_eq(Array(_scan.errors), [], "duplicate or empty ids")
	assert_gt(int(_scan.count), 0, "content was found")


func test_core_content_exists() -> void :
	for type in [&"ResourceDef", &"StatDef", &"PhaseDef", &"MicroPhaseDef", &"FoodDef", &"TierDef", &"UpgradeDef", &"FeatureDef"]:
		assert_gt(_all(type).size(), 0, "%s definitions exist" % type)


func test_subclasses_are_indexed_under_their_base() -> void :
	var phases: Dictionary = _scan.by_type.get(&"PhaseDef", {})
	assert_true(phases.has(&"micro"), "MicroPhaseDef 'micro' is reachable as a PhaseDef")


func test_stat_modifiers_reference_real_stats() -> void :
	var stats: = _stat_ids()
	for def: UpgradeDef in _all(&"UpgradeDef"):
		for effect in def.effects:
			assert_true(effect != null, "%s has a null effect" % def.id)
			if effect is StatModifierEffect:
				var stat: StringName = (effect as StatModifierEffect).stat
				assert_true(stats.has(stat), "%s modifies unknown stat '%s'" % [def.id, stat])


func test_upgrade_costs_are_sane() -> void :
	for def: UpgradeDef in _all(&"UpgradeDef"):
		assert_true(def.base_cost > 0.0 and is_finite(def.base_cost), "%s base cost" % def.id)
		assert_true(def.cost_growth >= 1.0, "%s cost growth >= 1" % def.id)
		assert_true(def.max_level != 0, "%s max_level is not 0" % def.id)


func test_tiers_reference_foods() -> void :
	for tier: TierDef in _all(&"TierDef"):
		assert_false(tier.food_spawns.is_empty(), "%s spawns something" % tier.id)
		for entry in tier.food_spawns:
			assert_true(entry != null and entry.food != null, "%s has a spawn entry without food" % tier.id)
			assert_true(entry.food.value > 0.0, "%s food value > 0" % entry.food.id)


func test_tier_gates_increase() -> void :
	var by_stage: = _by_stage(&"TierDef")
	for stage in by_stage:
		var tiers: Array = by_stage[stage]
		tiers.sort_custom( func(a: TierDef, b: TierDef) -> bool: return a.index < b.index)
		assert_eq((tiers[0] as TierDef).index, 1, "%s's tiers start at 1" % stage)
		for i in range(1, tiers.size()):
			var prev: TierDef = tiers[i - 1]
			var cur: TierDef = tiers[i]
			assert_eq(cur.index, prev.index + 1, "%s's tier indices are consecutive" % stage)
			assert_true(cur.size_gate > prev.size_gate, "%s gate above %s" % [cur.id, prev.id])
			assert_true(cur.biome_scale >= prev.biome_scale, "%s biomes not smaller" % cur.id)


func test_species_cover_every_tier() -> void :

	var species: = _by_stage(&"CreatureDef")
	var by_stage: = _by_stage(&"TierDef")
	for stage in by_stage:
		if not species.has(stage):
			continue
		for tier: TierDef in by_stage[stage]:
			var pool: = EcosystemPlanner.plane_pool(species[stage], tier.index)
			assert_false(pool.is_empty(), "%s tier %d has species on the plane" % [stage, tier.index])


func test_creatures_are_sane() -> void :
	for c: CreatureDef in _all(&"CreatureDef"):
		assert_gt(c.size, 0.0, "%s size" % c.id)
		assert_true(c.size_min <= c.size and c.size <= c.size_max, "%s typical size inside its range" % c.id)
		assert_gt(c.speed, 0.0, "%s speed" % c.id)
		assert_gt(c.biomass_value(), 0.0, "%s gives Biomass" % c.id)
		if c.role == CreatureDef.Role.PREDATOR:
			assert_gt(c.bite_dps(), 0.0, "predator %s bites" % c.id)
			assert_gt(c.chase_duration, 0.0, "predator %s chases" % c.id)


func test_zones_cover_the_biome_range() -> void :
	var by_stage: = _by_stage(&"ZoneDef")
	for stage in by_stage:
		var zones: Array = by_stage[stage]
		zones.sort_custom( func(a: ZoneDef, b: ZoneDef) -> bool: return a.range_min < b.range_min)
		var edge: = 0.0
		for z: ZoneDef in zones:
			assert_true(is_equal_approx(z.range_min, edge), "%s starts where the last zone ended" % z.id)
			assert_true(z.range_max > z.range_min, "%s has width" % z.id)
			edge = z.range_max
		assert_true(is_equal_approx(edge, 1.0), "%s's zones cover 0..1" % stage)


func test_ecosystem_roles() -> void :
	for c: CreatureDef in _all(&"CreatureDef"):
		assert_true(c.hunts or not c.diet.is_empty(), "%s eats something" % c.id)
		if c.role == CreatureDef.Role.PREDATOR:
			assert_true(c.hunts or c.passive, "predator %s hunts (or only fights back)" % c.id)


func test_milestones_have_conditions_and_rewards() -> void :
	for m: MilestoneDef in _all(&"MilestoneDef"):
		assert_true(m.condition != null, "%s has a condition" % m.id)
		for r in m.rewards:
			assert_true(r != null, "%s has no null rewards" % m.id)


func test_parts_are_valid() -> void :
	var stats: = _stat_ids()
	var parts: = _all(&"PartDef")
	assert_gt(parts.size(), 0, "parts exist")
	for p: PartDef in parts:
		assert_false(p.socket_tags.is_empty(), "%s fits somewhere" % p.id)
		assert_true(p.unlock_cost >= 0.0 and p.max_level >= 1, "%s costs" % p.id)

		var leg: = p as LegPartDef
		if leg != null:
			assert_true(leg.leg_length > 0.0 and leg.land_speed > 0.0, "%s is a leg you can walk on" % p.id)
		else:

			assert_false(p.effects.is_empty() and p.ability == &"" and p.skills.is_empty(), "%s does something" % p.id)
		for e in p.effects + p.per_level_effects:
			assert_true(e != null, "%s has no null effects" % p.id)
			if e is StatModifierEffect:
				assert_true(stats.has((e as StatModifierEffect).stat), "%s modifies unknown stat %s" % [p.id, (e as StatModifierEffect).stat])


func test_granted_parts_exist() -> void :
	var parts: Dictionary = _scan.by_type.get(&"PartDef", {})
	for m: MilestoneDef in _all(&"MilestoneDef"):
		for r in m.rewards:
			if r is GrantPartEffect:
				assert_true(parts.has((r as GrantPartEffect).part), "%s grants a real part" % m.id)


func test_events_are_sane() -> void :
	var events: Dictionary = _scan.by_type.get(&"EventDef", {})
	assert_true(events.has(&"nutrient_bloom") and events.has(&"mutagen"), "M4 events exist")
	for e: EventDef in events.values():
		assert_true(e.interval_min > 0.0 and e.interval_max >= e.interval_min, "%s interval" % e.id)
		assert_gt(e.duration, 0.0, "%s lasts" % e.id)


func test_instinct_upgrades_cost_dna() -> void :
	var count: = 0
	for def: UpgradeDef in _all(&"UpgradeDef"):
		if def.category == &"instinct":
			count += 1
			assert_eq(def.cost_resource, &"dna", "%s is bought with DNA" % def.id)
	assert_gt(count, 0, "Instinct upgrades exist")
	var core: UpgradeDef = (_scan.by_type.get(&"UpgradeDef", {}) as Dictionary).get(&"instinct_core")
	assert_true(core != null and core.max_level == 1, "Instinct itself is a one-time purchase")


func test_drop_foods_exist() -> void :
	var foods: Dictionary = _scan.by_type.get(&"FoodDef", {})
	assert_true(foods.has(&"biomass_orb"), "Rupture needs biomass_orb")
	assert_true(foods.has(&"carrion"), "kills need carrion")
	var orb: FoodDef = foods.get(&"biomass_orb")
	assert_false(orb.apply_multipliers, "orbs return exactly what was lost")
	assert_gt(orb.lifetime, 0.0, "orbs dissolve")


func test_part_abilities_exist() -> void :
	var abilities: Dictionary = _scan.by_type.get(&"AbilityDef", {})
	for p: PartDef in _all(&"PartDef"):
		if p.ability != &"":
			assert_true(abilities.has(p.ability), "%s grants a real ability (%s)" % [p.id, p.ability])


func test_zone_references_exist() -> void :
	var zones: Dictionary = _scan.by_type.get(&"ZoneDef", {})
	for tier: TierDef in _all(&"TierDef"):
		for entry in tier.food_spawns:
			assert_true(entry.zone == &"" or zones.has(entry.zone), "%s spawns in a real zone" % tier.id)
	for c: CreatureDef in _all(&"CreatureDef"):
		assert_true(c.home_zone == &"" or zones.has(c.home_zone), "%s's home zone exists" % c.id)
	for e: EventDef in _all(&"EventDef"):
		assert_true(e.zone == &"" or zones.has(e.zone), "%s's zone exists" % e.id)




func test_all_seven_tiers() -> void :
	var tiers: Array = _by_stage(&"TierDef").get(&"micro", [])
	assert_eq(tiers.size(), 7, "T1–T7")
	for tier: TierDef in tiers:
		if tier.index >= 4:
			assert_eq(tier.external_sockets, 11 if tier.index >= 6 else 8, "T%d's sockets" % tier.index)
			assert_eq(tier.internal_slots, 4)
	assert_eq(Sockets.EXTERNAL_ORDER.size(), 11, "every socket a Tier can have")


func test_phase_scenes_exist() -> void :
	for phase: PhaseDef in _all(&"PhaseDef"):
		assert_true(ResourceLoader.exists(phase.scene_path), "%s scene %s exists" % [phase.id, phase.scene_path])
