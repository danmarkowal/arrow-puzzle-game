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

var curr_level_dev_only: bool = false

var steps: int = 0
var start_time: int = 0
var overlay: Control
var should_pause: bool

@onready var level_sfx_player: AudioStreamPlayer = $LevelSfxPlayer
@onready var ui_sfx_player: AudioStreamPlayer = $UiSfxPlayer

@onready var level_data: LevelData = $LevelData
@onready var level_saver: LevelSaver = $LevelSaver
@onready var build_manager: BuildManager = $BuildManager
@onready var interactions_manager: InteractionsManager = $InteractionsManager

@onready var obstacle_layer: TileMapLayer = $ObstacleLayer
@onready var build_area_layer: TileMapLayer = $BuildAreaLayer
@onready var user_layer: TileMapLayer = $UserLayer

@onready var interactable_layer: TileMapLayer = $InteractableLayer
@onready var display_layer: TileMapLayer = $DisplayLayer
@onready var arrow_layer: TileMapLayer = $ArrowLayer


func add_tiles(src_layer: TileMapLayer):
	for cell in src_layer.get_used_cells():
		var atlas_coords: Vector2i = src_layer.get_cell_atlas_coords(cell)
		var block_rotation: int = src_layer.get_cell_alternative_tile(cell)
		var block := BLOCK_REGISTRY.get_block(atlas_coords)
		if block.atlas_coords == Constants.ARROW:
			interactions_manager.arrows.push_back(Arrow.new(cell, block_rotation))
			continue
		if block.has_flags(BlockResource.TypeFlagBits.OBSTACLE):
			obstacle_layer.set_cell(cell, 0, block.atlas_coords, block_rotation)
		if block.has_flags(BlockResource.TypeFlagBits.INTERACTABLE):
			interactable_layer.set_cell(cell, 0, block.atlas_coords, block_rotation)
		display_layer.set_cell(cell, 0, block.atlas_coords, block_rotation)
	redraw_arrows()


func play() -> void:
	if playing or goal_reached or game_over:
		return
	build_manager.snap_back_selected_cells()
	# Only add the user tiles once, when the user first presses play without a reset
	if build_manager.editable:
		add_tiles(build_manager.user_layer)
		build_manager.play()

	playing = true
	start_time = Time.get_ticks_usec()
	ui_sfx_player.stream = PLAY_SOUND
	ui_sfx_player.play()


func pause() -> void:
	if not playing:
		return
	playing = false
	ui_sfx_player.stream = PAUSE_SOUND
	ui_sfx_player.play()

func restart(first_load: bool) -> void:
	if level_list.levels.is_empty():
		push_warning("No level scenes assigned.")
		return
	if not first_load and build_manager.editable:
		# No need to restart in this case
		return
	load_level_from_scene(level_list.levels[current_level], first_load)
	if not first_load:
		ui_sfx_player.stream = RESTART_SOUND
		ui_sfx_player.play()

func update_level(offset: int) -> void:
	if current_level + offset < 0:
		return
	if current_level + offset >= len(level_list.levels):
		pause()
		return
	current_level += offset
	restart(true)


func previous_level() -> void:
	update_level(-1)


func next_level() -> void:
	update_level(1)

func _on_goal_reached() -> void:
	goal_reached = true

# Called when the node enters the scene tree for the first time
func _ready() -> void:
	if SaveData.save_data == null:
		SaveData.load_save_data()
	
	if GameState.start_level >= 0:
		current_level = GameState.start_level
		GameState.start_level = -1

	# Initialise build manager
	build_manager.initialise(gui, camera)

	call_deferred("setup")

func setup() -> void:
	gui.control_bar.play.connect(play)
	gui.control_bar.pause.connect(pause)
	gui.control_bar.clear.connect(build_manager.clear)
	gui.control_bar.restart.connect(restart.bind(false))
	gui.control_bar.toggle_linking_mode.connect(build_manager.toggle_linking_mode)
	gui.level_select.next.connect(next_level)
	gui.level_select.previous.connect(previous_level)
	gui.pause_button.pressed.connect(_on_pause_pressed)

	interactions_manager.goal_reached.connect(_on_goal_reached)
	restart(true)


func redraw_arrows() -> void:
	# Redrawing from the arrow list avoids erasing a tile another arrow is on
	arrow_layer.clear()
	for arrow in interactions_manager.arrows:
		arrow_layer.set_cell(arrow.position, 0, Constants.ARROW, arrow.facing)


