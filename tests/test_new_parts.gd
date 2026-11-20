@tool
extends McpTestSuite






func suite_name() -> String:
	return "new_parts"


func _field() -> CreatureField:
	return track(CreatureField.new()) as CreatureField


func _creature(field: CreatureField, id: StringName, size: float, at: Vector2) -> Organism:
	return field.spawn_at(load("res://content/micro/creatures/%s.tres" % id) as CreatureDef, size, at, 0, 0.0)


func _player(field: CreatureField, size: float, extra: Dictionary = {}) -> Organism:
	var p: = track(Organism.new()) as Organism
	p.size = size
	p.radius = MicroRules.radius_for_size(size)
	p.max_hp = 100.0
	p.hp = 50.0
	var stats: = {&"bite_damage": 2.0, &"contact_damage": 1.5, &"pierce_damage": 1.2, &"pierce_drain": 0.3, 
		&"shock_damage": 1.0, &"move_speed": 4.0, &"weapon_damage_mult": 1.0}
	stats.merge(extra, true)
	p.stat_source = func(id: StringName) -> float: return float(stats.get(id, 0.0))
	field.player = p
	return p



func _tip(field: CreatureField, part: StringName, at: Vector2) -> void :
	var weapons: = PlayerWeapons.new()
	var tip: = PlayerWeapons.Tip.new()
	tip.part = load("res://content/micro/parts/%s.tres" % part) as PartDef
	tip.radius = float(PlayerWeapons.TIP_RADIUS[tip.part.weapon])
	tip.local = at / field.player.radius
	tip.world = at
	tip.previous = at
	weapons.tips.append(tip)
	field.player_weapons = weapons


func test_proboscis_reaches_far_and_drains() -> void :
	assert_gt(PartVisuals.tip_reach(PartDef.Visual.PROBOSCIS), PartVisuals.tip_reach(PartDef.Visual.JAW) * 2.0, "reaches far past a jaw")
	var proboscis: = load("res://content/micro/parts/proboscis.tres") as PartDef
	assert_eq(Diet.from_mouths([proboscis.diet_tag]), Diet.OMNIVORE, "an omnivore's mouth")
	var field: = _field()
	var player: = _player(field, 10.0)
	var at: = Vector2(0.0, player.radius * 1.9)
	var peer: = _creature(field, &"rotifer", 10.0, at)
	_tip(field, &"proboscis", at)
	field.resolve_contacts(0.016)
	var damage: = 1.2 * 10.0
	assert_true(is_equal_approx(peer.hp, peer.max_hp - damage), "a stab of pierce_damage × Size")
	assert_true(is_equal_approx(player.hp, 50.0 + damage * 0.3), "drains 30%% of it (hp %.1f)" % player.hp)


func test_electric_organ_stuns() -> void :
	var field: = _field()
	var player: = _player(field, 10.0)
	var at: = Vector2(player.radius * 1.2, 0.0)
	var peer: = _creature(field, &"rotifer", 10.0, at)
	peer.attack_cooldown = 0.0
	_tip(field, &"electric_organ", at)
	field.resolve_contacts(0.016)
	assert_true(peer.hp < peer.max_hp, "zapped")
	assert_true(peer.stagger_time >= CreatureField.ZAP_STUN - 0.01, "stunned: can't steer or turn")
	assert_true(peer.attack_cooldown >= CreatureField.ZAP_STUN - 0.01, "and can't bite")


func test_venom_ticks_and_kills_count_as_yours() -> void :
	var field: = _field()
	var player: = _player(field, 10.0, {&"venom": 0.6})
	var at: = Vector2(0.0, player.radius * 1.6)
	var peer: = _creature(field, &"flagellate", 9.0, at)
	_tip(field, &"spike", at)
	var killed: = []
	field.killed.connect( func(def: CreatureDef, _s: float, _at: Vector3) -> void : killed.append(def.id))
	field.resolve_contacts(0.016)
	var after_hit: = peer.hp
	assert_gt(peer.poison_time, 0.0, "poisoned")
	field.player_weapons = null
	field.resolve_contacts(1.0)
	assert_true(peer.hp < after_hit or not killed.is_empty(), "the venom works on")
	peer.hp = 0.01
	field.resolve_contacts(0.5)
	assert_eq(killed, [&"flagellate"], "a venom kill is yours")


