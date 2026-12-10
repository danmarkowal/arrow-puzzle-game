extends Control
class_name ControlBar


signal play
signal pause
signal undo
signal restart
signal clear
signal toggle_linking_mode


# White: Off, Green: On
var interaction_colors: Array[Color] = [Color(223, 223, 223), Color(0, 223, 0)]
var current_tag: int = -1
var linking_mode: bool = false

# For control hints
var is_highlighted: bool = false
var breathe_time: float = 0.0
var is_resetting: bool = false

var reset_speed: float = 2.0
var restart_tween: Tween

@export var default_panel_style: StyleBoxFlat
@export var highlighted_panel_style: StyleBoxFlat

@export var link_mode_button: Button
@export var tag_display: Button 
@export var restart_button: Button
@export var buttons_container: HBoxContainer
@export var panel_container: PanelContainer
@export var contextual_help: ContextualHelp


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


func on_load_from_scene(new_metadata: LevelMetadata) -> void:
	link_mode_button.visible = new_metadata.dev_only


func update_tag_display(new_tag: int):
	current_tag = new_tag
	
	tag_display.set_text("Current Tag: " + str(current_tag))


func glow_restart(play_glow: bool) -> void:
	if restart_tween:
		restart_tween.kill()
	restart_button.scale = Vector2.ONE
	restart_button.modulate = Color.WHITE
	if not play_glow:
		return
	restart_button.pivot_offset_ratio = Vector2(0.5, 0)
	restart_button.modulate = Color("ffdf80")
	restart_tween = create_tween().set_loops()
	restart_tween.tween_property(restart_button, "scale", Vector2(1.3, 1.3), 1).set_trans(Tween.TRANS_SINE)
	restart_tween.tween_property(restart_button, "scale", Vector2.ONE, 1).set_trans(Tween.TRANS_SINE)


func _process(_delta: float) -> void:
	var hovered = buttons_container.get_global_rect().has_point(
		buttons_container.get_global_mouse_position()
	)
	contextual_help.visible = hovered
