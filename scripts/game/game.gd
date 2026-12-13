extends Node2D
## Ghost Hunt: Neon, the maze machine. Runs the round, draws the maze, the
## characters and the HUD. The rules themselves live in scripts/logic.
##
## Classic rules: a power pellet turns every ghost (Neon too) blue for a few
## seconds and Pac-Man hunts them. Take all of Pac-Man's lives to win; lose
## when he clears every pellet or Neon runs out of lives.
##
## When `hosted` (run from the arcade hall through machine_1.gd) the hunt
## progress comes from the shared session, and the machine asks to be left
## through `exit_requested` instead of restarting by itself.
##
## Command line (after `--`):
##   --demo           Neon plays by himself (for recording).
##   --power-test     With --demo: Pac-Man reaches a power pellet within seconds.
##   --gameover-demo  With --demo: Neon starts with one life and runs into
##                    Pac-Man while blue, so the round ends in GAME OVER.

const Maze = preload("res://scripts/logic/maze.gd")
const Mover = preload("res://scripts/logic/mover.gd")
const PreyAI = preload("res://scripts/logic/prey_ai.gd")
const PackAI = preload("res://scripts/logic/pack_ai.gd")
const Rules = preload("res://scripts/logic/ghost_round.gd")
const HuntState = preload("res://scripts/logic/hunt_state.gd")
const Painter = preload("res://scripts/game/painter.gd")

## Leave the machine: "clear", "over" or "menu" (hosted only).
signal exit_requested(reason: String)

const FONT_PATH := "res://assets/fonts/PressStart2P-Regular.ttf"
const SOUND_DIR := "res://assets/sounds/"
const SOUNDS := ["waka", "power", "death", "eat_ghost", "win", "lose", "turn"]
const QUIT_WAIT_MAX := 0.5   ## process closing: longest the exit waits on the audio server (s)

const SCREEN := Vector2(1280, 720)
const TILE := 22.0
const ORIGIN := Vector2(332, 19)

## Colour rule: cyan = the player (Neon), yellow = Pac-Man.
const CYAN := Color(0.25, 1.0, 1.0)
const YELLOW := Color(1.0, 0.86, 0.1)
const WALL_BLUE := Color(0.25, 0.35, 1.0)
const WALL_PURPLE := Color(0.55, 0.2, 0.9, 0.45)
const PELLET_COLOR := Color(1.0, 0.85, 0.7)
const PACK := [
	{"kind": PackAI.Kind.CHASER, "color": Color(1.0, 0.0, 0.0), "release": 0.5},
	{"kind": PackAI.Kind.AMBUSHER, "color": Color(1.0, 0.72, 1.0), "release": 4.0},
	{"kind": PackAI.Kind.SHY, "color": Color(1.0, 0.72, 0.32), "release": 8.0},
]

const NEON_SPEED := 7.6
const PACK_SPEED := 5.6
const CATCH_DISTANCE := 0.6
const POPUP_TIME := 1.1
const HALO_RADIUS := 3.2 * TILE

enum Mode { PLAYING, CAUGHT, CLEAR, OVER }
enum PackState { IN_HOUSE, LEAVING, ACTIVE }

var mode := Mode.PLAYING
var paused := false
var pause_choice := 0
## Set by the host (machine_1.gd).
var hosted := false
var session
var demo := false
var power_test := false
var power_test_done := false
var gameover_demo := false
var power_forced := false

var maze
var neon                # Mover: the neon ghost body
var crumb               # Mover: the yellow body
var pack: Array = []    # [{mover, kind, color, release, state}]
var prey_ai
var wander_ai
var rules
var hunt
var rng := RandomNumberGenerator.new()
var popups: Array = []

var player_want := Maze.NONE
var anim_time := 0.0
var play_time := 0.0
var since_reset := 0.0
var mode_timer := 0.0
var shake := 0.0
var wall_lines := PackedVector2Array()
var door_lines := PackedVector2Array()

var world: Node2D
var halo: Sprite2D
var actors: Node2D
var hud: Node2D
var font: Font
var sfx := {}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	demo = args.has("--demo")
	gameover_demo = args.has("--gameover-demo")
	power_test = args.has("--power-test")
	demo = demo or gameover_demo or power_test
	font = _load_font()
	_build_nodes()
	_build_audio()
	_new_game()


# ---------------------------------------------------------------- setup

