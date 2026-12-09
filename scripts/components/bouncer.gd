extends Node


@export var bpm := 120.0
@export var min_scale := 1.0
@export var max_scale := 1.1


var parent: Control = null
var animation_t := 0.0


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if get_parent() is not Control:
		return
	parent = get_parent()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if parent == null:
		return
	var f = bpm / 60.0
	var t = pow(sin(TAU * f * animation_t), 2.0)
	var x = lerp(min_scale, max_scale, t)
	parent.offset_transform_scale.x = x
	parent.offset_transform_scale.y = x
	animation_t += delta
