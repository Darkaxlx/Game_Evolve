extends Node










const FIT_PROFILE: = "play-once"

var arrivals: = {2: 16.4, 3: 42.7, 4: 67.3, 5: 141.1}
var ratios: = {2: 2.17, 3: 2.93, 4: 2.67}
var diet: = "carnivore"
var _content: Dictionary
var _played: Dictionary


func _ready() -> void :
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--arrivals="):
			var v: = arg.trim_prefix("--arrivals=").split(",")
			for i in v.size():
				arrivals[i + 2] = v[i].to_float()
		elif arg.begins_with("--ratios="):
			var v: = arg.trim_prefix("--ratios=").split(",")
			for i in v.size():
				ratios[i + 2] = v[i].to_float()
		elif arg.begins_with("--diet="):
			diet = arg.trim_prefix("--diet=")
	_content = PacingSim.load_content()
	_played = PacingSim.load_calibration(PacingReport.STEER_CALIBRATION_PATH)
	_fit.call_deferred()


func _run(instinct_cal: Dictionary, person: Dictionary, instinct: Dictionary, params: Dictionary, 
		p_diet: String, hours: float = 8.0) -> Dictionary:
	var sim: = PacingSim.new(_content, instinct_cal)
	sim.steer_calibration = _played
	sim.person_factors = person.duplicate()
	sim.instinct_factors = instinct.duplicate()
	for key in params:
		sim.set(key, params[key])
	sim.diet = p_diet
	sim.max_play_hours = hours
	return sim.run()


func _arrival(r: Dictionary, t: int) -> float:
	return float(r.arrivals.get(t, INF)) / 60.0


func _fit() -> void :
	var params: Dictionary = PacingReport.PROFILES[FIT_PROFILE]
	var active: float = params.active_factor
	var frenzy: = {}
	var probe: = PacingSim.new(_content, _played)
	probe.diet = diet
	for t in [2, 3, 4, 5]:
		frenzy[t] = probe.call(&"_frenzy_auto_factor", t)
	var person: = PacingReport.PERSON_FACTORS.duplicate()
	var instinct: = {1: 1.0, 2: 1.0, 3: 1.0, 4: 1.0, 5: 1.0, 6: 1.0, 7: 1.0}

	var t1_arrival: = func(x: float) -> float:
		person[1] = x
		return _arrival(_run(_played, person, instinct, params, diet, (arrivals[2] + 30.0) / 60.0), 2)
	person[1] = _bisect(0.2, 10.0, t1_arrival, arrivals[2])
	for t in [2, 3, 4]:
		var set_tier: = func(x: float) -> void :
			instinct[t] = snappedf(x, 0.01)
			person[t] = snappedf(float(ratios[t]) * float(frenzy[t]) * x / active, 0.01)
			if t == 4:

				for later in [5, 6, 7]:
					instinct[later] = instinct[4]
					person[later] = person[4]
		var next_arrival: = func(x: float) -> float:
			set_tier.call(x)
			return _arrival(_run(_played, person, instinct, params, diet, (arrivals[t + 1] + 40.0) / 60.0), t + 1)
		set_tier.call(_bisect(0.05, 200.0, next_arrival, arrivals[t + 1]))
	print("const PERSON_FACTORS := %s" % _dict(person))
	print("const INSTINCT_FACTORS := %s" % _dict(instinct))
	print("%s %s as played (the stats: %s): %s" % [FIT_PROFILE, diet, arrivals, _times(_run(_played, person, instinct, params, diet))])
	var current: = PacingSim.load_calibration()
	for profile: String in PacingReport.PROFILES:
		for d in ["carnivore", "herbivore"]:
			print("%-18s %-9s now: %s" % [profile, d, _times(_run(current, person, instinct, PacingReport.PROFILES[profile], d))])
	get_tree().quit()



func _bisect(lo: float, hi: float, arrival: Callable, target: float) -> float:
	for i in 16:
		var mid: = sqrt(lo * hi)
		if float(arrival.call(mid)) > target:
			lo = mid
		else:
			hi = mid
	return snappedf(sqrt(lo * hi), 0.01)


func _dict(d: Dictionary) -> String:
	var bits: PackedStringArray = []
	for k in [1, 2, 3, 4, 5, 6, 7]:
		bits.append("%d: %s" % [k, str(snappedf(float(d.get(k, d[5])), 0.01))])
	return "{%s}" % ", ".join(bits)


func _times(r: Dictionary) -> String:
	var bits: PackedStringArray = []
	for t in [2, 3, 4, 5, 6, 7]:
		bits.append("T%d %s" % [t, _hm(float(r.arrivals.get(t, -1.0)))])
	bits.append("Emergence %s" % _hm(float(r.emergence_s)))
	return " · ".join(bits)


func _hm(s: float) -> String:
	if s < 0.0:
		return "—"
	var m: = roundi(s / 60.0)
	return "%d:%02d" % [floori(m / 60.0), m % 60]
