@tool
class_name ContentScanner
extends RefCounted



const ROOT: = "res://content/"



static func scan(root: String = ROOT) -> Dictionary:
	var result: = {"by_type": {}, "errors": PackedStringArray(), "count": 0}
	_scan_dir(root if root.ends_with("/") else root + "/", result)
	return result


static func type_of(def: BaseDef) -> StringName:
	var script: Script = def.get_script()
	return script.get_global_name() if script != null else &""


static func _scan_dir(path: String, result: Dictionary) -> void :
	var entries: Array = Array(ResourceLoader.list_directory(path))
	entries.sort()
	for entry: String in entries:
		if entry.ends_with("/"):
			_scan_dir(path + entry, result)
		elif entry.ends_with(".tres") or entry.ends_with(".res"):
			var res: = ResourceLoader.load(path + entry)
			if res is BaseDef:
				_index(res as BaseDef, path + entry, result)




static func types_of(def: BaseDef) -> Array[StringName]:
	var types: Array[StringName] = []
	var script: Script = def.get_script()
	while script != null:
		var type_name: = script.get_global_name()
		if type_name == &"BaseDef":
			break
		if type_name != &"":
			types.append(type_name)
		script = script.get_base_script()
	return types


static func _index(def: BaseDef, path: String, result: Dictionary) -> void :
	var errors: PackedStringArray = result.errors
	if def.id == &"":
		errors.append("%s has an empty id" % path)
		return
	var by_type: Dictionary = result.by_type
	for type in types_of(def):
		if not by_type.has(type):
			by_type[type] = {}
		var table: Dictionary = by_type[type]
		if table.has(def.id):
			errors.append("Duplicate %s id '%s' in %s" % [type, def.id, path])
			return
		table[def.id] = def
	result.count = int(result.count) + 1
