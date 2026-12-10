@tool
extends Node2D
class_name LevelAnnotations

const CELLS_ATLAS := preload("res://resources/cells_atlas.tres") as AtlasTexture
const CELLS_TILE_SET := preload("res://resources/maze_tile_set.tres") as TileSet

@export var level_data: LevelData

var cell_data: Dictionary[Vector2i, BlockData]

var ANNOTATION_FONT: Font = ThemeDB.fallback_font
const ANNOTATION_SIZE: int = 14
const ANNOTATION_OUTLINE_SIZE: int = 4
const ANNOTATION_INSET: float = 4.0
const LINK_OVERLAY_ALPHA: float = 0.25

# Get portal texture from atlas
var tile_set_atlas: TileSetAtlasSource = CELLS_TILE_SET.get_source(0)
var portal_texture := tile_set_atlas.get_tile_texture_region(Constants.TELEPORTER)
var in_dev: bool
var is_playing: bool = false

func _ready() -> void:
	# If this runs in the editor (cause of @tool) this will fail
	if not Engine.is_editor_hint():
		level_data.level_data_changed.connect(update_level_annotations)
	

func _draw() -> void:
	var layer := get_parent() as TileMapLayer
	if layer == null:
		return
	annotate_cells(layer)


func set_playing(val: bool) -> void:
	is_playing = val
	queue_redraw()


# Draw tag annotations on cells whose tag is not default (-1)
func annotate_cells(layer: TileMapLayer) -> void:
	for coords in cell_data:
		var data:BlockData = cell_data[coords]
		
		# Center of block for annotations
		var center: Vector2 = layer.map_to_local(coords)

		# For portals, color their colour
		if data.cell_type_id == Constants.TELEPORTER:
			# Takes in a rectangular region, so we have to make the bounds from the center
			var bound:Vector2 = (Vector2.ONE * Constants.CELL_SIZE / 2)
			var top_left_corner: Vector2 = Vector2(center[0] - (bound[0]), center[1] - bound[1])

			draw_texture_rect_region(tile_set_atlas.texture, Rect2(top_left_corner, 2 * bound), portal_texture, Constants.PORTAL_COLOURS[data.interaction_tag])

		# In dev mode, annotate disabled blocks.
		# In the level creator, disabled blocks wont immediately show as disabled as that only happens when loaded from scene
		if in_dev and data.disabled and not is_playing:
			var size: Vector2 = Vector2.ONE * Constants.CELL_SIZE
			draw_rect(Rect2(center - size / 2, size), Color(0, 0, 0, 0.6))

		if data.interaction_tag == -1:
			continue
		
		# Draw label
		var x_pos = center[0] - ANNOTATION_INSET
		var y_pos = center[1] + (0.5 * Constants.CELL_SIZE)
		draw_string_outline(ANNOTATION_FONT, Vector2(x_pos, y_pos), str(data.interaction_tag), HORIZONTAL_ALIGNMENT_CENTER, Constants.CELL_SIZE, ANNOTATION_SIZE, ANNOTATION_OUTLINE_SIZE, Color.BLACK)
		draw_string(ANNOTATION_FONT, Vector2(x_pos, y_pos), str(data.interaction_tag), HORIZONTAL_ALIGNMENT_CENTER, Constants.CELL_SIZE, ANNOTATION_SIZE, Color.WHITE)

func update_level_annotations() -> void:
	cell_data = level_data.level_cell_data
	queue_redraw()

func update_dev_flag(new_metadata: LevelMetadata) -> void:
	in_dev = new_metadata.dev_only
