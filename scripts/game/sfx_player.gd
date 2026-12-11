extends Node
class_name SfxPlayer


const LEVEL_SFX_PLAYER := preload("res://scenes/components/level_sfx_player.tscn")



@export var max_polyphony: int = 3


@onready var editor_sfx_player = $EditorSfxPlayer
@onready var ui_sfx_player = $UiSfxPlayer
@onready var level_sfx_players = $LevelSfxPlayers


var parent: GameController
var sfx_queue: Dictionary[int, LevelSfx] = {}


enum SoundType {
	EDITOR,
	UI
}


func _ready() -> void:
	if get_parent() is GameController:
		parent = get_parent()
	for i in max_polyphony:
		var level_sfx_player := LEVEL_SFX_PLAYER.instantiate()
		level_sfx_players.add_child(level_sfx_player)


# Queues a sound effect to be played at the end of the step
func queue_level_sound(level_sfx: LevelSfx) -> void:
	if parent == null or parent.in_main_menu:
		return
	sfx_queue[level_sfx.priority] = level_sfx


# Plays the highest-priority sound effect, if any, and clears the SFX queue
func flush_level_sounds() -> void:
	# Sort sounds by priority
	var sfx = sfx_queue.values()
	sfx.sort_custom(func(a: LevelSfx, b: LevelSfx):
		return a.priority > b.priority)

	# Pop the highest priority sfx
	var sfx_to_play: Array[LevelSfx] = []
	for i in min(max_polyphony, sfx.size()):
		sfx_to_play.append(sfx.pop_back())
	
	for i in sfx_to_play.size():
		var level_sfx := sfx_to_play[i]
		var sfx_player := level_sfx_players.get_child(i)
		sfx_player.stream = level_sfx.stream
		sfx_player.play()
		
	clear_level_sounds()


func clear_level_sounds() -> void:
	sfx_queue.clear()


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
		SoundType.UI:
			return ui_sfx_player
	push_error("Invalid sound type.")
	return null
