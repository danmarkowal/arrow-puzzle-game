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


var playing: bool = false
var goal_reached: bool = false
var game_over: bool = false
var editable: bool = true
var curr_level_dev_only: bool = false
var steps: int = 0
var action: ActionType = ActionType.NONE
var start_time: int = 0
var block_select_start: Vector2
var block_select_rect: Rect2
var overlay: Control

@onready
var level_data: LevelData = $LevelData

var painting_interactions: bool = false
var painting_interaction_number: int = 0


enum ActionType {
	NONE = -1,
	PLACE_BLOCK,
	DELETE_BLOCK,
	PLACE_TAG,
	CLEAR_TAG
}


func add_user_tiles() -> void:
	for cell in $UserLayer.get_used_cells():
		var atlas_coords: Vector2i = $UserLayer.get_cell_atlas_coords(cell)
		var block_rotation: int = $UserLayer.get_cell_alternative_tile(cell)
		var block := BLOCK_REGISTRY.get_block(atlas_coords)
		if block.atlas_coords == Constants.ARROW:
			arrows.push_back(Arrow.new(cell, block_rotation))
			continue
		var layer: TileMapLayer
		match block.type:
			BlockResource.BlockType.OBSTACLE:
				layer = $ObstacleLayer
			BlockResource.BlockType.INTERACTABLE:
				layer = $LevelLayer
		layer.set_cell(cell, 0, block.atlas_coords, block_rotation)
	redraw_arrows()


func play() -> void:
	if playing or goal_reached or game_over:
		return
	deselect_blocks()
	# Only add the user tiles once, when the user first presses play without a reset
	if editable:
		add_user_tiles()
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

func toggle_interaction_painter() -> void:
	painting_interactions = not painting_interactions
	print("Toggled Interaction Painter to: ", painting_interactions)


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
	deselect_blocks()
	$UserLayer.clear()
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

var arrows: Array[Arrow] = []


# Called when the node enters the scene tree for the first time
func _ready() -> void:
	if GameState.start_level >= 0:
		current_level = GameState.start_level
		GameState.start_level = -1
	call_deferred("setup")

func setup() -> void:
	gui.control_bar.play.connect(play)
	gui.control_bar.pause.connect(pause)
	gui.control_bar.clear.connect(clear)
	gui.control_bar.restart.connect(restart.bind(false))
	gui.control_bar.interaction_painter_toggle.connect(toggle_interaction_painter)
	gui.level_select.next.connect(next_level)
	gui.level_select.previous.connect(previous_level)
	gui.pause_button.pressed.connect(_on_pause_pressed)
	restart(true)

# Desired facing is an absolute direction
func is_free(cell: Vector2i, desired_facing: int) -> bool:
	var cell_type = $ObstacleLayer.get_cell_atlas_coords(cell)
	# Assume that the cell alternative id corresponds to its cardinal facing
	# direction
	var cell_facing = $ObstacleLayer.get_cell_alternative_tile(cell)
	match cell_type:
		Constants.ONE_WAY_WALL, Constants.PLACEABLE_ONE_WAY_WALL:
			return desired_facing == cell_facing
		Constants.EMPTY:
			return true
		_:
			return false


func kill_arrow(arrow: Arrow) -> void:
	arrow.alive = false
	arrows.erase(arrow)


# Which way the arrow artwork points in the tileset (assumes the
# cardinals are consecutive clockwise: N, E, S, W)
var arrow_art_facing: int = Constants.NORTH


func redraw_arrows() -> void:
	# Redrawing from the arrow list avoids erasing a tile another arrow is on
	$ArrowLayer.clear()
	for arrow in arrows:
		$ArrowLayer.set_cell(arrow.position, 0, Constants.ARROW, arrow.facing)


# Decide facing and destination for this tick. Does not move the arrow yet,
# so all arrows move simultaneously regardless of processing order
func plan_move(arrow: Arrow) -> void:
	if not is_free(arrow.look(Constants.FORWARD), arrow.facing):
		var open_dirs: Array[int] = []
		for dir in [Constants.RIGHT, Constants.LEFT]:
			if is_free(arrow.look(dir), arrow.relative_to_cardinal(dir)):
				open_dirs.append(dir)
		if len(open_dirs) == 1:
			arrow.face(open_dirs[0])
		elif is_free(arrow.look(Constants.BACK), arrow.facing):
			arrow.face(Constants.BACK)
		# else: completely boxed in, keep facing and stay put
	var target = arrow.look(Constants.FORWARD)
	arrow.next_position = arrow.position if not is_free(target, arrow.facing) else target


