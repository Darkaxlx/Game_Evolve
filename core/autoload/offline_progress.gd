extends Node













var _sources: Array[Object] = []


var crediting: = false


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.economy_tick.connect(_on_economy_tick)


func register_source(source: Object) -> void :
	if not _sources.has(source):
		_sources.append(source)


func unregister_source(source: Object) -> void :
	_sources.erase(source)


func collect_rates() -> Array:
	var out: Array = []
	for source in _sources:
		if is_instance_valid(source):
			out.append({"id": source.get_income_source_id(), "rates": source.get_offline_rates()})
	return out


func cap_seconds() -> float:
	return Stats.get_value(&"offline_cap_hours") * 3600.0


func apply_since(saved_at_unix: float) -> Dictionary:
	if saved_at_unix <= 0.0:
		return {}
	return apply(Time.get_unix_time_from_system() - saved_at_unix, &"load")


func apply(elapsed: float, reason: StringName) -> Dictionary:
	var report: = OfflineCalculator.compute(collect_rates(), elapsed, cap_seconds())
	var gains: Dictionary = report.gains
	for res_id in gains:
		Economy.add(res_id, float(gains[res_id]), &"offline")
	report["reason"] = reason
	EventBus.offline_progress_applied.emit(report)
	return report


func _on_economy_tick(dt: float) -> void :
	crediting = true
	for source in _sources:
		if not is_instance_valid(source) or not source.credits_online():
			continue
		var source_id: StringName = source.get_income_source_id()
		var rates: Dictionary = source.get_online_rates() if source.has_method(&"get_online_rates")\
		else source.get_offline_rates()
		for res_id in rates:
			var rate: = float(rates[res_id])
			if rate > 0.0 and is_finite(rate):
				Economy.add(res_id, rate * dt, source_id)
	crediting = false
