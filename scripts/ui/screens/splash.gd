extends Control


const START_MENU: PackedScene = preload("res://scenes/ui/screens/start_menu.tscn")


@export var splashes: Array[PackedScene]
@export var skip_tip_bounce_speed := 1.0
@export var skip_tip_bounce_amplitude := 16.0


var current := 0
var skip_tip_anim_t := 0.0


func _ready() -> void:
	$SkipTip/AnimationPlayer.play("slide_in")
	next_screen()


func _process(delta: float) -> void:
	# Bounce the skip tip
	if not $SkipTip/AnimationPlayer.is_playing():
		$SkipTip.offset_transform_position.y = -skip_tip_bounce_amplitude * abs(sin(2.0 * PI * skip_tip_bounce_speed * skip_tip_anim_t))
		skip_tip_anim_t += delta


func next_screen() -> void:
	# Load main menu if all splashes have been shown
	if current >= splashes.size():
		get_tree().change_scene_to_packed(START_MENU)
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
