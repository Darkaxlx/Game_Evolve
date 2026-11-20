@tool
extends McpTestSuite





func suite_name() -> String:
	return "heritage"


func _upgrade(id: StringName) -> UpgradeDef:
	return ContentDB.get_def(&"UpgradeDef", id) as UpgradeDef


func _near(actual: float, expected: float, msg: String) -> void :
	assert_true(absf(actual - expected) < 0.001, "%s (got %.4f, wanted %.4f)" % [msg, actual, expected])


func test_carry_by_category_with_overrides() -> void :
	assert_eq(_upgrade(&"metabolism").carry_mode(), Carry.Mode.HERITAGE, "Adaptations: half remembered")
	assert_eq(_upgrade(&"membrane_repair").carry_mode(), Carry.Mode.HERITAGE)
	for id in [&"budding", &"dormancy", &"frenzy_glands", &"symbiosis", &"vacuole_capacity"]:
		assert_eq(_upgrade(id).carry_mode(), Carry.Mode.KEEP, "%s is an amount: kept in full" % id)
	for id in [&"porous_membrane", &"membrane_folds", &"rhythmic_pulse", &"microvilli", &"pulse_synchrony", &"contractile_pulse"]:
		assert_eq(_upgrade(id).carry_mode(), Carry.Mode.KEEP, "%s powers Heartbeat on land" % id)
	for id in [&"diffusion", &"krebs_cycle", &"atp_synthase", &"metabolic_network", &"glycogen_stores"]:
		assert_eq(_upgrade(id).carry_mode(), Carry.Mode.STAGE, "%s: snapshotted into Cellular Metabolism" % id)
	for id in [&"photoreceptors", &"crystalline_lens", &"instinct_core", &"hox_genes", &"cellulase"]:
		assert_eq(_upgrade(id).carry_mode(), Carry.Mode.KEEP, "%s is kept exactly" % id)
	for m: MutationDef in ContentDB.get_all(&"MutationDef"):
		assert_eq(m.carry_mode(), Carry.Mode.KEEP, "Mutation %s: the lineage keeps it" % m.id)


func test_every_upgrade_carries_somehow() -> void :

	for def: UpgradeDef in ContentDB.for_phase(&"UpgradeDef", &"micro"):
		var mode: = def.carry_mode()
		assert_true(mode in [Carry.Mode.KEEP, Carry.Mode.HERITAGE, Carry.Mode.STAGE], "%s resolves" % def.id)
		if mode == Carry.Mode.STAGE:
			assert_true(def.category in [&"process", &"cell"], 
				"%s stays behind only as Cellular Metabolism (processes and their multipliers)" % def.id)


func test_only_the_current_stage_and_kept_content_apply() -> void :
	assert_true(ContentDB.is_active(_upgrade(&"metabolism"), &"micro"))
	assert_false(ContentDB.is_active(_upgrade(&"metabolism"), &"creature"), "on land it's heritage instead")
	assert_false(ContentDB.is_active(_upgrade(&"diffusion"), &"creature"))
	assert_true(ContentDB.is_active(_upgrade(&"budding"), &"creature"))
	assert_true(ContentDB.is_active(_upgrade(&"instinct_core"), &"creature"))
	assert_false(ContentDB.is_active(ContentDB.get_def(&"PartDef", &"flagellum"), &"creature"), 
		"tide-pool parts carry on as their land descendants")
	assert_true(ContentDB.is_active(ContentDB.get_def(&"ResourceDef", &"biomass"), &"creature"), "shared content")
	assert_true(ContentDB.is_active(ContentDB.get_def(&"FoodDef", &"mushroom"), &"creature"))
	assert_false(ContentDB.is_active(ContentDB.get_def(&"FoodDef", &"mushroom"), &"micro"))


func test_upgrades_stop_applying_in_a_later_stage() -> void :
	var was_phase: = GameState.current_phase
	var metabolism: = Upgrades.get_level(&"metabolism")
	var diffusion: = Upgrades.get_level(&"diffusion")
	var budding: = Upgrades.get_level(&"budding")
	Upgrades.set_level(&"metabolism", 4)
	Upgrades.set_level(&"diffusion", 3)
	Upgrades.set_level(&"budding", 2)
	assert_true(Stats.block.has_source(&"upgrade:metabolism"), "applies in its own stage")
	var diffusion_def: = _upgrade(&"diffusion")
	assert_false(Upgrades.process_rates(diffusion_def, diffusion_def.effects[0]).is_empty(), "the process earns")
	GameState.current_phase = &"creature"
	Upgrades.reapply_all()
	assert_false(Stats.block.has_source(&"upgrade:metabolism"), "an Adaptation stops (its heritage takes over)")
	assert_true(Stats.block.has_source(&"upgrade:budding"), "an amount is kept")
	assert_true(Upgrades.process_rates(diffusion_def, diffusion_def.effects[0]).is_empty(), "processes stop paying")
	assert_false(Upgrades.can_buy(&"metabolism", 1), "nor can it be bought")
	GameState.current_phase = was_phase
	Upgrades.set_level(&"metabolism", metabolism)
	Upgrades.set_level(&"diffusion", diffusion)
	Upgrades.set_level(&"budding", budding)
	Upgrades.reapply_all()


