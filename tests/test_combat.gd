@tool
extends McpTestSuite




func suite_name() -> String:
	return "combat"


func _disc_at(center: Vector2, r: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(center.x, center.y, r)])


func test_swept_hit_catches_a_fast_tip() -> void :
	var target: = _disc_at(Vector2(0.0, 5.0), 0.5)
	assert_true(Combat.swept_hit(target, Vector2(0.0, 0.0), Vector2(0.0, 10.0), 0.1), 
		"a tip that jumps past the target in one frame still hits")
	assert_false(Combat.swept_hit(target, Vector2(2.0, 0.0), Vector2(2.0, 10.0), 0.1), "a miss is a miss")
	assert_true(Combat.swept_hit(target, Vector2(0.0, 4.7), Vector2(0.0, 4.7), 0.1), "a still tip inside it hits")


func test_ram_scales_with_closing_speed() -> void :
	assert_eq(Combat.ram_factor(0.0, 4.0), 0.4, "a nudge still stings a little")
	assert_eq(Combat.ram_factor(4.0, 4.0), 1.0)
	assert_eq(Combat.ram_factor(12.0, 4.0), 2.0, "a Dash hits about twice as hard, capped")




func test_dash_reach_grows_slowly_with_speed() -> void :
	var dash: GDScript = load("res://phases/micro/abilities/dash_ability.gd")
	assert_eq(dash.burst(4.0, 4.0), 2.4, "2.4× at the start")
	assert_eq(dash.burst(2.0, 4.0), 2.4, "and below it")
	var late: float = dash.burst(16.0, 4.0)
	assert_true(late > 1.4 and late < 1.6, "about 1.5× at four times the speed (%.2f)" % late)
	var extra_start: = (2.4 - 1.0) * 4.0
	var extra_late: = (late - 1.0) * 16.0
	assert_true(extra_late < extra_start * 1.6, "a fast cell's Dash adds little more than a new one's (%.1f vs %.1f)" % [extra_late, extra_start])
	assert_true(late * 16.0 > 2.4 * 4.0, "still further than a slow cell's")


func test_knockback_favours_the_heavier() -> void :
	var light: = Combat.knockback(Vector2(1.0, 0.0), 6.0, 1.0, 2.0, 1.0)
	var heavy: = Combat.knockback(Vector2(1.0, 0.0), 6.0, 1.0, 1.0, 4.0)
	assert_gt(light.length(), heavy.length())
	assert_true(light.normalized().is_equal_approx(Vector2(1.0, 0.0)))


func test_cooldowns_are_per_kind_and_target() -> void :
	var c: = Combat.Cooldowns.new()
	c.start(PartDef.Weapon.BITE, 7, 0.9)
	assert_false(c.ready(PartDef.Weapon.BITE, 7), "the same weapon can't hit the same target again yet")
	assert_true(c.ready(PartDef.Weapon.RAM, 7), "another kind of weapon can")
	assert_true(c.ready(PartDef.Weapon.BITE, 8), "and the same weapon can hit someone else")
	c.tick(1.0)
	assert_true(c.ready(PartDef.Weapon.BITE, 7))


func test_knockback_staggers_and_keeps_facing() -> void :
	var o: = Organism.new()
	o.stat_source = func(stat: StringName) -> float: return 3.0 if stat == &"water_drag" else 4.0
	o.apply_knockback(Vector2(5.0, 0.0), 0.25)
	assert_eq(o.velocity, Vector2(5.0, 0.0))
	assert_eq(o.stagger_time, 0.25)
	o.free()


func test_knocked_back_cells_keep_facing_their_way() -> void :


	var o: = Organism.new()
	o.stat_source = func(stat: StringName) -> float: return 20.0 if stat == &"turn_rate" else 4.0
	o.body = Node3D.new()
	o.add_child(o.body)
	o.steer_override = func(_o: Organism, _dt: float) -> Vector2: return Vector2(0.0, 1.0)
	o.apply_knockback(Vector2(0.0, -30.0), 0.05)
	for i in 30:
		o._process(1.0 / 30.0)
	assert_true(o.velocity.y < 0.0, "still sliding backward (%s)" % o.velocity)
	assert_true(o.facing().dot(Vector2(0.0, 1.0)) > 0.99, "facing its way, not the push (%s)" % o.facing())
	o.steer_override = Callable()
	var before: = o.facing()
	o.velocity = Vector2(25.0, 0.0)
	for i in 30:
		o._process(1.0 / 30.0)
	assert_true(o.facing().dot(before) > 0.99, "with nowhere to go it holds its heading (%s)" % o.facing())
	o.free()


func test_weapon_tips_sit_past_the_membrane() -> void :
	var variant: = BodyVariant.for_plan(BodyPlan.default_player())
	var jaw: = PartDef.new()
	jaw.weapon = PartDef.Weapon.BITE
	jaw.visual = PartDef.Visual.JAW
	var filter: = PartDef.new()
	filter.visual = PartDef.Visual.FILTER
	var weapons: = PlayerWeapons.new()
	weapons.rebuild({&"front": {"part": jaw, "level": 1}, &"rear": {"part": filter, "level": 1}}, variant)
	assert_eq(weapons.tips.size(), 1, "only weapon parts get a tip")
	var tip: = weapons.tips[0]
	var socket: Vector3 = variant.socket_transform(&"front").position
	assert_gt(tip.local.length(), Vector2(socket.x, socket.z).length(), "the bite reaches past the outline")
	assert_gt(tip.local.y, 0.0, "a front jaw bites forward")


func test_weapon_dps_from_stats() -> void :
	var variant: = BodyVariant.for_plan(BodyPlan.default_player())
	var spike: = PartDef.new()
	spike.weapon = PartDef.Weapon.RAM
	spike.visual = PartDef.Visual.SPIKE
	spike.strike_cooldown = 0.5
	var weapons: = PlayerWeapons.new()
	weapons.rebuild({&"front": {"part": spike, "level": 1}}, variant)
	var stats: = {&"contact_damage": 2.0, &"weapon_damage_mult": 1.0}
	var stat: = func(id: StringName) -> float: return float(stats.get(id, 0.0))
	assert_eq(weapons.dps(stat, 10.0), 40.0, "2 × Size 10 per hit, twice a second")
	stats[&"weapon_damage_mult"] = 1.5
	assert_eq(weapons.dps(stat, 10.0), 60.0, "weapon damage multiplier (Serrated Edges, Hardened Edges)")
