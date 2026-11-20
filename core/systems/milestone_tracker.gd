@tool
class_name MilestoneTracker
extends RefCounted


var defs: Array[MilestoneDef] = []
var completed: Dictionary = {}


func _init(all_defs: Array = []) -> void :
	for d: MilestoneDef in all_defs:
		if d != null:
			defs.append(d)


func is_completed(id: StringName) -> bool:
	return completed.has(id)


func completed_count() -> int:
	var n: = 0
	for d in defs:
		if completed.has(d.id):
			n += 1
	return n



func check(ctx: GameContext) -> Array[MilestoneDef]:
	var done: Array[MilestoneDef] = []
	for d in defs:
		if completed.has(d.id):
			continue
		if d.condition == null or d.condition.is_met(ctx):
			completed[d.id] = true
			for reward in d.rewards:
				if reward != null:
					reward.apply_once(ctx)
			done.append(d)
	return done



func upcoming(count: int) -> Array[MilestoneDef]:
	var out: Array[MilestoneDef] = []
	for d in defs:
		if not completed.has(d.id):
			out.append(d)
			if out.size() >= count:
				break
	return out


func to_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in completed:
		ids.append(String(id))
	ids.sort()
	return ids


func load_ids(ids: Array) -> void :
	completed.clear()
	for id in ids:
		completed[StringName(str(id))] = true