func _load_font() -> Font:
	# Read the .ttf directly when it is on disk (works before the first
	# import); exported builds use the imported resource.
	if FileAccess.file_exists(FONT_PATH):
		var f := FontFile.new()
		if f.load_dynamic_font(FONT_PATH) == OK:
			f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			return f
	if ResourceLoader.exists(FONT_PATH):
		return load(FONT_PATH)
	return ThemeDB.fallback_font


func _load_sound(sound: String) -> AudioStream:
	var path: String = SOUND_DIR + sound + ".wav"
	if FileAccess.file_exists(path):
		return AudioStreamWAV.load_from_file(path)
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _build_audio() -> void:
	for sound in SOUNDS:
		var stream := _load_sound(sound)
		if stream == null:
			continue
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.volume_db = -6.0
		add_child(p)
		sfx[sound] = p


func _play(sound: String, restart: bool = true) -> void:
	var p: AudioStreamPlayer = sfx.get(sound)
	if p != null and (restart or not p.playing):
		p.play()


## Every sound off as the maze leaves the tree. A stopped voice stays in the
## audio server's hands until its mixer has played the voice's last fade-out
## buffer; a voice still waiting for that when the process closes is left
## there, and Godot reports its stream and playback as leaked at exit. So when
## the whole process is closing (nothing of ours queued for deletion), wait
## until each stopped voice has moved past where it stopped. The cap keeps a
## stalled audio driver from holding the exit.
func _exit_tree() -> void:
	var stopping := []   ## [playback, position when stopped]
	for p in sfx.values():
		if p.has_stream_playback():
			var voice: AudioStreamPlayback = p.get_stream_playback()
			if voice.is_playing():
				stopping.append([voice, voice.get_playback_position()])
		p.stop()
	if stopping.is_empty() or _freed_by_game():
		return
	var deadline := Time.get_ticks_msec() + int(QUIT_WAIT_MAX * 1000.0)
	while Time.get_ticks_msec() < deadline and stopping.any(
			func(v): return v[0].get_playback_position() == v[1]):
		OS.delay_msec(1)


## True when this node or a parent is queued for deletion: the game goes on
## and the audio server lets go of the stopped voices by itself.
func _freed_by_game() -> bool:
	var node: Node = self
	while node != null:
		if node.is_queued_for_deletion():
			return true
		node = node.get_parent()
	return false


