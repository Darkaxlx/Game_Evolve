extends Node





const SAVE_KEY: = &"unlocks"
const CHECK_INTERVAL: = 0.25

var ctx: GameContext = RuntimeGameContext.new()
var milestones: = MilestoneTracker.new()
var _revealed: Dictionary = {}

var _new: Dictionary = {}
var _revealables: Dictionary = {}
var _check_timer: = 0.0
var _silent: = true


func _ready() -> void :
	for f: FeatureDef in ContentDB.get_all(&"FeatureDef"):
		register(f.id, f.reveal_when, f.toast, f)
	for u: UpgradeDef in ContentDB.get_all(&"UpgradeDef"):
		register(upgrade_key(u.id), u.reveal_when, "", u)
	for p: PartDef in ContentDB.get_all(&"PartDef"):
		register(StringName("part:" + String(p.id)), p.reveal_when, "", p)
	_track_stage_milestones()
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.upgrade_purchased.connect( func(_id: StringName, _level: int) -> void : check_now())
	EventBus.phase_changed.connect( func(_from: StringName, _to: StringName) -> void : _track_stage_milestones())
	SaveManager.register(SAVE_KEY, self)


func upgrade_key(id: StringName) -> StringName:
	return StringName("upgrade:" + String(id))




func register(key: StringName, condition: ConditionDef, toast: String = "", def: Resource = null) -> void :
	_revealables[key] = {"condition": condition, "toast": toast, "def": def}




func _track_stage_milestones() -> void :
	var done: = milestones.completed
	milestones = MilestoneTracker.new(ContentDB.active(&"MilestoneDef"))
	milestones.completed = done


func is_revealed(key: StringName) -> bool:
	return _revealed.has(key)



func is_new(key: StringName) -> bool:
	return _new.has(key)


func mark_seen(key: StringName) -> void :
	_new.erase(key)



func reveal(key: StringName) -> void :
	if not _revealed.has(key):
		_reveal(key, false)


func check_now() -> void :
	var silent: = _silent
	_silent = false
	for key in _revealables:
		if _revealed.has(key):
			continue
		var def: Resource = _revealables[key].def
		if def != null and not ContentDB.is_active(def):
			continue
		var condition: ConditionDef = _revealables[key].condition
		if condition == null or condition.is_met(ctx):
			_reveal(key, silent)
	for m in milestones.check(ctx):
		EventBus.milestone_completed.emit(m.id)
		if not silent:
			var reward: = m.reward_text()
			EventBus.toast_requested.emit(
				tr("Milestone: %s") % m.get_title() + ("  (%s)" % reward if not reward.is_empty() else ""))


func _process(delta: float) -> void :
	_check_timer += delta
	if _check_timer >= CHECK_INTERVAL:
		_check_timer = 0.0
		check_now()


func _reveal(key: StringName, silent: bool) -> void :
	_revealed[key] = true
	if not silent:
		_new[key] = true
	EventBus.feature_revealed.emit(key)
	var toast: String = (_revealables.get(key, {}) as Dictionary).get("toast", "")
	if not silent and not toast.is_empty():
		EventBus.toast_requested.emit(tr(toast))


func save_data() -> Dictionary:
	var keys: Array[String] = []
	for key in _revealed:
		keys.append(String(key))
	keys.sort()
	return {"revealed": keys, "milestones": milestones.to_ids()}


func load_data(d: Dictionary) -> void :
	_revealed.clear()
	_new.clear()
	for key in d.get("revealed", []):
		_revealed[StringName(str(key))] = true
	_track_stage_milestones()
	milestones.load_ids(d.get("milestones", []))
	_silent = true