# Head-on fight: the stronger arrow survives with the absolute difference
# Equal values destroy both.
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
func resolve_swaps(list: Array[Arrow]) -> void:
	for i in range(len(list)):
		var a = list[i]
		for j in range(i + 1, len(list)):
			if not a.alive:
				break
			var b = list[j]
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
		var pos = arrow.look(relative_dir)
		if not is_free(pos, arrow.relative_to_cardinal(relative_dir)):
			continue
		var child = Arrow.new(pos, arrow.relative_to_cardinal(relative_dir), arrow.value)
		if spawn.has(pos):
			spawn[pos].absorb(child)
		else:
			spawn[pos] = child
	kill_arrow(arrow)

# Teleporter
# Performs similar behaviour to a splitter, except the exit is on the other side of the portal
func teleport_arrow(arrow: Arrow, spawn: Dictionary) -> void:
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
	# Get arrow facing direction
	# Get the corresponding cell at the other portal coords
	# if free, spawn an arrow there
	var output_block = other_portal_coords + Arrow.cardinal_to_offset(arrow.facing)
	var output_facing := arrow.facing
	var can_teleport: bool = true

	if not (is_free(output_block, arrow.facing)):
		# Output block is not free
		# Check if left and right are free
		var right_block = other_portal_coords + Arrow.cardinal_to_offset(arrow.relative_to_cardinal(Constants.RIGHT))
		var left_block = other_portal_coords + Arrow.cardinal_to_offset(arrow.relative_to_cardinal(Constants.LEFT))
		var behind_block = other_portal_coords + Arrow.cardinal_to_offset(arrow.relative_to_cardinal(Constants.BACK))

		if (is_free(left_block, arrow.relative_to_cardinal(Constants.LEFT)) and is_free(right_block, arrow.relative_to_cardinal(Constants.RIGHT))):
			# Left and right free, back free: Bounce
			if (is_free(behind_block, arrow.relative_to_cardinal(Constants.BACK))):
				output_block = behind_block
				output_facing = arrow.relative_to_cardinal(Constants.BACK)
			# Left and right free, back not free: Dont teleport
			else:
				print("Can't teleport from here, blocked everywhere.")
				can_teleport = false
		elif (is_free(left_block, arrow.relative_to_cardinal(Constants.LEFT))):
			output_block = left_block
			output_facing = arrow.relative_to_cardinal(Constants.LEFT)
		elif (is_free(right_block, arrow.relative_to_cardinal(Constants.RIGHT))):
			output_block = right_block
			output_facing = arrow.relative_to_cardinal(Constants.RIGHT)

		else:
			# Teleporter is surrounded
			can_teleport = false

	if can_teleport:
		# Arrow that will be spawned
		var child = Arrow.new(output_block, output_facing, arrow.value)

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
func process_interactions(list: Array[Arrow], is_chain: bool, chain_fired: Dictionary, destroyed: Array[Vector2i]) -> Dictionary:
	var spawn: Dictionary = {}
	for arrow in list:
		if not arrow.alive:
			continue
		var cell_type = $LevelLayer.get_cell_atlas_coords(arrow.position)

		match cell_type:
			Constants.SPLITTER:
				if is_chain:
					if chain_fired.has(arrow.position):
						continue
					chain_fired[arrow.position] = true
				split_arrow(arrow, spawn)
			Constants.OBSTACLE:
				kill_arrow(arrow)
				destroyed.append(arrow.position)
			Constants.DESTROYER:
				kill_arrow(arrow)
			Constants.TELEPORTER:
				teleport_arrow(arrow, spawn)
			Constants.GOAL:
				goal_reached = true
			_:
				pass
	return spawn

func _on_level_select_in_menu(scene_index: int) -> void:
	if scene_index >= level_list.levels.size(): return

	update_level(scene_index - current_level)

