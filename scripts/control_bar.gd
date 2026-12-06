extends Control
class_name ControlBar

signal play
signal pause
signal restart
signal clear
signal interaction_painter_toggle

# White: Off, Green: On
var interaction_colors:Array[Color] = [Color(223,223,223), Color(0,223,0)]
var current_tag: int = -1
var painting_interactions = false

@onready
var link_mode_button: JuicyButton = $"HBoxContainer/InteractionPainterButton"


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

func _on_interaction_painter_pressed() -> void:
	interaction_painter_toggle.emit()
	# Feedback: Green when enabled, normal colour otherwise
	if painting_interactions: # On -> Off
		link_mode_button.set("theme_override_colors/font_color", interaction_colors[0])
		painting_interactions = false
	else: # Off -> On
		link_mode_button.set("theme_override_colors/font_color", interaction_colors[1])
		painting_interactions = true

func update_tag_display(new_tag: int):
	current_tag = new_tag
	
	var tag_display: JuicyButton = interaction_painter_button.get_node("TagDisplay")
	tag_display.set_text("Current Tag: " + str(current_tag))

func _process(_delta: float) -> void:
	var hovered = $HBoxContainer.get_global_rect().has_point(
		$HBoxContainer.get_global_mouse_position()
	)
	$HelpContainer.visible = hovered
