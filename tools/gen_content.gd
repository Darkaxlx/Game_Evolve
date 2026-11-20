extends SceneTree










const MICRO: = "res://content/micro/"
const CREATURE: = "res://content/creature/"
const GLOBAL: = "res://content/global/"

var force: = false
var created: = 0
var skipped: = 0


func _initialize() -> void :
	force = OS.get_cmdline_user_args().has("--force")
	_gen_resources()
	_gen_stats()
	_gen_phase()
	_gen_foods()
	_gen_plants()
	_gen_creatures()
	_gen_zones()
	_gen_tiers()
	_gen_upgrades()
	_gen_abilities()
	_gen_parts()
	_gen_instinct()
	_gen_events()
	_gen_features()
	_gen_milestones()
	_gen_mutations()
	_gen_phase_mutations()
	_gen_proto()
	_gen_creature()
	print("gen_content: created %d, skipped %d (existing)" % [created, skipped])
	quit()




func _save(res: Resource, path: String) -> Resource:
	if FileAccess.file_exists(path) and not force:
		skipped += 1
		return load(path)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err: = ResourceSaver.save(res, path)
	if err != OK:
		push_error("gen_content: failed to save %s (%s)" % [path, error_string(err)])
	else:
		created += 1
	return load(path)


func _base(def: BaseDef, id: StringName, title: String, description: String = "", sort_order: int = 0) -> void :
	def.id = id
	def.title = title
	def.description = description
	def.sort_order = sort_order


func _lifetime(stat: StringName, amount: float) -> LifetimeStatAtLeast:
	var c: = LifetimeStatAtLeast.new()
	c.stat = stat
	c.amount = amount
	return c


func _mod(stat: StringName, op: StatModifierEffect.Op, value: float) -> StatModifierEffect:
	var e: = StatModifierEffect.new()
	e.stat = stat
	e.op = op
	e.value = value
	return e


func _phase(key: StringName, amount: float) -> PhaseValueAtLeast:
	var c: = PhaseValueAtLeast.new()
	c.key = key
	c.amount = amount
	return c


func _upgrade_level(upgrade: StringName, level: int) -> UpgradeLevelAtLeast:
	var c: = UpgradeLevelAtLeast.new()
	c.upgrade = upgrade
	c.level = level
	return c


func _placed(part: StringName, any_of: Array[StringName] = []) -> PartPlaced:
	var c: = PartPlaced.new()
	c.part = part
	c.any_of = any_of
	return c


func _all_of(conditions: Array) -> AllOf:
	var c: = AllOf.new()
	c.conditions.assign(conditions)
	return c


func _grant_part(part: StringName) -> GrantPartEffect:
	var e: = GrantPartEffect.new()
	e.part = part
	return e


func _generator(resource: StringName, base_rate: float, size_exponent: float, mult_stat: StringName, per_level: float) -> GeneratorEffect:
	var e: = GeneratorEffect.new()
	e.resource = resource
	e.base_rate = base_rate
	e.size_exponent = size_exponent
	e.mult_stat = mult_stat
	e.per_level_bonus = per_level
	return e


func _grant(resource: StringName, amount: float) -> GrantResourceEffect:
	var e: = GrantResourceEffect.new()
	e.resource = resource
	e.amount = amount
	return e




func _gen_resources() -> void :
	var biomass: = ResourceDef.new()
	_base(biomass, &"biomass", "Biomass", "Living matter. Spend it to adapt and grow.", 0)
	biomass.color = Color(0.55, 1.0, 0.45)
	biomass.reveal_feature = &"hud_biomass"
	_save(biomass, GLOBAL + "resources/biomass.tres")

	var dna: = ResourceDef.new()
	_base(dna, &"dna", "DNA", "Genetic material. Spend it on evolution.", 1)
	dna.color = Color(0.78, 0.55, 1.0)
	dna.reveal_feature = &"hud_dna"
	_save(dna, GLOBAL + "resources/dna.tres")



const STATS: = [
	[&"move_speed", "Swim speed", 4.0, StatDef.Display.NUMBER, " r/s"], 
	[&"thrust", "Thrust", 10.0, StatDef.Display.NUMBER, " r/s²"], 
	[&"water_drag", "Water drag", 3.0, StatDef.Display.NUMBER, "/s"], 
	[&"turn_rate", "Turn rate", 6.0, StatDef.Display.NUMBER, " rad/s"], 
	[&"pickup_radius", "Pickup radius", 1.2, StatDef.Display.NUMBER, " r"], 
	[&"sense_radius", "Sense radius", 8.0, StatDef.Display.NUMBER, " r"], 
	[&"max_hp_mult", "Max HP", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"hp_regen_pct", "HP regeneration", 0.04, StatDef.Display.PERCENT, "/s"], 
	[&"biomass_gain_mult", "Biomass from food", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"plant_mult", "Plant food", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"meat_mult", "Meat food", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"prey_biomass_mult", "Biomass from prey", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"dna_gain_mult", "DNA gain", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"food_spawn_rate", "Food density", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"grow_cost_mult", "Grow cost", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"ability_cooldown_mult", "Ability cooldown", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"frenzy_window", "Frenzy window", 1.5, StatDef.Display.NUMBER, " s"], 
	[&"frenzy_step", "Frenzy per bite", 0.1, StatDef.Display.NUMBER, ""], 
	[&"frenzy_cap_player", "Frenzy cap", 3.0, StatDef.Display.MULTIPLIER, ""], 
	[&"frenzy_cap_auto", "Instinct Frenzy cap", 1.5, StatDef.Display.MULTIPLIER, ""], 
	[&"contact_damage", "Ram damage", 0.0, StatDef.Display.NUMBER, " × Size per hit"], 
	[&"bite_damage", "Bite damage", 0.0, StatDef.Display.NUMBER, " × Size per bite"], 
	[&"auto_offline_eff", "Instinct offline efficiency", 0.5, StatDef.Display.PERCENT, ""], 
	[&"offline_cap_hours", "Offline time cap", 6.0, StatDef.Display.NUMBER, " h"], 
	[&"chloroplast_mult", "Chloroplast output", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"nucleus_mult", "Nucleus output", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"helper_cap", "Daughter cell cap", 2.0, StatDef.Display.NUMBER, ""], 
	[&"helper_rate_mult", "Daughter cell output", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"symbiosis_share", "Symbiosis share", 0.0, StatDef.Display.PERCENT, ""], 
	[&"instinct_sense_mult", "Instinct sense range", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"instinct_priority", "Instinct: Discernment", 0.0, StatDef.Display.NUMBER, ""], 
	[&"instinct_fear", "Instinct: Caution", 0.0, StatDef.Display.NUMBER, ""], 
	[&"instinct_hunger", "Instinct: Predatory Drive", 0.0, StatDef.Display.NUMBER, ""], 
	[&"instinct_scavenger", "Instinct: Scavenger", 0.0, StatDef.Display.NUMBER, ""], 
	[&"instinct_reflex", "Instinct: Reflex", 0.0, StatDef.Display.NUMBER, ""], 
	[&"toxin_damage", "Toxin damage", 0.0, StatDef.Display.NUMBER, " × Size/s"], 
	[&"toxin_cooldown_mult", "Toxin Cloud cooldown", 1.0, StatDef.Display.MULTIPLIER, ""], 

	[&"pierce_damage", "Pierce damage", 0.0, StatDef.Display.NUMBER, " × Size per stab"], 
	[&"pierce_drain", "Pierce drain", 0.0, StatDef.Display.PERCENT, " of damage healed"], 
	[&"shock_damage", "Shock damage", 0.0, StatDef.Display.NUMBER, " × Size per zap"], 
	[&"lure_radius", "Lure reach", 0.0, StatDef.Display.NUMBER, " r"], 
	[&"kill_heal", "Healing per cell eaten or killed", 0.0, StatDef.Display.PERCENT, " of max HP"], 
	[&"bud_cost_mult", "Budding cost", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"jet_cooldown_mult", "Jet cooldown", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"damage_taken_mult", "Damage taken", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"weapon_damage_mult", "Weapon damage", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"lifesteal", "Lifesteal", 0.0, StatDef.Display.PERCENT, " of weapon damage"], 
	[&"venom", "Venom", 0.0, StatDef.Display.PERCENT, " of each hit over 3 s"], 
	[&"regen_delay", "Regeneration delay", 3.0, StatDef.Display.NUMBER, " s"], 
	[&"rupture_loss_mult", "Biomass lost on Rupture", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"carrion_mult", "Carrion", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"engulf_ratio", "Swallows cells below", 0.8, StatDef.Display.PERCENT, " of your Size"], 
	[&"predator_sense_mult", "Noticed from", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"event_rate_mult", "Event frequency", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"plant_regrow_mult", "Plant regrowth", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"adrenaline", "Adrenaline", 0.0, StatDef.Display.PERCENT, " speed and damage after a hit"], 
	[&"spore_burst", "Spore Burst", 0.0, StatDef.Display.NUMBER, " × Size on Rupture"], 

	[&"click_power", "Biomass per Absorb", 1.0, StatDef.Display.NUMBER, ""], 
	[&"click_share", "Absorb bonus", 0.0, StatDef.Display.PERCENT, " of income per second"], 
	[&"process_offline_eff", "Processes while away", 0.2, StatDef.Display.PERCENT, ""], 
	[&"vision", "Sight", 0.0, StatDef.Display.NUMBER, ""], 
	[&"diffusion_mult", "Diffusion output", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"ion_pump_mult", "Ion Pump output", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"pinocytosis_mult", "Pinocytosis output", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"fermentation_mult", "Fermentation output", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"respiration_mult", "Respiration output", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"krebs_mult", "Krebs Cycle output", 1.0, StatDef.Display.MULTIPLIER, ""], 
	[&"beta_mult", "Beta Oxidation output", 1.0, StatDef.Display.MULTIPLIER, ""], 
]



const LAND_STAT_TITLES: = {
	&"move_speed": "Walking speed", &"pickup_radius": "Reach", &"food_spawn_rate": "Food around you", 
	&"bud_cost_mult": "Egg cost", &"chloroplast_mult": "Algae Skin output", 
	&"engulf_ratio": "Swallows creatures below", &"click_power": "Biomass per Heartbeat", 
	&"click_share": "Heartbeat bonus", &"helper_rate_mult": "Brood income", &"helper_cap": "Brood size", 
	&"jet_cooldown_mult": "Pounce cooldown", &"kill_heal": "Healing per kill", 
	&"nucleus_mult": "Germline output", &"toxin_cooldown_mult": "Musk Cloud cooldown", 
	&"toxin_damage": "Musk damage", 
}


func _gen_stats() -> void :
	for i in STATS.size():
		var row: Array = STATS[i]
		var def: = StatDef.new()
		_base(def, row[0], row[1], "", i)
		def.base_value = row[2]
		def.display = row[3]
		def.unit = row[4]
		if LAND_STAT_TITLES.has(row[0]):
			def.stage_titles = {&"creature": LAND_STAT_TITLES[row[0]]}
		_save(def, MICRO + "stats/%s.tres" % row[0])


func _labelled(c: ConditionDef, label: String) -> ConditionDef:
	c.label = label
	return c


func _gen_phase() -> void :
	var micro: = MicroPhaseDef.new()
	_base(micro, &"micro", "Microscopic Stage", "From a speck of protoplasm to the edge of the shore.")
	micro.scene_path = "res://phases/micro/micro_phase.tscn"
	micro.content_dir = MICRO


	micro.next_phase = &"creature"
	micro.exit_title = "Emergence"
	micro.exit_action = "EMERGE"
	micro.exit_feature = &"emergence"
	micro.leave_note = "The tide pool stays behind. Everything you built comes with you."
	var locomotion: = PartLevelAtLeast.new()
	locomotion.any_of = [&"flagellum", &"cilia"]
	locomotion.level = 3
	micro.exit_requirements = [
		_labelled(_phase(&"size", 500.0), "Reach Size 500"), 
		_labelled(_phase(&"colony_size", 8.0), "Have 8 daughter cells"), 
		_labelled(locomotion, "Flagellum or Cilia at level 3"), 
		_labelled(_lifetime(&"defeated_vent_leviathan", 1.0), "Defeat a Vent Leviathan"), 
	]
	_save(micro, GLOBAL + "phases/micro.tres")


func _gen_foods() -> void :
	var speck: = FoodDef.new()
	_base(speck, &"speck", "Nutrient Speck", "Drifting plankton: tiny but everywhere, at any size, and every diet can eat it.", 0)
	speck.value = 1.0
	speck.tags = [&"plankton"]
	speck.color = Color(0.62, 1.0, 0.42)
	speck.shape = FoodDef.Shape.ORB
	speck.radius = 0.07
	speck.scales_with_player = true
	speck.size_ratio = 0.13
	speck.value_exponent = 1.0
	_save(speck, MICRO + "foods/speck.tres")

	var detritus: = FoodDef.new()
	_base(detritus, &"detritus", "Detritus", "A flake of something that used to be alive.", 1)
	detritus.value = 4.0
	detritus.tags = [&"meat"]
	detritus.color = Color(1.0, 0.45, 0.5)
	detritus.shape = FoodDef.Shape.FLAKE
	detritus.radius = 0.11
	_save(detritus, MICRO + "foods/detritus.tres")

	var algae: = FoodDef.new()
	_base(algae, &"algae_clump", "Algae Clump", "A soft, leafy cluster of algae.", 2)
	algae.value = 6.0
	algae.tags = [&"plant"]
	algae.color = Color(0.85, 1.0, 0.3)
	algae.shape = FoodDef.Shape.CLUSTER
	algae.radius = 0.14
	_save(algae, MICRO + "foods/algae_clump.tres")

	var diatom: = FoodDef.new()
	_base(diatom, &"diatom", "Diatom", "A tiny alga in a geometric glass shell.", 3)
	diatom.value = 40.0
	diatom.tags = [&"plant"]
	diatom.color = Color(0.6, 0.95, 1.0)
	diatom.shape = FoodDef.Shape.DISC
	diatom.radius = 0.24
	_save(diatom, MICRO + "foods/diatom.tres")

	var kelp: = FoodDef.new()
	_base(kelp, &"kelp_spore", "Kelp Spore", "A plump spore pod drifting down from the kelp.", 4)
	kelp.value = 300.0
	kelp.tags = [&"plant"]
	kelp.color = Color(0.7, 1.0, 0.5)
	kelp.shape = FoodDef.Shape.POD
	kelp.radius = 0.55
	_save(kelp, MICRO + "foods/kelp_spore.tres")

	var krill: = FoodDef.new()
	_base(krill, &"krill_egg", "Krill Egg Mass", "A bubbly cluster of eggs, rich in fat.", 5)
	krill.value = 900.0
	krill.tags = [&"meat"]
	krill.color = Color(1.0, 0.55, 0.6)
	krill.shape = FoodDef.Shape.CLUSTER
	krill.radius = 0.95
	_save(krill, MICRO + "foods/krill_egg.tres")

	var vent: = FoodDef.new()
	_base(vent, &"vent_bloom", "Vent Bloom", "Microbes that feast on the vents' heat, glowing like embers.", 6)
	vent.value = 2500.0
	vent.tags = [&"plant"]
	vent.color = Color(1.0, 0.62, 0.22)
	vent.shape = FoodDef.Shape.STAR
	vent.radius = 1.25
	_save(vent, MICRO + "foods/vent_bloom.tres")

	var carrion: = FoodDef.new()
	_base(carrion, &"carrion", "Carrion", "What's left of a cell that lost a fight.", 20)
	carrion.value = 0.0
	carrion.tags = [&"meat", &"prey"]
	carrion.color = Color(0.95, 0.4, 0.38)
	carrion.shape = FoodDef.Shape.CHUNK
	carrion.radius = 0.32
	_save(carrion, MICRO + "foods/carrion.tres")

	var orb: = FoodDef.new()
	_base(orb, &"biomass_orb", "Biomass Orb", "Biomass lost in a Rupture. Collect it before it dissolves.", 21)
	orb.value = 0.0
	orb.tags = [&"special"]
	orb.color = Color(0.5, 1.0, 0.85)
	orb.shape = FoodDef.Shape.ORB
	orb.radius = 0.22
	orb.apply_multipliers = false
	orb.lifetime = 20.0
	_save(orb, MICRO + "foods/biomass_orb.tres")


	var fragment: = FoodDef.new()
	_base(fragment, &"gene_fragment", "Gene Fragment", "Loose genes from a dead giant. Any diet can take them in.", 22)
	fragment.value = 0.0
	fragment.dna = 2.0
	fragment.tags = [&"plankton"]
	fragment.color = Color(0.85, 0.6, 1.0)
	fragment.shape = FoodDef.Shape.ORB
	fragment.radius = 0.2
	fragment.scales_with_player = true
	fragment.size_ratio = 0.3
	fragment.value_exponent = 1.0
	_save(fragment, MICRO + "foods/gene_fragment.tres")


	var nectar: = FoodDef.new()
	_base(nectar, &"bloom_nectar", "Bloom Nectar", "Sweet, glowing nectar a Nutrient Bloom leaves behind.", 23)
	nectar.value = 10.0
	nectar.tags = [&"plankton"]
	nectar.color = Color(1.0, 0.45, 0.85)
	nectar.shape = FoodDef.Shape.STAR
	nectar.radius = 0.2
	nectar.scales_with_player = true
	nectar.size_ratio = 0.22
	nectar.value_exponent = 1.0
	nectar.glow = 1.5
	_save(nectar, MICRO + "foods/bloom_nectar.tres")
	var sunlit: = FoodDef.new()
	_base(sunlit, &"sun_algae", "Sunlit Algae", "Algae gorged on sunlight, bright gold.", 24)
	sunlit.value = 15.0
	sunlit.tags = [&"plankton"]
	sunlit.color = Color(1.0, 0.82, 0.3)
	sunlit.shape = FoodDef.Shape.LEAF
	sunlit.radius = 0.25
	sunlit.scales_with_player = true
	sunlit.size_ratio = 0.28
	sunlit.value_exponent = 1.0
	sunlit.glow = 2.0
	_save(sunlit, MICRO + "foods/sun_algae.tres")


func _gen_creatures() -> void :
	var bodies: = _gen_bodies()
	const PREY: = CreatureDef.Role.PREY
	const PRED: = CreatureDef.Role.PREDATOR
	const HAZARD: = CreatureDef.Role.HAZARD
	var rows: = [


		[&"archaea", "Archaea", "A tiny, hardy grazer drifting through the shallows.", PREY, 
			[0.6, 0.35, 1.0], 1, 1.0, 2.6, 6.0, true, [&"plant"], false, 0.0, 0.0, 0.0, 1.0, 0.0, 
			Color(0.12, 0.3, 0.3), Color(0.55, 0.95, 0.85), Color(0.5, 0.9, 0.8), 0.35], 
		[&"bacterium", "Bacterium", "A simple rod-shaped cell grazing on specks. Easy prey.", PREY, 
			[2.5, 1.5, 4.0], 1, 1.2, 2.0, 5.0, true, [&"plant"], false, 0.0, 0.0, 0.0, 1.0, 1.0, 
			Color(0.18, 0.22, 0.45), Color(0.55, 0.65, 1.0), Color(0.5, 0.6, 1.0), 0.3], 
		[&"flagellate", "Flagellate", "A nervous grazer that bolts when it senses danger.", PREY, 
			[4.0, 2.5, 6.5], 2, 1.0, 3.4, 8.0, true, [&"plant"], false, 0.0, 0.0, 0.0, 1.0, 1.0, 
			Color(0.32, 0.18, 0.45), Color(0.85, 0.6, 1.0), Color(0.8, 0.55, 1.0), 0.25], 
		[&"rotifer", "Rotifer", "A spinning predator. It hunts smaller cells in short bursts, then rests.", PRED, 
			[9.0, 6.0, 14.0], 2, 0.8, 3.6, 7.0, true, [&"meat"], true, 3.5, 3.0, 0.8, 1.5, 4.0, 
			Color(0.45, 0.08, 0.18), Color(1.0, 0.45, 0.35), Color(1.0, 0.35, 0.5), 0.2], 
		[&"ciliate", "Ciliate", "A slipper-shaped cell fringed with beating hairs. It sweeps up algae and smaller cells.", PREY, 
			[15.0, 9.0, 24.0], 3, 1.0, 3.0, 9.0, true, [&"plant"], true, 4.0, 3.0, 0.0, 1.0, 3.0, 
			Color(0.15, 0.3, 0.4), Color(0.6, 0.9, 1.0), Color(0.55, 0.85, 1.0), 0.2], 
		[&"amoeba", "Amoeba", "Slow, shapeless and patient. It engulfs whatever it touches.", PRED, 
			[45.0, 28.0, 80.0], 3, 0.7, 1.6, 9.0, false, [&"plant", &"meat"], true, 8.0, 4.0, 0.6, 3.0, 10.0, 
			Color(0.5, 0.22, 0.05), Color(1.0, 0.7, 0.3), Color(1.0, 0.55, 0.2), 0.8], 
		[&"copepod_larva", "Copepod Larva", "A twitchy crustacean larva that darts away in bursts.", PREY, 
			[70.0, 40.0, 120.0], 4, 1.0, 4.2, 9.0, true, [&"plant"], false, 0.0, 0.0, 0.0, 1.5, 8.0, 
			Color(0.45, 0.25, 0.08), Color(1.0, 0.75, 0.45), Color(1.0, 0.65, 0.35), 0.2], 
		[&"nematode", "Nematode", "A thrashing roundworm. Long, fast and always hungry.", PRED, 
			[350.0, 200.0, 700.0], 4, 0.8, 2.4, 8.0, false, [&"meat"], true, 6.0, 4.0, 0.5, 2.0, 20.0, 
			Color(0.4, 0.38, 0.3), Color(0.95, 0.9, 0.75), Color(0.9, 0.85, 0.65), 0.45], 
		[&"daphnia", "Water Flea", "A see-through grazer the size of a world. Gentle, unless you're in the way.", PREY, 
			[1200.0, 700.0, 2500.0], 5, 1.0, 2.0, 8.0, true, [&"plant"], false, 0.0, 0.0, 0.0, 2.0, 30.0, 
			Color(0.45, 0.3, 0.12), Color(1.0, 0.85, 0.55), Color(1.0, 0.8, 0.45), 0.2], 
		[&"fish_fry", "Fish Fry", "A newly hatched fish. To a cell, a leviathan.", PRED, 
			[5000.0, 2500.0, 15000.0], 6, 1.0, 3.0, 9.0, false, [&"meat"], true, 6.0, 5.0, 0.4, 2.0, 80.0, 
			Color(0.25, 0.32, 0.4), Color(0.8, 0.9, 1.0), Color(0.7, 0.85, 1.0), 0.15], 
		[&"hydra_polyp", "Hydra Polyp", "Rooted in place, it waits. Its stinging tentacles reach farther than they look.", HAZARD, 
			[150.0, 90.0, 260.0], 4, 0.5, 0.2, 3.0, false, [], true, 0.0, 0.0, 0.6, 2.0, 20.0, 
			Color(0.35, 0.06, 0.22), Color(1.0, 0.5, 0.75), Color(1.0, 0.4, 0.65), 0.35], 
		[&"vent_leviathan", "Vent Leviathan", "The apex of the Thermal Vents. It coils, then lunges.", PRED, 
			[220.0, 150.0, 1500.0], 4, 0.0, 3.2, 12.0, false, [&"meat"], true, 9.0, 2.6, 0.5, 2.0, 75.0, 
			Color(0.24, 0.035, 0.02), Color(1.0, 0.4, 0.12), Color(1.0, 0.3, 0.06), 0.15], 

		[&"heliozoan", "Sun Animalcule", "A drifting ball of glassy spines. Whatever presses against it (or bites it) gets pricked: swallow it whole once you're big enough, or strike it from a distance.", PREY, 
			[14.0, 8.0, 30.0], 2, 0.7, 0.9, 5.0, false, [&"plant"], false, 0.0, 0.0, 0.9, 1.2, 1.0, 
			Color(0.4, 0.3, 0.08), Color(1.0, 0.9, 0.5), Color(1.0, 0.85, 0.4), 0.25], 
		[&"didinium", "Didinium", "A barrel-shaped hunter with a ramming snout. It winds up, then lunges: watch for the red lane.", PRED, 
			[30.0, 18.0, 50.0], 3, 0.8, 3.6, 9.0, true, [&"meat"], true, 3.0, 3.5, 0.9, 1.3, 1.5, 
			Color(0.38, 0.1, 0.3), Color(1.0, 0.55, 0.85), Color(1.0, 0.45, 0.8), 0.2], 
		[&"tardigrade", "Water Bear", "A plump, armored grazer on eight stubby legs. It minds its own business until something bites it.", PRED, 
			[220.0, 120.0, 450.0], 4, 0.9, 1.3, 7.0, false, [&"plant"], false, 6.0, 2.0, 1.0, 3.2, 2.5, 
			Color(0.4, 0.3, 0.2), Color(1.0, 0.85, 0.65), Color(0.95, 0.8, 0.6), 0.2], 
		[&"planarian", "Planarian", "A gliding flatworm with crossed eyes. It regrows its wounds in moments, so finish it fast.", PRED, 
			[1000.0, 600.0, 2500.0], 5, 1.0, 2.6, 9.0, false, [&"meat"], true, 7.0, 3.0, 0.7, 2.0, 3.0, 
			Color(0.28, 0.22, 0.2), Color(0.9, 0.75, 0.65), Color(0.85, 0.7, 0.6), 0.25], 
	]


	var special: = {
		&"hydra_polyp": {"sting_reach": 2.3}, 
		&"vent_leviathan": {"apex": true, "apex_size_ratio": 1.6, "home_zone": &"thermal_vents", 
			"lunge_windup": 1.1, "lunge_time": 0.55, "lunge_speed_mult": 4.2, "lunge_damage_seconds": 5.0}, 
		&"heliozoan": {"thorns": true, "bite_cooldown": 1.0, "knockback": 9.0}, 
		&"didinium": {"lunge_windup": 0.55, "lunge_time": 0.35, "lunge_speed_mult": 3.4, 
			"lunge_damage_seconds": 2.5, "lunge_knockback": 10.0}, 
		&"tardigrade": {"passive": true, "knockback": 9.0}, 
		&"planarian": {"regen_pct": 0.04}, 
	}
	for i in rows.size():
		var row: Array = rows[i]
		var sizes: Array = row[4]
		var c: = CreatureDef.new()
		_base(c, row[0], row[1], row[2], i)
		c.role = row[3]
		c.size = sizes[0]
		c.size_min = sizes[1]
		c.size_max = sizes[2]
		c.min_tier = row[5]
		c.spawn_weight = row[6]
		c.speed = row[7]
		c.sense_radii = row[8]
		c.flees = row[9]
		c.diet.assign(row[10])
		c.hunts = row[11]
		c.chase_duration = row[12]
		c.rest_duration = row[13]
		c.bite_per_size = row[14]
		c.hp_mult = row[15]
		c.dna = row[16]
		c.body_color = row[17]
		c.inner_color = row[18]
		c.rim_color = row[19]
		c.body_plan = bodies[row[0]]
		c.body_variation = row[20]
		var extra: Dictionary = special.get(row[0], {})
		for key: String in extra:
			c.set(key, extra[key])
		_save(c, MICRO + "creatures/%s.tres" % row[0])






