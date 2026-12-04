extends RefCounted
## The maze grid: tiles, side-tunnel wrap, breadth-first distances.
## Tiles are addressed by a single index: i = y * width + x.

enum { WALL, EMPTY, PELLET, POWER, DOOR, HOUSE }

const UP := 0
const LEFT := 1
const DOWN := 2
const RIGHT := 3
const NONE := 4
## Tie-break order for every direction loop.
const DIRS := [UP, LEFT, DOWN, RIGHT]
const DX := [0, -1, 0, 1, 0]
const DY := [-1, 0, 1, 0, 0]
const OPPOSITE := [DOWN, RIGHT, UP, LEFT, NONE]

## Corridors only (the prey and the player ghost).
const WALK_CORRIDOR := 0
## Corridors plus the door and the house (pack spirits leaving home).
const WALK_GHOST := 1

## The 28x31 layout. Open ends on the left and right edge of one row form a
## side tunnel: whoever leaves on one side comes back on the other.
##   # wall   . pellet   o power pellet   - house door   H house
##   P prey start   G player ghost start   g pack spirit starts
##   F bonus spot (just below the house, unused in this stage)
const LAYOUT := [
	'############################',
	'#..........................#',
	'#o#########.####.#########o#',
	'#.#########.####.#########.#',
	'#.....##....####....##.....#',
	'#.###.##.##########.##.###.#',
	'#.###.##.##########.##.###.#',
	'#........... ## ...........#',
	'#####.## ### ## ### ##.#####',
	'#####.## ### ## ### ##.#####',
	'#####.##     G      ##.#####',
	'##### ## ####--#### ## #####',
	'         #HgHHgHgH#         ',
	'##### ## #HHHHHHHH# ## #####',
	'#####.## ########## ##.#####',
	'#####.##     F      ##.#####',
	'#####.## ### ## ### ##.#####',
	'#####.## ### ## ### ##.#####',
	'#........... ## ...........#',
	'#.#######.########.#######.#',
	'#.#######.########.#######.#',
	'#.##.......  P   .......##.#',
	'#.##.####.########.####.##.#',
	'#.##.####.########.####.##.#',
	'#............##............#',
	'#.##.##.####.##.####.##.##.#',
	'#....##......##......##....#',
	'#.########.######.########.#',
	'#o########.######.########o#',
	'#..........................#',
	'############################',
]

var width := 0
var height := 0
var tiles := PackedInt32Array()
var prey_start := -1
var player_start := -1
var ghost_starts: Array[int] = []
var bonus_tile := -1
var total_pellets := 0
var pellets_left := 0
var _neighbors := PackedInt32Array()


static func parse(rows: Array):
	var m = new()
	m._parse(rows)
	return m


static func standard():
	return parse(LAYOUT)


func _parse(rows: Array) -> void:
	height = rows.size()
	width = String(rows[0]).length()
	tiles.resize(width * height)
	for y in height:
		var row: String = rows[y]
		assert(row.length() == width, "Row %d has the wrong length" % y)
		for x in width:
			var i := y * width + x
			var ch := row[x]
			match ch:
				"#": tiles[i] = WALL
				".": tiles[i] = PELLET
				"o": tiles[i] = POWER
				"-": tiles[i] = DOOR
				"H", "g": tiles[i] = HOUSE
				_: tiles[i] = EMPTY
			match ch:
				"P": prey_start = i
				"G": player_start = i
				"F": bonus_tile = i
				"g": ghost_starts.append(i)
	assert(prey_start >= 0 and player_start >= 0 and not ghost_starts.is_empty(),
			"Layout needs P, G and at least one g")
	# Anything that cannot be reached from the player start is solid rock.
	var seen := PackedByteArray()
	seen.resize(tiles.size())
	var queue: Array[int] = [player_start]
	seen[player_start] = 1
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d in DIRS:
			var nx: int = posmod(c % width + DX[d], width)
			var ny: int = c / width + DY[d]
			if ny < 0 or ny >= height:
				continue
			var n := ny * width + nx
			if seen[n] == 0 and tiles[n] != WALL:
				seen[n] = 1
				queue.append(n)
	for i in tiles.size():
		if seen[i] == 0:
			tiles[i] = WALL
	total_pellets = 0
	for t in tiles:
		if t == PELLET or t == POWER:
			total_pellets += 1
	pellets_left = total_pellets
	if bonus_tile < 0:
		bonus_tile = prey_start
	# Neighbour table (with tunnel wrap) so searches stay cheap.
	_neighbors.resize(tiles.size() * 4)
	for i in tiles.size():
		for d in DIRS:
			var x: int = i % width + DX[d]
			var y: int = i / width + DY[d]
			var n := -1
			if y >= 0 and y < height:
				if x < 0 or x >= width:
					if is_tunnel_row(y):
						n = y * width + posmod(x, width)
				else:
					n = y * width + x
			_neighbors[i * 4 + d] = n


