@tool
extends McpTestSuite





func suite_name() -> String:
	return "fights"


func _field() -> CreatureField:
	return track(CreatureField.new()) as CreatureField


func _creature(field: CreatureField, id: StringName, size: float, at: Vector2) -> Organism:
	return field.spawn_at(load("res://content/micro/creatures/%s.tres" % id) as CreatureDef, size, at, 0, 0.0)


func _player(field: CreatureField, size: float) -> Organism:
	var p: = track(Organism.new()) as Organism
	p.size = size
	p.radius = MicroRules.radius_for_size(size)
	var stats: = {&"bite_damage": 2.0, &"contact_damage": 1.5, &"move_speed": 4.0, &"weapon_damage_mult": 1.0}
	p.stat_source = func(id: StringName) -> float: return float(stats.get(id, 0.0))
	field.player = p
	return p



func _tip_at(field: CreatureField, at: Vector2) -> void :
	var weapons: = PlayerWeapons.new()
	var tip: = PlayerWeapons.Tip.new()
	tip.part = load("res://content/micro/parts/spike.tres") as PartDef
	tip.radius = 0.12
	tip.local = at / field.player.radius
	tip.world = at
	tip.previous = at
	weapons.tips.append(tip)
	field.player_weapons = weapons


func test_a_weapon_tip_swallows_what_you_can_engulf() -> void :
	var field: = _field()
	var player: = _player(field, 10.0)

	var at: = Vector2(0.0, player.radius * 1.6)
	var prey: = _creature(field, &"archaea", 2.0, at)
	_tip_at(field, at)
	var swallowed: = []
	var struck: = []
	field.engulfed.connect( func(def: CreatureDef, _s: float, _at: Vector3) -> void : swallowed.append(def.id))
	field.struck.connect( func(target: Organism, _d: float, _kind: int) -> void : struck.append(target))
	field.resolve_contacts(0.016)
	assert_eq(swallowed, [&"archaea"], "swallowed on the tip's touch")
	assert_true(struck.is_empty(), "not struck and knocked away")
	assert_true(prey.frozen, "on its way in")


func test_a_tip_still_strikes_what_is_too_big_to_swallow() -> void :
	var field: = _field()
	var player: = _player(field, 10.0)
	var at: = Vector2(0.0, player.radius * 1.6)
	var peer: = _creature(field, &"archaea", 9.0, at)
	_tip_at(field, at)
	var struck: = []
	field.struck.connect( func(target: Organism, _d: float, _kind: int) -> void : struck.append(target))
	field.resolve_contacts(0.016)
	assert_eq(struck.size(), 1, "a fight, not a meal")
	assert_true(peer.hp < peer.max_hp)




func test_daughter_cells_join_your_fight() -> void :
	var field: = _field()
	var player: = _player(field, 10.0)
	var at: = Vector2(0.0, player.radius * 1.6)
	var peer: = _creature(field, &"archaea", 9.0, at)
	var colony: = track(Colony.new()) as Colony
	colony.phase_def = load("res://content/global/phases/micro.tres") as MicroPhaseDef
	colony.player = player
	colony.creatures = field
	(Engine.get_main_loop() as SceneTree).root.add_child(colony)
	colony.set_count(1)
	assert_true(colony.foe() == null, "nothing to fight yet")
	_tip_at(field, at)
	field.resolve_contacts(0.016)
	assert_eq(colony.foe(), peer, "what you hit is theirs to fight")
	var daughter: Organism = colony.cells()[0]
	daughter.set_plane_position(at + Vector2(peer.radius * 4.0, 0.0))
	var toward: = (daughter.brain as HelperBrain).get_move_intent(daughter, 0.1)
	assert_true(toward.dot((at - daughter.plane_position()).normalized()) > 0.9, "a daughter swims at it")
	daughter.set_plane_position(at + Vector2(peer.radius + daughter.radius * 0.5, 0.0))
	var before: = peer.hp
	colony._nip()
	assert_true(peer.hp < before, "and nips it beside it")
	assert_true(is_equal_approx(colony.hit_damage(), Colony.FIGHT_SHARE * 2.0 * 10.0), "a share of your best hit (bite 2 × Size 10)")




func test_grazers_dont_flee_a_herbivore() -> void :
	var field: = _field()
	var player: = _player(field, 10.0)
	var grazer: = _creature(field, &"archaea", 2.0, Vector2(player.radius * 2.5, 0.0))
	var brain: = grazer.brain as CreatureAIBrain
	brain._decide(grazer)
	assert_eq(brain.mode, CreatureAIBrain.Mode.FLEE, "it runs from you")
	field.player_grazer = true
	brain.mode = CreatureAIBrain.Mode.WANDER
	brain._decide(grazer)
	assert_ne(brain.mode, CreatureAIBrain.Mode.FLEE, "not from a fellow grazer")


