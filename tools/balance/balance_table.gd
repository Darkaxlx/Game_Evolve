@tool
class_name BalanceTable
extends RefCounted












const DEFAULT_PATH: = "res://tools/balance/balance.cfg"
const CONTENT_ROOT: = "res://content/"



static func load_table(path: String = DEFAULT_PATH) -> Dictionary:
	var cfg: = ConfigFile.new()
	if cfg.load(path) != OK:
		return {}
	var out: = {}
	for section in cfg.get_sections():
		var fields: = {}
		for key in cfg.get_section_keys(section):
			fields[key] = cfg.get_value(section, key)
		out[section] = fields
	return out


static func resource_path(section: String) -> String:
	return CONTENT_ROOT + section + ".tres"




static func set_field(res: Resource, key_path: String, value: Variant) -> String:
	var steps: = key_path.split("/")
	var target: Variant = res
	for i in steps.size() - 1:
		target = _step(target, steps[i])
		if target == null:
			return "no '%s' in %s" % [steps[i], key_path]
	var last: = steps[steps.size() - 1]
	if target is Array:
		var arr: Array = target
		var index: = last.to_int()
		if index < 0 or index >= arr.size():
			return "index %d out of range in %s" % [index, key_path]
		arr[index] = value
		return ""
	if target is Object:
		var obj: Object = target
		if not last in obj:
			return "no field '%s' in %s" % [last, key_path]
		var current: Variant = obj.get(last)
		obj.set(last, _coerce(value, current))
		return ""
	return "can't set %s" % key_path


static func get_field(res: Resource, key_path: String) -> Variant:
	var target: Variant = res
	for step in key_path.split("/"):
		target = _step(target, step)
		if target == null:
			return null
	return target



static func apply_fields(res: Resource, fields: Dictionary) -> PackedStringArray:
	var errors: PackedStringArray = []
	for key in fields:
		var err: = set_field(res, str(key), fields[key])
		if not err.is_empty():
			errors.append(err)
	return errors


static func _step(target: Variant, step: String) -> Variant:
	if target is Array:
		var arr: Array = target
		var index: = step.to_int()
		return arr[index] if index >= 0 and index < arr.size() else null
	if target is Object:
		var obj: Object = target
		return obj.get(step) if step in obj else null
	return null



static func _coerce(value: Variant, current: Variant) -> Variant:
	match typeof(current):
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return float(value)
		TYPE_STRING_NAME:
			return StringName(str(value))
		TYPE_BOOL:
			return bool(value)
	return value
