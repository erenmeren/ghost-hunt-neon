extends RefCounted
## The playable core of machine 2 (Mario): Neon's movement, the level physics,
## the patrolling enemies, lives and the two-level progression. Pure logic:
## no nodes, no rendering, no keyboard - `step()` takes a plain input
## dictionary {"left": bool, "right": bool, "jump": bool, "fire": bool} and
## returns the events of that step ("jumped", "bumped", "block_broken",
## "stomped", "zapped", "hit", "absorbed" (a mushroom shield took the hit:
## Neon shrinks where he stands and plays on - no respawn, no life lost),
## "fell", "respawn", "lost", "level_up", "won", the pickup names
## "mushroom"/"flower"/"star" when one is collected, Pac-Man's flames:
## "flame_thrown" and "flame_hit", and from the castle's boss: "boss_fight",
## "boss_attack", "boss_vulnerable", "boss_hit", "boss_down"). Same inputs,
## same steps, always.
##
## The player is Neon; Pac-Man hides in Bowser's body at the end of the
## castle (stage 4c). The boss patrols the goal end of the castle: fireballs
## hurt it while it stalks and it cannot be hurt while it charges. Catching
## it - exactly BOSS_HP fireball hits - wins the machine; while it lives,
## its goal column wins nothing.

const Level = preload("res://scripts/logic/platform_level.gd")

enum Outcome { PLAYING, WON, LOST }

const GRAVITY := 2200.0            ## px/s^2
const MOVE_SPEED := 240.0          ## px/s, instant and predictable
const JUMP_VELOCITY := -760.0      ## a jump peaks at just over four tiles
const MAX_FALL := 980.0            ## terminal falling speed
const STOMP_BOUNCE := -430.0       ## the hop after squashing an enemy
## Neon's collision box while small, in pixels. The box is the same rectangle
## the cabinet draws him at: a mushroom grows both together (BIG_PLAYER_SIZE),
## and an absorbed hit shrinks both back - what you see is what collides.
const PLAYER_SIZE := Vector2(22, 30)
## Neon's collision box under a mushroom shield: one and a half times small.
const BIG_PLAYER_SIZE := PLAYER_SIZE * 1.5
const ENEMY_SIZE := Vector2(26, 26)
const PICKUP_SIZE := Vector2(16, 16)   ## a waiting mushroom / flower / star
## Seconds of enemy-contact protection one star buys: while it burns, walkers
## and the boss cannot hurt Neon when they touch him (stomps still work). It
## grants nothing else - a pit still costs a life.
const STAR_TIME := 8.0
## Seconds of grace right after a shield absorbs a hit: long enough for Neon
## to walk out of whatever touched him; fresh hazards bite the moment it ends.
const ABSORB_GRACE := 1.0
const FIRE_SIZE := Vector2(10, 10)     ## a fireball in flight
const FIRE_SPEED := 360.0              ## px/s, straight and level
const MAX_PROJECTILES := 3             ## how many fireballs may fly at once
const ENEMY_SPEED := 60.0
const LIVES := 3
const DEATH_MARGIN := 96.0         ## how far below the floor is a fall
const NO_TILE := Vector2i(-99999, -99999)  ## "no tile here" from _overlap

## The castle's boss (stage 4c): Pac-Man in Bowser's body, patrolling the
## goal end of the hall. It takes BOSS_HP fireball hits while it stalks;
## while it charges its shell swallows every fireball unharmed. All clocks
## are fixed - no dice anywhere.
const BOSS_SIZE := Vector2(96, 104)   ## its hitbox, a little inside the art
const BOSS_HP := 3                    ## fireballs that catch Pac-Man
const BOSS_PATROL_SPEED := 70.0       ## px/s while it can be hurt
const BOSS_CHARGE_SPEED := 210.0      ## px/s during an attack
const VULNERABLE_TIME := 2.5          ## seconds of stalk before a charge
const ATTACK_TIME := 1.4              ## seconds of charge before it rests

