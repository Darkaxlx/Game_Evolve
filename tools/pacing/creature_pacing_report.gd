extends Node



func _ready() -> void :
	var diets: = ["carnivore", "herbivore", "omnivore"]
	var styles: = [true, false]
	var cal_path: = CreaturePacingSim.CALIBRATION_PATH
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--diets="):
			diets = arg.trim_prefix("--diets=").split(",")
		elif arg == "--social":
			styles = [true]
		elif arg == "--hunter":
			styles = [false]
		elif arg.begins_with("--calibration="):
			cal_path = arg.trim_prefix("--calibration=")
	var cal: = CreaturePacingSim.load_calibration(cal_path)
	for diet in diets:
		for social: bool in styles:
			var avg: = CreaturePacingSim.averaged(diet, social, cal)
			var arrivals: = PackedStringArray()
			for t in avg.arrivals:
				arrivals.append("T%d %.0f" % [t, float(avg.arrivals[t]) / 60.0])
			print("##### %s, %s: Awakening at %.0f min on average (sessions of %s min); %s" % [diet, "social" if social else "hunter", 
				float(avg.awakening_s) / 60.0, str(CreaturePacingSim.SESSIONS), ", ".join(arrivals)])
			for i in (avg.runs as Array).size():
				print(CreaturePacingSim.describe(avg.runs[i], "%s, %s, %d-min sessions" % [diet, "social" if social else "hunter", 
					roundi(CreaturePacingSim.SESSIONS[i])]))
	get_tree().quit()