func test_thorns_prick_a_biting_mouth_not_a_spike() -> void :
	var field: = _field()
	var player: = _player(field, 10.0)
	var bites: = []
	field.player_bitten.connect( func(d: float) -> void : bites.append(d))
	var at: = Vector2(0.0, player.radius * 1.6)
	_creature(field, &"heliozoan", 10.0, at)
	_tip(field, &"spike", at)
	field.resolve_contacts(0.016)
	assert_true(bites.is_empty(), "a spike keeps you clear of the spines")
	var field2: = _field()
	var player2: = _player(field2, 10.0)
	field2.player_bitten.connect( func(d: float) -> void : bites.append(d))
	_creature(field2, &"heliozoan", 10.0, Vector2(0.0, player2.radius * 1.6))
	_tip(field2, &"jaw", Vector2(0.0, player2.radius * 1.6))
	field2.resolve_contacts(0.016)
	assert_eq(bites.size(), 1, "biting it pricks you")


func test_a_water_bear_only_bites_back() -> void :
	var bear: = load("res://content/micro/creatures/tardigrade.tres") as CreatureDef
	assert_true(bear.passive and bear.role == CreatureDef.Role.PREDATOR)
	var field: = _field()
	var player: = _player(field, 100.0)
	var c: = _creature(field, &"tardigrade", 100.0, Vector2.ZERO)
	var variant: BodyVariant = (c.body as CellBody).variant
	var mouth: = BodyShape.point_to_world(variant.mouth_point(), c.plane_position(), c.body.rotation.y, c.radius)
	player.set_plane_position(mouth + (mouth - c.plane_position()).normalized() * player.radius * 0.9)
	var bites: = []
	field.player_bitten.connect( func(d: float) -> void : bites.append(d))
	c.attack_cooldown = 0.0
	field.resolve_contacts(0.016)
	assert_true(bites.is_empty(), "it doesn't start a fight")
	(c.brain as CreatureAIBrain).on_hit(player)
	c.attack_cooldown = 0.0
	field.resolve_contacts(0.016)
	assert_eq(bites.size(), 1, "it bites back once struck")


func test_nothing_swallows_the_apex() -> void :
	var field: = _field()
	_player(field, 1.0).set_plane_position(Vector2(500.0, 500.0))
	var apex: = _creature(field, &"vent_leviathan", 100.0, Vector2.ZERO)
	var worm: = _creature(field, &"nematode", 300.0, Vector2(1.0, 0.0))
	worm.energy = 0.0
	field.resolve_contacts(0.016)
	assert_false(apex.frozen, "the Leviathan isn't swallowed by a cell three times its Size")
	var brain: = worm.brain as CreatureAIBrain
	brain.set(&"_think", 0.0)
	brain.get_move_intent(worm, 0.016)
	assert_ne(brain.target(), apex, "nor hunted")


func test_a_lure_draws_small_prey() -> void :
	var field: = _field()
	var player: = _player(field, 10.0)
	var prey: = _creature(field, &"archaea", 1.0, Vector2(player.radius * 3.0, 0.0))
	assert_false(field.is_lured(prey), "no lure, no pull")
	field.lure_radius = player.radius * 4.0
	assert_true(field.is_lured(prey), "within the lure's reach")
	var peer: = _creature(field, &"rotifer", 10.0, Vector2(0.0, player.radius * 3.0))
	assert_false(field.is_lured(peer), "only cells small enough to swallow")
	var brain: = prey.brain as CreatureAIBrain
	brain.set(&"_think", 0.0)
	var intent: = brain.get_move_intent(prey, 0.016)
	assert_gt(intent.dot((player.plane_position() - prey.plane_position()).normalized()), 0.0, "swims toward the light")
