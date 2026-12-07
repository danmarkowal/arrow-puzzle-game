extends Node2D

const BLOCK_REGISTRY := preload("res://resources/block_registry.tres") as BlockRegistry


const PLACE_BLOCK_SOUND = preload("res://audio/place_block.wav")
const REMOVE_BLOCK_SOUND = preload("res://audio/remove_block.wav")
const MOVE_SOUND = preload("res://audio/move.wav")
const PLAY_SOUND = preload("res://audio/play.wav")
const PAUSE_SOUND = preload("res://audio/pause.wav")
const RESTART_SOUND = preload("res://audio/restart.wav")
const CLEAR_SOUND = preload("res://audio/clear.wav")
const PAUSE_MENU = preload("res://scenes/pause_menu.tscn")
const LEVEL_MENU = preload("res://scenes/level_menu.tscn")
const LEVEL_COMPLETE_MENU = preload("res://scenes/level_complete_menu.tscn")


@export var current_level: int = 0
@export var step_time: float = 0.2
@export var level_list: LevelList
@export var gui: GUI
@export var camera: InputCam
@export var ui_layer: CanvasLayer


var arrows: Array[Arrow] = []
var playing: bool = false
var goal_reached: bool = false
var game_over: bool = false
var editable: bool = true
var curr_level_dev_only: bool = false
var steps: int = 0
var action: ActionType = ActionType.NONE
var start_time: int = 0
var overlay: Control
var should_pause: bool

@onready
var level_data: LevelData = $LevelData

@onready
var ghost_layer: GhostUserLayer = $GhostUserLayer


var linking_mode: bool = false
var current_link_tag: int = 0


enum ActionType {
	NONE = -1,
	PLACE_BLOCK,
	DELETE_BLOCK,
	PLACE_TAG,
	CLEAR_TAG
}


func add_tiles(src_layer: TileMapLayer):
	for cell in src_layer.get_used_cells():
		var atlas_coords: Vector2i = src_layer.get_cell_atlas_coords(cell)
		var block_rotation: int = src_layer.get_cell_alternative_tile(cell)
		var block := BLOCK_REGISTRY.get_block(atlas_coords)
		if block.atlas_coords == Constants.ARROW:
			arrows.push_back(Arrow.new(cell, block_rotation))
			continue
		if block.has_flags(BlockResource.TypeFlagBits.OBSTACLE):
			$ObstacleLayer.set_cell(cell, 0, block.atlas_coords, block_rotation)
		if block.has_flags(BlockResource.TypeFlagBits.INTERACTABLE):
			$InteractableLayer.set_cell(cell, 0, block.atlas_coords, block_rotation)
		$DisplayLayer.set_cell(cell, 0, block.atlas_coords, block_rotation)
	redraw_arrows()


func play() -> void:
	if playing or goal_reached or game_over:
		return
	snap_back_selected_cells()
	# Only add the user tiles once, when the user first presses play without a reset
	if editable:
		add_tiles($UserLayer)
		editable = false
		$BuildAreaLayer.visible = false
		$UserLayer.visible = false
	playing = true
	start_time = Time.get_ticks_usec()
	$UiSfxPlayer.stream = PLAY_SOUND
	$UiSfxPlayer.play()


func pause() -> void:
	if not playing:
		return
	playing = false
	$UiSfxPlayer.stream = PAUSE_SOUND
	$UiSfxPlayer.play()

func toggle_linking_mode() -> void:
	linking_mode = not linking_mode
	gui.toolbox.deselect()
	gui.toolbox.visible = not linking_mode
	print("Toggled Linking Mode to: ", linking_mode)


func restart(first_load: bool) -> void:
	if level_list.levels.is_empty():
		push_warning("No level scenes assigned.")
		return
	if not first_load and editable:
		# No need to restart in this case
		return
	load_level_from_scene(level_list.levels[current_level], first_load)
	if not first_load:
		$UiSfxPlayer.stream = RESTART_SOUND
		$UiSfxPlayer.play()


