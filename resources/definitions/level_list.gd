extends Resource

class_name LevelList

@export var levels: Array[PackedScene]

func _ready() -> void:
	pass

func is_dev_level(index: int) -> bool:
	var level_scene: PackedScene = levels[index]
	var instance: Level = level_scene.instantiate()
	var result = instance.metadata.dev_only    
	instance.free()
	return result
	
