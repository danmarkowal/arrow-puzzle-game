extends Button
class_name JuicyButton


const UI_HOVER_SOUND = preload("res://audio/ui_hover.wav")


@export var m := 0.2
@export var k := 50.0
@export var damping := 0.9
@export var hover_target := 1.1
@export var pressed_target := 1.2


var hover_t := 0.0
var pressed_t := 0.0
var v := 0.0


func _on_mouse_entered() -> void:
	$SfxPlayer.stream = UI_HOVER_SOUND
	$SfxPlayer.play()
	

func _process(delta: float) -> void:
	var target := 1.0
	if not disabled:
		if button_pressed:
			target = pressed_target
		elif is_hovered():
			target = hover_target
	var x = target - offset_transform_scale.x
	var f = k * x
	var a = f / m
	v *= pow(damping, delta * 60.0)
	v += a * delta
	offset_transform_scale.x += v * delta
	offset_transform_scale.y += v * delta
