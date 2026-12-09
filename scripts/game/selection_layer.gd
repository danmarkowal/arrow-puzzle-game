extends Node2D
class_name SelectionLayer


@export var select_window_colour: Color
@export var ghost_block_colour: Color
@export var invalid_ghost_block_colour: Color



@onready var ghost_block_layer: TileMapLayer = $GhostBlockLayer
@onready var overlay: Node2D = $Overlay


const GHOST_LAYER_ALPHA : float = 0.35


var select_rect_start: Vector2
var select_rect: Rect2
var ghost_cells: Array[Cell]
var original_cells: Array[Vector2i]
var drag_start_cell: Vector2i
var dragging_cells: bool = false
var hover_cell: Cell = null
var invalid_placement: bool = true

var ghost_cell_placement_validity: Dictionary [Vector2i, bool]


func _ready() -> void:
	overlay.draw.connect(_on_overlay_draw)


func set_ghost_blocks(new_cells: Array[Cell]) -> void:
	ghost_cells = new_cells
	_refresh()


func clear_ghost_blocks() -> void:
	ghost_cells.clear()
	_refresh()


func set_hover_block(cell: Cell) -> void:
	if cell == null and hover_cell == null:
		return
	hover_cell = cell
	_refresh()


func set_select_rect(start: bool) -> void:
	if start:
		select_rect_start = get_global_mouse_position()
	else:
		var mouse_pos := get_global_mouse_position()
		select_rect = Rect2(select_rect_start, mouse_pos - select_rect_start).abs()
	overlay.queue_redraw()


func clear_select_rect() -> void:
	select_rect = Rect2(Vector2.ZERO, Vector2.ZERO)
	overlay.queue_redraw()


func clear_render_targets() -> void:
	ghost_cells.clear()
	select_rect = Rect2(Vector2.ZERO, Vector2.ZERO)
	_refresh()


func is_ghosts_selected() -> bool:
	return not ghost_cells.is_empty()


func get_cell_rect(cell_pos: Vector2i) -> Rect2:
	var cell_size := Vector2(ghost_block_layer.tile_set.tile_size)
	return Rect2(Vector2(cell_pos) * cell_size, cell_size)


func in_ghost_cells(point: Vector2) -> bool:
	for cell in ghost_cells:
		if get_cell_rect(cell.position).has_point(point):
			return true
	return false


func start_moving_cells(start: Vector2) -> void:
	dragging_cells = true
	original_cells.clear()
	for cell in ghost_cells:
		original_cells.append(cell.position)
	drag_start_cell = ghost_block_layer.local_to_map(start)
	_refresh()


func move_selected_cells(mouse_pos: Vector2) -> void:
	var offset := ghost_block_layer.local_to_map(mouse_pos) - drag_start_cell
	for i in ghost_cells.size():
		ghost_cells[i].position = original_cells[i] + offset
	_refresh()


func stop_moving_cells() -> void:
	dragging_cells = false
	clear_render_targets()


func _refresh() -> void:
	ghost_block_layer.clear()
	ghost_block_layer.self_modulate = invalid_ghost_block_colour if invalid_placement else ghost_block_colour
	ghost_block_layer.self_modulate.a = GHOST_LAYER_ALPHA
	if dragging_cells:
		for cell in ghost_cells:
			ghost_block_layer.set_cell(cell.position, 0, cell.atlas_coords, cell.block_rotation)
	if hover_cell != null:
		ghost_block_layer.set_cell(hover_cell.position, 0, hover_cell.atlas_coords, hover_cell.block_rotation)
	overlay.queue_redraw()


func _on_overlay_draw() -> void:
	for cell in ghost_cells:
		var render_colour := invalid_ghost_block_colour if not ghost_cell_placement_validity[cell.position] else ghost_block_colour
		overlay.draw_rect(get_cell_rect(cell.position), Color(render_colour, GHOST_LAYER_ALPHA))
		overlay.draw_rect(get_cell_rect(cell.position), render_colour, false, 2.0)
	overlay.draw_rect(select_rect, select_window_colour)
