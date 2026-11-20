@tool
class_name PartLoadout
extends RefCounted





const LAYOUT_IDS: Array[StringName] = [&"active", &"idle"]

var levels: Dictionary = {}
var layouts: Dictionary = {&"active": {}, &"idle": {}}
var layout_names: Dictionary = {&"active": "Active", &"idle": "Idle"}
var equipped: StringName = &"active"

var hue: = 0.0


var body: = BodyPlan.default_player()


func is_unlocked(id: StringName) -> bool:
	return int(levels.get(id, 0)) > 0


func level_of(id: StringName) -> int:
	return int(levels.get(id, 0))


func unlock(id: StringName) -> void :
	if not is_unlocked(id):
		levels[id] = 1


func set_level(id: StringName, level: int) -> void :
	levels[id] = maxi(level, 0)


func placed() -> Dictionary:
	return layouts[equipped]


func part_at(socket: StringName) -> StringName:
	return placed().get(socket, &"")




func place(socket: StringName, part: PartDef, available: Array) -> bool:
	if part == null or not is_unlocked(part.id) or not available.has(socket):
		return false
	if not part.fits(tag_of(socket)):
		return false
	placed()[socket] = part.id
	return true


func remove(socket: StringName) -> void :
	placed().erase(socket)



func first_free_socket(part: PartDef, available: Array) -> StringName:
	for socket: StringName in available:
		if not placed().has(socket) and part.fits(tag_of(socket)):
			return socket
	return &""


func tag_of(socket: StringName) -> StringName:
	return BodySockets.tag(body, socket)





func enforce_fits(resolve: Callable) -> Array[StringName]:
	var removed: Array[StringName] = []
	for layout_id: StringName in LAYOUT_IDS:
		var layout: Dictionary = layouts[layout_id]
		for socket: StringName in layout.keys():
			var part: PartDef = resolve.call(layout[socket])
			if part != null and not part.fits(tag_of(socket)):
				layout.erase(socket)
				if not removed.has(part.id):
					removed.append(part.id)
	return removed



func effective(available: Array) -> Dictionary:
	var out: = {}
	var current: = placed()
	for socket in current:
		if available.has(socket):
			out[socket] = current[socket]
	return out



func copies(available: Array) -> Dictionary:
	var out: = {}
	var current: = effective(available)
	for socket in current:
		var id: StringName = current[socket]
		out[id] = int(out.get(id, 0)) + 1
	return out


func count_placed(id: StringName, available: Array = []) -> int:
	var n: = 0
	var current: = placed()
	for socket in current:
		if current[socket] == id and (available.is_empty() or available.has(socket)):
			n += 1
	return n


func other_layout() -> StringName:
	return &"idle" if equipped == &"active" else &"active"



func swap() -> StringName:
	equipped = other_layout()
	return equipped


func copy_to_other() -> void :
	layouts[other_layout()] = placed().duplicate()


func to_dict() -> Dictionary:
	var out_levels: = {}
	for id in levels:
		out_levels[String(id)] = levels[id]
	var out_layouts: = {}
	for layout_id: StringName in LAYOUT_IDS:
		var sockets: = {}
		var layout: Dictionary = layouts[layout_id]
		for socket in layout:
			sockets[String(socket)] = String(layout[socket])
		out_layouts[String(layout_id)] = {"name": layout_names[layout_id], "placed": sockets}
	return {"levels": out_levels, "layouts": out_layouts, "equipped": String(equipped), "hue": hue, 
		"body": body.to_dict()}



func from_dict(d: Dictionary) -> void :
	levels.clear()
	var raw_levels: Dictionary = d.get("levels", {})
	for key in raw_levels:
		levels[StringName(str(key))] = int(raw_levels[key])
	var raw_layouts: Dictionary = d.get("layouts", {})
	for layout_id: StringName in LAYOUT_IDS:
		var entry: Dictionary = raw_layouts.get(String(layout_id), {})
		layout_names[layout_id] = str(entry.get("name", String(layout_id).capitalize()))
		var sockets: = {}
		var raw_placed: Dictionary = entry.get("placed", {})
		for socket in raw_placed:
			sockets[StringName(str(socket))] = StringName(str(raw_placed[socket]))
		layouts[layout_id] = sockets
	var eq: = StringName(str(d.get("equipped", "active")))
	equipped = eq if LAYOUT_IDS.has(eq) else &"active"
	hue = float(d.get("hue", 0.0))
	var raw_body: Variant = d.get("body")
	body = BodyPlan.from_dict(raw_body) if raw_body is Dictionary else BodyPlan.default_player()
	BodySculpt.settle(body)
