@tool
extends McpTestSuite


func suite_name() -> String:
	return "instinct"


func _drive(est: InstinctEstimator, per_second: float, seconds: int, fps: int = 10) -> void :
	for i in seconds * fps:
		est.add(per_second / fps)
		est.advance(1.0 / fps)


func test_running_mean_is_exact_early() -> void :
	var est: = InstinctEstimator.new()
	_drive(est, 10.0, 60)
	assert_true(absf(est.rate - 10.0) < 0.01, "got %f" % est.rate)


func test_follows_a_new_build_over_minutes() -> void :
	var est: = InstinctEstimator.new()
	_drive(est, 10.0, 400)
	_drive(est, 20.0, 300)

	assert_true(est.rate > 15.5 and est.rate < 17.5, "got %f" % est.rate)


func test_no_offline_income_until_sampled() -> void :
	var est: = InstinctEstimator.new()
	_drive(est, 10.0, 10)
	assert_eq(est.offline_rate(1.0), 0.0, "needs 30 s of driving")
	_drive(est, 10.0, 30)
	assert_true(absf(est.offline_rate(0.5) - 5.0) < 0.05, "efficiency scales the rate")
	assert_true(absf(est.offline_rate(3.0) - 10.0) < 0.05, "efficiency caps at 100%")


func test_bad_input_is_ignored() -> void :
	var est: = InstinctEstimator.new()
	est.add(NAN)
	est.add(-5.0)
	est.add(INF)
	est.advance(1.0)
	assert_eq(est.rate, 0.0)





func test_flees_only_predators_after_it_or_close_by() -> void :
	var brain: = InstinctBrain.new()
	var me: = Organism.new()
	me.radius = 1.0
	var big: = Organism.new()
	big.creature = ContentDB.get_def(&"CreatureDef", &"nematode")
	var ai: = CreatureAIBrain.new()
	big.brain = ai
	var fear_range: = 10.0
	assert_false(brain.call(&"_should_flee", me, big, 6.0, fear_range, 3.0), 
		"a predator 6 radii away that isn't after it: no need to run")
	assert_true(brain.call(&"_should_flee", me, big, 1.0, fear_range, 0.0), "right beside it: keep away")
	assert_true(brain.call(&"_should_flee", me, big, 2.5, fear_range, 3.0), 
		"Caution keeps a wider berth from the rest (3 radii at level 3)")
	ai.set(&"_target", me)
	ai.mode = CreatureAIBrain.Mode.HUNT
	assert_true(brain.call(&"_should_flee", me, big, 6.0, fear_range, 0.0), "hunting it: run")
	assert_false(brain.call(&"_should_flee", me, big, 12.0, fear_range, 0.0), "hunting it, but beyond the fear range")
	ai.free()
	big.free()
	me.free()
	brain.free()



func test_a_wounded_cell_is_worth_finishing() -> void :
	var cell: = Organism.new()
	cell.max_hp = 100.0
	cell.hp = 100.0
	assert_eq(InstinctBrain._finish_factor(cell), 1.0, "unhurt: worth what it's worth")
	cell.hp = 50.0
	assert_true(is_equal_approx(InstinctBrain._finish_factor(cell), 2.0), "half its health gone: twice the pull")
	cell.hp = 5.0
	assert_true(is_equal_approx(InstinctBrain._finish_factor(cell), 1.0 / InstinctBrain.MIN_WOUND_SHARE), "capped")
	cell.free()





func test_on_land_a_bigger_predator_is_a_fight() -> void :
	var root: = (Engine.get_main_loop() as SceneTree).root
	var field: = LandCreatureField.new()
	field.tuning = ContentDB.get_def(&"PhaseDef", &"creature") as CreaturePhaseDef
	root.add_child(field)
	var me: = Organism.new()
	me.size = 1000.0
	me.radius = field.tuning.radius_for_mass(me.size)
	me.max_hp = 1000000.0
	me.hp = me.max_hp
	var def: = ContentDB.get_def(&"CreatureDef", &"sailback") as CreatureDef
	var big: = field.spawn_at(def, me.size * 2.5, Vector2(0.0, me.radius * 6.0))
	for swallowable in [true, false]:
		var brain: = InstinctBrain.new()
		brain.creatures = field
		brain.diet = Diet.CARNIVORE
		brain.weapon_dps = 100000.0
		brain.stance = InstinctBrain.Stance.AGGRESSIVE
		brain.swallowable = swallowable
		brain.call(&"_decide", me)
		if swallowable:
			assert_true(brain.mode != InstinctBrain.Mode.HUNT, "tide pool: it could swallow you, no fight")
		else:
			assert_eq(brain.mode, InstinctBrain.Mode.HUNT, "land: you'd win, so fight")
		brain.free()

	var calm: = InstinctBrain.new()
	calm.creatures = field
	calm.diet = Diet.CARNIVORE
	calm.weapon_dps = 100000.0
	calm.swallowable = false
	calm.stance = InstinctBrain.Stance.PASSIVE
	big.set_plane_position(Vector2(0.0, me.radius * 2.0))
	calm.call(&"_decide", me)
	assert_eq(calm.mode, InstinctBrain.Mode.FLEE, "Passive: right beside a predator, it runs")
	calm.mode = InstinctBrain.Mode.HUNT
	assert_false(calm.wants_ability(&"attack"), "Passive never strikes")
	calm.free()
	me.free()
	field.free()




func test_it_remembers_what_it_ran_from() -> void :
	var brain: = InstinctBrain.new()
	var me: = Organism.new()
	me.radius = 1.0
	var big: = Organism.new()
	big.creature = ContentDB.get_def(&"CreatureDef", &"nematode")
	var ai: = CreatureAIBrain.new()
	big.brain = ai
	big.position = Vector3(0.0, 0.0, 12.0)
	assert_false(brain.call(&"_should_flee", me, big, 11.0, 10.0, 0.0), "out of range, and not after it")
	var fled: Dictionary = brain.get(&"_fled")
	fled[big.get_instance_id()] = [Time.get_ticks_msec() + 5000, 9.0]
	assert_true(brain.call(&"_should_flee", me, big, 11.0, 10.0, 0.0), "it ran when it was 9 away: it keeps going")
	big.position = Vector3(0.0, 0.0, 9.0 + InstinctBrain.FLEE_CLEAR_RADII + 1.0)
	assert_false(brain.call(&"_should_flee", me, big, 15.0, 10.0, 0.0), "well clear: it stops")
	var avoid: Array = brain.get(&"_avoid")
	avoid.append([Vector2(0.0, 30.0), 10.0])
	assert_true(brain.call(&"_avoided", Vector2(3.0, 33.0)), "food beside it: left alone")
	assert_false(brain.call(&"_avoided", Vector2(0.0, 0.0)), "food elsewhere: fine")
	ai.free()
	big.free()
	me.free()
	brain.free()


func test_save_round_trip() -> void :
	var est: = InstinctEstimator.new()
	_drive(est, 12.0, 45)
	var back: = InstinctEstimator.new()
	back.from_dict(SaveCodec.decode(SaveCodec.encode(est.to_dict())))
	assert_true(is_equal_approx(back.rate, est.rate))
	assert_true(is_equal_approx(back.sample_seconds, est.sample_seconds))
	assert_gt(back.offline_rate(1.0), 0.0)
