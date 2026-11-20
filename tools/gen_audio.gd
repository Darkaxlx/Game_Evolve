extends SceneTree
















const SFX_RATE: = 22050
const AMBIENT_RATE: = 11025
const OUT: = "res://audio/"
const TAU_F: = TAU

const AMBIENT_OVERLAP: = 0.5

var rng: = RandomNumberGenerator.new()
var rate: = SFX_RATE


var _force: = false
var _only: PackedStringArray = []
var _skipped: PackedStringArray = []


func _initialize() -> void :
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			_force = true
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",", false)
	DirAccess.make_dir_recursive_absolute(OUT + "sfx")
	DirAccess.make_dir_recursive_absolute(OUT + "music")
	var recipes: = {
		"click": _click, "absorb": _absorb, "eat": _eat, "gulp": _gulp, "bite": _bite, 
		"hurt": _hurt, "kill": _kill, "rupture": _rupture, "grow": _grow, "tier": _tier, 
		"milestone": _milestone, "buy": _buy, "dna": _dna, "mutate": _mutate, "event": _event, 
		"dash": _dash, "jet": _jet, "toxin": _toxin, "sense": _sense, "danger": _danger, 
		"emerge": _emerge, "heartbeat": _heartbeat, 
	}
	var total: = 0
	var written: = 0
	for id: String in recipes:
		var path: = OUT + "sfx/%s.wav" % id
		if not _should_write(id, path):
			continue
		rng.seed = hash(id)
		rate = SFX_RATE
		var b: PackedFloat32Array = (recipes[id] as Callable).call()
		_normalize(b, 0.8)
		total += _write_wav(path, b, false)
		written += 1
	rate = AMBIENT_RATE
	for muffled in [false, true]:
		var path: = OUT + "music/ambient_micro%s.wav" % ("_muffled" if muffled else "")
		if not _should_write("ambient_micro_muffled" if muffled else "ambient_micro", path):
			continue
		rng.seed = 11
		total += _write_wav(path, _ambient(muffled), false)
		written += 1

	if _should_write("ambient_creature", OUT + "music/ambient_creature.wav"):
		rng.seed = 23
		total += _write_wav(OUT + "music/ambient_creature.wav", _ambient_shore(), false)
		written += 1
	if _should_write("default_bus_layout", "res://default_bus_layout.tres"):
		_write_bus_layout()
		written += 1
	print("gen_audio: wrote %d files, %d KB before import compression" % [written, total / 1024])
	if not _skipped.is_empty():
		print("  kept (already there): %s" % ", ".join(_skipped))
		print("  to regenerate some: -- --only=<id,id>   everything: -- --force")
	quit()




func _should_write(id: String, path: String) -> bool:
	if not _only.is_empty():
		return id in _only
	if _force or not FileAccess.file_exists(path):
		return true
	_skipped.append(id)
	return false




func _click() -> PackedFloat32Array:
	var b: = _buf(0.06)
	_tone(b, 0.0, 0.035, 1500.0, 1000.0, 0.6, "sine", 0.002, 2.5)
	_noise(b, 0.0, 0.012, 0.15, 6000.0, 6000.0, 0.001, 2.0)
	return b


func _absorb() -> PackedFloat32Array:
	var b: = _buf(0.22)
	_tone(b, 0.0, 0.12, 340.0, 185.0, 0.8, "sine", 0.004, 2.0)
	_tone(b, 0.0, 0.08, 680.0, 370.0, 0.15, "sine", 0.004, 2.5)
	_noise(b, 0.0, 0.04, 0.08, 900.0, 600.0, 0.002, 2.0)
	_echo(b, 0.055, 0.25, 0.35)
	return b



func _heartbeat() -> PackedFloat32Array:
	var b: = _buf(0.42)
	_tone(b, 0.0, 0.14, 78.0, 52.0, 0.9, "sine", 0.006, 1.8)
	_noise(b, 0.0, 0.05, 0.12, 400.0, 200.0, 0.003, 2.0)
	_tone(b, 0.17, 0.12, 70.0, 48.0, 0.6, "sine", 0.006, 1.8)
	_noise(b, 0.17, 0.04, 0.08, 350.0, 180.0, 0.003, 2.0)
	return b


