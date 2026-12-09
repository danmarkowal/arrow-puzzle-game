extends HSlider

@export var bus_name: String

var bus_index: int


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	bus_index = AudioServer.get_bus_index(bus_name)	
	value = db_to_linear(AudioServer.get_bus_volume_db(bus_index))


func _on_value_changed(new_value: float) -> void:
	var db := linear_to_db(new_value)
	AudioServer.set_bus_volume_db(bus_index, db)
	Prefs.save_volume_config(bus_name, db)