## Pac-Man throws flames at Neon from the very start of the machine: in the
## street he hovers high up ahead of Neon (like Lakitu on his cloud) and
## lobs aimed flames down; in the castle the Bowser-Pac-Man breathes them in
## flying level from the right. Fixed clocks, fixed speeds - no dice here
## either. The thrower itself is scenery: drawn only, never touched.
const FLAME_SIZE := Vector2(14, 14)     ## a flame's hitbox
const FLAME_FIRST := 1.5                ## s after a level start or respawn before the first flame
const FLAME_INTERVAL_STREET := 2.8      ## s between two thrown flames in the street
const FLAME_INTERVAL_CASTLE := 3.2      ## s between two flames in the castle
const FLAME_AIMED_SPEED := 200.0        ## px/s, street flames
const FLAME_LEVEL_SPEED := 210.0        ## px/s, castle flames, flying left
const FLAME_LIFE := 6.0                 ## s before a flame burns out by itself
const MAX_FLAMES := 3
const THROWER_SIZE := Vector2(32, 32)
const THROWER_Y := 72.0                 ## the thrower's top edge, px from the top of the level
const THROWER_LEAD := 360.0             ## how far ahead of Neon (px) it wants to hover
const THROWER_SPEED := 320.0            ## px/s, how fast it drifts to that spot
const CASTLE_FLAME_LOW := 20.0          ## castle flame centre, px above the castle floor line
const CASTLE_FLAME_HIGH := 76.0
const CASTLE_FLAME_PATTERN := ["low", "low", "high"]
const CASTLE_FLAME_AHEAD := 680.0       ## castle flames appear this far right of Neon (off screen)

var levels: Array = []            ## [PlatformLevel], in play order
var level_index := 0
var outcome := Outcome.PLAYING
var lives := LIVES
var player := {}                  ## {pos, vel, size, on_ground}
var enemies: Array = []           ## [{pos, vel, size, dir, alive}]
var mushroom := false             ## a picked-up mushroom absorbs one enemy hit
var flower := false               ## the fire flower: F now throws fireballs
var star_time := 0.0              ## > 0: the star keeps enemies off Neon
var absorb_time := 0.0            ## > 0: grace seconds right after a shield absorbed a hit
var facing := 1                   ## which way Neon last moved (default right)
var projectiles: Array = []       ## [{pos, vel, size}] fireballs in flight
var pickups: Array = []           ## [{kind, pos, size}] released but not yet touched
var boss = null                   ## the castle's boss {pos, size, hp, alive, phase, timer, dir} or null
var boss_engaged := false         ## Neon has met it at the goal column already
var flames: Array = []            ## [{pos, vel, size, age}] Pac-Man's flames in flight
var thrower = null                ## the street's hovering flame-thrower {pos, size}; null in the castle
var flame_timer := 0.0            ## s until the next flame is thrown
var _flame_count := 0             ## index into the castle's flame pattern
var flames_on := true             ## false: no flame is ever thrown (the thrower still hovers)
var _boss_min_x := 0.0            ## how far left of its goal this boss will go
var _used_blocks := {}            ## {Vector2i: true} bricks that already released
var _broken_blocks := {}          ## {Vector2i: true} bricks smashed away this run
var _was_jump := false
var _was_fire := false


## The machine's standard run: the street level, then Bowser's castle.
static func standard():
	var r = new()
	r.levels = Level.all_levels()
	r.start_level(0)
	return r


func level():
	return levels[level_index]


func start_level(index: int) -> void:
	level_index = index
	pickups.clear()
	projectiles.clear()
	_used_blocks.clear()
	_broken_blocks.clear()
	boss_engaged = false
	boss = null                     # only the castle keeps a boss, and it gets
	if level().boss:                # a fresh one every time its gate opens
		_spawn_boss()
	_reset_player()
	_reset_enemies()
	_reset_flames()


# ---------------------------------------------------------------- Pac-Man's flames

## The flame beat starts fresh with every level and every respawn: the air is
## clear, the clock is set. In a level without a boss (the street) Pac-Man's
## thrower takes up its hover ahead of Neon; in the castle the boss itself
## breathes the flames, so there is no thrower.
func _reset_flames() -> void:
	flames.clear()
	flame_timer = FLAME_FIRST
	_flame_count = 0
	if level().boss:
		thrower = null
	else:
		thrower = {"pos": Vector2(clampf(player["pos"].x + THROWER_LEAD, 0.0,
				float(level().width) * Level.TILE - THROWER_SIZE.x), THROWER_Y),
				"size": THROWER_SIZE}


