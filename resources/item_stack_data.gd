extends Resource
class_name ItemStackData


@export var interaction_tag: int


func equals(other: ItemStackData) -> bool:
	if other == null:
		return false
	return other.interaction_tag == interaction_tag
