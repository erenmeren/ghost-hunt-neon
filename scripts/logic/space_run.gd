extends RefCounted
## Machine 4's Asteroid Run: Neon flies his ship up through the maze of
## machine 1 laid on its back - two full maze-length sections one above the
## other, joined at their seam by the one checkpoint. Pure logic: no nodes, no
## drawing, no keyboard. `step(dt, input)` takes a plain input dictionary
## {"left", "right", "up", "down", "fire": bool} and returns the events of
## that tick ("bump", "shot", "rock_hit", "rock_broken", "pellet", "power",
## "hazard_shot", "hazard_burst", "hit", "respawn", "checkpoint", "capture",
## "pac_hit", "escaped", "won", "lost"). Same seed, same inputs, same ticks:
## always the same run.
##
## The rules of the run:
##  - The maze's walls are impassable asteroids (its ghost house too). Its
##    wrap tunnels stay open on both sections' tunnel rows. The seam between
##    the sections has two doors; above the top section lies open space.
##  - Neon flies eight ways at SPEED; his body is SHIP_SIZE, a little smaller
##    than a corridor, and slides round a corner it only clips. Pushing into
##    an asteroid stops him and scrapes it: the gap grows by WALL_GAP (at most
##    once every BUMP_COOLDOWN).
##  - Space fires shots straight up, one every FIRE_COOLDOWN while held. Some
##    walls between two corridors are cracked rocks of CRACK_HP: every shot
##    that reaches one chips it, the last breaks it and the way through is
##    open sky from then on. A shot that reaches a solid wall just ends there.
##  - Pac-Man flees ahead near the top of the view and pulls away by
##    FLEE_RATE px a second. Behind him he drops pellet-stars into the lanes
##    (a small one closes the gap by PELLET_CLOSE, a large one by
##    POWER_CLOSE) and now and then a hazard that falls down its lane.
##  - Touching a hazard costs one life: Neon is put back at his last
##    checkpoint and nothing can touch him for INVULN_TIME.
##  - When the gap reaches zero the capture begins: Pac-Man stops dropping
##    things and hovers CAPTURE_LEAD above Neon; PAC_HITS shots catch him -
##    won. Flying out of the course's top while the gap is still above
##    ESCAPE_THRESHOLD, or letting it grow to GAP_LIMIT, means Pac-Man got
##    clean away - lost. (Flying out with a smaller gap starts the capture
##    there.) Losing all LIVES is lost too. The outcome leaves PLAYING once
##    and never again.

const Maze = preload("res://scripts/logic/maze.gd")

enum Outcome { PLAYING, WON, LOST }

# ----------------------------------------------------------------- the course

const TILE := 40                    ## px per maze tile; SpaceArt's ship fits a corridor
const SECTIONS := 2                 ## full maze-length sections, one above the other
const SEAM_DOORS := [6, 21]         ## columns carved through the seam between them
const EXIT_COLUMNS := [1, 6, 11, 16, 21, 26]    ## ways out of the top into open space
const SPACE_ABOVE := 240.0          ## open sky above the course Neon may climb into
const CRACK_HP := 3                 ## shots a whole cracked rock takes (= SpaceArt.CRACK_HP)
const CRACKED_COUNT := 12           ## cracked rocks dealt into a course

# -------------------------------------------------------------- Neon's ship

const SPEED := 260.0                ## px/s, eight-way, no inertia
const SHIP_SIZE := Vector2(28, 28)  ## his body against the asteroids (corridors are 40)
const ASSIST := 16.0                ## a corner clipped by no more than this is slid round
const MOVE_PIECE := 8.0             ## longest bit of a move checked at once
const BULLET_SPEED := 640.0         ## px/s, straight up
const BULLET_RANGE := 640.0         ## a shot fades after flying this far
const BULLET_PIECE := 10.0          ## longest bit of a shot's flight checked at once
const MAX_BULLETS := 8              ## shots in the air at once (the oldest gives way)
const FIRE_COOLDOWN := 0.2          ## seconds between shots while Space is held
const NOSE := 16.0                  ## shots leave this far above his middle