func _stroke(points: Array, flags: int = 0) -> Array:
	var s: = PackedVector3Array()
	for p: Array in points:
		s.append(Vector3(p[0], p[1], p[2]))
	return [s, flags]


func _deco(visual: PartDef.Visual, at: Vector2, mirror: bool = false, size: float = 1.0, on_top: bool = false, 
		direction: Vector2 = Vector2.ZERO, color: Color = Color(0, 0, 0, 0)) -> BodyDecoration:
	var d: = BodyDecoration.new()
	d.visual = visual
	d.at = at
	d.mirror = mirror
	d.size = size
	d.on_top = on_top
	d.direction = direction
	d.color = color
	return d


func _body(id: String, height: float, strokes: Array, decorations: Array = []) -> BodyPlan:
	var plan: = BodyPlan.new()
	for st: Array in strokes:
		plan.strokes.append(st[0])
		plan.stroke_flags.append(st[1])
	plan.height = height
	plan.decorations.assign(decorations)
	return _save(plan, MICRO + "bodies/%s.tres" % id) as BodyPlan


func _gen_bodies() -> Dictionary:
	const M: = BodyPlan.FLAG_MIRROR
	const OPT: = BodyPlan.FLAG_OPTIONAL
	var green: = Color(0.5, 1.0, 0.4)
	var dark_eye: = Color(0.06, 0.06, 0.1)
	var out: = {}

	out[&"archaea"] = _body("archaea", 0.6, [
		_stroke([[0.0, -0.15, 0.85], [0.0, 0.15, 0.85]]), 
		_stroke([[0.72, 0.42, 0.3]], OPT), _stroke([[-0.78, 0.05, 0.32]], OPT), 
		_stroke([[0.5, -0.68, 0.28]], OPT), _stroke([[-0.45, -0.72, 0.26]], OPT), 
		_stroke([[-0.25, 0.9, 0.24]], OPT), 
	], [_deco(PartDef.Visual.FLAGELLUM, Vector2(0.0, -1.0), false, 0.55, false, Vector2(0.0, -1.0))])

	out[&"bacterium"] = _body("bacterium", 0.8, [
		_stroke([[0.0, -0.85, 0.52], [0.0, 0.85, 0.52]]), 
	], [_deco(PartDef.Visual.FLAGELLUM, Vector2(0.2, -1.3), true, 0.6, false, Vector2(0.25, -1.0))])

	out[&"flagellate"] = _body("flagellate", 0.6, [
		_stroke([[0.0, 0.75, 0.6], [0.0, 0.05, 0.7], [0.0, -0.8, 0.42], [0.0, -1.3, 0.14]]), 
	], [
		_deco(PartDef.Visual.FLAGELLUM, Vector2(0.0, 1.3), false, 0.95, false, Vector2(0.0, 1.0)), 
		_deco(PartDef.Visual.EYESPOT, Vector2(0.18, 0.75), false, 0.9, true, Vector2.ZERO, Color(1.0, 0.35, 0.2)), 
		_deco(PartDef.Visual.CHLOROPLAST, Vector2(-0.22, 0.12), false, 0.9, true, Vector2.ZERO, green), 
		_deco(PartDef.Visual.CHLOROPLAST, Vector2(0.22, -0.35), false, 0.8, true, Vector2.ZERO, green), 
	])

	out[&"rotifer"] = _body("rotifer", 0.6, [
		_stroke([[0.0, 0.55, 0.62], [0.0, -0.25, 0.68], [0.0, -0.95, 0.45], [0.0, -1.5, 0.22]]), 
		_stroke([[0.12, 0.8, 0.34], [0.5, 1.05, 0.36]], M), 
		_stroke([[0.04, -1.55, 0.13], [0.24, -1.95, 0.08]], M), 
	], [
		_deco(PartDef.Visual.CILIA, Vector2(0.78, 1.3), true, 0.9, false, Vector2(0.45, 1.0)), 
		_deco(PartDef.Visual.JAW, Vector2(0.0, 1.0), false, 0.75, false, Vector2(0.0, 1.0)), 
	])

	out[&"ciliate"] = _body("ciliate", 0.55, [
		_stroke([[0.0, 1.0, 0.5], [0.08, 0.35, 0.72], [0.02, -0.45, 0.7], [-0.05, -1.05, 0.48]]), 
	], [
		_deco(PartDef.Visual.CILIA, Vector2(0.62, 0.55), true, 0.8), 
		_deco(PartDef.Visual.CILIA, Vector2(0.7, -0.45), true, 0.8), 
		_deco(PartDef.Visual.CILIA, Vector2(0.0, -1.5), false, 0.8, false, Vector2(0.0, -1.0)), 
		_deco(PartDef.Visual.NUCLEUS, Vector2(-0.1, 0.2), false, 1.1, true, Vector2.ZERO, Color(0.75, 0.85, 1.0)), 
		_deco(PartDef.Visual.VACUOLE, Vector2(0.18, -0.55), false, 0.9, true), 
	])

	var pods: Array = [_stroke([[0.0, 0.0, 0.95]])]
	for deg: float in [15.0, 80.0, 145.0, 205.0, 265.0, 320.0]:
		var a: = deg_to_rad(deg)
		var dir: = Vector2(sin(a), cos(a))
		var side: = Vector2(cos(a), - sin(a))
		var p0: = dir * 0.45
		var p1: = dir * 1.1 + side * 0.12
		var p2: = dir * 1.65 + side * 0.25
		pods.append(_stroke([[p0.x, p0.y, 0.55], [p1.x, p1.y, 0.42], [p2.x, p2.y, 0.28]], OPT))
	out[&"amoeba"] = _body("amoeba", 0.45, pods, [
		_deco(PartDef.Visual.NUCLEUS, Vector2(0.15, 0.1), false, 1.4, true), 
		_deco(PartDef.Visual.VACUOLE, Vector2(-0.35, -0.25), false, 1.1, true), 
		_deco(PartDef.Visual.VACUOLE, Vector2(0.35, -0.35), false, 0.7, true), 
	])

	out[&"copepod_larva"] = _body("copepod_larva", 0.6, [
		_stroke([[0.0, 0.55, 0.78], [0.0, -0.25, 0.7], [0.0, -0.85, 0.42]]), 
		_stroke([[0.45, 0.85, 0.16], [1.05, 1.35, 0.11], [1.55, 1.6, 0.07]], M), 
		_stroke([[0.6, 0.3, 0.17], [1.3, 0.35, 0.12], [1.9, 0.1, 0.07]], M), 
		_stroke([[0.55, -0.25, 0.15], [1.15, -0.55, 0.1], [1.55, -0.95, 0.06]], M), 
	], [
		_deco(PartDef.Visual.EYESPOT, Vector2(0.0, 0.85), false, 1.1, true, Vector2.ZERO, Color(0.9, 0.15, 0.1)), 
		_deco(PartDef.Visual.SPIKE, Vector2(0.25, -1.2), true, 0.6, false, Vector2(0.3, -1.0)), 
	])

	out[&"nematode"] = _body("nematode", 0.85, [
		_stroke([[0.0, 2.6, 0.26], [0.18, 1.6, 0.34], [-0.12, 0.5, 0.38], [0.14, -0.6, 0.38], 
			[-0.12, -1.7, 0.32], [0.05, -2.6, 0.18], [0.0, -3.0, 0.06]]), 
	], [_deco(PartDef.Visual.JAW, Vector2(0.0, 2.86), false, 0.5, false, Vector2(0.0, 1.0))])


	out[&"daphnia"] = _body("daphnia", 0.75, [
		_stroke([[0.0, 0.35, 0.9], [0.05, -0.45, 0.85], [0.0, -1.0, 0.55]]), 
		_stroke([[0.0, 0.95, 0.55], [0.0, 1.35, 0.42]]), 
		_stroke([[0.0, -1.4, 0.2], [0.0, -2.3, 0.05]]), 
		_stroke([[0.35, 1.25, 0.17], [1.0, 1.35, 0.13], [1.7, 1.05, 0.09]], M), 
		_stroke([[1.0, 1.35, 0.1], [1.6, 1.75, 0.06]], M), 
	], [
		_deco(PartDef.Visual.EYESPOT, Vector2(0.0, 1.4), false, 1.5, true, Vector2.ZERO, dark_eye), 
		_deco(PartDef.Visual.VACUOLE, Vector2(0.15, -0.5), false, 0.8, true, Vector2.ZERO, Color(0.55, 0.9, 0.45)), 
		_deco(PartDef.Visual.VACUOLE, Vector2(-0.15, -0.3), false, 0.7, true, Vector2.ZERO, Color(0.55, 0.9, 0.45)), 
		_deco(PartDef.Visual.CILIA, Vector2(1.72, 1.05), true, 0.6), 
	])

	out[&"fish_fry"] = _body("fish_fry", 0.7, [
		_stroke([[0.0, 1.45, 0.42], [0.0, 0.85, 0.62], [0.0, 0.0, 0.55], [0.0, -0.9, 0.38], [0.0, -1.6, 0.2]]), 
		_stroke([[0.0, -1.6, 0.18], [0.4, -2.2, 0.12], [0.55, -2.5, 0.06]], M), 
		_stroke([[0.45, 0.75, 0.16], [0.95, 0.35, 0.1]], M), 
	], [_deco(PartDef.Visual.EYESPOT, Vector2(0.3, 1.15), true, 1.3, true, Vector2.ZERO, dark_eye)])

	var crown: Array = [_stroke([[0.0, -0.1, 0.72], [0.0, 0.1, 0.72]])]
	for spec: Array in [[35.0, 0], [95.0, 0], [150.0, OPT]]:
		var a: = deg_to_rad(float(spec[0]))
		var dir: = Vector2(sin(a), cos(a))
		var side: = Vector2(cos(a), - sin(a))
		var p0: = dir * 0.55
		var p1: = dir * 1.3 + side * 0.1
		var p2: = dir * 2.0 + side * 0.25
		crown.append(_stroke([[p0.x, p0.y, 0.2], [p1.x, p1.y, 0.12], [p2.x, p2.y, 0.06]], M | int(spec[1])))
	crown.append(_stroke([[0.0, 0.55, 0.2], [0.1, 1.3, 0.12], [0.2, 2.0, 0.06]], OPT))
	crown.append(_stroke([[0.0, -0.55, 0.2], [-0.1, -1.3, 0.12], [-0.2, -2.0, 0.06]], OPT))
	out[&"hydra_polyp"] = _body("hydra_polyp", 0.5, crown, [
		_deco(PartDef.Visual.VACUOLE, Vector2(0.0, 0.0), false, 1.3, true, Vector2.ZERO, Color(1.0, 0.55, 0.75)), 
		_deco(PartDef.Visual.CILIA, Vector2(1.15, 1.6), true, 0.55, false, Vector2(0.57, 0.82)), 
		_deco(PartDef.Visual.CILIA, Vector2(1.95, -0.2), true, 0.55, false, Vector2(1.0, -0.1)), 
	])


	var ember: = Color(1.0, 0.8, 0.3)
	out[&"vent_leviathan"] = _body("vent_leviathan", 0.65, [
		_stroke([[0.0, 1.6, 0.55], [0.0, 0.9, 0.62], [0.15, 0.0, 0.55], [-0.12, -0.9, 0.45], 
			[0.08, -1.8, 0.32], [0.0, -2.5, 0.16]]), 
		_stroke([[0.3, 1.9, 0.18], [0.55, 2.4, 0.08]], M), 
		_stroke([[0.45, 0.7, 0.2], [1.05, 0.35, 0.1]], M), 
		_stroke([[0.4, -0.5, 0.16], [0.9, -0.8, 0.08]], M | OPT), 
		_stroke([[0.0, -2.5, 0.14], [0.35, -2.9, 0.08]], M), 
	], [
		_deco(PartDef.Visual.JAW, Vector2(0.0, 2.1), false, 1.0, false, Vector2(0.0, 1.0)), 
		_deco(PartDef.Visual.EYESPOT, Vector2(0.28, 1.55), true, 1.1, true, Vector2.ZERO, ember), 
		_deco(PartDef.Visual.SPIKE, Vector2(0.5, 0.1), true, 0.8, false, Vector2(1.0, 0.1)), 
		_deco(PartDef.Visual.SPIKE, Vector2(0.4, -1.0), true, 0.65, false, Vector2(1.0, -0.2)), 
	])

	var spines: Array = [_deco(PartDef.Visual.NUCLEUS, Vector2(0.0, 0.0), false, 1.2, true, Vector2.ZERO, Color(1.0, 0.95, 0.7))]
	for i in 12:
		var a: = TAU * i / 12.0
		var dir: = Vector2(sin(a), cos(a))
		spines.append(_deco(PartDef.Visual.SPIKE, dir * 0.92, false, 0.9, false, dir, Color(1.0, 0.95, 0.75)))
	out[&"heliozoan"] = _body("heliozoan", 0.8, [_stroke([[0.0, -0.08, 0.9], [0.0, 0.08, 0.9]])], spines)

	out[&"didinium"] = _body("didinium", 0.7, [
		_stroke([[0.0, 0.7, 0.6], [0.0, 0.0, 0.74], [0.0, -0.7, 0.58]]), 
		_stroke([[0.0, 0.95, 0.3], [0.0, 1.35, 0.13]]), 
	], [
		_deco(PartDef.Visual.CILIA, Vector2(0.7, 0.35), true, 0.8, false, Vector2(1.0, 0.25)), 
		_deco(PartDef.Visual.CILIA, Vector2(0.66, -0.45), true, 0.8, false, Vector2(1.0, -0.25)), 
		_deco(PartDef.Visual.JAW, Vector2(0.0, 1.45), false, 0.45, false, Vector2(0.0, 1.0)), 
	])

	var bear: Array = [
		_stroke([[0.0, 1.05, 0.5], [0.0, 0.35, 0.66], [0.0, -0.4, 0.66], [0.0, -1.05, 0.48]]), 
		_stroke([[0.0, 1.35, 0.26]]), 
	]
	var claws: Array = [_deco(PartDef.Visual.EYESPOT, Vector2(0.17, 1.2), true, 0.8, true, Vector2.ZERO, dark_eye)]
	for y: float in [0.75, 0.2, -0.35, -0.9]:
		bear.append(_stroke([[0.45, y, 0.21], [0.85, y - 0.05, 0.15]], M))
		claws.append(_deco(PartDef.Visual.SPIKE, Vector2(0.98, y - 0.05), true, 0.35, false, Vector2(1.0, -0.1)))
	out[&"tardigrade"] = _body("tardigrade", 0.65, bear, claws)

	out[&"planarian"] = _body("planarian", 0.35, [
		_stroke([[0.0, 1.3, 0.42], [0.0, 0.6, 0.58], [0.0, -0.3, 0.55], [0.0, -1.2, 0.36], [0.0, -1.9, 0.12]]), 
		_stroke([[0.25, 1.35, 0.17], [0.62, 1.45, 0.1]], M), 
	], [
		_deco(PartDef.Visual.EYESPOT, Vector2(0.17, 1.05), true, 0.9, true, Vector2.ZERO, dark_eye), 
		_deco(PartDef.Visual.JAW, Vector2(0.0, 1.62), false, 0.4, false, Vector2(0.0, 1.0)), 
	])
	return out


func _gen_zones() -> void :
	var rows: = [

		[&"shallows", "Shallows", 0.0, 0.45, 1, 1.0, 1.0, 0.6, 0.25, Color(1.0, 1.0, 1.0)], 
		[&"algae_mat", "Algae Mat", 0.45, 0.8, 1, 2.0, 1.3, 1.5, 1.6, Color(0.85, 1.4, 0.75)], 
		[&"thermal_vents", "Thermal Vents", 0.8, 1.0, 4, 0.5, 2.0, 1.0, 2.0, Color(1.7, 0.85, 0.5)], 
	]
	for i in rows.size():
		var row: Array = rows[i]
		var z: = ZoneDef.new()
		_base(z, row[0], row[1], "", i)
		z.range_min = row[2]
		z.range_max = row[3]
		z.min_tier = row[4]
		z.plant_mult = row[5]
		z.meat_mult = row[6]
		z.prey_mult = row[7]
		z.predator_mult = row[8]
		z.floor_tint = row[9]
		_save(z, MICRO + "zones/%s.tres" % row[0])




func _gen_plants() -> void :

	var foods: = [
		[&"algae_bead", "Algae Bead", "A bead on a strand of filament algae.", FoodDef.Shape.CLUSTER, Color(0.72, 1.0, 0.35), 1.5, 1.3, 0.0], 
		[&"kelp_blade", "Kelp Blade", "A tender blade of a kelp frond.", FoodDef.Shape.LEAF, Color(0.55, 0.92, 0.3), 1.5, 1.3, 0.0], 
		[&"lettuce_leaf", "Sea Lettuce Leaf", "A broad, ruffled sheet of sea lettuce.", FoodDef.Shape.LEAF, Color(0.62, 1.0, 0.6), 2.0, 1.3, 0.0], 
		[&"sulfur_knob", "Sulfur Knob", "A knob of sulfur bacteria, warm from the vents.", FoodDef.Shape.STAR, Color(1.0, 0.75, 0.3), 2.5, 1.3, 0.0], 
		[&"spore_capsule", "Spore Capsule", "The filament's spores, packed with genes.", FoodDef.Shape.ORB, Color(0.95, 1.0, 0.55), 1.0, 1.3, 2.0], 
		[&"kelp_seed", "Kelp Seed Pod", "A glowing seed pod at the tip of a frond.", FoodDef.Shape.POD, Color(1.0, 0.95, 0.5), 1.0, 1.3, 4.0], 
		[&"sulfur_spore", "Sulfur Spore", "A spore cluster at the heart of a vent tuft.", FoodDef.Shape.ORB, Color(1.0, 0.85, 0.45), 1.0, 1.3, 6.0], 
		[&"lettuce_seed", "Sea Lettuce Spores", "A cluster of spores at the lettuce's holdfast.", FoodDef.Shape.POD, Color(0.85, 1.0, 0.6), 1.0, 1.3, 2.0], 
	]
	for row in foods:
		var f: = FoodDef.new()
		_base(f, row[0], row[1], row[2])
		f.shape = row[3]
		f.color = row[4]
		f.value = row[5]
		f.value_exponent = row[6]
		f.dna = row[7]
		f.tags = [&"plant"]
		f.radius = 1.0
		f.still = true
		_save(f, MICRO + "foods/%s.tres" % row[0])

	var plants: = [
		[&"algae_filament", "Algae Filament", "A strand of beaded algae. The beads grow back.", 
			PlantDef.Form.FILAMENT, &"algae_bead", 7, 20.0, 4.0, 0.07, Color(0.3, 0.6, 0.25), &"spore_capsule"], 
		[&"kelp_frond", "Kelp Frond", "A drifting frond with blades on both sides and a seed pod at the tip.", 
			PlantDef.Form.FROND, &"kelp_blade", 8, 25.0, 6.0, 0.13, Color(0.35, 0.55, 0.2), &"kelp_seed"], 
		[&"sea_lettuce", "Sea Lettuce", "Broad leaves fanning from a holdfast, with spores at its heart.", 
			PlantDef.Form.LETTUCE, &"lettuce_leaf", 6, 30.0, 4.5, 0.2, Color(0.3, 0.6, 0.35), &"lettuce_seed"], 
		[&"sulfur_tuft", "Sulfur Tuft", "Bacterial tufts that feed on the vents' heat.", 
			PlantDef.Form.TUFT, &"sulfur_knob", 7, 18.0, 3.5, 0.09, Color(0.6, 0.4, 0.15), &"sulfur_spore"], 
	]
	for i in plants.size():
		var row: Array = plants[i]
		var p: = PlantDef.new()
		_base(p, row[0], row[1], row[2], i)
		p.form = row[3]
		p.leaf = load(MICRO + "foods/%s.tres" % row[4]) as FoodDef
		p.leaves = row[5]
		p.regrow_seconds = row[6]
		p.length_radii = row[7]
		p.leaf_scale = row[8]
		p.stalk_color = row[9]
		if row[10] != &"":
			p.seed_pod = load(MICRO + "foods/%s.tres" % row[10]) as FoodDef
		_save(p, MICRO + "plants/%s.tres" % row[0])


func _plant_spawn(id: StringName, count: int, zone: StringName = &"") -> PlantSpawn:
	var s: = PlantSpawn.new()
	s.plant = load(MICRO + "plants/%s.tres" % id) as PlantDef
	s.count = count
	s.zone = zone
	return s