func clear() -> void:
	# Can't clear or nothing to clear 
	if not editable or $UserLayer.get_used_cells().size() == 0:
		return
	snap_back_selected_cells()
	$UserLayer.clear()
	level_data.reset_level_data()
	gui.toolbox.reset()
	$UiSfxPlayer.stream = CLEAR_SOUND
	$UiSfxPlayer.play()


func update_level(offset: int) -> void:
	if current_level + offset < 0:
		return
	if current_level + offset >= len(level_list.levels):
		print("Well done! All levels completed!")
		pause()
		return
	current_level += offset
	restart(true)


func previous_level() -> void:
	update_level(-1)


func next_level() -> void:
	update_level(1)


# Called when the node enters the scene tree for the first time
func _ready() -> void:
	if SaveData.save_data == null:
		SaveData.load_save_data()
	
	if GameState.start_level >= 0:
		current_level = GameState.start_level
		GameState.start_level = -1
	call_deferred("setup")

func setup() -> void:
	gui.control_bar.play.connect(play)
	gui.control_bar.pause.connect(pause)
	gui.control_bar.clear.connect(clear)
	gui.control_bar.restart.connect(restart.bind(false))
	gui.control_bar.toggle_linking_mode.connect(toggle_linking_mode)
	gui.level_select.next.connect(next_level)
	gui.level_select.previous.connect(previous_level)
	gui.pause_button.pressed.connect(_on_pause_pressed)
	restart(true)

# Desired facing is a relative direction
func is_free(arrow: Arrow, relative_dir: int, spawned: bool = false) -> bool:
	var cell := arrow.look(relative_dir)
	var desired_facing := arrow.relative_to_cardinal(relative_dir)
	var cell_type: Vector2i = $ObstacleLayer.get_cell_atlas_coords(cell)
	# Assume that the cell alternative id corresponds to its cardinal facing
	# direction
	var cell_facing = $ObstacleLayer.get_cell_alternative_tile(cell)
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


func kill_arrow(arrow: Arrow) -> void:
	arrow.alive = false
	arrows.erase(arrow)


func redraw_arrows() -> void:
	# Redrawing from the arrow list avoids erasing a tile another arrow is on
	$ArrowLayer.clear()
	for arrow in arrows:
		$ArrowLayer.set_cell(arrow.position, 0, Constants.ARROW, arrow.facing)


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

# Teleporter
# Performs similar behaviour to a splitter, except the exit is on the other side of the portal
# Teleporter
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
		var cell_type = $InteractableLayer.get_cell_atlas_coords(arrow.position)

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
				goal_reached = true
	return spawn


func _on_level_select_in_menu(scene_index: int) -> void:
	if scene_index >= level_list.levels.size():
		return
	update_level(scene_index - current_level)


func load_level_from_scene(scene: PackedScene, first_load: bool) -> void:
	playing = false
	goal_reached = false
	game_over = false
	editable = true
	steps = 0
	pause()

	# Initialise GUI things
	gui.control_bar.link_mode_button.visible = false
	
	if SaveData.save_data == null:
		SaveData.load_save_data()
	
	# Logical layers
	arrows.clear()
	$InteractableLayer.clear()
	$ObstacleLayer.clear()
	
	# Visible layers
	$BuildAreaLayer.visible = true
	$UserLayer.visible = true
	$DisplayLayer.clear()
	$ArrowLayer.clear()
	snap_back_selected_cells()

	var level:Level = scene.instantiate()
	level.init()
	var build_area = level.get_node("BuildAreaLayer")
	var level_layer = level.get_node("LevelLayer")

	gui.trigger_control_hints(level)

	curr_level_dev_only = level.dev_only
	if (level.dev_only):
		# Make link mode button visible
		gui.control_bar.link_mode_button.visible = true
		# Update interaction tag display (to show current tag)
		var tag_display:JuicyButton = gui.control_bar.link_mode_button.get_node("TagDisplay")
		tag_display.set_text("Current Tag: " + str(current_link_tag))

	add_tiles(level_layer)

	if first_load:
		# Only clear the user layer if we are starting a fresh level
		$UserLayer.clear()
		$BuildAreaLayer.clear()
		for cell in build_area.get_used_cells():
			$BuildAreaLayer.set_cell(cell, 0, Constants.BUILD_AREA)
		gui.toolbox.init(level.item_stacks)
		# This has to be set after cells are copied so the center is correctly
		# calculated
		set_camera_position()

		level_data.init_level_data(level)

	# The instantiated scene is never added to the tree, so we free it
	level.free()

	if gui.stats:
		gui.stats.set_steps(steps)
		gui.stats.set_arrows(len(arrows))

