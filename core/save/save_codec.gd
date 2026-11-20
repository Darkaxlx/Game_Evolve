@tool
class_name SaveCodec
extends RefCounted


const CURRENT_VERSION: = 2
const EXPORT_PREFIX: = "IV1:"



static func encode(data: Dictionary) -> String:
	return JSON.stringify(data, "", true, true)



static func decode(text: String) -> Dictionary:
	if text.strip_edges().is_empty():
		return {}
	var json: = JSON.new()
	if json.parse(text) != OK:
		return {}
	var data: Variant = json.data
	return data if data is Dictionary else {}



static func to_export_string(data: Dictionary) -> String:
	var text: = encode(data)
	return EXPORT_PREFIX + Marshalls.utf8_to_base64(text) + "." + text.md5_text().substr(0, 8)



static func from_export_string(s: String) -> Dictionary:
	var trimmed: = s.strip_edges()
	if not trimmed.begins_with(EXPORT_PREFIX):
		return {}
	var body: = trimmed.substr(EXPORT_PREFIX.length())
	var dot: = body.rfind(".")
	if dot <= 0:
		return {}
	var text: = Marshalls.base64_to_utf8(body.substr(0, dot))
	if text.md5_text().substr(0, 8) != body.substr(dot + 1):
		return {}
	return decode(text)



static func migrate(data: Dictionary) -> Dictionary:
	var d: = data.duplicate(true)
	var version: = int(d.get("version", 0))
	while version < CURRENT_VERSION:
		d = _migrate_step(version, d)
		version += 1
		d["version"] = version
	return d


static func _migrate_step(from_version: int, d: Dictionary) -> Dictionary:
	match from_version:
		0:

			return d
		1:



			var micro: Dictionary = d.get("micro", {})
			if micro.has("instinct"):
				micro["instinct"] = {}
			return d
	return d
