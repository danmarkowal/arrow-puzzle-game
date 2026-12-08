extends Node


@onready var sfx_player: AudioStreamPlayer = $SfxPlayer


var parent: Button


func _ready() -> void:
	if get_parent() is not Button:
		return
	parent = get_parent()
	parent.mouse_entered.connect(_on_parent_mouse_entered)
	

func _on_parent_mouse_entered() -> void:
	if parent.disabled:
		return
	sfx_player.play()