func _eat() -> PackedFloat32Array:
	var b: = _buf(0.12)
	_tone(b, 0.0, 0.06, 520.0, 1150.0, 0.7, "sine", 0.002, 2.5)
	_echo(b, 0.03, 0.2, 0.25)
	return b


func _gulp() -> PackedFloat32Array:
	var b: = _buf(0.32)
	_tone(b, 0.0, 0.22, 260.0, 95.0, 0.9, "sine", 0.01, 1.5, 18.0)
	_noise(b, 0.0, 0.1, 0.15, 600.0, 300.0, 0.005, 2.0)
	_bubble(b, 0.16, 0.25)
	_echo(b, 0.07, 0.25, 0.3)
	return b


func _bite() -> PackedFloat32Array:
	var b: = _buf(0.18)
	_noise(b, 0.0, 0.07, 0.8, 4000.0, 1200.0, 0.001, 3.0)
	_tone(b, 0.0, 0.08, 180.0, 90.0, 0.6, "sine", 0.001, 2.0)
	_noise(b, 0.035, 0.03, 0.4, 3000.0, 1500.0, 0.001, 3.0)
	_echo(b, 0.04, 0.2, 0.25)
	return b


func _hurt() -> PackedFloat32Array:
	var b: = _buf(0.35)
	_tone(b, 0.0, 0.25, 150.0, 55.0, 0.9, "sine", 0.003, 1.6)
	_noise(b, 0.0, 0.15, 0.3, 500.0, 200.0, 0.002, 2.0)
	_saturate(b, 1.6)
	_echo(b, 0.08, 0.2, 0.25)
	return b


func _kill() -> PackedFloat32Array:
	var b: = _buf(0.45)
	_noise(b, 0.0, 0.3, 0.6, 2500.0, 300.0, 0.003, 1.5)
	_tone(b, 0.0, 0.25, 300.0, 80.0, 0.5, "sine", 0.003, 1.8)
	for t in [0.08, 0.14, 0.22]:
		_bubble(b, t, 0.25)
	_echo(b, 0.07, 0.25, 0.3)
	return b


func _rupture() -> PackedFloat32Array:
	var b: = _buf(1.3)
	_noise(b, 0.0, 0.9, 0.9, 3000.0, 200.0, 0.005, 1.3)
	_tone(b, 0.0, 0.8, 90.0, 40.0, 0.8, "sine", 0.005, 1.4)
	for i in 8:
		_bubble(b, rng.randf_range(0.1, 0.8), 0.3)
	_saturate(b, 1.4)
	_echo(b, 0.11, 0.3, 0.35)
	return b


func _grow() -> PackedFloat32Array:
	var b: = _buf(0.9)
	_tone(b, 0.0, 0.6, 220.0, 330.0, 0.4, "sine", 0.15, 1.2)
	_tone(b, 0.0, 0.6, 277.0, 415.0, 0.35, "sine", 0.15, 1.2)
	_tone(b, 0.05, 0.55, 880.0, 1320.0, 0.1, "sine", 0.2, 1.4)
	_echo(b, 0.12, 0.3, 0.35)
	return b


func _tier() -> PackedFloat32Array:
	var b: = _buf(3.0)
	var notes: = [261.6, 329.6, 392.0, 523.3]
	for i in notes.size():
		_bell(b, 0.08 * i, 2.4 - 0.08 * i, notes[i], 0.35)
	_tone(b, 0.0, 2.5, 65.4, 65.4, 0.35, "sine", 0.6, 1.0)
	_echo(b, 0.25, 0.35, 0.4)
	return b


func _emerge() -> PackedFloat32Array:
	var b: = _buf(4.5)
	var notes: = [130.8, 196.0, 261.6, 329.6, 392.0, 523.3, 659.3]
	for i in notes.size():
		_bell(b, 0.12 * i, 3.6 - 0.1 * i, notes[i], 0.3)
	_tone(b, 0.0, 3.8, 65.4, 98.0, 0.4, "sine", 1.2, 1.0)
	_echo(b, 0.3, 0.4, 0.45)
	return b


func _milestone() -> PackedFloat32Array:
	var b: = _buf(0.9)
	var notes: = [784.0, 988.0, 1175.0]
	for i in notes.size():
		_tone(b, 0.07 * i, 0.35, notes[i], notes[i], 0.35, "tri", 0.003, 2.0)
	_echo(b, 0.1, 0.3, 0.35)
	return b