# --------------------------------------------------------------------- the gap

const GAP_START := 360.0            ## Pac-Man's lead when the run starts
const FLEE_RATE := 10.0             ## px/s he pulls away while not caught up
const PELLET_CLOSE := 40.0          ## a small pellet-star closes the gap by this
const POWER_CLOSE := 120.0          ## a large one by this
const WALL_GAP := 25.0              ## scraping an asteroid widens it by this
const BUMP_COOLDOWN := 0.5          ## seconds before another scrape counts
const ESCAPE_THRESHOLD := 120.0     ## out of the top with a bigger gap: he got away
const GAP_LIMIT := 4000.0           ## a gap this big: he is gone for good

# ------------------------------------------------------------ lives & respawn

const LIVES := 3
const INVULN_TIME := 2.0            ## nothing touches him this long after a hit

# ----------------------------------------------------------- Pac-Man's drops

const DROP_EVERY := 0.7             ## seconds between two things he drops
const HAZARD_EVERY := 5             ## every fifth thing dropped is a hazard ...
const POWER_EVERY := 7              ## ... and every seventh a large pellet-star
const DROP_SCAN := 10               ## tiles below him searched for open sky
const DROP_CLEAR := 3               ## nothing lands closer above Neon than this (tiles)
const MAX_PELLETS := 24             ## pellet-stars lying in the lanes at once
const MAX_HAZARDS := 3              ## hazards falling at once
const HAZARD_KINDS := ["mine", "rock", "comet", "spark"]    ## = SpaceArt.HAZARD_KINDS
const HAZARD_SPEEDS := {"mine": 50.0, "rock": 80.0, "comet": 140.0, "spark": 100.0}
const HAZARD_RADIUS := 12.0
const HAZARD_LIFE := 10.0           ## seconds before a hazard fades anyway
const SHIP_RADIUS := 12.0           ## his body against hazards
const SHOT_RADIUS := 16.0           ## a shot this close to a hazard pops it
const PELLET_RADIUS := 18.0         ## this close and a pellet-star is his

# ------------------------------------------------------------- the capture

const PAC_HITS := 3                 ## shots that catch him once caught up
const PAC_INVULN := 0.45            ## seconds between two hits on him
const PAC_RADIUS := 24.0            ## his ship's body, for Neon's shots
const CAPTURE_LEAD := 180.0         ## how far above Neon he hovers when caught up
const MIN_LEAD := 140.0             ## the lead drawn on screen stays inside the view:
const MAX_LEAD := 420.0             ## never closer than this, never further
const LEAD_RATE := 300.0            ## px/s his drawn lead follows the gap
const PAC_DRIFT := 220.0            ## px/s he slides sideways at most
const PAC_WEAVE := 72.0             ## how far he weaves off Neon's line while fleeing
const PAC_SWEEP := 260.0            ## how far he sweeps off the middle when caught up

var outcome := Outcome.PLAYING
var time := 0.0                     ## seconds since the start
var lives := LIVES
var gap := GAP_START                ## Pac-Man's lead; zero starts the capture
var capture := false                ## the gap closed: shoot him now
var capture_time := 0.0             ## seconds since the capture began
var pac_hits := 0
var checkpoint_reached := false
var escaped := false                ## lost because Pac-Man got away
var course_seed := 0               ## the seed the course was dealt from

var neon := {}                      ## {pos, vel, heading} - pos is his middle
var pac := {}                       ## {pos, lead} - his ship's middle, the drawn lead
var bullets: Array = []             ## [{pos, from}] flying up
var pellets: Array = []             ## [{pos, big}] lying in the lanes
var hazards: Array = []             ## [{pos, kind, age}] falling down their lanes

var width_tiles := 0
var height_tiles := 0
var world_w := 0.0
var world_h := 0.0
var start_pos := Vector2.ZERO       ## where Neon begins, bottom section
var checkpoint_y := 0.0             ## the seam: flying above this line reaches it
var checkpoint_pos := Vector2.ZERO  ## where a lost life puts him once it is reached
var finish_y := 0.0                 ## the course's top edge: above it is open space
var ceiling_y := 0.0                ## his middle never climbs above this