func flame_rect(f: Dictionary) -> Rect2:
	return Rect2(f["pos"], FLAME_SIZE)


## One step of the flame beat: the thrower drifts to its spot ahead of Neon,
## flames are thrown on the level's clock, and every flame flies - tiles mean
## nothing to fire. Returns the events ("flame_thrown").
func _step_flames(dt: float) -> Array:
	var events: Array = []
	if thrower != null:             # it wants to hover THROWER_LEAD ahead of Neon
		var target := clampf(player["pos"].x + THROWER_LEAD, 0.0,
				float(level().width) * Level.TILE - THROWER_SIZE.x)
		thrower["pos"].x += clampf(target - thrower["pos"].x, -THROWER_SPEED * dt, THROWER_SPEED * dt)
	if flames_on:
		flame_timer -= dt
		if flame_timer <= 0.0 and (not level().boss or boss["alive"]):
			_throw_flame()          # no castle flames once the boss is down
			events.append("flame_thrown")
			flame_timer += FLAME_INTERVAL_CASTLE if level().boss else FLAME_INTERVAL_STREET
	var right := float(level().width) * Level.TILE
	for f in flames.duplicate():
		f["pos"] += f["vel"] * dt
		f["age"] += dt
		if f["age"] >= FLAME_LIFE or f["pos"].x >= right or f["pos"].y >= level().bottom_px() \
				or f["pos"].x + FLAME_SIZE.x <= 0.0 or f["pos"].y + FLAME_SIZE.y <= 0.0:
			flames.erase(f)         # burnt out, or fully off the level
	return events


## One flame leaves Pac-Man's mouth. In the street it is aimed at where Neon
## stands right now; in the castle it flies in level from the boss, low-low-
## high on a fixed pattern. When too many are already flying, the oldest gives
## way to the newest.
func _throw_flame() -> void:
	while flames.size() >= MAX_FLAMES:
		flames.pop_front()
	if thrower != null:
		var from: Vector2 = thrower["pos"] + THROWER_SIZE * 0.5
		var aim := player_rect().get_center() - from
		flames.append({"pos": from - FLAME_SIZE * 0.5, "vel": aim.normalized() * FLAME_AIMED_SPEED,
				"size": FLAME_SIZE, "age": 0.0})
	else:
		var floor_y := float(level().goal.y + 1) * Level.TILE
		var high: bool = CASTLE_FLAME_PATTERN[_flame_count % CASTLE_FLAME_PATTERN.size()] == "high"
		var centre := Vector2(minf(boss["pos"].x + BOSS_SIZE.x * 0.5,
				player_rect().get_center().x + CASTLE_FLAME_AHEAD),
				floor_y - (CASTLE_FLAME_HIGH if high else CASTLE_FLAME_LOW))
		_flame_count += 1
		flames.append({"pos": centre - FLAME_SIZE * 0.5, "vel": Vector2(-FLAME_LEVEL_SPEED, 0.0),
				"size": FLAME_SIZE, "age": 0.0})


## Flames against Neon: the same rules as a walker's side hit - the star and
## fresh grace let them fly on, the shield eats one and shrinks him, anything
## else costs a life. Returns [] when nothing landed.
func _flame_hits() -> Array:
	for f in flames.duplicate():
		if not player_rect().intersects(flame_rect(f)):
			continue
		if star_time > 0.0 or absorb_time > 0.0:
			continue                    # the flame flies right on past him
		flames.erase(f)
		if mushroom:
			mushroom = false
			return ["flame_hit"] + _absorb()
		return ["flame_hit"] + _die("hit")
	return []


# ------------------------------------------------------------------ the boss

## The Bowser-Pac-Man stands at the goal end of the castle hall, on the floor
## just where stage 4b drew it. It stalks back and forth, hittable; every
## VULNERABLE_TIME seconds it charges left for ATTACK_TIME seconds, immune.
## Fixed speeds, fixed clocks: the same steps always walk the same fight.
func _spawn_boss() -> void:
	var floor_y := float(level().goal.y + 1) * Level.TILE
	boss = {"pos": Vector2(float(level().width) * Level.TILE - BOSS_SIZE.x - 12.0,
			floor_y - BOSS_SIZE.y),
			"size": BOSS_SIZE, "hp": BOSS_HP, "alive": true,
			"phase": "vulnerable", "timer": 0.0, "dir": -1}
	_boss_min_x = float(level().goal.x - 9) * Level.TILE


