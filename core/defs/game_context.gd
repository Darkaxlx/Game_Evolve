@tool
class_name GameContext
extends RefCounted




func get_resource(_id: StringName) -> float:
	return 0.0


func get_lifetime(_stat: StringName) -> float:
	return 0.0


func get_upgrade_level(_id: StringName) -> int:
	return 0


func has_flag(_flag: StringName) -> bool:
	return false



func get_phase_value(_key: StringName) -> float:
	return 0.0



func get_part_count(_id: StringName) -> int:
	return 0



func get_part_level(_id: StringName) -> int:
	return 0


func grant_resource(_id: StringName, _amount: float, _source: StringName) -> void :
	pass



func grant_part(_id: StringName) -> void :
	pass


func set_flag(_flag: StringName, _value: bool = true) -> void :
	pass
