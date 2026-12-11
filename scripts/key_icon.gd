@tool 
extends PanelContainer


@export var input_action: String


@onready var key_name: Label = $KeyName


func _ready() -> void:
	Prefs.keybind_set.connect(_on_keybind_changed)
	refresh()
	

func _on_keybind_changed(action: String) -> void:
	if action == input_action:
		refresh()


func refresh() -> void:
	var events := InputMap.action_get_events(input_action)
	if events.is_empty():
		key_name.text = "Unbound"
	else:
		key_name.text = Helpers.get_event_text(events[0])
