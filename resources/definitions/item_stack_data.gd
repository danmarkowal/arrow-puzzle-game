extends Resource
class_name ItemStackData


@export var interaction_tag: int = -1

func _init(tag:int = -1) -> void:
	interaction_tag = tag


func equals(other: ItemStackData) -> bool:
	if other == null:
		return false
	return other.interaction_tag == interaction_tag