func load_level_from_scene(scene: PackedScene, first_load: bool) -> void:
	playing = false
	goal_reached = false
	game_over = false
	editable = true
	steps = 0
	pause()

	gui.control_bar.interaction_painter_button.visible = false
	arrows.clear()
	$BuildAreaLayer.visible = true
	$UserLayer.visible = true
	$ArrowLayer.clear()
	$LevelLayer.clear()
	$ObstacleLayer.clear()
	deselect_blocks()

	var level:Level = scene.instantiate()
	level.init()
	var build_area = level.get_node("BuildAreaLayer")
	var level_layer = level.get_node("LevelLayer")

	curr_level_dev_only = level.dev_only
	if (level.dev_only):
		# Make interaction painter ui visible
		gui.control_bar.interaction_painter_button.visible = true
		# Update interaction tag display (to show current painting tag)
		var tag_display:JuicyButton = gui.control_bar.interaction_painter_button.get_node("TagDisplay")
		tag_display.set_text("Current Tag: " + str(painting_interaction_number))

	# Move cells from level into different layers
	for cell in level_layer.get_used_cells():
		var atlas_coords: Vector2i = level_layer.get_cell_atlas_coords(cell)
		var block_rotation: int = level_layer.get_cell_alternative_tile(cell)
		var block := BLOCK_REGISTRY.get_block(atlas_coords)
		if block.atlas_coords == Constants.ARROW:
			arrows.push_back(Arrow.new(cell, block_rotation))
			continue
		var layer: TileMapLayer
		match block.type:
			BlockResource.BlockType.OBSTACLE:
				layer = $ObstacleLayer
			BlockResource.BlockType.INTERACTABLE:
				layer = $LevelLayer
		layer.set_cell(cell, 0, block.atlas_coords, block_rotation)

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

	redraw_arrows()
	if gui.stats:
		gui.stats.set_steps(steps)
		gui.stats.set_arrows(len(arrows))

# func init_level_data(level:Level) -> void:
# 	# Load cell data from level
# 	var saved_level_data:LevelData = level.get_node("LevelLayer/LevelData")
# 	level_cell_data = saved_level_data.level_cell_data.duplicate(true)

# 	$LevelLayer/LevelAnnotations.update_level_annotations(level_cell_data)


func set_camera_position() -> void:
	var layers = [$LevelLayer, $ObstacleLayer, $ArrowLayer, $BuildAreaLayer]
	var used_rect = Rect2i()
	for layer in layers:
		used_rect = used_rect.merge(layer.get_used_rect())

	if camera and used_rect.has_area():
		var rendered_size = Vector2i($LevelLayer.rendering_quadrant_size, $LevelLayer.rendering_quadrant_size)
		used_rect.size *= rendered_size
		used_rect.position *= rendered_size
		camera.set_camera(used_rect)


func copy_cell(cell: Vector2i, from: TileMapLayer, to: TileMapLayer) -> void:
	to.set_cell(cell,
		from.get_cell_source_id(cell),
		from.get_cell_atlas_coords(cell),
		from.get_cell_alternative_tile(cell))


func process_mouse_edit() -> void:
	$GhostUserLayer.clear()
	gui.mouse_behavior_recursive = \
	 Control.MOUSE_BEHAVIOR_DISABLED if camera.is_dragging() else Control.MOUSE_BEHAVIOR_ENABLED
	if not editable:
		return
	var cell = $UserLayer.local_to_map($UserLayer.get_local_mouse_position())
	if action != ActionType.DELETE_BLOCK and can_place_block(cell) and not camera.is_dragging():
		render_ghost_block(cell)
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
			if level_data.can_place_tag(cell) and level_data.place_tag(cell, painting_interaction_number):
				print("Painted interaction tag ", painting_interaction_number, " onto cell at ", cell)
				$LevelLayer/LevelAnnotations.update_level_annotations(level_data)
		ActionType.CLEAR_TAG:
			level_data.clear_tag(cell)
			$LevelLayer/LevelAnnotations.update_level_annotations(level_data)

