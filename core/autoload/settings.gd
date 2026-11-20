extends Node



signal changed

const PATH: = "user://settings.cfg"
const DOF_KEY: = "depth_of_field_2"

var number_style: NumberFormatter.Style = NumberFormatter.Style.SUFFIX

var autopilot_delay: float = 5.0
var master_volume: float = 0.8
var music_volume: float = 0.7
var sfx_volume: float = 0.8
var reduced_motion: bool = false



var depth_of_field: bool = not OS.has_feature("web")

var hide_maxed: bool = false


func _ready() -> void :
	load_settings()
	apply()


func apply() -> void :
	NumberFormatter.style = number_style
	changed.emit()


func load_settings() -> void :
	var cfg: = ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	number_style = int(cfg.get_value("display", "number_style", number_style)) as NumberFormatter.Style
	reduced_motion = (cfg.get_value("display", "reduced_motion", reduced_motion) == true)
	hide_maxed = (cfg.get_value("display", "hide_maxed", hide_maxed) == true)
	var old_dof: Variant = depth_of_field if OS.has_feature("web") else cfg.get_value("display", "depth_of_field", depth_of_field)
	depth_of_field = (cfg.get_value("display", DOF_KEY, old_dof) == true)
	autopilot_delay = float(cfg.get_value("gameplay", "autopilot_delay", autopilot_delay))
	master_volume = float(cfg.get_value("audio", "master", master_volume))
	music_volume = float(cfg.get_value("audio", "music", music_volume))
	sfx_volume = float(cfg.get_value("audio", "sfx", sfx_volume))


func save_settings() -> void :
	var cfg: = ConfigFile.new()
	cfg.set_value("display", "number_style", int(number_style))
	cfg.set_value("display", "reduced_motion", reduced_motion)
	cfg.set_value("display", "hide_maxed", hide_maxed)
	cfg.set_value("display", DOF_KEY, depth_of_field)
	cfg.set_value("gameplay", "autopilot_delay", autopilot_delay)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.save(PATH)
