@tool
class_name Wallet
extends RefCounted


signal changed(id: StringName, amount: float, delta: float, source: StringName)

const AFFORD_EPSILON: = 1e-09

var _amounts: Dictionary = {}


func get_amount(id: StringName) -> float:
	return float(_amounts.get(id, 0.0))


func set_amount(id: StringName, amount: float) -> void :
	if not is_finite(amount):
		push_error("Wallet.set_amount: non-finite amount %s for %s" % [amount, id])
		return
	var old: = get_amount(id)
	_amounts[id] = amount
	changed.emit(id, amount, amount - old, &"set")


func add(id: StringName, amount: float, source: StringName = &"") -> void :
	if not is_finite(amount):
		push_error("Wallet.add: non-finite amount %s for %s" % [amount, id])
		return
	if amount == 0.0:
		return
	var v: = get_amount(id) + amount
	if not is_finite(v):
		v = 1e+300
	_amounts[id] = maxf(v, 0.0)
	changed.emit(id, _amounts[id], amount, source)


func can_afford(costs: Dictionary) -> bool:
	for id in costs:
		var cost: = float(costs[id])
		if get_amount(id) < cost - AFFORD_EPSILON * absf(cost):
			return false
	return true


func spend(costs: Dictionary, reason: StringName = &"") -> bool:
	if not can_afford(costs):
		return false
	for id in costs:
		var cost: = float(costs[id])
		if cost <= 0.0:
			continue
		_amounts[id] = maxf(get_amount(id) - cost, 0.0)
		changed.emit(id, _amounts[id], - cost, reason)
	return true


func to_dict() -> Dictionary:
	var out: = {}
	for id in _amounts:
		out[String(id)] = _amounts[id]
	return out


func from_dict(data: Dictionary) -> void :
	_amounts.clear()
	for key in data:
		var v: = float(data[key])
		if is_finite(v):
			_amounts[StringName(str(key))] = v