func process_selected_blocks() -> void:
	if Input.is_action_just_pressed("SelectBlocks"):
		# Deselect currently held block when starting to select blocks
		gui.toolbox.deselect()
		$SelectUserLayer.clear_highlighted_cells()
		block_select_start = get_global_mouse_position()
	elif Input.is_action_pressed("SelectBlocks"):
		block_select_rect = Rect2(block_select_start, get_global_mouse_position() - block_select_start).abs()
		draw_select_blocks()
	elif Input.is_action_just_released("SelectBlocks"):
		$SelectUserLayer.clear_select_rect()
	elif $SelectUserLayer.is_cells_selected():
		if Input.is_action_just_pressed("DeleteBlock", true):
			$SelectUserLayer.clear_highlighted_cells()
		elif Input.is_action_just_pressed("PlaceBlock", true):
			var mouse_pos = get_global_mouse_position()
			if $SelectUserLayer.in_selected_cells(mouse_pos):
				$SelectUserLayer.start_moving_cells(mouse_pos)
			else:
				$SelectUserLayer.clear_highlighted_cells()
		elif Input.is_action_pressed("PlaceBlock", true) and $SelectUserLayer.dragging_cells:
			var mouse_pos = get_global_mouse_position()
			var new_cell_data: Array[int]
			
			# Save block data to array then erase blocks
			for pos in $SelectUserLayer.moving_positions:
				var user_cell = $UserLayer.local_to_map(pos)
				var atlas_coords = $UserLayer.get_cell_atlas_coords(user_cell)
				var block_rotation = $UserLayer.get_cell_alternative_tile(user_cell)
				var new_block_cell = $UserLayer.local_to_map(pos + mouse_pos - $SelectUserLayer.moving_positions_last)
				new_cell_data.append_array(\
					[ \
						new_block_cell.x, new_block_cell.y, \
						atlas_coords.x, atlas_coords.y, \
						block_rotation
					] \
				)
				
				$UserLayer.erase_cell(user_cell)
			
			# Now reset blocks in new positions from data
			for i in range(0, new_cell_data.size(), 5):
				var new_block_cell = Vector2i(new_cell_data[i], new_cell_data[i + 1])
				
				if new_block_cell in $UserLayer.get_used_cells():
					delete_block(new_block_cell)
				
				$UserLayer.set_cell(\
					new_block_cell, \
					0, \
					Vector2i(new_cell_data[i + 2], new_cell_data[i + 3]), \
					new_cell_data[i + 4] \
				)
				
			$SelectUserLayer.move_selected_cells(mouse_pos)
		elif Input.is_action_just_released("PlaceBlock", true):
			deselect_blocks()

func deselect_blocks() -> void:
	for cell in $UserLayer.get_used_cells():
		if not can_place_block(cell):
			delete_block(cell)
	$SelectUserLayer.stop_moving_cells()

func render_ghost_block(cell: Vector2i) -> void:
	if not gui.toolbox.has_remaining():
		return
	var selected := gui.toolbox.get_selected_block()
	$GhostUserLayer.set_cell(cell, 0, selected.atlas_coords, gui.toolbox.block_rotation)


func _on_step_timer_timeout() -> void:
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
	resolve_collisions()

	# Tile effects, in rounds. Splitter children are merged per tile, join
	# the game, can fight, and then interact with the tile they landed on,
	# including splitting again (chain splits happen within the same step)
	var destroyed: Array[Vector2i] = []
	var chain_fired: Dictionary = {}
	var batch: Array[Arrow] = moving
	var is_chain = false
	while true:
		var spawned = process_interactions(batch, is_chain, chain_fired, destroyed)
		if spawned.is_empty():
			break
		var children: Array[Arrow] = []
		for child in spawned.values():
			arrows.push_back(child)
			children.append(child)
		resolve_collisions()
		batch = children
		is_chain = true
	for cell in destroyed:
		$LevelLayer.erase_cell(cell)

	steps += 1
	redraw_arrows()
	if gui.stats:
		gui.stats.set_steps(steps)
		gui.stats.set_arrows(len(arrows))

	# Win/lose is decided once per tick, so order of arrows doesn't matter.
	if goal_reached:
		print("GOAL!")
		goal_reached = true
		pause()
		show_level_complete_menu()
		
	elif arrows.is_empty():
		print("Game over!")
		game_over = true
		pause()
		
	if not game_over:
		$LevelSfxPlayer.stream = MOVE_SOUND
		$LevelSfxPlayer.play()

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
		_on_step_timer_timeout()
		start_time = Time.get_ticks_usec()
	process_mouse_edit()
	
	if not camera.is_dragging() and editable:
		process_selected_blocks()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and editable \
		and event.pressed and not event.echo \
		and event.keycode >= KEY_0 and event.keycode <= KEY_9:
			# Ordinarily hitting 0 - 9 selects block from toolbox
			# In tag painting mode, it changs tag to paint
			if (painting_interactions):
				select_tag_from_keybind(event)
			else:
				select_block_from_keybind(event)
	
	if event.is_action_pressed("PauseToggle"):
		if playing:
			pause()
		else:
			play()
	elif event.is_action_pressed("PauseMenuToggle"):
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
	elif event.is_action_pressed("LevelSelectMenuToggle"):
		var level_menu := _open(LEVEL_MENU)
		level_menu.level_chosen.connect(func(index: int) -> void:
			_on_level_select_in_menu(index)
			_resume())
	elif event.is_action_pressed("PlaceBlock", false, true) and \
		not camera.is_dragging() and editable and \
		not painting_interactions:
			action = ActionType.PLACE_BLOCK

	# If in interaction painting mode, left click paints interaction tags instead of blocks
	elif event.is_action_pressed("PlaceBlock", false, true) and \
		not camera.is_dragging() and editable and \
		painting_interactions:
			action = ActionType.PLACE_TAG

	elif event.is_action_pressed("DeleteBlock", false, true) and editable \
	and not painting_interactions:
		action = ActionType.DELETE_BLOCK
	
	# If in interaction painting mode, left click paints interaction tags instead of blocks
	elif event.is_action_pressed("DeleteBlock", false, true) and editable \
	and painting_interactions:
		action = ActionType.CLEAR_TAG

	elif event.is_action_released("PlaceBlock") \
		or event.is_action_released("DeleteBlock") \
		or camera.is_dragging():
		action = ActionType.NONE
	elif event.is_action_pressed("RotateBlockCW"):
		gui.toolbox.rotate_block(1)
	elif event.is_action_pressed("RotateBlockCCW"):
		gui.toolbox.rotate_block(-1)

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
	painting_interaction_number = selected_tag

	gui.control_bar.update_tag_display(selected_tag)