func test_half_strength_is_the_square_root() -> void :
	var defs: = [_upgrade(&"metabolism"), _upgrade(&"growth_hormone")]
	var bases: = {&"biomass_gain_mult": 1.0, &"grow_cost_mult": 1.0}
	var snap: = Heritage.compute(defs, {&"metabolism": 30, &"growth_hormone": 15}, 0.5, bases)
	var by_stat: = {}
	for m: Dictionary in snap.mods:
		by_stat[m.stat] = m
		assert_eq(int(m.op), StatModifierEffect.Op.MULT, "one multiplier per stat")
	_near(float(by_stat[&"biomass_gain_mult"].value), sqrt(1.0 + 0.15 * 30.0), "Metabolism L30: ×5.5 → ×2.35")
	_near(float(by_stat[&"grow_cost_mult"].value), sqrt(pow(0.97, 15.0)), "Growth Hormone L15: ×0.63 → ×0.80")
	assert_eq(snap.rows.size(), 2, "a row per owned Adaptation")
	_near(float(snap.rows[0].stats[&"biomass_gain_mult"]), sqrt(5.5), "each row shows its own share")
	var none: = Heritage.compute(defs, {}, 0.5, bases)
	assert_true(none.mods.is_empty() and none.rows.is_empty(), "nothing owned, nothing carried")
	var full: = Heritage.compute(defs, {&"metabolism": 30}, 1.0, bases)
	_near(float(full.mods[0].value), 5.5, "strength 1 carries it in full")


func test_heritage_survives_a_save() -> void :
	var snap: = Heritage.compute([_upgrade(&"metabolism")], {&"metabolism": 10}, 0.5, {&"biomass_gain_mult": 1.0})
	var round_trip: Dictionary = SaveCodec.decode(SaveCodec.encode({"h": snap}))
	var mods: = Heritage.mods_from_save(round_trip.h.mods)
	assert_eq(mods.size(), 1)
	assert_true(mods[0].stat is StringName, "stat ids come back as StringNames")
	_near(float(mods[0].value), sqrt(2.5), "same value")
	var block: = StatBlock.new()
	block.set_base(&"biomass_gain_mult", 1.0)
	block.set_source(&"heritage:creature", mods)
	_near(block.get_value(&"biomass_gain_mult"), sqrt(2.5), "and it applies as a stat source")


func test_creature_mass_and_cellular_metabolism() -> void :
	var def: = ContentDB.get_def(&"PhaseDef", &"creature") as CreaturePhaseDef
	_near(def.start_mass(25000.0), 20.0, "Emergence at Size 25 K: 20 g")
	_near(def.start_mass(200000.0), 40.0, "a sandbox giant starts heavier, capped")
	_near(def.start_mass(500.0), 20.0, "never lighter (a save that emerged at today's T5)")
	_near(def.metabolism_scale(320.0, 20.0), pow(16.0, def.kleiber_exponent), "Kleiber's law: ×16 Mass, ×16^%.2f metabolism" % def.kleiber_exponent)
	assert_true(def.kleiber_exponent >= 0.75 and def.kleiber_exponent < 1.0, "metabolism grows slower than Mass (C6: 0.85)")
	_near(def.reserve_bonus(500000000.0), 0.0, "below the carry cap: no bonus")
	_near(def.reserve_bonus(100000000000.0), 0.2, "+10% per ×10 above it")
	assert_true(def.radius_for_mass(160.0) > def.radius_for_mass(20.0) * 1.99, "length grows as the cube root")
	assert_eq(NumberFormatter.format_mass(24.0), "24.0 g")
	assert_eq(NumberFormatter.format_mass(2400.0), "2.40 kg")
	assert_eq(NumberFormatter.format_mass(1200000.0), "1.20 t")