func boss_rect() -> Rect2:
	return Rect2(boss["pos"], BOSS_SIZE)


## One step of the boss's own beat: its phase clock and its walk. Returns the
## events of that step ("boss_attack", "boss_vulnerable").
func _step_boss(dt: float) -> Array:
	var events: Array = []
	if boss == null or not boss["alive"]:
		return events
	boss["timer"] += dt
	match boss["phase"]:
		"vulnerable":
			boss["pos"].x += boss["dir"] * BOSS_PATROL_SPEED * dt
			var right := float(level().width) * Level.TILE - BOSS_SIZE.x - 12.0
			if boss["pos"].x <= _boss_min_x:
				boss["pos"].x = _boss_min_x
				boss["dir"] = 1
			elif boss["pos"].x >= right:
				boss["pos"].x = right
				boss["dir"] = -1
			if boss["timer"] >= VULNERABLE_TIME:
				boss["phase"] = "attack"
				boss["timer"] = 0.0
				events.append("boss_attack")
		"attack":
			boss["pos"].x = maxf(boss["pos"].x - BOSS_CHARGE_SPEED * dt, _boss_min_x)
			if boss["timer"] >= ATTACK_TIME:
				boss["phase"] = "vulnerable"
				boss["timer"] = 0.0
				boss["dir"] = 1     # back towards its goal it stalks
				events.append("boss_vulnerable")
	return events


## Fireballs against the boss - collision only, never a distance check. One
## fireball lands at most one hit and is spent with it; while the boss charges
## its shell swallows fireballs unharmed. The killing blow wins the machine:
## exactly once, because nothing runs after the outcome leaves PLAYING.
func _boss_hits() -> Array:
	var events: Array = []
	if boss == null or not boss["alive"]:
		return events
	for p in projectiles.duplicate():
		if not boss["alive"]:
			break                     # caught: nothing else lands a hit this step
		if not Rect2(p["pos"], FIRE_SIZE).intersects(boss_rect()):
			continue
		projectiles.erase(p)
		if boss["phase"] != "vulnerable":
			continue                # the charge: no hit, live or otherwise
		boss["hp"] -= 1
		events.append("boss_hit")
		if boss["hp"] <= 0:         # Pac-Man is caught out of Bowser's body
			boss["alive"] = false
			outcome = Outcome.WON
			events.append_array(["boss_down", "won"])
	return events


## How the block at this tile stands right now, as one word for rendering
## and tests: "" when the tile is no block; otherwise "intact", "used" (its
## item block already let its power-up go) or "broken" (smashed brick).
func block_state(x: int, y: int) -> String:
	var tile := Vector2i(x, y)
	if _broken_blocks.has(tile):
		return "broken"
	match level().block_category(x, y):
		"":
			return ""
		"item":
			return "used" if _used_blocks.has(tile) else "intact"
		_:
			return "intact"


func _reset_player() -> void:
	player = {"pos": level().stand_pos(level().spawn.x, level().spawn.y, PLAYER_SIZE),
			"vel": Vector2.ZERO, "size": PLAYER_SIZE, "on_ground": true}
	absorb_time = 0.0
	_was_jump = false
	if mushroom:
		_grow_player()      # a shield carried into a level stands there big


func _reset_enemies() -> void:
	enemies.clear()
	for t in level().enemy_spawns:
		enemies.append({"pos": level().stand_pos(t.x, t.y, ENEMY_SIZE),
				"vel": Vector2.ZERO, "size": ENEMY_SIZE, "dir": 1, "alive": true})


func player_rect() -> Rect2:
	return Rect2(player["pos"], player["size"])


func enemy_rect(e: Dictionary) -> Rect2:
	return Rect2(e["pos"], ENEMY_SIZE)


func pickup_rect(p: Dictionary) -> Rect2:
	return Rect2(p["pos"], p["size"])