var _wall := PackedByteArray()      ## 1: asteroid (cracked rocks too, until broken)
var _rock_hp := {}                  ## tile index -> hp of a cracked rock standing
var _rocks_broken := 0
var _respawn_pos := Vector2.ZERO
var _invuln := 0.0
var _pac_invuln := 0.0
var _fire_cooldown := 0.0
var _bump_cooldown := 0.0
var _drop_timer := 0.0
var _drops := 0
var _pac_phase := 0.0               ## where in his weave Pac-Man starts (dealt by the seed)
var _banner := ""
var _banner_sub := ""
var _banner_time := 0.0


## The standard course: two copies of machine 1's maze, joined at their seam,
## with `seed` dealing the cracked rocks and Pac-Man's weave. `opts` may set
## `gap_start` (the escape demo starts him too far ahead to catch).
static func standard(run_seed := 0, opts := {}):
	var r = new()
	r._build(run_seed, opts)
	return r


func _build(run_seed: int, opts: Dictionary) -> void:
	course_seed = run_seed
	var maze = Maze.standard()
	width_tiles = maze.width
	height_tiles = maze.height * SECTIONS
	world_w = float(width_tiles * TILE)
	world_h = float(height_tiles * TILE)
	_wall.resize(width_tiles * height_tiles)
	var plain_wall := PackedByteArray()     ## maze '#' only, not the ghost house
	plain_wall.resize(_wall.size())
	for section in SECTIONS:
		# Section 0 lies at the bottom, section 1 above it; both right way up.
		var base: int = (SECTIONS - 1 - section) * maze.height
		for ty in maze.height:
			for tx in maze.width:
				var t: int = maze.tiles[ty * maze.width + tx]
				var i: int = (base + ty) * width_tiles + tx
				var open := t == Maze.EMPTY or t == Maze.PELLET or t == Maze.POWER
				_wall[i] = 0 if open else 1
				plain_wall[i] = 1 if t == Maze.WALL else 0
	# The seam is two wall rows (the top section's floor, the bottom one's
	# roof): its doors go through both, where corridors run on either side.
	var seam: int = maze.height             ## the bottom section's top row
	for tx in SEAM_DOORS:
		for ty in [seam - 1, seam]:
			_wall[ty * width_tiles + tx] = 0
			plain_wall[ty * width_tiles + tx] = 0
	for tx in EXIT_COLUMNS:
		_wall[tx] = 0
		plain_wall[tx] = 0

	start_pos = Vector2(world_w * 0.5, (height_tiles - 1.5) * TILE)     # the lowest corridor
	checkpoint_y = float(seam * TILE)
	checkpoint_pos = Vector2(world_w * 0.5, (seam - 1.5) * TILE)        # the top section's lowest corridor
	finish_y = 0.0
	ceiling_y = -SPACE_ABOVE
	_respawn_pos = start_pos

	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	_deal_rocks(rng, plain_wall, seam)
	_pac_phase = rng.randf() * TAU

	gap = float(opts.get("gap_start", GAP_START))
	neon = {"pos": start_pos, "vel": Vector2.ZERO, "heading": Vector2.UP}
	pac = {"pos": start_pos, "lead": clampf(gap, MIN_LEAD, MAX_LEAD)}
	_step_pac(0.0)
	_show_banner("CATCH PAC-MAN", "ARROWS OR WASD TO FLY - HOLD SPACE TO FIRE", 2.5)


