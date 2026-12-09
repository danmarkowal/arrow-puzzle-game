extends Node


var parent: BlockSlider
var bus_index: int


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if get_parent() is not BlockSlider:
		return
	parent = get_parent()
	bus_index = AudioServer.get_bus_index(parent.sfx_bus)
	parent.value = db_to_linear(AudioServer.get_bus_volume_db(bus_index))
	parent.on_value_changed.connect(_on_value_changed)


func _on_value_changed(new_value: float) -> void:
	var db := linear_to_db(new_value)
	AudioServer.set_bus_volume_db(bus_index, db)
	Prefs.save_volume_config(parent.sfx_bus, db)
