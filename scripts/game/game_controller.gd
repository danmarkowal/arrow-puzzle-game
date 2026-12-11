extends Node2D
class_name GameController


signal new_level_loaded(new_metadata: LevelMetadata)
signal play_state_changed(is_playing: bool)


const MOVE_SFX := preload("res://resources/level_sfx/move_sfx.tres")

const PLAY_SOUND := preload("res://audio/play.wav")
const PAUSE_SOUND := preload("res://audio/pause.wav")
const RESTART_SOUND := preload("res://audio/restart.wav")

const PAUSE_MENU: PackedScene = preload("res://scenes/ui/screens/pause_menu.tscn")
const LEVEL_MENU: PackedScene = preload("res://scenes/ui/screens/level_menu.tscn")
const LEVEL_COMPLETE_MENU: PackedScene = preload("res://scenes/ui/components/level_complete_menu.tscn")
const FINISHED_LEVELS_MENU: PackedScene = preload("res://scenes/ui/screens/finished_all_levels_menu.tscn")
const CONFIRM_DIALOG: PackedScene = preload("res://scenes/ui/components/confirmation_message.tscn")

const START_MENU_PATH := "res://scenes/ui/screens/start_menu.tscn"


@export var current_level: int = 0
@export var step_time: float = 0.2
@export var level_list: LevelList
@export var gui: GUI
@export var camera: InputCam
@export var ui_layer: CanvasLayer
@export var in_main_menu: bool


var playing: bool = false
var goal_reached: bool = false
var game_over: bool = false

var curr_level_dev_only: bool = false

var steps: int = 0
var start_time: int = 0
var overlay: Control
var should_pause: bool
var is_level_tutorial: bool
var in_finished_menu: bool

@onready var num_of_levels: int = level_list.levels.size()

@onready var sfx_player: SfxPlayer = $SfxPlayer

@onready var level_data: LevelData = $LevelData
@onready var level_saver: LevelSaver = $LevelSaver
@onready var build_manager: BuildManager = $BuildManager
@onready var simulation_manager: SimulationManager = $SimulationManager
@onready var particle_manager: ParticleManager = $ParticleManager


# Assigned in inspector
@export var obstacle_layer: TileMapLayer
@export var build_area_layer: TileMapLayer
@export var user_layer: TileMapLayer

@export var interactable_layer: TileMapLayer
@export var display_layer: TileMapLayer
@export var arrow_layer: TileMapLayer


func add_tiles(src_layer: TileMapLayer) -> void:
	simulation_manager.load_layer(src_layer)
	redraw_arrows()


func play() -> void:
	if playing or goal_reached or game_over:
		return
	build_manager.snap_back_selected_cells()
	# Only add the user tiles once, when the user first presses play without a reset
	if build_manager.editable:
		add_tiles(build_manager.user_layer)
		simulation_manager.disable_disabled_blocks()
		build_manager.play()

	playing = true
	start_time = Time.get_ticks_usec()
	sfx_player.play_sound(SfxPlayer.SoundType.UI, PLAY_SOUND)
	# In case we had any SFX queued up from before
	sfx_player.clear_level_sounds()
	play_state_changed.emit(true)


func pause() -> void:
	if not playing:
		return
	playing = false
	sfx_player.play_sound(SfxPlayer.SoundType.UI, PAUSE_SOUND)


func restart(first_load: bool) -> void:
	if level_list.levels.is_empty():
		push_warning("No level scenes assigned.")
		return
	if not first_load and build_manager.editable:
		# No need to restart in this case
		return
	load_level_from_scene(level_list.levels[current_level], first_load)
	if not first_load:
		sfx_player.play_sound(SfxPlayer.SoundType.UI, RESTART_SOUND)
	
	play_state_changed.emit(false)


func update_level(offset: int) -> void:
	var next_level_index := current_level + offset
	if next_level_index < 0 or not SaveData.is_level_unlocked(next_level_index):
		return
	if next_level_index >= num_of_levels:
		pause()
		return
	if level_list.is_dev_level(next_level_index) and not Constants.DEVELOPER_MODE:
		# Level we want to go to is a dev level and not in dev mode, skip over it.
		update_level(offset + 1 if offset > 0 else offset - 1)
		return
	current_level += offset
	restart(true)


func previous_level() -> void:
	update_level(-1)


func next_level() -> void:
	update_level(+1)