func _buy() -> PackedFloat32Array:
	var b: = _buf(0.35)
	_tone(b, 0.0, 0.12, 659.0, 659.0, 0.4, "tri", 0.002, 2.0)
	_tone(b, 0.06, 0.16, 880.0, 880.0, 0.4, "tri", 0.002, 2.0)
	_echo(b, 0.07, 0.2, 0.25)
	return b


func _dna() -> PackedFloat32Array:
	var b: = _buf(0.5)
	for i in 4:
		var f: = rng.randf_range(1600.0, 2600.0)
		_tone(b, 0.04 * i, 0.12, f, f * 1.02, 0.25, "sine", 0.002, 2.0)
	_echo(b, 0.09, 0.3, 0.35)
	return b


func _mutate() -> PackedFloat32Array:
	var b: = _buf(1.3)
	for f in [220.0, 223.0, 330.0, 333.5]:
		_tone(b, 0.0, 0.9, f, f * 1.5, 0.22, "tri", 0.1, 1.2, 6.0)
	_echo(b, 0.13, 0.3, 0.35)
	return b


func _event() -> PackedFloat32Array:
	var b: = _buf(1.5)
	_bell(b, 0.0, 1.2, 523.3, 0.35)
	_bell(b, 0.12, 1.1, 784.0, 0.3)
	_echo(b, 0.18, 0.3, 0.35)
	return b


func _dash() -> PackedFloat32Array:
	var b: = _buf(0.4)
	_whoosh(b, 0.0, 0.3, 400.0, 2500.0, 0.7)
	return b


func _jet() -> PackedFloat32Array:
	var b: = _buf(0.8)
	_whoosh(b, 0.0, 0.6, 300.0, 1800.0, 0.6)
	for i in 4:
		_bubble(b, rng.randf_range(0.1, 0.5), 0.15)
	return b


func _toxin() -> PackedFloat32Array:
	var b: = _buf(0.9)
	_noise(b, 0.0, 0.6, 0.35, 3000.0, 1200.0, 0.05, 1.2)
	for i in 6:
		_bubble(b, rng.randf_range(0.05, 0.6), 0.2, 0.6)
	_echo(b, 0.09, 0.25, 0.3)
	return b


func _sense() -> PackedFloat32Array:
	var b: = _buf(1.6)
	_tone(b, 0.0, 1.0, 880.0, 1760.0, 0.25, "sine", 0.3, 1.2)
	_tone(b, 0.1, 0.9, 1320.0, 2640.0, 0.15, "sine", 0.3, 1.2)
	_echo(b, 0.15, 0.35, 0.4)
	return b


func _danger() -> PackedFloat32Array:
	var b: = _buf(0.9)
	_tone(b, 0.0, 0.7, 55.0, 48.0, 0.8, "saw", 0.05, 1.2, 9.0)
	_lowpass(b, 400.0)
	_echo(b, 0.12, 0.25, 0.3)
	return b





func _ambient(muffled: bool) -> PackedFloat32Array:
	var length: = 12.0
	var fade: = 1.5
	var b: = _buf(length + fade)

	for spec in [[55.0, 0.3, 12.0], [82.5, 0.18, 6.0], [110.0, 0.12, 4.0]]:
		var f: float = spec[0]
		for i in b.size():
			var t: = float(i) / rate
			var swell: = 0.6 + 0.4 * sin(TAU_F * t / float(spec[2]))
			b[i] += sin(TAU_F * f * t) * float(spec[1]) * swell

	var brown: = 0.0
	var water: = _buf(length + fade)
	for i in water.size():
		var t: = float(i) / rate
		brown = clampf(brown + rng.randf_range(-1.0, 1.0) * 0.06, -1.0, 1.0) * 0.995
		water[i] = brown * (0.5 + 0.3 * sin(TAU_F * t / 6.0))
	_lowpass(water, 900.0)
	for i in b.size():
		b[i] += water[i] * 0.5
	for i in 7:
		_bubble(b, rng.randf_range(0.5, length - 0.5), 0.08, rng.randf_range(0.6, 1.4))
	if muffled:
		_lowpass(b, 220.0)
		_lowpass(b, 220.0)

	var n: = int(length * rate)
	var nf: = int(fade * rate)
	var out: = PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = b[i]
	for i in nf:
		var k: = float(i) / nf
		out[i] = b[i] * k + b[n + i] * (1.0 - k)
	_normalize(out, 0.55 if muffled else 0.6, false)

	for i in int(AMBIENT_OVERLAP * rate):
		out.append(out[i])
	return out




