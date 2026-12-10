extends Node


func copy_cell(cell: Vector2i, from: TileMapLayer, to: TileMapLayer) -> void:
	to.set_cell(cell,
		from.get_cell_source_id(cell),
		from.get_cell_atlas_coords(cell),
		from.get_cell_alternative_tile(cell))


func get_event_text(event: InputEvent) -> String:
	if event is InputEventKey:
		var code: Key = event.keycode
		if code == KEY_NONE and event.physical_keycode != KEY_NONE:
			code = DisplayServer.keyboard_get_keycode_from_physical(event.physical_keycode)
		if code == KEY_NONE:
			return "Unbound"
		return _format_with_modifiers(event, OS.get_keycode_string(code))
	if event is InputEventMouseButton:
		return _get_mouse_button_text(event)
	if event is InputEventMouseMotion:
		return "Move Mouse"
	return event.as_text()


func _get_mouse_button_text(event: InputEventMouseButton) -> String:
	var button_text: String
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			button_text = "Left Click"
		MOUSE_BUTTON_RIGHT:
			button_text = "Right Click"
		MOUSE_BUTTON_MIDDLE:
			button_text = "Middle Click"
		MOUSE_BUTTON_WHEEL_UP:
			button_text = "Scroll Up"
		MOUSE_BUTTON_WHEEL_DOWN:
			button_text = "Scroll Down"
		MOUSE_BUTTON_WHEEL_LEFT:
			button_text = "Scroll Left"
		MOUSE_BUTTON_WHEEL_RIGHT:
			button_text = "Scroll Right"
		MOUSE_BUTTON_XBUTTON1:
			button_text = "Back Button"
		MOUSE_BUTTON_XBUTTON2:
			button_text = "Forward Button"
		_:
			button_text = "Mouse Button %d" % event.button_index

	if event.double_click:
		button_text = "Double %s" % button_text

	return _format_with_modifiers(event, button_text)


func _format_with_modifiers(event: InputEventWithModifiers, input_text: String) -> String:
	var modifiers := PackedStringArray()
	if event.command_or_control_autoremap:
		modifiers.append("Command" if OS.get_name() == "macOS" else "Ctrl")
	else:
		if event.ctrl_pressed:
			modifiers.append("Ctrl")
		if event.meta_pressed:
			modifiers.append("Command" if OS.get_name() == "macOS" else "Meta")
	if event.shift_pressed:
		modifiers.append("Shift")
	if event.alt_pressed:
		modifiers.append("Alt")

	if modifiers.is_empty():
		return input_text
	return "%s + %s" % [" + ".join(modifiers), input_text]
