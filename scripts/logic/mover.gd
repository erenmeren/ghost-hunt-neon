extends RefCounted
## Grid movement with buffered turns: a body slides from tile to tile and
## takes the wanted direction at the first tile where it is open.

const Maze = preload("res://scripts/logic/maze.gd")

var tile := 0
var dir := Maze.NONE
## Buffered direction (used when step() gets no chooser).
var want := Maze.NONE
## Last direction actually moved in, for drawing.
var facing := Maze.LEFT
## 0..1 of the way from `tile` to the next tile in `dir`.
var progress := 0.0
## Tiles per second.
var speed := 6.0
var walk_mode := Maze.WALK_CORRIDOR


func place(at: int) -> void:
	tile = at
	dir = Maze.NONE
	want = Maze.NONE
	progress = 0.0


func can_go(maze, d: int) -> bool:
	return d != Maze.NONE and maze.walkable(maze.neighbor(tile, d), walk_mode)


## Turn around in the middle of a corridor when the wanted direction is the
## exact opposite. Returns true when it happened.
func try_reverse(maze) -> bool:
	if dir == Maze.NONE or want != Maze.OPPOSITE[dir] or progress <= 0.0:
		return false
	tile = maze.neighbor(tile, dir)
	progress = 1.0 - progress
	dir = want
	facing = dir
	return true


## Moves for dt seconds. `chooser` (optional) is asked for a direction at
## every tile centre; without it the buffered `want` is used.
## Returns the tiles reached during this step.
func step(maze, dt: float, chooser: Callable = Callable()) -> Array[int]:
	var arrived: Array[int] = []
	var budget := dt * speed
	for _i in 8:
		if budget <= 0.0:
			break
		if dir == Maze.NONE:
			var w: int = chooser.call() if chooser.is_valid() else want
			if not can_go(maze, w):
				break
			dir = w
			facing = dir
		var need := 1.0 - progress
		if budget < need:
			progress += budget
			break
		budget -= need
		tile = maze.neighbor(tile, dir)
		progress = 0.0
		arrived.append(tile)
		var w2: int = chooser.call() if chooser.is_valid() else want
		if can_go(maze, w2):
			dir = w2
		elif not can_go(maze, dir):
			dir = Maze.NONE
		if dir != Maze.NONE:
			facing = dir
	return arrived


## Position in tile units (can run past the edge inside the side tunnel).
func pos(maze) -> Vector2:
	return Vector2(
			maze.x_of(tile) + Maze.DX[dir] * progress,
			maze.y_of(tile) + Maze.DY[dir] * progress)


## The tile the body is closest to.
func near_tile(maze) -> int:
	if dir != Maze.NONE and progress >= 0.5:
		return maze.neighbor(tile, dir)
	return tile
