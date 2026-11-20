@tool
class_name Diet
extends RefCounted










const GENERALIST: = &"generalist"
const HERBIVORE: = &"herbivore"
const CARNIVORE: = &"carnivore"
const OMNIVORE: = &"omnivore"




static func from_mouths(mouth_tags: Array) -> StringName:
	var plant: = mouth_tags.has(&"plant") or mouth_tags.has(&"any")
	var meat: = mouth_tags.has(&"meat") or mouth_tags.has(&"any")
	if plant and meat:
		return OMNIVORE
	if plant:
		return HERBIVORE
	if meat:
		return CARNIVORE
	return GENERALIST



static func digests(diet: StringName, tags: Array[StringName]) -> bool:
	if diet == CARNIVORE and tags.has(&"plant"):
		return false
	if diet == HERBIVORE and (tags.has(&"meat") or tags.has(&"prey")):
		return false
	return true



static func can_engulf(diet: StringName) -> bool:
	return diet != HERBIVORE




static func mult(diet: StringName, omnivore_mult: float, mouth_tags: Array = []) -> float:
	if diet != OMNIVORE or mouth_tags.has(&"any"):
		return 1.0
	return omnivore_mult


static func label(diet: StringName) -> String:
	match diet:
		HERBIVORE:
			return "Herbivore"
		CARNIVORE:
			return "Carnivore"
		OMNIVORE:
			return "Omnivore"
	return "Generalist"



static func rule(diet: StringName, omnivore_mult: float, mouth_tags: Array = []) -> String:
	match diet:
		HERBIVORE:
			return "plants only; can't digest meat or swallow cells"
		CARNIVORE:
			return "meat and cells only; can't digest plants"
		OMNIVORE:
			var m: = mult(diet, omnivore_mult, mouth_tags)
			return "everything, at %d%% value" % roundi(m * 100.0) if m < 1.0 else "everything, at full value"
	return "anything (no mouth yet)"
