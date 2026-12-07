extends Resource
class_name ItemStack


@export var block: BlockResource
@export var count := 0
@export var data: ItemStackData = null

func get_interaction_tag() -> int:
	if not data:
		return -1
	return data.interaction_tag

func get_links_to() -> Vector2i:
	if not data:
		push_error("Tried to get link on a stack with no linking data")
		return Vector2.ZERO
	return data.links_to.atlas_coords