func _ambient_shore() -> PackedFloat32Array:
	var length: = 12.0
	var fade: = 1.5
	var b: = _buf(length + fade)
	for i in b.size():
		var t: = float(i) / rate
		b[i] += sin(TAU_F * 55.0 * t) * 0.06 * (0.6 + 0.4 * sin(TAU_F * t / 12.0))

	var brown: = 0.0
	var wind: = _buf(length + fade)
	for i in wind.size():
		var t: = float(i) / rate
		brown = clampf(brown + rng.randf_range(-1.0, 1.0) * 0.05, -1.0, 1.0) * 0.996
		wind[i] = brown * (0.35 + 0.25 * sin(TAU_F * t / 4.0) + 0.15 * sin(TAU_F * t / 3.0 + 1.0))
	_lowpass(wind, 700.0)

	var surf: = _buf(length + fade)
	var y: = 0.0
	for i in surf.size():
		var t: = float(i) / rate
		var cycle: = fmod(t, 4.0) / 4.0
		var swell: = pow(sin(PI * clampf(cycle * 1.4, 0.0, 1.0)), 3.0)
		y += (rng.randf_range(-1.0, 1.0) - y) * 0.35
		surf[i] = y * swell
	_lowpass(surf, 2200.0)
	for i in b.size():
		b[i] += wind[i] * 0.55 + surf[i] * 0.35
	var n: = int(length * rate)
	var nf: = int(fade * rate)
	var out: = PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = b[i]
	for i in nf:
		var k: = float(i) / nf
		out[i] = b[i] * k + b[n + i] * (1.0 - k)
	_normalize(out, 0.55, false)
	for i in int(AMBIENT_OVERLAP * rate):
		out.append(out[i])
	return out




func _buf(seconds: float) -> PackedFloat32Array:
	var b: = PackedFloat32Array()
	b.resize(int(seconds * rate))
	return b



func _env(t: float, dur: float, attack: float, curve: float) -> float:
	if t < attack:
		return t / maxf(attack, 0.0001)
	return pow(maxf(1.0 - (t - attack) / maxf(dur - attack, 0.0001), 0.0), curve)



func _tone(b: PackedFloat32Array, start: float, dur: float, f0: float, f1: float, amp: float, 
		wave: String, attack: float, curve: float, tremolo: = 0.0) -> void :
	var i0: = int(start * rate)
	var count: = int(dur * rate)
	var phase: = 0.0
	for j in count:
		var i: = i0 + j
		if i >= b.size():
			break
		var t: = float(j) / rate
		var f: = f0 * pow(f1 / f0, t / dur)
		phase = fmod(phase + f / rate, 1.0)
		var s: = 0.0
		match wave:
			"sine": s = sin(TAU_F * phase)
			"tri": s = 1.0 - 4.0 * absf(phase - 0.5)
			"saw": s = 2.0 * phase - 1.0
		var trem: = 1.0 if tremolo <= 0.0 else 0.65 + 0.35 * sin(TAU_F * tremolo * t)
		b[i] += s * amp * _env(t, dur, attack, curve) * trem



func _noise(b: PackedFloat32Array, start: float, dur: float, amp: float, lp0: float, lp1: float, 
		attack: float, curve: float) -> void :
	var i0: = int(start * rate)
	var count: = int(dur * rate)
	var y: = 0.0
	for j in count:
		var i: = i0 + j
		if i >= b.size():
			break
		var t: = float(j) / rate
		var cutoff: = lp0 * pow(lp1 / lp0, t / dur)
		var a: = 1.0 - exp( - TAU_F * cutoff / rate)
		y += (rng.randf_range(-1.0, 1.0) - y) * a
		b[i] += y * amp * _env(t, dur, attack, curve)



