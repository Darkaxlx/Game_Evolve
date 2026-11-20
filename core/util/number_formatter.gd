@tool
class_name NumberFormatter
extends RefCounted


enum Style{SUFFIX, SCIENTIFIC, ENGINEERING}

const SUFFIXES: PackedStringArray = ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]
const LN10: = 2.302585092994046


static var style: Style = Style.SUFFIX


static func format(value: float) -> String:
	if is_nan(value):
		return "NaN"
	if is_inf(value):
		return "∞" if value > 0.0 else "-∞"
	var neg: = "-" if value < 0.0 else ""
	var v: = absf(value)
	if v < 1000.0:
		return neg + _format_small(v)
	match style:
		Style.SCIENTIFIC:
			return neg + _format_exponent(v, 1)
		Style.ENGINEERING:
			return neg + _format_exponent(v, 3)
		_:
			return neg + _format_suffix(v)



static func format_rate(per_second: float) -> String:
	var prefix: = "+" if per_second >= 0.0 else ""
	return prefix + format(per_second) + "/s"



static func format_mass(grams: float) -> String:
	var g: = maxf(grams, 0.0)
	if g >= 1000000.0:
		return _three_significant(g / 1000000.0) + " t"
	if g >= 1000.0:
		return _three_significant(g / 1000.0) + " kg"
	return _three_significant(g) + " g"



static func format_duration(seconds: float) -> String:
	var s: = int(maxf(seconds, 0.0))
	var days: = floori(s / 86400.0)
	var hours: = floori((s % 86400) / 3600.0)
	var minutes: = floori((s % 3600) / 60.0)
	var secs: = s % 60
	if days > 0:
		return "%dd %dh" % [days, hours]
	if hours > 0:
		return "%dh %dm" % [hours, minutes]
	if minutes > 0:
		return "%dm %ds" % [minutes, secs]
	return "%ds" % secs


static func _format_small(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return str(int(roundf(v)))
	if v < 10.0:
		return "%.2f" % v
	if v < 100.0:
		return "%.1f" % v
	return str(int(floorf(v)))


static func _format_suffix(v: float) -> String:
	var group: = int(floorf(log(v) / LN10 / 3.0 + 1e-09))
	var mantissa: = v / pow(1000.0, group)
	if mantissa >= 999.5:
		group += 1
		mantissa /= 1000.0
	if group >= SUFFIXES.size():
		return _format_exponent(v, 1)
	return _three_significant(mantissa) + SUFFIXES[group]


static func _format_exponent(v: float, step: int) -> String:
	var exponent: = int(floorf(log(v) / LN10 + 1e-09))
	exponent -= exponent % step
	var mantissa: = v / pow(10.0, exponent)
	if mantissa >= pow(10.0, step) - 0.005:
		exponent += step
		mantissa /= pow(10.0, step)
	return "%se%d" % [_three_significant(mantissa), exponent]


static func _three_significant(m: float) -> String:
	if m < 10.0:
		return "%.2f" % m
	if m < 100.0:
		return "%.1f" % m
	return "%.0f" % m
