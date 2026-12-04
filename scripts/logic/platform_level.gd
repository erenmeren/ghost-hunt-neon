extends RefCounted
## One Mario level as a tile grid. The two levels of machine 2 are fixed data:
## first the normal street level, then Bowser's castle - and only the castle
## is the boss's ground (`boss` says so; see platform_run.gd). Same rows in,
## same level out, every time.
##
## Rows are plain text so the layouts can be read and checked as data:
##   `.` empty    `#` ground    `B` brick    `P` pipe   `-` one-way platform
##   `S` Neon's spawn (stands on the tile below)  `E` enemy start (same)
##   `G` the goal at the end of the level

const TILE := 32.0

const EMPTY := 0
const SOLID := 1        ## ground, bricks and pipes: solid from every side
const PLATFORM := 2     ## one-way: land on it from above, pass through else

const NORMAL_ROWS := [
	"................................................................................................",
	"................................................................................................",
	"................................................................................................",
	"................................................................................................",
	"................................................................................................",
	"................................................................................................",
	"................................................................................................",
	"................................................................................................",
	"...............................................................----.............................",
	"....................................BBB...................E.....................................",
	".........................................................BBBB...................................",
	"................................................................................................",
	"............................BBBB....................PP......................BBB.................",
	"..................PP........................---.....PP..........................................",
	"..S...............PP.E...........E...............E..PP........E...........E.................G...",
	"########################..##################...#######################..########################",
	"########################..##################...#######################..########################",
]

const CASTLE_ROWS := [
	"................................................................................",
	"................................................................................",
	"................................................................................",
	"................................................................................",
	"................................................................................",
	"................................................................................",
	"................................................................................",
	"................................................................................",
	"................................................................................",
	"................................................................................",
	"................................................................................",
	"............................................B...........E.......................",
	"....................---.....E....----....--.B...........BB...-----..............",
	"............................BB..............B...........BB......................",
	"..S............E............BB..............B..E........BB..........E.......G...",
	"####################...###########...#############...#########...###############",
	"####################...###########...#############...#########...###############",
]

## Which `B` brick of each level releases which pickup, as {Vector2i: kind}.
## Fixed data, so the same layout always offers the same three pickups. The
## street bricks have an open underside and are head-bumped; the castle ones
## stand on ground or on each other, so Neon bumps them from the side.
const NORMAL_PICKUPS := {
	Vector2i(29, 12): "mushroom",
	Vector2i(59, 10): "flower",
	Vector2i(77, 12): "star",
}
const CASTLE_PICKUPS := {
	Vector2i(28, 13): "mushroom",
	Vector2i(44, 14): "flower",
	Vector2i(57, 12): "star",
}

var level_name := ""
var width := 0
var height := 0
var tiles: Array[int] = []
var spawn := Vector2i.ZERO      ## the tile Neon starts on (his feet on its bottom edge)
var goal := Vector2i.ZERO       ## a tile of the goal column at the level's end
var enemy_spawns: Array[Vector2i] = []
var pickup_blocks := {}         ## {Vector2i: kind} - which brick releases what
var blocks := {}                ## {Vector2i: "item"|"brick"} - every B tile's kind
var boss := false               ## true only for the castle: its boss fight (4c)


static func normal():
	return _parse(NORMAL_ROWS, "STREET", NORMAL_PICKUPS)


static func castle():
	var l = _parse(CASTLE_ROWS, "CASTLE", CASTLE_PICKUPS)
	l.boss = true
	return l


## The machine's two levels, in play order.
static func all_levels() -> Array:
	return [normal(), castle()]


static func _parse(rows: Array, name: String, pickups := {}):
	var l = new()
	l.level_name = name
	l.pickup_blocks = pickups.duplicate()
	l.height = rows.size()
	l.width = rows[0].length()
	for y in rows.size():
		var row: String = rows[y]
		assert(row.length() == l.width)
		for x in l.width:
			match row[x]:
				"B":
					l.tiles.append(SOLID)
					var tile := Vector2i(x, y)
					l.blocks[tile] = "item" if pickups.has(tile) else "brick"
				"#", "P":
					l.tiles.append(SOLID)
				"-":
					l.tiles.append(PLATFORM)
				"S":
					l.spawn = Vector2i(x, y)
					l.tiles.append(EMPTY)
				"E":
					l.enemy_spawns.append(Vector2i(x, y))
					l.tiles.append(EMPTY)
				"G":
					l.goal = Vector2i(x, y)
					l.tiles.append(EMPTY)
				_:
					l.tiles.append(EMPTY)
	return l


## The tile at (x, y); EMPTY outside the level.
func at(x: int, y: int) -> int:
	if x < 0 or x >= width or y < 0 or y >= height:
		return EMPTY
	return tiles[y * width + x]


## "" for a plain tile; "mushroom", "flower" or "star" for the brick that
## releases that pickup.
func pickup_kind(x: int, y: int) -> String:
	return pickup_blocks.get(Vector2i(x, y), "")


## "" for every tile that is not a block; otherwise the block's kind as the
## parser recorded it: "item" (it holds an assigned power-up) or "brick".
func block_category(x: int, y: int) -> String:
	return blocks.get(Vector2i(x, y), "")


## Solid walls for the physics: solid tiles, and the level's left/right edges.
func solid_at(x: int, y: int) -> bool:
	if x < 0 or x >= width:
		return true
	return at(x, y) == SOLID


func one_way_at(x: int, y: int) -> bool:
	return at(x, y) == PLATFORM


func tile_rect(x: int, y: int) -> Rect2:
	return Rect2(x * TILE, y * TILE, TILE, TILE)


## The goal column: the whole height of the level at the goal's x.
func goal_rect() -> Rect2:
	return Rect2(goal.x * TILE, 0.0, TILE, height * TILE)


## Where a body standing on tile (tx, ty) has its top-left corner.
func stand_pos(tx: int, ty: int, size: Vector2) -> Vector2:
	return Vector2(tx * TILE + (TILE - size.x) * 0.5, (ty + 1) * TILE - size.y)


## Below the level's floor is death (pits and lava).
func bottom_px() -> float:
	return height * TILE
