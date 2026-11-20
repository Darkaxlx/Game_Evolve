@tool
class_name MicroLegacy
extends RefCounted












const PREDATORY_SHARE: = 0.45
const PEACEFUL_SHARE: = 0.15

const PREDATORY_HUNTS_PER_MEAL: = 0.06
const PEACEFUL_HUNTS_PER_MEAL: = 0.015
const HUE_NAMES: = ["Red", "Orange", "Gold", "Lime", "Green", "Jade", "Teal", "Cyan", "Azure", "Blue", 
	"Violet", "Magenta", "Rose"]





static func compute(run: Dictionary) -> Dictionary:
	var school: = int(run.get("school", -1))
	return {
		"diet": _diet(str(run.get("diet", "Generalist"))), 
		"temperament": _temperament(float(run.get("hunted", 0.0)), float(run.get("grazed", 0.0)), 
			float(run.get("hunts", 0.0)), float(run.get("meals", 0.0))), 
		"locomotion": _locomotion(int(run.get("flagellum", 0)), int(run.get("cilia", 0)), int(run.get("tail_fin", 0)), 
			maxi(int(run.get("pectoral_fin", 0)), int(run.get("lobe_fin", 0)))), 
		"colony_bond": _school(school) if school >= 0 else _colony(int(run.get("colony", 0))), 
		"hue": _hue(float(run.get("hue", 0.0)), run.get("colors", []) as Array), 
	}


static func _diet(label: String) -> Dictionary:
	match label:
		"Herbivore":
			return {"value": "herbivore", "label": "Herbivore"}
		"Carnivore":
			return {"value": "carnivore", "label": "Carnivore"}
	return {"value": "omnivore", "label": "Omnivore"}


static func _temperament(hunted: float, grazed: float, hunts: float, meals: float) -> Dictionary:
	var predatory: = false
	var peaceful: = false
	if hunted + grazed > 0.0:
		var share: = hunted / (hunted + grazed)
		predatory = share >= PREDATORY_SHARE
		peaceful = share <= PEACEFUL_SHARE
	else:
		var ratio: = hunts / maxf(meals, 1.0)
		predatory = ratio >= PREDATORY_HUNTS_PER_MEAL
		peaceful = ratio <= PEACEFUL_HUNTS_PER_MEAL
	if predatory:
		return {"value": "predatory", "label": "Predatory"}
	if peaceful:
		return {"value": "peaceful", "label": "Peaceful"}
	return {"value": "balanced", "label": "Balanced"}




static func _locomotion(flagellum: int, cilia: int, tail_fin: int = 0, side_fins: int = 0) -> Dictionary:
	var swift: = maxi(flagellum, tail_fin)
	var agile: = maxi(cilia, side_fins)
	if swift <= 0 and agile <= 0:
		return {"value": "drifter", "label": "Drifter"}
	if agile > swift:
		return {"value": "agile", "label": "Agile (Fins)" if side_fins > cilia else "Agile (Cilia)"}
	return {"value": "swift", "label": "Swift (Tail Fin)" if tail_fin >= flagellum and tail_fin > 0 else "Swift (Flagellum)"}


static func _colony(count: int) -> Dictionary:
	return {"value": count, "label": "%d daughter cell%s" % [count, "" if count == 1 else "s"]}


static func _school(fry: int) -> Dictionary:
	return {"value": fry, "label": "A school of %d" % fry}


static func _hue(shift: float, colors: Array) -> Dictionary:
	var html: Array[String] = []
	for c in colors:
		if c is Color:
			html.append((c as Color).to_html(false))
	var name: = "Teal"
	if colors.size() > 1 and colors[1] is Color:
		var h: = (colors[1] as Color).h
		name = HUE_NAMES[int(round(h * HUE_NAMES.size())) % HUE_NAMES.size()]
	return {"value": {"shift": shift, "colors": html}, "label": name}