func index(x: int, y: int) -> int:
	return y * width + x


func x_of(i: int) -> int:
	return i % width


func y_of(i: int) -> int:
	return i / width


func tile_at(i: int) -> int:
	return WALL if i < 0 or i >= tiles.size() else tiles[i]


func at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= width or y >= height:
		return WALL
	return tiles[y * width + x]


## Both edges of row y are open.
func is_tunnel_row(y: int) -> bool:
	return tiles[y * width] != WALL and tiles[y * width + width - 1] != WALL


## Neighbour index in direction d, or -1 when off the grid or out of range.
## Through the side tunnel the neighbour is on the opposite edge.
func neighbor(i: int, d: int) -> int:
	if d == NONE:
		return i
	if i < 0:
		return -1
	return _neighbors[i * 4 + d]


func walkable(i: int, mode: int) -> bool:
	var t := tile_at(i)
	if mode == WALK_GHOST:
		return t != WALL
	return t == EMPTY or t == PELLET or t == POWER


## Tile just outside the house door; pack spirits leave towards it.
func house_exit() -> int:
	return player_start


## Removes the pellet on tile i. Returns PELLET or POWER, or -1 if none.
func eat(i: int) -> int:
	var t := tile_at(i)
	if t != PELLET and t != POWER:
		return -1
	tiles[i] = EMPTY
	pellets_left -= 1
	return t


## Shortest horizontal offset, counting the way through the tunnel edge.
func wrap_dx(dx: float) -> float:
	if dx > width / 2.0:
		return dx - width
	if dx < -width / 2.0:
		return dx + width
	return dx


## Breadth-first path distances from a tile; -1 = unreachable.
## `blocked` is one extra tile treated as a wall.
func distances_from(from: int, mode: int, blocked: int = -1) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(tiles.size())
	dist.fill(-1)
	if from < 0:
		return dist
	var queue := PackedInt32Array()
	queue.resize(tiles.size())
	queue[0] = from
	var head := 0
	var tail := 1
	dist[from] = 0
	while head < tail:
		var c := queue[head]
		head += 1
		var nd := dist[c] + 1
		for d in 4:
			var n := _neighbors[c * 4 + d]
			if n < 0 or n == blocked or dist[n] >= 0:
				continue
			var t := tiles[n]
			if t == WALL or (mode == WALK_CORRIDOR and (t == DOOR or t == HOUSE)):
				continue
			dist[n] = nd
			queue[tail] = n
			tail += 1
	return dist


## First step on a shortest path from one tile to another.
func step_toward(from: int, to: int, mode: int) -> int:
	if from == to:
		return NONE
	var dist := distances_from(to, mode)
	var best := NONE
	var best_d := 1 << 30
	for d in DIRS:
		var n := neighbor(from, d)
		if n < 0 or dist[n] < 0:
			continue
		if dist[n] < best_d:
			best_d = dist[n]
			best = d
	return best
