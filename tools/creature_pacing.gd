extends SceneTree









func _initialize() -> void :
	root.add_child.call_deferred(load("res://tools/pacing/creature_pacing_report.gd").new())
