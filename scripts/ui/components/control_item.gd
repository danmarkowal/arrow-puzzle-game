extends PanelContainer
class_name ControlItem


@export var input_action: String
@export var control_name: String
@export var description: String
@export var error_color: Color = Color.RED


@onready var name_label: RichTextLabel = $Row/ControlName
@onready var reset_button: Button = $Row/ResetButton
@onready var bind_button: Button = $Row/BindButton


var bind_mode := false


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	name_label.text = control_name
	name_label.tooltip_text = description
	if not InputMap.has_action(input_action):
		push_error("No action '", input_action, "' exists in the input map.")
		return
	refresh_label()

	reset_button.pressed.connect(reset_action)
	refresh_reset_button()

	bind_button.focus_entered.connect(_enter_bind_mode)
	bind_button.focus_exited.connect(_exit_bind_mode)


func _enter_bind_mode() -> void:
	bind_mode = true
	bind_button.text = "..."


func _exit_bind_mode() -> void:
	bind_mode = false
	refresh_label()

	
func _unhandled_input(event: InputEvent) -> void:
	if not bind_mode:
		return
	if event is InputEventKey and _is_valid(event):
		set_input_bind(event)
		bind_button.release_focus()
		bind_mode = false


func _is_valid(event: InputEvent) -> bool:
	return _find_conflicting_action(event).is_empty()


func _find_conflicting_action(event: InputEvent) -> Array[String]:
	for action in InputMap.get_actions():
		if action == input_action or String(action).begins_with("ui_"):
			continue
		for other_event in InputMap.action_get_events(action):
			if _same_input(event, other_event):
				return [action]
	return []


func _key_identity(e: InputEventKey) -> int:
	if e.physical_keycode != KEY_NONE:
		return e.physical_keycode
	if e.keycode != KEY_NONE:
		return DisplayServer.keyboard_get_keycode_from_physical(e.keycode)
	return KEY_NONE


func _same_input(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		var id := _key_identity(a)
		return id != KEY_NONE and id == _key_identity(b)
	return a.is_match(b, false)
		

func set_input_bind(event: InputEvent) -> void:
	InputMap.action_erase_events(input_action)
	InputMap.action_add_event(input_action, event)
	Prefs.save_keybind(input_action, event)
	refresh_label()
	refresh_reset_button()
	

func refresh_label() -> void:
	var events := InputMap.action_get_events(input_action)
	if events.is_empty():
		bind_button.text = "Unbound"
		return
	bind_button.text = _get_event_text(events[0])


func _get_event_text(event: InputEvent) -> String:
	if event is InputEventKey:
		var code: Key = event.keycode
		if code == KEY_NONE and event.physical_keycode != KEY_NONE:
			code = DisplayServer.keyboard_get_keycode_from_physical(event.physical_keycode)
		if code == KEY_NONE:
			return "Unbound"
		return OS.get_keycode_string(code)
	return event.as_text()


func refresh_reset_button() -> void:
	reset_button.disabled = not Prefs.is_keybind_set(input_action)


func reset_action() -> void:
	var default: Dictionary = ProjectSettings.get_setting("input/" + input_action)
	InputMap.action_erase_events(input_action)
	for event in default["events"]:
		var conflicting = _find_conflicting_action(event)
		if not conflicting.is_empty():
			var item = _find_control_item(conflicting[0])
			item.reset_action()
		InputMap.action_add_event(input_action, event.duplicate())
	Prefs.clear_keybind(input_action)
	refresh_label()
	refresh_reset_button()
	

func _find_control_item(action: String) -> ControlItem:
	var parent := get_parent()
	for child in parent.get_children():
		if child is ControlItem and child.input_action == action:
			return child
	return null