func set_camera_position() -> void:
	var layers = [$DisplayLayer, $ArrowLayer, $BuildAreaLayer]
	var used_rect = Rect2i()
	for layer in layers:
		used_rect = used_rect.merge(layer.get_used_rect())

	if camera and used_rect.has_area():
		var rendered_size = Vector2i($InteractableLayer.rendering_quadrant_size, $InteractableLayer.rendering_quadrant_size)
		used_rect.size *= rendered_size
		used_rect.position *= rendered_size
		camera.set_camera(used_rect)


func copy_cell(cell: Vector2i, from: TileMapLayer, to: TileMapLayer) -> void:
	to.set_cell(cell,
		from.get_cell_source_id(cell),
		from.get_cell_atlas_coords(cell),
		from.get_cell_alternative_tile(cell))


func process_mouse_edit() -> void:
	gui.mouse_behavior_recursive = \
	 Control.MOUSE_BEHAVIOR_DISABLED if camera.is_dragging() else Control.MOUSE_BEHAVIOR_ENABLED
	var cell = $UserLayer.local_to_map(get_global_mouse_position())
	var hover: Cell = null
	if editable and action != ActionType.DELETE_BLOCK and can_place_block(cell) and not camera.is_dragging() \
		and not ghost_layer.dragging_cells and not Input.is_action_pressed("SelectBlocks"):
		hover = get_ghost_block(cell)
	ghost_layer.set_hover_block(hover)
	if not editable:
		return
	match action:
		ActionType.PLACE_BLOCK:
			if can_place_block(cell) and place_block(cell):
				$EditorSfxPlayer.stream = PLACE_BLOCK_SOUND
				$EditorSfxPlayer.pitch_scale = 1.0 + randf_range(0.0, 0.1)
				$EditorSfxPlayer.play()
		ActionType.DELETE_BLOCK:
			if delete_block(cell):
				$EditorSfxPlayer.stream = REMOVE_BLOCK_SOUND
				$EditorSfxPlayer.pitch_scale = 1.0 + randf_range(0.0, 0.1)
				$EditorSfxPlayer.play()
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
			var atlas_coords: Vector2i = $UserLayer.get_cell_atlas_coords(pos)
			var block_rotation: int = $UserLayer.get_cell_alternative_tile(pos)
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
					$UserLayer.erase_cell(cell_pos)
			else:
				ghost_layer.stop_moving_cells()
		elif Input.is_action_pressed("PlaceBlock", true) and ghost_layer.dragging_cells:
			ghost_layer.move_selected_cells(get_global_mouse_position())
		elif Input.is_action_just_released("PlaceBlock", true) and ghost_layer.dragging_cells:
			release_ghost_blocks()

func release_ghost_blocks() -> void:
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

		$UserLayer.set_cell(cell.position, 0, cell.atlas_coords, cell.block_rotation)
	ghost_layer.stop_moving_cells()

func snap_back_selected_cells():
	if ghost_layer.dragging_cells:
		for i in ghost_layer.ghost_cells.size():
			var cell = ghost_layer.ghost_cells[i]
			var original_pos = ghost_layer.original_cells[i]
			$UserLayer.set_cell(original_pos, 0, cell.atlas_coords, cell.block_rotation)
	ghost_layer.stop_moving_cells()


