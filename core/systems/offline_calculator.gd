@tool
class_name OfflineCalculator
extends RefCounted






static func compute(sources: Array, raw_elapsed: float, cap_seconds: float) -> Dictionary:
	var elapsed: = 0.0
	if is_finite(raw_elapsed):
		elapsed = clampf(raw_elapsed, 0.0, maxf(cap_seconds, 0.0))
	var gains: = {}
	var by_source: = {}
	for s: Dictionary in sources:
		var src_id: StringName = s.get("id", &"unknown")
		var rates: Dictionary = s.get("rates", {})
		var src_gains: = {}
		for res_id in rates:
			var rate: = float(rates[res_id])
			if not is_finite(rate) or rate <= 0.0:
				continue
			var gained: = rate * elapsed
			src_gains[res_id] = gained
			gains[res_id] = float(gains.get(res_id, 0.0)) + gained
		if not src_gains.is_empty():
			by_source[src_id] = src_gains
	return {
		"raw_elapsed": raw_elapsed, 
		"elapsed": elapsed, 
		"capped": is_finite(raw_elapsed) and raw_elapsed > cap_seconds, 
		"gains": gains, 
		"by_source": by_source, 
	}
