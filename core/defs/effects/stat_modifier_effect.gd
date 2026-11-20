@tool
class_name StatModifierEffect
extends EffectDef


enum Op{FLAT, ADD_PCT, MULT}

@export var stat: StringName
@export var op: Op = Op.ADD_PCT

@export var value: float = 0.1


func total_for_level(level: int) -> float:
	if op == Op.MULT:
		return pow(value, maxi(level, 0))
	return value * maxi(level, 0)


func get_stat_modifiers(level: int) -> Array[Dictionary]:
	if level <= 0:
		return []
	return [{"stat": stat, "op": op, "value": total_for_level(level)}]


func format_total(level: int) -> String:
	var total: = total_for_level(level)
	match op:
		Op.ADD_PCT:
			return "%+d%%" % roundi(total * 100.0)
		Op.MULT:
			return "×%.2f" % total
		_:
			if _stat_display() == StatDef.Display.PERCENT:
				return "%+d%%" % roundi(total * 100.0)
			return ("+" if total >= 0.0 else "") + NumberFormatter.format(total)




func _stat_display() -> int:
	var tree: = Engine.get_main_loop() as SceneTree
	var content: Node = tree.root.get_node_or_null(^"ContentDB") if tree != null else null
	var def: StatDef = content.call(&"get_def", &"StatDef", stat) as StatDef if content != null else null
	return def.display if def != null else StatDef.Display.NUMBER