func _spawn(food_path: String, density: float, max_count: int, zone: StringName = &"") -> SpawnEntry:
	var e: = SpawnEntry.new()
	e.food = load(food_path) as FoodDef
	e.density = density
	e.max_count = max_count
	e.zone = zone
	return e


func _gen_tiers() -> void :
	var t2: = TierDef.new()
	_base(t2, &"t2_prokaryote", "Prokaryote", 
		"Bigger prey and real predators share these waters. Engulf anything under 80% of your Size.", 2)
	t2.index = 2
	t2.size_gate = 5.0
	t2.biome_scale = 900.0
	t2.external_sockets = 3
	t2.internal_slots = 0
	t2.water_color = Color(0.012, 0.04, 0.075)
	t2.plant_spawns.assign([_plant_spawn(&"algae_filament", 4)])
	t2.food_spawns = [
		_spawn(MICRO + "foods/speck.tres", 22.0, 400), 
		_spawn(MICRO + "foods/detritus.tres", 2.0, 40), 
		_spawn(MICRO + "foods/algae_clump.tres", 4.0, 70), 
		_spawn(MICRO + "foods/diatom.tres", 2.5, 80), 
	]
	_save(t2, MICRO + "tiers/t2_prokaryote.tres")

	var t3: = TierDef.new()
	_base(t3, &"t3_eukaryote", "Eukaryote", 
		"Complex life. Richer food, larger cells — and patient hunters.", 3)
	t3.index = 3
	t3.size_gate = 25.0
	t3.biome_scale = 2000.0
	t3.external_sockets = 5
	t3.internal_slots = 2
	t3.water_color = Color(0.02, 0.055, 0.05)
	t3.plant_spawns.assign([_plant_spawn(&"algae_filament", 3), _plant_spawn(&"kelp_frond", 4)])
	t3.food_spawns = [
		_spawn(MICRO + "foods/speck.tres", 20.0, 300), 
		_spawn(MICRO + "foods/detritus.tres", 1.5, 40), 
		_spawn(MICRO + "foods/algae_clump.tres", 2.5, 70), 
		_spawn(MICRO + "foods/diatom.tres", 3.0, 150), 
		_spawn(MICRO + "foods/kelp_spore.tres", 1.2, 60), 
	]
	_save(t3, MICRO + "tiers/t3_eukaryote.tres")

	var t4: = TierDef.new()
	_base(t4, &"t4_colonial", "Colonial", 
		"Big enough to bud daughter cells. The Thermal Vents glow with rich food, and something guards them.", 4)
	t4.index = 4
	t4.size_gate = 100.0
	t4.biome_scale = 4000.0
	t4.external_sockets = 8
	t4.internal_slots = 4
	t4.water_color = Color(0.03, 0.04, 0.062)
	t4.plant_spawns.assign([_plant_spawn(&"kelp_frond", 4), _plant_spawn(&"sea_lettuce", 3), _plant_spawn(&"sulfur_tuft", 4, &"thermal_vents")])
	t4.food_spawns = [
		_spawn(MICRO + "foods/speck.tres", 20.0, 300), 
		_spawn(MICRO + "foods/kelp_spore.tres", 1.0, 110), 
		_spawn(MICRO + "foods/krill_egg.tres", 0.6, 70), 
		_spawn(MICRO + "foods/vent_bloom.tres", 0.6, 45, &"thermal_vents"), 
	]
	_save(t4, MICRO + "tiers/t4_colonial.tres")

	var t5: = TierDef.new()

	_base(t5, &"t5_worm", "Worm", 
		"Your cells become one body, with a head and a tail. The seafloor opens up: dig into it, and watch for what hunts above.", 5)
	t5.index = 5
	t5.size_gate = 500.0
	t5.biome_scale = 9000.0
	t5.external_sockets = 8
	t5.internal_slots = 4
	t5.water_color = Color(0.025, 0.07, 0.08)
	t5.plant_spawns.assign([_plant_spawn(&"kelp_frond", 4), _plant_spawn(&"sea_lettuce", 4), _plant_spawn(&"sulfur_tuft", 5, &"thermal_vents")])
	t5.food_spawns = [
		_spawn(MICRO + "foods/speck.tres", 20.0, 300), 
		_spawn(MICRO + "foods/kelp_spore.tres", 0.6, 70), 
		_spawn(MICRO + "foods/krill_egg.tres", 0.8, 100), 
		_spawn(MICRO + "foods/vent_bloom.tres", 0.7, 60, &"thermal_vents"), 
	]
	_save(t5, MICRO + "tiers/t5_worm.tres")

	var t1: = TierDef.new()
	_base(t1, &"t1_protocell", "Protocell", "A speck of life in a vast tide pool.", 1)
	t1.index = 1
	t1.size_gate = 1.0
	t1.biome_scale = 400.0
	t1.external_sockets = 1
	t1.internal_slots = 0
	t1.food_spawns = [
		_spawn(MICRO + "foods/speck.tres", 30.0, 450), 
		_spawn(MICRO + "foods/detritus.tres", 2.0, 40), 
		_spawn(MICRO + "foods/algae_clump.tres", 3.0, 60), 
	]
	_save(t1, MICRO + "tiers/t1_protocell.tres")


func _gen_upgrades() -> void :
	var rows: = [

		[&"metabolism", "Metabolism", "Extract more Biomass from everything you eat.", 25.0, 1.15, -1, 
			_mod(&"biomass_gain_mult", StatModifierEffect.Op.ADD_PCT, 0.15), _lifetime(&"biomass_earned", 10.0), 10], 
		[&"permeability", "Permeability", "A leakier membrane absorbs food from farther away.", 15.0, 1.15, 25, 
			_mod(&"pickup_radius", StatModifierEffect.Op.ADD_PCT, 0.1), _lifetime(&"biomass_earned", 10.0), 20], 
		[&"cytoplasm_flow", "Cytoplasm Flow", "Faster internal streaming lets you swim faster.", 20.0, 1.16, 20, 
			_mod(&"move_speed", StatModifierEffect.Op.ADD_PCT, 0.08), _lifetime(&"biomass_earned", 10.0), 30], 
		[&"chemotaxis", "Chemotaxis", "Follow chemical trails: food is more plentiful around you.", 100.0, 1.17, 20, 
			_mod(&"food_spawn_rate", StatModifierEffect.Op.ADD_PCT, 0.1), _lifetime(&"food_eaten", 50.0), 40], 
		[&"growth_hormone", "Growth Hormone", "Growing costs less Biomass.", 500.0, 1.2, 15, 
			_mod(&"grow_cost_mult", StatModifierEffect.Op.MULT, 0.97), _lifetime(&"grows", 1.0), 50], 
		[&"membrane_thickness", "Membrane Thickness", "A tougher membrane: more health before it ruptures.", 300.0, 1.15, -1, 
			_mod(&"max_hp_mult", StatModifierEffect.Op.ADD_PCT, 0.15), _phase(&"tier", 2.0), 60], 
		[&"digestive_enzymes", "Digestive Enzymes", "Break living prey down further for more Biomass.", 1000.0, 1.15, -1, 
			_mod(&"prey_biomass_mult", StatModifierEffect.Op.ADD_PCT, 0.2), _lifetime(&"prey_eaten", 1.0), 70], 
		[&"endurance", "Endurance", "Abilities like Dash recharge faster.", 2000.0, 1.18, 10, 
			_mod(&"ability_cooldown_mult", StatModifierEffect.Op.MULT, 0.94), _placed(&"flagellum"), 80], 
		[&"frenzy_glands", "Frenzy Glands", "Your Frenzy combo lasts longer between bites.", 5000.0, 1.2, 5, 
			_mod(&"frenzy_window", StatModifierEffect.Op.FLAT, 0.25), _lifetime(&"best_frenzy", 2.0), 90], 
		[&"photosynthetic_eff", "Photosynthetic Efficiency", "Chloroplasts make more Biomass.", 20000.0, 1.17, -1, 
			_mod(&"chloroplast_mult", StatModifierEffect.Op.ADD_PCT, 0.5), _placed(&"chloroplast"), 100], 
		[&"gene_expression", "Gene Expression", "The Nucleus makes more DNA.", 40000.0, 1.18, -1, 
			_mod(&"nucleus_mult", StatModifierEffect.Op.ADD_PCT, 0.2), _placed(&"nucleus"), 110], 
		[&"vacuole_capacity", "Vacuole Capacity", "Keep earning for an extra hour while away.", 50000.0, 1.3, 12, 
			_mod(&"offline_cap_hours", StatModifierEffect.Op.FLAT, 1.0), _placed(&"vacuole"), 120], 
		[&"dormancy", "Dormancy", "Instinct keeps more of its earnings while you're away (+5% offline efficiency).", 25000.0, 1.25, 10, 
			_mod(&"auto_offline_eff", StatModifierEffect.Op.FLAT, 0.05), _upgrade_level(&"instinct_core", 1), 130], 
		[&"budding", "Budding", "Room for one more daughter cell in your colony.", 500000.0, 1.35, 10, 
			_mod(&"helper_cap", StatModifierEffect.Op.FLAT, 1.0), _phase(&"tier", 4.0), 140], 
		[&"coordination", "Coordination", "Daughter cells forage as one: more colony income.", 300000.0, 1.17, -1, 
			_mod(&"helper_rate_mult", StatModifierEffect.Op.ADD_PCT, 0.2), _lifetime(&"daughters_budded", 1.0), 150], 
		[&"symbiosis", "Symbiosis", "Daughter cells share more of your Biomass bonuses.", 2000000.0, 1.3, 5, 
			_mod(&"symbiosis_share", StatModifierEffect.Op.FLAT, 0.1), _phase(&"colony_size", 4.0), 160], 

		[&"membrane_repair", "Membrane Repair", "Your membrane mends faster: +0.5% of max HP per second.", 400.0, 1.2, 10, 
			_mod(&"hp_regen_pct", StatModifierEffect.Op.FLAT, 0.005), _phase(&"tier", 2.0), 65], 
		[&"cell_wall", "Cell Wall", "A rigid outer wall: take 3% less damage per level.", 15000.0, 1.2, 15, 
			_mod(&"damage_taken_mult", StatModifierEffect.Op.MULT, 0.97), _phase(&"tier", 3.0), 67], 
		[&"hardened_edges", "Hardened Edges", "Your weapons hit 5% harder per level.", 20000.0, 1.17, 20, 
			_mod(&"weapon_damage_mult", StatModifierEffect.Op.ADD_PCT, 0.05), 
			_all_of([_phase(&"tier", 3.0), _placed(&"", [&"jaw", &"spike", &"proboscis", &"electric_organ"])]), 75], 
		[&"chemoreception", "Chemoreception", "You sense opportunity sooner: Blooms, Mutagens, Mutants, Carcass Falls and Sunbeams come 5% more often per level.", 40000.0, 1.25, 10, 
			_mod(&"event_rate_mult", StatModifierEffect.Op.ADD_PCT, 0.05), _phase(&"tier", 3.0), 95], 
		[&"spindle_fibers", "Spindle Fibers", "Budding a daughter cell costs 4% less per level.", 2000000.0, 1.3, 10, 
			_mod(&"bud_cost_mult", StatModifierEffect.Op.MULT, 0.96), _lifetime(&"daughters_budded", 1.0), 155], 
	]
	for row: Array in rows:
		var def: = UpgradeDef.new()
		_base(def, row[0], row[1], row[2], row[8])
		def.category = &"adaptation"
		def.cost_resource = &"biomass"
		def.base_cost = row[3]
		def.cost_growth = row[4]
		def.max_level = row[5]
		def.effects = [row[6]]
		def.reveal_when = row[7]
		_save(def, MICRO + "upgrades/%s.tres" % row[0])


func _gen_parts() -> void :
	const ADD: = StatModifierEffect.Op.ADD_PCT
	const FLAT: = StatModifierEffect.Op.FLAT
	const MULT: = StatModifierEffect.Op.MULT
	var t2: = _phase(&"tier", 2.0)
	var t3: = _phase(&"tier", 3.0)
	var size50: = _phase(&"size", 50.0)
	var rows: = [

		[&"flagellum", "Flagellum", "A whip-like tail that drives you forward. Unlocks Dash.", [&"rear", &"side"], 
			_phase(&"size", 3.0), 0.0, 
			[_mod(&"thrust", ADD, 0.3), _mod(&"move_speed", ADD, 0.15)], [_mod(&"move_speed", ADD, 0.08)], 
			&"dash", PartDef.Visual.FLAGELLUM, Color(0.55, 1.0, 0.85)], 
		[&"cilia", "Cilia", "A fringe of beating hairs: nimbler turns and a wider reach for food.", [&"side"], 
			t2, 15.0, 
			[_mod(&"turn_rate", ADD, 0.25), _mod(&"pickup_radius", ADD, 0.15)], [_mod(&"pickup_radius", ADD, 0.05)], 
			&"", PartDef.Visual.CILIA, Color(0.7, 1.0, 0.95)], 
		[&"filter_mouth", "Filter Mouth", "Sieves plants from the water. You become a herbivore: plants are worth more, but you can't digest meat or swallow other cells.", [&"front"], 
			t2, 20.0, 
			[_mod(&"plant_mult", ADD, 0.6)], [_mod(&"plant_mult", ADD, 0.15)], 
			&"", PartDef.Visual.FILTER, Color(0.75, 1.0, 0.5)], 
		[&"jaw", "Jaw", "Crushing mandibles. You become a carnivore: you digest meat and swallow cells, but not plants. Bites whatever your mouth touches.", [&"front"], 
			t2, 20.0, 
			[_mod(&"meat_mult", ADD, 0.6), _mod(&"bite_damage", FLAT, 2.0)], 
			[_mod(&"meat_mult", ADD, 0.15), _mod(&"bite_damage", FLAT, 0.4)], 
			&"", PartDef.Visual.JAW, Color(1.0, 0.6, 0.5)], 
		[&"spike", "Spike", "Rams whatever its tip hits, harder the faster you're moving (Dash into them).", [&"front", &"side", &"rear"], 
			t2, 25.0, 
			[_mod(&"contact_damage", FLAT, 1.5)], [_mod(&"contact_damage", FLAT, 0.375)], 
			&"", PartDef.Visual.SPIKE, Color(0.95, 0.95, 0.8)], 
		[&"eyespot", "Eyespot", "A light-sensitive spot. You sense food and danger from farther away.", [&"front", &"side"], 
			t2, 15.0, 
			[_mod(&"sense_radius", ADD, 0.35)], [_mod(&"sense_radius", ADD, 0.1)], 
			&"", PartDef.Visual.EYESPOT, Color(1.0, 0.3, 0.3)], 
		[&"armor_plate", "Armor Plate", "A rigid plate: much more health, slightly slower.", [&"side", &"rear"], 
			t3, 50.0, 
			[_mod(&"max_hp_mult", ADD, 0.5), _mod(&"move_speed", ADD, -0.08)], [_mod(&"max_hp_mult", ADD, 0.15)], 
			&"", PartDef.Visual.ARMOR, Color(0.6, 0.75, 0.8)], 
		[&"mitochondria", "Mitochondria", "Powerhouse organelle: more Biomass from everything you eat.", [&"internal"], 
			t3, 60.0, 
			[_mod(&"biomass_gain_mult", MULT, 1.25), _mod(&"move_speed", ADD, 0.05)], [_mod(&"biomass_gain_mult", MULT, 1.06)], 
			&"", PartDef.Visual.MITOCHONDRIA, Color(1.0, 0.6, 0.3)], 
		[&"chloroplast", "Chloroplast", "Photosynthesis: makes Biomass on its own, even while you're away.", [&"internal"], 
			t3, 50.0, 
			[_generator(&"biomass", 0.5, 1.5, &"chloroplast_mult", 0.25)], [], 
			&"", PartDef.Visual.CHLOROPLAST, Color(0.45, 1.0, 0.35)], 
		[&"nucleus", "Nucleus", "A second genome: slowly produces DNA, even while you're away.", [&"internal"], 
			t3, 80.0, 
			[_generator(&"dna", 0.01, 0.0, &"nucleus_mult", 0.2)], [], 
			&"", PartDef.Visual.NUCLEUS, Color(0.8, 0.55, 1.0)], 
		[&"vacuole", "Vacuole", "Storage bubble: you keep earning longer while away, and Instinct earns more offline.", [&"internal"], 
			t3, 40.0, 
			[_mod(&"offline_cap_hours", FLAT, 4.0), _mod(&"auto_offline_eff", FLAT, 0.05)], [_mod(&"offline_cap_hours", FLAT, 1.0)], 
			&"", PartDef.Visual.VACUOLE, Color(0.6, 0.85, 1.0)], 
		[&"toxin_gland", "Toxin Gland", "Brews poison you can release as a cloud behind you. Unlocks Toxin Cloud (Q).", [&"rear"], 
			_phase(&"tier", 4.0), 150.0, 
			[_mod(&"toxin_damage", FLAT, 3.0)], [_mod(&"toxin_damage", FLAT, 0.6), _mod(&"toxin_cooldown_mult", MULT, 0.92)], 
			&"toxin_cloud", PartDef.Visual.TOXIN_GLAND, Color(0.65, 1.0, 0.35)], 

		[&"proboscis", "Proboscis", "A long, piercing feeding tube that takes everything in: an omnivore at full value (a Jaw and a Filter Mouth together get 75%). It stabs from farther than any jaw and drains what it stabs, healing you.", [&"front"], 
			t3, 60.0, 
			[_mod(&"pierce_damage", FLAT, 1.2), _mod(&"pierce_drain", FLAT, 0.3)], 
			[_mod(&"pierce_damage", FLAT, 0.25), _mod(&"pierce_drain", FLAT, 0.04)], 
			&"", PartDef.Visual.PROBOSCIS, Color(0.95, 0.55, 0.75)], 
		[&"jet", "Jet", "A contractile nozzle. Unlocks Jet (E): a long burst of thrust you can steer, whose wash shoves creatures behind you.", [&"rear"], 
			size50, 45.0, 
			[_mod(&"thrust", ADD, 0.15)], [_mod(&"jet_cooldown_mult", MULT, 0.92)], 
			&"jet", PartDef.Visual.JET, Color(0.55, 0.85, 1.0)], 
		[&"electric_organ", "Electric Organ", "Stacked charge cells. Anything that touches it is zapped and stunned for a moment: it can't bite, steer or turn.", [&"front", &"side", &"rear"], 
			_phase(&"tier", 4.0), 120.0, 
			[_mod(&"shock_damage", FLAT, 1.0)], [_mod(&"shock_damage", FLAT, 0.25)], 
			&"", PartDef.Visual.ELECTRIC, Color(0.5, 0.9, 1.0)], 
		[&"photophore", "Photophore", "A glowing lure. Loose food drifts toward you, and small prey nearby swim to the light instead of fleeing.", [&"front", &"side", &"rear"], 
			size50, 40.0, 
			[_mod(&"lure_radius", FLAT, 4.0)], [_mod(&"lure_radius", FLAT, 0.75)], 
			&"", PartDef.Visual.PHOTOPHORE, Color(0.6, 1.0, 0.95)], 
		[&"lysosome", "Lysosome", "A sac of digestive enzymes: more Biomass from cells and carrion, and every cell you swallow or kill heals you a little.", [&"internal"], 
			t3, 50.0, 
			[_mod(&"prey_biomass_mult", ADD, 0.3), _mod(&"kill_heal", FLAT, 0.04)], [_mod(&"prey_biomass_mult", ADD, 0.06)], 
			&"", PartDef.Visual.LYSOSOME, Color(1.0, 0.45, 0.55)], 
		[&"ribosome", "Ribosomes", "Protein factories: growing costs less Biomass.", [&"internal"], 
			size50, 70.0, 
			[_mod(&"grow_cost_mult", MULT, 0.96)], [_mod(&"grow_cost_mult", MULT, 0.99)], 
			&"", PartDef.Visual.RIBOSOME, Color(0.85, 0.75, 1.0)], 
		[&"golgi_body", "Golgi Body", "Packs and ships genetic material: more DNA from every source.", [&"internal"], 
			_phase(&"tier", 4.0), 120.0, 
			[_mod(&"dna_gain_mult", ADD, 0.25)], [_mod(&"dna_gain_mult", ADD, 0.05)], 
			&"", PartDef.Visual.GOLGI, Color(1.0, 0.8, 0.45)], 
		[&"centrosome", "Centrosome", "Organizes cell division: daughter cells earn more and budding costs less.", [&"internal"], 
			_phase(&"tier", 4.0), 150.0, 
			[_mod(&"helper_rate_mult", ADD, 0.4), _mod(&"bud_cost_mult", MULT, 0.8)], [_mod(&"helper_rate_mult", ADD, 0.1)], 
			&"", PartDef.Visual.CENTROSOME, Color(0.7, 1.0, 0.6)], 
	]
	for i in rows.size():
		var row: Array = rows[i]
		var p: = PartDef.new()
		_base(p, row[0], row[1], row[2], i)
		p.socket_tags.assign(row[3])
		p.reveal_when = row[4]
		p.unlock_cost = row[5]
		p.effects.assign(row[6])
		p.per_level_effects.assign(row[7])
		p.ability = row[8]
		p.visual = row[9]
		p.color = row[10]
		match row[0]:
			&"jaw":
				p.diet_tag = &"meat"
				p.weapon = PartDef.Weapon.BITE
				p.strike_cooldown = 0.9
				p.knockback = 5.0
			&"filter_mouth":
				p.diet_tag = &"plant"
			&"spike":
				p.weapon = PartDef.Weapon.RAM
				p.strike_cooldown = 0.7
				p.knockback = 8.0
			&"proboscis":
				p.diet_tag = &"any"
				p.weapon = PartDef.Weapon.PIERCE
				p.strike_cooldown = 0.6
				p.knockback = 2.0
			&"electric_organ":
				p.weapon = PartDef.Weapon.ZAP
				p.strike_cooldown = 1.5
				p.knockback = 3.0
		_save(p, MICRO + "parts/%s.tres" % row[0])


func _gen_abilities() -> void :
	var dash: = AbilityDef.new()
	_base(dash, &"dash", "Dash", "A burst of speed; bites can't land while it lasts.", 0)
	dash.input_action = &"ability_1"
	dash.key_hint = "Space"
	dash.cooldown = 4.0
	dash.cooldown_stats = [&"ability_cooldown_mult"]
	dash.behavior = load("res://phases/micro/abilities/dash_ability.gd")
	dash.color = Color(0.55, 1.0, 0.85)
	_save(dash, MICRO + "abilities/dash.tres")

	var toxin: = AbilityDef.new()
	_base(toxin, &"toxin_cloud", "Toxin Cloud", 
		"Leaves a poison cloud behind you for 4 s: creatures inside take damage and swim slower.", 1)
	toxin.input_action = &"ability_2"
	toxin.key_hint = "Q"
	toxin.cooldown = 12.0
	toxin.cooldown_stats = [&"ability_cooldown_mult", &"toxin_cooldown_mult"]
	toxin.behavior = load("res://phases/micro/abilities/toxin_cloud_ability.gd")
	toxin.color = Color(0.65, 1.0, 0.35)
	_save(toxin, MICRO + "abilities/toxin_cloud.tres")

	var jet: = AbilityDef.new()
	_base(jet, &"jet", "Jet", "A long burst of thrust you can steer; its wash shoves creatures behind you.", 2)
	jet.input_action = &"ability_3"
	jet.key_hint = "E"
	jet.cooldown = 9.0
	jet.cooldown_stats = [&"ability_cooldown_mult", &"jet_cooldown_mult"]
	jet.behavior = load("res://phases/micro/abilities/jet_ability.gd")
	jet.color = Color(0.55, 0.85, 1.0)
	_save(jet, MICRO + "abilities/jet.tres")