## Deal CRACKED_COUNT cracked rocks among the plain walls that stand alone
## between an open lane below and one above: a shot from below reaches each,
## and breaking it opens a real way through.
func _deal_rocks(rng: RandomNumberGenerator, plain_wall: PackedByteArray, seam: int) -> void:
	var candidates: Array[int] = []
	for ty in range(1, height_tiles - 1):
		if ty == seam or ty == seam - 1:
			continue
		for tx in range(1, width_tiles - 1):
			var i := ty * width_tiles + tx
			if plain_wall[i] == 1 and not solid(tx, ty - 1) and not solid(tx, ty + 1):
				candidates.append(i)
	for i in range(candidates.size() - 1, 0, -1):      ## Fisher-Yates with the seed
		var j := rng.randi_range(0, i)
		var keep := candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = keep
	for k in mini(CRACKED_COUNT, candidates.size()):
		_rock_hp[candidates[k]] = CRACK_HP


# ------------------------------------------------------------------ the grid

## Solid for Neon, his shots and the hazards: asteroids and standing cracked
## rocks. Past the left and right edges only tunnel rows are open; above the
## course lies open space as wide as the course; below it is rock.
func solid(tx: int, ty: int) -> bool:
	if ty < 0:
		return tx < 0 or tx >= width_tiles
	if ty >= height_tiles:
		return true
	if tx < 0 or tx >= width_tiles:
		return not is_tunnel_row(ty)
	return _wall[ty * width_tiles + tx] == 1


## Is row `ty` one of the maze's wrap tunnels (each section has one)?
func is_tunnel_row(ty: int) -> bool:
	if ty < 0 or ty >= height_tiles:
		return false
	return _wall[ty * width_tiles] == 0 and _wall[ty * width_tiles + width_tiles - 1] == 0


func is_rock(tx: int, ty: int) -> bool:
	return tx >= 0 and tx < width_tiles and ty >= 0 and _rock_hp.has(ty * width_tiles + tx)


## A cracked rock's hp where it stands (0 for anything else).
func rock_hp(tx: int, ty: int) -> int:
	if tx < 0 or tx >= width_tiles or ty < 0:
		return 0
	return int(_rock_hp.get(ty * width_tiles + tx, 0))


## The cracked rocks still standing, as tile coordinates, in dealing order.
func rock_tiles() -> Array:
	var out := []
	for i in _rock_hp:
		out.append(Vector2i(int(i) % width_tiles, int(i) / width_tiles))
	return out


func rocks_left() -> int:
	return _rock_hp.size()


func rocks_broken() -> int:
	return _rocks_broken


func tile_of(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / TILE)), int(floor(pos.y / TILE)))


func tile_center(tx: int, ty: int) -> Vector2:
	return Vector2((tx + 0.5) * TILE, (ty + 0.5) * TILE)


## Does a ship's body with its middle at `pos` overlap anything solid?
func box_hits(pos: Vector2) -> bool:
	var half := SHIP_SIZE * 0.5
	var x0 := int(floor((pos.x - half.x) / TILE))
	var x1 := int(floor((pos.x + half.x - 0.001) / TILE))
	var y0 := int(floor((pos.y - half.y) / TILE))
	var y1 := int(floor((pos.y + half.y - 0.001) / TILE))
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			if solid(tx, ty):
				return true
	return false


# ------------------------------------------------------------------ stepping

## One tick of the run with `input` (see the header). Returns the events.
func step(dt: float, input := {}) -> Array:
	if outcome != Outcome.PLAYING:
		return []
	var events: Array = []
	time += dt
	_invuln = maxf(_invuln - dt, 0.0)
	_pac_invuln = maxf(_pac_invuln - dt, 0.0)
	_fire_cooldown = maxf(_fire_cooldown - dt, 0.0)
	_bump_cooldown = maxf(_bump_cooldown - dt, 0.0)
	_banner_time = maxf(_banner_time - dt, 0.0)

	_fly(dt, input, events)
	if not checkpoint_reached and neon["pos"].y < checkpoint_y:
		checkpoint_reached = true
		_respawn_pos = checkpoint_pos
		_show_banner("CHECKPOINT", "SECTOR 2 OF 2", 1.5)
		events.append("checkpoint")
	if capture:
		capture_time += dt
	else:
		gap += FLEE_RATE * dt
	_step_pac(dt)
	_drop(dt)
	_step_hazards(dt, events)
	_step_bullets(dt, input, events)
	if outcome == Outcome.PLAYING:
		_collect(events)
	if outcome == Outcome.PLAYING:
		_touch_hazards(events)
	if outcome != Outcome.PLAYING:
		return events
	if not capture and neon["pos"].y < finish_y:
		# Out of the course's top: close enough and Pac-Man is cornered here;
		# too far ahead and he got clean away.
		if gap > ESCAPE_THRESHOLD:
			_escape(events)
		else:
			_enter_capture(events)
	elif not capture and gap >= GAP_LIMIT:
		_escape(events)
	_prune()
	return events


