@tool
extends McpTestSuite





func suite_name() -> String:
	return "creature_parts"


func _part(id: StringName) -> PartDef:
	return ContentDB.get_def(&"PartDef", id) as PartDef




const NEVER_ASHORE: = [&"pectoral_fin", &"dorsal_fin"]
const STARTING_LEGS: = &"lobe_fin"


func test_every_tide_pool_part_has_a_land_form() -> void :
	for micro: PartDef in ContentDB.for_phase(&"PartDef", &"micro"):
		if NEVER_ASHORE.has(micro.id) or micro.id == STARTING_LEGS:
			continue
		if micro.ancestor != &"":

			assert_true(ContentDB.for_phase(&"PartDef", &"creature").any( func(d: PartDef) -> bool: return d.ancestor == micro.ancestor), 
				"%s comes ashore as %s does" % [micro.id, micro.ancestor])
			continue
		var land: PartDef = null
		for def: PartDef in ContentDB.for_phase(&"PartDef", &"creature"):
			if def.ancestor == micro.id:
				land = def
		assert_true(land != null, "%s grows into a land part" % micro.id)
		if land == null:
			continue
		assert_eq(land.is_internal(), micro.is_internal(), "%s stays inside / outside" % land.id)
		assert_eq(land.diet_tag, micro.diet_tag, "%s eats like its ancestor" % land.id)
		assert_eq(land.weapon, micro.weapon, "%s fights like its ancestor" % land.id)
		assert_eq(land.effects.size(), micro.effects.size(), "%s keeps its effects" % land.id)
		for e in land.effects:
			assert_false(e.resource_path.begins_with("res://content/micro/"), "%s's effects are its own copies" % land.id)


func test_land_parts_wait_in_skeletons() -> void :
	var ctx: = DictGameContext.new()
	for id in [&"ears", &"nose", &"vocal_sac", &"crest", &"digging_claws", &"upright_legs"]:
		var def: = _part(id)
		assert_true(def != null and def.find_when != null and def.ancestor == &"", "%s is the land's own, found in the world" % id)
		assert_true(def.reveal_when is FlagSet and (def.reveal_when as FlagSet).flag == SkeletonField.found_flag(id), 
			"%s shows in the Editor once found" % id)
		ctx.phase_values = {&"size": 1.0}
		assert_false(def.find_when.is_met(ctx), "%s isn't in a skeleton at 1 g" % id)
		ctx.phase_values = {&"size": 1000000.0}
		assert_true(def.find_when.is_met(ctx), "%s is by a tonne" % id)
	assert_true(_part(&"upright_legs") is LegPartDef, "found legs are legs")


func test_where_parts_fit() -> void :
	assert_eq(CreatureBody.facing_tag(Vector3(0, 0, 1)), &"front")
	assert_eq(CreatureBody.facing_tag(Vector3(0, 0, -1)), &"rear")
	assert_eq(CreatureBody.facing_tag(Vector3(1, 0, 0.2)), &"side")
	assert_eq(CreatureBody.facing_tag(Vector3(0.1, 1, 0)), &"top")
	assert_eq(CreatureBody.facing_tag(Vector3(0, -1, 0.1)), &"bottom")
	assert_true(_part(&"fanged_jaw").socket_tags.has(&"front") and not _part(&"fanged_jaw").socket_tags.has(&"side"), "mouths face forward")
	assert_true(_part(&"crest").socket_tags.has(&"top"), "a crest along the back")
	assert_true(_part(&"sprawling_legs").socket_tags.has(&"bottom"), "legs can go underneath")


func test_copies_complexity_and_skills() -> void :
	var layout: = {
		"legs": [{"part": &"sprawling_legs", "p": Vector3(0.6, -0.3, 0.4), "mirror": true}], 
		"parts": [{"part": &"eyes", "p": Vector3(0.3, 0.2, 0.9), "n": Vector3(0.4, 0.3, 0.8), "mirror": true}, 
			{"part": &"fanged_jaw", "p": Vector3(0, 0, 1), "n": Vector3(0, 0, 1), "mirror": true}], 
		"organs": [&"liver", &"algae_skin"], 
	}
	var copies: = CreaturePhase.count_copies(layout)
	assert_eq(int(copies[&"sprawling_legs"]), 2, "a mirrored pair is two copies")
	assert_eq(int(copies[&"eyes"]), 2)
	assert_eq(int(copies[&"fanged_jaw"]), 1, "on the center line, one (no twin)")
	assert_eq(int(copies[&"liver"]), 1, "organs count once each")
	var body: = PrimBody.default_creature()
	assert_eq(CreaturePhase.complexity(body, layout), body.shapes.size() + 5, "shapes and outside part copies; organs don't count")
	var level: = Evolution.loadout.level_of(&"eyes")
	var skills: = CreaturePhase.skill_levels(layout)
	assert_eq(int(skills.get(&"sight", 0)), _part(&"eyes").skill_level(&"sight", level) * 2, "two eyes, twice the sight")
	assert_eq(_part(&"fanged_jaw").skill_level(&"bite", 1), 3)
	assert_eq(_part(&"fanged_jaw").skill_level(&"bite", 5), 5, "+1 every two levels")
	assert_eq(_part(&"liver").skill_level(&"bite", 3), 0, "no skill, no level")


