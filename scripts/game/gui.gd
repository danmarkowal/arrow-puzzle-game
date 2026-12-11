extends Control
class_name GUI


@onready var toolbox := $Toolbox as Toolbox
@onready var control_bar := $ControlBar as ControlBar
@onready var stats := $Stats as Stats
@onready var pause_button := $PauseButton
@onready var level_select := $LevelSelect
@onready var link_mode_button := control_bar.link_mode_button
@onready var toolbox_hints:UIHints = toolbox.get_node("CanvasLayer/UIHints")
@onready var control_bar_hints:UIHints = control_bar.get_node("CanvasLayer/UIHints")
@onready var level_select_hints:UIHints = level_select.get_node("CanvasLayer/UIHints")

enum HINT_TYPES {
	NONE,
	CONTROL_BAR,
	BUILD,
	LEVEL_SWITCH,
	ROTATE_BLOCK,
	DRAG
}


func _ready() -> void:
	var to_world := get_viewport().get_canvas_transform().affine_inverse()
	
	toolbox_hints.position = to_world * toolbox_hints.position
	control_bar_hints.position = to_world * control_bar_hints.position
	level_select_hints.position = to_world * level_select_hints.position


func trigger_control_hints(level_metadata: LevelMetadata) -> void:
	clear_guides()
	match level_metadata.control_hints:
		HINT_TYPES.NONE:
			set_build_hints(false)
			set_control_bar_hints(false)
		HINT_TYPES.BUILD:
			set_build_hints(true)
			set_control_bar_hints(false)
		HINT_TYPES.CONTROL_BAR:
			set_control_bar_hints(true)
			set_build_hints(false)
		HINT_TYPES.LEVEL_SWITCH:
			set_level_switch_hints()
			set_build_hints(false)
			set_control_bar_hints(false)
		HINT_TYPES.ROTATE_BLOCK:
			set_build_hints(false)
			set_control_bar_hints(false)
			set_rotate_block_hints()
		HINT_TYPES.DRAG:
			set_build_hints(false)
			set_control_bar_hints(false)
			set_drag_hints()
		_:
			pass

func on_load_from_scene(new_metadata: LevelMetadata) -> void:
	control_bar.on_load_from_scene(new_metadata)
	trigger_control_hints(new_metadata)


func set_build_hints(value:bool) -> void:
	toolbox_hints.set_highlight(value)
	if value:
		toolbox_hints.show_guides(toolbox_hints.main_hints, true)
	else:
		toolbox_hints.clear_guides()


func set_control_bar_hints(value:bool) -> void:
	control_bar_hints.set_highlight(value)
	if value:
		control_bar_hints.show_guides(control_bar_hints.main_hints, true)
	else:
		control_bar_hints.clear_guides()


func set_level_switch_hints() -> void:
	level_select_hints.show_guides(level_select_hints.main_hints, true)


func set_rotate_block_hints() -> void:
	toolbox_hints.show_guides(toolbox_hints.aux_hints, true)


func set_drag_hints() -> void:
	control_bar_hints.show_guides(control_bar_hints.aux_hints, true)


func clear_guides() -> void:
	toolbox_hints.clear_guides()
	control_bar_hints.clear_guides()
	level_select_hints.clear_guides()
