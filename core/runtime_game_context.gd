class_name RuntimeGameContext
extends GameContext



func get_resource(id: StringName) -> float:
	return Economy.get_amount(id)


func get_lifetime(stat: StringName) -> float:
	return GameState.get_lifetime(stat)


func get_upgrade_level(id: StringName) -> int:
	return Upgrades.get_level(id)


func has_flag(flag: StringName) -> bool:
	return GameState.has_flag(flag)


func get_phase_value(key: StringName) -> float:
	return GameState.get_phase_value(key)


func get_part_count(id: StringName) -> int:
	return Evolution.loadout.count_placed(id)


func get_part_level(id: StringName) -> int:
	return Evolution.loadout.level_of(id)


func grant_resource(id: StringName, amount: float, source: StringName) -> void :
	Economy.add(id, amount, source)


func grant_part(id: StringName) -> void :
	Evolution.grant(id)


func set_flag(flag: StringName, value: bool = true) -> void :
	GameState.set_flag(flag, value)
