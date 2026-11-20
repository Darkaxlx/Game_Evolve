@tool
extends McpTestSuite


func suite_name() -> String:
	return "parts"


func _part(id: StringName, tags: Array[StringName], effects: Array = []) -> PartDef:
	var p: = PartDef.new()
	p.id = id
	p.socket_tags = tags
	p.effects.assign(effects)
	return p


func _mod(stat: StringName, op: StatModifierEffect.Op, value: float) -> StatModifierEffect:
	var e: = StatModifierEffect.new()
	e.stat = stat
	e.op = op
	e.value = value
	return e


func test_copy_factor_falls_off() -> void :
	assert_eq(PartMath.copy_factor(0), 0.0)
	assert_true(is_equal_approx(PartMath.copy_factor(1), 1.0))
	assert_true(is_equal_approx(PartMath.copy_factor(2), 1.6))
	assert_true(is_equal_approx(PartMath.copy_factor(3), 1.96))
	assert_true(PartMath.copy_factor(50) < 2.5, "never reaches the 2.5 limit")


func test_stat_mods_scale_with_copies_and_levels() -> void :
	var p: = _part(&"flagellum", [&"rear"], [_mod(&"move_speed", StatModifierEffect.Op.ADD_PCT, 0.15)])
	p.per_level_effects.append(_mod(&"move_speed", StatModifierEffect.Op.ADD_PCT, 0.08))
	var mods: = PartMath.stat_mods(p, 3, 2)
	assert_eq(mods.size(), 2)
	assert_true(is_equal_approx(float(mods[0].value), 0.15 * 1.6), "base × copies")
	assert_true(is_equal_approx(float(mods[1].value), 0.08 * 1.6 * 2.0), "per level × copies × (level-1)")
	assert_true(PartMath.stat_mods(p, 0, 2).is_empty(), "locked parts do nothing")
	assert_true(PartMath.stat_mods(p, 1, 0).is_empty(), "unplaced parts do nothing")


func test_mult_mods_compound() -> void :
	var p: = _part(&"mito", [&"internal"], [_mod(&"biomass_gain_mult", StatModifierEffect.Op.MULT, 1.25)])
	var mods: = PartMath.stat_mods(p, 1, 2)
	assert_true(is_equal_approx(float(mods[0].value), pow(1.25, 1.6)))


func test_sockets_grow_with_tiers_and_keep_ids() -> void :
	assert_eq(Sockets.available(1, 0), [&"rear"] as Array[StringName])
	var t3: = Sockets.available(5, 2)
	assert_eq(t3.size(), 7)
	assert_true(t3.has(&"rear") and t3.has(&"front") and t3.has(&"int_1"))
	assert_eq(Sockets.tag_of(&"front"), &"front")
	assert_eq(Sockets.tag_of(&"int_0"), &"internal")
	assert_true(Sockets.normal_of(&"front").is_equal_approx(Vector3(0, 0, 1)), "front points along +Z")


func test_placement_rules() -> void :
	var loadout: = PartLoadout.new()
	var jaw: = _part(&"jaw", [&"front"])
	var available: = Sockets.available(3, 0)
	assert_false(loadout.place(&"front", jaw, available), "locked parts can't be placed")
	loadout.unlock(&"jaw")
	assert_false(loadout.place(&"rear", jaw, available), "jaw only fits front")
	assert_false(loadout.place(&"front_l", jaw, available), "socket not available at this tier")
	assert_true(loadout.place(&"front", jaw, available))
	assert_eq(loadout.part_at(&"front"), &"jaw")
	assert_eq(loadout.first_free_socket(jaw, available), &"", "the only front socket is taken")


func test_layouts_swap_and_copy() -> void :
	var loadout: = PartLoadout.new()
	var spike: = _part(&"spike", [&"front", &"side", &"rear"])
	var available: = Sockets.available(3, 0)
	loadout.unlock(&"spike")
	loadout.place(&"rear", spike, available)
	loadout.copy_to_other()
	loadout.place(&"front", spike, available)
	assert_eq(loadout.count_placed(&"spike"), 2)
	assert_eq(loadout.swap(), &"idle")
	assert_eq(loadout.count_placed(&"spike"), 1, "idle layout has its own arrangement")
	loadout.swap()
	assert_eq(loadout.equipped, &"active")


func test_effective_ignores_missing_sockets() -> void :
	var loadout: = PartLoadout.new()
	loadout.unlock(&"spike")
	loadout.layouts[&"active"][&"rear_r"] = &"spike"
	loadout.layouts[&"active"][&"rear"] = &"spike"
	assert_eq(loadout.copies(Sockets.available(3, 0)).get(&"spike", 0), 1, "rear_r only exists at 8 sockets")
	assert_eq(loadout.copies(Sockets.available(8, 0)).get(&"spike", 0), 2)


func test_save_round_trip_keeps_unknown_parts() -> void :
	var loadout: = PartLoadout.new()
	loadout.unlock(&"jaw")
	loadout.set_level(&"jaw", 3)
	loadout.layouts[&"active"][&"front"] = &"jaw"
	loadout.layouts[&"idle"][&"int_0"] = &"future_part"
	loadout.equipped = &"idle"
	loadout.hue = 0.3
	var back: = PartLoadout.new()
	back.from_dict(SaveCodec.decode(SaveCodec.encode(loadout.to_dict())))
	assert_eq(back.level_of(&"jaw"), 3)
	assert_eq(back.equipped, &"idle")
	assert_eq(back.part_at(&"int_0"), &"future_part", "unknown ids survive")
	assert_eq(back.layouts[&"active"][&"front"], &"jaw")
	assert_true(is_equal_approx(back.hue, 0.3))


func test_diet_from_mouths() -> void :
	var jaw: = PartDef.new()
	jaw.diet_tag = &"meat"
	var filter: = PartDef.new()
	filter.diet_tag = &"plant"
	var parts: = {&"jaw": jaw, &"filter_mouth": filter, &"spike": PartDef.new()}
	var resolve: = func(id: StringName) -> PartDef: return parts.get(id)
	assert_eq(PartMath.diet({}, resolve), Diet.GENERALIST)
	assert_eq(PartMath.diet({&"filter_mouth": 1, &"spike": 2}, resolve), Diet.HERBIVORE)
	assert_eq(PartMath.diet({&"jaw": 1}, resolve), Diet.CARNIVORE)
	assert_eq(PartMath.diet({&"jaw": 1, &"filter_mouth": 1}, resolve), Diet.OMNIVORE)
	assert_eq(PartMath.diet({&"jaw": 0}, resolve), Diet.GENERALIST, "unplaced mouths don't count")


func test_generator_rate_matches_gdd() -> void :
	var g: = GeneratorEffect.new()
	g.base_rate = 0.5
	g.size_exponent = 1.5
	g.per_level_bonus = 0.25

	var rate: = g.rate(30.0, 1, PartMath.copy_factor(2), 2.0)
	assert_true(absf(rate - (164.317 * 1.6)) < 0.05, "got %f" % rate)
	assert_eq(g.rate(30.0, 0, 1.0), 0.0, "locked part makes nothing")


func test_part_placed_condition() -> void :
	var ctx: = DictGameContext.new()
	var mouth: = PartPlaced.new()
	mouth.any_of = [&"filter_mouth", &"jaw"]
	assert_false(mouth.is_met(ctx))
	ctx.part_counts[&"jaw"] = 1
	assert_true(mouth.is_met(ctx))
	var grant: = GrantPartEffect.new()
	grant.part = &"flagellum"
	grant.apply_once(ctx)
	assert_eq(ctx.granted_parts, [&"flagellum"] as Array[StringName])
