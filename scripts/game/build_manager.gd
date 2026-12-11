extends Node2D
class_name BuildManager

signal link_tag_changed(new_tag: int)
signal linking_mode_changed(enabled: bool)


const BLOCK_REGISTRY: BlockRegistry = preload("res://resources/block_registry.tres")
const MAZE_TILE_SET := preload("res://resources/maze_tile_set.tres") as TileSet


const PLACE_BLOCK_SOUND = preload("res://audio/place_block.wav")
const REMOVE_BLOCK_SOUND = preload("res://audio/remove_block.wav")
const CLEAR_SOUND = preload("res://audio/clear.wav")


var action: ActionType = ActionType.NONE

var linking_mode: bool = false
var current_link_tag: int = 0

var in_main_menu: bool = false
var editable: bool = true
var gui: GUI
var camera: InputCam

var curr_level_dev_only: bool = false


@onready var in_dev: bool = OS.is_debug_build()

@export var sfx_player: SfxPlayer
@export var level_data: LevelData
@export var simulation_manager: SimulationManager
@export var particle_manager: ParticleManager

@export var selection_layer: SelectionLayer
@export var build_area_layer: TileMapLayer
@export var user_layer: TileMapLayer

enum ActionType {
	NONE = -1,
	PLACE_BLOCK,
	DELETE_BLOCK,
	PLACE_TAG,
	CLEAR_TAG,
	DISABLE_BLOCK,
	ENABLE_BLOCK
}


func on_load_from_scene(new_metadata: LevelMetadata) -> void:
	link_tag_changed.emit(current_link_tag)
	linking_mode = false
	linking_mode_changed.emit(linking_mode)
	curr_level_dev_only = new_metadata.dev_only
	editable = true
	snap_back_selected_cells()
	
	build_area_layer.visible = true
	user_layer.visible = true


func initialise(p_gui: GUI, p_camera: InputCam):
	gui = p_gui
	camera = p_camera


func _process(_delta: float) -> void:
	if in_main_menu:
		return
		
	process_mouse_edit()
	
	if not camera.is_dragging() and editable:
		process_selected_blocks()


func _unhandled_input(event: InputEvent) -> void:
	if in_main_menu:
		return

	if event is InputEventKey and editable \
		and event.pressed and not event.echo \
		and event.keycode >= KEY_0 and event.keycode <= KEY_9:
			# Ordinarily hitting 0 - 9 selects block from toolbox
			# In linking mode, it changes linking tag
			if linking_mode:
				select_tag_from_keybind(event)
			else:
				select_block_from_keybind(event)
			snap_back_selected_cells()
	
	if event.is_action_pressed("Clear"):
		clear()
	elif event.is_action_pressed("PlaceBlock", false, true) and \
		not camera.is_dragging() and editable and \
		not linking_mode:
			action = ActionType.PLACE_BLOCK

	# If in linking mode, left click places interaction tags instead of blocks
	elif event.is_action_pressed("PlaceBlock", false, true) and \
		not camera.is_dragging() and editable and \
		linking_mode:
			action = ActionType.PLACE_TAG

	elif event.is_action_pressed("DeleteBlock", false, true) and editable \
	and not linking_mode:
		action = ActionType.DELETE_BLOCK
	
	# If in linking mode, right click clears interaction tags instead of blocks
	elif event.is_action_pressed("DeleteBlock", false, true) and editable \
	and linking_mode:
		action = ActionType.CLEAR_TAG
	
	elif event.is_action_pressed("DisableBlock", false, true) and \
		not camera.is_dragging() and editable and \
		not linking_mode:
			action = ActionType.DISABLE_BLOCK

	elif event.is_action_pressed("EnableBlock", false, true) and \
		not camera.is_dragging() and editable and \
		not linking_mode:
			action = ActionType.ENABLE_BLOCK

	elif event.is_action_released("PlaceBlock") \
		or event.is_action_released("DeleteBlock") \
		or event.is_action_released("DisableBlock") \
		or event.is_action_released("EnableBlock") \
		or camera.is_dragging():
		action = ActionType.NONE

	elif event.is_action_pressed("RotateBlockCW"):
		gui.toolbox.rotate_block(1)

	elif event.is_action_pressed("DeleteSelectedBlocks") \
	and selection_layer.is_ghosts_selected():
		for cell in selection_layer.ghost_cells:
			if not selection_layer.dragging_cells:
				delete_block(cell.position)
		selection_layer.stop_moving_cells()
	
	elif event.is_action_pressed("UndoChange"):
		undo()