func can_place_block(cell: Vector2i):
	# Player can only place blocks in the buildable area
	if cell not in $BuildAreaLayer.get_used_cells():
		return false
	# Player cannot place blocks in occupied cells
	var layers = [$LevelLayer, $ObstacleLayer, $ArrowLayer]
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
		gui.toolbox.change_block_count(existing_block, {}, +1)

	$UserLayer.set_cell(cell, 0, selected.atlas_coords, gui.toolbox.block_rotation)
	gui.toolbox.change_selected_count(-1)

	# Update level data
	level_data.process_block_update(cell, LevelData.UPDATE.PLACE, selected.atlas_coords)

	return true

# # Placing/painting interaction tags - for the level creator
# func can_place_tag(cell: Vector2i) -> bool:
# 	# Cell must have a block in it, i.e, cannot be blank.
# 	# So must be in one of the layers.
# 	var layer: TileMapLayer
# 	for potential_layer: TileMapLayer in [$UserLayer, $ObstacleLayer]:
# 		if cell in potential_layer.get_used_cells():
# 			layer = potential_layer

# 	# Cell is not used
# 	if not layer:
# 		print("No block at this cell, can't place tag")
# 		return false	

# 	return true

# func place_tag(cell: Vector2i) -> bool:
# 	# Set level data at that cell to the current interaction tag

# 	# If cell is already the right number, do nothing
# 	if level_cell_data[cell].interaction_tag == painting_interaction_number:
# 		return false

# 	level_cell_data[cell].interaction_tag = painting_interaction_number
# 	return true

# func clear_tag(cell: Vector2i) -> void:
# 	if (cell not in level_cell_data) or (level_cell_data[cell].interaction_tag == -1):
# 		print("No tag to clear at ", cell)
# 		return
	
# 	var currTag: int = level_cell_data[cell].interaction_tag
# 	level_cell_data[cell].interaction_tag = -1
# 	print("Cleared tag ", currTag, " from", cell)

func delete_block(cell: Vector2i) -> bool:
	var atlas_coords = $UserLayer.get_cell_atlas_coords(cell)
	if atlas_coords == Constants.EMPTY:
		return false
	var existing_block = BLOCK_REGISTRY.get_block(atlas_coords)
	$UserLayer.erase_cell(cell)
	gui.toolbox.change_block_count(existing_block, {}, +1)

	# Remove from cell data
	level_data.process_block_update(cell, LevelData.UPDATE.REMOVE, Vector2.ZERO) # The vector passed in for remove doesn't do anything
	return true

	
func draw_select_blocks() -> void:
	var highlighted_cells: Array[Rect2]
	var cell_size = Vector2($UserLayer.tile_set.tile_size)
	for cell in $UserLayer.get_used_cells():
		var cell_rect = Rect2(Vector2(cell) * cell_size, cell_size)
		if block_select_rect.intersects(cell_rect):
			highlighted_cells.push_back(cell_rect)
	$SelectUserLayer.set_render_targets(block_select_rect, highlighted_cells)


func _open(packed_scene: PackedScene) -> Control:
	overlay = packed_scene.instantiate()
	ui_layer.add_child(overlay)
	overlay.closed.connect(_resume)
	get_tree().paused = true
	get_viewport().set_input_as_handled()
	return overlay
	
	
func _resume() -> void:
	get_tree().paused = false
	if overlay:
		overlay.queue_free()
		overlay = null


func _on_pause_pressed() -> void:
	_open(PAUSE_MENU)
