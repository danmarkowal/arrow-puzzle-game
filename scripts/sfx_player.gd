extends Node
class_name SfxPlayer


@onready var editor_sfx_player = $EditorSfxPlayer
@onready var level_sfx_player = $LevelSfxPlayer
@onready var ui_sfx_player = $UiSfxPlayer


var parent: MazeController


enum SoundType {
	EDITOR,
	LEVEL,
	UI
}


func _ready() -> void:
	if get_parent() is MazeController:
		parent = get_parent()


func play_sound(sound_type: SoundType, audio_stream: AudioStream, pitch_variation: float = 0.0) -> void:
	# Don't play sounds in the main menu
	if parent == null or parent.in_main_menu:
		return
	var player := _get_stream_player(sound_type)
	if player == null:
		return
	player.stream = audio_stream
	# Vary the pitch to give sounds some variation (Minecraft trick)
	if pitch_variation != 0.0:
		var rand_pitch = (1.0 - pitch_variation / 2.0) + randf_range(0.0, pitch_variation)
		player.pitch_scale = rand_pitch
	else:
		player.pitch_scale = 1.0
	player.play()


func _get_stream_player(sound_type: SoundType) -> AudioStreamPlayer:
	match sound_type:
		SoundType.EDITOR:
			return editor_sfx_player
		SoundType.LEVEL:
			return level_sfx_player
		SoundType.UI:
			return ui_sfx_player
	push_error("Invalid sound type.")
	return null
