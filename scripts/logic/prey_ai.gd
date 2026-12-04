extends RefCounted
## The prey's brain: eat pellets, keep away from ghosts and head for a power
## pellet when cornered. `smart` (0..1) controls how far it looks and how
## often it gets careless.

const Maze = preload("res://scripts/logic/maze.gd")

const BIG := 1 << 20

var rng := RandomNumberGenerator.new()
## Chance per decision (scaled by 1 - smart) to ignore ghosts briefly.
var carelessness := 0.04
var _distracted_until := -1.0


## Power pellet time: head for the nearest frightened ghost (by path length)
## while still stepping away from `threat_tiles` (ghosts that are not blue).
## Falls back to the normal brain when no target can be reached.
func decide_hunt(maze, here: int, cur_dir: int, target_tiles: Array,
		threat_tiles: Array, smart: float, time: float) -> int:
	var dists: Array[PackedInt32Array] = []
	for t in target_tiles:
		var dist: PackedInt32Array = maze.distances_from(t, Maze.WALK_CORRIDOR)
		if dist[here] >= 0:
			dists.append(dist)
	if dists.is_empty():
		return decide(maze, here, cur_dir, threat_tiles, smart, time)
	var danger: Array[PackedInt32Array] = []
	for t in threat_tiles:
		danger.append(maze.distances_from(t, Maze.WALK_GHOST))
	var best := -INF
	var best_dir := Maze.NONE
	for d in Maze.DIRS:
		var n: int = maze.neighbor(here, d)
		if not maze.walkable(n, Maze.WALK_CORRIDOR):
			continue
		var closest := BIG
		for dist in dists:
			if dist[n] >= 0:
				closest = mini(closest, dist[n])
		var score := -float(closest)
		for dg in danger:
			if dg[n] >= 0 and dg[n] <= 1:
				score -= 500.0
			elif dg[n] == 2:
				score -= 6.0
		if cur_dir != Maze.NONE and d == Maze.OPPOSITE[cur_dir]:
			score -= 0.3
		if score > best:
			best = score
			best_dir = d
	return best_dir


## Returns the direction to take from tile `here`.
## `threat_tiles`: tiles of everything that hunts this body.
## `wander`: ignore pellets and just roam / flee (used by the demo Neon).
func decide(maze, here: int, cur_dir: int, threat_tiles: Array, smart: float,
		time: float, wander: bool = false) -> int:
	var options: Array[int] = []
	for d in Maze.DIRS:
		if maze.walkable(maze.neighbor(here, d), Maze.WALK_CORRIDOR):
			options.append(d)
	if options.is_empty():
		return Maze.NONE

	# Who is dangerous and how close (by path, not straight line)?
	var perceive := 4.0 + smart * 14.0
	var threats: Array[PackedInt32Array] = []
	var nearest := BIG
	for t in threat_tiles:
		var dist: PackedInt32Array = maze.distances_from(t, Maze.WALK_GHOST)
		var d := dist[here]
		if d < 0 or d > perceive:
			continue
		threats.append(dist)
		nearest = mini(nearest, d)

	# Occasional carelessness, rarer the smarter the prey gets.
	if time >= _distracted_until and rng.randf() < (1.0 - smart) * carelessness:
		_distracted_until = time + 0.5 + rng.randf() * 0.8
	if time < _distracted_until:
		threats.clear()

	var margin := 1 if smart > 0.6 else 0
	var danger := 0.0
	if not threats.is_empty():
		danger = clampf((10.0 - nearest) / 10.0, 0.0, 1.0)

	var best := -INF
	var best_dir := options[0]
	for d in options:
		var n: int = maze.neighbor(here, d)
		# Commit to this direction: the tile we leave is closed behind us, so
		# the area counted is what this corridor really leads to.
		var dp: PackedInt32Array = maze.distances_from(n, Maze.WALK_CORRIDOR, here)

		var pellet_d := 60
		var power_d := BIG
		var safe_area := 0
		for t in dp.size():
			var pd := dp[t]
			if pd < 0:
				continue
			var safe := true
			if not threats.is_empty():
				var dmin := BIG
				for th in threats:
					var gd := th[t]
					if gd >= 0 and gd < dmin:
						dmin = gd
				safe = dmin > pd + 1 + margin
				if safe and pd <= 20:
					safe_area += 1
			if safe:
				var tile: int = maze.tiles[t]
				if tile == Maze.PELLET or tile == Maze.POWER:
					if pd < pellet_d:
						pellet_d = pd
					if tile == Maze.POWER and pd < power_d:
						power_d = pd

		var score := 0.0
		if wander:
			score = rng.randf() * 2.0 + safe_area * (0.15 + 0.6 * smart) * danger
		elif threats.is_empty():
			score = -float(pellet_d)
		else:
			score = -pellet_d * (1.0 - 0.6 * danger) \
					+ safe_area * (0.15 + 0.6 * smart) * danger
			if smart > 0.35 and power_d < 12:
				score += (12 - power_d) * danger * 1.5
		if not threats.is_empty():
			var dn := BIG
			for th in threats:
				if th[n] >= 0 and th[n] < dn:
					dn = th[n]
			if dn <= 1:
				score -= 500.0
			elif dn == 2:
				score -= 40.0 * smart

		if cur_dir != Maze.NONE and d == Maze.OPPOSITE[cur_dir]:
			score -= 0.6
		if d == cur_dir:
			score += 0.1
		if score > best:
			best = score
			best_dir = d
	return best_dir
