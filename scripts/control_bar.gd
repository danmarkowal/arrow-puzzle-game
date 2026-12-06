extends Control
class_name ControlBar

signal play
signal pause
signal restart
signal clear
signal toggle_linking_mode

# White: Off, Green: On
var interaction_colors: Array[Color] = [Color(223,223,223), Color(0,223,0)]
var current_tag: int = -1
var linking_mode: bool = false

# For control hints
var is_highlighted: bool = false
var breathe_time: float = 0.0
var is_resetting: bool = false

var reset_speed: float = 2.0

@export var default_panel_style: StyleBoxFlat
@export var highlighted_panel_style: StyleBoxFlat

@export var link_mode_button: JuicyButton
@export var buttons_container: HBoxContainer
@export var panel_container: PanelContainer
@export var help_container: PanelContainer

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

func _process(delta: float) -> void:
	var hovered = buttons_container.get_global_rect().has_point(
		buttons_container.get_global_mouse_position()
	)
	if hovered and is_highlighted:
		set_highlight(false)
	$HelpContainer.visible = hovered

	process_breathing(delta)

func process_breathing(delta: float) -> void:
	if is_highlighted:
		breathe_time += delta
		var sine_val: float = (sin(1.25 * breathe_time) * 0.4) ** 2
		scale = Vector2(1 + sine_val, 1 + sine_val)

	elif is_resetting:
		if scale.x > 1.0:
			var scale_val = move_toward(scale.x, 1.0, reset_speed * delta)
			scale = Vector2(scale_val, scale_val)
		else:
			reset_highlight_style()


func set_highlight(new_value:bool) -> void:
	if new_value:
		is_highlighted = true
		panel_container.add_theme_stylebox_override("panel", highlighted_panel_style)	
	else:
		is_highlighted = false
		is_resetting = true

func reset_highlight_style() -> void:
	is_highlighted = false
	is_resetting = false
	breathe_time = 0.0

	panel_container.add_theme_stylebox_override("panel", default_panel_style)
