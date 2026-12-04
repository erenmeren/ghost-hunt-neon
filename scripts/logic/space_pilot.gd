extends RefCounted
## The demo pilot of machine 4: reads a running SpaceRun (space_run.gd) and
## answers with the very input dictionary a player's keys make - eight-way
## stick and the fire button, nothing else - so the demo flies by the same
## movement, collision and shooting rules as anyone at the keys. Pure logic,
## deterministic: same run, same answers.
##
## How it flies:
##  - A distance map of the course leads up to the exits in the top: every
##    open tile knows how many steps it is from open space, a cracked rock
##    counting ROCK_COST steps and only from below (shots fly up). It is
##    redrawn whenever a rock breaks.
##  - It follows that map tile by tile, lining the ship's middle up with a
##    lane before turning into it (within ALIGN px; FINE px is close enough
##    to stop correcting, which is more than half a tick's travel, so it
##    never overshoots back and forth). Under a cracked rock on its way it
##    waits with the gun held until the rock breaks.
##  - It leaves its way for a pellet-star when the detour costs no more than
##    DETOUR steps (more for a large one), and keeps that target until it is
##    taken or gone.
##  - Before every move it looks LOOK_TICKS ahead with the run's own physics
##    and hazard paths; if the move would touch a falling hazard it takes the
##    first safe one of: stay, back off, or any other way.
##  - The fire button is always held. Once out in the open space above the
##    course in the capture, it lines up under Pac-Man and keeps shooting.

const Run = preload("res://scripts/logic/space_run.gd")

const ROCK_COST := 2                ## a cracked rock is worth this many plain steps
const DETOUR := 7                   ## extra steps a small pellet-star is worth
const DETOUR_BIG := 14              ## ... and a large one
const ALIGN := 4.0                  ## px off a lane's middle the ship may turn into it
const FINE := 2.5                   ## px off it that needs no more correcting
const LOOK_TICKS := 30              ## ticks it looks ahead for hazards
const SAFE := 4.0                   ## px of room it keeps from a hazard's body
const OPEN_SKY_Y := -60.0           ## how far into open space it climbs before chasing Pac-Man

var run                             ## the SpaceRun it flies
var dt := 1.0 / 60.0                ## the tick it looks ahead in

var _w := 0
var _h := 0
var _dist := PackedInt32Array()     ## steps to open space, -1: no way
var _dist_rocks := -1               ## rocks standing when _dist was drawn
var _here := PackedInt32Array()     ## steps from the ship's tile, rocks as walls
var _here_tile := -1
var _here_rocks := -1
var _target := -1                   ## the pellet-star tile it is after, or -1
var _to_target := PackedInt32Array()
var _to_target_tile := -1
var _to_target_rocks := -1


func _init(space_run) -> void:
	run = space_run
	_w = run.width_tiles
	_h = run.height_tiles


## The keys it presses this tick: {left, right, up, down, fire}.
func input() -> Dictionary:
	var want := Vector2.ZERO
	if run.outcome == Run.Outcome.PLAYING:
		want = _safe(_plan())
	return {
		"left": want.x < 0.0, "right": want.x > 0.0,
		"up": want.y < 0.0, "down": want.y > 0.0,
		"fire": true,
	}


# ------------------------------------------------------------------ the plan

func _plan() -> Vector2:
	var pos: Vector2 = run.neon["pos"]
	var t: Vector2i = run.tile_of(pos)
	if t.y < 0 or pos.y < run.finish_y:
		return _open_space(pos)
	if t.x < 0 or t.x >= _w:          ## half through a side tunnel: come back in
		return Vector2.RIGHT if t.x < 0 else Vector2.LEFT
	_refresh()
	var my := t.y * _w + t.x
	if t.y == 0:                      ## in an exit: straight up and out
		return _steer(pos, t, Vector2i(t.x, -1), false)
	var next := -1
	if not run.capture:
		next = _pellet_step(my, pos)
	if next == -2:                    ## on a pellet-star's tile: into its middle
		var to: Vector2 = run.tile_center(t.x, t.y) - pos
		return Vector2(signf(to.x) if absf(to.x) > FINE else 0.0,
				signf(to.y) if absf(to.y) > FINE else 0.0)
	if next < 0:
		next = _course_step(my)
	if next < 0:
		return Vector2.ZERO
	var n := Vector2i(next % _w, next / _w)
	return _steer(pos, t, n, run.is_rock(n.x, n.y))


