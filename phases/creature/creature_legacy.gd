@tool
class_name CreatureLegacy
extends RefCounted











const HUE_NAMES: = MicroLegacy.HUE_NAMES





static func compute(run: Dictionary) -> Dictionary:
	return {
		"diet": _diet(StringName(str(run.get("diet", Diet.GENERALIST)))), 
		"temperament": _temperament(int(run.get("allied", 0)), int(run.get("raided", 0))), 
		"pack": _count(int(run.get("brood", 0)), "member"), 
		"generations": _count(int(run.get("generations", 1)), "generation"), 
		"activity": _activity(run.get("lived", {}) as Dictionary, run.get("shares", {}) as Dictionary), 
		"homeland": _homeland(run.get("nest", {}) as Dictionary), 
		"hue": MicroLegacy._hue(float(run.get("hue", 0.0)), run.get("colors", []) as Array), 
	}


static func _diet(diet: StringName) -> Dictionary:
	match diet:
		Diet.HERBIVORE:
			return {"value": "herbivore", "label": "Herbivore"}
		Diet.CARNIVORE:
			return {"value": "carnivore", "label": "Carnivore"}
	return {"value": "omnivore", "label": "Omnivore"}



static func _temperament(allied: int, raided: int) -> Dictionary:
	if allied > 0 and raided == 0:
		return {"value": "social", "label": "Social"}
	if raided > 0 and allied == 0:
		return {"value": "predator", "label": "Predator"}
	return {"value": "adaptable", "label": "Adaptable"}


static func _count(n: int, noun: String) -> Dictionary:
	return {"value": n, "label": "%d %s%s" % [n, noun, "" if n == 1 else "s"]}




static func _activity(lived: Dictionary, shares: Dictionary) -> Dictionary:
	var best: = "day"
	var best_score: = -1.0
	for part in ["day", "night", "twilight"]:
		var score: = float(lived.get(part, 0.0)) / maxf(float(shares.get(part, 1.0)), 0.01)
		if score > best_score:
			best_score = score
			best = part
	match best:
		"night":
			return {"value": "nocturnal", "label": "Nocturnal"}
		"twilight":
			return {"value": "crepuscular", "label": "Crepuscular"}
	return {"value": "diurnal", "label": "Diurnal"}


static func _homeland(nest: Dictionary) -> Dictionary:
	var best: = "shoreline"
	var most: = -1.0
	for zone in nest:
		if float(nest[zone]) > most:
			most = float(nest[zone])
			best = str(zone)
	match best:
		"fern_thicket":
			return {"value": "thicket", "label": "Fern Thicket"}
		"highland_scrub", "tar_pits":
			return {"value": "highland", "label": "Highlands"}
	return {"value": "shore", "label": "Shore"}
