extends Button


# This script wouldn't be necessary if Godot had an option to enable focus styles
# on a SINGLE BUTTON rather than globally
var _normal_style: StyleBoxFlat
var _hover_style: StyleBoxFlat
var _press_style: StyleBoxFlat
var _focus_style: StyleBoxFlat


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	_normal_style = get_theme_stylebox("normal")
	_hover_style = get_theme_stylebox("hover")
	_press_style = get_theme_stylebox("press")
	_focus_style = get_theme_stylebox("normal").duplicate()
	_focus_style.set_border_width_all(4)
	focus_entered.connect(func():
		add_theme_stylebox_override("normal", _focus_style)
		add_theme_stylebox_override("hover", _focus_style)
		add_theme_stylebox_override("press", _focus_style))
	focus_exited.connect(func():
		add_theme_stylebox_override("normal", _normal_style)
		add_theme_stylebox_override("hover", _hover_style)
		add_theme_stylebox_override("press", _focus_style))
