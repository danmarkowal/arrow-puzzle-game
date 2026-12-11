extends RichTextLabel
class_name HelpLine


@export var data: HelpLineResource


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	Prefs.keybind_set.connect(_on_keybind_changed)
	refresh()


func _on_keybind_changed(action: String) -> void:
	if data and action in data.input_actions:
		refresh()


func refresh() -> void:
	text = _format_line(data)


func _format_line(line: HelpLineResource) -> String:
	var texts: Array[String] = []
	for action in line.input_actions:
		if not InputMap.has_action(action):
			push_error("No action '", action, "' in input map.")
		# Assume there is only one event and it is present
		var event = InputMap.action_get_events(action)[0]
		texts.append(Helpers.get_event_text(event))
	return line.template % texts
