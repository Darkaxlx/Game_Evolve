@tool
extends McpTestSuite






const LEVIATHAN: = &"vent_leviathan"
const DEFEATED: = &"defeated_vent_leviathan"

var _saved_defeated: = 0.0


func suite_name() -> String:
	return "apex_hunt"



func _begin() -> void :
	_saved_defeated = GameState.get_lifetime(DEFEATED)
	GameState.lifetime[DEFEATED] = 0.0


func _end() -> void :
	GameState.lifetime[DEFEATED] = _saved_defeated


func _def() -> CreatureDef:
	return load("res://content/micro/creatures/%s.tres" % LEVIATHAN) as CreatureDef




func _field(at: Vector2) -> CreatureField:
	var field: = track(CreatureField.new()) as CreatureField
	var p: = track(Organism.new()) as Organism
	p.size = 100.0
	p.radius = MicroRules.radius_for_size(p.size)
	p.max_hp = 100.0
	p.hp = 100.0
	p.set_plane_position(at)
	field.player = p
	field.view_radius = p.radius * 12.0
	field.active_radius = field.view_radius * 2.2
	field.set(&"_apex_pool", [_def()])
	return field




func _run(field: CreatureField, seconds: float) -> float:
	var t: = 0.0
	while t < seconds:
		field.call(&"_maintain_apex")
		t += CreatureField.MAINTAIN_INTERVAL
		if field.apex() != null:
			return t
	return -1.0


func test_an_undefeated_apex_comes_looking() -> void :
	_begin()
	var field: = _field(Vector2(40.0, -25.0))
	field.apex_seeking = true
	var took: = _run(field, 120.0)
	assert_true(took >= CreatureField.APEX_SEEK_DELAY - 0.5, "not straight away (%.1f s)" % took)
	var apex: = field.apex()
	assert_true(apex != null, "one came")
	assert_true(field.is_apex_roaming(), "out hunting")
	var dist: = apex.plane_position().distance_to(field.player.plane_position())
	assert_true(dist > field.view_radius and dist < field.view_radius * 1.5, "just off-screen (%.1f view radii)" % (dist / field.view_radius))
	_end()


func test_it_keeps_to_the_vents_unless_the_stage_asks() -> void :
	_begin()
	var field: = _field(Vector2.ZERO)
	field.apex_seeking = false
	assert_eq(_run(field, 120.0), -1.0, "no apex outside the vents")
	_end()


func test_it_stops_coming_once_one_is_defeated() -> void :
	_begin()
	GameState.lifetime[DEFEATED] = 1.0
	var field: = _field(Vector2.ZERO)
	field.apex_seeking = true
	assert_eq(_run(field, 120.0), -1.0, "the checklist item is done")
	_end()


func test_a_roaming_apex_hunts_the_player_anywhere() -> void :
	var field: = _field(Vector2.ZERO)
	var def: = _def()

	var far: = Vector2(def.sense_radii * MicroRules.radius_for_size(160.0) * 3.0, 0.0)
	var roamer: = field.spawn_apex(def, far, true)
	var brain: = roamer.brain as CreatureAIBrain
	brain.set(&"_think", 0.0)
	brain.get_move_intent(roamer, 0.016)
	assert_eq(brain.target(), field.player, "it knows where the player is")
	var homebody: = field.spawn_apex(def, far, false)
	var home_brain: = homebody.brain as CreatureAIBrain
	home_brain.set(&"_think", 0.0)
	home_brain.get_move_intent(homebody, 0.016)
	assert_ne(home_brain.target(), field.player, "one keeping to the vents doesn't")


func test_an_apex_left_far_behind_leaves() -> void :
	var field: = _field(Vector2.ZERO)
	field.spawn_apex(_def(), Vector2(field.view_radius * 1.2, 0.0))
	field.call(&"_maintain_apex")
	assert_true(field.apex() != null, "still around while near")
	field.player.set_plane_position(Vector2(field.active_radius * 2.0, 0.0))
	field.call(&"_maintain_apex")
	assert_true(field.apex() == null, "gone once far behind, so the next can come")