func _gen_instinct() -> void :
	const FLAT: = StatModifierEffect.Op.FLAT
	var owned: = _upgrade_level(&"instinct_core", 1)
	var rows: = [

		[&"instinct_core", "Instinct", "Your cell feeds itself while you're idle (after 5 s, or press T for Auto). It also learns how much it earns, and keeps earning some of that while you're away.", 
			30.0, 1.0, 1, null, _lifetime(&"dna_earned", 40.0), 0], 
		[&"instinct_sense", "Keen Sense", "Instinct notices food and danger from farther away.", 
			20.0, 1.5, 5, _mod(&"instinct_sense_mult", StatModifierEffect.Op.ADD_PCT, 0.2), owned, 10], 
		[&"instinct_priority", "Discernment", "Instinct values richer food over nearer food.", 
			40.0, 1.6, 3, _mod(&"instinct_priority", FLAT, 1.0), owned, 20], 
		[&"instinct_fear", "Caution", "Instinct flees predators from farther away.", 
			30.0, 1.6, 3, _mod(&"instinct_fear", FLAT, 1.0), owned, 30], 
		[&"instinct_hunger", "Predatory Drive", "Instinct hunts cells small enough to engulf, and chases longer.", 
			60.0, 1.6, 3, _mod(&"instinct_hunger", FLAT, 1.0), owned, 40], 
		[&"instinct_scavenger", "Scavenger", "Instinct chases Mutagens and collects Rupture orbs.", 
			120.0, 1.0, 1, _mod(&"instinct_scavenger", FLAT, 1.0), owned, 50], 
		[&"instinct_reflex", "Reflex", "Instinct uses Dash to escape danger and to catch Mutagens.", 
			100.0, 2.0, 2, _mod(&"instinct_reflex", FLAT, 1.0), owned, 60], 
		[&"instinct_rhythm", "Feeding Rhythm", "Instinct can build a bigger Frenzy (+0.25 cap).", 
			50.0, 1.7, 2, _mod(&"frenzy_cap_auto", FLAT, 0.25), owned, 70], 
	]
	for row: Array in rows:
		var def: = UpgradeDef.new()
		_base(def, row[0], row[1], row[2], row[8])
		def.category = &"instinct"
		def.cost_resource = &"dna"
		def.base_cost = row[3]
		def.cost_growth = row[4]
		def.max_level = row[5]
		if row[6] != null:
			def.effects = [row[6]]
		def.reveal_when = row[7]
		_save(def, MICRO + "instinct/%s.tres" % row[0])


func _gen_events() -> void :
	var bloom: = EventDef.new()
	_base(bloom, &"nutrient_bloom", "Nutrient Bloom", "A patch of water suddenly thick with food.")
	bloom.min_tier = 1
	bloom.interval_min = 240.0
	bloom.interval_max = 420.0
	bloom.duration = 30.0
	bloom.radius_radii = 12.0
	bloom.count = 30
	bloom.treasure = load(MICRO + "foods/bloom_nectar.tres") as FoodDef
	bloom.treasure_count = 50
	bloom.toast = "A Nutrient Bloom has appeared nearby, full of glowing nectar! Follow the arrow."
	_save(bloom, MICRO + "events/nutrient_bloom.tres")

	var mutagen: = EventDef.new()
	_base(mutagen, &"mutagen", "Mutagen", "A shimmering orb of raw genetic material. It flees, so chase it down.")
	mutagen.min_tier = 3
	mutagen.interval_min = 60.0
	mutagen.interval_max = 120.0
	mutagen.duration = 40.0
	mutagen.count = 1
	mutagen.value = 5.0
	_save(mutagen, MICRO + "events/mutagen.tres")

	var heat: = EventDef.new()
	_base(heat, &"heat_burst", "Heat Burst", "Superheated water wells up from the vents. Get out of the ring!")
	heat.min_tier = 4
	heat.interval_min = 5.0
	heat.interval_max = 9.0
	heat.duration = 1.5
	heat.radius_radii = 3.2
	heat.count = 1
	heat.value = 0.0
	heat.damage_fraction = 0.18
	heat.zone = &"thermal_vents"
	_save(heat, MICRO + "events/heat_burst.tres")


	var mutant: = EventDef.new()
	_base(mutant, &"mutant", "Mutant", "A glowing, mutated predator about your size: tough, dangerous and full of DNA.")
	mutant.min_tier = 2
	mutant.interval_min = 200.0
	mutant.interval_max = 320.0
	mutant.duration = 120.0
	mutant.count = 1
	mutant.value = 6.0
	mutant.toast = "A mutant %s prowls nearby: glowing, tough and full of DNA. Follow the gold arrow!"
	_save(mutant, MICRO + "events/mutant.tres")

	var carcass: = EventDef.new()
	_base(carcass, &"carcass_fall", "Carcass Fall", "A dead giant sinks and breaks apart: a feast for scavengers, with loose genes inside.")
	carcass.min_tier = 3
	carcass.interval_min = 300.0
	carcass.interval_max = 480.0
	carcass.duration = 45.0
	carcass.radius_radii = 4.0
	carcass.count = 22
	carcass.value = 1.0
	carcass.toast = "A dead %s sinks nearby: a feast for scavengers (and you). Follow the red arrow."
	_save(carcass, MICRO + "events/carcass_fall.tres")

	var sunbeam: = EventDef.new()
	_base(sunbeam, &"sunbeam", "Sunbeam", "A shaft of light breaks through the water and drifts slowly.")
	sunbeam.min_tier = 3
	sunbeam.interval_min = 240.0
	sunbeam.interval_max = 420.0
	sunbeam.duration = 40.0
	sunbeam.radius_radii = 7.0
	sunbeam.count = 0
	sunbeam.value = 4.0
	sunbeam.treasure = load(MICRO + "foods/sun_algae.tres") as FoodDef
	sunbeam.treasure_count = 30
	sunbeam.toast = "A Sunbeam breaks through! Sunlit algae gather in it, everything you eat there is worth double, and Chloroplasts make ×4."
	_save(sunbeam, MICRO + "events/sunbeam.tres")


func _gen_features() -> void :
	var rows: = [

		[&"hud_biomass", "Biomass counter", _lifetime(&"biomass_earned", 1.0), ""], 
		[&"panel_adaptations", "Adaptations", _all_of([_lifetime(&"biomass_earned", 10.0), _upgrade_level(&"photoreceptors", 1)]), 
			"Adaptations unlocked! Spend Biomass to improve your cell."], 
		[&"grow", "Grow", _upgrade_level(&"photoreceptors", 1), 
			"You can Grow! A bigger cell reaches more food."], 
		[&"panel_milestones", "Milestones", _lifetime(&"grows", 1.0), 
			"Milestones unlocked: goals that pay out rewards."], 
		[&"hud_health", "Membrane health", _phase(&"tier", 2.0), 
			"Predators hunt here. If your membrane breaks, you'll drop some Biomass."], 
		[&"hud_dna", "DNA counter", _lifetime(&"dna_earned", 0.5), 
			"DNA discovered: the raw material of evolution. Keep collecting it."], 
		[&"evolution", "Evolution Editor", _phase(&"tier", 2.0), 
			"Evolution unlocked! Press V (or EVOLVE) to spend DNA on new body parts."], 
		[&"hud_frenzy", "Frenzy", _phase(&"tier", 2.0), 
			"Frenzy: eat in quick succession to multiply the Biomass you get."], 
		[&"layouts", "Layouts", _phase(&"tier", 3.0), 
			"Layouts unlocked: keep an Active and an Idle arrangement of parts and swap with K."], 
		[&"panel_instinct", "Instinct", _lifetime(&"dna_earned", 40.0), 
			"New: Instinct (Instinct tab, 30 DNA). Your cell feeds itself whenever you stop steering, and keeps earning while you're away."], 
		[&"panel_colony", "Colony", _phase(&"tier", 4.0), 
			"Colony unlocked! Bud daughter cells in the Colony tab: each earns Biomass every second, even while you're away."], 
		[&"emergence", "Emergence", _phase(&"tier", 5.0), 
			"The shore is near. Complete the Emergence checklist (bottom left) to crawl onto land."], 
		[&"panel_mutations", "Mutations", _lifetime(&"mutation_picks", 1.0), 
			"Mutation! Choose one of three traits to keep for the rest of this stage (press M, or the MUTATE button)."], 
	]
	for row: Array in rows:
		var def: = FeatureDef.new()
		_base(def, row[0], row[1])
		def.reveal_when = row[2]
		def.toast = row[3]
		_save(def, MICRO + "features/%s.tres" % row[0])


func _gen_milestones() -> void :
	var rows: = [

		[&"first_meal", "First Meal", "Eat something.", _lifetime(&"food_eaten", 1.0), [_grant(&"biomass", 5.0)]], 
		[&"first_growth", "Growing Up", "Grow once.", _lifetime(&"grows", 1.0), [_grant(&"biomass", 20.0)]], 
		[&"grazer_1", "Grazer", "Eat 100 pieces of food.", _lifetime(&"food_eaten", 100.0), [_grant(&"biomass", 50.0)]], 
		[&"size_5", "Prokaryote", "Reach Size 5.", _phase(&"size", 5.0), [_grant(&"dna", 10.0)]], 
		[&"first_hunt", "First Hunt", "Engulf a living cell.", _lifetime(&"prey_eaten", 1.0), [_grant(&"dna", 5.0)]], 
		[&"hunter", "Hunter", "Engulf 25 living cells.", _lifetime(&"prey_eaten", 25.0), [_grant(&"dna", 10.0)]], 
		[&"glutton", "Glutton", "Eat 1,000 pieces of food.", _lifetime(&"food_eaten", 1000.0), [_grant(&"dna", 5.0)]], 
		[&"size_25", "Eukaryote", "Reach Size 25.", _phase(&"size", 25.0), [_grant(&"dna", 25.0)]], 
	]
	for i in rows.size():
		var row: Array = rows[i]
		var m: = MilestoneDef.new()
		_base(m, row[0], row[1], row[2], i * 10)
		m.condition = row[3]
		m.rewards.assign(row[4])
		_save(m, MICRO + "milestones/%s.tres" % row[0])

	var later: = [

		[&"size_3", "First Flagellum", "Reach Size 3.", _phase(&"size", 3.0), [_grant_part(&"flagellum")], 25], 
		[&"frenzy_2", "Feeding Frenzy", "Reach a ×2 Frenzy.", _lifetime(&"best_frenzy", 2.0), [_grant(&"dna", 5.0)], 35], 
		[&"diet", "Pick a Diet", "Place a mouth part (Filter Mouth or Jaw).", _placed(&"", [&"filter_mouth", &"jaw"]), 
			[_grant(&"dna", 10.0)], 45], 
		[&"first_light", "First Light", "Place a Chloroplast.", _placed(&"chloroplast"), [_grant(&"dna", 10.0)], 75], 
		[&"bloom_feast", "Bloom Feast", "Eat 50 pieces of food during a single Nutrient Bloom.", _lifetime(&"bloom_best", 50.0), 
			[_grant(&"dna", 20.0)], 48], 
		[&"instinct_60", "On Instinct", "Let Instinct drive for 60 seconds.", _lifetime(&"instinct_seconds", 60.0), 
			[_grant(&"dna", 15.0)], 72], 
		[&"mutagen_5", "Mutagen Hunter", "Catch 5 Mutagens.", _lifetime(&"mutagens_caught", 5.0), [_grant(&"dna", 20.0)], 78], 

		[&"size_100", "Colonial", "Reach Size 100.", _phase(&"size", 100.0), [_grant(&"dna", 50.0)], 90], 
		[&"first_bud", "Budding Off", "Bud a daughter cell.", _lifetime(&"daughters_budded", 1.0), [_grant(&"dna", 25.0)], 92], 
		[&"colony_8", "A Colony", "Have 8 daughter cells.", _phase(&"colony_size", 8.0), [_grant(&"dna", 50.0)], 100], 
		[&"apex", "Apex", "Defeat a Vent Leviathan.", _lifetime(&"defeated_vent_leviathan", 1.0), [_grant(&"dna", 75.0)], 105], 
		[&"size_500", "The Shore Is Near", "Reach Size 500.", _phase(&"size", 500.0), [_grant(&"dna", 50.0)], 110], 
		[&"emergence", "Emergence", "Crawl out onto land.", _lifetime(&"emergences", 1.0), [], 120], 

		[&"first_mutation", "Mutated", "Choose a Mutation.", _lifetime(&"mutations_chosen", 1.0), [_grant(&"dna", 10.0)], 46], 
		[&"mutant_slayer", "Mutant Hunter", "Defeat a mutant.", _lifetime(&"mutants_defeated", 1.0), [_grant(&"dna", 20.0)], 80], 
		[&"sunbather", "Sunbather", "Spend 30 seconds in a Sunbeam.", _lifetime(&"sunbeam_seconds", 30.0), [_grant(&"dna", 15.0)], 82], 
		[&"naturalist", "Naturalist", "Catalogue 20 kinds of food and life.", _lifetime(&"discoveries", 20.0), [_grant(&"dna", 25.0)], 96], 
		[&"evolved", "Evolved", "Choose 5 Mutations.", _lifetime(&"mutations_chosen", 5.0), [_grant(&"dna", 40.0)], 108], 
	]
	for row: Array in later:
		var m: = MilestoneDef.new()
		_base(m, row[0], row[1], row[2], row[5])
		m.condition = row[3]
		m.rewards.assign(row[4])
		_save(m, MICRO + "milestones/%s.tres" % row[0])




func _mutation_gen(rate: float, exponent: float) -> GeneratorEffect:
	var g: = _generator(&"biomass", rate, exponent, &"chloroplast_mult", 0.0)
	g.needs_light = true
	return g


func _gen_mutations() -> void :
	const ADD: = StatModifierEffect.Op.ADD_PCT
	const FLAT: = StatModifierEffect.Op.FLAT
	const MULT: = StatModifierEffect.Op.MULT
	const OFFENSE: = MutationDef.Kind.OFFENSE
	const DEFENSE: = MutationDef.Kind.DEFENSE
	const ECONOMY: = MutationDef.Kind.ECONOMY
	const IDLE: = MutationDef.Kind.IDLE
	const COLONY: = MutationDef.Kind.COLONY
	const UTILITY: = MutationDef.Kind.UTILITY
	var red: = Color(1.0, 0.5, 0.45)
	var blue: = Color(0.5, 0.8, 1.0)
	var gold: = Color(1.0, 0.85, 0.4)
	var green: = Color(0.6, 1.0, 0.5)
	var violet: = Color(0.8, 0.6, 1.0)
	var teal: = Color(0.5, 1.0, 0.9)
	var rows: = [

		[&"serrated_edges", "Serrated Edges", "Your weapons are lined with tiny teeth: +30% weapon damage.", OFFENSE, 
			[_mod(&"weapon_damage_mult", ADD, 0.3)], null, [], red], 
		[&"venom", "Venom", "Every strike poisons: the target takes another 60% of the hit over 3 seconds.", OFFENSE, 
			[_mod(&"venom", FLAT, 0.6)], null, [], red], 
		[&"apex_maw", "Apex Maw", "Your membrane stretches around bigger meals: swallow cells up to 90% of your Size (not 80%).", OFFENSE, 
			[_mod(&"engulf_ratio", FLAT, 0.1)], null, [], red], 
		[&"adrenaline", "Adrenaline", "Getting hit sends you into a rush: +40% swim speed and weapon damage for 3 seconds.", OFFENSE, 
			[_mod(&"adrenaline", FLAT, 0.4)], null, [], red], 
		[&"siphon", "Siphon", "Your strikes drink: heal 20% of the damage your weapons deal.", OFFENSE, 
			[_mod(&"lifesteal", FLAT, 0.2)], null, [], red], 
		[&"thick_hide", "Thick Hide", "Take 25% less damage, but swim 8% slower.", DEFENSE, 
			[_mod(&"damage_taken_mult", MULT, 0.75), _mod(&"move_speed", ADD, -0.08)], null, [&"glass_membrane"], blue], 
		[&"glass_membrane", "Glass Membrane", "A thin, slick membrane: +30% swim speed and +25% turning, but take 20% more damage.", DEFENSE, 
			[_mod(&"move_speed", ADD, 0.3), _mod(&"turn_rate", ADD, 0.25), _mod(&"damage_taken_mult", MULT, 1.2)], null, [&"thick_hide"], blue], 
		[&"rapid_repair", "Rapid Repair", "Your membrane starts mending 1 second after a hit (not 3), twice as fast.", DEFENSE, 
			[_mod(&"regen_delay", FLAT, -2.0), _mod(&"hp_regen_pct", ADD, 1.0)], null, [], blue], 
		[&"spore_burst", "Spore Burst", "If you rupture, the burst blasts everything near you (20 × your Size damage) and you lose half as much Biomass.", DEFENSE, 
			[_mod(&"spore_burst", FLAT, 20.0), _mod(&"rupture_loss_mult", MULT, 0.5)], null, [], blue], 
		[&"camouflage", "Chemical Camouflage", "You smell like the water: creatures notice you from half as far, so predators find you late and prey flee late.", DEFENSE, 
			[_mod(&"predator_sense_mult", MULT, 0.5)], null, [], blue], 
		[&"gluttony", "Gluttony", "Your Frenzy builds higher (+1 to its cap) and lasts longer between bites (+0.5 s).", ECONOMY, 
			[_mod(&"frenzy_cap_player", FLAT, 1.0), _mod(&"frenzy_window", FLAT, 0.5)], null, [], gold], 
		[&"cellulose_gut", "Cellulose Gut", "You break down tough plant walls: plants are worth 40% more.", ECONOMY, 
			[_mod(&"plant_mult", ADD, 0.4)], null, [], gold], 
		[&"scavenger_gut", "Scavenger's Gut", "Carrion is worth twice as much.", ECONOMY, 
			[_mod(&"carrion_mult", MULT, 2.0)], null, [], gold], 
		[&"gigantism", "Gigantism", "Growing costs 12% less Biomass.", ECONOMY, 
			[_mod(&"grow_cost_mult", MULT, 0.88)], _phase(&"tier", 3.0), [], gold], 
		[&"unstable_genome", "Unstable Genome", "+25% DNA from every source, and events come 30% more often.", ECONOMY, 
			[_mod(&"dna_gain_mult", ADD, 0.25), _mod(&"event_rate_mult", ADD, 0.3)], null, [], gold], 
		[&"photosynthetic_skin", "Photosynthetic Skin", "Your whole membrane photosynthesizes: Biomass every second, even while you're away (boosted like Chloroplasts).", IDLE, 
			[_mutation_gen(0.25, 1.2)], _phase(&"tier", 3.0), [], green], 
		[&"deep_dormancy", "Deep Dormancy", "You keep earning 8 hours longer while away, and Instinct earns 5% more of its rate offline.", IDLE, 
			[_mod(&"offline_cap_hours", FLAT, 8.0), _mod(&"auto_offline_eff", FLAT, 0.05)], null, [], green], 
		[&"hunters_instinct", "Hunter's Instinct", "Instinct builds a bigger Frenzy (+0.5 to its cap) and senses 40% farther.", IDLE, 
			[_mod(&"frenzy_cap_auto", FLAT, 0.5), _mod(&"instinct_sense_mult", ADD, 0.4)], _upgrade_level(&"instinct_core", 1), [], green], 
		[&"rapid_division", "Rapid Division", "Budding costs 35% less, and there's room for one more daughter cell.", COLONY, 
			[_mod(&"bud_cost_mult", MULT, 0.65), _mod(&"helper_cap", FLAT, 1.0)], _phase(&"tier", 4.0), [], violet], 
		[&"hive_mind", "Hive Mind", "Daughter cells earn 50% more.", COLONY, 
			[_mod(&"helper_rate_mult", ADD, 0.5)], _phase(&"tier", 4.0), [], violet], 
		[&"overgrowth", "Overgrowth", "Plants regrow three times as fast.", UTILITY, 
			[_mod(&"plant_regrow_mult", MULT, 3.0)], null, [], teal], 
		[&"keen_senses", "Keen Senses", "+50% sense range and +15% pickup reach.", UTILITY, 
			[_mod(&"sense_radius", ADD, 0.5), _mod(&"pickup_radius", ADD, 0.15)], null, [], teal], 
	]
	for i in rows.size():
		var row: Array = rows[i]
		var m: = MutationDef.new()
		_base(m, row[0], row[1], row[2], i)
		m.kind = row[3]
		m.effects.assign(row[4])
		m.offer_when = row[5]
		m.excludes.assign(row[6])
		m.color = row[7]
		_save(m, MICRO + "mutations/%s.tres" % row[0])



func _gen_phase_mutations() -> void :
	var path: = GLOBAL + "phases/micro.tres"
	var micro: = load(path) as MicroPhaseDef
	if micro == null or ( not micro.mutation_picks.is_empty() and not force):
		return
	var picks: Array[ConditionDef] = []
	for size: float in [9.0, 25.0, 50.0, 100.0, 200.0, 350.0, 500.0]:
		picks.append(_phase(&"size", size))
	micro.mutation_picks = picks
	var err: = ResourceSaver.save(micro, path)
	if err != OK:
		push_error("gen_content: failed to save %s (%s)" % [path, error_string(err)])
	else:
		created += 1



func _all_processes(op: StatModifierEffect.Op, value: float) -> Array:
	var out: Array = []
	for stat: StringName in [&"diffusion_mult", &"ion_pump_mult", &"pinocytosis_mult", &"fermentation_mult", 
			&"respiration_mult", &"krebs_mult", &"beta_mult"]:
		out.append(_mod(stat, op, value))
	return out








