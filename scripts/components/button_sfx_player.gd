extends Node


const UI_HOVER_SOUND := preload("res://audio/ui_hover.wav")
const POS_SOUND := preload("res://audio/play.wav")
const NEG_SOUND := preload("res://audio/negative.wav")


@export var play_hover_sound: bool = true
@export var play_pressed_sound: bool = false
@export var is_positive: bool = true


var parent: Control


func _ready() -> void:
	if get_parent() is not Control:
		return
	parent = get_parent()
	parent.mouse_entered.connect(_on_parent_mouse_entered)
	if parent is Button:
		parent.pressed.connect(_on_pressed)


func _on_parent_mouse_entered() -> void:
	if (parent is Button and parent.disabled) or not play_hover_sound:
		return
	UiSfxPlayer.play(UI_HOVER_SOUND)
	
	
func _on_pressed() -> void:
	if not play_pressed_sound:
		return
	var stream: AudioStream
	if is_positive:
		stream = POS_SOUND
	else:
		stream = NEG_SOUND
	UiSfxPlayer.play(stream)
