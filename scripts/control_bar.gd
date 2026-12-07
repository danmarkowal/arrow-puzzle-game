extends Control
class_name ControlBar


signal play
signal pause
signal undo
signal restart
signal clear


func _on_play_button_pressed() -> void:
	play.emit()


func _on_pause_button_pressed() -> void:
	pause.emit()


func _on_undo_button_pressed() -> void:
	undo.emit()


func _on_restart_button_pressed() -> void:
	restart.emit()


func _on_clear_button_pressed() -> void:
	clear.emit()
	

func _process(_delta: float) -> void:
	var hovered = $HBoxContainer.get_global_rect().has_point(
		$HBoxContainer.get_global_mouse_position()
	)
	$HelpContainer.visible = hovered
