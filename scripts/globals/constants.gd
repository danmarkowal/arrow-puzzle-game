extends Node


# Developer mode
static var DEVELOPER_MODE := OS.has_feature("editor")


# Block IDs
const EMPTY = Vector2i(-1, -1)
const ARROW = Vector2i(0, 0)
const BREAKABLE_WALL = Vector2i(1, 0)
const WALL = Vector2i(2, 0)
const TELEPORTER = Vector2i(0, 1)
const SPLITTER = Vector2i(1, 1)
const BUTTON = Vector2i(2, 1)
const REWIND = Vector2i(0, 2)
const GOAL = Vector2i(1, 2)
const DEATH = Vector2i(1, 3)
const BUILD_AREA = Vector2i(4, 0)
const DESTROYER = Vector2i(0, 4)
const ONE_WAY_WALL = Vector2i(2, 3)
const DISAPPEARING_WALL = Vector2i(-5, -5) #TEMP : Don't know how to create a new block type.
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

const LINKABLE_BLOCKS: Array[Vector2i] = [TELEPORTER, BUTTON]
const PORTAL_COLOURS: Array[Color] = [Color8(255,255,255), Color8(54, 179, 255), Color8(42, 255, 68), Color8(255, 26, 54)]
