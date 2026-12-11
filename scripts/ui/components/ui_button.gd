extends Button


@export var is_positive: bool = true


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$ButtonSfxPlayer.is_positive = is_positive
