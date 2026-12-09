extends Node


func play() -> void:
	if not $AudioStreamPlayer.playing:
		$AudioStreamPlayer.play()
