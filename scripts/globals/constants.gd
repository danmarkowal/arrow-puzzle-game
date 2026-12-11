extends Node


# Developer mode
var DEVELOPER_MODE := OS.has_feature("editor")


# Block IDs
const EMPTY = Vector2i(-1, -1)
const ARROW = Vector2i(0, 0)
const BREAKABLE_WALL = Vector2i(1, 0)
const WALL = Vector2i(2, 0)
const PORTAL = Vector2i(0, 1)
const SPLITTER = Vector2i(1, 1)
const BUTTON = Vector2i(2, 1)
const LEVER = Vector2i(2, 6)
const REWIND = Vector2i(0, 2)
const GOAL = Vector2i(1, 2)
const DEATH = Vector2i(1, 3)
const BUILD_AREA = Vector2i(4, 0)
const DESTROYER = Vector2i(0, 4)
const ONE_WAY_WALL = Vector2i(2, 3)

# Placeable variants
const PLACEABLE_WALL = Vector2i(0, 3)
const PLACEABLE_ONE_WAY_WALL = Vector2i(3, 4)

const CELL_SIZE = 32

# Cardinal directions
const NORTH = 0
const EAST = 1
const SOUTH = 2
const WEST = 3

# Relative directions
const FORWARD = 0
const RIGHT = 1
const BACK = 2
const LEFT = 3

const PORTAL_COLOURS: Array[Color] = [
	Color8(255, 255, 255), 
	Color8(237, 28, 36), 
	Color8(241, 123, 64), 
	Color8(255, 222, 23), 
	Color8(0, 161, 75), 
	Color8(0, 174, 239), 
	Color8(180, 80, 158), 
	Color8(154, 211, 243), 
	Color8(242, 172, 205), 
	Color8(72, 47, 145), 
	Color8(255, 255, 255)
]