func test_predators_bite_cells_their_own_size_down() -> void :
	var field: = _field()
	var rotifer: = _creature(field, &"rotifer", 10.0, Vector2.ZERO)
	var variant: BodyVariant = (rotifer.body as CellBody).variant
	var mouth: = BodyShape.point_to_world(variant.mouth_point(), rotifer.plane_position(), rotifer.body.rotation.y, rotifer.radius)
	var victim: = _creature(field, &"flagellate", 10.0, mouth + (mouth - rotifer.plane_position()).normalized() * 0.5)
	var brain: = rotifer.brain as CreatureAIBrain
	brain.set(&"_target", victim)
	brain.mode = CreatureAIBrain.Mode.HUNT
	var dead: = []
	field.died.connect( func(def: CreatureDef, _s: float, _at: Vector3) -> void : dead.append(def.id))
	rotifer.attack_cooldown = 0.0
	field.resolve_contacts(0.016)
	var bite: = rotifer.creature.bite_damage(rotifer.size)
	assert_true(is_equal_approx(victim.hp, victim.max_hp - bite), "one bite (%f of %f)" % [victim.hp, victim.max_hp])
	assert_gt(rotifer.attack_cooldown, 0.0, "then it waits for its next bite")
	assert_gt(victim.velocity.length(), 0.0, "knocked back")
	assert_eq((victim.brain as CreatureAIBrain).mode, CreatureAIBrain.Mode.FLEE, "prey bolts")
	for i in 20:
		if not dead.is_empty():
			break
		victim.set_plane_position(mouth + (mouth - rotifer.plane_position()).normalized() * 0.5)
		victim.velocity = Vector2.ZERO
		brain.mode = CreatureAIBrain.Mode.HUNT
		rotifer.attack_cooldown = 0.0
		field.resolve_contacts(0.016)
	assert_eq(dead, [&"flagellate"], "bitten to death: it leaves carrion")
	assert_eq(field.live_count(), 1, "and is gone")


func test_predators_do_not_bite_what_they_are_not_hunting() -> void :
	var field: = _field()
	var rotifer: = _creature(field, &"rotifer", 10.0, Vector2.ZERO)
	var variant: BodyVariant = (rotifer.body as CellBody).variant
	var mouth: = BodyShape.point_to_world(variant.mouth_point(), rotifer.plane_position(), rotifer.body.rotation.y, rotifer.radius)
	var passer: = _creature(field, &"flagellate", 10.0, mouth)
	rotifer.attack_cooldown = 0.0
	field.resolve_contacts(0.016)
	assert_eq(passer.hp, passer.max_hp, "a bump, not a bite")


func test_cells_are_less_tanky() -> void :
	var rotifer: = load("res://content/micro/creatures/rotifer.tres") as CreatureDef
	assert_eq(rotifer.max_hp(10.0), CreatureDef.HP_PER_SIZE * 10.0 * rotifer.hp_mult)
	assert_true(CreatureDef.HP_PER_SIZE < 10.0, "below the old 10 HP per Size")
	var amoeba: = load("res://content/micro/creatures/amoeba.tres") as CreatureDef
	assert_true(amoeba.max_hp(10.0) <= 160.0, "an amoeba your size is no wall (%.0f HP)" % amoeba.max_hp(10.0))


func test_new_reveals_are_highlighted_until_seen() -> void :
	var key: = &"test:new_thing"
	Unlocks.register(key, null)
	Unlocks.reveal(key)
	assert_true(Unlocks.is_new(key), "revealed during play: new")
	Unlocks.mark_seen(key)
	assert_false(Unlocks.is_new(key), "seen")
	assert_true(Unlocks.is_revealed(key))




func test_nothing_else_eats_a_mutant() -> void :
	var field: = _field()
	var rotifer: = _creature(field, &"rotifer", 20.0, Vector2.ZERO)
	var meal: = _creature(field, &"archaea", 2.0, Vector2(0.0, rotifer.radius * 0.5))
	field.resolve_contacts(0.016)
	assert_true(meal.frozen, "an ordinary cell that size is swallowed")
	var archaea: = load("res://content/micro/creatures/archaea.tres") as CreatureDef
	var mutant: = field.spawn_elite(archaea, 2.0, Vector2(0.0, rotifer.radius * 0.5))
	for i in 10:
		field.resolve_contacts(0.016)
	assert_false(mutant.frozen, "the mutant isn't")
	assert_true(mutant.hp >= mutant.max_hp, "nor hurt")
