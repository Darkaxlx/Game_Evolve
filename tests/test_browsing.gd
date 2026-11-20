@tool
extends McpTestSuite





func suite_name() -> String:
	return "browsing"


func _plant(id: StringName) -> PlantDef:
	return ContentDB.get_def(&"PlantDef", id) as PlantDef



func _one(def: PlantDef) -> Array:
	var root: = (Engine.get_main_loop() as SceneTree).root
	var flora: = LandFlora.new()
	flora.species.assign([def])
	var p: = LandFlora.Plant.new()
	p.def = def
	p.at = Vector2.ZERO
	p.height = LandScale.m(def.height_m)
	p.variant = 0
	flora._chunks[Vector2i(0, 0)] = [p] as Array[LandFlora.Plant]
	root.add_child(flora)
	var meals: = PlantMeals.new()
	meals.flora = flora
	root.add_child(meals)
	return [flora, meals, p]


func test_only_some_plants_are_browsed() -> void :
	for id in [&"horsetail", &"cycad", &"tree_fern"]:
		assert_true(PlantMeals.browsed(_plant(id)), "%s can be bitten" % id)
	for id in [&"scale_tree", &"tar_reed"]:
		assert_false(PlantMeals.browsed(_plant(id)), "%s can't (balance: its fruit falls when rammed, or it's in the tar)" % id)


func test_what_can_be_eaten_is_its_stems_and_leaves() -> void :
	var horsetail: = LandFlora.look(_plant(&"horsetail"), 0)
	assert_true((horsetail.matter as PackedVector3Array).size() > 500, "a horsetail is covered in bits to eat")
	assert_true(int(horsetail.organs) >= 6, "a stem each (%d)" % horsetail.organs)
	var fern: = LandFlora.look(_plant(&"tree_fern"), 0)
	var low: = 1.0
	for q: Vector3 in fern.matter:
		low = minf(low, q.y)
	assert_true(low > 0.2, "a tree fern's trunk isn't eaten, only its fronds (lowest %.2f)" % low)


func test_a_bite_takes_exactly_where_the_mouth_meets_it() -> void :
	var made: = _one(_plant(&"horsetail"))
	var meals: PlantMeals = made[1]
	var p: LandFlora.Plant = made[2]

	var eater_r: = p.height * 0.12
	var mouth: = Vector3(p.height * 0.15, eater_r * 0.6, 0.0)
	var touch: = meals.touching(p, mouth, eater_r, CarcassField.HOME_RADII)
	assert_true(touch != Vector3.INF, "a mouth beside it touches a stem")
	assert_true(touch.y <= CarcassField.reach_top(mouth, eater_r), "within its reach up")
	var worth: = meals.worth(p)
	var pay: = meals.apply_bite(meals.plan_bite(p, touch, eater_r))
	assert_true(pay > 0.0 and pay < worth, "a bite pays its share (%.0f of %.0f)" % [pay, worth])
	assert_eq(meals.bitten_count(), 1, "it's drawn bitten")
	assert_true(p.bitten != null, "its instance hidden, its own copy shown")
	assert_true(meals.left_of(p) < 1.0, "some of it's gone")
	assert_false(meals.has_matter_at(p, touch, eater_r), "that mouthful's gone")

	assert_true(_gone(meals, p) > _held(meals, p, touch, eater_r), "what it cut off went with it")

	var total: = pay
	for i in 400:
		var c: = meals.matter_near(p, Vector3(0.0, -1.0, 0.0))
		if c == Vector3.INF:
			break
		total += meals.apply_bite(meals.plan_bite(p, c, eater_r))
	assert_true(absf(total - worth) < worth * 0.001, "the bites add up to its worth (%.0f of %.0f)" % [total, worth])
	(made[0] as Node).free()
	meals.free()



func _gone(meals: PlantMeals, p: LandFlora.Plant) -> int:
	return int(round((1.0 - meals.left_of(p)) * (LandFlora.look(p.def, p.variant).matter as PackedVector3Array).size()))


func _held(meals: PlantMeals, p: LandFlora.Plant, touch: Vector3, eater_r: float) -> int:
	var held: = 0
	var local: = meals.flora.transform_of(p).affine_inverse() * touch
	for q: Vector3 in LandFlora.look(p.def, p.variant).matter:
		if q.distance_to(local) < eater_r * CarcassField.BITE_RADII / p.height:
			held += 1
	return held




