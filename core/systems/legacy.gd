@tool
class_name Legacy
extends RefCounted









static func merge(legacy: Dictionary, traits: Dictionary, phase_id: StringName) -> Dictionary:
	var out: = legacy.duplicate(true)
	var order: = 0
	for id in traits:
		var t: Dictionary = traits[id] if traits[id] is Dictionary else {"value": traits[id]}
		var v: Variant = t.get("value")
		out[String(id)] = {"value": v, "label": str(t.get("label", v)), "phase": String(phase_id), "order": order}
		order += 1
	return out


static func value(legacy: Dictionary, trait_id: StringName, default: Variant = null) -> Variant:
	var t: Variant = legacy.get(String(trait_id))
	return (t as Dictionary).get("value", default) if t is Dictionary else default


static func label(legacy: Dictionary, trait_id: StringName) -> String:
	var t: Variant = legacy.get(String(trait_id))
	return str((t as Dictionary).get("label", "")) if t is Dictionary else ""



static func from_phase(legacy: Dictionary, phase_id: StringName) -> Array[String]:
	var out: Array[String] = []
	for id in legacy:
		var t: Variant = legacy[id]
		if t is Dictionary and str((t as Dictionary).get("phase", "")) == String(phase_id):
			out.append(String(id))
	out.sort_custom( func(a: String, b: String) -> bool:
		return int((legacy[a] as Dictionary).get("order", 0)) < int((legacy[b] as Dictionary).get("order", 0)))
	return out
