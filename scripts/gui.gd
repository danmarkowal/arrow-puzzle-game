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
		HINT_TYPES.CONTROL_BAR:
			set_control_bar_hints(true)
		_:
			pass
	
func set_build_hints(value:bool) -> void:
	print("TEMP: Build hints enabled for this level")
	pass

func set_control_bar_hints(value:bool) -> void:
	print("TEMP: Control bar hints enabled for this level")
	control_bar.set_highlight(value)
	pass

	
