extends Node2D
class_name BuildManager

const BLOCK_REGISTRY: BlockRegistry = preload("res://resources/block_registry.tres")
const MAZE_TILE_SET := preload("res://resources/maze_tile_set.tres") as TileSet

const PLACE_BLOCK_SOUND = preload("res://audio/place_block.wav")
const REMOVE_BLOCK_SOUND = preload("res://audio/remove_block.wav")
const CLEAR_SOUND = preload("res://audio/clear.wav")


@export var ui_sfx_player: AudioStreamPlayer
@export var editor_sfx_player: AudioStreamPlayer

@export var gui: GUI
var editable: bool = true
@export var camera: InputCam

var action: ActionType = ActionType.NONE
var linking_mode: bool = false
var current_link_tag: int = 0
var in_main_menu: bool = false

# Assigned in inspector
@export var level_data: LevelData
@export var simulation_manager: SimulationManager

@export var ghost_layer: SelectionLayer
@export var build_area_layer: TileMapLayer
@export var user_layer: TileMapLayer

enum ActionType {
	NONE = -1,
	PLACE_BLOCK,
	DELETE_BLOCK,
	PLACE_TAG,
	CLEAR_TAG
}

func on_load_from_scene() -> void:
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

	elif event.is_action_released("PlaceBlock") \
		or event.is_action_released("DeleteBlock") \
		or camera.is_dragging():
		action = ActionType.NONE

	elif event.is_action_pressed("RotateBlockCW"):
		gui.toolbox.rotate_block(1)

	elif event.is_action_pressed("RotateBlockCCW"):
		gui.toolbox.rotate_block(-1)

	elif event.is_action_pressed("DeleteSelectedBlocks") \
	and ghost_layer.is_ghosts_selected():
		for cell in ghost_layer.ghost_cells:
			if not ghost_layer.dragging_cells:
				delete_block(cell.position)
		ghost_layer.stop_moving_cells()
	
	elif event.is_action_pressed("UndoChange") and \
	not ghost_layer.dragging_cells and editable:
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
	ui_sfx_player.stream = CLEAR_SOUND
	ui_sfx_player.play()

func toggle_linking_mode() -> void:
	linking_mode = not linking_mode
	gui.toolbox.deselect()
	gui.toolbox.visible = not linking_mode
	print("Toggled Linking Mode to: ", linking_mode)

func process_mouse_edit() -> void:
	gui.mouse_behavior_recursive = \
	 Control.MOUSE_BEHAVIOR_DISABLED if camera.is_dragging() else Control.MOUSE_BEHAVIOR_ENABLED
	var cell = user_layer.local_to_map(get_global_mouse_position())
	var hover: Cell = null
	if editable and action != ActionType.DELETE_BLOCK and can_place_block(cell) and not camera.is_dragging() \
		and not ghost_layer.dragging_cells and not Input.is_action_pressed("SelectBlocks"):
		hover = get_ghost_block(cell)
	ghost_layer.set_hover_block(hover)
	if not editable:
		return

	var process_cell := Cell.new(cell, user_layer.get_cell_atlas_coords(cell), user_layer.get_cell_alternative_tile(cell), level_data.get_block_data_at(cell))
	match action:
		ActionType.PLACE_BLOCK:
			if can_place_block(cell) and place_block(cell):

				ChangeTracker.push_change(
					ChangeTracker.new([process_cell], [])
				)

				editor_sfx_player.stream = PLACE_BLOCK_SOUND
				editor_sfx_player.pitch_scale = 1.0 + randf_range(0.0, 0.1)
				editor_sfx_player.play()
		ActionType.DELETE_BLOCK:
			if delete_block(cell):
				ChangeTracker.push_change(
					ChangeTracker.new([], [process_cell])
				)

				editor_sfx_player.stream = REMOVE_BLOCK_SOUND
				editor_sfx_player.pitch_scale = 1.0 + randf_range(0.0, 0.1)
				editor_sfx_player.play()
		ActionType.PLACE_TAG:
			level_data.on_place_tag(cell, current_link_tag)
		ActionType.CLEAR_TAG:
			level_data.on_clear_tag(cell)

func process_selected_blocks() -> void:
	if Input.is_action_just_pressed("SelectBlocks"):
		# Deselect currently held block when starting to select blocks
		gui.toolbox.deselect()
		ghost_layer.clear_render_targets()
		ghost_layer.set_select_rect(true)
	elif Input.is_action_pressed("SelectBlocks"):
		ghost_layer.set_select_rect(false)
		var intersecting_pos := get_cells_intersecting_select_rect()
		var intersecting_cells: Array[Cell]
		for pos in intersecting_pos:
			var atlas_coords: Vector2i = user_layer.get_cell_atlas_coords(pos)
			var block_rotation: int = user_layer.get_cell_alternative_tile(pos)
			var block_data: BlockData = level_data.get_block_data_at(pos)
			intersecting_cells.append(Cell.new(pos, atlas_coords, block_rotation, block_data))
		ghost_layer.set_ghost_blocks(intersecting_cells)
	elif Input.is_action_just_released("SelectBlocks"):
		ghost_layer.clear_select_rect()
	elif ghost_layer.is_ghosts_selected():
		if Input.is_action_just_pressed("DeleteBlock", true):
			snap_back_selected_cells()
		elif Input.is_action_just_pressed("PlaceBlock", true):
			var mouse_pos = get_global_mouse_position()
			if ghost_layer.in_ghost_cells(mouse_pos):
				ghost_layer.start_moving_cells(mouse_pos)
				for cell_pos in ghost_layer.original_cells:
					user_layer.erase_cell(cell_pos)
			else:
				ghost_layer.stop_moving_cells()
		elif Input.is_action_pressed("PlaceBlock", true) and ghost_layer.dragging_cells:
			ghost_layer.move_selected_cells(get_global_mouse_position())
		elif Input.is_action_just_released("PlaceBlock", true) and ghost_layer.dragging_cells:
			release_ghost_blocks()