func test_parts_on_the_body_count_for_evolution() -> void :
	var had: Callable = Evolution.copies_provider
	Evolution.copies_provider = func() -> Dictionary: return {&"grinding_beak": 1, &"eyes": 2}
	assert_eq(Evolution.count_placed(&"eyes"), 2, "Evolution counts what the stage says is on the body")
	assert_eq(PartMath.diet(Evolution.copies(), Evolution.get_part), Diet.HERBIVORE, "a beak makes a herbivore on land too")
	Evolution.copies_provider = had


func test_layouts_survive_a_save() -> void :
	var layout: = {"legs": [{"part": &"sprawling_legs", "p": Vector3(0.6, -0.3, 0.4), "mirror": true}], 
		"parts": [{"part": &"horns", "p": Vector3(0.2, 0.4, 0.8), "n": Vector3(0.1, 0.6, 0.8), "mirror": true}], 
		"organs": [&"liver"]}
	var saved: Dictionary = SaveCodec.decode(SaveCodec.encode({"l": CreaturePhase.layout_to_save(layout)})).l
	var back: = CreaturePhase.layout_from_save(saved)
	assert_eq(back.legs.size(), 1)
	assert_eq(back.parts[0].part, &"horns", "ids come back as StringNames")
	assert_true((back.parts[0].p as Vector3).is_equal_approx(Vector3(0.2, 0.4, 0.8)), "positions survive")
	assert_true((back.parts[0].n as Vector3).is_equal_approx(Vector3(0.1, 0.6, 0.8)), "and which way they face")
	assert_eq(back.organs, [&"liver"])


func test_materials_blend_where_shapes_meet() -> void :
	var slots: = CreatureBody.material_slots()
	assert_eq(slots.size(), 8, "eight materials, one per shader slot")
	var used: = {}
	for id in slots:
		assert_false(used.has(slots[id]), "%s has its own slot" % id)
		used[slots[id]] = true
	var body: = PrimBody.new()
	body.blend = 0.3
	body.add(PrimBody.Kind.ELLIPSOID, Vector3(-0.6, 0, 0), Vector3.ONE * 0.7, Vector3.ZERO, false).material = &"scales"
	body.add(PrimBody.Kind.ELLIPSOID, Vector3(0.6, 0, 0), Vector3.ONE * 0.7, Vector3.ZERO, false).material = &"fur"
	var verts: = PackedVector3Array([Vector3(-1.3, 0, 0), Vector3(1.3, 0, 0), Vector3(0, 0.6, 0)])
	var w: = PrimMesher.material_weights(body, verts, slots, 0.12)
	var colors: PackedColorArray = w[0]
	var uv: PackedVector2Array = w[1]
	var scales: = int(slots[&"scales"])
	var fur: = int(slots[&"fur"])
	var at: = func(i: int, slot: int) -> float:
		var c: = colors[i]
		return [c.r, c.g, c.b, c.a, uv[i].x, uv[i].y][slot] if slot < 6 else 0.0
	assert_true(float(at.call(0, scales)) > 0.95, "far left: scales")
	assert_true(float(at.call(1, fur)) > 0.95, "far right: fur")
	assert_true(absf(float(at.call(2, scales)) - float(at.call(2, fur))) < 0.05, "where they meet, half and half")
	var saved: = PrimBody.from_dict(SaveCodec.decode(SaveCodec.encode({"b": body.to_dict()})).b)
	assert_eq(saved.shapes[1].material, &"fur", "a shape keeps its material through a save")
	assert_eq(saved.shapes[0].twin(), null)
	body.shapes[0].center.x = -0.6
	body.shapes[0].mirror = true
	assert_eq(body.shapes[0].twin().material, &"scales", "a twin is made of the same")
