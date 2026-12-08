extends Node


@export var m := 0.2
@export var k := 50.0
@export var damping := 0.9
@export var hover_target := 1.1
@export var pressed_target := 1.2
@export var epsilon := 0.1


var hover_t := 0.0
var pressed_t := 0.0
var velocity := 0.0
var value := 0.0


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if get_parent() is not Button:
		return
	var parent: Button = get_parent()
	var target := 1.0
	if not parent.disabled:
		if parent.button_pressed:
			target = pressed_target
		elif parent.is_hovered():
			target = hover_target
	var x = target - parent.offset_transform_scale.x
	if abs(x - target) < epsilon:
		x = target
	var f = k * x
	var a = f / m
	velocity *= pow(damping, delta * 60.0)
	velocity += a * delta
	parent.offset_transform_scale.x += velocity * delta
	parent.offset_transform_scale.y += velocity * delta
