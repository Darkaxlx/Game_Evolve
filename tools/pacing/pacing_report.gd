class_name PacingReport
extends Node










const TIER_TARGETS: = {2: 20.0, 3: 45.0, 4: 65.0, 5: 105.0, 6: 135.0, 7: 165.0}








const PERSON_FACTORS: = {1: 0.71, 2: 2.37, 3: 4.49, 4: 3.68, 5: 3.68, 6: 3.68, 7: 3.68}
const INSTINCT_FACTORS: = {1: 1.0, 2: 1.38, 3: 1.58, 4: 1.76, 5: 1.76, 6: 1.76, 7: 1.76}



const STEER_CALIBRATION_PATH: = "res://tools/balance/forage_calibration_steering.json"

const HUMAN_FACTOR: = 1.0


const PROFILES: = {
	"casual": {"attention": 0.6, "active_factor": 1.25, "session_minutes": 50.0, "break_hours": 6.0, 
		"shop_interval": 60.0, "side_share": 1.0, "distraction": 0.15}, 
	"skilled": {"attention": 0.9, "active_factor": 1.6, "session_minutes": 90.0, "break_hours": 8.0, 
		"shop_interval": 15.0, "side_share": 0.3, "distraction": 0.05}, 
	"idle-heavy": {"attention": 0.25, "active_factor": 1.0, "session_minutes": 30.0, "break_hours": 6.0, 
		"shop_interval": 90.0, "side_share": 1.0, "distraction": 0.2}, 
	"binge (no breaks)": {"attention": 0.6, "active_factor": 1.25, "session_minutes": 600.0, "break_hours": 0.0, 
		"shop_interval": 60.0, "side_share": 1.0, "distraction": 0.15}, 



	"play-once": {"attention": 0.4, "active_factor": 1.25, "session_minutes": 600.0, "break_hours": 0.0, 
		"shop_interval": 60.0, "side_share": 1.0, "distraction": 0.15}, 
}


func _ready() -> void :
	var args: = OS.get_cmdline_user_args()
	var diets: Array[String] = ["carnivore", "herbivore"]
	for arg in args:
		if arg.begins_with("--diets="):
			diets.clear()
			for d in arg.trim_prefix("--diets=").split(","):
				diets.append(d)
	if args.has("--trace"):
		var r: = run_profile({"diet": "carnivore", "trace_every": 300.0, "max_play_hours": 1.0})
		print("\n".join(r.log))
	if args.has("--backtest"):
		_backtest()
	for profile: String in PROFILES:
		for diet in diets:
			var params: Dictionary = PROFILES[profile].duplicate()
			params["diet"] = diet
			print(describe(profile + " " + diet, run_profile(params)))
	get_tree().quit()




func _backtest() -> void :
	var params: Dictionary = PROFILES["casual"].duplicate()
	params.merge({"diet": "carnivore", "attention": 0.55, "session_minutes": 15.0, "break_hours": 2.0, 
		"overrides": {"micro/stats/offline_cap_hours": {"base_value": 12.0}}}, true)
	print(describe("BACKTEST (user's run: Emergence at 0:56 play)", run_profile(params)))


static func run_profile(params: Dictionary) -> Dictionary:
	var content: = PacingSim.load_content(params.get("overrides", {}))
	var sim: = PacingSim.new(content)
	sim.person_factors = PERSON_FACTORS.duplicate()
	sim.instinct_factors = INSTINCT_FACTORS.duplicate()
	sim.steer_calibration = PacingSim.load_calibration(STEER_CALIBRATION_PATH)
	for key in params:
		if key != "overrides":
			sim.set(key, params[key])
	var result: = sim.run()
	result["log"] = sim.log_lines
	return result


static func describe(title: String, r: Dictionary) -> String:
	var lines: PackedStringArray = ["== %s" % title]
	var arrivals: Dictionary = r.arrivals
	var parts: PackedStringArray = []
	for t: int in TIER_TARGETS:
		if arrivals.has(t):
			parts.append("T%d %s (≈%s for a person; target %s)" % [t, _hm(float(arrivals[t])), 
				_hm(float(arrivals[t]) * HUMAN_FACTOR), _hm(float(TIER_TARGETS[t]) * 60.0)])
		else:
			parts.append("T%d —" % t)
	lines.append("  " + " · ".join(parts))
	var em: float = r.emergence_s
	lines.append("  Emergence: %s play (≈%s for a person), %s offline · DNA %d earned = %d%% of the %d sink" % [
		_hm(em) if em >= 0.0 else "not reached", _hm(em * HUMAN_FACTOR) if em >= 0.0 else "-", _hm(float(r.offline_s)), roundi(float(r.dna_earned)), 
		roundi(100.0 * float(r.dna_share)), roundi(float(r.dna_sink))])
	var income: Dictionary = r.income_by_source
	var total: = 0.0
	for k: String in income:
		if k.begins_with("biomass:"):
			total += float(income[k])
	var shares: PackedStringArray = []
	var keys: = income.keys()
	keys.sort_custom( func(a: Variant, b: Variant) -> bool: return float(income[a]) > float(income[b]))
	for k: String in keys:
		if k.begins_with("biomass:") and float(income[k]) / total >= 0.005:
			shares.append("%s %d%%" % [k.trim_prefix("biomass:"), roundi(100.0 * float(income[k]) / total)])
	lines.append("  Biomass: " + ", ".join(shares))
	var dna_shares: PackedStringArray = []
	var dna_total: = maxf(float(r.get("dna_earned", 0.0)), 1.0)
	for k: String in keys:
		if k.begins_with("dna:") and float(income[k]) / dna_total >= 0.01:
			dna_shares.append("%s %d" % [k.trim_prefix("dna:"), roundi(float(income[k]))])
	lines.append("  DNA: " + ", ".join(dna_shares))
	var ratios: Array = r.offline_ratios
	if not ratios.is_empty():
		var txt: PackedStringArray = []
		for x in ratios:
			txt.append("%.2f" % float(x))
		lines.append("  Offline ÷ steering rate at each break: " + ", ".join(txt))
	var tier_income: Dictionary = r.get("tier_income", {})
	for t in tier_income:
		var by: Dictionary = tier_income[t]
		var sum: = 0.0
		for k in by:
			sum += float(by[k])
		var bits: PackedStringArray = []
		for k in by:
			if float(by[k]) / sum >= 0.02:
				bits.append("%s %d%%" % [k, roundi(100.0 * float(by[k]) / sum)])
		var forage: Dictionary = (r.get("tier_forage", {}) as Dictionary).get(t, {})
		var fsum: = 0.0
		for k in forage:
			fsum += float(forage[k])
		var fbits: PackedStringArray = []
		for k in forage:
			if fsum > 0.0 and float(forage[k]) / fsum >= 0.02:
				fbits.append("%s %d%%" % [k, roundi(100.0 * float(forage[k]) / fsum)])
		lines.append("    T%d income: %s  | foraging: %s" % [int(t), ", ".join(bits), ", ".join(fbits)])
	var at5: = float((r.get("arrival_cells", {}) as Dictionary).get(5, 0.0))
	lines.append("  Final: growth %d, colony %d, cells %s/s (%.1f× their T5 arrival), parts %s" % [int(r.growth), 
		int(r.colony), NumberFormatter.format(float(r.get("cells_rate", 0.0))), 
		float(r.get("cells_rate", 0.0)) / maxf(at5, 1.0), str(r.part_levels)])
	return "\n".join(lines)


static func _hm(seconds: float) -> String:
	var m: = roundi(seconds / 60.0)
	return "%d:%02d" % [floori(m / 60.0), m % 60]
