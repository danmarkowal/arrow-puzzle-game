extends Node
class_name SaveData


const SAVE_DATA_PATH = "user://save_data.json"
const MIN_BLOCKS = "min_blocks"
const MIN_STEPS = "min_steps"


static var save_data = null
static var highest_level_completed: int = -1


static func update_save_data(key: String, dict: Dictionary) -> void:
	if save_data == null:
		push_error("Cannot write level data to save data as current save data is null.")
		return
	
	highest_level_completed = max(int(key), highest_level_completed)
	
	if save_data.has(key):
		var current_save_data = save_data[key]
		save_data[key] = {
			MIN_STEPS: min(dict[MIN_STEPS], current_save_data[MIN_STEPS]),
			MIN_BLOCKS: min(dict[MIN_BLOCKS], current_save_data[MIN_BLOCKS])
		}
	else:
		save_data[key] = {
			MIN_STEPS: dict[MIN_STEPS],
			MIN_BLOCKS: dict[MIN_BLOCKS]
		}

static func on_load_from_scene() -> void:
	if not save_data:
		load_save_data()

static func load_save_data() -> void:
	save_data = {}
	
	if not FileAccess.file_exists(SAVE_DATA_PATH):
		return
		
	var file := FileAccess.open(SAVE_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Could not open save file: %s" % FileAccess.get_open_error())
		return
	
	var json = JSON.new()
	if json.parse(file.get_as_text()) != OK:
		push_error("JSON parse error at line %d: %s" % [json.get_error_line(), json.get_error_message()])
		return
	
	save_data = json.data

	highest_level_completed = -1
	for key in save_data.keys():
		highest_level_completed = max(int(key), highest_level_completed)


static func write_save_data() -> void:
	var file := FileAccess.open(SAVE_DATA_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Could not open save file: %s" % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(save_data, "\t"))


static func is_level_unlocked(level_index: int) -> bool:
	return Constants.DEVELOPER_MODE or \
	level_index <= highest_level_completed + 1
	
