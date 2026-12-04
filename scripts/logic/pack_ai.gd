extends RefCounted
## Targeting for the three pack spirits. They always hunt the yellow body.

const Maze = preload("res://scripts/logic/maze.gd")

enum Kind { CHASER, AMBUSHER, SHY }


## Target point (x, y in tiles; may lie outside the maze).
static func target(kind: int, maze, self_tile: int, prey_tile: int, prey_dir: int) -> Vector2i:
	var p := Vector2i(maze.x_of(prey_tile), maze.y_of(prey_tile))
	match kind:
		Kind.AMBUSHER:
			# Aim a few tiles ahead of the prey to cut it off.
			return p + Vector2i(Maze.DX[prey_dir], Maze.DY[prey_dir]) * 4
		Kind.SHY:
			# Chase from afar, lose its nerve up close and drift to a corner.
			var s := Vector2i(maze.x_of(self_tile), maze.y_of(self_tile))
			if (s - p).length_squared() <= 64:
				return Vector2i(1, maze.height - 2)
			return p
	return p


## Pick the open direction that ends closest to the target. No turning back
## unless it is a dead end.
static func choose_dir(maze, tile: int, cur_dir: int, goal: Vector2i) -> int:
	var best := Maze.NONE
	var best_d := 1 << 30
	for d in Maze.DIRS:
		if cur_dir != Maze.NONE and d == Maze.OPPOSITE[cur_dir]:
			continue
		var n: int = maze.neighbor(tile, d)
		if not maze.walkable(n, Maze.WALK_CORRIDOR):
			continue
		var dx: int = maze.x_of(n) - goal.x
		var dy: int = maze.y_of(n) - goal.y
		var dist := dx * dx + dy * dy
		if dist < best_d:
			best_d = dist
			best = d
	if best == Maze.NONE and cur_dir != Maze.NONE:
		var back: int = Maze.OPPOSITE[cur_dir]
		if maze.walkable(maze.neighbor(tile, back), Maze.WALK_CORRIDOR):
			return back
	return best