func _enter_capture(events: Array) -> void:
	if capture:
		return
	capture = true
	capture_time = 0.0
	gap = 0.0
	_show_banner("CAPTURE!", "HIT PAC-MAN %d TIMES" % PAC_HITS, 2.0)
	events.append("capture")


func _escape(events: Array) -> void:
	escaped = true
	_end(Outcome.LOST, events)
	_show_banner("PAC-MAN ESCAPED", "", 3.0)
	events.append("escaped")


func _end(result: int, events: Array) -> void:
	if outcome != Outcome.PLAYING:
		return
	outcome = result
	events.append("won" if result == Outcome.WON else "lost")


## The direction the keys ask for: eight ways, unit length (or zero).
static func input_dir(input: Dictionary) -> Vector2:
	var dir := Vector2.ZERO
	if input.get("left", false):
		dir.x -= 1.0
	if input.get("right", false):
		dir.x += 1.0
	if input.get("up", false):
		dir.y -= 1.0
	if input.get("down", false):
		dir.y += 1.0
	return dir.normalized() if dir != Vector2.ZERO else dir


func _fly(dt: float, input: Dictionary, events: Array) -> void:
	var dir := input_dir(input)
	var moved := move_body(neon["pos"], dir, dt)
	neon["vel"] = (moved["pos"] - neon["pos"]) / dt if dt > 0.0 else Vector2.ZERO
	neon["pos"] = moved["pos"]
	if dir != Vector2.ZERO:
		neon["heading"] = dir
	if moved["blocked"] and _bump_cooldown <= 0.0:
		_bump_cooldown = BUMP_COOLDOWN
		if not capture:
			gap += WALL_GAP
		events.append("bump")


## Where a ship with its middle at `pos` ends up flying `dir` (eight-way unit
## or zero) for `dt`: one axis at a time so it slides along walls, flush
## against what stops it, slid round a corner it only clips when the keys ask
## for one axis alone, through a tunnel to the other edge, never above the
## ceiling. {pos, blocked} - blocked: an asteroid stopped it. The run flies
## Neon with it; the demo pilot looks ahead with it. No side effects.
func move_body(pos: Vector2, dir: Vector2, dt: float) -> Dictionary:
	var blocked := false
	if dir.x != 0.0:
		var r := _slide(pos, dir.x * SPEED * dt, true, dir.y == 0.0)
		pos = r[0]
		blocked = blocked or r[1]
	if dir.y != 0.0:
		var r := _slide(pos, dir.y * SPEED * dt, false, dir.x == 0.0)
		pos = r[0]
		blocked = blocked or r[1]
	if is_tunnel_row(int(floor(pos.y / TILE))):
		pos.x = fposmod(pos.x, world_w)
	if pos.y < ceiling_y:
		pos.y = ceiling_y
	return {"pos": pos, "blocked": blocked}


func _slide(pos: Vector2, amount: float, horizontal: bool, assist: bool) -> Array:
	var axis := Vector2.RIGHT if horizontal else Vector2.DOWN
	var left := amount
	while absf(left) > 0.0001:
		var piece := clampf(left, -MOVE_PIECE, MOVE_PIECE)
		var trial := pos + axis * piece
		if not box_hits(trial):
			pos = trial
			left -= piece
			continue
		pos = _flush(pos, trial, horizontal, piece > 0.0)
		if assist:
			var nudged = _corner_nudge(pos, horizontal, signf(piece), absf(left))
			if nudged != null:
				return [nudged, false]
		return [pos, true]
	return [pos, false]


