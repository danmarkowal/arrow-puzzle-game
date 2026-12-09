extends Node2D
class_name SimulationManager

signal goal_reached
signal all_arrows_dead

const BLOCK_REGISTRY := preload("res://resources/block_registry.tres") as BlockRegistry

var arrows: Array[Arrow] = []

# Assigned in inspector
@export var level_data: LevelData

@export var obstacle_layer: TileMapLayer
@export var interactable_layer: TileMapLayer
@export var display_layer: TileMapLayer
@export var arrow_layer: TileMapLayer
@export var disabled_layer: TileMapLayer


func load_layer(src_layer: TileMapLayer) -> void:
	for cell in src_layer.get_used_cells():
		var atlas_coords: Vector2i = src_layer.get_cell_atlas_coords(cell)
		var block_rotation: int = src_layer.get_cell_alternative_tile(cell)
		var block := BLOCK_REGISTRY.get_block(atlas_coords)
		if block.atlas_coords == Constants.ARROW:
			arrows.push_back(Arrow.new(cell, block_rotation))
			continue
		if block.has_flags(BlockResource.TypeFlagBits.OBSTACLE):
			obstacle_layer.set_cell(cell, 0, block.atlas_coords, block_rotation)
		if block.has_flags(BlockResource.TypeFlagBits.INTERACTABLE):
			interactable_layer.set_cell(cell, 0, block.atlas_coords, block_rotation)
		display_layer.set_cell(cell, 0, block.atlas_coords, block_rotation)


# Aftr loading the user tiles in, we need to disable the blocks they wanted disabled.
func disable_disabled_blocks() -> void:
	for cell in level_data.level_cell_data:
		if level_data.is_disabled(cell):
			disable_block(cell)


func process_step() -> void:
	var moving: Array[Arrow] = []
	moving.assign(arrows)

	# Everyone decides where to go, then head-on swaps are resolved
	for arrow in moving:
		plan_move(arrow)
	resolve_swaps(moving)

	# Everyone moves at once, then arrows meeting on a tile collide
	for arrow in moving:
		if arrow.alive:
			arrow.position = arrow.next_position

	var destroyed: Array[Vector2i] = []
	queue_wall_breaks(moving, destroyed)
	resolve_collisions()

	var chain_fired: Dictionary = {}
	var batch: Array[Arrow] = moving
	var is_chain = false
	while true:
		var spawned = process_interactions(batch, is_chain, chain_fired, destroyed)
		drop_spawns_into_fired_splitters(spawned, chain_fired)
		if spawned.is_empty():
			break
		var children: Array[Arrow] = []
		for child in spawned.values():
			arrows.push_back(child)
			children.append(child)
		queue_wall_breaks(children, destroyed)
		resolve_collisions()
		batch = children
		is_chain = true

	for cell in destroyed:
		interactable_layer.erase_cell(cell)
		obstacle_layer.erase_cell(cell)
		display_layer.erase_cell(cell)
	
	if arrows.is_empty():
		all_arrows_dead.emit()


func on_load_from_scene() -> void:
	arrows.clear()
	clear_layers()


func clear_layers() -> void:
	# Logical layers
	interactable_layer.clear()
	obstacle_layer.clear()
	
	# Visible layers
	display_layer.clear()
	arrow_layer.clear()
	disabled_layer.clear()


# Applies tile effects to the given arrows. Obstacle tiles are only queued in
# `destroyed` so that several arrows hitting the same obstacle on one tick all die.
# Returns the spawned children (cell -> Arrow) from splitters.
#
# `is_chain` marks arrows spawned by a splitter this tick. A splitter may be
# triggered by chain-spawned arrows only once per tick (tracked in `chain_fired`),
# which keeps loops of splitters from chaining forever. Arrows that reached a
# splitter by normal movement always split
func process_interactions(p_arrows: Array[Arrow], is_chain: bool, chain_fired: Dictionary, destroyed: Array[Vector2i]) -> Dictionary:
	var spawn: Dictionary = {}
	for arrow in p_arrows:
		if not arrow.alive:
			continue
		var cell_type = interactable_layer.get_cell_atlas_coords(arrow.position)

		match cell_type:
			Constants.SPLITTER:
				if is_chain:
					if chain_fired.has(arrow.position):
						continue
					chain_fired[arrow.position] = true
				split_arrow(arrow, spawn)
			# Whether breakable walls should be destroyed is checked in queue wall breaks
			Constants.BREAKABLE_WALL, Constants.DESTROYER:
				kill_arrow(arrow)
			Constants.TELEPORTER:
				teleport_arrow(arrow, spawn)
			Constants.GOAL:
				goal_reached.emit()
			Constants.BUTTON, Constants.LEVER:
				handle_trigger_interaction(arrow, cell_type)
	return spawn


