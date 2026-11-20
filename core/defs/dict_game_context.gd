@tool
class_name DictGameContext
extends GameContext


var resources: Dictionary = {}
var lifetime: Dictionary = {}
var upgrade_levels: Dictionary = {}
var flags: Dictionary = {}
var phase_values: Dictionary = {}
var part_counts: Dictionary = {}
var part_levels: Dictionary = {}
var granted_parts: Array[StringName] = []


func get_resource(id: StringName) -> float:
	return float(resources.get(id, 0.0))


func get_lifetime(stat: StringName) -> float:
	return float(lifetime.get(stat, 0.0))


func get_upgrade_level(id: StringName) -> int:
	return int(upgrade_levels.get(id, 0))


func has_flag(flag: StringName) -> bool:
	return flags.get(flag, false) == true


func get_phase_value(key: StringName) -> float:
	return float(phase_values.get(key, 0.0))


func get_part_count(id: StringName) -> int:
	return int(part_counts.get(id, 0))


func get_part_level(id: StringName) -> int:
	return int(part_levels.get(id, 0))


func grant_resource(id: StringName, amount: float, _source: StringName) -> void :
	resources[id] = get_resource(id) + amount


func grant_part(id: StringName) -> void :
	granted_parts.append(id)
	part_counts[id] = get_part_count(id) + 1


func set_flag(flag: StringName, value: bool = true) -> void :
	flags[flag] = value
