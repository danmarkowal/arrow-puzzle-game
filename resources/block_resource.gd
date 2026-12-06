extends Resource
class_name BlockResource


enum TypeFlagBits {
	NONE = 0,
	# These are added to the obstacle layer and included in the navigation scan (start of step)
	OBSTACLE = 1 << 0,
	# These are added to the interactable layer and included in the interaction scan (end of step)
	INTERACTABLE = 1 << 1
}


# This is like the ID of the block
@export var atlas_coords: Vector2i
# The name in Title Case
@export var name: String
# The type detemines which layer the block is placed on
@export_flags("Obstacle", "Interactable") var flags: int
# Whether this block is placeable by the player
@export var placeable: bool
# Rotatable blocks must have alternative tiles set
@export var rotatable: bool


func has_flags(p_flags: TypeFlagBits) -> bool:
	return flags & p_flags != 0
