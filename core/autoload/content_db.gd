extends Node


var errors: = PackedStringArray()
var _by_type: Dictionary = {}
var _sorted: Dictionary = {}
var _renames: Dictionary = {}
var _phase_dirs: Array = []


func _init() -> void :
	reload()


func reload() -> void :
	var result: = ContentScanner.scan()
	_by_type = result.by_type
	errors = result.errors
	_sorted.clear()
	_renames.clear()
	for type in _by_type:
		var defs: Array = (_by_type[type] as Dictionary).values()
		defs.sort_custom(_compare_defs)
		_sorted[type] = defs
		var renames: = {}
		for def: BaseDef in defs:
			for old_id in def.renamed_from:
				renames[old_id] = def.id
		_renames[type] = renames
	_phase_dirs.clear()
	for phase: PhaseDef in get_all(&"PhaseDef"):
		if not phase.content_dir.is_empty():
			var dir: = phase.content_dir if phase.content_dir.ends_with("/") else phase.content_dir + "/"
			_phase_dirs.append([dir, phase.id])
	_phase_dirs.sort_custom( func(a: Array, b: Array) -> bool: return String(a[0]).length() > String(b[0]).length())
	for e in errors:
		push_warning("ContentDB: " + e)


func get_def(type: StringName, id: StringName) -> BaseDef:
	var table: Dictionary = _by_type.get(type, {})
	if table.has(id):
		return table[id]
	var renamed: StringName = (_renames.get(type, {}) as Dictionary).get(id, &"")
	return table.get(renamed) if renamed != &"" else null



func get_all(type: StringName) -> Array:
	return _sorted.get(type, [])




func phase_of(def: Resource) -> StringName:
	var path: = def.resource_path
	for entry: Array in _phase_dirs:
		if path.begins_with(String(entry[0])):
			return entry[1]
	return &""




func for_phase(type: StringName, phase_id: StringName) -> Array:
	var out: Array = []
	for def: BaseDef in get_all(type):
		var stage: = phase_of(def)
		if stage == &"" or stage == phase_id:
			out.append(def)
	return out





func is_active(def: Resource, phase_id: StringName = &"") -> bool:
	var stage: = phase_of(def)
	var current: = phase_id if phase_id != &"" else GameState.current_phase
	if stage == &"" or stage == current:
		return true
	return def.has_method(&"carry_mode") and int(def.call(&"carry_mode")) == Carry.Mode.KEEP



func active(type: StringName) -> Array:
	var out: Array = []
	for def: BaseDef in get_all(type):
		if is_active(def):
			out.append(def)
	return out




func playable_phase(id: StringName) -> PhaseDef:
	if id == &"":
		return null
	var def: = get_def(&"PhaseDef", id) as PhaseDef
	if def == null or not ResourceLoader.exists(def.scene_path):
		return null
	if def.debug_only and not OS.is_debug_build():
		return null
	return def



func resolve_id(type: StringName, id: StringName) -> StringName:
	var renamed: StringName = (_renames.get(type, {}) as Dictionary).get(id, &"")
	return renamed if renamed != &"" else id


static func _compare_defs(a: BaseDef, b: BaseDef) -> bool:
	if a.sort_order != b.sort_order:
		return a.sort_order < b.sort_order
	return String(a.id) < String(b.id)
