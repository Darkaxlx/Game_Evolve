extends Node


var block: = StatBlock.new()


func _ready() -> void :
	for def: StatDef in ContentDB.get_all(&"StatDef"):
		block.set_base(def.id, def.base_value)
	block.stat_changed.connect(_on_stat_changed)


func get_value(stat: StringName) -> float:
	return block.get_value(stat)


func set_source(source: StringName, mods: Array) -> void :
	block.set_source(source, mods)


func remove_source(source: StringName) -> void :
	block.remove_source(source)


func _on_stat_changed(stat: StringName, value: float) -> void :
	EventBus.stat_changed.emit(stat, value)
