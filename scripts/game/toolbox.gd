extends Control
class_name Toolbox


const BLOCK_BUTTON_SCENE := preload("res://scenes/ui/components/block_button.tscn")


var selected_stack_index: int = -1
var block_rotation: int = Constants.NORTH

var item_stacks: Array[ItemStack] = []
var remaining: Array[int] = []
var buttons: Array[Button] = []
var button_group := ButtonGroup.new()


# For control hints
var is_highlighted: bool = false
var breathe_time: float = 0.0
var is_resetting: bool = false

var reset_speed: float = 2.0

@export var default_panel_style: StyleBoxFlat
@export var highlighted_panel_style: StyleBoxFlat

@export var panel_container: PanelContainer

@export var buttons_container: PanelContainer
@export var buttons_parent: HBoxContainer
@export var contextual_help: ContextualHelp


func init(p_item_stacks: Array[ItemStack]) -> void:
	if len(p_item_stacks) > 9:
		push_error("Can only have up to 9 item stacks per level")
	
	deselect()
	block_rotation = Constants.NORTH
	
	# Remove existing buttons
	for child in buttons_parent.get_children():
		buttons_parent.remove_child(child)
		child.queue_free()
	buttons.clear()

	item_stacks = p_item_stacks
	item_stacks.sort_custom(
		func(a: ItemStack, b: ItemStack):
			return a.count > b.count
	)
	remaining.assign(p_item_stacks.map(func(x): return x.count)) # Converts to typed array

	# Create new buttons
	for i in len(item_stacks):
		var stack := item_stacks[i]

		# Create the button
		var button = BLOCK_BUTTON_SCENE.instantiate()
		button.item_stack = stack
		button.index = i
		button.button_group = button_group
		button.toggle_mode = true
		button.stack_selected.connect(_on_stack_selected)

		# Add it
		buttons_parent.add_child(button)
		buttons.push_back(button)
		button.display_count(remaining[i])
	
	# Don't want to show the toolbox if we have no items
	if buttons.is_empty():
		hide()
	else:
		show()


func _process(_delta: float) -> void:
	var hovered = buttons_container.get_global_rect().has_point(
		buttons_container.get_global_mouse_position()
	)
	contextual_help.visible = hovered


func reset() -> void:
	for i in len(item_stacks):
		remaining[i] = item_stacks[i].count
		buttons[i].display_count(remaining[i])


func get_num_used_blocks() -> int:
	var sum: int = 0
	for i in len(item_stacks):
		sum += item_stacks[i].count - remaining[i]
	return sum


func get_buttons() -> Array[Button]:
	return buttons


func has_remaining() -> bool:
	if not is_stack_selected():
		return false
	return remaining[selected_stack_index] > 0


func is_stack_selected() -> bool:
	return selected_stack_index != -1


func get_selected_stack() -> ItemStack:
	if not is_stack_selected():
		return null
	return item_stacks[selected_stack_index]


func get_selected_block() -> BlockResource:
	if not is_stack_selected():
		return null
	return item_stacks[selected_stack_index].block


func change_count(index: int, delta: int) -> void:
	if index < 0 or index >= len(remaining):
		return
	remaining[index] += delta
	buttons[index].display_count(remaining[index])


func change_block_count(block: BlockResource, data: ItemStackData, delta: int) -> void:
	# Find the index of the item stack of this block
	# We also consider the data, such as a portal's tag
	var index = item_stacks.find_custom(
		func(stack: ItemStack):
			# Firstly, the blocks must match
			if stack.block != block:
				return false
			# If both the stack data and block data are null, we have a match (most blocks)
			# We also match if the stack data is the same (portals and such)
			if not stack.data:
				return not data
			return stack.data.equals(data)
	)
	# No stacks with the same tag. This only happens for devs who have changed tags after placing, this should then restore to the untagged stack.
	if index == -1:
		index = item_stacks.find_custom(
			func(stack: ItemStack):
				return stack.block == block and stack.get_interaction_tag() == -1
		)

	change_count(index, delta)


func change_selected_count(delta: int) -> void:
	change_count(selected_stack_index, delta)


func select(index: int) -> void:
	selected_stack_index = index
	block_rotation = Constants.NORTH


func deselect() -> void:
	if is_stack_selected():
		buttons[selected_stack_index].button_pressed = false
	selected_stack_index = -1


func rotate_block(direction: int) -> void:
	if not is_stack_selected() or not get_selected_block().rotatable:
		return
	block_rotation += direction
	if block_rotation < 0: block_rotation = 3
	block_rotation %= 4


func on_linking_mode_changed(enabled: bool) -> void:
	deselect()
	visible = not enabled and not buttons.is_empty()


func _on_stack_selected(index: int) -> void:
	if selected_stack_index == index:
		deselect()
		return
	select(index)