func get_ghost_block(cell: Vector2i) -> Cell:
	if not gui.toolbox.has_remaining():
		return null
	var selected := gui.toolbox.get_selected_block()
	return Cell.new(cell, selected.atlas_coords, gui.toolbox.block_rotation)


func step() -> void:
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
		$InteractableLayer.erase_cell(cell)
		$ObstacleLayer.erase_cell(cell)
		$DisplayLayer.erase_cell(cell)

	steps += 1
	redraw_arrows()
	if gui.stats:
		gui.stats.set_steps(steps)
		gui.stats.set_arrows(len(arrows))

	# Win/lose is decided once per tick, so order of arrows doesn't matter.
	# Save data is updated with the user stats for the current level
	if goal_reached:
		print("GOAL!")
		goal_reached = true
		
		SaveData.update_save_data(
			str(current_level),
			{
				SaveData.MIN_STEPS: steps,
				SaveData.MIN_BLOCKS: gui.get_child(0).get_num_used_blocks()
			}
		)
		SaveData.write_save_data()
		
		pause()
		should_pause = false
		show_level_complete_menu()
		
	elif arrows.is_empty():
		print("Game over!")
		game_over = true
		pause()
		
	if not game_over:
		$LevelSfxPlayer.stream = MOVE_SOUND
		$LevelSfxPlayer.play()


func queue_wall_breaks(p_arrows: Array[Arrow], destroyed: Array[Vector2i]) -> void:
	for arrow in p_arrows:
		if not arrow.alive:
			continue
		if $InteractableLayer.get_cell_atlas_coords(arrow.position) == Constants.BREAKABLE_WALL \
				and not destroyed.has(arrow.position):
			destroyed.append(arrow.position)


func drop_spawns_into_fired_splitters(spawn: Dictionary, chain_fired: Dictionary) -> void:
	for cell in spawn.keys():
		if chain_fired.has(cell) \
				and $InteractableLayer.get_cell_atlas_coords(cell) == Constants.SPLITTER:
			spawn.erase(cell)
			

