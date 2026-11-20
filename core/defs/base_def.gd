@tool
class_name BaseDef
extends Resource







@export var id: StringName

@export var renamed_from: Array[StringName] = []
@export var title: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D

@export var sort_order: int = 0


@export var stage_descriptions: Dictionary[StringName, String] = {}


@export var stage_titles: Dictionary[StringName, String] = {}



static var stage: StringName = &""


func get_title() -> String:
	var text: String = stage_titles.get(stage, title)
	return tr(text) if not text.is_empty() else String(id)


func get_description() -> String:
	var text: String = stage_descriptions.get(stage, description)
	return tr(text) if not text.is_empty() else ""