## Sit the body flush against the tile that stopped `trial`: the move is at
## most MOVE_PIECE, so the blocking tile is in the one row or column it
## newly reached.
func _flush(pos: Vector2, trial: Vector2, horizontal: bool, forwards: bool) -> Vector2:
	var half := SHIP_SIZE * 0.5
	if horizontal:
		if forwards:
			var col := int(floor((trial.x + half.x - 0.001) / TILE))
			pos.x = maxf(pos.x, col * TILE - half.x)
		else:
			var col := int(floor((trial.x - half.x) / TILE))
			pos.x = minf(pos.x, (col + 1) * TILE + half.x)
	else:
		if forwards:
			var row := int(floor((trial.y + half.y - 0.001) / TILE))
			pos.y = maxf(pos.y, row * TILE - half.y)
		else:
			var row := int(floor((trial.y - half.y) / TILE))
			pos.y = minf(pos.y, (row + 1) * TILE + half.y)
	return pos


## Stopped by the corner of a lane that is open straight ahead of the ship's
## middle: slide it toward that lane's middle instead (at most `budget` px),
## the way an arcade ship rounds a corner. null when there is no such lane.
func _corner_nudge(pos: Vector2, horizontal: bool, sgn: float, budget: float):
	var half := SHIP_SIZE * 0.5
	var off := 0.0
	if horizontal:
		var ahead := tile_of(pos + Vector2(sgn * (half.x + 1.0), 0.0))
		if solid(ahead.x, ahead.y):
			return null
		off = (ahead.y + 0.5) * TILE - pos.y
	else:
		var ahead := tile_of(pos + Vector2(0.0, sgn * (half.y + 1.0)))
		if solid(ahead.x, ahead.y):
			return null
		off = (ahead.x + 0.5) * TILE - pos.x
	if absf(off) < 0.001 or absf(off) > ASSIST:
		return null
	var r := _slide(pos, signf(off) * minf(absf(off), maxf(budget, 0.5)), not horizontal, false)
	if r[0] == pos:
		return null
	return r[0]


# --------------------------------------------------------------------- shots

func _step_bullets(dt: float, input: Dictionary, events: Array) -> void:
	if input.get("fire", false) and _fire_cooldown <= 0.0:
		_fire_cooldown = FIRE_COOLDOWN
		while bullets.size() >= MAX_BULLETS:
			bullets.pop_front()
		bullets.append({"pos": neon["pos"] + Vector2(0.0, -NOSE), "from": neon["pos"].y - NOSE})
		events.append("shot")
	var travel := BULLET_SPEED * dt
	var pieces := maxi(1, int(ceil(travel / BULLET_PIECE)))
	var i := 0
	while i < bullets.size():
		var b: Dictionary = bullets[i]
		var gone := false
		for k in pieces:
			b["pos"].y -= travel / pieces
			if _bullet_hits(b, events):
				gone = true
				break
			if float(b["from"]) - b["pos"].y > BULLET_RANGE:
				gone = true
				break
		if outcome != Outcome.PLAYING:
			return
		if gone:
			bullets.remove_at(i)
		else:
			i += 1


## What one bit of a shot's flight runs into: an asteroid first (a cracked
## rock is chipped, a solid wall just stops it), then Pac-Man while caught up,
## then a falling hazard. True when the shot is spent.
func _bullet_hits(b: Dictionary, events: Array) -> bool:
	var t := tile_of(b["pos"])
	if solid(t.x, t.y):
		var i := t.y * width_tiles + t.x
		if is_rock(t.x, t.y):
			_rock_hp[i] = int(_rock_hp[i]) - 1
			events.append("rock_hit")
			if int(_rock_hp[i]) <= 0:
				_rock_hp.erase(i)
				_wall[i] = 0
				_rocks_broken += 1
				events.append("rock_broken")
		return true
	if capture and _pac_invuln <= 0.0 and b["pos"].distance_to(pac["pos"]) <= PAC_RADIUS:
		_pac_invuln = PAC_INVULN
		pac_hits += 1
		events.append("pac_hit")
		if pac_hits >= PAC_HITS:
			_show_banner("CAUGHT!", "PAC-MAN IS YOURS", 3.0)
			_end(Outcome.WON, events)
		return true
	for h in hazards:
		if b["pos"].distance_to(h["pos"]) <= SHOT_RADIUS:
			hazards.erase(h)
			events.append("hazard_shot")
			return true
	return false


