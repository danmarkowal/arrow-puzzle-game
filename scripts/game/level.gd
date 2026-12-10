extends Node2D
class_name Level


@export var item_stacks: Array[ItemStack]
@export_multiline var notes: String
@export var is_tutorial: bool
@export var dev_only: bool = false
@export var control_hints: GUI.HINT_TYPES = GUI.HINT_TYPES.NONE

@export var level_to_edit: PackedScene = null

func init() -> void:
	for stack in item_stacks:
		if not stack.block.placeable:
			# Any block is placeable in dev mode
			if dev_only:
				continue
			push_error("Block '", stack.block.name, "' is not placeable by the player")
		if not is_count_valid(stack.count):
			push_error("Block '", stack.block.name, "' has an invalid count of ", stack.count)


func is_count_valid(count: int) -> bool:
	return count > 0 and count < 1000