## Open space above the course: climb clear of the exit, then (caught up)
## sit under Pac-Man and let the held gun do the rest.
func _open_space(pos: Vector2) -> Vector2:
	var want := Vector2.ZERO
	if pos.y > OPEN_SKY_Y:
		want.y = -1.0
		var lane: float = (run.tile_of(pos).x + 0.5) * Run.TILE
		if pos.y > -Run.SHIP_SIZE.y and absf(pos.x - lane) > FINE:
			want.x = signf(lane - pos.x)
		return want
	if run.capture:
		var dx: float = run.pac["pos"].x - pos.x
		if absf(dx) > FINE:
			want.x = signf(dx)
	return want


## The way to press to get from tile `t` (ship's middle at `pos`) into its
## neighbour `n`: first line up with the lane, then go. Under a cracked rock
## it lines up and holds still: the shots do the rest.
func _steer(pos: Vector2, t: Vector2i, n: Vector2i, rock: bool) -> Vector2:
	var centre: Vector2 = run.tile_center(t.x, t.y)
	var d := n - t
	var want := Vector2.ZERO
	if d.y != 0:
		var off := pos.x - centre.x
		if absf(off) > ALIGN:
			return Vector2(-signf(off), 0.0)
		if absf(off) > FINE:
			want.x = -signf(off)
		if not rock:
			want.y = signf(d.y)
	else:
		var off := pos.y - centre.y
		if absf(off) > ALIGN:
			return Vector2(0.0, -signf(off))
		if absf(off) > FINE:
			want.y = -signf(off)
		want.x = signf(d.x)
	return want


## The neighbour of `my` that is fewest steps from open space, or -1.
func _course_step(my: int) -> int:
	var best := -1
	var best_d := 1 << 30
	for n in _neighbours(my):
		var nx: int = n % _w
		var ny: int = n / _w
		var cost := 1
		if run.is_rock(nx, ny):
			if ny != my / _w - 1:
				continue                  ## shots only reach a rock from below
			cost = ROCK_COST
		elif run.solid(nx, ny):
			continue
		if _dist[n] < 0:
			continue
		if _dist[n] + cost < best_d:
			best_d = _dist[n] + cost
			best = n
	return best


## The next step toward a pellet-star worth the detour, or -1 for none.
func _pellet_step(my: int, pos: Vector2) -> int:
	if _dist[my] < 0:
		return -1
	if _here_tile != my or _here_rocks != run.rocks_left():
		_here = _bfs(my)
		_here_tile = my
		_here_rocks = run.rocks_left()
	var keep := false
	var best := -1
	var best_score := 1 << 30
	for p in run.pellets:
		var pt: Vector2i = run.tile_of(p["pos"])
		if pt.y < 0 or pt.y >= _h or pt.x < 0 or pt.x >= _w:
			continue
		var i := pt.y * _w + pt.x
		if _here[i] < 0 or _dist[i] < 0:
			continue
		var extra := _here[i] + _dist[i] - _dist[my]
		var allowed := DETOUR_BIG if p["big"] else DETOUR
		if i == _target and extra <= allowed + 2:
			keep = true
		if extra > allowed:
			continue
		var score := extra * 4 + _here[i] - (40 if p["big"] else 0)
		if score < best_score:
			best_score = score
			best = i
	if not keep:
		_target = best
	if _target < 0:
		return -1
	if _target == my:
		# On the pellet's own tile: steer straight for its middle.
		return -2
	if _to_target_tile != _target or _to_target_rocks != run.rocks_left():
		_to_target = _bfs(_target)
		_to_target_tile = _target
		_to_target_rocks = run.rocks_left()
	var best_n := -1
	var best_d := _to_target[my]
	for n in _neighbours(my):
		if _to_target[n] >= 0 and _to_target[n] < best_d:
			best_d = _to_target[n]
			best_n = n
	return best_n


