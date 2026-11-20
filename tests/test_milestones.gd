@tool
extends McpTestSuite


func suite_name() -> String:
	return "milestones"


func _milestone(id: StringName, stat: StringName, amount: float, dna: float) -> MilestoneDef:
	var m: = MilestoneDef.new()
	m.id = id
	var c: = LifetimeStatAtLeast.new()
	c.stat = stat
	c.amount = amount
	m.condition = c
	var reward: = GrantResourceEffect.new()
	reward.resource = &"dna"
	reward.amount = dna
	m.rewards.append(reward)
	return m


func _tracker() -> MilestoneTracker:
	return MilestoneTracker.new([
		_milestone(&"a", &"food_eaten", 1.0, 5.0), 
		_milestone(&"b", &"food_eaten", 100.0, 10.0), 
		_milestone(&"c", &"grows", 1.0, 1.0), 
	])


func test_completes_and_rewards_once() -> void :
	var tracker: = _tracker()
	var ctx: = DictGameContext.new()
	ctx.lifetime[&"food_eaten"] = 5.0
	var done: = tracker.check(ctx)
	assert_eq(done.size(), 1)
	assert_eq(done[0].id, &"a")
	assert_eq(ctx.get_resource(&"dna"), 5.0)
	assert_true(tracker.check(ctx).is_empty(), "no double completion")
	assert_eq(ctx.get_resource(&"dna"), 5.0, "reward paid once")


func test_upcoming_skips_completed() -> void :
	var tracker: = _tracker()
	var ctx: = DictGameContext.new()
	ctx.lifetime[&"food_eaten"] = 1.0
	tracker.check(ctx)
	var next: = tracker.upcoming(2)
	assert_eq(next.size(), 2)
	assert_eq(next[0].id, &"b")
	assert_eq(next[1].id, &"c")


func test_save_round_trip_does_not_repay() -> void :
	var tracker: = _tracker()
	var ctx: = DictGameContext.new()
	ctx.lifetime[&"food_eaten"] = 1.0
	tracker.check(ctx)
	var restored: = _tracker()
	restored.load_ids(SaveCodec.decode(SaveCodec.encode({"m": tracker.to_ids()})).m)
	assert_true(restored.is_completed(&"a"))
	assert_true(restored.check(ctx).is_empty())
	assert_eq(restored.completed_count(), 1)


func test_reward_text() -> void :
	assert_eq(_milestone(&"x", &"s", 1.0, 25.0).reward_text(), "+25 DNA")