# Decide facing and destination for this tick. Does not move the arrow yet,
# so all arrows move simultaneously regardless of processing order
func plan_move(arrow: Arrow) -> void:
	if not is_free(arrow, Constants.FORWARD):
		var open_dirs: Array[int] = []
		for relative_dir in [Constants.RIGHT, Constants.LEFT]:
			if is_free(arrow, relative_dir):
				open_dirs.append(relative_dir)
		if len(open_dirs) == 1:
			arrow.face(open_dirs[0])
		else:
			arrow.face(Constants.BACK)
	# Boxed in: don't move forward if the selected direction is not free
	var target = arrow.look(Constants.FORWARD)
	arrow.next_position = target if is_free(arrow, Constants.FORWARD) else arrow.position


# Desired facing is a relative direction
func is_free(arrow: Arrow, relative_dir: int, spawned: bool = false) -> bool:
	var cell := arrow.look(relative_dir)
	var desired_facing := arrow.relative_to_cardinal(relative_dir)
	var cell_type: Vector2i = obstacle_layer.get_cell_atlas_coords(cell)
	# Assume that the cell alternative id corresponds to its cardinal facing
	# direction
	var cell_facing = obstacle_layer.get_cell_alternative_tile(cell)
	match cell_type:
		Constants.ONE_WAY_WALL, Constants.PLACEABLE_ONE_WAY_WALL:
			# We only want arrow to go through one-way walls if their facing direction is aligned
			return desired_facing == cell_facing
		Constants.BREAKABLE_WALL:
			# We only want arrows to be able to break a wall head-on
			return (not spawned) and relative_dir == Constants.FORWARD
		Constants.EMPTY:
			return true
	return false


# Arrows sharing a tile collide. Head-on pairs (opposite facings) fight, and the
# stronger survives with the difference. Any arrows still sharing the tile after
# that (side-on, same direction, or a survivor meeting a third arrow) are all
# destroyed, so no two arrows ever end up on the same tile
func resolve_collisions() -> void:
	var by_cell: Dictionary = {}
	for arrow in arrows:
		if not by_cell.has(arrow.position):
			by_cell[arrow.position] = []
		by_cell[arrow.position].append(arrow)
	for group in by_cell.values():
		if len(group) < 2:
			continue
		var pair = find_head_on_pair(group)
		while not pair.is_empty():
			fight(pair[0], pair[1])
			pair = find_head_on_pair(group)
		var remaining: Array[Arrow] = []
		for arrow in group:
			if arrow.alive:
				remaining.append(arrow)
		if len(remaining) > 1:
			for arrow in remaining:
				kill_arrow(arrow)


func find_head_on_pair(group: Array) -> Array:
	for i in range(len(group)):
		var a: Arrow = group[i]
		if not a.alive:
			continue
		for j in range(i + 1, len(group)):
			var b: Arrow = group[j]
			if b.alive and b.facing == Arrow.get_opposite(a.facing):
				return [a, b]
	return []


# Head-on fight: the stronger arrow survives with the absolute difference
# Equal values destroy both
func fight(a: Arrow, b: Arrow) -> void:
	var diff = a.value - b.value
	if diff > 0:
		a.value = diff
		kill_arrow(b)
	elif diff < 0:
		b.value = - diff
		kill_arrow(a)
	else:
		kill_arrow(a)
		kill_arrow(b)


# Two arrows about to swap tiles would pass through each other: that's a head-on hit
func resolve_swaps(p_arrows: Array[Arrow]) -> void:
	for i in range(len(p_arrows)):
		var a = p_arrows[i]
		for j in range(i + 1, len(p_arrows)):
			if not a.alive:
				break
			var b = p_arrows[j]
			if not b.alive:
				continue
			if a.position != a.next_position \
					and a.next_position == b.position \
					and b.next_position == a.position:
				fight(a, b)


# Removes the splitting arrow and records its children in `spawn`
# (cell -> Arrow). Children landing on the same tile are combined into one arrow
# whose value is the sum of theirs. Children inherit the parent's value
func split_arrow(arrow: Arrow, spawn: Dictionary) -> void:
	var relative_dirs: Array[int] = [Constants.FORWARD, Constants.LEFT, Constants.RIGHT]
	for relative_dir in relative_dirs:
		if not is_free(arrow, relative_dir, true):
			continue
		var pos = arrow.look(relative_dir)
		var child = Arrow.new(pos, arrow.relative_to_cardinal(relative_dir), arrow.value)
		if spawn.has(pos):
			spawn[pos].absorb(child)
		else:
			spawn[pos] = child
	kill_arrow(arrow)


