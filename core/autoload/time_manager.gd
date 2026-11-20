extends Node




const TICK: = 0.1
const GAP_THRESHOLD: = 2.0
const MAX_SIM_DELTA: = 0.1
const MAX_TICKS_PER_FRAME: = 50


var time_scale: = 1.0
var running: = false
var _acc: = 0.0
var _last_usec: = 0


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS


func start() -> void :
	running = true
	_acc = 0.0
	_last_usec = Time.get_ticks_usec()



func sim_delta(delta: float) -> float:
	return minf(delta, MAX_SIM_DELTA)


func _process(_delta: float) -> void :
	if not running:
		return
	var now: = Time.get_ticks_usec()
	var real_dt: = float(now - _last_usec) / 1000000.0
	_last_usec = now
	if real_dt > GAP_THRESHOLD:
		OfflineProgress.apply(real_dt, &"catch_up")
		return
	_acc += real_dt * time_scale
	var ticks: = 0
	while _acc >= TICK and ticks < MAX_TICKS_PER_FRAME:
		_acc -= TICK
		ticks += 1
		EventBus.economy_tick.emit(TICK)
	if ticks >= MAX_TICKS_PER_FRAME:
		_acc = 0.0
