@tool
class_name InstinctEstimator
extends RefCounted






const TIME_CONSTANT: = 300.0

const MIN_SAMPLE_SECONDS: = 30.0

var rate: = 0.0
var sample_seconds: = 0.0
var _pending: = 0.0



func add(amount: float) -> void :
	if is_finite(amount) and amount > 0.0:
		_pending += amount



func advance(dt: float) -> void :
	if dt <= 0.0:
		return
	var earned: = _pending
	_pending = 0.0
	sample_seconds += dt
	if sample_seconds <= TIME_CONSTANT:
		rate += (earned - rate * dt) / sample_seconds
	else:
		rate += (earned / dt - rate) * minf(dt / TIME_CONSTANT, 1.0)
	rate = maxf(rate, 0.0)



func offline_rate(efficiency: float) -> float:
	if sample_seconds < MIN_SAMPLE_SECONDS:
		return 0.0
	return rate * clampf(efficiency, 0.0, 1.0)


func to_dict() -> Dictionary:
	return {"rate": rate, "seconds": sample_seconds}


func from_dict(d: Dictionary) -> void :
	rate = maxf(float(d.get("rate", 0.0)), 0.0)
	sample_seconds = maxf(float(d.get("seconds", 0.0)), 0.0)
	_pending = 0.0
	if not is_finite(rate):
		rate = 0.0
