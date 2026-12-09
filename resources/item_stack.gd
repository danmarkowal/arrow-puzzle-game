extends Resource
class_name ItemStack


@export var block: BlockResource
@export var count := 0
@export var data: ItemStackData = null


func get_interaction_tag() -> int:
	if not data:
		return -1
	return data.interaction_tag
