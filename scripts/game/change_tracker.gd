extends RefCounted

class_name ChangeTracker

const MAX_CHANGES: int = 20

var added: Array[Cell]
var removed: Array[Cell]
static var change_stack: Array[ChangeTracker]


func _init(p_added: Array[Cell], p_removed: Array[Cell]):
	added = p_added
	removed = p_removed


static func push_change(change: ChangeTracker) -> void:
	if change_stack.size() == MAX_CHANGES:
		change_stack.pop_front()
	
	change_stack.append(change)


static func pop_change() -> ChangeTracker:
	return change_stack.pop_back()