func test_cells_come_ashore_at_half_strength() -> void :
	var def: = ContentDB.get_def(&"PhaseDef", &"creature") as CreaturePhaseDef
	var typical: float = def.cell_reference
	var out: float = def.cell_output
	_near(def.carried_cells(typical), out, "a typical tide pool's cells run as a typical one's always did")
	_near(def.carried_cells(typical * 4.0), out * 2.0, "four times as strong: twice the cells")
	_near(def.carried_cells(typical / 4.0), out / 2.0, "a quarter as strong: half")
	assert_true(def.carried_cells(typical * 2.0) > def.carried_cells(typical), "a stronger tide pool still runs more")
	_near(def.carried_cells(0.0), 0.0, "no cells, none")

	var before: float = def.cell_reference_before
	_near(def.carried_cells(before, 500.0), out, "a Size-500 tide pool's typical cells, as before")
	_near(def.carried_cells(before * 4.0, 2000.0), out * 2.0, "and its stronger ones too")


func test_proto_limbs_and_the_crawl() -> void :
	var body: = Node3D.new()
	var limbs: = LandKit.sprout_limbs(body, [Color.RED, Color.GREEN, Color.BLUE], false)
	assert_eq(limbs.size(), 4, "four proto-limbs")
	assert_eq(body.get_child_count(), 4)
	for phase in [0.0, 0.7, 1.6, 3.0]:
		var push: = LandKit.lurch(phase)
		assert_true(push >= 0.35 - 0.0001 and push <= 1.0 + 0.0001, "the crawl lurches but never stops")
	body.free()




func test_carried_adaptations_speak_of_land() -> void :
	var was: = BaseDef.stage
	BaseDef.stage = &"creature"
	for def: UpgradeDef in ContentDB.get_all(&"UpgradeDef"):
		if def.category == &"adaptation" and def.carry_mode() == Carry.Mode.KEEP:
			assert_false(def.get_description().to_lower().contains("daughter"), "%s on land: %s" % [def.id, def.get_description()])
	assert_eq(_upgrade(&"budding").get_description(), "Room in your nest for one more young.")
	BaseDef.stage = &"micro"
	assert_eq(_upgrade(&"budding").get_description(), "Room for one more daughter cell in your colony.", "the tide pool keeps its own text")
	BaseDef.stage = was




func test_every_organ_says_what_it_does() -> void :
	var was: = BaseDef.stage
	BaseDef.stage = &"creature"
	var water: = ["swim", "cell", "daughter", "budding", "chloroplast", "nucleus", "absorb"]
	var organs: = 0
	for def: PartDef in ContentDB.get_all(&"PartDef"):
		if not def.is_internal() or ContentDB.phase_of(def) != &"creature":
			continue
		organs += 1
		assert_false(def.get_description().is_empty(), "%s says what it's for" % def.id)
		var does: = CreatureEditor.organ_effects(def, 1)
		assert_false(does.is_empty(), "%s lists its effects" % def.id)
		var text: = (does + " " + CreatureEditor.organ_per_level(def, 1)).to_lower()
		for word in water:
			assert_false(text.contains(word), "%s on land: %s" % [def.id, text])
	assert_true(organs >= 6, "the organs are all checked (%d)" % organs)
	assert_eq(CreatureEditor.organ_effects(ContentDB.get_def(&"PartDef", &"liver") as PartDef, 1), 
		"Biomass from food +25%  ·  Walking speed +5%")
	assert_eq(CreatureEditor.organ_per_level(ContentDB.get_def(&"PartDef", &"growth_plates") as PartDef, 1), "Grow cost -1%")
	BaseDef.stage = &"micro"
	assert_eq((ContentDB.get_def(&"StatDef", &"move_speed") as StatDef).get_title(), "Swim speed", "the tide pool keeps its names")
	BaseDef.stage = was





func test_every_kept_stat_is_read_on_land() -> void :
	var code: = ""
	for dir in ["res://phases/creature", "res://phases/shared", "res://core", "res://ui"]:
		code += _read_all(dir)

	for path in ["res://phases/micro/creature_field.gd", "res://phases/micro/food_field.gd"]:
		code += FileAccess.get_file_as_string(path)
	var missing: Array[String] = []
	for type: StringName in [&"UpgradeDef", &"MutationDef"]:
		for def: Resource in ContentDB.get_all(type):
			if ContentDB.phase_of(def) != &"micro" or not ContentDB.is_active(def, &"creature"):
				continue
			if def is UpgradeDef and (def as UpgradeDef).category in [&"cell", &"sense"]:
				continue
			for effect: Resource in def.get(&"effects"):
				var stat: StringName = effect.get(&"stat") if effect.get(&"stat") != null else effect.get(&"mult_stat")
				if stat != &"" and not code.contains("\"%s\"" % stat):
					missing.append("%s: %s" % [def.get(&"id"), stat])
	assert_true(missing.is_empty(), "read on land: %s" % ", ".join(missing))


func _read_all(dir: String) -> String:
	var out: = ""
	var d: = DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out += FileAccess.get_file_as_string(dir.path_join(f))
	for sub in d.get_directories():
		out += _read_all(dir.path_join(sub))
	return out
