class_name AbilitySet
extends Node








var host: Node

var has: Callable

var wants: Callable

var input_enabled: = true

var enabled: = true

var _defs: Dictionary = {}
var _behaviors: Dictionary = {}
var _cooldowns: Dictionary = {}


func setup(host_node: Node, defs: Array, has_fn: Callable, wants_fn: Callable = Callable()) -> void :
	host = host_node
	has = has_fn
	wants = wants_fn
	for def: AbilityDef in defs:
		if def == null or def.behavior == null:
			continue
		var behavior: = def.behavior.new() as AbilityBehavior
		if behavior == null:
			push_warning("AbilitySet: %s's behavior doesn't extend AbilityBehavior" % def.id)
			continue
		behavior.def = def
		_defs[def.id] = def
		_behaviors[def.id] = behavior
		_cooldowns[def.id] = 0.0


func ids() -> Array:
	return _defs.keys()


func get_def(id: StringName) -> AbilityDef:
	return _defs.get(id)


func behavior(id: StringName) -> AbilityBehavior:
	return _behaviors.get(id)


func cooldown_left(id: StringName) -> float:
	return float(_cooldowns.get(id, 0.0))


func is_available(id: StringName) -> bool:
	return _defs.has(id) and has.is_valid() and (has.call(id) == true)



func try_use(id: StringName) -> bool:
	if not enabled or not is_available(id) or cooldown_left(id) > 0.0:
		return false
	var b: AbilityBehavior = _behaviors[id]
	if not b.can_activate(host) or not b.activate(host):
		return false
	var cd: = (_defs[id] as AbilityDef).cooldown_for(Stats.get_value) * b.cooldown_mult(host)
	_cooldowns[id] = cd
	GameState.set_phase_value(StringName("cooldown_max:" + String(id)), cd)
	EventBus.ability_used.emit(id)
	return true



func clear_all() -> void :
	for id in _behaviors:
		(_behaviors[id] as AbilityBehavior).clear(host)
		_cooldowns[id] = 0.0


func _process(delta: float) -> void :
	var dt: = TimeManager.sim_delta(delta)
	for id: StringName in _defs:
		_cooldowns[id] = maxf(float(_cooldowns[id]) - dt, 0.0)
		(_behaviors[id] as AbilityBehavior).process(host, dt)
		var available: = is_available(id)
		if enabled and available and cooldown_left(id) <= 0.0:
			var def: AbilityDef = _defs[id]
			var pressed: = input_enabled and def.input_action != &"" and InputMap.has_action(def.input_action)\
			and Input.is_action_just_pressed(def.input_action)
			if pressed or (wants.is_valid() and (wants.call(id) == true)):
				try_use(id)
		GameState.set_phase_value(StringName("ability:" + String(id)), 1.0 if available else 0.0)
		GameState.set_phase_value(StringName("cooldown:" + String(id)), cooldown_left(id))
