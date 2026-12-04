extends Node

#class_name Prefs

static var config = ConfigFile.new()

const CONFIG_FILE_PATH = "user://prefs.sfg"
const AUDIO_SECTION = "audio"

func _ready() -> void:
	load_config()
	apply_saved_volume()

func apply_saved_volume() -> void:
	for i in AudioServer.bus_count:
		var bus_name := AudioServer.get_bus_name(i)
		if config.has_section_key("audio", bus_name):
			AudioServer.set_bus_volume_db(i, config.get_value("audio", bus_name))

static func load_config() -> void:
	config.load(CONFIG_FILE_PATH)
	
func get_volume_db(bus_name: String, default_val: float = 0.0) -> float:
	return config.get_value(AUDIO_SECTION, bus_name, default_val)
	
func save_volume_config(bus_name: String, value: float) -> void:
	config.set_value(AUDIO_SECTION, bus_name, value)
	config.save(CONFIG_FILE_PATH)
