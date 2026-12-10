extends Node


signal keybind_set(action: String)


var config = ConfigFile.new()


const CONFIG_FILE_PATH = "user://prefs.sfg"
const AUDIO_SECTION = "audio"
const CONTROLS_SECTION = "controls"


func _ready() -> void:
	load_config()
	load_audio_settings()
	load_keybinds()


func load_config() -> void:
	if config.load(CONFIG_FILE_PATH) != OK:
		push_error("Failed to load preferences.")

	
func load_audio_settings() -> void:
	for i in AudioServer.bus_count:
		var bus_name := AudioServer.get_bus_name(i)
		if config.has_section_key(AUDIO_SECTION, bus_name):
			AudioServer.set_bus_volume_db(i, config.get_value("audio", bus_name))


func get_volume_db(bus_name: String, default_val: float = 0.0) -> float:
	return config.get_value(AUDIO_SECTION, bus_name, default_val)


func load_keybinds() -> void:
	if not config.has_section(CONTROLS_SECTION):
		return
	for action in config.get_section_keys(CONTROLS_SECTION):
		var event = config.get_value(CONTROLS_SECTION, action)
		if event == null:
			continue
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
			InputMap.action_add_event(action, event)
		

func save_volume_config(bus_name: String, value: float) -> void:
	config.set_value(AUDIO_SECTION, bus_name, value)
	config.save(CONFIG_FILE_PATH)


func is_keybind_set(action: String) -> bool:
	return config.has_section_key(CONTROLS_SECTION, action)


func save_keybind(action: String, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		return
	config.set_value(CONTROLS_SECTION, action, event)
	config.save(CONFIG_FILE_PATH)
	keybind_set.emit(action)
	

func clear_keybind(action: String) -> void:
	if not InputMap.has_action(action) \
	or not is_keybind_set(action):
		return
	config.erase_section_key(CONTROLS_SECTION, action)
	config.save(CONFIG_FILE_PATH)
	keybind_set.emit(action)