func _on_level_select_in_menu(scene_index: int) -> void:
	if scene_index >= level_list.levels.size():
		return
	update_level(scene_index - current_level)


func load_level_from_scene(scene: PackedScene, first_load: bool) -> void:
	playing = false
	goal_reached = false
	game_over = false
	build_manager.editable = true
	steps = 0
	pause()

	# Initialise GUI things
	gui.control_bar.link_mode_button.visible = false
	
	if SaveData.save_data == null:
		SaveData.load_save_data()
	
	# Logical layers
	interactions_manager.arrows.clear()
	interactable_layer.clear()
	obstacle_layer.clear()
	
	# Visible layers
	build_area_layer.visible = true
	user_layer.visible = true
	display_layer.clear()
	arrow_layer.clear()
	build_manager.snap_back_selected_cells()

	var level: Level = scene.instantiate()
	level.init()
	var build_area = level.get_node("BuildAreaLayer")
	var level_layer = level.get_node("LevelLayer")

	gui.trigger_control_hints(level)

	curr_level_dev_only = level.dev_only
	if (level.dev_only):
		# Make link mode button visible
		gui.control_bar.link_mode_button.visible = true
		# Update interaction tag display (to show current tag)
		var tag_display: JuicyButton = gui.control_bar.link_mode_button.get_node("TagDisplay")
		tag_display.set_text("Current Tag: " + str(build_manager.current_link_tag))

	add_tiles(level_layer)

	if first_load:
		# Only clear the user layer if we are starting a fresh level
		user_layer.clear()
		build_area_layer.clear()
		for cell in build_area.get_used_cells():
			build_area_layer.set_cell(cell, 0, Constants.BUILD_AREA)
		gui.toolbox.init(level.item_stacks)
		# This has to be set after cells are copied so the center is correctly
		# calculated
		set_camera_position()

		level_data.init_level_data(level)

	# The instantiated scene is never added to the tree, so we free it
	level.free()

	if gui.stats:
		gui.stats.set_steps(steps)
		gui.stats.set_arrows(len(interactions_manager.arrows))

func set_camera_position() -> void:
	var layers = [display_layer, arrow_layer, build_area_layer]
	var used_rect = Rect2i()
	for layer in layers:
		used_rect = used_rect.merge(layer.get_used_rect())

	if camera and used_rect.has_area():
		var rendered_size = Vector2i(interactable_layer.rendering_quadrant_size, interactable_layer.rendering_quadrant_size)
		used_rect.size *= rendered_size
		used_rect.position *= rendered_size
		camera.set_camera(used_rect)


func copy_cell(cell: Vector2i, from: TileMapLayer, to: TileMapLayer) -> void:
	to.set_cell(cell,
		from.get_cell_source_id(cell),
		from.get_cell_atlas_coords(cell),
		from.get_cell_alternative_tile(cell))


func step() -> void:
	interactions_manager.process_step()

	steps += 1
	redraw_arrows()
	if gui.stats:
		gui.stats.set_steps(steps)
		gui.stats.set_arrows(len(interactions_manager.arrows))

	# Win/lose is decided once per tick, so order of arrows doesn't matter.
	# Save data is updated with the user stats for the current level
	if goal_reached:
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
		
	elif interactions_manager.arrows.is_empty():
		print("Game over!")
		game_over = true
		pause()
		
	if not game_over:
		level_sfx_player.stream = MOVE_SOUND
		level_sfx_player.play()
			

# Passes the number of steps and total blocks used
# Handles buttons on the menu
func show_level_complete_menu() -> void:
	var menu := _open(LEVEL_COMPLETE_MENU)
	menu.set_steps(steps)
	menu.set_blocks(user_layer.get_used_cells().size())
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

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("PauseToggle"):
		if playing:
			pause()
		else:
			play()

	elif event.is_action_pressed("PauseMenuToggle"):
		should_pause = true
		_open(PAUSE_MENU)
		return

	elif event.is_action_pressed("Restart"):
		restart(false)

	elif event.is_action_pressed("NextLevel"):
		next_level()

	elif event.is_action_pressed("PrevLevel"):
		previous_level()

	# Dev levels - level creator, keybind to save level to disk
	elif event.is_action_pressed("SaveLayer_Dev"):
		if not curr_level_dev_only:
			return

		level_saver.save_current_level(level_data)
		print("Saved level to disk.")
	
func _open(packed_scene: PackedScene) -> Control:
	build_manager.snap_back_selected_cells()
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