func _on_goal_reached() -> void:
	goal_reached = true


func _on_all_arrows_dead() -> void:
	game_over = true
	if gui and not in_main_menu:
		gui.control_bar.glow_restart(true)


# Called when the node enters the scene tree for the first time
func _ready() -> void:
	build_manager.in_main_menu = in_main_menu

	if SaveData.save_data == null:
		SaveData.load_save_data()
	
	if GameState.start_level >= 0:
		current_level = GameState.start_level
		GameState.start_level = -1
	if in_main_menu:
		call_deferred("start_showcase")
	else:
		call_deferred("setup")

	# Initialise build manager
	build_manager.initialise(gui, camera)


func universal_setup() -> void:
	simulation_manager.goal_reached.connect(_on_goal_reached)
	simulation_manager.all_arrows_dead.connect(_on_all_arrows_dead)


func setup() -> void:
	gui.control_bar.play.connect(play)
	gui.control_bar.pause.connect(pause)
	gui.control_bar.undo.connect(build_manager.undo)
	gui.control_bar.clear.connect(build_manager.clear)
	gui.control_bar.restart.connect(restart.bind(false))
	gui.control_bar.toggle_linking_mode.connect(build_manager.toggle_linking_mode)
	gui.level_select.next.connect(request_level_change.bind(1))
	gui.level_select.previous.connect(request_level_change.bind(-1))
	gui.pause_button.pressed.connect(_on_pause_pressed)

	build_manager.link_tag_changed.connect(gui.control_bar.update_tag_display)
	build_manager.linking_mode_changed.connect(gui.control_bar.update_linking_mode_display)
	build_manager.linking_mode_changed.connect(gui.toolbox.on_linking_mode_changed)

	universal_setup()
	restart(true)


# Equivalent of setup for start menu
func start_showcase() -> void:
	current_level = 0
	build_area_layer.visible = false
	universal_setup()
	restart(true)
	play()


# lets levels start and "loop" at the start menu
func advance_showcase() -> void:
	if not is_inside_tree():
		return
	current_level = (current_level + 1) % num_of_levels
	restart(true)
	play()


func redraw_arrows() -> void:
	# Redrawing from the arrow list avoids erasing a tile another arrow is on
	arrow_layer.clear()
	for arrow in simulation_manager.arrows:
		arrow_layer.set_cell(arrow.position, 0, Constants.ARROW, arrow.facing)


func _on_level_select_in_menu(scene_index: int) -> void:
	if scene_index >= num_of_levels:
		return
	update_level(scene_index - current_level)


func load_level_from_scene(scene: PackedScene, first_load: bool) -> void:
	var level: Level = scene.instantiate()
	level.init()
	var imported_build_area = level.get_node("BuildAreaLayer")
	var imported_level_layer = level.get_node("LevelLayer")
	var imported_level_data = level.get_node("LevelLayer/LevelData")
	is_level_tutorial = level.metadata.is_tutorial
	curr_level_dev_only = level.metadata.dev_only

	initialise_game_state()
	simulation_manager.on_load_from_scene()

	# For level creator, load its 'level to load in' for editing instead of the level creator itself.
	var edit_instance: Level = null
	if level.level_to_edit:
		edit_instance = level.level_to_edit.instantiate()
		edit_instance.init()
		imported_build_area = edit_instance.get_node("BuildAreaLayer")
		imported_level_data = edit_instance.get_node("LevelLayer/LevelData")

		level_saver.init(true, edit_instance.metadata)
	else:
		level_saver.init(false, null)

	add_tiles(imported_level_layer)

	if first_load:
		particle_manager.clear_particles()
		# Only clear the user layer if we are starting a fresh level
		user_layer.clear()
		if edit_instance:
			var edit_level_layer: TileMapLayer = edit_instance.get_node("LevelLayer")
			user_layer.tile_map_data = edit_level_layer.tile_map_data
		build_area_layer.clear()
		for cell in imported_build_area.get_used_cells():
			build_area_layer.set_cell(cell, 0, Constants.BUILD_AREA)
		if not in_main_menu:
			gui.toolbox.init(level.metadata.item_stacks)
		# This has to be set after cells are copied so the center is correctly
		# calculated
		set_camera_position()

		level_data.init_level_data(imported_level_data)

	simulation_manager.disable_disabled_blocks()
	
	new_level_loaded.emit(level.metadata)
	
	# The instantiated scene is never added to the tree, so we free it
	level.free()
	if edit_instance:
		edit_instance.free()

	if gui and gui.stats:
		gui.stats.set_steps(steps)
		gui.stats.set_arrows(len(simulation_manager.arrows))


