class_name Brain
extends Node





func get_move_intent(_body: Organism, _delta: float) -> Vector2:
	return Vector2.ZERO


func wants_ability(_ability_id: StringName) -> bool:
	return false