# Passes the number of steps and total blocks used
# Handles buttons on the menu
func show_level_complete_menu() -> void:
	var menu := _open(LEVEL_COMPLETE_MENU)
	menu.set_steps(steps)
	menu.set_blocks($UserLayer.get_used_cells().size())
	menu.next.connect(func() -> void:
		_resume()
		next_level())
	menu.restart.connect(func() -> void:
		_resume()
		restart(false))
	menu.main_menu.connect(func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/start_menu.tscn"))


func _process(_delta: float) -> void:
	var elapsed := Time.get_ticks_usec() - start_time
	if playing and elapsed >= 1_000_000 * step_time:
		step()
		start_time = Time.get_ticks_usec()
	process_mouse_edit()
	
	if not camera.is_dragging() and editable:
		process_selected_blocks()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and editable \
		and event.pressed and not event.echo \
		and event.keycode >= KEY_0 and event.keycode <= KEY_9:
			# Ordinarily hitting 0 - 9 selects block from toolbox
			# In linking mode, it changes linking tag
			if (linking_mode):
				select_tag_from_keybind(event)
			else:
				select_block_from_keybind(event)
				gui.toolbox.deselect()
			snap_back_selected_cells()
	
	if event.is_action_pressed("PauseToggle"):
		if playing:
			pause()
		else:
			play()
	elif event.is_action_pressed("PauseMenuToggle"):
		should_pause = true
		_open(PAUSE_MENU)
		return
	elif event.is_action_pressed("Clear"):
		clear()
	elif event.is_action_pressed("Restart"):
		restart(false)
	elif event.is_action_pressed("NextLevel"):
		next_level()
	elif event.is_action_pressed("PrevLevel"):
		previous_level()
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
	elif event.is_action_pressed("SelectBlocksDelete") \
	and ghost_layer.is_ghosts_selected():
		for cell in ghost_layer.ghost_cells:
			if not ghost_layer.dragging_cells:
				$UserLayer.erase_cell(cell.position)
			gui.toolbox.change_block_count( \
					BLOCK_REGISTRY.get_block(cell.atlas_coords), null, +1 \
				)
		ghost_layer.stop_moving_cells()

	# Dev levels - level creator, keybind to save level to disk
	elif event.is_action_pressed("SaveLayer_Dev"):
		if not curr_level_dev_only:
			return

		var level_saver: LevelSaver = $LevelSaver
		if not level_saver:
			print("No level saver here.")
		else:
			level_saver.save_current_level(level_data)
			print("Saved level to disk.")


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
		$SelectUserLayer.clear_highlighted_cells()

func select_tag_from_keybind(event: InputEvent) -> void:
	var selected_tag: int = event.keycode - KEY_0
	print("Selected tag: ", selected_tag)
	current_link_tag = selected_tag

	gui.control_bar.update_tag_display(selected_tag)

func can_place_block(cell: Vector2i):
	# Player can only place blocks in the buildable area
	if cell not in $BuildAreaLayer.get_used_cells():
		return false
	# Player cannot place blocks in occupied cells
	# Doesn't check the user layer - players CAN overwrite their own blocks to replace them.
	var layers = [$InteractableLayer, $ObstacleLayer, $ArrowLayer]
	for layer in layers:
		if layer.get_cell_atlas_coords(cell) != Constants.EMPTY:
			return false
	return true


func place_block(cell: Vector2i) -> bool:
	if not gui.toolbox.has_remaining():
		return false
	var selected = gui.toolbox.get_selected_block()
	var existing_atlas_coords = $UserLayer.get_cell_atlas_coords(cell)
	if existing_atlas_coords != Constants.EMPTY:
		# Only look up the block once we know the cell isn't empty
		var existing_block = BLOCK_REGISTRY.get_block(existing_atlas_coords)
		var existing_rotation = $UserLayer.get_cell_alternative_tile(cell)
		# Do not replace with the same block as useless
		if existing_block == selected and existing_rotation == gui.toolbox.block_rotation:
			return false
		# Put back the existing block when replacing it
		var placed_stack_data:ItemStackData = level_data.get_stack_data_at(cell)
		gui.toolbox.change_block_count(existing_block, placed_stack_data, +1)

	$UserLayer.set_cell(cell, 0, selected.atlas_coords, gui.toolbox.block_rotation)
	gui.toolbox.change_selected_count(-1)

	# Update level data
	level_data.process_block_place(cell, existing_atlas_coords, gui.toolbox.get_selected_stack())

	return true

func delete_block(cell: Vector2i) -> bool:
	var atlas_coords = $UserLayer.get_cell_atlas_coords(cell)
	if atlas_coords == Constants.EMPTY:
		return false
	var existing_block = BLOCK_REGISTRY.get_block(atlas_coords)
	$UserLayer.erase_cell(cell)

	# Get interaction tag at that cell so we can update the right stack item
	var placed_stack_data:ItemStackData = level_data.get_stack_data_at(cell)

	gui.toolbox.change_block_count(existing_block, placed_stack_data, +1)

	# Remove from cell data
	level_data.process_block_remove(cell)
	return true



func get_cells_intersecting_select_rect() -> Array[Vector2i]:
	var intersect_cells: Array[Vector2i]
	var cell_size := Vector2(ghost_layer.tile_set.tile_size)
	for cell in $UserLayer.get_used_cells():
		var cell_rect = Rect2(Vector2(cell) * cell_size, cell_size)
		if ghost_layer.select_rect.intersects(cell_rect):
			intersect_cells.push_back(cell)
	return intersect_cells
	
	
func _open(packed_scene: PackedScene) -> Control:
	snap_back_selected_cells()
	overlay = packed_scene.instantiate()
	ui_layer.add_child(overlay)
	overlay.closed.connect(_resume)
	if should_pause:
		get_tree().paused = true
	get_viewport().set_input_as_handled()
	return overlay
	
	
func _resume() -> void:
	get_tree().paused = false
	if overlay:
		overlay.queue_free()
		overlay = null


func _on_pause_pressed() -> void:
	should_pause = true
	_open(PAUSE_MENU)
