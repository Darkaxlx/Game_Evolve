@tool
extends McpTestSuite


func suite_name() -> String:
	return "conditions"


func _ctx() -> DictGameContext:
	var ctx: = DictGameContext.new()
	ctx.resources[&"biomass"] = 50.0
	ctx.lifetime[&"food_eaten"] = 120.0
	ctx.upgrade_levels[&"metabolism"] = 3
	ctx.flags[&"tutorial_done"] = true
	ctx.phase_values[&"size"] = 5.2
	return ctx


func test_lifetime_stat() -> void :
	var c: = LifetimeStatAtLeast.new()
	c.stat = &"food_eaten"
	c.amount = 100.0
	assert_true(c.is_met(_ctx()))
	c.amount = 200.0
	assert_false(c.is_met(_ctx()))
	assert_true(is_equal_approx(c.progress(_ctx()), 0.6))


func test_resource_and_upgrade_and_flag() -> void :
	var r: = ResourceAtLeast.new()
	r.resource = &"biomass"
	r.amount = 50.0
	assert_true(r.is_met(_ctx()))
	var u: = UpgradeLevelAtLeast.new()
	u.upgrade = &"metabolism"
	u.level = 4
	assert_false(u.is_met(_ctx()))
	var f: = FlagSet.new()
	f.flag = &"tutorial_done"
	assert_true(f.is_met(_ctx()))


func test_phase_value() -> void :
	var p: = PhaseValueAtLeast.new()
	p.key = &"size"
	p.amount = 5.0
	assert_true(p.is_met(_ctx()))


func test_composition() -> void :
	var yes: = FlagSet.new()
	yes.flag = &"tutorial_done"
	var no: = FlagSet.new()
	no.flag = &"never"
	var all: = AllOf.new()
	all.conditions = [yes, no]
	var any: = AnyOf.new()
	any.conditions = [yes, no]
	var inverted: = NotCondition.new()
	inverted.condition = no
	assert_false(all.is_met(_ctx()))
	assert_true(any.is_met(_ctx()))
	assert_true(inverted.is_met(_ctx()))
	assert_true(AllOf.new().is_met(_ctx()), "empty AllOf is met")
	assert_false(AnyOf.new().is_met(_ctx()), "empty AnyOf is not met")


func test_grant_resource_effect() -> void :
	var ctx: = _ctx()
	var e: = GrantResourceEffect.new()
	e.resource = &"dna"
	e.amount = 10.0
	e.apply_once(ctx)
	assert_eq(ctx.get_resource(&"dna"), 10.0)