## A brick that was just hit releases its assigned pickup once, into the
## first free tile next to it (above, below, left, right) that is not already
## under Neon's feet - so a release never collects itself. Used bricks stay quiet.
func _try_release(tile: Vector2i) -> void:
	var kind: String = level().pickup_kind(tile.x, tile.y)
	if kind == "" or _used_blocks.has(tile):
		return
	_used_blocks[tile] = true
	var first_free := Vector2i(-1, -1)   # fallback if every free tile touches Neon
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var t: Vector2i = tile + d
		if level().at(t.x, t.y) != Level.EMPTY:
			continue
		if first_free == Vector2i(-1, -1):
			first_free = t
		var pos := Vector2(t.x * Level.TILE + (Level.TILE - PICKUP_SIZE.x) * 0.5,
				t.y * Level.TILE + (Level.TILE - PICKUP_SIZE.y) * 0.5)
		if not player_rect().intersects(Rect2(pos, PICKUP_SIZE)):
			pickups.append({"kind": kind, "pos": pos, "size": PICKUP_SIZE})
			return
	if first_free != Vector2i(-1, -1):
		var pos := Vector2(first_free.x * Level.TILE + (Level.TILE - PICKUP_SIZE.x) * 0.5,
				first_free.y * Level.TILE + (Level.TILE - PICKUP_SIZE.y) * 0.5)
		pickups.append({"kind": kind, "pos": pos, "size": PICKUP_SIZE})


## What touching a pickup does: the mushroom's shield goes up and grows Neon
## to his big size, the flower unlocks fire and the star's clock starts. The
## event names it.
func _collect(kind: String) -> String:
	if kind == "mushroom":
		mushroom = true
		_grow_player()
	elif kind == "flower":
		flower = true
	elif kind == "star":
		star_time = STAR_TIME
	return kind


## The mushroom's growth, in place: the feet stay planted and Neon widens
## around his centre line - or, flush against a wall, away from it. If the
## big box fits nowhere where he stands (a low ceiling right overhead) he
## keeps the shield but stays small for now, so the drawn size and the
## collision box never disagree; `step` tries again every frame until it fits.
func _grow_player() -> void:
	if player["size"] == BIG_PLAYER_SIZE:
		return
	var feet: float = player["pos"].y + player["size"].y
	var left: float = player["pos"].x
	var right: float = left + player["size"].x
	var centre: float = (left + right) * 0.5
	for x in [centre - BIG_PLAYER_SIZE.x * 0.5, left, right - BIG_PLAYER_SIZE.x]:
		var grown := {"pos": Vector2(x, feet - BIG_PLAYER_SIZE.y), "size": BIG_PLAYER_SIZE}
		if _solid_overlap(grown) == NO_TILE:
			player["pos"] = grown["pos"]
			player["size"] = BIG_PLAYER_SIZE
			return


