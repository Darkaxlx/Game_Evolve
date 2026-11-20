@tool
class_name PacingLog
extends RefCounted












var data: Dictionary


func _init(d: Dictionary = {}) -> void :
	data = d


func play_seconds() -> float:
	return float(data.get("play_s", 0.0))


func offline_seconds() -> float:
	return float(data.get("offline_s", 0.0))


func tiers() -> Dictionary:
	if not data.has("tiers"):
		data["tiers"] = {}
	return data["tiers"]


func has_tier(tier: int) -> bool:
	return tiers().has(str(tier))




func enter_tier(tier: int, wall_time: float, partial: bool = false) -> void :
	if tier < 1 or has_tier(tier):
		return
	var entry: = {
		"arrived_play": play_seconds(), 
		"arrived_wall": wall_time, 
		"arrived_offline": offline_seconds(), 
	}
	if partial:
		entry["partial"] = true
	tiers()[str(tier)] = entry



func add_seconds(tier: int, kind: String, seconds: float) -> void :
	data["play_s"] = play_seconds() + seconds
	if tier < 1:
		return
	_add(_section(tier, "seconds"), kind, seconds)


func add_income(tier: int, resource: StringName, source: StringName, amount: float) -> void :
	if tier < 1 or amount <= 0.0:
		return
	_add(_nested(_section(tier, "income"), String(resource)), String(source) if source != &"" else "other", amount)


func add_spend(tier: int, resource: StringName, reason: StringName, amount: float) -> void :
	if tier < 1 or amount <= 0.0:
		return
	_add(_nested(_section(tier, "spent"), String(resource)), String(reason) if reason != &"" else "other", amount)


func add_count(tier: int, counter: String, n: float = 1.0) -> void :
	if tier < 1:
		return
	_add(_section(tier, "counts"), counter, n)


func add_offline(seconds: float) -> void :
	data["offline_s"] = offline_seconds() + maxf(seconds, 0.0)



func income(tier: int, resource: StringName) -> float:
	var total: = 0.0
	var by_source: Dictionary = _section(tier, "income").get(String(resource), {})
	for source in by_source:
		total += float(by_source[source])
	return total



func tier_seconds(tier: int) -> float:
	var total: = 0.0
	var secs: = _section(tier, "seconds")
	for kind in secs:
		total += float(secs[kind])
	return total



func describe() -> String:
	var lines: PackedStringArray = ["Play %s · offline %s" % [_dur(play_seconds()), _dur(offline_seconds())]]
	var keys: = tiers().keys()
	keys.sort_custom( func(a: Variant, b: Variant) -> bool: return int(a) < int(b))
	for key in keys:
		var t: = int(key)
		var e: Dictionary = tiers()[key]
		var secs: = _section(t, "seconds")
		lines.append("T%d at %s%s · %s here (you %s, auto %s, editor %s)" % [t, 
			_dur(float(e.get("arrived_play", 0.0))), " (joined late)" if e.get("partial", false) else "", 
			_dur(tier_seconds(t)), _dur(float(secs.get("player", 0.0))), 
			_dur(float(secs.get("auto", 0.0))), _dur(float(secs.get("editor", 0.0)))])
		for res in ["biomass", "dna"]:
			var by_source: Dictionary = _section(t, "income").get(res, {})
			if by_source.is_empty():
				continue
			var total: = income(t, StringName(res))
			var parts: PackedStringArray = []
			var sources: = by_source.keys()
			sources.sort_custom( func(a: Variant, b: Variant) -> bool: return float(by_source[a]) > float(by_source[b]))
			for source in sources:
				parts.append("%s %d%%" % [source, roundi(100.0 * float(by_source[source]) / maxf(total, 1e-09))])
			lines.append("  %s %s: %s" % [res, NumberFormatter.format(total), ", ".join(parts)])
		var counts: = _section(t, "counts")
		if not counts.is_empty():
			var parts: PackedStringArray = []
			for c in counts:
				parts.append("%s %d" % [c, roundi(float(counts[c]))])
			lines.append("  " + ", ".join(parts))
	return "\n".join(lines)


func _section(tier: int, name: String) -> Dictionary:
	var key: = str(tier)
	var t: Dictionary = tiers().get(key, {})
	if not tiers().has(key):
		tiers()[key] = t
	return _nested(t, name)


static func _nested(d: Dictionary, key: String) -> Dictionary:
	if not d.has(key):
		d[key] = {}
	return d[key]


static func _add(d: Dictionary, key: String, amount: float) -> void :
	d[key] = float(d.get(key, 0.0)) + amount


static func _dur(seconds: float) -> String:
	var s: = roundi(maxf(seconds, 0.0))
	return "%d:%02d:%02d" % [floori(s / 3600.0), floori(s / 60.0) % 60, s % 60]
