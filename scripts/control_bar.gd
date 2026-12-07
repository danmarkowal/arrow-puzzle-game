extends Control
class_name ControlBar

signal play
signal pause
signal restart
signal clear
signal toggle_linking_mode

# White: Off, Green: On
var interaction_colors:Array[Color] = [Color(223,223,223), Color(0,223,0)]
var current_tag: int = -1
var linking_mode = false

@onready
var link_mode_button: JuicyButton = $"HBoxContainer/LinkModeButton"

func _on_play_button_pressed() -> void:
	play.emit()


func _on_pause_button_pressed() -> void:
	pause.emit()
	
	
func _on_restart_button_pressed() -> void:
	restart.emit()

func _on_clear_button_pressed() -> void:
	clear.emit()

func _on_link_mode_button_pressed() -> void:
	toggle_linking_mode.emit()
	# Feedback: Green when enabled, normal colour otherwise
	if linking_mode: # On -> Off
		link_mode_button.set("theme_override_colors/font_color", interaction_colors[0])
		link_mode_button.set("theme_override_colors/font_hover_color", interaction_colors[0])
		linking_mode = false
	else: # Off -> On
		link_mode_button.set("theme_override_colors/font_color", interaction_colors[1])
		link_mode_button.set("theme_override_colors/font_hover_color", interaction_colors[1])
		linking_mode = true

func update_tag_display(new_tag: int):
	current_tag = new_tag
	
	var tag_display: JuicyButton = link_mode_button.get_node("TagDisplay")
	tag_display.set_text("Current Tag: " + str(current_tag))

func _process(_delta: float) -> void:
	var hovered = $HBoxContainer.get_global_rect().has_point(
		$HBoxContainer.get_global_mouse_position()
	)
	$HelpContainer.visible = hovered