func _gen_proto() -> void :
	const ADD: = StatModifierEffect.Op.ADD_PCT
	const FLAT: = StatModifierEffect.Op.FLAT
	const MULT: = StatModifierEffect.Op.MULT
	var processes: = [

		[&"diffusion", "Diffusion", "Nutrients seep in through your membrane on their own.", 10.0, 0.1, 
			&"diffusion_mult", _lifetime(&"biomass_earned", 8.0), 0], 
		[&"ion_pump", "Ion Pumps", "Proteins that pull nutrients in against the current.", 80.0, 0.6, 
			&"ion_pump_mult", _lifetime(&"biomass_earned", 60.0), 1], 
		[&"pinocytosis", "Pinocytosis", "Your membrane folds inward and drinks the water around you.", 700.0, 4.0, 
			&"pinocytosis_mult", _lifetime(&"biomass_earned", 500.0), 2], 
		[&"fermentation", "Fermentation", "Break sugars down without oxygen: slow, but it never stops.", 9000.0, 40.0, 
			&"fermentation_mult", _phase(&"tier", 2.0), 3], 
		[&"respiration", "Aerobic Respiration", "Burn food with oxygen: far more energy from every molecule.", 400000.0, 1500.0, 
			&"respiration_mult", _phase(&"tier", 3.0), 4], 

		[&"krebs_cycle", "Krebs Cycle", "A wheel of reactions that strips every last bit of energy from food.", 25000000.0, 10000.0, 
			&"krebs_mult", _phase(&"tier", 4.0), 5], 
		[&"beta_oxidation", "Beta Oxidation", "Burn stored fat, two carbons at a time.", 800000000.0, 150000.0, 
			&"beta_mult", _phase(&"size", 250.0), 6], 
	]
	for row: Array in processes:
		var def: = UpgradeDef.new()
		_base(def, row[0], row[1], row[2], row[7])
		def.category = &"process"
		def.cost_resource = &"biomass"
		def.base_cost = row[3]
		def.cost_growth = 1.15
		def.max_level = -1
		def.effects = [_generator(&"biomass", row[4], 0.0, row[5], 0.0)]
		def.reveal_when = row[6]
		def.offline_eff_stat = &"process_offline_eff"
		_save(def, MICRO + "upgrades/%s.tres" % row[0])

	var cell: = [

		[&"porous_membrane", "Porous Membrane", "Absorb draws in one more.", 30.0, 
			[_mod(&"click_power", FLAT, 1.0)], _lifetime(&"biomass_earned", 15.0), 10], 
		[&"leaky_channels", "Leaky Channels", "Diffusion works twice as well.", 200.0, 
			[_mod(&"diffusion_mult", MULT, 2.0)], _upgrade_level(&"diffusion", 5), 11], 
		[&"membrane_folds", "Membrane Folds", "A wrinkled membrane: Absorb draws in twice as much.", 500.0, 
			[_mod(&"click_power", MULT, 2.0)], _lifetime(&"biomass_earned", 300.0), 12], 
		[&"atp_synthase", "ATP Synthase", "Ion Pumps work twice as well.", 1200.0, 
			[_mod(&"ion_pump_mult", MULT, 2.0)], _upgrade_level(&"ion_pump", 5), 13], 
		[&"rhythmic_pulse", "Rhythmic Pulse", "Each Absorb also draws in 8% of what you earn per second.", 2000.0, 
			[_mod(&"click_share", FLAT, 0.08)], _lifetime(&"biomass_earned", 1000.0), 14], 
		[&"vesicle_trafficking", "Vesicle Trafficking", "Pinocytosis works twice as well.", 6000.0, 
			[_mod(&"pinocytosis_mult", MULT, 2.0)], _upgrade_level(&"pinocytosis", 5), 15], 
		[&"microvilli", "Microvilli", "A brush of tiny folds: Absorb draws in three times as much, and another 4% of what you earn per second.", 15000.0, 
			[_mod(&"click_power", MULT, 3.0), _mod(&"click_share", FLAT, 0.04)], _phase(&"tier", 2.0), 16], 
		[&"glycogen_stores", "Glycogen Stores", "Your processes keep 40% of their pace while you're away (not 20%).", 20000.0, 
			[_mod(&"process_offline_eff", FLAT, 0.2)], _phase(&"tier", 2.0), 17], 
		[&"lactate_shuttle", "Lactate Shuttle", "Fermentation works twice as well.", 90000.0, 
			[_mod(&"fermentation_mult", MULT, 2.0)], _upgrade_level(&"fermentation", 5), 18], 
		[&"cristae", "Folded Cristae", "Aerobic Respiration works twice as well.", 4000000.0, 
			[_mod(&"respiration_mult", MULT, 2.0)], _upgrade_level(&"respiration", 5), 19], 

		[&"pulse_synchrony", "Pulse Synchrony", "Each Absorb also draws in another 4% of what you earn per second.", 1500000.0, 
			[_mod(&"click_share", FLAT, 0.04)], _phase(&"tier", 3.0), 20], 
		[&"contractile_pulse", "Contractile Pulse", "Each Absorb also draws in another 4% of what you earn per second.", 200000000.0, 
			[_mod(&"click_share", FLAT, 0.04)], _phase(&"tier", 4.0), 21], 
		[&"citrate_shuttle", "Citrate Shuttle", "The Krebs Cycle works twice as well.", 250000000.0, 
			[_mod(&"krebs_mult", MULT, 2.0)], _upgrade_level(&"krebs_cycle", 5), 22], 
		[&"carnitine_shuttle", "Carnitine Shuttle", "Beta Oxidation works twice as well.", 8000000000.0, 
			[_mod(&"beta_mult", MULT, 2.0)], _upgrade_level(&"beta_oxidation", 5), 23], 
		[&"metabolic_network", "Metabolic Network", "Every process works twice as well.", 100000000.0, 
			_all_processes(MULT, 2.0), _phase(&"tier", 4.0), 24], 
		[&"mitochondrial_fusion", "Mitochondrial Fusion", "Every process works 1.5x as well again.", 3000000000.0, 
			_all_processes(MULT, 1.5), _phase(&"size", 250.0), 25], 
	]
	for row: Array in cell:
		var def: = UpgradeDef.new()
		_base(def, row[0], row[1], row[2], row[6])
		def.category = &"cell"
		def.cost_resource = &"biomass"
		def.base_cost = row[3]
		def.cost_growth = 1.0
		def.max_level = 1
		def.effects.assign(row[4])
		def.reveal_when = row[5]
		_save(def, MICRO + "upgrades/%s.tres" % row[0])

	var senses: = [

		[&"photoreceptors", "Photoreceptor Proteins", "Proteins that change shape in light. You'll tell light from dark, and nothing more.", 2000.0, 
			_lifetime(&"biomass_earned", 1200.0), 20], 
		[&"light_spot", "Light Spot", "A patch of pigment that catches more light: rough shades of gray.", 500.0, 
			_all_of([_upgrade_level(&"photoreceptors", 1), _phase(&"size", 1.5)]), 21], 
		[&"pigment_cup", "Pigment Cup", "A cupped eyespot: shapes, and which way they lie.", 2000.0, 
			_all_of([_upgrade_level(&"light_spot", 1), _phase(&"size", 2.5)]), 22], 
		[&"color_opsins", "Color Opsins", "Three kinds of light-catching protein: the world gains color.", 20000.0, 
			_all_of([_upgrade_level(&"pigment_cup", 1), _phase(&"size", 5.0)]), 23], 
		[&"crystalline_lens", "Crystalline Lens", "A clear lens focuses the light. Everything comes into view.", 150000.0, 
			_all_of([_upgrade_level(&"color_opsins", 1), _phase(&"size", 12.0)]), 24], 
	]
	for row: Array in senses:
		var def: = UpgradeDef.new()
		_base(def, row[0], row[1], row[2], row[5])
		def.category = &"sense"
		def.cost_resource = &"biomass"
		def.base_cost = row[3]
		def.cost_growth = 1.0
		def.max_level = 1
		def.effects = [_mod(&"vision", FLAT, 1.0)]
		def.reveal_when = row[4]
		_save(def, MICRO + "upgrades/%s.tres" % row[0])


	var story: = [
		[&"story_pulse", _lifetime(&"absorbs", 10.0), "Each time, a little of the warm water comes in with it."], 
		[&"story_seep", _upgrade_level(&"diffusion", 1), "Now it seeps in even while you rest."], 
		[&"story_currents", _lifetime(&"biomass_earned", 150.0), "Currents. Things brush against you and drift away."], 
		[&"story_large", _lifetime(&"biomass_earned", 600.0), "Something large passes. The water shudders, then stills."], 
		[&"story_warmth", _lifetime(&"biomass_earned", 1200.0), "Warmth falls on one side of you more than the other. If only you could tell which."], 
	]
	for row: Array in story:
		var f: = FeatureDef.new()
		_base(f, row[0], "")
		f.reveal_when = row[1]
		f.toast = row[2]
		_save(f, MICRO + "features/%s.tres" % row[0])
	var tab: = FeatureDef.new()
	_base(tab, &"panel_metabolism", "Metabolism")
	tab.reveal_when = _upgrade_level(&"photoreceptors", 1)
	_save(tab, MICRO + "features/panel_metabolism.tres")

	var milestones: = [

		[&"first_pulses", "Absorb", "Absorb 50 times.", _lifetime(&"absorbs", 50.0), [_grant(&"biomass", 25.0)], -20], 
		[&"self_sustaining", "Self-Sustaining", "Own 10 Diffusion.", _upgrade_level(&"diffusion", 10), [_grant(&"biomass", 100.0)], -10], 
		[&"opened_eyes", "Light and Dark", "Grow Photoreceptor Proteins.", _upgrade_level(&"photoreceptors", 1), [_grant(&"biomass", 50.0)], -5], 

		[&"absorb_1000", "Rhythm", "Absorb 1,000 times.", _lifetime(&"absorbs", 1000.0), [_grant(&"dna", 25.0)], 98], 
		[&"mutant_hunter_5", "Mutant Bane", "Defeat 5 mutants.", _lifetime(&"mutants_defeated", 5.0), [_grant(&"dna", 40.0)], 102], 
		[&"krebs_10", "Metabolic Engine", "Own 10 Krebs Cycles.", _upgrade_level(&"krebs_cycle", 10), [_grant(&"dna", 40.0)], 103], 
		[&"apex_3", "Vent Tyrant", "Defeat 3 Vent Leviathans.", _lifetime(&"defeated_vent_leviathan", 3.0), [_grant(&"dna", 75.0)], 106], 
	]
	for row: Array in milestones:
		var m: = MilestoneDef.new()
		_base(m, row[0], row[1], row[2], row[5])
		m.condition = row[3]
		m.rewards.assign(row[4])
		_save(m, MICRO + "milestones/%s.tres" % row[0])




func _gen_creature() -> void :
	var cell_metabolism: = StatDef.new()
	_base(cell_metabolism, &"cell_metabolism_mult", "Cellular Metabolism", "", 0)
	cell_metabolism.base_value = 1.0
	cell_metabolism.display = StatDef.Display.MULTIPLIER
	_save(cell_metabolism, CREATURE + "stats/cell_metabolism_mult.tres")



	var wrack: = FoodDef.new()
	_base(wrack, &"beach_wrack", "Beach Wrack", "Kelp the tide left on the sand: the shore's grazing.", 0)
	wrack.value = 3200.0
	wrack.tags = [&"plant"]
	wrack.color = Color(0.45, 0.62, 0.22)
	wrack.shape = FoodDef.Shape.LEAF
	wrack.radius = 0.5
	wrack.scales_with_player = true
	wrack.size_ratio = 0.38
	wrack.value_exponent = 1.0
	wrack.still = true
	wrack.glow = 0.15
	var wrack_def: = _save(wrack, CREATURE + "foods/beach_wrack.tres") as FoodDef
	var mushroom: = FoodDef.new()
	_base(mushroom, &"mushroom", "Mushroom", "Fungi grow everywhere on land, and every diet can eat them: the land's plankton.", 1)
	mushroom.value = 4000.0
	mushroom.tags = [&"plankton"]
	mushroom.color = Color(0.92, 0.82, 0.66)
	mushroom.shape = FoodDef.Shape.MUSHROOM
	mushroom.scales_with_player = true
	mushroom.size_ratio = 0.22
	mushroom.value_exponent = 1.0
	mushroom.still = true
	mushroom.glow = 0.12
	mushroom.night_glow = 1.6
	var mushroom_def: = _save(mushroom, CREATURE + "foods/mushroom.tres") as FoodDef
	var carrion: = FoodDef.new()
	_base(carrion, &"shore_carrion", "Stranded Carrion", "Something the sea gave up. Meat, for those who eat it.", 2)
	carrion.value = 3000.0
	carrion.tags = [&"meat"]
	carrion.color = Color(0.85, 0.42, 0.38)
	carrion.shape = FoodDef.Shape.CHUNK
	carrion.radius = 0.45
	carrion.scales_with_player = true
	carrion.size_ratio = 0.32
	carrion.value_exponent = 1.0
	carrion.glow = 0.2
	var carrion_def: = _save(carrion, CREATURE + "foods/shore_carrion.tres") as FoodDef

	var creature: = CreaturePhaseDef.new()
	_base(creature, &"creature", "Creature Stage", "From the shore to a mind that knows itself.")
	creature.scene_path = "res://phases/creature/creature_phase.tscn"
	creature.content_dir = CREATURE
	creature.hud_script = load("res://ui/creature_hud.gd")
	creature.next_phase = &"tribe"

	creature.arrival_notice_title = "The Creature stage is an early alpha"
	creature.arrival_notice = "It's still in heavy development, so you'll likely run into bugs, and it isn't well balanced for real play yet: some things will be too slow, too fast, too easy or too hard.\n\nIf something breaks the game or just isn't fun, please say so in the comments on the itch.io page. Every report is a big help.\n\nYour save is backed up before you begin."
	creature.heritage_strength = 0.5
	creature.click_sound = "heartbeat"
	creature.exit_title = "Awakening"
	creature.exit_action = "AWAKEN"
	creature.leave_note = "The shore stays behind. Everything you built comes with you."
	creature.camera_pitch_min = 10.0
	creature.spawns = [
		_spawn_def(wrack_def, 0.96, 160), 
		_spawn_def(mushroom_def, 0.56, 104), 
	]
	_save(creature, GLOBAL + "phases/creature.tres")
	_gen_creature_body()
	_gen_skin_materials()
	_gen_land_parts()
	_gen_land_world(wrack_def, mushroom_def, carrion_def)
	_gen_land_life()
	_gen_land_kin()
	_gen_land_highlands()
	_gen_land_social()
	_gen_land_awakening()




func _gen_land_world(wrack: FoodDef, mushroom: FoodDef, carrion: FoodDef) -> void :
	const ADD: = StatModifierEffect.Op.ADD_PCT
	const FLAT: = StatModifierEffect.Op.FLAT
	const MULT: = StatModifierEffect.Op.MULT
	var night_sight: = StatDef.new()
	_base(night_sight, &"night_sight", "Night sight", "Sight levels kept in the dark.", 0)
	night_sight.base_value = 0.0
	_save(night_sight, CREATURE + "stats/night_sight.tres")
	var slowdown: = StatDef.new()
	_base(slowdown, &"night_slowdown", "Cold blood", "How much slower you are in the dark, until warm blood.", 0)
	slowdown.base_value = 0.15
	_save(slowdown, CREATURE + "stats/night_slowdown.tres")



	var zone_rows: = [
		[&"shoreline", "Shoreline", "Wet sand, tide pools and wrack.", 0.0, 0.35, 1, 1.0, 1.0, Color(0.86, 0.77, 0.58)], 
		[&"fern_thicket", "Fern Thicket", "Ferns and horsetails: plant-rich, and full of hiding places.", 0.35, 0.7, 1, 1.6, 0.8, Color(0.36, 0.42, 0.24)], 
		[&"highland_scrub", "Highland Scrub", "Open ground, warm rocks and herds.", 0.7, 0.93, 3, 0.7, 1.2, Color(0.7, 0.58, 0.4)], 
		[&"tar_pits", "Tar Pits", "Black pools that trap the careless.", 0.93, 1.0, 4, 0.4, 2.0, Color(0.22, 0.2, 0.18)], 
	]
	for i in zone_rows.size():
		var row: Array = zone_rows[i]
		var z: = ZoneDef.new()
		_base(z, row[0], row[1], row[2], i)
		z.range_min = row[3]
		z.range_max = row[4]
		z.min_tier = row[5]
		z.plant_mult = row[6]
		z.meat_mult = row[7]
		z.floor_tint = row[8]
		_save(z, CREATURE + "zones/%s.tres" % row[0])


	var foods: = {}
	var food_rows: = [

		[&"horsetail_shoot", "Horsetail Shoot", "A tender green shoot.", 1800.0, [&"plant"], Color(0.55, 0.75, 0.35), FoodDef.Shape.LEAF, 0.0], 
		[&"spore_cone", "Spore Cone", "A horsetail's cone, full of spores.", 400.0, [&"plant"], Color(0.7, 0.62, 0.35), FoodDef.Shape.CONE, 0.16], 
		[&"fern_frond", "Fern Frond", "A fallen frond, still green.", 2600.0, [&"plant"], Color(0.35, 0.62, 0.3), FoodDef.Shape.LEAF, 0.0], 
		[&"fern_spores", "Fern Spores", "A cluster of spore cases from under a frond.", 500.0, [&"plant"], Color(0.62, 0.45, 0.25), FoodDef.Shape.CLUSTER, 0.24], 
		[&"cycad_leaf", "Cycad Leaf", "A stiff, tough leaf.", 3500.0, [&"plant"], Color(0.4, 0.55, 0.28), FoodDef.Shape.LEAF, 0.0], 
		[&"cycad_cone", "Cycad Cone", "A heavy cone, rich in seeds.", 700.0, [&"plant"], Color(0.85, 0.6, 0.25), FoodDef.Shape.CONE, 0.4], 
	]
	for i in food_rows.size():
		var row: Array = food_rows[i]
		var f: = FoodDef.new()
		_base(f, row[0], row[1], row[2], 10 + i)
		f.value = row[3]
		f.tags.assign(row[4])
		f.color = row[5]
		f.shape = row[6]
		f.dna = row[7]
		f.still = true
		f.radius = 0.4
		f.value_exponent = 1.0
		f.glow = 0.15
		foods[row[0]] = _save(f, CREATURE + "foods/%s.tres" % row[0])

	var plant_rows: = [

		[&"horsetail", "Horsetail", "Jointed green stems. Its shoots grow back quickly.", PlantDef.Form.HORSETAIL, 
			&"horsetail_shoot", 6, &"spore_cone", 3.0, 25.0, Color(0.4, 0.6, 0.3)], 
		[&"tree_fern", "Tree Fern", "A fern grown into a tree. Its fallen fronds feed the Thicket.", PlantDef.Form.TREE_FERN, 
			&"fern_frond", 7, &"fern_spores", 7.0, 30.0, Color(0.3, 0.55, 0.28)], 
		[&"cycad", "Cycad", "A stout trunk under a crown of stiff leaves, with a cone in the middle.", PlantDef.Form.CYCAD, 
			&"cycad_leaf", 6, &"cycad_cone", 4.0, 35.0, Color(0.38, 0.52, 0.26)], 
	]
	var plants: = {}
	for i in plant_rows.size():
		var row: Array = plant_rows[i]
		var p: = PlantDef.new()
		_base(p, row[0], row[1], row[2], i)
		p.form = row[3]
		p.leaf = foods[row[4]]
		p.leaves = row[5]
		p.seed_pod = foods[row[6]]
		p.length_radii = row[7]
		p.regrow_seconds = row[8]
		p.seed_regrow_seconds = 150.0
		p.leaf_scale = 0.08
		p.stalk_color = row[9]
		plants[row[0]] = _save(p, CREATURE + "plants/%s.tres" % row[0])


	var t1: = CreatureTierDef.new()
	_base(t1, &"t1_tetrapod", "Tetrapod", "Four limbs on land: the beach, the first ferns, and your first nights.", 1)
	t1.index = 1
	t1.size_gate = 20.0
	t1.biome_scale = 1000.0
	t1.complexity = 20
	t1.organ_slots = 4
	t1.hill_height_radii = 1.0
	t1.hill_spacing_radii = 34.0
	t1.undergrowth = {&"shoreline": {"grass": 0.5}, &"fern_thicket": {"fern": 2.0, "grass": 1.0}}

	t1.food_spawns.assign([_spawn_def_in(wrack, 0.96, 160, &"shoreline"), _spawn_def(mushroom, 0.56, 104)])
	t1.plant_spawns.assign([_land_plant_spawn(plants[&"horsetail"], 10)])
	_save(t1, CREATURE + "tiers/t1_tetrapod.tres")
	var t2: = CreatureTierDef.new()
	_base(t2, &"t2_amphibian", "Amphibian", "Big enough to push into the Fern Thicket, where tree ferns tower over you.", 2)
	t2.index = 2
	t2.size_gate = 250.0
	t2.biome_scale = 2400.0
	t2.complexity = 26
	t2.organ_slots = 5
	t2.hill_height_radii = 1.3
	t2.hill_spacing_radii = 38.0
	t2.undergrowth = {&"shoreline": {"grass": 0.6}, &"fern_thicket": {"fern": 4.5, "grass": 1.0}}
	t2.food_spawns.assign([_spawn_def_in(wrack, 0.64, 120, &"shoreline"), _spawn_def(mushroom, 0.64, 120)])
	t2.plant_spawns.assign([_land_plant_spawn(plants[&"horsetail"], 8), _land_plant_spawn(plants[&"tree_fern"], 6, &"fern_thicket"), 
		_land_plant_spawn(plants[&"cycad"], 5)])
	_save(t2, CREATURE + "tiers/t2_amphibian.tres")



	var physiology: = [

		[&"gulping_air", "Gulping Air", "Gulp air at the surface, as lungfish do: your cells get more oxygen. Cellular Metabolism ×2.", 
			20000000.0, [_mod(&"cell_metabolism_mult", MULT, 2.0)], _phase(&"size", 26.0)], 
		[&"lungs", "Lungs", "A sac of air inside you, always full. Cellular Metabolism ×3.", 
			150000000.0, [_mod(&"cell_metabolism_mult", MULT, 3.0)], _all_of([_phase(&"size", 60.0), _upgrade_level(&"gulping_air", 1)])], 
		[&"three_chambered_heart", "Three-Chambered Heart", "A heart that keeps fresh and spent blood apart. Cellular Metabolism ×2, and each Heartbeat pays 4% more of your income.", 
			2000000000.0, [_mod(&"cell_metabolism_mult", MULT, 2.0), _mod(&"click_share", FLAT, 0.04)], _phase(&"tier", 2.0)], 
		[&"tapetum_lucidum", "Tapetum Lucidum", "A mirror behind the eye: you see a level better at night, and your eyes shine in the dark.", 
			3000000000.0, [_mod(&"night_sight", FLAT, 1.0)], _phase(&"tier", 2.0)], 
	]
	for i in physiology.size():
		var row: Array = physiology[i]
		var up: = UpgradeDef.new()
		_base(up, row[0], row[1], row[2], 100 + i)
		up.category = &"physiology"
		up.cost_resource = &"biomass"
		up.base_cost = row[3]
		up.cost_growth = 1.0
		up.max_level = 1
		up.effects.assign(row[4])
		up.reveal_when = row[5]
		_save(up, CREATURE + "physiology/%s.tres" % row[0])



	var adaptations: = [

		[&"gut_flora", "Gut Flora", "Microbes in your gut that break food down further: more Biomass from everything you eat.", 
			&"biomass_gain_mult", ADD, 0.08, 25, 3000000.0, 1.24, 21.0], 
		[&"long_stride", "Long Stride", "Longer, surer steps.", &"move_speed", ADD, 0.04, 15, 4000000.0, 1.27, 22.0], 
		[&"supple_neck", "Supple Neck", "Reach food further from your body.", &"pickup_radius", ADD, 0.05, 10, 6000000.0, 1.3, 24.0], 
		[&"foraging_memory", "Foraging Memory", "You remember where food turns up: more of it around you.", &"food_spawn_rate", ADD, 0.05, 10, 8000000.0, 1.32, 28.0], 
		[&"tough_hide", "Tough Hide", "Thicker skin: more health.", &"max_hp_mult", ADD, 0.1, 15, 3000000.0, 1.26, 30.0], 
		[&"dense_bones", "Dense Bones", "Stronger bones carry more weight: growing costs less.", &"grow_cost_mult", MULT, 0.97, 10, 15000000.0, 1.35, 35.0], 
		[&"quick_healing", "Quick Healing", "Wounds close faster.", &"hp_regen_pct", ADD, 0.1, 10, 5000000.0, 1.3, 45.0], 
		[&"strong_bite", "Strong Bite", "Heavier muscles behind every bite and charge: your parts hit harder.", &"weapon_damage_mult", ADD, 0.06, 15, 5000000.0, 1.28, 60.0], 
	]
	for i in adaptations.size():
		var row: Array = adaptations[i]
		var up: = UpgradeDef.new()
		_base(up, row[0], row[1], row[2], 10 + i)
		up.category = &"adaptation"
		up.cost_resource = &"biomass"
		up.effects.assign([_mod(row[3], row[4], row[5])])
		up.max_level = row[6]
		up.base_cost = row[7]
		up.cost_growth = row[8]
		up.reveal_when = _phase(&"size", row[9])
		_save(up, CREATURE + "adaptations/%s.tres" % row[0])


func _spawn_def_in(food: FoodDef, density: float, max_count: int, zone: StringName) -> SpawnEntry:
	var e: = _spawn_def(food, density, max_count)
	e.zone = zone
	return e


func _land_plant_spawn(plant: PlantDef, count: int, zone: StringName = &"") -> PlantSpawn:
	var s: = PlantSpawn.new()
	s.plant = plant
	s.count = count
	s.zone = zone
	return s


func _spawn_def(food: FoodDef, density: float, max_count: int) -> SpawnEntry:
	var e: = SpawnEntry.new()
	e.food = food
	e.density = density
	e.max_count = max_count
	return e



