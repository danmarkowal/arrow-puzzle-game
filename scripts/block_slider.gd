extends Control
class_name BlockSlider


signal on_value_changed(new_value: float)


const MAZE_TILE_SET := preload("res://resources/maze_tile_set.tres")

const PLACE_BLOCK_SOUND := preload("res://audio/place_block.wav")
const REMOVE_BLOCK_SOUND := preload("res://audio/remove_block.wav")


@export var max_num_blocks := 16
@export var min_value := 0.0
@export var max_value := 1.0
@export var value := 0.5
@export var sfx_bus: String = "Master"


@onready var block_layer: TileMapLayer = $BlockLayer
@onready var ghost_block_layer: TileMapLayer = $GhostBlockLayer
@onready var sfx_player: AudioStreamPlayer = $SfxPlayer


var is_hovered := false
var is_dragging := false
var steps := 0


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	custom_minimum_size.x = MAZE_TILE_SET.tile_size.x * max_num_blocks
	custom_minimum_size.y = MAZE_TILE_SET.tile_size.y
	mouse_entered.connect(func(): is_hovered = true)
	mouse_exited.connect(func(): is_hovered = false)
	sfx_player.bus = sfx_bus
	_refresh_blocks()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	var t: float = clamp(get_local_mouse_position().x / size.x, 0.0, 1.0)
	if is_dragging:
		var prev_value = value
		value = remap(t, 0.0, 1.0, min_value, max_value)
		if not is_equal_approx(prev_value, value):
			on_value_changed.emit(value)
		var prev_steps = steps
		_refresh_blocks()
		if steps > prev_steps:
			_play_sound(true)
		elif steps < prev_steps:
			_play_sound(false)
	_refesh_ghost_blocks(t)


func _refresh_blocks():
	block_layer.clear()
	var t: float = remap(value, min_value, max_value, 0.0, 1.0)
	var progress: float = t * max_num_blocks
	var num_blocks: int = floor(progress)
	# Kinda scuffed but whatever
	steps = floor(progress / 0.5)
	for i in num_blocks:
		var block_coords := Vector2i(i, 0)
		block_layer.set_cell(block_coords, 0, Constants.WALL)
	var remainder = (t * max_num_blocks) - num_blocks
	if remainder >= 0.5:
		block_layer.set_cell(Vector2i(num_blocks, 0), 0, Constants.BREAKABLE_WALL)
		

func _refesh_ghost_blocks(hover_t: float):
	ghost_block_layer.clear()
	if not is_hovered:
		return
	var t: float = remap(value, min_value, max_value, 0.0, 1.0)
	var num_blocks: int = round(t * max_num_blocks)
	var num_ghost_blocks: int = floor(hover_t * max_num_blocks)
	for i in range(num_blocks, num_ghost_blocks):
		var block_coords := Vector2i(i, 0)
		ghost_block_layer.set_cell(block_coords, 0, Constants.WALL)
	var remainder = (hover_t * max_num_blocks) - num_ghost_blocks
	if remainder >= 0.5:
		ghost_block_layer.set_cell(Vector2i(num_ghost_blocks, 0), 0, Constants.BREAKABLE_WALL)
	
	
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton \
	and event.button_index == MouseButton.MOUSE_BUTTON_LEFT:
		is_dragging = event.is_pressed()
		

func _play_sound(increased: bool) -> void:
	var stream: AudioStream
	if increased:
		stream = PLACE_BLOCK_SOUND
	else:
		stream = REMOVE_BLOCK_SOUND
	sfx_player.stream = stream
	sfx_player.play()