# ---------------------------------------------------------------- Pac-Man

## While fleeing he weaves about Neon's line, his lead the gap kept inside
## the view; caught up, he hovers CAPTURE_LEAD above and sweeps from side to
## side of the course. He glides to each new place, never jumps.
func _step_pac(dt: float) -> void:
	var target_x: float
	var target_lead: float
	if capture:
		target_x = world_w * 0.5 + sin(capture_time * 0.7 + _pac_phase) * PAC_SWEEP
		target_lead = CAPTURE_LEAD
	else:
		target_x = neon["pos"].x + sin(time * 1.1 + _pac_phase) * PAC_WEAVE
		target_lead = clampf(gap, MIN_LEAD, MAX_LEAD)
	target_x = clampf(target_x, TILE, world_w - TILE)
	if dt <= 0.0:
		pac["pos"].x = target_x
		pac["lead"] = target_lead
	else:
		pac["pos"].x = move_toward(pac["pos"].x, target_x, PAC_DRIFT * dt)
		pac["lead"] = move_toward(float(pac["lead"]), target_lead, LEAD_RATE * dt)
	pac["pos"].y = neon["pos"].y - float(pac["lead"])


## Every DROP_EVERY he lets something fall into the first open lane tile
## below him - never into the sky just above Neon, never onto another
## pellet-star. A hazard only goes where it has a lane to fall down.
func _drop(dt: float) -> void:
	if capture:
		return
	_drop_timer += dt
	while _drop_timer >= DROP_EVERY:
		_drop_timer -= DROP_EVERY
		_drops += 1
		var hazard := _drops % HAZARD_EVERY == 0 and hazards.size() < MAX_HAZARDS
		var at := _drop_spot(hazard)
		if at == Vector2.INF:
			continue
		if hazard:
			var kind: String = HAZARD_KINDS[(_drops / HAZARD_EVERY - 1) % HAZARD_KINDS.size()]
			hazards.append({"pos": at, "kind": kind, "age": 0.0})
		else:
			pellets.append({"pos": at, "big": _drops % POWER_EVERY == 0})
			while pellets.size() > MAX_PELLETS:
				pellets.pop_front()


func _drop_spot(hazard: bool) -> Vector2:
	var t := tile_of(pac["pos"])
	var limit := tile_of(neon["pos"]).y - DROP_CLEAR
	for k in DROP_SCAN + 1:
		var ty := t.y + k
		if ty > limit:
			break
		if ty < 0 or solid(t.x, ty):
			continue
		if hazard and solid(t.x, ty + 1):
			continue
		var at := tile_center(t.x, ty)
		var taken := false
		for p in pellets:
			if p["pos"] == at:
				taken = true
		if not taken:
			return at
	return Vector2.INF


## Where hazard `h` will be `t` seconds on, or Vector2.INF once it has burst
## on the asteroid below it or faded. The run moves hazards by just this; the
## demo pilot reads ahead with it.
func hazard_after(h: Dictionary, t: float) -> Vector2:
	if float(h["age"]) + t >= HAZARD_LIFE:
		return Vector2.INF
	var pos: Vector2 = h["pos"] + Vector2(0.0, float(HAZARD_SPEEDS.get(h["kind"], 80.0)) * t)
	var col := int(floor(pos.x / TILE))
	for ty in range(tile_of(h["pos"]).y, int(floor((pos.y + HAZARD_RADIUS) / TILE)) + 1):
		if solid(col, ty):
			return Vector2.INF
	return pos


