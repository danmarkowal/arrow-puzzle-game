extends Control
class_name GUI


@onready var toolbox := $Toolbox as Toolbox
@onready var control_bar := $ControlBar as ControlBar
@onready var stats := $Stats as Stats
@onready var pause_button := $PauseButton
@onready var level_select := $LevelSelect
@onready var link_mode_button := control_bar.link_mode_button
@onready var toolbox_hints:UIHints = toolbox.get_node("UIHints")
@onready var control_bar_hints:UIHints = control_bar.get_node("UIHints")

enum HINT_TYPES {
	NONE,
	CONTROL_BAR,
	BUILD
}

func trigger_control_hints(level: Level) -> void:
	clear_guides()
	match level.control_hints:
		HINT_TYPES.NONE:
			set_build_hints(false)
			set_control_bar_hints(false)
		HINT_TYPES.BUILD:
			set_build_hints(true)
			set_control_bar_hints(false)
		HINT_TYPES.CONTROL_BAR:
			set_control_bar_hints(true)
			set_build_hints(false)
		_:
			pass
	
func set_build_hints(value:bool) -> void:
	toolbox_hints.set_highlight(value)
	if value:
		toolbox_hints.show_guides()
	else:
		toolbox_hints.clear_guides()

func set_control_bar_hints(value:bool) -> void:
	control_bar_hints.set_highlight(value)
	if value:
		control_bar_hints.show_guides()
	else:
		control_bar_hints.clear_guides()

func clear_guides() -> void:
	toolbox_hints.clear_guides()
	control_bar_hints.clear_guides()
