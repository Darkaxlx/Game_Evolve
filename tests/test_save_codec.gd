@tool
extends McpTestSuite


func suite_name() -> String:
	return "save_codec"


func _sample() -> Dictionary:
	return {
		"version": SaveCodec.CURRENT_VERSION, 
		"saved_at": 1760540000.123456, 
		"economy": {"amounts": {"biomass": 45612.712345678905, "dna": 312.0}}, 
		"upgrades": {"levels": {"metabolism": 22}}, 
		"mystery_future_section": {"keep": true}, 
	}


func test_round_trip_keeps_full_precision() -> void :
	var data: = _sample()
	var back: = SaveCodec.decode(SaveCodec.encode(data))
	assert_eq(float(back.economy.amounts.biomass), 45612.712345678905)
	assert_eq(float(back.saved_at), 1760540000.123456)


func test_levels_come_back_as_numbers() -> void :
	var back: = SaveCodec.decode(SaveCodec.encode(_sample()))
	assert_eq(int(back.upgrades.levels.metabolism), 22)


func test_unknown_sections_survive() -> void :
	var back: = SaveCodec.decode(SaveCodec.encode(_sample()))
	assert_has_key(back, "mystery_future_section")


func test_invalid_text_decodes_to_empty() -> void :
	assert_true(SaveCodec.decode("").is_empty())
	assert_true(SaveCodec.decode("{not json").is_empty())
	assert_true(SaveCodec.decode("[1, 2, 3]").is_empty(), "top level must be an object")


func test_export_string_round_trip() -> void :
	var s: = SaveCodec.to_export_string(_sample())
	assert_true(s.begins_with(SaveCodec.EXPORT_PREFIX))
	var back: = SaveCodec.from_export_string(s)
	assert_eq(int(back.upgrades.levels.metabolism), 22)


func test_tampered_export_string_is_rejected() -> void :
	var s: = SaveCodec.to_export_string(_sample())
	var tampered: = s.substr(0, 10) + ("A" if s[10] != "A" else "B") + s.substr(11)
	assert_true(SaveCodec.from_export_string(tampered).is_empty())
	assert_true(SaveCodec.from_export_string("garbage").is_empty())


func test_migrate_unversioned_to_current() -> void :
	var migrated: = SaveCodec.migrate({"economy": {}})
	assert_eq(int(migrated.version), SaveCodec.CURRENT_VERSION)


func test_migrate_does_not_mutate_input() -> void :
	var original: = {"economy": {}}
	SaveCodec.migrate(original)
	assert_false(original.has("version"))


func test_v1_to_v2_resets_learned_instinct_rate() -> void :
	var v1: = {"version": 1, "micro": {"growth_level": 91, "colony": 12, 
		"instinct": {"rate": 616202906.89, "seconds": 1622.9}}}
	var migrated: = SaveCodec.migrate(v1)
	assert_eq(int(migrated.version), 2)
	assert_true((migrated.micro.instinct as Dictionary).is_empty(), "the old economy's rate is relearned")
	assert_eq(int(migrated.micro.growth_level), 91, "progress itself is kept")
	assert_eq(int(migrated.micro.colony), 12)


func test_v1_to_v2_without_micro_section() -> void :
	var migrated: = SaveCodec.migrate({"version": 1, "economy": {}})
	assert_eq(int(migrated.version), 2)
	assert_false(migrated.has("micro"))
