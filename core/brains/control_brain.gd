class_name ControlBrain
extends Brain





var player: PlayerBrain
var instinct: InstinctBrain

var auto_forced: = false

var held: = false
var driver: StringName = &"player"
var _editor_open: = false


func _init() -> void :
	player = PlayerBrain.new()
	instinct = InstinctBrain.new()


func _ready() -> void :
	add_child(player)
	add_child(instinct)
	EventBus.editor_toggled.connect( func(open: bool) -> void : _editor_open = open)
	EventBus.auto_toggle_requested.connect( func() -> void :
		if instinct_owned():
			auto_forced = not auto_forced)


func instinct_owned() -> bool:
	return Upgrades.get_level(&"instinct_core") > 0


func get_move_intent(body: Organism, delta: float) -> Vector2:
	var intent: = player.get_move_intent(body, delta)
	if intent != Vector2.ZERO or player.is_steering() or not player.enabled:
		_set_driver(&"player")
		return intent
	if not held and instinct_owned() and _instinct_should_drive():
		_set_driver(&"instinct")
		return instinct.get_move_intent(body, delta)
	_set_driver(&"player")

	return player.settle_intent(body)


func wants_ability(ability_id: StringName) -> bool:
	return driver == &"instinct" and instinct.wants_ability(ability_id)


func _instinct_should_drive() -> bool:
	if auto_forced or _editor_open:
		return true
	var delay: = Settings.autopilot_delay
	return delay > 0.0 and player.seconds_since_input() >= delay


func _set_driver(who: StringName) -> void :
	if driver != who:
		driver = who
		EventBus.control_changed.emit(who)