func play() -> void:
	editable = false
	build_area_layer.visible = false
	user_layer.visible = false


func clear() -> void:
	# Can't clear or nothing to clear 
	if not editable or user_layer.get_used_cells().size() == 0:
		return
	snap_back_selected_cells()
	user_layer.clear()
	level_data.reset_level_data()
	gui.toolbox.reset()
	sfx_player.play_sound(SfxPlayer.SoundType.UI, CLEAR_SOUND)


func toggle_linking_mode() -> void:
	linking_mode = not linking_mode
	linking_mode_changed.emit(linking_mode)
	print("Toggled Linking Mode to: ", linking_mode)


func process_mouse_edit() -> void:
	gui.mouse_behavior_recursive = \
	 Control.MOUSE_BEHAVIOR_DISABLED if camera.is_dragging() else Control.MOUSE_BEHAVIOR_ENABLED
	var cell = user_layer.local_to_map(get_global_mouse_position())
	var hover: Cell = null
	if editable and action != ActionType.DELETE_BLOCK and not camera.is_dragging() \
		and not selection_layer.dragging_cells and not Input.is_action_pressed("SelectBlocks"):
		selection_layer.invalid_placement = not can_place_block(cell)
		hover = get_ghost_block(cell)
	selection_layer.set_hover_block(hover)
	if not editable:
		return

	var process_cell := Cell.new(cell, user_layer.get_cell_atlas_coords(cell), user_layer.get_cell_alternative_tile(cell), level_data.get_block_data_at(cell))
	match action:
		ActionType.PLACE_BLOCK:
			if can_place_block(cell) and place_block(cell):
				var placed_cell := Cell.new(cell, user_layer.get_cell_atlas_coords(cell), user_layer.get_cell_alternative_tile(cell), level_data.get_block_data_at(cell))
				var removed_cells: Array[Cell] = []
				if process_cell.atlas_coords != Constants.EMPTY:
					removed_cells.append(process_cell)
				ChangeTracker.push_change(
					ChangeTracker.new([placed_cell], removed_cells)
				)

				sfx_player.play_sound(SfxPlayer.SoundType.EDITOR, PLACE_BLOCK_SOUND, 0.2)
		ActionType.DELETE_BLOCK:
			if delete_block(cell):
				ChangeTracker.push_change(
					ChangeTracker.new([], [process_cell])
				)

				sfx_player.play_sound(SfxPlayer.SoundType.EDITOR, REMOVE_BLOCK_SOUND, 0.2)
		ActionType.PLACE_TAG:
			level_data.on_place_tag(cell, current_link_tag)
		ActionType.CLEAR_TAG:
			level_data.clear_tag(cell)
		ActionType.DISABLE_BLOCK:
			disable_block_at(cell)
		ActionType.ENABLE_BLOCK:
			enable_block_at(cell)


