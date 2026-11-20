extends Node



















const SFX_DIR: = "res://audio/sfx/"
const MUSIC_DIR: = "res://audio/music/"

const SOUNDS: = {
	"click": [-16.0, 0.04, 20.0, 2], 
	"absorb": [-9.0, 0.06, 25.0, 4], 
	"eat": [-17.0, 0.15, 10.0, 3], 
	"gulp": [-10.0, 0.1, 6.0, 2], 
	"bite": [-8.0, 0.1, 8.0, 3], 
	"hurt": [-6.0, 0.08, 4.0, 2], 
	"kill": [-8.0, 0.1, 4.0, 2], 
	"rupture": [-3.0, 0.0, 1.0, 1], 
	"grow": [-10.0, 0.03, 2.0, 1], 
	"tier": [-4.0, 0.0, 0.5, 1], 
	"emerge": [-3.0, 0.0, 0.2, 1], 
	"milestone": [-9.0, 0.0, 2.0, 1], 
	"buy": [-12.0, 0.03, 10.0, 2], 
	"dna": [-15.0, 0.05, 3.0, 2], 
	"mutate": [-8.0, 0.0, 1.0, 1], 
	"event": [-8.0, 0.0, 0.5, 1], 
	"dash": [-9.0, 0.06, 3.0, 2], 
	"jet": [-9.0, 0.05, 2.0, 1], 
	"toxin": [-9.0, 0.05, 2.0, 1], 
	"sense": [-6.0, 0.0, 0.5, 1], 
	"danger": [-6.0, 0.0, 0.3, 1], 
	"heartbeat": [-8.0, 0.05, 25.0, 4], 
}
const AMBIENT_DB: = -8.0
const AMBIENT_FADE_IN: = 3.0

const AMBIENT_OVERLAP: = 0.5

const DANGER_EVENTS: Array[StringName] = [&"mutant"]
const ABILITY_SOUNDS: = {&"dash": "dash", &"jet": "jet", &"toxin_cloud": "toxin"}

var _players: Dictionary = {}
var _last_played: Dictionary = {}
var _ambient: Array[AudioStreamPlayer] = []
var _ambient_muffled: Array[AudioStreamPlayer] = []
var _ambient_level: = 0.0
var _pass: = 0
var _pass_len: = 0.0
var _blending: = false
var _pass_started: = 0
var _pass_from: = 0.0
var _started: = false
var _last_size: = 0.0
var _last_vision: = -1.0


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in [&"Music", &"SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			push_warning("Audio: no %s bus (res://default_bus_layout.tres); playing on Master" % bus)
	for id: String in SOUNDS:
		var path: = SFX_DIR + id + ".wav"
		if not ResourceLoader.exists(path):
			continue
		var p: = AudioStreamPlayer.new()
		p.stream = load(path)
		p.bus = &"SFX"
		p.max_polyphony = int(SOUNDS[id][3])
		add_child(p)
		_players[id] = p
	Settings.changed.connect(apply_volumes)
	apply_volumes()
	_connect_events()
	get_tree().node_added.connect(_on_node_added)
	if OS.is_debug_build() and "--audio-selftest" in OS.get_cmdline_user_args():
		EventBus.game_started.connect(_selftest, CONNECT_ONE_SHOT)




func _selftest() -> void :
	for id: String in SOUNDS:
		await get_tree().create_timer(0.5).timeout
		_last_played.erase(id)
		play(id)
		print("audio selftest: played %s (%s)" % [id, "loaded" if _players.has(id) else "MISSING"])



func play(id: String, volume_db: = 0.0) -> void :
	var p: AudioStreamPlayer = _players.get(id)
	if p == null or not _started:
		return
	var spec: Array = SOUNDS[id]
	var now: = Time.get_ticks_msec()
	if now - int(_last_played.get(id, -1000000)) < int(1000.0 / float(spec[2])):
		return
	_last_played[id] = now
	p.volume_db = float(spec[0]) + volume_db
	var spread: = float(spec[1])
	p.pitch_scale = 1.0 + randf_range( - spread, spread) if spread > 0.0 else 1.0
	p.play()


func apply_volumes() -> void :
	_set_bus_volume(&"Master", Settings.master_volume)
	_set_bus_volume(&"Music", Settings.music_volume)
	_set_bus_volume(&"SFX", Settings.sfx_volume)


func _set_bus_volume(bus: StringName, linear: float) -> void :
	var i: = AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, linear <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.001)))


