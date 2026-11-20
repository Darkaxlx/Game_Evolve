class_name WorldLabel
extends Node3D





var height: = 1.0
var text: = ""
var modulate: = Color.WHITE


func _ready() -> void :
	add_to_group(&"world_label")
