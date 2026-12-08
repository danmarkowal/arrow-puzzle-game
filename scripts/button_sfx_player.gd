extends Node


@onready var sfx_player: AudioStreamPlayer = $SfxPlayer


var parent: Control


func _ready() -> void:
	if get_parent() is not Control:
		return
	parent = get_parent()
	parent.mouse_entered.connect(_on_parent_mouse_entered)
	

func _on_parent_mouse_entered() -> void:
	if parent is Button and parent.disabled:
		return
	sfx_player.play()