func _gen_creature_body() -> void :
	var fins: = LegPartDef.new()
	_base(fins, &"lobe_fins", "Lobe Fins", 
		"The stubby limbs you crawled ashore on. They paddle well in a tide pool; on sand you drag your belly along.", 0)
	fins.style = LegPartDef.Style.FIN
	fins.socket_tags = [&"side", &"bottom"]
	fins.unlock_cost = 0.0
	fins.leg_length = 0.55
	fins.thigh_share = 0.45
	fins.thickness = 0.12
	fins.sprawl = 0.75
	fins.stride = 0.5
	fins.land_speed = 0.85
	fins.land_turn = 0.8
	fins.color = Color(0.6, 0.85, 0.8)
	_save(fins, CREATURE + "parts/lobe_fins.tres")
	var legs: = LegPartDef.new()
	_base(legs, &"sprawling_legs", "Sprawling Legs", 
		"Jointed legs that hold the body off the ground, splayed out to the sides like a lizard's. Your first real steps.", 1)
	legs.style = LegPartDef.Style.LEG
	legs.socket_tags = [&"side", &"bottom"]
	legs.reveal_when = _phase(&"size", 40.0)
	legs.unlock_cost = 0.0
	legs.leg_length = 0.85
	legs.thigh_share = 0.48
	legs.thickness = 0.085
	legs.sprawl = 0.6
	legs.stride = 0.42
	legs.land_speed = 1.35
	legs.land_turn = 1.0
	legs.color = Color(0.7, 0.9, 0.8)
	_save(legs, CREATURE + "parts/sprawling_legs.tres")
	var stand: = MilestoneDef.new()
	_base(stand, &"stand_up", "Standing Up", "Reach 40 g: legs that hold you off the ground.", 10)
	stand.condition = _phase(&"size", 40.0)
	stand.rewards.assign([_grant_part(&"sprawling_legs")])
	_save(stand, CREATURE + "milestones/stand_up.tres")



func _gen_skin_materials() -> void :
	const P: = SkinMaterialDef.Pattern
	var rows: = [

		[&"skin", "Skin", "Smooth, soft skin, lightly mottled along the back.", P.SMOOTH, Color.WHITE, 5.0, 0.3, 0.62, 0.35, 0.0, Color(0.55, 0.7, 0.65)], 
		[&"scales", "Scales", "Small overlapping scales with a faint sheen.", P.SCALES, Color(0.95, 1.0, 0.95), 14.0, 0.85, 0.45, 0.5, 0.0, Color(0.4, 0.6, 0.45)], 
		[&"plates", "Plates", "Heavy armor plates with deep seams.", P.PLATES, Color(0.9, 0.85, 0.8), 3.5, 0.9, 0.8, 0.2, 0.0, Color(0.55, 0.5, 0.45)], 
		[&"fur", "Fur", "A soft, dense coat.", P.FUR, Color(1.05, 0.95, 0.85), 4.0, 0.8, 1.0, 0.05, 0.0, Color(0.6, 0.5, 0.4)], 
		[&"hide", "Hide", "Thick, wrinkled leather.", P.HIDE, Color(0.85, 0.8, 0.75), 4.0, 0.8, 0.85, 0.15, 0.0, Color(0.5, 0.42, 0.38)], 
		[&"shell", "Shell", "A hard, glossy shell in growth bands.", P.SHELL, Color(1.0, 0.95, 0.85), 3.0, 0.8, 0.22, 0.7, 0.0, Color(0.75, 0.65, 0.5)], 
		[&"spots", "Spots", "Bold spots, for warning or hiding.", P.SPOTS, Color.WHITE, 3.5, 0.9, 0.6, 0.35, 0.0, Color(0.7, 0.6, 0.35)], 
		[&"glow", "Glow", "Bioluminescent skin: the tide pool's light, kept.", P.GLOW, Color(0.9, 1.0, 1.0), 3.0, 0.8, 0.5, 0.4, 0.55, Color(0.4, 1.0, 0.9)], 
	]
	for i in rows.size():
		var row: Array = rows[i]
		var m: = SkinMaterialDef.new()
		_base(m, row[0], row[1], row[2], i)
		m.slot = i
		m.pattern = row[3]
		m.tint = row[4]
		m.pattern_scale = row[5]
		m.pattern_strength = row[6]
		m.roughness = row[7]
		m.specular = row[8]
		m.glow = row[9]
		m.swatch = row[10]
		_save(m, CREATURE + "materials/%s.tres" % row[0])





func _gen_land_parts() -> void :
	const V: = PartDef.Visual
	var all_sides: Array[StringName] = [&"front", &"side", &"rear", &"top", &"bottom"]
	var rows: = [

		[&"tail", "Tail", "The flagellum, grown: balance for quick turns and a longer stride.", &"flagellum", V.TAIL, [&"rear"], {&"sprint": 1}], 
		[&"whiskers", "Whiskers", "Fine hairs that feel the food around you.", &"cilia", V.CILIA, [&"front", &"side"], {&"smell": 1}], 
		[&"grinding_beak", "Grinding Beak", "A hard beak for leaves and cones. A herbivore's mouth: plants are worth more, but you can't digest meat.", &"filter_mouth", V.FILTER, [&"front"], {&"bite": 1}], 
		[&"fanged_jaw", "Fanged Jaw", "Long teeth in a strong jaw. A carnivore's mouth: meat is worth more, but you can't digest plants.", &"jaw", V.JAW, [&"front"], {&"bite": 3}], 
		[&"tusked_snout", "Tusked Snout", "A snout with tusks that roots up anything: an omnivore's mouth, everything at full value.", &"proboscis", V.PROBOSCIS, [&"front"], {&"bite": 2, &"smell": 1}], 
		[&"horns", "Horns", "Hard points for charging, and for showing off.", &"spike", V.SPIKE, all_sides.slice(0, 4), {&"charge": 2, &"pose": 1}], 
		[&"eyes", "Eyes", "Camera eyes, grown from the eyespot: you see further.", &"eyespot", V.EYESPOT, [&"front", &"side", &"top"], {&"sight": 2}], 
		[&"scutes", "Scutes", "Bony plates in the skin: more health, a little slower.", &"armor_plate", V.ARMOR, [&"side", &"rear", &"top"], {&"pose": 1}], 
		[&"musk_gland", "Musk Gland", "A gland of foul musk.", &"toxin_gland", V.TOXIN_GLAND, [&"rear"], {}], 
		[&"frill", "Frill", "A fan of skin that snaps open: it startles whatever bites near it.", &"electric_organ", V.FRILL, [&"front", &"side", &"top"], {&"pose": 2}], 
		[&"glow_patches", "Glow Patches", "Glowing skin: at night, small things come to the light.", &"photophore", V.PHOTOPHORE, all_sides, {&"charm": 1}], 
		[&"haunches", "Haunches", "Powerful muscle at the back for leaping.", &"jet", V.JET, [&"rear"], {&"jump": 2}], 
		[&"liver", "Liver", "Processes food: more Biomass from every meal.", &"mitochondria", V.MITOCHONDRIA, [&"internal"], {}], 
		[&"algae_skin", "Algae Skin", "Algae living in your skin, making food from sunlight.", &"chloroplast", V.CHLOROPLAST, [&"internal"], {}], 
		[&"germline", "Germline", "Germ cells: a slow, steady trickle of DNA.", &"nucleus", V.NUCLEUS, [&"internal"], {}], 
		[&"fat_body", "Fat Body", "Reserves for lean times: longer away, and more earned while you're gone.", &"vacuole", V.VACUOLE, [&"internal"], {}], 
		[&"acid_stomach", "Acid Stomach", "Strong acid: more from prey and carrion, and a little healing with each kill.", &"lysosome", V.LYSOSOME, [&"internal"], {}], 
		[&"growth_plates", "Growth Plates", "Growing costs less.", &"ribosome", V.RIBOSOME, [&"internal"], {}], 
		[&"endocrine_glands", "Endocrine Glands", "Hormones that make the most of every gene: more DNA from every source.", &"golgi_body", V.GOLGI, [&"internal"], {}], 
		[&"brood_pouch", "Brood Pouch", "Your young do better, and eggs cost less.", &"centrosome", V.CENTROSOME, [&"internal"], {}], 
	]
	for i in rows.size():
		var row: Array = rows[i]
		var ancestor: = load(MICRO + "parts/%s.tres" % row[3]) as PartDef
		var part: = PartDef.new()
		if row[0] == &"tail":

			var tail: = LegPartDef.new()
			tail.style = LegPartDef.Style.TAIL
			tail.leg_length = 1.3
			tail.thickness = 0.1
			part = tail
		_base(part, row[0], row[1], row[2], 10 + i)
		part.ancestor = row[3]
		part.visual = row[4]
		part.socket_tags.assign(row[5])
		part.skills = row[6]
		part.color = ancestor.color
		part.unlock_cost = maxf(ancestor.unlock_cost * 2.0, 20.0)
		part.level_cost_base = ancestor.level_cost_base
		part.level_cost_growth = ancestor.level_cost_growth
		part.max_level = ancestor.max_level
		part.diet_tag = ancestor.diet_tag
		part.weapon = ancestor.weapon
		part.strike_cooldown = ancestor.strike_cooldown
		part.knockback = ancestor.knockback
		for e in ancestor.effects:
			part.effects.append(_land_effect(e))
		for e in ancestor.per_level_effects:
			part.per_level_effects.append(_land_effect(e))
		_save(part, CREATURE + "parts/%s.tres" % row[0])

	const ADD: = StatModifierEffect.Op.ADD_PCT
	var found: = [

		[&"ears", "Ears", "Hear what you can't see: threats are noticed from further off.", V.EAR, [&"side", &"top"], 
			{&"hearing": 2}, [_mod(&"sense_radius", ADD, 0.15)], 25.0, 40.0, Color(0.85, 0.68, 0.6)], 
		[&"nose", "Nose", "Smell food from far away: more of it turns up around you.", V.NOSE, [&"front"], 
			{&"smell": 2}, [_mod(&"food_spawn_rate", ADD, 0.1)], 30.0, 40.0, Color(0.8, 0.55, 0.5)], 
		[&"vocal_sac", "Vocal Sac", "A throat that swells to sing: your first social display.", V.VOCAL_SAC, [&"front", &"bottom"], 
			{&"sing": 2}, [], 60.0, 60.0, Color(0.95, 0.75, 0.6)], 
		[&"crest", "Crest", "A bright fin along the back, to charm and to warn.", V.CREST, [&"top"], 
			{&"charm": 2}, [], 60.0, 60.0, Color(0.9, 0.45, 0.35)], 
	]
	for i in found.size():
		var row: Array = found[i]
		var part: = PartDef.new()
		_base(part, row[0], row[1], row[2], 40 + i)
		part.visual = row[3]
		part.socket_tags.assign(row[4])
		part.skills = row[5]
		part.effects.assign(row[6])
		part.find_when = _phase(&"size", row[7])
		var seen: = FlagSet.new()
		seen.flag = StringName("found:%s" % row[0])
		part.reveal_when = seen
		part.unlock_cost = row[8]
		part.color = row[9]
		_save(part, CREATURE + "parts/%s.tres" % row[0])

	var arms: = LegPartDef.new()
	_base(arms, &"arms", "Arms", "Arms that reach and grab. They don't walk: they hold the pose you give them and swing as you go.", 4)
	arms.style = LegPartDef.Style.ARM
	arms.socket_tags = [&"side", &"front"]
	arms.leg_length = 0.8
	arms.thickness = 0.07
	arms.skills = {&"strike": 1, &"dance": 1}
	arms.find_when = _phase(&"size", 45.0)
	var arms_seen: = FlagSet.new()
	arms_seen.flag = &"found:arms"
	arms.reveal_when = arms_seen
	arms.unlock_cost = 50.0
	arms.color = Color(0.7, 0.85, 0.8)
	_save(arms, CREATURE + "parts/arms.tres")
	var legs: = [

		[&"digging_claws", "Digging Claws", "Short, strong legs with claws: slow, but they dig and strike.", 0.6, 0.45, 0.1, 0.55, 0.4, 
			1.1, 1.05, {&"strike": 2, &"dance": 1}, 100.0, 80.0], 
		[&"upright_legs", "Upright Legs", "Long legs held under the body: fast, with wider turns.", 1.1, 0.5, 0.075, 0.2, 0.5, 
			1.8, 0.85, {&"sprint": 2, &"dance": 2}, 250.0, 120.0], 
	]
	for i in legs.size():
		var row: Array = legs[i]
		var leg: = LegPartDef.new()
		_base(leg, row[0], row[1], row[2], 2 + i)
		leg.style = LegPartDef.Style.LEG
		leg.socket_tags = [&"side", &"bottom"]
		leg.leg_length = row[3]
		leg.thigh_share = row[4]
		leg.thickness = row[5]
		leg.sprawl = row[6]
		leg.stride = row[7]
		leg.land_speed = row[8]
		leg.land_turn = row[9]
		leg.skills = row[10]
		leg.find_when = _phase(&"size", row[11])
		var seen: = FlagSet.new()
		seen.flag = StringName("found:%s" % row[0])
		leg.reveal_when = seen
		leg.unlock_cost = row[12]
		leg.color = Color(0.7, 0.85, 0.8)
		_save(leg, CREATURE + "parts/%s.tres" % row[0])




func _land_effect(e: EffectDef) -> EffectDef:
	var copy: = e.duplicate(true) as EffectDef
	if copy is GeneratorEffect:
		var g: = copy as GeneratorEffect
		if g.resource == &"biomass":
			g.base_rate *= 600.0
			g.needs_light = true
		elif g.resource == &"dna":
			g.base_rate *= 3.0
	return copy




func _gen_land_life() -> void :
	const K: = PrimBody.Kind
	var abilities: = [

		[&"land_dash", "Dash", "A burst of speed on your legs; bites can't land while it lasts.", 
			"res://phases/micro/abilities/dash_ability.gd", &"ability_1", "Space", 4.0, [&"ability_cooldown_mult"], 
			Color(0.55, 1.0, 0.85)], 
		[&"attack", "Attack", "Strike what's in front of you with the best you have: a weapon, else a mouth, else your hands, else a shove.", 
			"res://phases/creature/abilities/attack_ability.gd", &"attack", "F", 1.0, [&"ability_cooldown_mult"], 
			Color(1.0, 0.6, 0.5)], 
		[&"musk_cloud", "Musk Cloud", "Leaves a cloud of foul musk behind you for 4 s: creatures inside take damage and walk slower.", 
			"res://phases/creature/abilities/musk_cloud_ability.gd", &"ability_2", "Q", 12.0, 
			[&"ability_cooldown_mult", &"toxin_cooldown_mult"], Color(0.85, 0.7, 0.35)], 
		[&"pounce", "Pounce", "A leap toward where you're steering. You land like a ram on whatever is in front of you.", 
			"res://phases/creature/abilities/pounce_ability.gd", &"ability_3", "E", 7.0, 
			[&"ability_cooldown_mult", &"jet_cooldown_mult"], Color(0.55, 0.85, 1.0)], 
	]
	for i in abilities.size():
		var row: Array = abilities[i]
		var a: = AbilityDef.new()
		_base(a, row[0], row[1], row[2], i)
		a.behavior = load(row[3])
		a.input_action = row[4]
		a.key_hint = row[5]
		a.cooldown = row[6]
		a.cooldown_stats.assign(row[7])
		a.color = row[8]
		_save(a, CREATURE + "abilities/%s.tres" % row[0])

	for pair: Array in [[&"sprawling_legs", &"land_dash"], [&"upright_legs", &"land_dash"], [&"digging_claws", &"land_dash"], 
			[&"tail", &"land_dash"], [&"musk_gland", &"musk_cloud"], [&"haunches", &"pounce"]]:
		var path: = CREATURE + "parts/%s.tres" % pair[0]
		var part: = load(path) as PartDef
		if part != null and part.ability != pair[1]:
			part.ability = pair[1]
			ResourceSaver.save(part, path)
			created += 1

	var scraps: = FoodDef.new()
	_base(scraps, &"scraps", "Scraps", "Biomass you lost when you went down. Pick it back up.", 10)
	scraps.tags = [&"special"]
	scraps.color = Color(1.0, 0.85, 0.45)
	scraps.shape = FoodDef.Shape.CHUNK
	scraps.radius = 0.4
	scraps.glow = 0.9
	scraps.value = 0.0
	_save(scraps, CREATURE + "foods/scraps.tres")

	var fruit: = FoodDef.new()
	_base(fruit, &"fallen_fruit", "Fallen Fruit", "Ripe fruit, fresh off the branch.", 11)
	fruit.value = 3500.0
	fruit.tags = [&"plant"]
	fruit.color = Color(1.0, 0.62, 0.3)
	fruit.shape = FoodDef.Shape.ORB
	fruit.scales_with_player = true
	fruit.size_ratio = 0.24
	fruit.value_exponent = 1.0
	fruit.still = true
	fruit.glow = 0.5
	_save(fruit, CREATURE + "foods/fallen_fruit.tres")
	var grubs: = FoodDef.new()
	_base(grubs, &"grubs", "Grubs", "Fat larvae that came down with the fruit. Meat.", 12)
	grubs.value = 3500.0
	grubs.tags = [&"meat"]
	grubs.color = Color(0.95, 0.88, 0.7)
	grubs.shape = FoodDef.Shape.CHUNK
	grubs.scales_with_player = true
	grubs.size_ratio = 0.2
	grubs.value_exponent = 1.0
	grubs.still = true
	grubs.glow = 0.3
	var grubs_def: = _save(grubs, CREATURE + "foods/grubs.tres") as FoodDef
	var drop: = EventDef.new()
	_base(drop, &"fruit_drop", "Fruit Drop", "A tree drops a burst of fruit, and the grubs that were in it.")
	drop.min_tier = 1
	drop.interval_min = 80.0
	drop.interval_max = 150.0
	drop.duration = 45.0
	drop.radius_radii = 3.0
	drop.count = 12
	drop.treasure = grubs_def
	drop.treasure_count = 4
	drop.toast = "Fruit is falling nearby!"
	_save(drop, CREATURE + "events/fruit_drop.tres")
	var beetle: = EventDef.new()
	_base(beetle, &"glow_beetle", "Glow Beetle", "A beetle that glows with raw genetic material. It flies off in short hops: catch it (Pounce helps).")
	beetle.min_tier = 2
	beetle.interval_min = 90.0
	beetle.interval_max = 170.0
	beetle.duration = 50.0
	beetle.count = 1
	beetle.value = 6.0
	beetle.toast = "A Glow Beetle! Catch it for DNA."
	_save(beetle, CREATURE + "events/glow_beetle.tres")


	var side: = Vector3.LEFT
	var up: = Vector3.UP
	var species: = [
		{"id": &"sand_hopper", "title": "Sand Hopper", "role": CreatureDef.Role.PREY, "size": [4.0, 1.0, 12.0], "tier": 1, 
			"zones": [&"shoreline"], "speed": 5.0, "diet": [&"plant", &"plankton"], "hp": 0.6, "dna": 0.5, "weight": 1.6, 
			"text": "Tiny beach scavengers that spring away in bursts.", 
			"colors": [Color(0.85, 0.78, 0.6), Color(0.95, 0.9, 0.78), Color(1.0, 0.95, 0.8)], 
			"shapes": [[K.ELLIPSOID, Vector3(0, 0, -0.1), Vector3(0.42, 0.4, 0.85), false, &"shell"], 
				[K.ELLIPSOID, Vector3(0, 0.05, 0.62), Vector3(0.32, 0.3, 0.32), false, &"shell"]], 
			"legs": [[&"sprawling_legs", Vector3(3, -0.15, 0.35), side], [&"sprawling_legs", Vector3(3, -0.15, -0.05), side], 
				[&"sprawling_legs", Vector3(3, -0.15, -0.45), side]], 
			"parts": [[&"eyes", Vector3(0, 0.15, 3.0), Vector3.FORWARD]]}, 
		{"id": &"bristle_worm", "title": "Bristle Worm", "role": CreatureDef.Role.PREY, "size": [12.0, 4.0, 40.0], "tier": 1, 
			"zones": [&"shoreline"], "speed": 2.2, "diet": [&"plankton", &"meat"], "hp": 1.0, "dna": 0.8, 
			"text": "A segmented worm that grazes at the tide line, rows of bristly paddles down its sides.", 
			"colors": [Color(0.75, 0.35, 0.4), Color(0.95, 0.65, 0.6), Color(1.0, 0.6, 0.5)], 
			"shapes": [[K.ELLIPSOID, Vector3(0, 0, 0.9), Vector3(0.3, 0.26, 0.38), false, &"skin"], 
				[K.ELLIPSOID, Vector3(0, 0, 0.45), Vector3(0.32, 0.28, 0.4), false, &"skin"], 
				[K.ELLIPSOID, Vector3(0, 0, 0.0), Vector3(0.32, 0.28, 0.4), false, &"skin"], 
				[K.ELLIPSOID, Vector3(0, 0, -0.45), Vector3(0.3, 0.26, 0.38), false, &"skin"], 
				[K.ELLIPSOID, Vector3(0, 0, -0.88), Vector3(0.24, 0.22, 0.34), false, &"skin"]], 
			"legs": [[&"lobe_fins", Vector3(3, -0.05, 0.45), side, {"style": "jointed", "thick": Vector3(0.5, 0.45, 0.4)}], 
				[&"lobe_fins", Vector3(3, -0.05, 0.0), side, {"style": "jointed", "thick": Vector3(0.5, 0.45, 0.4)}], 
				[&"lobe_fins", Vector3(3, -0.05, -0.45), side, {"style": "jointed", "thick": Vector3(0.5, 0.45, 0.4)}]], 
			"parts": []}, 
		{"id": &"mudskipper", "title": "Mudskipper", "role": CreatureDef.Role.PREDATOR, "size": [40.0, 15.0, 200.0], "tier": 1, 
			"zones": [&"shoreline"], "speed": 3.4, "diet": [&"plant", &"meat", &"plankton"], "hp": 1.2, "dna": 1.5, 
			"passive": true, "bite": [0.6, 1.2], 
			"text": "A fish that skips across the mud on its fins. It eats anything, and bites back.", 
			"colors": [Color(0.45, 0.42, 0.35), Color(0.82, 0.78, 0.65), Color(0.6, 0.8, 0.9)], 
			"shapes": [[K.ELLIPSOID, Vector3(0, 0, -0.2), Vector3(0.45, 0.45, 1.0), false, &"spots"], 
				[K.ELLIPSOID, Vector3(0, 0.08, 0.6), Vector3(0.5, 0.45, 0.48), false, &"skin"]], 
			"legs": [[&"lobe_fins", Vector3(3, -0.15, 0.35), side], 
				[&"tail", Vector3(0, 0.0, -3.0), Vector3.BACK, {"mirror": false}]], 
			"parts": [[&"eyes", Vector3(0, 3.0, 0.75), Vector3.DOWN]]}, 
		{"id": &"shore_crab", "title": "Shore Crab", "role": CreatureDef.Role.PREDATOR, "size": [60.0, 15.0, 300.0], "tier": 1, 
			"zones": [&"shoreline"], "speed": 2.6, "diet": [&"meat", &"plankton"], "hp": 2.0, "dna": 2.0, "hunts": true, 
			"bite": [0.7, 1.3], "sense": 6.0, 
			"text": "Armored and quick sideways. Its pincers hold on.", 
			"colors": [Color(0.8, 0.35, 0.22), Color(0.95, 0.7, 0.5), Color(1.0, 0.6, 0.35)], 
			"shapes": [[K.ELLIPSOID, Vector3(0, 0.05, 0), Vector3(0.95, 0.4, 0.72), false, &"plates"]], 
			"legs": [[&"sprawling_legs", Vector3(3, -0.1, 0.25), side, {"style": "jointed", "thick": Vector3(0.7, 0.6, 0.5)}], 
				[&"sprawling_legs", Vector3(3, -0.1, -0.05), side, {"style": "jointed", "thick": Vector3(0.7, 0.6, 0.5)}], 
				[&"sprawling_legs", Vector3(3, -0.1, -0.35), side, {"style": "jointed", "thick": Vector3(0.7, 0.6, 0.5)}], 
				[&"arms", Vector3(0.6, 0.0, 3.0), Vector3.FORWARD, {"style": "jointed", "thick": Vector3(1.4, 1.3, 1.8)}]], 
			"parts": [[&"eyes", Vector3(0, 3.0, 0.5), Vector3.DOWN]]}, 
		{"id": &"sea_scorpion", "title": "Sea Scorpion", "role": CreatureDef.Role.PREDATOR, "size": [150.0, 40.0, 500.0], "tier": 1, 
			"zones": [&"shoreline"], "speed": 2.8, "diet": [&"meat"], "hp": 1.4, "dna": 3.0, "hunts": true, 
			"bite": [0.8, 1.2], "sense": 8.0, "lunge": [0.8, 0.5, 3.5, 2.5, 12.0], 
			"text": "It waits at the water's edge, then lunges along a line you can see coming.", 
			"colors": [Color(0.32, 0.36, 0.25), Color(0.62, 0.6, 0.42), Color(0.9, 0.5, 0.3)], 
			"shapes": [[K.ELLIPSOID, Vector3(0, 0, 0.35), Vector3(0.55, 0.28, 0.75), false, &"plates"], 
				[K.ELLIPSOID, Vector3(0, 0, -0.45), Vector3(0.42, 0.24, 0.45), false, &"plates"], 
				[K.ELLIPSOID, Vector3(0, 0, -0.95), Vector3(0.3, 0.2, 0.38), false, &"plates"]], 
			"legs": [[&"sprawling_legs", Vector3(3, -0.1, 0.5), side, {"style": "jointed", "thick": Vector3(0.6, 0.5, 0.45)}], 
				[&"sprawling_legs", Vector3(3, -0.1, 0.15), side, {"style": "jointed", "thick": Vector3(0.6, 0.5, 0.45)}], 
				[&"lobe_fins", Vector3(3, -0.05, -0.2), side, {"style": "jointed"}], 
				[&"arms", Vector3(0.4, 0.0, 3.0), Vector3.FORWARD, {"style": "jointed", "thick": Vector3(0.9, 0.8, 1.1)}], 
				[&"tail", Vector3(0, 0.0, -3.0), Vector3.BACK, {"mirror": false, "style": "jointed"}]], 
			"parts": [[&"eyes", Vector3(0, 3.0, 0.75), Vector3.DOWN]]}, 
		{"id": &"springtail", "title": "Springtail", "role": CreatureDef.Role.PREY, "size": [3.0, 0.5, 15.0], "tier": 1, 
			"zones": [&"fern_thicket"], "speed": 5.5, "diet": [&"plankton", &"plant"], "hp": 0.5, "dna": 0.4, "weight": 1.6, 
			"text": "Tiny six-legged leaf-litter hoppers that scatter in a cloud.", 
			"colors": [Color(0.5, 0.48, 0.62), Color(0.78, 0.76, 0.88), Color(0.8, 0.85, 1.0)], 
			"shapes": [[K.ELLIPSOID, Vector3(0, 0, -0.1), Vector3(0.36, 0.36, 0.72), false, &"skin"], 
				[K.ELLIPSOID, Vector3(0, 0.02, 0.55), Vector3(0.3, 0.28, 0.3), false, &"skin"]], 
			"legs": [[&"sprawling_legs", Vector3(3, -0.15, 0.25), side, {"style": "jointed", "thick": Vector3(0.5, 0.45, 0.4)}], 
				[&"sprawling_legs", Vector3(3, -0.15, -0.1), side, {"style": "jointed", "thick": Vector3(0.5, 0.45, 0.4)}], 
				[&"sprawling_legs", Vector3(3, -0.15, -0.4), side, {"style": "jointed", "thick": Vector3(0.5, 0.45, 0.4)}]], 
			"parts": [[&"eyes", Vector3(0, 0.15, 3.0), Vector3.FORWARD]]}, 
		{"id": &"millipede", "title": "Millipede", "role": CreatureDef.Role.PREY, "size": [60.0, 20.0, 400.0], "tier": 1, 
			"zones": [&"fern_thicket"], "speed": 1.6, "diet": [&"plant", &"plankton"], "hp": 1.6, "dna": 1.5, 
			"thorns": true, "flees": false, "bite": [0.5, 1.0], 
			"text": "A slow grazer on many legs. Toxic: biting one hurts, unless you're big enough to swallow it.", 
			"colors": [Color(0.3, 0.2, 0.15), Color(0.55, 0.4, 0.3), Color(1.0, 0.55, 0.2)], 
			"shapes": _segments(7, 0.5, Vector3(0.3, 0.27, 0.3), &"plates"), 
			"legs": _segment_legs(7, 0.5), 
			"parts": []}, 
		{"id": &"fern_frog", "title": "Fern Frog", "role": CreatureDef.Role.PREY, "size": [200.0, 60.0, 900.0], "tier": 2, 
			"zones": [&"fern_thicket"], "speed": 3.0, "diet": [&"plant"], "hp": 1.3, "dna": 2.0, 
			"text": "An early amphibian that grazes the ferns in loose groups. It loves a song.", 
			"colors": [Color(0.3, 0.55, 0.3), Color(0.8, 0.85, 0.55), Color(0.7, 1.0, 0.6)], 
			"shapes": [[K.ELLIPSOID, Vector3(0, 0.12, -0.05), Vector3(0.7, 0.5, 0.8), false, &"spots"], 
				[K.ELLIPSOID, Vector3(0, 0.2, 0.62), Vector3(0.55, 0.38, 0.42), false, &"skin"]], 
			"legs": [[&"upright_legs", Vector3(3, -0.1, 0.35), side], [&"sprawling_legs", Vector3(3, -0.1, -0.4), side]], 
			"parts": [[&"eyes", Vector3(0, 3.0, 0.75), Vector3.DOWN]]}, 
		{"id": &"giant_scorpion", "title": "Giant Scorpion", "role": CreatureDef.Role.PREDATOR, "size": [500.0, 120.0, 2000.0], 
			"tier": 2, "zones": [&"fern_thicket"], "speed": 2.9, "diet": [&"meat"], "hp": 1.6, "dna": 4.0, "hunts": true, 
			"bite": [0.7, 1.2], "sense": 8.0, "venom": 0.6, 
			"text": "As long as your arm, with a sting that poisons over a few seconds.", 
			"colors": [Color(0.18, 0.16, 0.14), Color(0.42, 0.36, 0.3), Color(0.9, 0.35, 0.25)], 
			"shapes": [[K.ELLIPSOID, Vector3(0, 0, 0.3), Vector3(0.6, 0.3, 0.85), false, &"plates"], 
				[K.ELLIPSOID, Vector3(0, 0, -0.55), Vector3(0.42, 0.26, 0.5), false, &"plates"]], 
			"legs": [[&"sprawling_legs", Vector3(3, -0.1, 0.5), side, {"style": "jointed", "thick": Vector3(0.6, 0.5, 0.45)}], 
				[&"sprawling_legs", Vector3(3, -0.1, 0.2), side, {"style": "jointed", "thick": Vector3(0.6, 0.5, 0.45)}], 
				[&"sprawling_legs", Vector3(3, -0.1, -0.1), side, {"style": "jointed", "thick": Vector3(0.6, 0.5, 0.45)}], 
				[&"sprawling_legs", Vector3(3, -0.1, -0.4), side, {"style": "jointed", "thick": Vector3(0.6, 0.5, 0.45)}], 
				[&"arms", Vector3(0.45, 0.0, 3.0), Vector3.FORWARD, {"style": "jointed", "thick": Vector3(1.2, 1.1, 1.6)}], 
				[&"tail", Vector3(0, 0.05, -3.0), Vector3.BACK, {"mirror": false, "style": "jointed", 
					"joints": [Vector3(0, 0.35, -0.3), Vector3(0, 0.75, -0.25), Vector3(0, 0.95, 0.1)]}]], 
			"parts": []}, 
	]
	for i in species.size():
		var row: Dictionary = species[i]
		var c: = CreatureDef.new()
		_base(c, row.id, row.title, row.text, i)
		c.role = row.role
		c.size = row.size[0]
		c.size_min = row.size[1]
		c.size_max = row.size[2]
		c.min_tier = row.tier
		c.zones.assign(row.zones)
		c.speed = row.speed
		c.sense_radii = row.get("sense", 6.0)
		c.diet.assign(row.diet)
		c.flees = row.get("flees", row.role == CreatureDef.Role.PREY or row.get("passive", false))
		c.hunts = row.get("hunts", false)
		c.passive = row.get("passive", false)
		c.thorns = row.get("thorns", false)
		c.venom = row.get("venom", 0.0)
		c.hp_mult = row.hp
		c.dna = row.dna
		c.spawn_weight = row.get("weight", 1.0)
		c.biomass_per_size = 14400.0
		c.biomass_exponent = 1.0
		if row.has("bite"):
			c.bite_per_size = row.bite[0]
			c.bite_cooldown = row.bite[1]
		if row.has("lunge"):
			c.lunge_windup = row.lunge[0]
			c.lunge_time = row.lunge[1]
			c.lunge_speed_mult = row.lunge[2]
			c.lunge_damage_seconds = row.lunge[3]
			c.lunge_knockback = row.lunge[4]
		c.body_color = row.colors[0]
		c.inner_color = row.colors[1]
		c.rim_color = row.colors[2]
		c.land_body = _land_body(row.shapes, row.legs, row.parts)
		_save(c, CREATURE + "creatures/%s.tres" % row.id)