func release_ghost_blocks() -> void:
	var added: Array[Cell]
	var removed: Array[Cell]
	# Everything must be placeable, otherwise it's a partially illegal place - then we snap back
	if not (ghost_layer.ghost_cells.all(
			( func (cell: Cell): return can_place_block(cell.position)))
		):
		snap_back_selected_cells()
		return

	# Clear the data from the old positions of all cells
	for old_pos in ghost_layer.original_cells:
		level_data.clear_data_at(old_pos)

	for i in range(len(ghost_layer.ghost_cells)):
		var cell: Cell = ghost_layer.ghost_cells[i]
		delete_block(cell.position)
		level_data.process_block_move(cell, cell.position)

		user_layer.set_cell(cell.position, 0, cell.atlas_coords, cell.block_rotation)
		added.append(cell)

		var original_cell = Cell.new(ghost_layer.original_cells[i], cell.atlas_coords, cell.block_rotation, cell.block_data)
		removed.append(original_cell)

	ChangeTracker.push_change(ChangeTracker.new(added, removed))
	ghost_layer.stop_moving_cells()


func snap_back_selected_cells():
	if ghost_layer.dragging_cells:
		for i in ghost_layer.ghost_cells.size():
			var cell = ghost_layer.ghost_cells[i]
			var original_pos = ghost_layer.original_cells[i]
			user_layer.set_cell(original_pos, 0, cell.atlas_coords, cell.block_rotation)
	ghost_layer.stop_moving_cells()


func get_ghost_block(cell: Vector2i) -> Cell:
	if not gui.toolbox.has_remaining():
		return null
	var selected := gui.toolbox.get_selected_block()
	return Cell.new(cell, selected.atlas_coords, gui.toolbox.block_rotation)


func can_place_block(cell: Vector2i):
	# Player can only place blocks in the buildable area
	if cell not in build_area_layer.get_used_cells():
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
		if existing_block == selected and existing_rotation == gui.toolbox.block_rotation:
			return false
		# Put back the existing block when replacing it
		var placed_stack_data:ItemStackData = level_data.get_stack_data_at(cell)
		gui.toolbox.change_block_count(existing_block, placed_stack_data, +1)

	user_layer.set_cell(cell, 0, selected.atlas_coords, gui.toolbox.block_rotation)
	gui.toolbox.change_selected_count(-1)

	# Update level data
	level_data.process_block_place(cell, existing_atlas_coords, gui.toolbox.get_selected_stack())

	return true

func delete_block(cell: Vector2i) -> bool:
	var atlas_coords = user_layer.get_cell_atlas_coords(cell)
	if atlas_coords == Constants.EMPTY:
		return false
	var existing_block = BLOCK_REGISTRY.get_block(atlas_coords)
	user_layer.erase_cell(cell)

	# Get interaction tag at that cell so we can update the right stack item
	var placed_stack_data:ItemStackData = level_data.get_stack_data_at(cell)

	gui.toolbox.change_block_count(existing_block, placed_stack_data, +1)

	# Remove from cell data
	level_data.process_block_remove(cell)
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
		ghost_layer.clear_ghost_blocks()


func select_tag_from_keybind(event: InputEvent) -> void:
	var selected_tag: int = event.keycode - KEY_0
	print("Selected tag: ", selected_tag)
	current_link_tag = selected_tag

	gui.control_bar.update_tag_display(selected_tag)


func get_cells_intersecting_select_rect() -> Array[Vector2i]:
	var intersect_cells: Array[Vector2i]
	var cell_size := Vector2(MAZE_TILE_SET.tile_size)
	for cell in user_layer.get_used_cells():
		var cell_rect = Rect2(Vector2(cell) * cell_size, cell_size)
		if ghost_layer.select_rect.intersects(cell_rect):
			intersect_cells.push_back(cell)
	return intersect_cells
	
func undo() -> void:
	var last_change = ChangeTracker.pop_change()
	if last_change != null:
		for cell in last_change.added:
			delete_block(cell.position)
		for cell in last_change.removed:
			user_layer.set_cell(cell.position, 0, cell.atlas_coords, cell.block_rotation)
			level_data.process_block_move(cell, cell.position)

			gui.toolbox.change_block_count(BLOCK_REGISTRY.get_block(cell.atlas_coords), level_data.get_stack_data_at(cell.position), -1)

func user_has_block_at(cell:Vector2i) -> bool:
	return (cell in user_layer.get_used_cells())

func get_user_block_type_at(cell:Vector2i) -> Vector2i:
	if cell not in user_layer.get_used_cells():
		push_error("Tried to get user block at ", cell, ", not in user layer")
	return user_layer.get_cell_atlas_coords(cell)
