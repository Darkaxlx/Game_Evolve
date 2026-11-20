class_name AbilityBehavior
extends RefCounted




var def: AbilityDef



func can_activate(_host: Node) -> bool:
	return true



func cooldown_mult(_host: Node) -> float:
	return 1.0



func activate(_host: Node) -> bool:
	return true



func process(_host: Node, _delta: float) -> void :
	pass



func clear(_host: Node) -> void :
	pass
