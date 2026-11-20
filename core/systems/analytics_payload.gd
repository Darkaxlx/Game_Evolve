class_name AnalyticsPayload
extends RefCounted











const FORMAT: = 1
const KINDS: PackedStringArray = ["start", "beat", "tier", "emerge", "end"]


const DROP: = [["evolution", "body"], ["unlocks", "revealed"]]


static func build(kind: String, meta: Dictionary, save: Dictionary, settings: Dictionary) -> Dictionary:
	var trimmed: = save.duplicate(true)
	for path: Array in DROP:
		var section: Variant = trimmed.get(path[0])
		if section is Dictionary:
			(section as Dictionary).erase(path[1])
	var m: = meta.duplicate()
	m["kind"] = kind
	return compact({"f": FORMAT, "meta": m, "settings": settings, "save": trimmed})


static func encode(report: Dictionary) -> PackedByteArray:
	return JSON.stringify(report, "", false).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)


static func decode(body: PackedByteArray) -> Dictionary:
	var raw: = body.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	return parsed if parsed is Dictionary else {}



static func query(player: String, run: String, seq: int, kind: String, build: String, platform: String) -> String:
	return "p=%s&r=%s&s=%d&k=%s&v=%s&o=%s" % [player, run, seq, kind, build.uri_encode(), platform.uri_encode()]




static func compact(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			var f: float = v
			if is_nan(f) or is_inf(f):
				return 0
			var a: = absf(f)
			if a >= 1e+15:
				return f
			if a >= 100.0 or f == roundf(f):
				return int(roundf(f))
			return snappedf(f, 0.01 if a >= 1.0 else 0.0001)
		TYPE_DICTIONARY:
			var out: = {}
			var d: Dictionary = v
			for key in d:
				out[str(key)] = compact(d[key])
			return out
		TYPE_ARRAY:
			var items: = []
			for item in v:
				items.append(compact(item))
			return items
		TYPE_STRING_NAME:
			return String(v)
	return v



static func random_id(bytes: int) -> String:
	return Crypto.new().generate_random_bytes(bytes).hex_encode()
