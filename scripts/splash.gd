extends Control

@export var splashes: Array[PackedScene]

var current := 0


func _ready() -> void:
	next_screen()
	

func next_screen() -> void:
	# Load main menu if all splashes have been shown
	if current >= splashes.size():
		get_tree().change_scene_to_file("res://scenes/start_menu.tscn")
		return
	# Clear current splash
	for child in $CurrentSplash.get_children():
		$CurrentSplash.remove_child(child)
		child.queue_free()
	# Instantiate
	var splash = splashes[current].instantiate()
	$CurrentSplash.add_child(splash)
	$SplashTimer.start(splash.duration)
	current += 1


func _on_splash_timer_timeout() -> void:
	next_screen()
	
	
func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		next_screen()
