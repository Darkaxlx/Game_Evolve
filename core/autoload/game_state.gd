extends Node




const SAVE_KEY: = &"game"

var current_phase: StringName = &"micro":
	set(value):
		current_phase = value
		BaseDef.stage = value
var flags: Dictionary = {}
var lifetime: Dictionary = {}
var legacy: Dictionary = {}
var phase_archive: Dictionary = {}

var pacing: Dictionary = {}

var run_id: = ""


var heritage: Dictionary = {}


var session_started: = false
var _phase_values: Dictionary = {}
var _pacing_log: PacingLog
var _editor_open: = false


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveManager.register(SAVE_KEY, self)
	EventBus.resource_changed.connect(_on_resource_changed)
	EventBus.tier_reached.connect( func(tier: int) -> void :
		pacing_log().enter_tier(tier, Time.get_unix_time_from_system()))
	EventBus.offline_progress_applied.connect( func(report: Dictionary) -> void :
		pacing_log().add_offline(float(report.get("elapsed", 0.0))))
	EventBus.editor_toggled.connect( func(open: bool) -> void : _editor_open = open)
	EventBus.food_eaten.connect( func(_id: StringName, _amount: float) -> void : _count("food_eaten"))
	EventBus.creature_engulfed.connect( func(_id: StringName, _b: float, _d: float) -> void : _count("engulfs"))
	EventBus.creature_killed.connect( func(_id: StringName) -> void : _count("kills"))
	EventBus.player_ruptured.connect( func(_lost: float) -> void : _count("ruptures"))
	EventBus.mutagen_collected.connect( func(_dna: float) -> void : _count("mutagens"))
	EventBus.game_started.connect( func() -> void : session_started = true)


func _process(delta: float) -> void :
	add_lifetime(&"playtime_s", delta)
	var tier: = _pacing_tier()
	var kind: = "editor" if _editor_open else ("auto" if get_phase_value(&"instinct_driving") > 0.5 else "player")
	pacing_log().add_seconds(tier, kind, delta)


func add_lifetime(stat: StringName, amount: float) -> void :
	lifetime[stat] = get_lifetime(stat) + amount



func max_lifetime(stat: StringName, value: float) -> void :
	if value > get_lifetime(stat):
		lifetime[stat] = value


func get_lifetime(stat: StringName) -> float:
	return float(lifetime.get(stat, 0.0))


func set_phase_value(key: StringName, value: float) -> void :
	_phase_values[key] = value


func get_phase_value(key: StringName) -> float:
	return float(_phase_values.get(key, 0.0))



func get_phase_value_or(key: StringName, fallback: float) -> float:
	return float(_phase_values.get(key, fallback))


func has_flag(flag: StringName) -> bool:
	return flags.get(flag, false) == true


func set_flag(flag: StringName, value: bool = true) -> void :
	flags[flag] = value






func complete_phase(phase_id: StringName, traits: Dictionary, summary: Dictionary) -> void :
	legacy = Legacy.merge(legacy, traits, phase_id)
	var pace: = pacing_log()
	if not pace.data.has("completed_play"):
		pace.data["completed_play"] = pace.play_seconds()
		pace.data["completed_offline"] = pace.offline_seconds()
	var key: = String(phase_id)
	var entry: Dictionary = phase_archive.get(key, {})
	entry["completions"] = int(entry.get("completions", 0)) + 1
	if not entry.has("first_completed_at"):
		entry["first_completed_at"] = Time.get_unix_time_from_system()
	entry["summary"] = summary
	phase_archive[key] = entry
	set_flag(StringName("completed:" + key))
	EventBus.phase_completed.emit(phase_id)


func is_phase_completed(phase_id: StringName) -> bool:
	return has_flag(StringName("completed:" + String(phase_id)))




func advance_phase(to_id: StringName, archived: Dictionary = {}) -> void :
	var from: = current_phase
	var entry: Dictionary = phase_archive.get(String(from), {})
	for key in archived:
		entry[key] = archived[key]
	phase_archive[String(from)] = entry
	current_phase = to_id
	_phase_values.clear()
	_pacing_log = null
	apply_heritage()
	EventBus.phase_changed.emit(from, to_id)




func return_to_phase(id: StringName) -> void :
	var from: = current_phase
	current_phase = id
	_phase_values.clear()
	_pacing_log = null
	apply_heritage()
	EventBus.phase_changed.emit(from, id)




func set_heritage(to_id: StringName, from_id: StringName, snapshot: Dictionary, stage: Dictionary) -> void :
	heritage[String(to_id)] = {"from": String(from_id), "mods": snapshot.get("mods", []), 
		"rows": snapshot.get("rows", []), "stage": stage}
	apply_heritage()


func heritage_of(stage_id: StringName) -> Dictionary:
	return heritage.get(String(stage_id), {})



func apply_heritage() -> void :
	for key in heritage:
		if StringName(key) != current_phase:
			Stats.remove_source(StringName("heritage:" + String(key)))
	var entry: = heritage_of(current_phase)
	var source: = StringName("heritage:" + String(current_phase))
	if entry.is_empty():
		Stats.remove_source(source)
	else:
		Stats.set_source(source, Heritage.mods_from_save(entry.get("mods", [])))





func pacing_log() -> PacingLog:
	if _pacing_log == null:
		var key: = String(current_phase)
		if not pacing.has(key):
			pacing[key] = {}
		_pacing_log = PacingLog.new(pacing[key])
	return _pacing_log




func _pacing_tier() -> int:
	var tier: = int(get_phase_value(&"tier"))
	if tier >= 1 and not pacing_log().has_tier(tier):
		pacing_log().enter_tier(tier, Time.get_unix_time_from_system(), tier > 1)
	return tier


func _on_resource_changed(id: StringName, _amount: float, delta: float, source: StringName) -> void :
	if delta == 0.0 or source == &"set" or source == &"load":
		return
	if delta > 0.0:
		pacing_log().add_income(_pacing_tier(), id, source, delta)
	else:
		pacing_log().add_spend(_pacing_tier(), id, source, - delta)


func _count(counter: String) -> void :
	pacing_log().add_count(_pacing_tier(), counter)


func save_data() -> Dictionary:
	return {
		"phase": String(current_phase), 
		"flags": flags.duplicate(), 
		"lifetime": lifetime.duplicate(), 
		"legacy": legacy.duplicate(true), 
		"phase_archive": phase_archive.duplicate(true), 
		"pacing": pacing.duplicate(true), 
		"run": run_id, 
		"heritage": heritage.duplicate(true), 
	}


func load_data(d: Dictionary) -> void :
	current_phase = StringName(str(d.get("phase", "micro")))
	flags = _string_name_keys(d.get("flags", {}))
	lifetime = {}
	var raw_lifetime: Dictionary = d.get("lifetime", {})
	for key in raw_lifetime:
		lifetime[StringName(str(key))] = float(raw_lifetime[key])
	legacy = (d.get("legacy", {}) as Dictionary).duplicate(true)
	phase_archive = (d.get("phase_archive", {}) as Dictionary).duplicate(true)
	pacing = (d.get("pacing", {}) as Dictionary).duplicate(true)
	run_id = str(d.get("run", ""))
	if run_id.length() != 16:
		run_id = AnalyticsPayload.random_id(8)
	heritage = (d.get("heritage", {}) as Dictionary).duplicate(true)
	_pacing_log = null
	_phase_values.clear()
	apply_heritage()


static func _string_name_keys(raw: Dictionary) -> Dictionary:
	var out: = {}
	for key in raw:
		out[StringName(str(key))] = raw[key]
	return out