func process_selected_blocks() -> void:
	
	if Input.is_action_just_pressed("SelectBlocks"):
		# Deselect currently held block when starting to select blocks
		gui.toolbox.deselect()
		selection_layer.clear_render_targets()
		selection_layer.set_select_rect(true)
	elif Input.is_action_pressed("SelectBlocks"):
		selection_layer.set_select_rect(false)
		var intersecting_pos := get_cells_intersecting_select_rect()
		var intersecting_cells: Array[Cell]
		for pos in intersecting_pos:
			var atlas_coords: Vector2i = user_layer.get_cell_atlas_coords(pos)
			var block_rotation: int = user_layer.get_cell_alternative_tile(pos)
			var block_data: BlockData = level_data.get_block_data_at(pos)
			intersecting_cells.append(Cell.new(pos, atlas_coords, block_rotation, block_data))
		selection_layer.set_ghost_blocks(intersecting_cells)
	elif Input.is_action_just_released("SelectBlocks"):
		selection_layer.clear_select_rect()
	elif selection_layer.is_ghosts_selected():
		if Input.is_action_just_pressed("DeleteBlock", true):
			snap_back_selected_cells()
		elif Input.is_action_just_pressed("PlaceBlock", true):
			var mouse_pos = get_global_mouse_position()
			if selection_layer.in_ghost_cells(mouse_pos):
				selection_layer.start_moving_cells(mouse_pos)
				for cell_pos in selection_layer.original_cells:
					user_layer.erase_cell(cell_pos)
			else:
				selection_layer.stop_moving_cells()
		elif Input.is_action_pressed("PlaceBlock", true) and selection_layer.dragging_cells:
			selection_layer.move_selected_cells(get_global_mouse_position())
		elif Input.is_action_just_released("PlaceBlock", true) and selection_layer.dragging_cells:
			release_ghost_blocks()
	
	if selection_layer.is_ghosts_selected():
		check_ghost_blocks()


# Check which ones are legal to place and which are not
func check_ghost_blocks() -> void:
	var result: Dictionary[Vector2i, bool] = {}
	for cell in selection_layer.ghost_cells:
		result[cell.position] = can_place_block(cell.position)
	
	selection_layer.ghost_cell_placement_validity = result

func release_ghost_blocks() -> void:
	var added: Array[Cell]
	var removed: Array[Cell]

	# Clear the data from the old positions of all cells
	for old_pos in selection_layer.original_cells:
		level_data.clear_data_at(old_pos)

	for i in range(len(selection_layer.ghost_cells)):
		var cell: Cell = selection_layer.ghost_cells[i]
		var original_cell: Cell = Cell.new(selection_layer.original_cells[i], cell.atlas_coords, cell.block_rotation, cell.block_data)

		# Blocks that can't be released need to be refunded
		if not can_place_block(cell.position):
			removed.append(original_cell)
			
			# refund player toolbox stack
			var block: BlockResource = BLOCK_REGISTRY.get_block(cell.atlas_coords)
			var stack_data: ItemStackData = ItemStackData.new(cell.block_data.interaction_tag) if cell.block_data else null
			gui.toolbox.change_block_count(block, stack_data, +1)
		
		else:
			delete_block(cell.position)
			level_data.process_block_move(cell, cell.position)

			user_layer.set_cell(cell.position, 0, cell.atlas_coords, cell.block_rotation)
			added.append(cell)

			removed.append(original_cell)
			
	ChangeTracker.push_change(ChangeTracker.new(added, removed))
	selection_layer.stop_moving_cells()


func snap_back_selected_cells():
	if selection_layer.dragging_cells:
		for i in selection_layer.ghost_cells.size():
			var cell = selection_layer.ghost_cells[i]
			var original_pos = selection_layer.original_cells[i]
			user_layer.set_cell(original_pos, 0, cell.atlas_coords, cell.block_rotation)
	selection_layer.stop_moving_cells()


func get_ghost_block(cell: Vector2i) -> Cell:
	if not gui.toolbox.has_remaining():
		return null
	var selected := gui.toolbox.get_selected_block()
	return Cell.new(cell, selected.atlas_coords, gui.toolbox.block_rotation)


func can_place_block(cell: Vector2i):
	# Player can only place blocks in the buildable area
	if (not curr_level_dev_only) and cell not in build_area_layer.get_used_cells():
		return false

	# Players can't place blocks on cells occupied by simulation layers (obstacle, interactable, arrow)
	return not (simulation_manager.cell_occupied(cell))