func _connect_events() -> void :
	EventBus.game_started.connect(_on_game_started)
	EventBus.sound_requested.connect( func(id: StringName) -> void : play(String(id)))
	EventBus.absorbed.connect( func(_amount: float) -> void : play(_click_sound()))
	EventBus.phase_changed.connect(_on_phase_changed)
	EventBus.food_eaten.connect( func(_id: StringName, _amount: float) -> void : play("eat"))
	EventBus.creature_engulfed.connect( func(_id: StringName, _b: float, _d: float) -> void : play("gulp"))
	EventBus.creature_killed.connect( func(_id: StringName) -> void : play("kill"))
	EventBus.player_hurt.connect( func(_damage: float, _hp: float) -> void : play("hurt"))
	EventBus.player_ruptured.connect( func(_lost: float) -> void : play("rupture"))
	EventBus.tier_reached.connect( func(_tier: int) -> void : play("tier"))
	EventBus.phase_completed.connect( func(_id: StringName) -> void : play("emerge"))
	EventBus.milestone_completed.connect( func(_id: StringName) -> void : play("milestone"))
	EventBus.upgrade_purchased.connect( func(_id: StringName, _level: int) -> void : play("buy"))
	EventBus.mutation_chosen.connect( func(_id: StringName) -> void : play("mutate"))
	EventBus.mutagen_collected.connect( func(_dna: float) -> void : play("dna"))
	EventBus.bloom_started.connect( func(_at: Vector3) -> void : play("event"))
	EventBus.world_event.connect( func(id: StringName, _at: Vector3) -> void :
		play("danger" if id in DANGER_EVENTS else "event"))
	EventBus.ability_used.connect( func(id: StringName) -> void : play(ABILITY_SOUNDS.get(id, "dash")))
	EventBus.size_changed.connect(_on_size_changed)
	EventBus.stat_changed.connect(_on_stat_changed)
	EventBus.resource_changed.connect(_on_resource_changed)


func _on_game_started() -> void :
	_started = true
	_start_ambient(GameState.current_phase)



func _on_phase_changed(_from: StringName, to: StringName) -> void :
	_stop_ambient()
	if _started:
		_start_ambient(to)



func _click_sound() -> String:
	var def: = ContentDB.get_def(&"PhaseDef", GameState.current_phase) as PhaseDef
	var id: = def.click_sound if def != null else "absorb"
	return id if _players.has(id) else "absorb"


func _on_size_changed(size: float, _growth_level: int) -> void :
	if _started and _last_size > 0.0 and size > _last_size * 1.001:
		play("grow")
	_last_size = size


func _on_stat_changed(stat: StringName, value: float) -> void :
	if stat != &"vision":
		return
	if _started and _last_vision >= 0.0 and floorf(value) > floorf(_last_vision):
		play("sense")
	_last_vision = value


func _on_resource_changed(id: StringName, _amount: float, delta: float, source: StringName) -> void :
	if id == &"dna" and dna_chimes(delta, source):
		play("dna")




func dna_chimes(delta: float, source: StringName) -> bool:
	return delta > 0.0 and source not in [&"load", &"set", &"offline"] and not OfflineProgress.crediting



func _on_node_added(node: Node) -> void :
	if node is BaseButton and not node.has_meta(&"silent"):
		(node as BaseButton).pressed.connect(play.bind("click"))




func _start_ambient(stage: StringName) -> void :
	if not _ambient.is_empty():
		return
	var clear_path: = MUSIC_DIR + "ambient_%s.wav" % stage
	if not ResourceLoader.exists(clear_path):
		return
	var clear: AudioStream = load(clear_path)
	_pass_len = clear.get_length() - AMBIENT_OVERLAP
	_ambient = [_music_player(clear), _music_player(clear)]
	var muffled_path: = MUSIC_DIR + "ambient_%s_muffled.wav" % stage
	if ResourceLoader.exists(muffled_path):
		var muffled: AudioStream = load(muffled_path)
		_ambient_muffled = [_music_player(muffled), _music_player(muffled)]
	_ambient_level = 0.0
	_pass = 0
	_blending = false
	_start_pass(0.0)
	_update_ambient(0.0)


func _stop_ambient() -> void :
	for p in _ambient + _ambient_muffled:
		p.stop()
		p.queue_free()
	_ambient.clear()
	_ambient_muffled.clear()


func _music_player(stream: AudioStream) -> AudioStreamPlayer:
	var p: = AudioStreamPlayer.new()
	p.stream = stream
	p.bus = &"Music"
	add_child(p)
	return p


func _start_pass(from: float) -> void :
	_pass_started = Time.get_ticks_usec()
	_pass_from = from
	_ambient[_pass].play(from)
	if not _ambient_muffled.is_empty():
		_ambient_muffled[_pass].play(from)



func _pass_position() -> float:
	return _pass_from + float(Time.get_ticks_usec() - _pass_started) / 1000000.0


func _process(delta: float) -> void :
	if not _ambient.is_empty():
		_update_ambient(delta)




func _update_ambient(delta: float) -> void :
	_ambient_level = minf(_ambient_level + delta / AMBIENT_FADE_IN, 1.0)
	var current: = _ambient[_pass]
	if not current.playing:

		_pass = 1 - _pass
		_blending = false
		_start_pass(0.0)
	else:
		var at: = _pass_position()
		if at >= _pass_len:
			_pass = 1 - _pass
			_blending = true
			_start_pass(at - _pass_len)
	var k: = 1.0
	if _blending:
		k = clampf(_pass_position() / AMBIENT_OVERLAP, 0.0, 1.0)
		_blending = k < 1.0
	var vision: = get_tree().get_first_node_in_group(&"vision")
	var clarity: = 1.0
	if vision != null and not _ambient_muffled.is_empty():
		clarity = clampf(float(vision.get(&"shown")) / 4.0, 0.0, 1.0)
	for i in 2:
		var turn: = k if i == _pass else 1.0 - k
		var level: = _ambient_level * turn
		_ambient[i].volume_db = AMBIENT_DB + linear_to_db(maxf(sin(clarity * PI * 0.5) * level, 0.0001))
		if not _ambient_muffled.is_empty():
			_ambient_muffled[i].volume_db = AMBIENT_DB + linear_to_db(maxf(cos(clarity * PI * 0.5) * level, 0.0001))
