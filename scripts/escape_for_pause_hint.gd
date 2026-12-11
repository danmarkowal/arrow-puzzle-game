extends Control

@export var key_icon: PanelContainer
@export var panel: PanelContainer
@export var action: String 


func _ready() -> void:
	key_icon.input_action = action
