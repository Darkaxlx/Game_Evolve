@tool
extends McpTestSuite






func suite_name() -> String:
	return "diet_perks"



func _block(sources: Dictionary = {}) -> StatBlock:
	var block: = StatBlock.new()
	for def: StatDef in ContentDB.get_all(&"StatDef"):
		block.set_base(def.id, def.base_value)
	for name in sources:
		block.set_source(name, sources[name])
	return block


func _perk(perks: Array, stat: StringName) -> Dictionary:
	for m: Dictionary in perks:
		if m.stat == stat:
			return m
	return {}


func _near(actual: float, expected: float, msg: String) -> void :
	assert_true(absf(actual - expected) < 0.001, "%s (got %.3f)" % [msg, actual])


func _gene(id: StringName) -> UpgradeDef:
	return ContentDB.get_def(&"UpgradeDef", id) as UpgradeDef


func _gene_mods(id: StringName, level: int) -> Array:
	var out: Array = []
	for e in _gene(id).effects:
		out.append_array(e.get_stat_modifiers(level))
	return out


func test_only_specialists_get_perks() -> void :
	var block: = _block()
	var herb: = MicroRules.diet_perks(Diet.HERBIVORE, block.get_value)
	_near(float(_perk(herb, &"plant_mult").value), 0.0, "herbivore: no plant bonus of its own since 0.8.4 (Cellulase gives one)")
	_near(float(_perk(herb, &"damage_taken_mult").value), 0.7, "herbivore: 30% less damage")
	assert_eq(int(_perk(herb, &"damage_taken_mult").op), StatModifierEffect.Op.MULT, "the wall multiplies")
	_near(float(_perk(herb, &"contact_damage").value), 0.5, "herbivore: spikes +50%")
	_near(float(_perk(herb, &"seed_dna_mult").value), 0.5, "herbivore: seed pods +50% DNA")
	var carn: = MicroRules.diet_perks(Diet.CARNIVORE, block.get_value)
	_near(float(_perk(carn, &"meat_mult").value), 0.3, "carnivore: meat +30%")
	_near(float(_perk(carn, &"bite_damage").value), 0.25, "carnivore: bites +25%")
	for diet: StringName in [Diet.OMNIVORE, Diet.GENERALIST]:
		assert_true(MicroRules.diet_perks(diet, block.get_value).is_empty(), "%s: eating everything is its perk" % diet)
		assert_eq(MicroRules.diet_perk_text(diet, block.get_value), "")

	assert_eq(Diet.from_mouths([&"any"]), Diet.OMNIVORE)
	assert_eq(Diet.from_mouths([&"plant", &"any"]), Diet.OMNIVORE)


func test_genes_raise_only_their_own_diets_perks() -> void :
	var block: = _block({&"upgrade:cellulase": _gene_mods(&"cellulase", 5), 
		&"upgrade:proteases": _gene_mods(&"proteases", 5)})
	_near(float(_perk(MicroRules.diet_perks(Diet.HERBIVORE, block.get_value), &"plant_mult").value), 0.5, "Cellulase ×5: plants +50% for a herbivore")
	_near(float(_perk(MicroRules.diet_perks(Diet.CARNIVORE, block.get_value), &"meat_mult").value), 0.7, "Proteases ×5: +30% → +70% meat")
	assert_true(MicroRules.diet_perks(Diet.OMNIVORE, block.get_value).is_empty(), "an omnivore gains nothing from them")


func test_the_wall_never_makes_a_cell_invulnerable() -> void :
	var block: = _block({&"test": [{"stat": &"grazer_wall", "op": StatModifierEffect.Op.FLAT, "value": 5.0}]})
	var wall: = _perk(MicroRules.diet_perks(Diet.HERBIVORE, block.get_value), &"damage_taken_mult")
	_near(float(wall.value), 1.0 - MicroRules.MAX_WALL, "at most %d%% less damage" % roundi(MicroRules.MAX_WALL * 100.0))


func test_perks_are_described() -> void :
	var block: = _block()
	var text: = MicroRules.diet_perk_text(Diet.HERBIVORE, block.get_value)
	for bit in ["30% less damage", "spikes hit 50% harder", "50% more DNA"]:
		assert_true(bit in text, "herbivore text says '%s': %s" % [bit, text])
	assert_false("plants" in text, "no plant bonus, no mention of one: %s" % text)
	var genome: = _block({&"upgrade:cellulase": _gene_mods(&"cellulase", 2)})
	assert_true("plants are worth 20% more" in MicroRules.diet_perk_text(Diet.HERBIVORE, genome.get_value), 
		"Cellulase's bonus is described")
	assert_true("bites hit 25% harder" in MicroRules.diet_perk_text(Diet.CARNIVORE, block.get_value))


func test_hox_genes_raise_part_level_caps() -> void :
	var flagellum: = Evolution.get_part(&"flagellum")
	var base: = Evolution.max_level_of(flagellum)
	Stats.set_source(&"test:hox", _gene_mods(&"hox_genes", 2))
	assert_eq(Evolution.max_level_of(flagellum), base + 2, "two levels of Hox Genes: two more part levels")
	Stats.remove_source(&"test:hox")
	assert_eq(Evolution.max_level_of(flagellum), base)


func test_genes_cost_dna_and_wait_for_tier_3() -> void :
	var genes: = 0
	var ctx: = DictGameContext.new()
	for up: UpgradeDef in ContentDB.get_all(&"UpgradeDef"):
		if not PacingSim.is_gene(up) or ContentDB.phase_of(up) != &"micro":
			continue
		genes += 1
		assert_eq(up.cost_resource, &"dna", "%s costs DNA" % up.id)
		assert_true(up.max_level > 0 and up.base_cost > 0.0, "%s is bounded and priced" % up.id)
		assert_true(up.category in [&"gene", &"gene_herbivore", &"gene_carnivore"], "%s is in a Genome section" % up.id)
		ctx.phase_values = {&"tier": 2.0}
		assert_false(up.reveal_when.is_met(ctx), "%s waits for Tier 3" % up.id)
		ctx.phase_values = {&"tier": 5.0}
		assert_true(up.reveal_when.is_met(ctx), "%s by Tier 5" % up.id)
	assert_true(genes >= 10, "a real sink (%d genes)" % genes)
	var tab: = ContentDB.get_def(&"FeatureDef", &"panel_genome") as FeatureDef
	ctx.phase_values = {&"tier": 2.0}
	assert_false(tab.reveal_when.is_met(ctx), "the Genome tab waits for Tier 3")
	ctx.phase_values = {&"tier": 3.0}
	assert_true(tab.reveal_when.is_met(ctx), "and opens at Tier 3")