## One frame of the game. Returns the events that happened (see above).
func step(dt: float, input := {}) -> Array:
	if outcome != Outcome.PLAYING:
		return []
	var events: Array = []
	star_time = maxf(star_time - dt, 0.0)   # the star burns its time away
	absorb_time = maxf(absorb_time - dt, 0.0)   # and so does post-absorb grace

	# --- Neon: horizontal intent, gravity, jump, then the body through the level.
	var dir := 0
	if input.get("left", false):
		dir -= 1
	if input.get("right", false):
		dir += 1
	if dir != 0:
		facing = dir                # fireballs fly the way Neon last faced
	player["vel"].x = dir * MOVE_SPEED
	player["vel"].y = minf(player["vel"].y + GRAVITY * dt, MAX_FALL)
	var pressed: bool = input.get("jump", false)
	if pressed and not _was_jump and player["on_ground"]:
		player["vel"].y = JUMP_VELOCITY
		player["on_ground"] = false
		events.append("jumped")
	_was_jump = pressed

	# --- A fresh F press with the flower throws one fireball; holding never streams.
	var fire_pressed: bool = input.get("fire", false)
	if flower and fire_pressed and not _was_fire:
		_throw_fireball()
	_was_fire = fire_pressed

	var prev_bottom: float = player["pos"].y + player["size"].y
	var head_bump := _move_body(player, dt)
	if head_bump:
		events.append("bumped")
	if mushroom:
		_grow_player()      # a shield that found no room yet grows once it can
	var struck: Vector2i = player.get("hit_tile", NO_TILE)
	if struck != NO_TILE:
		# A plain brick gives way to a head-bump - or, where its underside is
		# closed right now (every castle brick as the layout stands it), to a
		# bump against its side. "Right now" is the run's own collision world:
		# a brick whose support was smashed away hangs open underneath, and
		# like every street brick a side bump only stops Neon there.
		if level().block_category(struck.x, struck.y) == "brick" \
				and not _broken_blocks.has(struck) \
				and (head_bump or solid_at(struck.x, struck.y + 1)):
			_broken_blocks[struck] = true
			events.append("block_broken")     # once; it releases nothing
		else:
			_try_release(struck)

	# --- Released pickups wait where they are until Neon touches one.
	for p in pickups.duplicate():
		if player_rect().intersects(pickup_rect(p)):
			pickups.erase(p)
			events.append(_collect(String(p["kind"])))

	# --- The enemies walk their beat.
	for e in enemies:
		if e["alive"]:
			_step_enemy(e, dt)

	# --- Pac-Man's flames fly on the clock and burn whoever they touch - a
	# flame hit lands before any walker does, and can end the step right here.
	events.append_array(_step_flames(dt))
	var flame_hit := _flame_hits()
	if not flame_hit.is_empty():
		return events + flame_hit

	# --- Fireballs fly, hit walkers and expire.
	events.append_array(_step_projectiles(dt))

	# --- The castle's boss walks its beat; fireballs against it are collision
	# only. A killing blow ends the run right here - one win, nothing after.
	events.append_array(_step_boss(dt))
	events.append_array(_boss_hits())
	if outcome != Outcome.PLAYING:
		return events

	# --- Neon against the enemies: stomp from above, harm from the side.
	for e in enemies:
		if not e["alive"] or not player_rect().intersects(enemy_rect(e)):
			continue
		if player["vel"].y > 0.0 and prev_bottom <= e["pos"].y + 8.0:
			e["alive"] = false
			player["vel"].y = STOMP_BOUNCE
			events.append("stomped")
		elif star_time > 0.0:
			pass                        # the star: walkers simply cannot touch him
		elif absorb_time > 0.0:
			continue                    # just absorbed a hit: walk free of it
		elif mushroom:
			mushroom = false
			return events + _absorb()
		else:
			return events + _die("hit")

	# --- Falling out of the level is death too.
	if player["pos"].y > level().bottom_px() + DEATH_MARGIN:
		return events + _die("fell")

	# --- The goal column ends the level; the last one wins the machine - but
	# only once its boss has fallen. A live boss bars the gate and says so,
	# once per visit to the goal. The gate itself does not hurt Neon, but the
	# boss still does if its body reaches him there.
	if boss_engaged and not player_rect().intersects(level().goal_rect()):
		boss_engaged = false
	if player_rect().intersects(level().goal_rect()):
		if level_index >= levels.size() - 1:
			if boss != null and boss["alive"]:
				if not boss_engaged:
					boss_engaged = true
					events.append("boss_fight")
				if player_rect().intersects(boss_rect()) and star_time <= 0.0 \
						and absorb_time <= 0.0:
					if mushroom:
						mushroom = false
						return events + _absorb()
					return events + _die("hit")
				return events
			outcome = Outcome.WON
			events.append("won")
		else:
			start_level(level_index + 1)
			events.append("level_up")
		return events

	# --- The boss takes Neon whole: no stomp, no side-step - only the star.
	if boss != null and boss["alive"] and player_rect().intersects(boss_rect()):
		if star_time > 0.0 or absorb_time > 0.0:
			pass                        # even Pac-Man keeps off a starred (or just-shrunk) Neon
		elif mushroom:
			mushroom = false
			return events + _absorb()
		else:
			return events + _die("hit")
	return events