func _segments(n: int, gap: float, size: Vector3, material: StringName) -> Array:
	var out: Array = []
	for i in n:
		var z: = (float(n - 1) * 0.5 - i) * gap
		out.append([PrimBody.Kind.ELLIPSOID, Vector3(0, 0, z), size, false, material])
	return out


func _segment_legs(n: int, gap: float) -> Array:
	var out: Array = []
	for i in n:
		var z: = (float(n - 1) * 0.5 - i) * gap
		out.append([&"sprawling_legs", Vector3(3, -0.12, z), Vector3.LEFT, {"style": "jointed", "thick": Vector3(0.45, 0.4, 0.35)}])
	return out





func _land_body(shapes: Array, legs: Array, parts: Array) -> Dictionary:
	var body: = PrimBody.new()
	for s: Array in shapes:
		var prim: = body.add(s[0], s[1], s[2], Vector3.ZERO, s[3])
		prim.material = s[4]

	var out: = {"legs": [], "parts": [], "organs": [], "body": body.to_dict()}
	for l: Array in legs:
		var hit: Variant = body.raycast(l[1], (l[2] as Vector3).normalized())
		if hit == null:
			push_error("gen_content: a leg missed the body (%s)" % [l])
			continue
		var p: = hit as Vector3
		var entry: = {"part": String(l[0]), "p": [p.x, p.y, p.z], "mirror": absf(p.x) > 0.02}
		var extra: Dictionary = l[3] if l.size() > 3 else {}
		for k: String in extra:
			var v: Variant = extra[k]
			if v is Vector3:
				entry[k] = [v.x, v.y, v.z]
			elif v is Array:
				entry[k] = (v as Array).map( func(j: Vector3) -> Array: return [j.x, j.y, j.z])
			else:
				entry[k] = v
		out.legs.append(entry)
	for a: Array in parts:
		var hit: Variant = body.raycast(a[1], (a[2] as Vector3).normalized())
		if hit == null:
			push_error("gen_content: a part missed the body (%s)" % [a])
			continue
		var p: = hit as Vector3
		var n: = body.normal(p)
		out.parts.append({"part": String(a[0]), "p": [p.x, p.y, p.z], "n": [n.x, n.y, n.z], "mirror": absf(p.x) > 0.02})
	return out




func _gen_land_kin() -> void :
	const MULT: = StatModifierEffect.Op.MULT
	const FLAT: = StatModifierEffect.Op.FLAT
	const ADD: = StatModifierEffect.Op.ADD_PCT
	for row: Array in [[&"brood_cap_bonus", "Nest room", "Extra young the nest holds.", 0.0], 
			[&"hatch_time_mult", "Hatching time", "How long a clutch egg takes to hatch.", 1.0], 
			[&"brood_rate_mult", "Brood foraging", "What your brood brings home.", 1.0]]:
		var stat: = StatDef.new()
		_base(stat, row[0], row[1], row[2], 0)
		stat.base_value = row[3]
		_save(stat, CREATURE + "stats/%s.tres" % row[0])
	var found: = FlagSet.new()
	found.flag = &"creature:nest_found"
	var upgrades: = [

		[&"bigger_nest", "Bigger Nest", "Room for one more young.", &"brood_cap_bonus", FLAT, 1.0, 6, 40000000.0, 2.2], 
		[&"warm_nest", "Warm Nest", "Sun-warmed sand: eggs hatch faster.", &"hatch_time_mult", MULT, 0.85, 6, 20000000.0, 1.8], 
		[&"larder", "Larder", "Food stored at the nest: an hour more of earnings while you're away.", &"offline_cap_hours", FLAT, 1.0, 8, 30000000.0, 2.0], 
		[&"brood_care", "Brood Care", "Your brood forages better.", &"brood_rate_mult", ADD, 0.1, 10, 25000000.0, 1.6], 
	]
	for i in upgrades.size():
		var row: Array = upgrades[i]
		var up: = UpgradeDef.new()
		_base(up, row[0], row[1], row[2], i)
		up.category = &"nest"
		up.cost_resource = &"biomass"
		up.effects.assign([_mod(row[3], row[4], row[5])])
		up.max_level = row[6]
		up.base_cost = row[7]
		up.cost_growth = row[8]
		up.reveal_when = found
		_save(up, CREATURE + "nest/%s.tres" % row[0])

	for row: Array in [[&"instinct_habits", "Habits", "How far Instinct's earnings while you're away move toward your own.", 0.0], 
			[&"instinct_homing", "Homing", "Instinct goes home to recover when it's badly hurt.", 0.0], 
			[&"pack_damage_mult", "Pack damage", "How hard your pack strikes.", 1.0]]:
		var stat: = StatDef.new()
		_base(stat, row[0], row[1], row[2], 0)
		stat.base_value = row[3]
		_save(stat, CREATURE + "stats/%s.tres" % row[0])
	var brain: = [

		[&"habits", "Habits", "Instinct watches you. While you steer, it learns: what it earns while you're away moves 10% of the way toward what you earn, per level.", 
			&"instinct_habits", FLAT, 0.1, 5, 60.0, 1.7, 1], 
		[&"homing", "Homing", "Badly hurt, Instinct takes you home to the nest to recover.", &"instinct_homing", FLAT, 1.0, 1, 90.0, 1.0, 2], 
		[&"pack_tactics", "Pack Tactics", "Your pack flanks what it fights: +15% pack damage per level.", &"pack_damage_mult", ADD, 0.15, 3, 150.0, 1.8, 3], 
	]
	for i in brain.size():
		var row: Array = brain[i]
		var up: = UpgradeDef.new()
		_base(up, row[0], row[1], row[2], 20 + i)
		up.category = &"instinct"
		up.cost_resource = &"dna"
		up.effects.assign([_mod(row[3], row[4], row[5])])
		up.max_level = row[6]
		up.base_cost = row[7]
		up.cost_growth = row[8]
		up.reveal_when = _phase(&"brain_level", row[9])
		_save(up, CREATURE + "brain/%s.tres" % row[0])





func _gen_land_social() -> void :
	const FLAT: = StatModifierEffect.Op.FLAT
	const ADD: = StatModifierEffect.Op.ADD_PCT
	const MULT: = StatModifierEffect.Op.MULT
	var nesting: = {

		&"burrower": [{&"charm": 2.0, &"dance": 1.0, &"sing": 1.0, &"pose": 0.5}, Vector2i(4, 6), 
			[{"stat": &"food_spawn_rate", "op": ADD, "value": 0.1}], "Burrower's Nose: 10% more food turns up around you.", [0.5, 1.2]], 
		&"shieldback": [{&"pose": 2.0, &"dance": 0.5, &"sing": 1.0, &"charm": 1.0}, Vector2i(3, 4), 
			[{"stat": &"max_hp_mult", "op": ADD, "value": 0.15}], "Shieldback's Plates: 15% more health.", []], 
		&"headbutter": [{&"sing": 2.0, &"pose": 1.0, &"dance": 1.0, &"charm": 0.5}, Vector2i(3, 5), 
			[{"stat": &"weapon_damage_mult", "op": ADD, "value": 0.1}], "Headbutter's Skull: your strikes hit 10% harder.", []], 
		&"shore_crab": [{&"pose": 2.0, &"dance": 1.0, &"sing": 0.5, &"charm": 0.5}, Vector2i(3, 5), 
			[{"stat": &"damage_taken_mult", "op": MULT, "value": 0.9}], "Crab Shell: 10% less damage taken.", []], 
		&"mudskipper": [{&"charm": 2.0, &"dance": 1.0, &"pose": 1.0, &"sing": 0.5}, Vector2i(3, 6), 
			[{"stat": &"move_speed", "op": ADD, "value": 0.08}], "Skipper's Fins: 8% faster on land.", []], 
		&"fern_frog": [{&"sing": 2.0, &"charm": 1.0, &"dance": 1.0, &"pose": 0.5}, Vector2i(4, 6), 
			[{"stat": &"plant_mult", "op": ADD, "value": 0.1}], "Frog's Tongue: plants worth 10% more.", [0.45, 1.2]], 
		&"giant_scorpion": [{&"dance": 2.0, &"pose": 1.0, &"charm": 0.5, &"sing": 0.5}, Vector2i(3, 4), 
			[{"stat": &"venom", "op": FLAT, "value": 0.1}], "Scorpion's Sting: your hits poison for 10% more.", []], 
	}
	for id: StringName in nesting:
		var path: = CREATURE + "creatures/%s.tres" % id
		var c: = load(path) as CreatureDef
		if c == null or c.nesting:
			continue
		var row: Array = nesting[id]
		c.nesting = true
		c.displays = row[0]
		c.nest_members = row[1]
		c.trophy.assign(row[2])
		c.trophy_text = row[3]
		if not (row[4] as Array).is_empty() and c.bite_per_size <= 0.0:
			c.bite_per_size = row[4][0]
			c.bite_cooldown = row[4][1]
		ResourceSaver.save(c, path)
		created += 1
	var clutch: = FoodDef.new()
	_base(clutch, &"egg_clutch", "Egg Clutch", "Eggs from a raided nest: meat, and DNA.", 13)
	clutch.value = 6000.0
	clutch.dna = 2.0
	clutch.tags = [&"meat"]
	clutch.color = Color(0.96, 0.9, 0.72)
	clutch.shape = FoodDef.Shape.CLUSTER
	clutch.scales_with_player = true
	clutch.size_ratio = 0.3
	clutch.value_exponent = 1.0
	clutch.still = true
	clutch.glow = 0.4
	_save(clutch, CREATURE + "foods/egg_clutch.tres")
	var rogue: = EventDef.new()
	_base(rogue, &"rogue", "Rogue", "A gold-rimmed predator about your size, tough and out for you. Worth DNA.")
	rogue.min_tier = 2
	rogue.interval_min = 220.0
	rogue.interval_max = 380.0
	rogue.duration = 120.0
	rogue.value = 8.0
	rogue.toast = "A Rogue is hunting you! Gold-rimmed, tough, and worth DNA."
	_save(rogue, CREATURE + "events/rogue.tres")
	var epic: = EventDef.new()
	_base(epic, &"epic", "Epic", "A giant of a species you know, five times your Mass, roaming and hungry. Avoid it, or bring your pack.")
	epic.min_tier = 3
	epic.interval_min = 540.0
	epic.interval_max = 840.0
	epic.duration = 150.0
	epic.value = 40.0
	epic.toast = "Something huge is coming. An Epic: avoid it, or bring your whole pack."
	_save(epic, CREATURE + "events/epic.tres")
	var stat: = StatDef.new()
	_base(stat, &"instinct_sociable", "Sociable", "Instinct answers other species' displays while it drives.", 0)
	stat.base_value = 0.0
	_save(stat, CREATURE + "stats/instinct_sociable.tres")
	var up: = UpgradeDef.new()
	_base(up, &"sociable", "Sociable", "While it drives, Instinct goes to a nest you've seen and answers its displays for you: after 3 s, 2.4 s, 1.8 s by level. It answers only displays you have a level in.", 23)
	up.category = &"instinct"
	up.cost_resource = &"dna"
	up.effects.assign([_mod(&"instinct_sociable", FLAT, 1.0)])
	up.max_level = 3
	up.base_cost = 120.0
	up.cost_growth = 1.8
	up.reveal_when = _phase(&"brain_level", 2)
	_save(up, CREATURE + "brain/sociable.tres")