func request_level_change(offset: int) -> void:
	should_pause = true
	var target := current_level + offset
	if target < 0 or target >= num_of_levels:
		return
	if not SaveData.is_level_unlocked(target):
		return
	if user_layer.get_used_cells().is_empty():
		update_level(offset)
		return
		
	_open(CONFIRM_DIALOG)
	overlay.confirmed.connect(func() -> void:
		_resume()
		update_level(offset)
	)
	overlay.closed.connect(func() -> void:
		_resume()
	)


func initialise_game_state() -> void:
	playing = false
	goal_reached = false
	game_over = false
	steps = 0
	if gui:
		gui.control_bar.glow_restart(false)
	pause()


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


func step() -> void:
	simulation_manager.process_step()

	steps += 1
	redraw_arrows()
	if gui and gui.stats:
		gui.stats.set_steps(steps)
		gui.stats.set_arrows(len(simulation_manager.arrows))

	# Win/lose is decided once per tick, so order of arrows doesn't matter.
	# Save data is updated with the user stats for the current level
	if goal_reached:
		goal_reached = true
		if not in_main_menu:
			SaveData.update_save_data(
				str(current_level),
				{
					SaveData.MIN_STEPS: steps,
					SaveData.MIN_BLOCKS: gui.toolbox.get_num_used_blocks()
				}
			)
			SaveData.write_save_data()
		
		pause()
		should_pause = false
		if is_level_tutorial:
			_resume()
			next_level()
		elif in_main_menu:
			advance_showcase()
		elif current_level + 1 == num_of_levels:
			show_completed_menu(FINISHED_LEVELS_MENU)
		else:
			show_completed_menu(LEVEL_COMPLETE_MENU)
		
	elif game_over:
		pause()
		if in_main_menu:
			advance_showcase()
		else:
			pass
		
	if not game_over:
		sfx_player.queue_level_sound(MOVE_SFX)
		sfx_player.flush_level_sounds()


# Passes the number of steps and total blocks used; handles buttons on the menu
func show_completed_menu(scene: PackedScene) -> void:
	_open(scene)
	overlay.set_steps(steps)
	overlay.set_blocks(user_layer.get_used_cells().size())
	in_finished_menu = true
	if scene == LEVEL_COMPLETE_MENU:
		overlay.next.connect(func() -> void:
			in_finished_menu = false
			_resume()
			next_level())
	overlay.restart.connect(func() -> void:
		in_finished_menu = false
		_resume()
		restart(false))
	overlay.main_menu.connect(func() -> void:
		in_finished_menu = false
		get_tree().paused = false
		get_tree().change_scene_to_packed(load(START_MENU_PATH) as PackedScene))


func _process(_delta: float) -> void:
	var elapsed := Time.get_ticks_usec() - start_time
	if playing and elapsed >= 1_000_000 * step_time:
		step()
		start_time = Time.get_ticks_usec()


func _unhandled_input(event: InputEvent) -> void:
	if in_main_menu or in_finished_menu:
		return
	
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
		request_level_change(1)

	elif event.is_action_pressed("PrevLevel"):
		request_level_change(-1)

	# Dev levels - level creator, keybind to save level to disk
	elif event.is_action_pressed("SaveLayer_Dev"):
		if not curr_level_dev_only:
			return

		level_saver.save_current_level(level_data)
		print("Saved level to disk.")


func _open(packed_scene: PackedScene) -> void:
	build_manager.snap_back_selected_cells()
	var loaded_overlay: Control = packed_scene.instantiate()
	if loaded_overlay is PauseMenu:
		loaded_overlay.build_manager = build_manager
		
	overlay = loaded_overlay
	ui_layer.add_child(overlay)
	loaded_overlay.closed.connect(_resume)
	if should_pause:
		get_tree().paused = true
	get_viewport().set_input_as_handled()


func _resume() -> void:
	get_tree().paused = false
	if overlay:
		overlay.queue_free()
		overlay = null
		


func _on_pause_pressed() -> void:
	should_pause = true
	_open(PAUSE_MENU)
