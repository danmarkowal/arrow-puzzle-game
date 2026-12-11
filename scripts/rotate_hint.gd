extends Control


@export var panel: PanelContainer
@export var action: String


@onready var block := %Block


const ui := preload("res://scenes/ui/components/ui_hints.tscn")


var rotation_tween: Tween
var start_rotation: float

func _ready() -> void:
	block.pivot_offset = block.size / 2.0
	start_spin()
	var ui := get_parent() as UIHints
	if ui:
		ui.stopped.connect(stop_spin)


func start_spin() -> void:
	start_rotation = block.rotation
	rotation_tween = create_tween().set_loops()
	rotation_tween.tween_property(block, "rotation", deg_to_rad(90), 0.4).as_relative()
	rotation_tween.tween_interval(0.5)


func stop_spin() -> void:
	if rotation_tween:
		rotation_tween.kill()
	block.rotation = start_rotation
