extends Node2D
class_name UIHints


signal stopped


# For control hints
var is_highlighted: bool = false
var breathe_time: float = 0.0
var hint_time: float = 0.0
var is_resetting: bool = false
var guides_visible: bool = false
var active_hints: Array[Node] 
var dismissed_hints: Array[Node] # Already interacted
var shown_hints: Array[Node] # Shown but doesn't may not glow

@export var reset_speed: float = 2.0
@export var breathe_amplitude: float = 0.4
@export var breathe_speed: float = 2.0

@export var panel_container: PanelContainer
@export var default_panel_style: StyleBoxFlat
@export var highlighted_panel_style: StyleBoxFlat

@export var hover_container: Container

@export var main_hints: Dictionary[PackedScene, Vector2]
@export var aux_hints: Dictionary[PackedScene, Vector2]



func _ready() -> void:
	# Make sure the container we're scaling scales outwards from its center
	if panel_container:
		panel_container.pivot_offset_ratio = Vector2(0.5, 0.5)


func _process(delta: float) -> void:
	if panel_container:
		var hovered := hover_container.get_global_rect().has_point(
			hover_container.get_global_mouse_position()
		)
		if hovered and is_highlighted:
			set_highlight(false)

	process_breathing(delta)


func process_breathing(delta: float) -> void:
	if is_highlighted:
		breathe_time += delta
		var sine_val: float = (sin(breathe_speed * breathe_time) * breathe_amplitude) ** 2
		panel_container.scale = Vector2(1 + sine_val, 1 + sine_val)

	elif is_resetting:
		if panel_container.scale.x > 1.0:
			var scale_val = move_toward(panel_container.scale.x, 1.0, reset_speed * delta)
			panel_container.scale = Vector2(scale_val, scale_val)
		else:
			reset_highlight_style()

	if not active_hints.is_empty():
		hint_time += delta
		var sine_val: float = (sin(breathe_speed * hint_time) * breathe_amplitude) ** 2
		for hint in active_hints:
			if hint in dismissed_hints:
				if hint.panel.scale.x > 1:
					var scale_val := move_toward(hint.panel.scale.x, 1.0, reset_speed * delta)
					hint.panel.scale = Vector2(scale_val, scale_val)
			else:
				hint.panel.scale = Vector2(1 + sine_val, 1 + sine_val)
		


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


func normalise_position(scale: Vector2) -> Vector2:
	return get_viewport().get_visible_rect().size * scale


func show_guides(dict: Dictionary[PackedScene, Vector2], glow: bool) -> void:
	clear_guides()
	guides_visible = true
	
	for hint_scene: PackedScene in dict.keys():
		var hint_instance := hint_scene.instantiate()
		add_child(hint_instance)
		hint_instance.position = normalise_position(dict[hint_scene])
		shown_hints.append(hint_instance)
		if glow:
			hint_instance.panel.add_theme_stylebox_override("panel", highlighted_panel_style)
			active_hints.append(hint_instance)
		else:
			hint_instance.panel.add_theme_stylebox_override("panel", default_panel_style)


func clear_guides() -> void:
	guides_visible = false
	hint_time = 0.0
	for hint in shown_hints:
		hint.queue_free()
	active_hints.clear()
	dismissed_hints.clear()
	shown_hints.clear()
	


func _unhandled_input(event: InputEvent) -> void:
	for hint in active_hints:
		if hint in dismissed_hints:
			continue
		if event.is_action_pressed(hint.action):
			dismissed_hints.append(hint)
			stopped.emit()
			hint.panel.add_theme_stylebox_override("panel", default_panel_style)
