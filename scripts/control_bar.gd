extends Control
class_name ControlBar

signal play
signal pause
signal restart
signal clear
signal save_level_dev

# Button for devs to toggle on/off interaction tag setting
@export
var interaction_painter_button: Node

func _on_play_button_pressed() -> void:
	play.emit()


func _on_pause_button_pressed() -> void:
	pause.emit()
	
	
func _on_restart_button_pressed() -> void:
	restart.emit()


func _on_clear_button_pressed() -> void:
	clear.emit()

func _on_save_level_button_pressed() -> void:
	save_level_dev.emit()
	

func _process(_delta: float) -> void:
	var hovered = $HBoxContainer.get_global_rect().has_point(
		$HBoxContainer.get_global_mouse_position()
	)
	$HelpContainer.visible = hovered
