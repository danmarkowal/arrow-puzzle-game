extends RefCounted
class_name Arrow


var position: Vector2i
var next_position: Vector2i
# NESW
var facing: int
var alive: bool = true


func _init(p_position: Vector2i = Vector2i.ZERO, p_facing: int = Constants.NORTH) -> void:
	position = p_position
	next_position = p_position
	facing = p_facing


static func cardinal_to_offset(cardinal_dir: int) -> Vector2i:
	if cardinal_dir == Constants.NORTH:
		return Vector2i(0, -1)
	elif cardinal_dir == Constants.EAST:
		return Vector2i(1, 0)
	elif cardinal_dir == Constants.SOUTH:
		return Vector2i(0, 1)
	else:
		return Vector2i(-1, 0)


static func get_opposite(dir: int) -> int:
	return posmod(dir + 2, 4)


func relative_to_cardinal(relative_dir: int) -> int:
	# posmod: GDScript's % keeps the sign, so a negative relative_dir
	# (e.g. LEFT = -1) would give a negative direction.
	return posmod(facing + relative_dir, 4)


func look(relative_dir: int = Constants.FORWARD) -> Vector2i:
	var cardinal_dir = relative_to_cardinal(relative_dir)
	return position + cardinal_to_offset(cardinal_dir)


func face(relative_dir: int = Constants.FORWARD) -> void:
	facing = relative_to_cardinal(relative_dir)