func place_block(cell: Vector2i) -> bool:
	if not gui.toolbox.has_remaining():
		return false
	var selected = gui.toolbox.get_selected_block()
	var existing_atlas_coords = user_layer.get_cell_atlas_coords(cell)
	if existing_atlas_coords != Constants.EMPTY:
		# Only look up the block once we know the cell isn't empty
		var existing_block = BLOCK_REGISTRY.get_block(existing_atlas_coords)
		var existing_rotation = user_layer.get_cell_alternative_tile(cell)
		# Do not replace with the same block as useless
		if existing_block == selected and existing_rotation == gui.toolbox.block_rotation \
			and gui.toolbox.get_selected_stack().get_interaction_tag() == level_data.get_tag_at(cell):
			return false
		# Put back the existing block when replacing it
		var placed_stack_data: ItemStackData = level_data.get_stack_data_at(cell)
		gui.toolbox.change_block_count(existing_block, placed_stack_data, +1)

	user_layer.set_cell(cell, 0, selected.atlas_coords, gui.toolbox.block_rotation)
	gui.toolbox.change_selected_count(-1)

	# Update level data
	level_data.process_block_place(cell, existing_atlas_coords, gui.toolbox.get_selected_stack())

	particle_manager.spawn_place_particles(cell, selected.atlas_coords)

	return true


func delete_block(cell: Vector2i) -> bool:
	var atlas_coords = user_layer.get_cell_atlas_coords(cell)
	if atlas_coords == Constants.EMPTY:
		return false
	var existing_block = BLOCK_REGISTRY.get_block(atlas_coords)
	user_layer.erase_cell(cell)

	# Get interaction tag at that cell so we can update the right stack item
	var placed_stack_data: ItemStackData = level_data.get_stack_data_at(cell)

	gui.toolbox.change_block_count(existing_block, placed_stack_data, +1)

	# Remove from cell data
	level_data.process_block_remove(cell)
	
	particle_manager.spawn_place_particles(cell, existing_block.atlas_coords)
	
	return true


func select_block_from_keybind(event: InputEvent) -> void:
	var buttons = gui.toolbox.get_buttons()
	var index = event.keycode - KEY_1
	if event.keycode == KEY_0:
		index = 9
	if index >= 0 and index < buttons.size():
		var currently_pressed = buttons[index].button_pressed
		buttons[index].button_pressed = not currently_pressed
		if buttons[index].button_pressed:
			buttons[index].pressed.emit()
		else:
			gui.toolbox.deselect()
		selection_layer.clear_ghost_blocks()


func select_tag_from_keybind(event: InputEvent) -> void:
	var selected_tag: int = event.keycode - KEY_0
	print("Selected tag: ", selected_tag)
	current_link_tag = selected_tag

	link_tag_changed.emit(current_link_tag)

func get_cells_intersecting_select_rect() -> Array[Vector2i]:
	var intersect_cells: Array[Vector2i]
	var cell_size := Vector2(MAZE_TILE_SET.tile_size)
	for cell in user_layer.get_used_cells():
		var cell_rect = Rect2(Vector2(cell) * cell_size, cell_size)
		if selection_layer.select_rect.intersects(cell_rect):
			intersect_cells.push_back(cell)
	return intersect_cells


func undo() -> void:
	if not editable or selection_layer.dragging_cells:
		return
	var last_change = ChangeTracker.pop_change()
	if last_change != null:
		for cell in last_change.added:
			delete_block(cell.position)
		for cell in last_change.removed:
			user_layer.set_cell(cell.position, 0, cell.atlas_coords, cell.block_rotation)
			level_data.process_block_move(cell, cell.position)

			gui.toolbox.change_block_count(BLOCK_REGISTRY.get_block(cell.atlas_coords), level_data.get_stack_data_at(cell.position), -1)


func user_has_block_at(cell: Vector2i) -> bool:
	return (cell in user_layer.get_used_cells())


func get_user_block_type_at(cell: Vector2i) -> Vector2i:
	if cell not in user_layer.get_used_cells():
		push_error("Tried to get user block at ", cell, ", not in user layer")
	return user_layer.get_cell_atlas_coords(cell)


func disable_block_at(cell: Vector2i) -> void:
	if cell not in user_layer.get_used_cells():
		return
	level_data.disable_block_at(cell)


func enable_block_at(cell: Vector2i) -> void:
	if cell not in user_layer.get_used_cells():
		return
	level_data.enable_block_at(cell)
