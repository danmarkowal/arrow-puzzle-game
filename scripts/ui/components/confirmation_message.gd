extends Control

signal closed
signal confirmed


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _on_yes_pressed() -> void:
	confirmed.emit()


func _on_no_pressed() -> void:
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("PauseMenuToggle"):
		closed.emit()
		get_viewport().set_input_as_handled()