func _whoosh(b: PackedFloat32Array, start: float, dur: float, f_low: float, f_high: float, amp: float) -> void :
	var i0: = int(start * rate)
	var count: = int(dur * rate)
	var low: = 0.0
	var band: = 0.0
	for j in count:
		var i: = i0 + j
		if i >= b.size():
			break
		var t: = float(j) / rate
		var k: = sin(PI * t / dur)
		var fc: = f_low * pow(f_high / f_low, k)
		var f: = 2.0 * sin(PI * minf(fc, rate * 0.24) / rate)
		var high: = rng.randf_range(-1.0, 1.0) - low - 0.7 * band
		band += f * high
		low += f * band
		b[i] += band * amp * k



func _bell(b: PackedFloat32Array, start: float, dur: float, f: float, amp: float) -> void :
	_tone(b, start, dur, f, f, amp, "sine", 0.003, 1.6)
	_tone(b, start, dur * 0.6, f * 2.76, f * 2.76, amp * 0.35, "sine", 0.002, 2.2)
	_tone(b, start, dur * 0.35, f * 5.4, f * 5.4, amp * 0.15, "sine", 0.001, 2.6)



func _bubble(b: PackedFloat32Array, start: float, amp: float, pitch: = 1.0) -> void :
	var f: = rng.randf_range(400.0, 900.0) * pitch
	_tone(b, start, 0.05, f, f * 2.0, amp, "sine", 0.002, 2.0)


func _echo(b: PackedFloat32Array, delay: float, feedback: float, mix: float) -> void :
	var d: = int(delay * rate)
	var wet: = b.duplicate()
	for i in range(d, wet.size()):
		wet[i] += wet[i - d] * feedback
	for i in b.size():
		b[i] = b[i] * (1.0 - mix * 0.5) + (wet[i] - b[i]) * mix


func _lowpass(b: PackedFloat32Array, cutoff: float) -> void :
	var a: = 1.0 - exp( - TAU_F * cutoff / rate)
	var y: = 0.0
	for i in b.size():
		y += (b[i] - y) * a
		b[i] = y


func _saturate(b: PackedFloat32Array, drive: float) -> void :
	for i in b.size():
		b[i] = tanh(b[i] * drive) / tanh(drive)


func _normalize(b: PackedFloat32Array, peak: float, fade_tail: = true) -> void :
	var top: = 0.0
	for s in b:
		top = maxf(top, absf(s))
	if top <= 0.0:
		return
	var k: = peak / top
	for i in b.size():
		b[i] *= k
	if not fade_tail:
		return

	var tail: = mini(int(0.004 * rate), b.size())
	for i in tail:
		b[b.size() - 1 - i] *= float(i) / tail



func _write_wav(path: String, b: PackedFloat32Array, loop: bool) -> int:
	var f: = FileAccess.open(path, FileAccess.WRITE)
	var data_size: = b.size() * 2
	var smpl_size: = 60 if loop else 0
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(4 + (8 + 16) + (8 + data_size) + ((8 + smpl_size) if loop else 0))
	f.store_buffer("WAVE".to_ascii_buffer())
	f.store_buffer("fmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)
	f.store_16(1)
	f.store_32(rate)
	f.store_32(rate * 2)
	f.store_16(2)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(data_size)
	for s in b:
		var v: = clampi(roundi(clampf(s, -1.0, 1.0) * 32767.0), -32768, 32767)
		f.store_16(v & 65535)
	if loop:
		f.store_buffer("smpl".to_ascii_buffer())
		f.store_32(smpl_size)
		for v in [0, 0, int(1000000000.0 / rate), 60, 0, 0, 0, 1, 0]:
			f.store_32(v)
		for v in [0, 0, 0, b.size() - 1, 0, 0]:
			f.store_32(v)
	f.close()
	return 44 + data_size + ((8 + smpl_size) if loop else 0)



func _write_bus_layout() -> void :
	while AudioServer.bus_count > 1:
		AudioServer.remove_bus(1)
	for bus in [&"Music", &"SFX"]:
		AudioServer.add_bus()
		var i: = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus)
		AudioServer.set_bus_send(i, &"Master")
	ResourceSaver.save(AudioServer.generate_bus_layout(), "res://default_bus_layout.tres")