func kill_arrow(arrow: Arrow) -> void:
	arrow.alive = false
	arrows.erase(arrow)


# Performs similar behaviour to a splitter, except the exit is on the other side of the portal
func teleport_arrow(arrow: Arrow, spawn: Dictionary) -> void:
	# We assume that the arrow is inside the teleporter block
	var portal_coords := arrow.position
	var cell_data := level_data.level_cell_data
	# Fetch tag of this portal
	var tag = cell_data.get(portal_coords).interaction_tag

	# Find its corresponding portal
	var other_portal_coords = null

	for key in cell_data.keys():
		if cell_data[key].cell_type_id == Constants.TELEPORTER:
			if cell_data[key].interaction_tag == tag and key != portal_coords:
				# If other portal has already been found, then we have more than 2 portals on the same tag
				if other_portal_coords != null:
					push_error("ERROR: More than 2 portals on one tag.")
				else:
					other_portal_coords = key

	if other_portal_coords == null:
		push_error("ERROR: No matching portal found.")
		return

	# Imaginary arrow sitting on the exit portal, facing the same way as the incoming arrow
	var exit_arrow := Arrow.new(other_portal_coords, arrow.facing, arrow.value)

	var output_block: Vector2i = exit_arrow.look(Constants.FORWARD)
	var output_facing: int = exit_arrow.facing
	var can_teleport := true

	if not is_free(exit_arrow, Constants.FORWARD, true):
		# Forward is blocked: check left, right and back of the exit portal
		var left_free := is_free(exit_arrow, Constants.LEFT, true)
		var right_free := is_free(exit_arrow, Constants.RIGHT, true)
		var back_free := is_free(exit_arrow, Constants.BACK, true)

		if left_free and right_free:
			# Left and right free, back free: Bounce
			if back_free:
				output_block = exit_arrow.look(Constants.BACK)
				output_facing = exit_arrow.relative_to_cardinal(Constants.BACK)
			# Left and right free, back not free: Don't teleport
			else:
				print("Can't teleport from here, blocked everywhere.")
				can_teleport = false
		elif left_free:
			output_block = exit_arrow.look(Constants.LEFT)
			output_facing = exit_arrow.relative_to_cardinal(Constants.LEFT)
		elif right_free:
			output_block = exit_arrow.look(Constants.RIGHT)
			output_facing = exit_arrow.relative_to_cardinal(Constants.RIGHT)
		else:
			# Teleporter is surrounded
			can_teleport = false

	if can_teleport:
		# Arrow that will be spawned
		var child := Arrow.new(output_block, output_facing, arrow.value)

		# Spawn arrow
		if spawn.has(output_block):
			spawn[output_block].absorb(child)
		else:
			spawn[output_block] = child

		kill_arrow(arrow)


func queue_wall_breaks(p_arrows: Array[Arrow], destroyed: Array[Vector2i]) -> void:
	for arrow in p_arrows:
		if not arrow.alive:
			continue
		if interactable_layer.get_cell_atlas_coords(arrow.position) == Constants.BREAKABLE_WALL \
				and not destroyed.has(arrow.position):
			destroyed.append(arrow.position)


func drop_spawns_into_fired_splitters(spawn: Dictionary, chain_fired: Dictionary) -> void:
	for cell in spawn.keys():
		if chain_fired.has(cell) \
				and interactable_layer.get_cell_atlas_coords(cell) == Constants.SPLITTER:
			spawn.erase(cell)


func cell_occupied(cell:Vector2i) -> bool:
	# Player cannot place blocks in occupied cells
	# Doesn't check the user layer - players CAN overwrite their own blocks to replace them.
	var layers = [interactable_layer, obstacle_layer, arrow_layer, disabled_layer]
	for layer in layers:
		if layer.get_cell_atlas_coords(cell) != Constants.EMPTY:
			return true

	return false


