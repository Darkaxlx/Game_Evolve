@tool
extends McpTestSuite


func suite_name() -> String:
	return "stat_block"


func _mod(stat: StringName, op: StatModifierEffect.Op, value: float) -> Dictionary:
	return {"stat": stat, "op": op, "value": value}


func test_base_value() -> void :
	var block: = StatBlock.new()
	block.set_base(&"move_speed", 4.0)
	assert_eq(block.get_value(&"move_speed"), 4.0)
	assert_eq(block.get_value(&"unknown"), 0.0)


func test_stacking_order() -> void :
	var block: = StatBlock.new()
	block.set_base(&"s", 10.0)
	block.set_source(&"a", [_mod(&"s", StatModifierEffect.Op.FLAT, 2.0)])
	block.set_source(&"b", [_mod(&"s", StatModifierEffect.Op.ADD_PCT, 0.5)])
	block.set_source(&"c", [_mod(&"s", StatModifierEffect.Op.ADD_PCT, 0.25), _mod(&"s", StatModifierEffect.Op.MULT, 2.0)])

	assert_true(is_equal_approx(block.get_value(&"s"), 42.0))


func test_replacing_and_removing_a_source() -> void :
	var block: = StatBlock.new()
	block.set_base(&"s", 1.0)
	block.set_source(&"upgrade:x", [_mod(&"s", StatModifierEffect.Op.ADD_PCT, 1.0)])
	assert_true(is_equal_approx(block.get_value(&"s"), 2.0))
	block.set_source(&"upgrade:x", [_mod(&"s", StatModifierEffect.Op.ADD_PCT, 2.0)])
	assert_true(is_equal_approx(block.get_value(&"s"), 3.0), "replace, not accumulate")
	block.remove_source(&"upgrade:x")
	assert_true(is_equal_approx(block.get_value(&"s"), 1.0))


func test_change_signal_fires_with_new_value() -> void :
	var block: = StatBlock.new()
	block.set_base(&"s", 1.0)
	var seen: = {}
	block.stat_changed.connect( func(stat: StringName, value: float) -> void : seen[stat] = value)
	block.set_source(&"p", [_mod(&"s", StatModifierEffect.Op.MULT, 3.0)])
	assert_has_key(seen, "s")
	assert_true(is_equal_approx(float(seen.get(&"s", 0.0)), 3.0))


func test_stat_modifier_effect_levels() -> void :
	var effect: = StatModifierEffect.new()
	effect.stat = &"grow_cost_mult"
	effect.op = StatModifierEffect.Op.MULT
	effect.value = 0.97
	var mods: = effect.get_stat_modifiers(3)
	assert_eq(mods.size(), 1)
	assert_true(is_equal_approx(float(mods[0].value), pow(0.97, 3)))
	assert_true(effect.get_stat_modifiers(0).is_empty(), "level 0 contributes nothing")
	effect.op = StatModifierEffect.Op.ADD_PCT
	effect.value = 0.15
	assert_eq(effect.format_total(3), "+45%")