func test_a_nibble_leaves_a_thick_stem_standing() -> void :
	var made: = _one(_plant(&"horsetail"))
	var meals: PlantMeals = made[1]
	var p: LandFlora.Plant = made[2]
	var eater_r: = p.height * 0.022

	var look: = LandFlora.look(p.def, p.variant)
	var foot: = Vector3(0.0, 9.0, 0.0)
	for q: Vector3 in look.matter:
		if q.y < foot.y:
			foot = q
	var at: = meals.flora.transform_of(p) * foot
	var out: = Vector3(at.x, 0.0, at.z).normalized() * eater_r * 0.5
	var mouth: = Vector3(at.x, at.y + eater_r * 0.3, at.z) + out
	var touch: = meals.touching(p, mouth, eater_r, CarcassField.HOME_RADII)
	assert_true(touch != Vector3.INF, "it reaches a stem")
	assert_true(meals.apply_bite(meals.plan_bite(p, touch, eater_r)) > 0.0, "and bites it")
	assert_eq(_gone(meals, p), _held(meals, p, touch, eater_r), "only what the bite held: the stem stands")
	(made[0] as Node).free()
	meals.free()


func test_a_mouse_cant_reach_a_tree_ferns_fronds() -> void :
	var made: = _one(_plant(&"tree_fern"))
	var meals: PlantMeals = made[1]
	var p: LandFlora.Plant = made[2]
	var small: = LandScale.m(0.03)
	var mouth: = Vector3(p.height * 0.3, small, 0.0)
	assert_eq(meals.touching(p, mouth, small, CarcassField.HOME_RADII), Vector3.INF, "its crown is far over a mouse's head")
	(made[0] as Node).free()
	meals.free()


func test_a_bitten_plant_grows_back() -> void :
	var made: = _one(_plant(&"cycad"))
	var meals: PlantMeals = made[1]
	var p: LandFlora.Plant = made[2]
	var eater_r: = p.height * 0.1
	var c: = meals.matter_near(p, Vector3(p.height * 0.4, p.height * 0.2, 0.0))
	assert_true(meals.apply_bite(meals.plan_bite(p, c, eater_r)) > 0.0, "a bite of a cycad's leaf")
	var regrow: = p.def.browse_regrow_seconds / Stats.get_value(&"plant_regrow_mult")
	meals._process(regrow * 0.9)
	assert_eq(meals.bitten_count(), 1, "not straight away")
	meals._process(regrow * 0.6)
	var half: = meals.left_of(p)
	assert_true(half < 1.0, "the hole closes slowly (%.3f)" % half)
	meals._process(regrow)
	assert_eq(meals.bitten_count(), 0, "then it's whole")
	assert_true(p.bitten == null, "back in the island's MultiMesh")
	assert_eq(meals.left_of(p), 1.0, "all of it")
	(made[0] as Node).free()
	meals.free()





func test_instinct_leaves_plants_that_are_a_mouthful() -> void :
	var made: = _one(_plant(&"horsetail"))
	var meals: PlantMeals = made[1]
	var p: LandFlora.Plant = made[2]
	var whole: float = meals.worth_left(p)
	assert_true(CreaturePhase.browse_pays(whole, p.def.leaf, 40.0), "at 40 g a horsetail is a meal")
	assert_false(CreaturePhase.browse_pays(whole, p.def.leaf, 2000.0), "at 2 kg it's a mouthful: its shoots pay more")
	var fern: = _plant(&"tree_fern")
	assert_true(CreaturePhase.browse_pays(fern.browse_worth, fern.leaf, 500.0), "a tree fern is still worth it at 500 g")
	var c: = meals.matter_near(p, Vector3(p.height * 0.15, p.height * 0.1, 0.0))
	meals.apply_bite(meals.plan_bite(p, c, p.height * 0.12))
	assert_true(meals.worth_left(p) < whole, "what's bitten off is gone from its worth")
	(made[0] as Node).free()
	meals.free()





func test_stopped_beside_a_meal_you_keep_eating() -> void :
	var control: = track(ControlBrain.new()) as ControlBrain
	var player: = control.player
	player.enabled = true
	var body: = track(Organism.new()) as Organism
	body.radius = 1.0
	body.stat_source = func(_id: StringName) -> float: return 1.0
	assert_eq(control.get_move_intent(body, 0.016), Vector2.ZERO, "no meal: you stand still")
	player.settle_point = Vector2(2.0, 0.0)
	player.settle_face = Vector2(3.0, 0.0)
	var step: = control.get_move_intent(body, 0.016)
	assert_gt(step.x, 0.0, "you step in toward it")
	assert_true(step.length() <= PlayerBrain.SETTLE_PACE + 0.0001, "a shuffle, not a lunge")
	assert_eq(control.driver, &"player", "still yours")
	body.set_plane_position(Vector2(2.0, 0.0))
	assert_eq(control.get_move_intent(body, 0.016), Vector2.ZERO, "there: no further")
	assert_eq(body.look_point, Vector2(3.0, 0.0), "and it turns to the mouthful")
	player.senseless = true
	assert_eq(player.settle_intent(body), Vector2.ZERO, "not before you can sense anything")
