@tool
extends McpTestSuite




var _saved: Dictionary
var _dna: = 0.0
var _size: = 0.0


func suite_name() -> String:
	return "mutations"


func _begin() -> void :
	_saved = Mutations.save_data()
	_dna = Economy.get_amount(&"dna")
	_size = GameState.get_phase_value(&"size")
	Mutations.load_data({})


func _end() -> void :
	Mutations.load_data(_saved)
	GameState.set_phase_value(&"size", _size)
	var now: = Economy.get_amount(&"dna")
	if now > _dna:
		Economy.spend({&"dna": now - _dna}, &"debug")
	elif now < _dna:
		Economy.add(&"dna", _dna - now, &"debug")


func _all() -> Array:
	return ContentDB.for_phase(&"MutationDef", &"micro")


func test_content_is_valid() -> void :
	var defs: = _all()
	assert_true(defs.size() >= 18, "a pool big enough for 7 picks of 3 (%d)" % defs.size())
	var kinds: = {}
	for m: MutationDef in defs:
		kinds[m.kind] = true
		assert_false(m.effects.is_empty(), "%s does something" % m.id)
		assert_false(m.get_description().is_empty(), "%s explains itself" % m.id)
		for e in m.effects:
			if e is StatModifierEffect:
				assert_true(ContentDB.get_def(&"StatDef", (e as StatModifierEffect).stat) != null, 
					"%s modifies a known stat (%s)" % [m.id, (e as StatModifierEffect).stat])
		for other in m.excludes:
			assert_true(Mutations.get_def(other) != null, "%s excludes a real mutation (%s)" % [m.id, other])
	assert_eq(kinds.size(), MutationDef.Kind.size(), "every kind is represented")
	var phase: = ContentDB.get_def(&"PhaseDef", &"micro") as PhaseDef

	assert_eq(phase.mutation_picks.size(), 12, "twelve picks over the stage")
	assert_true(ContentDB.for_phase(&"MutationDef", &"micro").size() >= 12 + 6, "enough Mutations for every pick, with choice left at the last")


func test_gates_grant_one_pick_each() -> void :
	_begin()
	GameState.set_phase_value(&"size", 1.0)
	Mutations.check_gates()
	assert_eq(Mutations.pending_count(), 0, "nothing before Size 9")
	GameState.set_phase_value(&"size", 30.0)
	Mutations.check_gates()
	assert_eq(Mutations.pending_count(), 2, "Size 9 and 25 have passed")
	Mutations.check_gates()
	assert_eq(Mutations.pending_count(), 2, "each gate only once")
	_end()


func test_offers_are_distinct_and_compatible() -> void :
	_begin()
	for i in 30:
		Mutations.grant_pick()
		var offer: = Mutations.current_offer()
		assert_eq(offer.size(), 3, "three offers")
		var ids: = {}
		for m in offer:
			ids[m.id] = true
			for other in offer:
				assert_false(m.excludes.has(other.id), "%s and %s never offered together" % [m.id, other.id])
		assert_eq(ids.size(), 3, "distinct")
		Mutations.load_data({})
	_end()


func test_choosing_applies_and_excludes() -> void :
	_begin()
	Mutations.set(&"_pending", [[&"thick_hide", &"serrated_edges", &"venom"]])
	var before: = Stats.get_value(&"damage_taken_mult")
	assert_true(Mutations.choose(&"thick_hide"))
	assert_true(is_equal_approx(Stats.get_value(&"damage_taken_mult"), before * 0.75), "takes 25% less damage")
	assert_eq(Mutations.pending_count(), 0)
	assert_false(Mutations.choose(&"venom"), "no pick waiting")
	for m in Mutations.available():
		assert_ne(m.id, &"glass_membrane", "excluded by Thick Hide")
		assert_ne(m.id, &"thick_hide", "owned")
	Mutations.load_data({})
	assert_true(is_equal_approx(Stats.get_value(&"damage_taken_mult"), before), "removed with it")
	_end()




func test_a_waiting_pick_never_offers_what_you_took() -> void :
	_begin()
	Mutations.set(&"_pending", [[&"thick_hide", &"venom", &"siphon"], [&"venom", &"glass_membrane", &"gluttony"]])
	assert_true(Mutations.choose(&"venom"))
	var next: = Mutations.current_offer()
	assert_eq(next.size(), 3, "topped back up to three")
	for m in next:
		assert_ne(m.id, &"venom", "not what you took")
	assert_true(Mutations.choose(next[0].id), "what it offers can be taken")
	assert_eq(Mutations.pending_count(), 0)
	Mutations.load_data({"owned": ["thick_hide"], "pending": [["glass_membrane", "keen_senses", "hive_mind"]]})
	for m in Mutations.current_offer():
		assert_ne(m.id, &"glass_membrane", "an old save's pick drops what an owned one excludes")
	_end()


func test_reroll_costs_more_each_time() -> void :
	_begin()
	Mutations.grant_pick()
	var first: = Mutations.reroll_cost()
	Economy.add(&"dna", first * 10.0, &"debug")
	var dna: = Economy.get_amount(&"dna")
	assert_true(Mutations.reroll(), "rerolled")
	assert_true(is_equal_approx(Economy.get_amount(&"dna"), dna - first), "paid DNA")
	assert_gt(Mutations.reroll_cost(), first, "the next costs more")
	assert_eq(Mutations.current_offer().size(), 3)
	_end()


func test_save_round_trip() -> void :
	_begin()
	Mutations.set(&"_pending", [[&"venom", &"siphon", &"gluttony"], [&"hive_mind", &"overgrowth", &"keen_senses"]])
	Mutations.choose(&"siphon")
	var data: = Mutations.save_data()
	Mutations.load_data({})
	assert_eq(Mutations.owned().size(), 0)
	Mutations.load_data(JSON.parse_string(JSON.stringify(data)))
	assert_eq(Mutations.owned(), [&"siphon"] as Array[StringName], "owned kept")
	assert_eq(Mutations.pending_count(), 1, "the waiting pick kept")
	assert_true(is_equal_approx(Stats.get_value(&"lifesteal"), 0.2), "its effect re-applied")
	_end()


func test_generator_mutation_earns_only_when_owned() -> void :
	_begin()
	var skin: = Mutations.get_def(&"photosynthetic_skin")
	var gen: GeneratorEffect = skin.effects[0]
	GameState.set_phase_value(&"size", 100.0)
	assert_true(Mutations.generator_rates(skin, gen).is_empty(), "nothing before it's chosen")
	Mutations.set(&"_pending", [[&"photosynthetic_skin", &"venom", &"siphon"]])
	Mutations.choose(&"photosynthetic_skin")
	var rate: float = Mutations.generator_rates(skin, gen).get(&"biomass", 0.0)
	assert_true(is_equal_approx(rate, 0.25 * pow(100.0, 1.2) * Stats.get_value(&"chloroplast_mult")), "0.25 × Size^1.2 (%f)" % rate)
	_end()