func _gen_land_highlands() -> void :
	const K: = PrimBody.Kind
	const ADD: = StatModifierEffect.Op.ADD_PCT
	const FLAT: = StatModifierEffect.Op.FLAT
	const MULT: = StatModifierEffect.Op.MULT

	var tar_path: = CREATURE + "zones/tar_pits.tres"
	var tar: = load(tar_path) as ZoneDef
	if tar != null and tar.meat_mult < 3.0:
		tar.meat_mult = 3.0
		ResourceSaver.save(tar, tar_path)
		created += 1
	var mushroom: = load(CREATURE + "foods/mushroom.tres") as FoodDef
	var wrack: = load(CREATURE + "foods/beach_wrack.tres") as FoodDef
	var fruit: = load(CREATURE + "foods/fallen_fruit.tres") as FoodDef
	var reed_food: = FoodDef.new()
	_base(reed_food, &"tar_reed_stalk", "Tar Reed Stalk", "A tough stalk pulled from the tar's edge. Bitter, but filling.", 16)
	reed_food.value = 4200.0
	reed_food.tags = [&"plant"]
	reed_food.color = Color(0.32, 0.36, 0.2)
	reed_food.shape = FoodDef.Shape.LEAF
	reed_food.still = true
	reed_food.radius = 0.4
	reed_food.value_exponent = 1.0
	reed_food.glow = 0.1
	var reed_stalk: = _save(reed_food, CREATURE + "foods/tar_reed_stalk.tres") as FoodDef
	var seed: = FoodDef.new()
	_base(seed, &"scale_seed", "Scale Tree Seed", "A big seed shaken down from a Scale Tree's crown.", 17)
	seed.value = 900.0
	seed.dna = 0.48
	seed.tags = [&"plant"]
	seed.color = Color(0.75, 0.62, 0.3)
	seed.shape = FoodDef.Shape.CONE
	seed.still = true
	seed.radius = 0.4
	seed.value_exponent = 1.0
	seed.glow = 0.3
	_save(seed, CREATURE + "foods/scale_seed.tres")
	var scale_tree: = PlantDef.new()
	_base(scale_tree, &"scale_tree", "Scale Tree", "A towering trunk in diamond scales, its leaves far out of reach. Ram it and fruit comes down.", 3)
	scale_tree.form = PlantDef.Form.SCALE_TREE
	scale_tree.leaf = fruit
	scale_tree.leaves = 0
	scale_tree.length_radii = 12.0
	scale_tree.stalk_color = Color(0.36, 0.5, 0.24)
	var scale_def: = _save(scale_tree, CREATURE + "plants/scale_tree.tres") as PlantDef
	var reed: = PlantDef.new()
	_base(reed, &"tar_reed", "Tar Reed", "Dark reeds at the edge of the tar.", 4)
	reed.form = PlantDef.Form.TAR_REED
	reed.leaf = reed_stalk
	reed.leaves = 5
	reed.length_radii = 3.5
	reed.regrow_seconds = 35.0
	reed.leaf_scale = 0.08
	reed.stalk_color = Color(0.25, 0.28, 0.16)
	var reed_def: = _save(reed, CREATURE + "plants/tar_reed.tres") as PlantDef
	var tree_fern: = load(CREATURE + "plants/tree_fern.tres") as PlantDef
	var cycad: = load(CREATURE + "plants/cycad.tres") as PlantDef
	var horsetail: = load(CREATURE + "plants/horsetail.tres") as PlantDef

	var t3: = CreatureTierDef.new()
	_base(t3, &"t3_amniote", "Amniote", "Shelled eggs: your kin can nest away from the water. Inland, the Highland Scrub opens: warm rocks, herds, and things that run them down.", 3)
	t3.index = 3
	t3.size_gate = 3000.0
	t3.biome_scale = 6000.0
	t3.complexity = 32
	t3.organ_slots = 6
	t3.hill_height_radii = 1.6
	t3.hill_spacing_radii = 42.0
	t3.undergrowth = {&"shoreline": {"grass": 0.6}, &"fern_thicket": {"fern": 4.0, "grass": 1.0}, &"highland_scrub": {"grass": 2.5}}
	t3.food_spawns.assign([_spawn_def_in(wrack, 0.48, 88, &"shoreline"), _spawn_def(mushroom, 0.64, 120)])
	t3.plant_spawns.assign([_land_plant_spawn(horsetail, 5), _land_plant_spawn(tree_fern, 5, &"fern_thicket"), 
		_land_plant_spawn(cycad, 5), _land_plant_spawn(scale_def, 4, &"fern_thicket")])
	_save(t3, CREATURE + "tiers/t3_amniote.tres")
	var t4: = CreatureTierDef.new()
	_base(t4, &"t4_ascendant", "Ascendant", "Big enough to cross the Tar Pits, where the Gorgon hunts. Something is changing behind your eyes.", 4)
	t4.index = 4
	t4.size_gate = 30000.0
	t4.biome_scale = 12000.0
	t4.complexity = 32
	t4.organ_slots = 6
	t4.hill_height_radii = 1.8
	t4.hill_spacing_radii = 44.0
	t4.undergrowth = {&"shoreline": {"grass": 0.6}, &"fern_thicket": {"fern": 4.0, "grass": 1.0}, &"highland_scrub": {"grass": 2.5}}
	t4.food_spawns.assign([_spawn_def_in(wrack, 0.4, 80, &"shoreline"), _spawn_def(mushroom, 0.64, 120)])
	t4.plant_spawns.assign([_land_plant_spawn(tree_fern, 4, &"fern_thicket"), _land_plant_spawn(cycad, 5), 
		_land_plant_spawn(scale_def, 5, &"fern_thicket"), _land_plant_spawn(reed_def, 6, &"tar_pits")])
	_save(t4, CREATURE + "tiers/t4_ascendant.tres")


	var physiology: = [

		[&"rib_breathing", "Rib Breathing", "Ribs that pump air in and out: no more gulping. Cellular Metabolism ×3.", 
			1500000000000.0, [_mod(&"cell_metabolism_mult", MULT, 3.0)], 3], 
		[&"shelled_eggs", "Shelled Eggs", "Eggs with a shell and their own pond inside (the amnion): they no longer need the water. Your kin can move inland, and the nest holds two more young.", 
			800000000000.0, [_mod(&"brood_cap_bonus", FLAT, 2.0)], 3], 
		[&"diaphragm", "Diaphragm", "A sheet of muscle under the lungs: deep, steady breaths. Cellular Metabolism ×2.", 
			15000000000000.0, [_mod(&"cell_metabolism_mult", MULT, 2.0)], 4], 
		[&"four_chambered_heart", "Four-Chambered Heart", "Fresh and spent blood never mix. Cellular Metabolism ×1.5, and each Heartbeat pays 4% more of your income.", 
			25000000000000.0, [_mod(&"cell_metabolism_mult", MULT, 1.5), _mod(&"click_share", FLAT, 0.04)], 4], 
		[&"endothermy", "Endothermy", "Warm blood: your own heat, day and night. No more slowing down in the dark, and Cellular Metabolism ×1.5.", 
			40000000000000.0, [_mod(&"cell_metabolism_mult", MULT, 1.5), _mod(&"night_slowdown", MULT, 0.0)], 4], 
	]
	for i in physiology.size():
		var row: Array = physiology[i]
		var up: = UpgradeDef.new()
		_base(up, row[0], row[1], row[2], 104 + i)
		up.category = &"physiology"
		up.cost_resource = &"biomass"
		up.base_cost = row[3]
		up.cost_growth = 1.0
		up.max_level = 1
		up.effects.assign(row[4])
		up.reveal_when = _phase(&"tier", float(row[5]))
		_save(up, CREATURE + "physiology/%s.tres" % row[0])


	var side: = Vector3.LEFT
	var species: = [
		{"id": &"burrower", "title": "Burrower", "role": CreatureDef.Role.PREY, "size": [3000.0, 800.0, 10000.0], "tier": 3, 
			"zones": [&"highland_scrub"], "speed": 3.6, "diet": [&"plant"], "hp": 1.2, "dna": 3.0, "herd": true, 
			"text": "Stout little grazers with a beak and two tusks, living in herds. They bolt together.", 
			"colors": [Color(0.62, 0.5, 0.38), Color(0.88, 0.8, 0.66), Color(0.95, 0.75, 0.5)], 
			"shapes": [[K.ELLIPSOID, Vector3(0, 0.05, -0.1), Vector3(0.55, 0.45, 0.8), false, &"hide"], 
				[K.ELLIPSOID, Vector3(0, 0.12, 0.68), Vector3(0.36, 0.32, 0.38), false, &"skin"]], 
			"legs": [[&"sprawling_legs", Vector3(3, -0.2, 0.35), side, {"thick": Vector3(1.2, 1.1, 1.0)}], 
				[&"sprawling_legs", Vector3(3, -0.2, -0.45), side, {"thick": Vector3(1.2, 1.1, 1.0)}]], 
			"parts": [[&"eyes", Vector3(0, 3.0, 0.75), Vector3.DOWN], [&"tusked_snout", Vector3(0, 0.08, 3.0), Vector3.FORWARD]]}, 
		{"id": &"shieldback", "title": "Shieldback", "role": CreatureDef.Role.PREDATOR, "size": [12000.0, 3000.0, 40000.0], "tier": 3, 
			"zones": [&"highland_scrub"], "speed": 2.0, "diet": [&"plant"], "hp": 3.0, "dna": 5.0, "passive": true, "flees": false, 
			"bite": [1.0, 1.4], 
			"text": "A barrel of a grazer in bony armor. It never starts a fight, and it finishes every one.", 
			"colors": [Color(0.5, 0.45, 0.36), Color(0.78, 0.72, 0.6), Color(0.9, 0.7, 0.45)], 
			"shapes": [[K.ELLIPSOID, Vector3(0, 0.1, 0.0), Vector3(0.85, 0.6, 1.0), false, &"plates"], 
				[K.ELLIPSOID, Vector3(0, 0.05, 0.95), Vector3(0.38, 0.32, 0.36), false, &"hide"]], 
			"legs": [[&"sprawling_legs", Vector3(3, -0.25, 0.5), side, {"thick": Vector3(1.4, 1.3, 1.2)}], 
				[&"sprawling_legs", Vector3(3, -0.25, -0.5), side, {"thick": Vector3(1.4, 1.3, 1.2)}]], 
			"parts": [[&"scutes", Vector3(0, 3.0, 0.1), Vector3.DOWN], [&"eyes", Vector3(0, 3.0, 1.0), Vector3.DOWN]]}, 
		{"id": &"sailback", "title": "Sailback", "role": CreatureDef.Role.PREDATOR, "size": [10000.0, 2500.0, 35000.0], "tier": 3, 
			"zones": [&"highland_scrub"], "speed": 3.4, "diet": [&"meat"], "hp": 1.4, "dna": 5.0, "hunts": true, 
			"bite": [0.9, 1.2], "sense": 8.0, "cold": true, 
			"text": "A hunter with a tall sail on its back. Sluggish in the cold of dawn; at midday it's fast.", 
			"colors": [Color(0.55, 0.32, 0.22), Color(0.85, 0.65, 0.45), Color(0.95, 0.45, 0.3)], 
			"shapes": [[K.ELLIPSOID, Vector3(0, 0.0, -0.1), Vector3(0.42, 0.35, 1.0), false, &"scales"], 
				[K.ELLIPSOID, Vector3(0, 0.05, 1.0), Vector3(0.28, 0.26, 0.42), false, &"scales"], 
				[K.BOX, Vector3(0, 0.55, -0.1), Vector3(0.04, 0.45, 0.6), false, &"skin"]], 
			"legs": [[&"sprawling_legs", Vector3(3, -0.15, 0.45), side], [&"sprawling_legs", Vector3(3, -0.15, -0.55), side], 
				[&"tail", Vector3(0, 0.0, -3.0), Vector3.BACK, {"mirror": false}]], 
			"parts": [[&"eyes", Vector3(0, 3.0, 1.05), Vector3.DOWN], [&"fanged_jaw", Vector3(0, 0.0, 3.0), Vector3.FORWARD]]}, 
		{"id": &"great_millipede", "title": "Great Millipede", "role": CreatureDef.Role.PREY, "size": [60000.0, 20000.0, 200000.0], 
			"tier": 3, "zones": [&"fern_thicket"], "speed": 1.4, "diet": [&"plant", &"plankton"], "hp": 2.5, "dna": 6.0, 
			"thorns": true, "flees": false, "bite": [0.5, 1.0], 
			"text": "Enormous and gentle, on legs beyond counting. Its plates are toxic to bite.", 
			"colors": [Color(0.24, 0.18, 0.14), Color(0.5, 0.38, 0.28), Color(0.95, 0.5, 0.2)], 
			"shapes": _segments(11, 0.5, Vector3(0.36, 0.3, 0.3), &"plates"), 
			"legs": _segment_legs(11, 0.5), 
			"parts": []}, 
		{"id": &"headbutter", "title": "Headbutter", "role": CreatureDef.Role.PREDATOR, "size": [50000.0, 15000.0, 150000.0], "tier": 4, 
			"zones": [&"highland_scrub"], "speed": 2.8, "diet": [&"plant"], "hp": 2.2, "dna": 8.0, "passive": true, "herd": true, 
			"flees": false, "bite": [1.0, 1.3], 
			"text": "Heavy grazers with skulls like shields. Threaten one and the whole herd charges.", 
			"colors": [Color(0.5, 0.4, 0.34), Color(0.8, 0.7, 0.6), Color(0.9, 0.6, 0.4)], 
			"shapes": [[K.ELLIPSOID, Vector3(0, 0.15, -0.15), Vector3(0.7, 0.6, 0.85), false, &"hide"], 
				[K.ELLIPSOID, Vector3(0, 0.3, 0.4), Vector3(0.62, 0.55, 0.5), false, &"hide"], 
				[K.ELLIPSOID, Vector3(0, 0.25, 0.95), Vector3(0.32, 0.34, 0.32), false, &"plates"]], 
			"legs": [[&"upright_legs", Vector3(3, -0.15, 0.45), side, {"thick": Vector3(1.3, 1.2, 1.1)}], 
				[&"sprawling_legs", Vector3(3, -0.2, -0.5), side, {"thick": Vector3(1.3, 1.2, 1.1)}]], 
			"parts": [[&"horns", Vector3(0, 3.0, 1.0), Vector3.DOWN], [&"eyes", Vector3(0, 0.3, 3.0), Vector3.FORWARD]]}, 
		{"id": &"night_stalker", "title": "Night Stalker", "role": CreatureDef.Role.PREDATOR, "size": [15000.0, 3000.0, 80000.0], "tier": 3, 
			"zones": [&"shoreline", &"fern_thicket", &"highland_scrub", &"tar_pits"], "speed": 4.4, "diet": [&"meat"], "hp": 1.5, 
			"dna": 6.0, "hunts": true, "night": true, 
			"bite": [1.0, 1.0], "sense": 9.0, "lunge": [0.7, 0.45, 3.8, 2.5, 12.0], 
			"text": "Only ever seen at night: a lean shape, eyes shining, then the pounce.", 
			"colors": [Color(0.16, 0.16, 0.22), Color(0.32, 0.32, 0.4), Color(0.6, 0.9, 1.0)], 
			"shapes": [[K.ELLIPSOID, Vector3(0, 0.1, -0.1), Vector3(0.38, 0.36, 0.9), false, &"fur"], 
				[K.ELLIPSOID, Vector3(0, 0.18, 0.9), Vector3(0.26, 0.25, 0.36), false, &"fur"]], 
			"legs": [[&"upright_legs", Vector3(3, -0.1, 0.45), side], [&"upright_legs", Vector3(3, -0.1, -0.5), side], 
				[&"tail", Vector3(0, 0.1, -3.0), Vector3.BACK, {"mirror": false}]], 
			"parts": [[&"eyes", Vector3(0, 3.0, 0.95), Vector3.DOWN], [&"glow_patches", Vector3(0, 3.0, -0.2), Vector3.DOWN], 
				[&"fanged_jaw", Vector3(0, 0.15, 3.0), Vector3.FORWARD]]}, 
		{"id": &"gorgon", "title": "Gorgon", "role": CreatureDef.Role.PREDATOR, "size": [80000.0, 20000.0, 600000.0], "tier": 4, 
			"zones": [&"tar_pits"], "speed": 3.6, "diet": [&"meat"], "hp": 2.5, "dna": 30.0, "hunts": true, "apex": true, 
			"bite": [1.0, 1.2], "sense": 9.0, "lunge": [1.1, 0.6, 4.0, 4.0, 16.0], 
			"text": "The Tar Pits' hunter: sabre teeth and a pounce you can see coming, if you watch for it.", 
			"colors": [Color(0.42, 0.3, 0.26), Color(0.72, 0.6, 0.5), Color(0.95, 0.35, 0.25)], 
			"shapes": [[K.ELLIPSOID, Vector3(0, 0.15, -0.1), Vector3(0.5, 0.45, 1.0), false, &"hide"], 
				[K.ELLIPSOID, Vector3(0, 0.2, 0.95), Vector3(0.33, 0.32, 0.45), false, &"hide"]], 
			"legs": [[&"upright_legs", Vector3(3, -0.15, 0.5), side, {"thick": Vector3(1.3, 1.2, 1.1)}], 
				[&"upright_legs", Vector3(3, -0.15, -0.55), side, {"thick": Vector3(1.3, 1.2, 1.1)}], 
				[&"tail", Vector3(0, 0.1, -3.0), Vector3.BACK, {"mirror": false}]], 
			"parts": [[&"eyes", Vector3(0, 3.0, 1.0), Vector3.DOWN], [&"fanged_jaw", Vector3(0, 0.15, 3.0), Vector3.FORWARD], 
				[&"tusked_snout", Vector3(0, -0.1, 3.0), Vector3.FORWARD]]}, 
	]
	for i in species.size():
		var row: Dictionary = species[i]
		var c: = CreatureDef.new()
		_base(c, row.id, row.title, row.text, 20 + i)
		c.role = row.role
		c.size = row.size[0]
		c.size_min = row.size[1]
		c.size_max = row.size[2]
		c.min_tier = row.tier
		c.zones.assign(row.zones)
		c.speed = row.speed
		c.sense_radii = row.get("sense", 6.0)
		c.diet.assign(row.diet)
		c.flees = row.get("flees", row.role == CreatureDef.Role.PREY or row.get("passive", false))
		c.hunts = row.get("hunts", false)
		c.passive = row.get("passive", false)
		c.thorns = row.get("thorns", false)
		c.herd = row.get("herd", false)
		c.nocturnal = row.get("night", false)
		c.cold_blooded = row.get("cold", false)
		c.hp_mult = row.hp
		c.dna = row.dna
		c.biomass_per_size = 14400.0
		c.biomass_exponent = 1.0
		if row.has("bite"):
			c.bite_per_size = row.bite[0]
			c.bite_cooldown = row.bite[1]
		if row.has("lunge"):
			c.lunge_windup = row.lunge[0]
			c.lunge_time = row.lunge[1]
			c.lunge_speed_mult = row.lunge[2]
			c.lunge_damage_seconds = row.lunge[3]
			c.lunge_knockback = row.lunge[4]
		if row.get("apex", false):
			c.apex = true
			c.apex_size_ratio = 1.6
			c.home_zone = &"tar_pits"
		c.body_color = row.colors[0]
		c.inner_color = row.colors[1]
		c.rim_color = row.colors[2]
		c.land_body = _land_body(row.shapes, row.legs, row.parts)
		_save(c, CREATURE + "creatures/%s.tres" % row.id)


	var warm: = EventDef.new()
	_base(warm, &"warm_rock", "Warm Rock", "A sunlit rock holding the day's heat: Algae Skin ×4, healing ×3, and cold blood runs fast there.")
	warm.min_tier = 3
	warm.interval_min = 150.0
	warm.interval_max = 260.0
	warm.duration = 60.0
	warm.radius_radii = 3.5
	warm.toast = "A Warm Rock nearby: bask on it to heal and soak up the sun."
	_save(warm, CREATURE + "events/warm_rock.tres")
	var stampede: = EventDef.new()
	_base(stampede, &"stampede", "Stampede", "A herd charges along a line you can see coming. Get out of the way, or follow it for what it tramples.")
	stampede.min_tier = 3
	stampede.interval_min = 200.0
	stampede.interval_max = 360.0
	stampede.duration = 3.0
	stampede.count = 6
	stampede.damage_fraction = 0.2
	stampede.zone = &"highland_scrub"
	stampede.toast = "Stampede! Get out of its path."
	_save(stampede, CREATURE + "events/stampede.tres")
	var seep: = EventDef.new()
	_base(seep, &"tar_seep", "Tar Seep", "Tar bubbling up through the ground. Don't be standing in it when it bursts.")
	seep.min_tier = 4
	seep.interval_min = 40.0
	seep.interval_max = 90.0
	seep.duration = 4.0
	seep.radius_radii = 2.5
	seep.damage_fraction = 0.25
	seep.zone = &"tar_pits"
	seep.toast = "The tar is bubbling up! Get clear."
	_save(seep, CREATURE + "events/tar_seep.tres")




func _gen_land_awakening() -> void :
	const ADD: = StatModifierEffect.Op.ADD_PCT
	const FLAT: = StatModifierEffect.Op.FLAT
	const MULT: = StatModifierEffect.Op.MULT
	const KIND: = MutationDef.Kind
	var trust: = StatDef.new()
	_base(trust, &"trust_mult", "Trust", "How much trust each answered display earns.", 0)
	trust.base_value = 1.0
	_save(trust, CREATURE + "stats/trust_mult.tres")
	var mutations: = [

		[&"thick_skull", "Thick Skull", "A skull built for blows: your strikes hit 20% harder.", KIND.OFFENSE, 
			[_mod(&"weapon_damage_mult", ADD, 0.2)], Color(1.0, 0.55, 0.45)], 
		[&"big_heart", "Big Heart", "A heart that keeps going: 25% more health.", KIND.DEFENSE, 
			[_mod(&"max_hp_mult", ADD, 0.25)], Color(1.0, 0.45, 0.5)], 
		[&"scaled_hide", "Scaled Hide", "Overlapping scales: 15% less damage taken.", KIND.DEFENSE, 
			[_mod(&"damage_taken_mult", MULT, 0.85)], Color(0.7, 0.8, 0.55)], 
		[&"keen_nose", "Keen Nose", "You smell food from far off: 20% more of it around you.", KIND.UTILITY, 
			[_mod(&"food_spawn_rate", ADD, 0.2)], Color(0.85, 0.7, 0.55)], 
		[&"night_eyes", "Night Eyes", "Wide pupils: you see a level better at night.", KIND.UTILITY, 
			[_mod(&"night_sight", FLAT, 1.0)], Color(0.6, 0.7, 1.0)], 
		[&"long_legs", "Long Legs", "Longer bones in the legs: 12% faster.", KIND.UTILITY, 
			[_mod(&"move_speed", ADD, 0.12)], Color(0.6, 0.95, 0.85)], 
		[&"wide_senses", "Wide Senses", "You notice more of the world around you: 25% sense range.", KIND.UTILITY, 
			[_mod(&"sense_radius", ADD, 0.25)], Color(0.75, 0.9, 1.0)], 
		[&"social_brain", "Social Brain", "You read others easily: answering a display earns 35% more trust.", KIND.COLONY, 
			[_mod(&"trust_mult", ADD, 0.35)], Color(1.0, 0.65, 0.85)], 
		[&"strong_brood", "Strong Brood", "Your young grow up hardy: the brood brings home 25% more.", KIND.COLONY, 
			[_mod(&"brood_rate_mult", ADD, 0.25)], Color(1.0, 0.75, 0.6)], 
		[&"quick_clutch", "Quick Clutch", "Eggs that develop fast: they hatch 30% sooner.", KIND.COLONY, 
			[_mod(&"hatch_time_mult", MULT, 0.7)], Color(0.95, 0.9, 0.7)], 
		[&"iron_gut", "Iron Gut", "You get more out of every meal: 20% more Biomass from food.", KIND.ECONOMY, 
			[_mod(&"biomass_gain_mult", ADD, 0.2)], Color(0.65, 1.0, 0.55)], 
		[&"heavy_bones", "Heavy Bones", "Bones that grow easily: growing costs 10% less.", KIND.ECONOMY, 
			[_mod(&"grow_cost_mult", MULT, 0.9)], Color(0.9, 0.85, 0.75)], 
		[&"warm_cells", "Warm Cells", "Every cell runs a little hotter: Cellular Metabolism ×1.3.", KIND.IDLE, 
			[_mod(&"cell_metabolism_mult", MULT, 1.3)], Color(1.0, 0.8, 0.45)], 
		[&"deep_sleep", "Deep Sleep", "You rest deeply: 2 more hours of earnings while you're away.", KIND.IDLE, 
			[_mod(&"offline_cap_hours", FLAT, 2.0)], Color(0.6, 0.6, 0.95)], 
	]
	for i in mutations.size():
		var row: Array = mutations[i]
		var m: = MutationDef.new()
		_base(m, row[0], row[1], row[2], i)
		m.kind = row[3]
		m.effects.assign(row[4])
		m.color = row[5]
		_save(m, CREATURE + "mutations/%s.tres" % row[0])
	var feature: = FeatureDef.new()
	_base(feature, &"awakening", "Awakening")
	feature.reveal_when = _phase(&"tier", 4.0)
	feature.toast = "Something is changing behind your eyes. The Awakening checklist is up (top right)."
	_save(feature, CREATURE + "features/awakening.tres")

	var path: = GLOBAL + "phases/creature.tres"
	var stage: = load(path) as CreaturePhaseDef
	if stage != null and stage.exit_requirements.is_empty():
		var mass: = _phase(&"size", 50000.0)
		mass.label = "Reach 50 kg"
		var brain: = _phase(&"brain_level", 5.0)
		brain.label = "Brain level 5"
		var pack: = _phase(&"pack_out", 5.0)
		pack.label = "A pack of 5 following you"
		var fates: = _phase(&"fates", 2.0)
		fates.label = "Decide the fate of 2 species (allied or extinct)"
		var gorgon: = _lifetime(&"defeated_gorgon", 1.0)
		gorgon.label = "Defeat the Gorgon"
		stage.exit_requirements.assign([mass, brain, pack, fates, gorgon])
		stage.exit_feature = &"awakening"
		var picks: Array[ConditionDef] = []
		for grams: float in [150.0, 1000.0, 5000.0, 15000.0, 40000.0]:
			picks.append(_phase(&"size", grams))
		stage.mutation_picks.assign(picks)
		ResourceSaver.save(stage, path)
		created += 1