# --------------------------------------------------------------- the maps

func _refresh() -> void:
	if _dist_rocks != run.rocks_left():
		_dist = _exit_map()
		_dist_rocks = run.rocks_left()


## The four neighbours of tile `i` inside the course (the pilot leaves the
## side tunnels alone).
func _neighbours(i: int) -> Array:
	var x := i % _w
	var y := i / _w
	var out := []
	if y > 0:
		out.append(i - _w)
	if x > 0:
		out.append(i - 1)
	if y < _h - 1:
		out.append(i + _w)
	if x < _w - 1:
		out.append(i + 1)
	return out


## Steps from every tile to open space (Dial's buckets: plain steps cost 1,
## a cracked rock ROCK_COST and only when entered from right below it).
func _exit_map() -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(_w * _h)
	dist.fill(-1)
	var buckets := [[]]
	for x in _w:
		if not run.solid(x, 0):
			buckets[0].append(x)
	var best := PackedInt32Array()
	best.resize(_w * _h)
	best.fill(1 << 30)
	for x in _w:
		if not run.solid(x, 0):
			best[x] = 0
	var d := 0
	while d < buckets.size():
		for u in buckets[d]:
			if dist[u] >= 0:
				continue
			dist[u] = d
			var ux: int = u % _w
			var uy: int = u / _w
			var cost := 1
			var rock: bool = run.is_rock(ux, uy)
			if rock:
				cost = ROCK_COST
			for p in _neighbours(u):
				var px: int = p % _w
				var py: int = p / _w
				if run.solid(px, py) and not run.is_rock(px, py):
					continue
				if rock and py != uy + 1:
					continue              ## a rock is entered from below only
				var nd := d + cost
				if dist[p] < 0 and nd < best[p]:
					best[p] = nd
					while buckets.size() <= nd:
						buckets.append([])
					buckets[nd].append(p)
		d += 1
	return dist


## Plain breadth-first steps from tile `from` through open sky (rocks are
## walls, side tunnels unused).
func _bfs(from: int) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(_w * _h)
	dist.fill(-1)
	dist[from] = 0
	var queue := PackedInt32Array([from])
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for n in _neighbours(c):
			if dist[n] >= 0 or run.solid(n % _w, n / _w):
				continue
			dist[n] = dist[c] + 1
			queue.append(n)
	return dist


# ------------------------------------------------------------- the lookout

## `want`, unless flying it would touch a falling hazard within LOOK_TICKS:
## then the first safe one of stay, back off, or any of the eight ways - or
## the roomiest when none is safe.
func _safe(want: Vector2) -> Vector2:
	if run.hazards.is_empty() or run.invulnerable():
		return want
	if _room(want) >= SAFE:
		return want
	var options := [Vector2.ZERO, -want, Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN,
			Vector2(-1, -1).normalized(), Vector2(1, -1).normalized(),
			Vector2(-1, 1).normalized(), Vector2(1, 1).normalized()]
	var best := want
	var best_room := _room(want)
	for o in options:
		var room := _room(o)
		if room >= SAFE:
			return o
		if room > best_room:
			best_room = room
			best = o
	return best


## The least room, in px, between the ship flying `dir` and any hazard over
## the next LOOK_TICKS ticks (bodies' edges; negative is a touch).
func _room(dir: Vector2) -> float:
	var pos: Vector2 = run.neon["pos"]
	var least := INF
	var touch: float = Run.HAZARD_RADIUS + Run.SHIP_RADIUS
	for k in range(1, LOOK_TICKS + 1):
		pos = run.move_body(pos, dir, dt)["pos"]
		for h in run.hazards:
			var at: Vector2 = run.hazard_after(h, dt * k)
			if at == Vector2.INF:
				continue
			least = minf(least, pos.distance_to(at) - touch)
	return least
