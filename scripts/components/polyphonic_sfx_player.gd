extends Node


@export var polyphony: int = 4
@export var bus: String = "Master"


# Ordered by last use, 0 is the least recently used
var _lru: Array[AudioStreamPlayer] = []


func _ready() -> void:
	# UI sounds should still play while the game is paused
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in polyphony:
		var player := AudioStreamPlayer.new()
		player.bus = bus
		add_child(player)
		_lru.append(player)


func play(stream: AudioStream) -> void:
	var player := _acquire()
	player.stream = stream
	player.play()


func stop_all() -> void:
	for player in _lru:
		player.stop()


func _acquire() -> AudioStreamPlayer:
	var chosen: AudioStreamPlayer = _lru[0]
	for player in _lru:
		if not player.playing:
			chosen = player
			break
	_lru.erase(chosen)
	_lru.append(chosen)
	return chosen