func handle_trigger_interaction(arrow: Arrow, cell_type:Vector2i) -> void:
	var trigger_position: Vector2i = arrow.position

	# Need to: Find its corresponding linked block
	# Then trigger that block
	var tag = level_data.get_tag_at(trigger_position)

	var matching_blocks: Array[Vector2i] = level_data.find_blocks_of_tag(tag)
	
	# We dont want triggers triggering other triggers with the same tag
	# Suppose we want to have 2 buttons linked to the same block
	# So we clear out other buttons, and also this trigger so it doesnt (always) toggle itself
	var to_clean: Array[int] # queue of indices to remove (remove right to left)
	for i in range (len(matching_blocks)):
		var cell_pos: Vector2i = matching_blocks[i]
		var matching_cell_type: Vector2i = level_data.get_block_data_at(cell_pos).cell_type_id
		if matching_cell_type in [Constants.BUTTON, Constants.LEVER]:
			to_clean.append(i)
	
	to_clean.reverse()
	for index in to_clean:
		matching_blocks.remove_at(index)


	if not matching_blocks:
		push_error("Trigger at position ", trigger_position, " has no matching linked block")
	else:
		# There could be multiple blocks linked to the trigger, trigger them all
		for block_pos in matching_blocks:
			# Check every block except the trigger itself
			if block_pos == trigger_position:
				continue
			toggle_block(block_pos)
		
		# If trigger is a button (not lever), it gets disabled after use
		if cell_type == Constants.BUTTON:
			toggle_block(trigger_position)
		else:
			flip_lever(trigger_position)


# If in disabled layer, enable (move back to obstacle or interactable based on cell type)
# If in enabled layer, disable (move to disabled layer)
func toggle_block(cell:Vector2i) -> void:
	var is_disabled: bool = cell in disabled_layer.get_used_cells()
	if is_disabled:
		enable_block(cell)
	else:
		disable_block(cell)


func enable_block(cell: Vector2i) -> void:
	if cell not in disabled_layer.get_used_cells():
		return

	# If cell is disabled, we can fetch its atlas coords from disabled_layer
	var cell_type: Vector2i = disabled_layer.get_cell_atlas_coords(cell)
	var block_resource: BlockResource = BLOCK_REGISTRY._atlas_lookup[cell_type]

	var is_obstacle: bool = false
	var is_interactable: bool = false
	if block_resource.has_flags(BlockResource.TypeFlagBits.OBSTACLE):
		is_obstacle = true
	if block_resource.has_flags(BlockResource.TypeFlagBits.INTERACTABLE):
		is_interactable = true

	# Copy into respective layer(s)
	if is_obstacle:
		Helpers.copy_cell(cell, disabled_layer, obstacle_layer)
	if is_interactable:
		Helpers.copy_cell(cell, disabled_layer, interactable_layer)	
	
	Helpers.copy_cell(cell, disabled_layer, display_layer)	


	# If the wall "pops in" over an arrow, we kill the arrow
	for arrow in arrows:
		if arrow.position == cell:
			kill_arrow(arrow)

	# Delete from disabled layer
	disabled_layer.erase_cell(cell)


func disable_block(cell: Vector2i) -> void:
	var cell_type: Vector2i
	if cell in interactable_layer.get_used_cells():
		cell_type = interactable_layer.get_cell_atlas_coords(cell)
	elif cell in obstacle_layer.get_used_cells():
		cell_type = obstacle_layer.get_cell_atlas_coords(cell)
	else:
		return

	var block_resource: BlockResource = BLOCK_REGISTRY._atlas_lookup[cell_type]

	var is_obstacle: bool = false
	var is_interactable: bool = false

	if block_resource.has_flags(BlockResource.TypeFlagBits.OBSTACLE):
		is_obstacle = true
	if block_resource.has_flags(BlockResource.TypeFlagBits.INTERACTABLE):
		is_interactable = true

	display_layer.erase_cell(cell)
	# Disable -> Remove from its layer(s) and copy to disabled layer
	if is_obstacle:
		Helpers.copy_cell(cell, obstacle_layer, disabled_layer)
		obstacle_layer.erase_cell(cell)

	if is_interactable:
		if not is_obstacle:
			# If we already copied it above, don't need to copy it again
			Helpers.copy_cell(cell, interactable_layer, disabled_layer)	
		interactable_layer.erase_cell(cell)

func flip_lever(lever_pos: Vector2i) -> void:
	print("flipping lever mate")
	var alternate_id = interactable_layer.get_cell_alternative_tile(lever_pos)
	# If not flipped, flip it
	if not alternate_id & TileSetAtlasSource.TRANSFORM_FLIP_V:
		interactable_layer.set_cell(lever_pos, 0, Constants.LEVER, alternate_id | TileSetAtlasSource.TRANSFORM_FLIP_V)
		display_layer.set_cell(lever_pos, 0, Constants.LEVER, alternate_id | TileSetAtlasSource.TRANSFORM_FLIP_V)
	# If flipped, unflip
	else:
		interactable_layer.set_cell(lever_pos, 0, Constants.LEVER, 0)
		display_layer.set_cell(lever_pos, 0, Constants.LEVER, 0)
