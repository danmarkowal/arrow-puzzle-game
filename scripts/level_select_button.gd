extends Button
class_name LevelSelectButton


@export var level_index: int
@export var padlock_anim_freq: float = 5.0
@export var padlock_anim_decay: float = 1.0
@export var padlock_anim_magnitude: float = 16.0
@export var epsilon: float = 0.1


@onready var padlock: TextureRect = $Padlock


var padlock_anim_t := -1.0


func _ready() -> void:
	if not disabled:
		padlock.hide()
	text = "Level %s" % (level_index + 1)


func _gui_input(event: InputEvent) -> void:
	if not disabled:
		return # normal buttons use the regular pressed signal
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		padlock_anim_t = 0.0
	elif event is InputEventScreenTouch and event.pressed:
		padlock_anim_t = 0.0
		

func _process(delta: float) -> void:
	if not disabled or padlock_anim_t < 0.0:
		return
	var x = padlock_anim_magnitude * exp(-padlock_anim_decay * padlock_anim_t) * sin(TAU * padlock_anim_freq * padlock_anim_t)
	if abs(x) < epsilon:
		x = 0.0
	padlock.offset_transform_position.x = x
	padlock_anim_t += delta
