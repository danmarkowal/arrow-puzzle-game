extends PanelContainer
class_name ContextualHelp


const HELP_LINE := preload("res://scenes/game/help_line.tscn")


@export var lines: Array[HelpLineResource]


@onready var help_lines: VBoxContainer = $HelpLines


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	for line in lines:
		var help_line = HELP_LINE.instantiate()
		help_line.data = line
		help_lines.add_child(help_line)
