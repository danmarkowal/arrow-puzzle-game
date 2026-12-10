@tool
extends Button
class_name ButtonBlock


const CELLS_ATLAS := preload("res://resources/cells_atlas.tres") as AtlasTexture
const CELLS_TILE_SET := preload("res://resources/maze_tile_set.tres") as TileSet


@export var item_stack: ItemStack
@export var index: int

signal stack_selected(index: int)


func _ready() -> void:
	# Set icon color based on the modulate color from the tile set
	var src: TileSetAtlasSource = CELLS_TILE_SET.get_source(0)
	# Assume that all alternative tiles have the same color
	var data := src.get_tile_data(item_stack.block.atlas_coords, 0)
	var color := data.modulate

	if item_stack.block.atlas_coords == Constants.TELEPORTER:
		# For portals, their colour depends on their interaction tag.
		
		# We take the max of 0 and the tag since unlinked blocks have tag -1, and portal_colors[-1] will just go to the last colour.
		# The only time when a stack can have unlinked blocks is the dev level creator since we'll be doing the linking ourselves	
		color = Constants.PORTAL_COLOURS[max(0, item_stack.get_interaction_tag())]

	for key in ["icon_normal_color", "icon_hover_color","icon_pressed_color", "icon_hover_pressed_color"]:
		add_theme_color_override(key, color)
	
	# Set icon texture
	var icon_texture: AtlasTexture = CELLS_ATLAS.duplicate()
	icon_texture.region.position = Vector2(item_stack.block.atlas_coords * Constants.CELL_SIZE)
	icon = icon_texture
	tooltip_text = item_stack.block.name


func display_count(p_count: int):
	$CountLabel.text = "x%s" % p_count


func _on_pressed() -> void:
	stack_selected.emit(index)