func _step_hazards(dt: float, events: Array) -> void:
	var i := 0
	while i < hazards.size():
		var h: Dictionary = hazards[i]
		var next := hazard_after(h, dt)
		if next == Vector2.INF:
			hazards.remove_at(i)
			events.append("hazard_burst")
			continue
		h["pos"] = next
		h["age"] = float(h["age"]) + dt
		i += 1


# ------------------------------------------------------------------ touching

func _collect(events: Array) -> void:
	var i := 0
	while i < pellets.size():
		var p: Dictionary = pellets[i]
		if p["pos"].distance_to(neon["pos"]) > PELLET_RADIUS:
			i += 1
			continue
		pellets.remove_at(i)
		events.append("power" if p["big"] else "pellet")
		if not capture:
			gap = maxf(gap - (POWER_CLOSE if p["big"] else PELLET_CLOSE), 0.0)
			if gap <= 0.0:
				_enter_capture(events)


func _touch_hazards(events: Array) -> void:
	if _invuln > 0.0:
		return
	for h in hazards:
		if h["pos"].distance_to(neon["pos"]) > HAZARD_RADIUS + SHIP_RADIUS:
			continue
		hazards.erase(h)
		lives -= 1
		events.append("hit")
		if lives <= 0:
			_show_banner("OUT OF SHIPS", "", 3.0)
			_end(Outcome.LOST, events)
			return
		neon["pos"] = _respawn_pos
		neon["vel"] = Vector2.ZERO
		neon["heading"] = Vector2.UP
		bullets.clear()
		_invuln = INVULN_TIME
		_step_pac(0.0)
		_show_banner("SHIP HIT", "BACK TO THE CHECKPOINT" if checkpoint_reached else "BACK TO THE START",
				1.5)
		events.append("respawn")
		return


## True while nothing can touch him (just after losing a life).
func invulnerable() -> bool:
	return _invuln > 0.0


func respawn_pos() -> Vector2:
	return _respawn_pos


func _prune() -> void:
	var i := 0
	while i < pellets.size():        ## pellet-stars left far behind fade out
		if pellets[i]["pos"].y > neon["pos"].y + 720.0:
			pellets.remove_at(i)
		else:
			i += 1


# ------------------------------------------------------------------- the HUD

func _show_banner(text: String, sub: String, seconds: float) -> void:
	_banner = text
	_banner_sub = sub
	_banner_time = seconds


## 1 or 2: the section Neon is flying through.
func sector() -> int:
	return 2 if neon["pos"].y < checkpoint_y else 1


## How far up the course he is: 0 at the start, 1 out of its top.
func progress() -> float:
	return clampf((start_pos.y - neon["pos"].y) / (start_pos.y - finish_y), 0.0, 1.0)


## Pac-Man's mark on the gauge: as far above Neon's as his lead.
func pac_progress() -> float:
	var lead := CAPTURE_LEAD if capture else gap
	return clampf(progress() + lead / (start_pos.y - finish_y), 0.0, 1.0)


## What the HUD should read (see SpaceArt.draw_hud): every word lives here.
func hud_info() -> Dictionary:
	var info := {
		"title": "ASTEROID RUN",
		"lives": lives,
		"progress": progress(),
		"pac_progress": pac_progress(),
	}
	if capture:
		info["left"] = "CAPTURE  HITS %d/%d" % [pac_hits, PAC_HITS]
	else:
		info["left"] = "GAP %d" % int(ceil(gap))
	info["right"] = "SECTOR %d/%d  %s" % [sector(), SECTIONS,
			"CHECKPOINT OK" if checkpoint_reached else "CHECKPOINT AHEAD"]
	if _banner_time > 0.0:
		info["banner"] = _banner
		if _banner_sub != "":
			info["banner_sub"] = _banner_sub
	return info


func outcome_name() -> String:
	match outcome:
		Outcome.WON:
			return "won"
		Outcome.LOST:
			return "lost"
	return "playing"
