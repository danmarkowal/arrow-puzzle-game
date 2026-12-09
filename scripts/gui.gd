extends Control
class_name GUI


@onready var toolbox := $Toolbox as Toolbox
@onready var control_bar := $ControlBar as ControlBar
@onready var stats := $Stats as Stats
@onready var pause_button := $PauseButton
@onready var level_select := $LevelSelect
@onready var link_mode_button := control_bar.link_mode_button

enum HINT_TYPES {
	NONE,
	CONTROL_BAR,
	BUILD
}


func trigger_control_hints(level: Level) -> void:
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
	var toolbox_hints:UIHints = toolbox.get_node("UIHints")
	toolbox_hints.set_highlight(value)


func set_control_bar_hints(value:bool) -> void:
	var control_bar_hints:UIHints = control_bar.get_node("UIHints")
	control_bar_hints.set_highlight(value)

	
