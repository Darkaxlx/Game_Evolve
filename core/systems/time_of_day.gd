class_name TimeOfDay
extends RefCounted





enum Part{DAY, DUSK, NIGHT, DAWN}

var day: = 600.0
var dusk: = 60.0
var night: = 180.0
var dawn: = 60.0

var anchor: = 0.0


func _init(p_day: float = 600.0, p_dusk: float = 60.0, p_night: float = 180.0, p_dawn: float = 60.0, 
		p_anchor: float = 0.0) -> void :
	day = maxf(p_day, 0.0)
	dusk = maxf(p_dusk, 0.0)
	night = maxf(p_night, 0.0)
	dawn = maxf(p_dawn, 0.0)
	anchor = p_anchor


func length() -> float:
	return maxf(day + dusk + night + dawn, 1.0)



func seconds_into(unix: float) -> float:
	return fposmod(unix - anchor, length())


func part_at(unix: float) -> Part:
	var s: = seconds_into(unix)
	if s < day:
		return Part.DAY
	if s < day + dusk:
		return Part.DUSK
	if s < day + dusk + night:
		return Part.NIGHT
	return Part.DAWN



func daylight_at(unix: float) -> float:
	var s: = seconds_into(unix)
	if s < day:
		return 1.0
	s -= day
	if s < dusk:
		return 1.0 - smoothstep(0.0, 1.0, s / maxf(dusk, 0.001))
	s -= dusk
	if s < night:
		return 0.0
	s -= night
	return smoothstep(0.0, 1.0, s / maxf(dawn, 0.001))




func average_daylight() -> float:

	return (day + 0.5 * (dusk + dawn)) / length()



func daylight_between(from: float, to: float) -> float:
	if to <= from:
		return daylight_at(from)
	var span: = to - from
	var cycles: = floorf(span / length())
	var total: = cycles * length() * average_daylight()
	var t: = from + cycles * length()

	var steps: = 240
	var rest: = to - t
	if rest > 0.0:
		var dt: = rest / steps
		for i in steps:
			total += daylight_at(t + (i + 0.5) * dt) * dt
	return total / span



func cycle_fraction(unix: float) -> float:
	return seconds_into(unix) / length()
