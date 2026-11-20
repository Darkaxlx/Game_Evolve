extends Node



const SAVE_KEY: = &"economy"
const DISPLAY_RATE_WINDOW: = 10


const NOT_PURCHASES: Array[StringName] = [&"rupture", &"phase_archive", &"heritage"]

const UNSTEADY: Array[StringName] = [&"absorb", &"debug", &"reward", &"rupture_orb", &"offline", &"set"]

var wallet: = Wallet.new()

var gain_mult: = 1.0

var free_purchases: = false
var _display_rates: Dictionary = {}
var _steady_rates: Dictionary = {}


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	wallet.changed.connect(_on_wallet_changed)
	EventBus.economy_tick.connect(_on_economy_tick)
	SaveManager.register(SAVE_KEY, self)


func get_amount(id: StringName) -> float:
	return wallet.get_amount(id)



func add(id: StringName, amount: float, source: StringName = &"") -> void :
	if amount > 0.0 and gain_mult != 1.0 and source != &"debug":
		amount *= gain_mult
	wallet.add(id, amount, source)


func can_afford(costs: Dictionary) -> bool:
	return free_purchases or wallet.can_afford(costs)


func spend(costs: Dictionary, reason: StringName = &"") -> bool:
	if free_purchases and not NOT_PURCHASES.has(reason):
		return true
	return wallet.spend(costs, reason)



func get_rate(id: StringName) -> float:
	var avg: RollingAverage = _display_rates.get(id)
	return avg.rate() if avg != null else 0.0




func get_steady_rate(id: StringName) -> float:
	var avg: RollingAverage = _steady_rates.get(id)
	return avg.rate() if avg != null else 0.0


func _on_wallet_changed(id: StringName, amount: float, delta: float, source: StringName) -> void :
	if delta > 0.0 and source != &"set":
		GameState.add_lifetime(StringName(String(id) + "_earned"), delta)
		if source != &"offline":
			_rate_for(id).add(delta)
		if not UNSTEADY.has(source):
			_steady_for(id).add(delta)
	EventBus.resource_changed.emit(id, amount, delta, source)


func _on_economy_tick(dt: float) -> void :
	for avg: RollingAverage in _display_rates.values():
		avg.advance(dt)
	for avg: RollingAverage in _steady_rates.values():
		avg.advance(dt)


func _rate_for(id: StringName) -> RollingAverage:
	var avg: RollingAverage = _display_rates.get(id)
	if avg == null:
		avg = RollingAverage.new(DISPLAY_RATE_WINDOW)
		_display_rates[id] = avg
	return avg


func _steady_for(id: StringName) -> RollingAverage:
	var avg: RollingAverage = _steady_rates.get(id)
	if avg == null:
		avg = RollingAverage.new(DISPLAY_RATE_WINDOW)
		_steady_rates[id] = avg
	return avg


func save_data() -> Dictionary:
	return {"amounts": wallet.to_dict()}


func load_data(d: Dictionary) -> void :
	wallet.from_dict(d.get("amounts", {}))
	for avg: RollingAverage in _display_rates.values():
		avg.reset()
	for avg: RollingAverage in _steady_rates.values():
		avg.reset()
	for id in wallet.to_dict():
		EventBus.resource_changed.emit(StringName(id), wallet.get_amount(StringName(id)), 0.0, &"load")
