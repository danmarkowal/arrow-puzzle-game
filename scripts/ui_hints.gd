extends Node
class_name UIHints
# For control hints
var is_highlighted: bool = false
var breathe_time: float = 0.0
var is_resetting: bool = false
var guides_visible: bool = false

@export var reset_speed: float = 2.0
@export var breathe_amplitude: float = 0.4
@export var breathe_speed: float = 2.0

@export var panel_container: PanelContainer
@export var default_panel_style: StyleBoxFlat
@export var highlighted_panel_style: StyleBoxFlat

@export var hover_container: Container

@export var hint_positions: Dictionary[PackedScene, Vector2]

func _ready() -> void:
	# Make sure the container we're scaling scales outwards from its center
	panel_container.pivot_offset_ratio = Vector2(0.5, 0.5)

func _process(delta: float) -> void:
	var hovered = hover_container.get_global_rect().has_point(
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

func show_guides() -> void:
	if guides_visible:
		return
	guides_visible = true
	
	for hint_scene: PackedScene in hint_positions.keys():
		var hint_instance: Node = hint_scene.instantiate()
		self.add_child(hint_instance)
		hint_instance.position = normalise_position(hint_positions[hint_scene])
		hint_instance.visible = true

func normalise_position(scale: Vector2) -> Vector2:
	return get_viewport().get_visible_rect().size * scale
	
func clear_guides() -> void:
	guides_visible = false
	for hint_scene: PackedScene in hint_positions:
		var hint_instance: Node = hint_scene.instantiate()
		hint_instance.visible = false