## Clears the current level as if Neon had reached its goal (demo mode). The
## demo shortcut: it steps over the castle's boss fight like every other test
## door - only playing through the goal column has to beat the boss.
func debug_advance() -> Array:
	if outcome != Outcome.PLAYING:
		return []
	if level_index >= levels.size() - 1:
		outcome = Outcome.WON
		return ["won"]
	start_level(level_index + 1)
	return ["level_up"]


## Losing a life: the level starts again from the spawn, or the machine is lost.
func _die(cause: String) -> Array:
	lives -= 1
	if lives <= 0:
		outcome = Outcome.LOST
		return [cause, "lost"]
	_reset_player()
	_reset_enemies()
	_reset_flames()                 # the flames start on him again right away
	return [cause, "respawn"]


## A mushroom's shield taking an enemy hit: Neon shrinks back to normal size
## right where the blow landed and keeps playing from that very spot - no
## respawn at the start of the run, no life lost. The cause reads "absorbed",
## not "hit". A short grace period lets him walk out of whatever touched him
## before it can strike again; a fresh hazard bites as soon as it is over.
func _absorb() -> Array:
	# Shrink in place: the feet stay planted and the box narrows around the
	# centre line, so Neon keeps playing from the very spot the blow landed.
	var grown: Vector2 = player["size"]
	player["pos"] = Vector2(player["pos"].x + (grown.x - PLAYER_SIZE.x) * 0.5,
			player["pos"].y + grown.y - PLAYER_SIZE.y)
	player["size"] = PLAYER_SIZE
	player["vel"] = Vector2.ZERO
	absorb_time = ABSORB_GRACE
	return ["absorbed"]


## One fireball straight out of Neon's chest, in the direction he last faced.
## When too many are already flying, the oldest gives way to the newest.
func _throw_fireball() -> void:
	while projectiles.size() >= MAX_PROJECTILES:
		projectiles.pop_front()
	projectiles.append({"pos": player["pos"] + (player["size"] - FIRE_SIZE) * 0.5,
			"vel": Vector2(facing * FIRE_SPEED, 0.0), "size": FIRE_SIZE})


## Fireballs fly straight and level: they die against solid tiles (the level's
## side edges count as walls), below the floor, or on a live walker - which
## goes down with them.
func _step_projectiles(dt: float) -> Array:
	var events: Array = []
	for p in projectiles.duplicate():
		p["pos"] += p["vel"] * dt
		var gone: bool = _solid_overlap(p) != NO_TILE \
				or p["pos"].y < 0.0 or p["pos"].y > level().bottom_px()
		if not gone:
			for e in enemies:
				if e["alive"] and Rect2(p["pos"], FIRE_SIZE).intersects(enemy_rect(e)):
					e["alive"] = false
					gone = true
					events.append("zapped")
					break
		if gone:
			projectiles.erase(p)
	return events


# ------------------------------------------------------------------ physics

## Moves a body {pos, vel, size} through the level, x first then y. Returns
## true on a head bump. Both axes move in small steps so fast motion never
## tunnels through a tile. One-way platforms only catch bodies falling onto them.
func _move_body(body: Dictionary, dt: float) -> bool:
	var bumped := false
	body["on_ground"] = false
	body["hit_tile"] = NO_TILE       # the tile that stopped this body this step

	# Horizontal, in small steps like the fall below.
	var remaining_x: float = body["vel"].x * dt
	while absf(remaining_x) > 0.0:
		var dx := clampf(remaining_x, -Level.TILE * 0.5, Level.TILE * 0.5)
		remaining_x -= dx
		body["pos"].x += dx
		var hit := _solid_overlap(body)
		if hit != NO_TILE:
			body["hit_tile"] = _struck_tile(body, hit, false)
			if dx > 0.0:
				body["pos"].x = hit.x * Level.TILE - body["size"].x
			else:
				body["pos"].x = (hit.x + 1) * Level.TILE
			body["vel"].x = 0.0
			break                       # flush against the wall: no motion left

	# Vertical, in small steps so fast falls never tunnel through a tile.
	var remaining: float = body["vel"].y * dt
	var prev_bottom: float = body["pos"].y + body["size"].y
	while absf(remaining) > 0.0 and not bumped:
		var dy := clampf(remaining, -Level.TILE * 0.5, Level.TILE * 0.5)
		remaining -= dy
		bumped = _move_y(body, dy, prev_bottom)
	return bumped