func _build_nodes() -> void:
	world = Node2D.new()
	world.position = ORIGIN
	world.draw.connect(_draw_world)
	add_child(world)

	# Neon's halo: a soft radial gradient blended additively. Nobody else
	# gets one.
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	grad.colors = PackedColorArray([
		Color(0.55, 1.0, 1.0, 0.9), Color(0.1, 0.9, 1.0, 0.5),
		Color(0.0, 0.5, 0.9, 0.14), Color(0.0, 0.2, 0.6, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 256
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	halo = Sprite2D.new()
	halo.texture = tex
	halo.material = mat
	world.add_child(halo)

	actors = Node2D.new()
	actors.draw.connect(_draw_actors)
	world.add_child(actors)

	hud = Node2D.new()
	hud.draw.connect(_draw_hud)
	add_child(hud)


## Enter the machine from the hall and start a round.
func start_machine(as_demo: bool = false) -> void:
	demo = demo or as_demo
	_new_game()
	mode = Mode.PLAYING


func _shares_session() -> bool:
	return hosted and session != null and not demo


func _leave(reason: String) -> void:
	paused = false
	exit_requested.emit(reason)


func _new_game() -> void:
	if _shares_session():
		hunt = session.hunt
	else:
		hunt = HuntState.new()
	rules = Rules.new(hunt)
	if gameover_demo:
		rules.neon_lives = 1
	prey_ai = PreyAI.new()
	wander_ai = PreyAI.new()
	wander_ai.carelessness = 0.0
	play_time = 0.0
	power_test_done = false
	power_forced = false
	popups.clear()
	paused = false
	_start_level()


func _start_level() -> void:
	maze = Maze.standard()
	_build_wall_lines()
	neon = Mover.new()
	neon.speed = NEON_SPEED
	crumb = Mover.new()
	crumb.speed = hunt.prey_speed()
	pack.clear()
	for i in PACK.size():
		var g: Dictionary = PACK[i].duplicate()
		g["mover"] = Mover.new()
		g["mover"].speed = PACK_SPEED
		g["home"] = maze.ghost_starts[i % maze.ghost_starts.size()]
		g["state"] = PackState.IN_HOUSE
		pack.append(g)
	_reset_positions()


func _reset_positions() -> void:
	rules.reset_ghosts()
	since_reset = 0.0
	player_want = Maze.NONE
	neon.place(maze.player_start)
	neon.walk_mode = Maze.WALK_CORRIDOR
	neon.facing = Maze.LEFT
	crumb.place(maze.index(1, 7) if power_test and not power_test_done else maze.prey_start)
	crumb.facing = Maze.LEFT
	for g in pack:
		g["mover"].place(g["home"])
		g["mover"].walk_mode = Maze.WALK_GHOST
		g["state"] = PackState.IN_HOUSE


func _build_wall_lines() -> void:
	wall_lines = PackedVector2Array()
	door_lines = PackedVector2Array()
	for y in maze.height:
		for x in maze.width:
			var t: int = maze.at(x, y)
			if t == Maze.DOOR:
				door_lines.append(Vector2(x, y + 0.5) * TILE)
				door_lines.append(Vector2(x + 1, y + 0.5) * TILE)
			if t != Maze.WALL:
				continue
			var a := Vector2(x, y) * TILE
			var b := Vector2(x + 1, y) * TILE
			var c := Vector2(x + 1, y + 1) * TILE
			var d := Vector2(x, y + 1) * TILE
			if y > 0 and maze.at(x, y - 1) != Maze.WALL:
				wall_lines.append(a); wall_lines.append(b)
			if y < maze.height - 1 and maze.at(x, y + 1) != Maze.WALL:
				wall_lines.append(d); wall_lines.append(c)
			if x > 0 and maze.at(x - 1, y) != Maze.WALL:
				wall_lines.append(a); wall_lines.append(d)
			if x < maze.width - 1 and maze.at(x + 1, y) != Maze.WALL:
				wall_lines.append(b); wall_lines.append(c)


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var code := key.physical_keycode
	if paused and hosted and code in [KEY_UP, KEY_W, KEY_DOWN, KEY_S]:
		pause_choice = 1 - pause_choice
		return
	match code:
		KEY_UP, KEY_W:
			player_want = Maze.UP
		KEY_LEFT, KEY_A:
			player_want = Maze.LEFT
		KEY_DOWN, KEY_S:
			player_want = Maze.DOWN
		KEY_RIGHT, KEY_D:
			player_want = Maze.RIGHT
		KEY_ENTER, KEY_KP_ENTER:
			if hosted:
				get_viewport().set_input_as_handled()
			if mode == Mode.OVER and hosted:
				_leave("over")
			elif mode == Mode.OVER:
				_new_game()
				mode = Mode.PLAYING
			elif paused and hosted:
				if pause_choice == 1:
					_leave("menu")
				else:
					paused = false
		KEY_P, KEY_ESCAPE:
			if mode == Mode.PLAYING:
				paused = not paused
				pause_choice = 0


# ---------------------------------------------------------------- update

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	anim_time += dt
	shake = maxf(0.0, shake - dt * 2.5)
	for p in popups:
		p["t"] += dt
	popups = popups.filter(func(p: Dictionary) -> bool: return p["t"] < POPUP_TIME)

	match mode:
		Mode.PLAYING:
			if not paused:
				_tick(dt)
		Mode.CAUGHT:
			mode_timer -= dt
			if mode_timer <= 0.0:
				_reset_positions()
				mode = Mode.PLAYING
		Mode.CLEAR:
			mode_timer -= dt
			if mode_timer <= 0.0:
				if hosted:
					_leave("clear")
					return
				# Demo: keep the machine going with a fresh round.
				_new_game()
				mode = Mode.PLAYING
		Mode.OVER:
			mode_timer -= dt
			if demo and mode_timer <= 0.0:
				_new_game()
				mode = Mode.PLAYING

	world.position = ORIGIN + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 9.0
	_update_halo()
	world.queue_redraw()
	actors.queue_redraw()
	hud.queue_redraw()


func _tick(dt: float) -> void:
	play_time += dt
	since_reset += dt

	if demo and gameover_demo and not power_forced and play_time >= 1.5:
		power_forced = true
		_start_power()
	if rules.tick(dt):
		_log("power ends")

	# Neon: the player, unless he is only eyes on the way home.
	if rules.is_eyes(0):
		neon.speed = Rules.EYES_SPEED
		_step_eyes(neon, 0, maze.ghost_starts[1], dt)
	else:
		neon.speed = NEON_SPEED * rules.speed_factor(0)
		if demo:
			neon.step(maze, dt, _choose_demo_neon)
		else:
			_step_player(neon, dt)

	# Pac-Man eats; a power pellet turns every ghost blue.
	crumb.speed = hunt.prey_speed()
	var arrived: Array[int] = crumb.step(maze, dt, _choose_prey)
	for tile in arrived:
		var eaten: int = maze.eat(tile)
		if eaten == Maze.PELLET:
			_play("waka", false)
		elif eaten == Maze.POWER:
			_start_power()
	rules.pellets_changed(maze.pellets_left)
	if rules.result == Rules.Result.LOSE:
		_game_over()
		return

	for i in pack.size():
		_step_pack(i, dt)
	_check_touches()


func _step_player(body, dt: float) -> Array[int]:
	var before: int = body.dir
	body.want = player_want
	body.try_reverse(maze)
	var arrived: Array[int] = body.step(maze, dt)
	if body.dir != before and body.dir != Maze.NONE:
		_play("turn")
	return arrived


func _start_power() -> void:
	power_test_done = true
	rules.start_power()
	_log("power pellet")
	_play("power")
	# The AI ghosts turn around at once; Neon stays under the player's hand.
	for g in pack:
		if g["state"] == PackState.ACTIVE and rules.is_frightened(pack.find(g) + 1):
			_reverse(g["mover"])


func _reverse(m) -> void:
	if m.dir == Maze.NONE:
		return
	var back: int = Maze.OPPOSITE[m.dir]
	if m.progress > 0.0:
		m.want = back
		m.try_reverse(maze)
	elif m.can_go(maze, back):
		m.dir = back
		m.facing = back


## Eyes run through the maze (and the door) to a tile inside the house.
func _step_eyes(m, idx: int, home: int, dt: float) -> void:
	m.walk_mode = Maze.WALK_GHOST
	var passed: Array[int] = m.step(maze, dt, func() -> int:
		return maze.step_toward(m.tile, home, Maze.WALK_GHOST))
	# Arrived as soon as the eyes touch the home tile (the mover would
	# otherwise keep sliding on in its old direction and never stop).
	if m.tile != home and not passed.has(home):
		return
	m.dir = Maze.NONE
	m.progress = 0.0
	rules.respawn(idx)
	if idx == 0:
		# Neon comes back out at his own start.
		m.place(maze.player_start)
		m.facing = Maze.LEFT
		m.walk_mode = Maze.WALK_CORRIDOR
		player_want = Maze.NONE
	else:
		m.place(home)
		pack[idx - 1]["state"] = PackState.LEAVING
	_log("ghost %d is back" % idx)


func _step_pack(k: int, dt: float) -> void:
	var g: Dictionary = pack[k]
	var idx := k + 1
	var m = g["mover"]
	if rules.is_eyes(idx):
		m.speed = Rules.EYES_SPEED
		_step_eyes(m, idx, g["home"], dt)
		return
	m.speed = PACK_SPEED * rules.speed_factor(idx)
	match g["state"]:
		PackState.IN_HOUSE:
			if since_reset >= g["release"]:
				g["state"] = PackState.LEAVING
		PackState.LEAVING:
			m.step(maze, dt, func() -> int:
				return maze.step_toward(m.tile, maze.house_exit(), Maze.WALK_GHOST))
			if m.tile == maze.house_exit():
				g["state"] = PackState.ACTIVE
				m.walk_mode = Maze.WALK_CORRIDOR
		PackState.ACTIVE:
			if rules.is_frightened(idx):
				m.step(maze, dt, func() -> int:
					return _choose_wander(m))
			else:
				m.step(maze, dt, func() -> int:
					var goal: Vector2i = PackAI.target(g["kind"], maze, m.tile,
							crumb.near_tile(maze), crumb.facing)
					return PackAI.choose_dir(maze, m.tile, m.dir, goal))


## Frightened ghosts pick a random open way at every junction.
func _choose_wander(m) -> int:
	var options: Array[int] = []
	for d in Maze.DIRS:
		if m.dir != Maze.NONE and d == Maze.OPPOSITE[m.dir]:
			continue
		if m.can_go(maze, d):
			options.append(d)
	if options.is_empty():
		if m.dir != Maze.NONE and m.can_go(maze, Maze.OPPOSITE[m.dir]):
			return Maze.OPPOSITE[m.dir]
		return Maze.NONE
	return options[rng.randi() % options.size()]


func _ghost_mover(i: int):
	return neon if i == 0 else pack[i - 1]["mover"]


## Ghost i is out in the maze (not waiting in the house).
func _ghost_out(i: int) -> bool:
	return i == 0 or pack[i - 1]["state"] != PackState.IN_HOUSE


## Pac-Man in his own body: eat, hunt blue ghosts, keep away from the rest.
func _choose_prey() -> int:
	if power_test and not power_test_done:
		return _choose_to_power()
	var threats := []
	var targets := []
	for i in Rules.GHOSTS:
		if not _ghost_out(i):
			continue
		var tile: int = _ghost_mover(i).near_tile(maze)
		if rules.can_be_eaten(i):
			targets.append(tile)
		elif rules.can_catch(i):
			threats.append(tile)
	if not targets.is_empty():
		return prey_ai.decide_hunt(maze, crumb.tile, crumb.dir, targets, threats,
				hunt.smartness(), play_time)
	return prey_ai.decide(maze, crumb.tile, crumb.dir, threats, hunt.smartness(), play_time)


## --power-test: walk straight to the nearest power pellet.
func _choose_to_power() -> int:
	var dist: PackedInt32Array = maze.distances_from(crumb.tile, Maze.WALK_CORRIDOR)
	var best := -1
	for i in maze.tiles.size():
		if maze.tiles[i] == Maze.POWER and dist[i] >= 0 and (best < 0 or dist[i] < dist[best]):
			best = i
	if best < 0:
		return Maze.NONE
	return maze.step_toward(crumb.tile, best, Maze.WALK_CORRIDOR)


func _choose_demo_neon() -> int:
	if rules.is_frightened(0) and not gameover_demo:
		# Blue and afraid: keep away from Pac-Man.
		return wander_ai.decide(maze, neon.tile, neon.dir, [crumb.near_tile(maze)],
				0.9, play_time, true)
	return maze.step_toward(neon.tile, crumb.near_tile(maze), Maze.WALK_CORRIDOR)


func _touching(a, b) -> bool:
	var d: Vector2 = a.pos(maze) - b.pos(maze)
	d.x = maze.wrap_dx(d.x)
	return d.length() < CATCH_DISTANCE


func _check_touches() -> void:
	for i in Rules.GHOSTS:
		if not _ghost_out(i) or rules.is_eyes(i):
			continue
		var m = _ghost_mover(i)
		if not _touching(m, crumb):
			continue
		if rules.can_be_eaten(i):
			_eat_ghost(i)
			if mode != Mode.PLAYING:
				return
		elif rules.can_catch(i):
			_catch(i == 0)
			return


## Pac-Man eats a blue ghost: score popup, the ghost turns into eyes.
func _eat_ghost(i: int) -> void:
	var m = _ghost_mover(i)
	var points: int = rules.eat_ghost(i)
	popups.append({"pos": _centre(m), "text": str(points), "t": 0.0})
	m.walk_mode = Maze.WALK_GHOST
	_play("eat_ghost")
	if i == 0:
		_log("Neon was eaten")
		shake = 0.6
		_play("death")
		if rules.neon_eaten():
			_game_over()
	else:
		_log("ghost %d eaten (%d)" % [i, points])


## Event trace on stdout while the demo plays itself.
func _log(what: String) -> void:
	if demo:
		print("[demo %6.1fs] %s (Pac-Man lives %d, Neon lives %d, pellets %d)" % [
				play_time, what, hunt.lives, rules.neon_lives, maze.pellets_left])


## Pac-Man was caught by Neon or by another ghost.
func _catch(by_player: bool) -> void:
	var cleared: bool = rules.pacman_caught(by_player)
	_log("caught by Neon" if by_player else "caught by a ghost")
	shake = 0.6
	if cleared:
		_log("level clear")
		mode = Mode.CLEAR
		mode_timer = 3.0
		_play("win")
	else:
		mode = Mode.CAUGHT
		mode_timer = 1.3
		_play("death")


func _game_over() -> void:
	_log("game over (%s)" % rules.lose_reason)
	mode = Mode.OVER
	mode_timer = 20.0 if gameover_demo else 4.0
	if rules.lose_reason == "pellets":
		_play("lose")


# ---------------------------------------------------------------- drawing

func _centre(body) -> Vector2:
	return (body.pos(maze) + Vector2(0.5, 0.5)) * TILE


func _dir_vec(body) -> Vector2:
	if body.dir == Maze.NONE:
		return Vector2.ZERO
	return Vector2(Maze.DX[body.facing], Maze.DY[body.facing])


func _update_halo() -> void:
	# Neon's glow never goes out, not even when he is blue or only eyes.
	var pulse := 1.0 + 0.08 * sin(anim_time * 5.0)
	halo.position = _centre(neon)
	halo.scale = Vector2.ONE * (HALO_RADIUS * pulse * 2.0 / 256.0)
	halo.modulate = Color(1, 1, 1, 0.6 if rules.is_eyes(0) else 1.0)


func _draw_world() -> void:
	world.draw_multiline(wall_lines, WALL_PURPLE, 5.0)
	world.draw_multiline(wall_lines, WALL_BLUE, 2.0)
	world.draw_multiline(door_lines, Color(1.0, 0.6, 0.9), 3.0)
	var blink := 0.5 + 0.5 * sin(anim_time * 9.0)
	var rng := RandomNumberGenerator.new()
	for i in maze.tiles.size():
		var t: int = maze.tiles[i]
		if t != Maze.PELLET and t != Maze.POWER:
			continue
		var c := Vector2(maze.x_of(i) + 0.5, maze.y_of(i) + 0.5) * TILE
		if t == Maze.PELLET:
			world.draw_rect(Rect2(c - Vector2(1.5, 1.5), Vector2(3, 3)), PELLET_COLOR)
			continue
		# Power pellet: flashing, with a little electric spark.
		world.draw_circle(c, 5.0 + 2.0 * blink, Color(1.0, 0.95, 0.5, 0.45 + 0.55 * blink))
		world.draw_circle(c, 2.5, Color.WHITE)
		rng.seed = i * 7919 + int(anim_time * 14.0)
		for s in 2:
			var p := c + Vector2.from_angle(rng.randf() * TAU) * 6.0
			var pts := PackedVector2Array([p])
			for k in 3:
				p += Vector2(rng.randf_range(-5.0, 5.0), rng.randf_range(-5.0, 5.0))
				pts.append(p)
			world.draw_polyline(pts, Color(0.7, 0.95, 1.0, 0.9), 1.5)


## Draws a body, plus its copy on the other side while in the tunnel.
func _wrapped(body, painter: Callable) -> void:
	var c := _centre(body)
	painter.call(c)
	var w: float = maze.width * TILE
	if c.x < TILE:
		painter.call(c + Vector2(w, 0))
	elif c.x > w - TILE:
		painter.call(c - Vector2(w, 0))


func _draw_ghost(i: int, color: Color, bob: Vector2) -> void:
	var r := TILE * 0.62
	var m = _ghost_mover(i)
	var look := _dir_vec(m)
	_wrapped(m, func(c: Vector2) -> void:
		c += bob
		if rules.is_eyes(i):
			Painter.eyes_only(actors, c, r, look)
		elif rules.is_frightened(i):
			Painter.scared(actors, c, r, anim_time, rules.is_flashing(anim_time))
		else:
			Painter.spirit(actors, c, r, look, anim_time, color,
					Painter.EYE_WHITE, Painter.PUPIL_DARK))


func _draw_actors() -> void:
	var r := TILE * 0.62
	var frozen := mode != Mode.PLAYING or paused

	for k in pack.size():
		var g: Dictionary = pack[k]
		var bob := Vector2(0, sin(anim_time * 4.0 + g["release"]) * 2.0) \
				if g["state"] == PackState.IN_HOUSE else Vector2.ZERO
		_draw_ghost(k + 1, g["color"], bob)

	# Pac-Man.
	var hide_prey := mode == Mode.CAUGHT and fmod(anim_time, 0.24) < 0.12
	if not hide_prey and mode != Mode.CLEAR:
		var mouth := 0.15 if (crumb.dir == Maze.NONE or frozen) else absf(sin(anim_time * 11.0))
		_wrapped(crumb, func(c: Vector2) -> void:
			Painter.critter(actors, c, r, _dir_vec(crumb), anim_time, mouth, YELLOW,
					Painter.EYE_WHITE, Painter.PUPIL_DARK))

	# Neon last, so he is drawn on top of the others.
	_draw_ghost(0, CYAN, Vector2.ZERO)

	for p in popups:
		var at: Vector2 = p["pos"] + Vector2(0, -p["t"] * 14.0)
		var w: float = p["text"].length() * 16.0
		actors.draw_string(font, at + Vector2(-w * 0.5, 6), p["text"],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.4, 1.0, 1.0))


func _text(pos: Vector2, text: String, size: int, color: Color) -> void:
	hud.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _text_centred(y: float, text: String, size: int, color: Color,
		x0: float = 0.0, width: float = SCREEN.x) -> void:
	hud.draw_string(font, Vector2(x0, y), text, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)


func _draw_hud() -> void:
	# Hide whatever slides out of the maze through the side tunnel.
	var maze_w: float = maze.width * TILE
	hud.draw_rect(Rect2(0, 0, ORIGIN.x - 14, SCREEN.y), Color.BLACK)
	hud.draw_rect(Rect2(ORIGIN.x + maze_w + 14, 0, SCREEN.x, SCREEN.y), Color.BLACK)

	var lx := 24.0
	var grey := Color(0.75, 0.78, 0.9)
	_text(Vector2(lx, 70), "LEVEL %d" % hunt.level, 24, Color.WHITE)

	# Neon's lives as small cyan ghost icons.
	_text(Vector2(lx, 150), "NEON", 16, CYAN)
	for i in Rules.NEON_LIVES:
		var c := Vector2(lx + 16 + i * 44, 184)
		if i < rules.neon_lives:
			Painter.spirit(hud, c, 13.0, Vector2.ZERO, 0.0, CYAN, Painter.EYE_WHITE,
					Painter.PUPIL_DARK)
		else:
			hud.draw_rect(Rect2(c - Vector2(11, 11), Vector2(22, 22)), Color(0.1, 0.35, 0.4), false, 2.0)

	# The prey's lives as small yellow icons.
	_text(Vector2(lx, 262), HuntState.PREY_NAME, 16, YELLOW)
	for i in HuntState.PREY_LIVES:
		var c := Vector2(lx + 16 + i * 44, 296)
		if i < hunt.lives:
			Painter.critter(hud, c, 13.0, Vector2.ZERO, 0.0, 0.0, YELLOW,
					Painter.EYE_WHITE, Painter.PUPIL_DARK)
		else:
			hud.draw_rect(Rect2(c - Vector2(11, 11), Vector2(22, 22)), Color(0.35, 0.3, 0.1), false, 2.0)

	_text(Vector2(lx, 372), "PELLETS", 16, grey)
	_text(Vector2(lx, 400), "%d" % maze.pellets_left, 24, PELLET_COLOR)

	var rx := ORIGIN.x + maze_w + 32
	var rw := SCREEN.x - rx - 16
	_text(Vector2(rx, 600), "ARROWS / WASD", 16, grey)
	_text(Vector2(rx, 626), "MOVE", 16, grey)
	_text(Vector2(rx, 664), "P / ESC  PAUSE", 16, grey)
	if demo:
		_text(Vector2(rx, 70), "DEMO", 16, Color(0.6, 0.6, 0.7))

	# Banners over the maze.
	var mid_x := ORIGIN.x
	if mode == Mode.CLEAR:
		_banner(["LEVEL CLEAR"], CYAN, mid_x, maze_w)
	elif mode == Mode.OVER:
		_banner(["GAME OVER", "PAC-MAN KEEPS YOUR BODY", "PRESS ENTER"],
				Color(1.0, 0.35, 0.35), mid_x, maze_w)
	elif paused and hosted:
		_banner(["PAUSED",
				("> " if pause_choice == 0 else "  ") + "Resume",
				("> " if pause_choice == 1 else "  ") + "Quit to title"],
				Color.WHITE, mid_x, maze_w)
	elif paused:
		_banner(["PAUSED"], Color.WHITE, mid_x, maze_w)


func _banner(lines: Array, color: Color, x0: float, width: float) -> void:
	var h := 60.0 + 44.0 * lines.size()
	var top := (SCREEN.y - h) * 0.5
	hud.draw_rect(Rect2(x0 - 14, top, width + 28, h), Color(0, 0, 0, 0.82))
	hud.draw_rect(Rect2(x0 - 14, top, width + 28, h), color, false, 2.0)
	for i in lines.size():
		var text: String = lines[i]
		var size := 48 if text == "GAME OVER" else (32 if text.length() <= 19 else 24)
		if i > 0:
			size = 16
		_text_centred(top + 62 + i * 46, text, size, color if i == 0 else Color.WHITE, x0, width)
