@tool
extends McpTestSuite


func suite_name() -> String:
	return "wallet"


func test_add_and_spend() -> void :
	var w: = Wallet.new()
	w.add(&"biomass", 100.0, &"test")
	assert_true(w.can_afford({&"biomass": 100.0}))
	assert_true(w.spend({&"biomass": 60.0}))
	assert_eq(w.get_amount(&"biomass"), 40.0)
	assert_false(w.spend({&"biomass": 41.0}), "can't overspend")
	assert_eq(w.get_amount(&"biomass"), 40.0, "failed spend changes nothing")


func test_multi_resource_spend_is_all_or_nothing() -> void :
	var w: = Wallet.new()
	w.add(&"biomass", 100.0)
	w.add(&"dna", 1.0)
	assert_false(w.spend({&"biomass": 10.0, &"dna": 5.0}))
	assert_eq(w.get_amount(&"biomass"), 100.0)


func test_non_finite_is_rejected() -> void :
	var w: = Wallet.new()
	expect_script_error_containing("non-finite")
	w.add(&"biomass", INF)
	assert_eq(w.get_amount(&"biomass"), 0.0)


func test_change_signal() -> void :
	var w: = Wallet.new()
	var log: Array = []
	w.changed.connect( func(id: StringName, amount: float, delta: float, source: StringName) -> void :
		log.append([id, amount, delta, source]))
	w.add(&"biomass", 5.0, &"forage_player")
	assert_eq(log.size(), 1)
	assert_eq(log[0][3], &"forage_player")


func test_dict_round_trip() -> void :
	var w: = Wallet.new()
	w.add(&"biomass", 123.456)
	var w2: = Wallet.new()
	w2.from_dict(SaveCodec.decode(SaveCodec.encode(w.to_dict())))
	assert_eq(w2.get_amount(&"biomass"), 123.456)