func _move_y(body: Dictionary, dy: float, prev_bottom: float) -> bool:
	body["pos"].y += dy
	if dy > 0.0:
		var hit := _overlap(body, true, prev_bottom)
		if hit != NO_TILE:
			body["pos"].y = hit.y * Level.TILE - body["size"].y
			body["vel"].y = 0.0
			body["on_ground"] = true
	elif dy < 0.0:
		var hit := _solid_overlap(body)
		if hit != NO_TILE:
			body["hit_tile"] = _struck_tile(body, hit, true)
			body["pos"].y = (hit.y + 1) * Level.TILE
			body["vel"].y = 0.0
			return true
	return false


## Which tile a body actually struck when `hit` (the first solid tile the
## overlap scan met) stopped it: of the solid tiles it touches in that same
## row (a head bump, `head`) or column (a side bump), the one nearest the
## middle of the body - so a jump with Neon's middle under an item block
## strikes the item block, never the brick his shoulder grazes beside it.
## Ties go to the left / upper tile; the physics' stop itself is unchanged.
func _struck_tile(body: Dictionary, hit: Vector2i, head: bool) -> Vector2i:
	var r := Rect2(body["pos"], body["size"])
	var mid: float = r.get_center().x if head else r.get_center().y
	var lo: float = r.position.x if head else r.position.y
	var hi: float = r.end.x if head else r.end.y
	var best := hit
	var best_d := INF
	for i in range(int(floor(lo / Level.TILE)), int(floor((hi - 0.001) / Level.TILE)) + 1):
		var t := Vector2i(i, hit.y) if head else Vector2i(hit.x, i)
		if not solid_at(t.x, t.y):
			continue
		var d := absf((i + 0.5) * Level.TILE - mid)
		if d < best_d:
			best = t
			best_d = d
	return best


## Solid walls for this run: the level's own, minus every brick already
## smashed away - a broken block is out of the collision world.
func solid_at(x: int, y: int) -> bool:
	if _broken_blocks.has(Vector2i(x, y)):
		return false
	return level().solid_at(x, y)


## The first solid tile overlapping the body, or NO_TILE.
func _solid_overlap(body: Dictionary) -> Vector2i:
	return _overlap(body, false, 0.0)


## Like above, and with `with_platforms` also catches one-way platforms whose
## top edge was at or below the body's bottom before the move began.
func _overlap(body: Dictionary, with_platforms: bool, prev_bottom: float) -> Vector2i:
	var r := Rect2(body["pos"], body["size"])
	var x0 := int(floor(r.position.x / Level.TILE))
	var x1 := int(floor((r.end.x - 0.001) / Level.TILE))
	var y0 := int(floor(r.position.y / Level.TILE))
	var y1 := int(floor((r.end.y - 0.001) / Level.TILE))
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			if solid_at(tx, ty):
				return Vector2i(tx, ty)
			if with_platforms and level().one_way_at(tx, ty) \
					and prev_bottom <= ty * Level.TILE + 0.5:
				return Vector2i(tx, ty)
	return NO_TILE


# ------------------------------------------------------------------ enemies

## A basic walker (Goomba-style): it patrols its ground, turns at walls and
## never walks off an edge. Deterministic: no dice, no chasing.
func _step_enemy(e: Dictionary, dt: float) -> void:
	e["vel"].y = minf(e["vel"].y + GRAVITY * dt, MAX_FALL)
	e["vel"].x = e["dir"] * ENEMY_SPEED

	var expected_x: float = e["pos"].x + e["vel"].x * dt
	_move_body(e, dt)
	if absf(e["pos"].x - expected_x) > 0.001:
		e["dir"] = -e["dir"]            # a wall: turn around

	if e["on_ground"]:                  # an edge ahead: turn before falling in
		var front_x: float = (e["pos"].x + ENEMY_SIZE.x if e["dir"] > 0 else e["pos"].x) \
				+ e["dir"] * 2.0
		var foot_y: float = e["pos"].y + ENEMY_SIZE.y + 2.0
		if not solid_at(int(floor(front_x / Level.TILE)), int(floor(foot_y / Level.TILE))):
			e["dir"] = -e["dir"]
