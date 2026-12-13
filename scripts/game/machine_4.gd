extends "res://scripts/game/machine.gd"
## Machine 4: SPACE - Asteroid Run. Hosts the run (space_run.gd), reads the
## keyboard into its input dictionary, draws it all with space_art.gd and
## turns the run's outcome into the machine interface signals. Everything
## playable lives in scripts/logic; this node only draws, sounds and listens.
##
## Neon flies up machine 1's maze laid on its back - two sections, one
## checkpoint at their seam - after Pac-Man, who flees ahead near the top of
## the view. Arrows or WASD fly eight ways, holding Space fires; Escape
## leaves at once (`quit_to_arcade`). Catching Pac-Man is `won`; losing all
## three ships, or letting him get away, is `lost`. Exactly one of the three
## ever goes out.
##
## The view follows Neon, who stays in the lower part of it (NEON_SCREEN_Y),
## so the course scrolls down as he climbs. The run clock runs in fixed ticks
## of FIXED_DT whatever the frame rate.
##
## It also sounds, all made from numbers by procedural_audio.gd: a low
## cruising drone that rises in pitch as the gap closes, a crunch whenever a
## cracked rock breaks and a heartbeat in the capture that beats faster as it
## goes. Every sound stops when the machine ends or leaves the tree.
##
## Context (see machine.gd): with `demo` the demo pilot (space_pilot.gd)
## flies, pressing the same keys a player has.
##
## Run this scene by itself and it plays right away:
##   godot --path . res://scenes/machines/machine_4.tscn -- --space-demo
## `--space-demo` lets the pilot fly the run to its end; `--space-escape` is the
## same demo with Pac-Man starting ESCAPE_GAP ahead, too far to catch, so it
## shows the escape and the loss. `--space-seed=N` deals the course from seed
## N (the same run, frame for frame, every time); `--step=N` runs N ticks a
## frame (a quick tour for a short movie). It prints how the run went, then
## closes. Without a demo flag the scene is simply the run, to be flown.
## Inside the game these flags do nothing: the app never puts a machine on
## the root.

const Run = preload("res://scripts/logic/space_run.gd")
const Pilot = preload("res://scripts/logic/space_pilot.gd")
const Art = preload("res://scripts/game/space_art.gd")
const Registry = preload("res://scripts/logic/machine_registry.gd")
const Sound = preload("res://scripts/game/procedural_audio.gd")

const FIXED_DT := 1.0 / 60.0        ## one tick of the run clock
const MAX_FRAME := 0.1              ## a frame never counts for more than this
const MACHINE_INDEX := 3            ## this machine's place in the registry
const NEON_SCREEN_Y := 520.0        ## Neon's height on the screen: the lower part
const ORIGIN_X := 80.0              ## the course's left edge on the screen (centred)
const ESCAPE_GAP := 1600.0          ## --space-escape: Pac-Man's lead at the start
const BLINK_FPS := 12.0             ## Neon blinks this fast while nothing can touch him
const QUIT_WAIT_MAX := 2.0          ## closing: longest the exit waits on the audio server (s)

## The sound: the drone's pitch runs from DRONE_PITCH_FAR (gap DRONE_FAR or
## more) to DRONE_PITCH_NEAR (gap closed); in the capture the heartbeat runs
## from HEART_SLOW to HEART_FAST seconds between beats.
const DRONE_FAR := 600.0
const DRONE_PITCH_FAR := 0.8
const DRONE_PITCH_NEAR := 1.4
const DRONE_DB := -16.0
const HEART_SLOW := 0.8
const HEART_FAST := 0.36
const HEART_RAMP := 6.0             ## seconds of capture to reach the fastest beat

var run                             ## the running SpaceRun, or null before start
var pilot                           ## the demo pilot while a demo runs, else null
var done := false                   ## one of the three signals has gone out
var anim_t := 0.0                   ## the clock for the art's own small motions
## Which keys are held: a Callable(keycode) -> bool. The real keyboard, unless
## a test puts its own key table here.
var keys_down: Callable = Input.is_physical_key_pressed

var standalone := false             ## true: this scene is running by itself
var ticks_per_frame := 1            ## --step=N, standalone only
var run_seed := -1                  ## --space-seed=N (-1: a fresh deal each start)
var escape_demo := false            ## --space-escape, standalone only

var drone_player                    ## the looping drone (made in _on_start)
var crunch_player                   ## the rock crunch
var heart_player                    ## the capture's heartbeat
var audio_on := false               ## true while the run's sounds are on
var crunches_played := 0
var heartbeats_played := 0

var _pending := 0.0                 ## frame time not yet turned into ticks
var _heart_next := 0.0              ## capture time of the next heartbeat
var _fading := []                   ## weak holds on the voices the last stop let go


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST      # crisp pixels
	# Only as the scene run by itself: the app never puts a machine on the root.
	if get_parent() == get_tree().root:
		standalone = true
		var args := OS.get_cmdline_user_args()
		var opt := demo_options(args)
		ticks_per_frame = step_option(args)
		run_seed = seed_option(args)
		escape_demo = opt["escape"]
		if run_seed < 0 and opt["demo"]:
			run_seed = 1                # a demo always flies a known course
		print("[space] start: %s%s" % ["escape demo" if escape_demo else ("demo" if opt["demo"] else "keys"),
				"" if run_seed < 0 else ", seed %d" % run_seed])
		start(Registry.context(MACHINE_INDEX, opt["demo"]))


## What the standalone flags ask for: {demo, escape}. `--space-demo` lets the
## pilot fly; `--space-escape` is that demo with Pac-Man out of reach.
static func demo_options(args: Array) -> Dictionary:
	var escape := args.has("--space-escape")
	return {"demo": args.has("--space-demo") or escape, "escape": escape}


## The seed `--space-seed=N` asks for (N >= 0), or -1 without one.
static func seed_option(args: Array) -> int:
	for a in args:
		if String(a).begins_with("--space-seed="):
			var n := String(a).trim_prefix("--space-seed=")
			if n.is_valid_int() and int(n) >= 0:
				return int(n)
	return -1


## The ticks a frame `--step=N` asks for (N >= 1), or 1.
static func step_option(args: Array) -> int:
	for a in args:
		if String(a).begins_with("--step="):
			var n := String(a).trim_prefix("--step=")
			if n.is_valid_int() and int(n) >= 1:
				return int(n)
	return 1


func _on_start() -> void:
	var course := run_seed
	if course < 0:
		course = randi() % 1000000
	run = Run.standard(course, {"gap_start": ESCAPE_GAP} if escape_demo else {})
	pilot = Pilot.new(run) if bool(context.get("demo", false)) else null
	if pilot != null:
		pilot.dt = FIXED_DT
	done = false
	anim_t = 0.0
	_pending = 0.0
	_start_audio()
	queue_redraw()


# --------------------------------------------------------------------- sound

## The run's sounds: the drone starts with every start, the crunch and the
## heartbeat stand ready. Outside the tree (a test) they exist but stay
## silent - only inside does anything actually play.
func _start_audio() -> void:
	if drone_player == null:
		drone_player = AudioStreamPlayer.new()
		drone_player.stream = Sound.space_drone()
		add_child(drone_player)
	if crunch_player == null:
		crunch_player = AudioStreamPlayer.new()
		crunch_player.stream = Sound.rock_crunch()
		crunch_player.volume_db = -6.0
		add_child(crunch_player)
	if heart_player == null:
		heart_player = AudioStreamPlayer.new()
		heart_player.stream = Sound.heartbeat()
		heart_player.volume_db = -4.0
		add_child(heart_player)
	audio_on = true
	crunches_played = 0
	heartbeats_played = 0
	_heart_next = 0.0
	var sound := drone_audio_for(run.gap, run.capture)
	drone_player.pitch_scale = sound["pitch_scale"]
	drone_player.volume_db = sound["volume_db"]
	if drone_player.is_inside_tree():
		drone_player.play()


## How the drone sounds with Pac-Man `gap` ahead: the closer, the higher.
static func drone_audio_for(gap: float, capture: bool) -> Dictionary:
	var near := 1.0 if capture else 1.0 - clampf(gap / DRONE_FAR, 0.0, 1.0)
	return {"pitch_scale": lerpf(DRONE_PITCH_FAR, DRONE_PITCH_NEAR, near), "volume_db": DRONE_DB}


## Seconds between two heartbeats `capture_time` into the capture: faster
## and faster until HEART_RAMP, then as fast as it goes.
static func heartbeat_interval(capture_time: float) -> float:
	return lerpf(HEART_SLOW, HEART_FAST, clampf(capture_time / HEART_RAMP, 0.0, 1.0))


func _update_audio() -> void:
	if not audio_on or run == null:
		return
	var sound := drone_audio_for(run.gap, run.capture)
	drone_player.pitch_scale = sound["pitch_scale"]
	if run.capture and run.capture_time >= _heart_next:
		_heart_next = run.capture_time + heartbeat_interval(run.capture_time)
		heartbeats_played += 1
		if heart_player.is_inside_tree():
			heart_player.play()


func _crunch() -> void:
	if not audio_on:
		return
	crunches_played += 1
	if crunch_player.is_inside_tree():
		crunch_player.play()


## Every sound off: the machine is over, or leaves the tree with it. The
## voices just stopped are kept in `_fading` as weak holds only, so a closing
## standalone run can tell when the audio server has let go of them. Players
## already out of the tree count too: at a process close the children leave
## before this machine's `_exit_tree` runs, and their voices stay in the audio
## server's hands until its mixer has processed the stop (see machine_3.gd).
func _stop_audio() -> void:
	audio_on = false
	_fading = []
	for player in [drone_player, crunch_player, heart_player]:
		if player != null:
			if player.has_stream_playback():
				_fading.append(weakref(player.get_stream_playback()))
			player.stop()


## True while any of the run's sounds is still playing.
func audio_playing() -> bool:
	for player in [drone_player, crunch_player, heart_player]:
		if player != null and player.playing:
			return true
	return false


## True while the audio server still holds a voice the last stop let go of.
func audio_fading() -> bool:
	for voice in _fading:
		if voice.get_ref() != null:
			return true
	return false


## Standalone only: close the process once the stopped voices are gone (see
## machine_3.gd: quitting before that reports them as leaked at exit).
func _quit_when_silent() -> void:
	var deadline := Time.get_ticks_msec() + int(QUIT_WAIT_MAX * 1000.0)
	while audio_fading() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	get_tree().quit(0)


## Leaving the tree stops every run sound. When it is the whole process that
## is closing (nothing of ours queued for deletion), the exit also waits until
## the mixer has played each stopped voice's last fade-out buffer - its
## position moves past where it stopped - so ObjectDB never finds one still
## waiting for its mixer at cleanup, the leak machine 3 showed (see
## machine_3.gd for why the weak holds cannot be the sign here). The cap
## keeps a stalled audio driver from holding the exit.
func _exit_tree() -> void:
	var stopped := []   ## [voice, its position when stopped]
	# The mixer stays out while the stop and its snapshot are taken: a mix in
	# between could turn the pause a leaving player asked for back over the
	# stop, and that voice would never be mixed - or freed - again. Unlocked
	# before the wait, which needs the mixer.
	AudioServer.lock()
	_stop_audio()
	if not _freed_by_game():
		for ref in _fading:
			var voice = ref.get_ref()
			if voice != null and voice.is_playing():
				stopped.append([voice, voice.get_playback_position()])
	AudioServer.unlock()
	var deadline := Time.get_ticks_msec() + int(QUIT_WAIT_MAX * 1000.0)
	while Time.get_ticks_msec() < deadline and stopped.any(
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


# ---------------------------------------------------------------------- play

func _process(delta: float) -> void:
	if done or run == null:
		return
	var ticks := ticks_per_frame
	if not standalone:
		# Whole ticks only; what is left of the frame waits for the next one.
		_pending += clampf(delta, 0.0, MAX_FRAME)
		ticks = int(floor(_pending / FIXED_DT + 0.0001))
		_pending = maxf(0.0, _pending - ticks * FIXED_DT)
	var held := {} if pilot != null else read_keys(keys_down)
	for i in ticks:
		var input: Dictionary = pilot.input() if pilot != null else held
		for e in run.step(FIXED_DT, input):
			_on_event(e)
		anim_t += FIXED_DT
		if run.outcome != Run.Outcome.PLAYING:
			break
	_update_audio()
	match run.outcome:
		Run.Outcome.WON:
			_finish(won)
		Run.Outcome.LOST:
			_finish(lost)
	queue_redraw()


## The keys of the run: arrows or WASD fly eight ways, Space fires. `is_down`
## answers for one keycode - the keyboard in the game, a key table in a test.
static func read_keys(is_down: Callable) -> Dictionary:
	return {
		"left": is_down.call(KEY_A) or is_down.call(KEY_LEFT),
		"right": is_down.call(KEY_D) or is_down.call(KEY_RIGHT),
		"up": is_down.call(KEY_W) or is_down.call(KEY_UP),
		"down": is_down.call(KEY_S) or is_down.call(KEY_DOWN),
		"fire": is_down.call(KEY_SPACE),
	}


func _on_event(e: String) -> void:
	if e == "rock_broken":
		_crunch()
	if not standalone:
		return
	match e:
		"checkpoint":
			print("[space] checkpoint at %.1f s" % run.time)
		"capture":
			print("[space] capture at %.1f s (sector %d)" % [run.time, run.sector()])
		"pac_hit":
			print("[space] Pac-Man hit %d/%d at %.1f s" % [run.pac_hits, Run.PAC_HITS, run.time])
		"hit":
			print("[space] ship hit at %.1f s, %d left" % [run.time, run.lives])
		"escaped":
			print("[space] Pac-Man escaped at %.1f s with a gap of %d" % [run.time, int(ceil(run.gap))])


## Escape leaves the machine at once - once, like every other ending.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_ESCAPE:
		_finish(quit_to_arcade)


## Ends the machine: exactly one of won/lost/quit_to_arcade ever fires. Run by
## itself the scene also says how it ended and closes.
func _finish(sig: Signal) -> void:
	if done:
		return
	done = true
	_stop_audio()
	sig.emit()
	if standalone:
		if run != null:
			print("[space] %s at %.1f s: lives %d, checkpoint %s, capture %s, Pac-Man hits %d/%d, rocks broken %d, gap %d" % [
					sig.get_name(), run.time, run.lives, "reached" if run.checkpoint_reached else "missed",
					"yes" if run.capture else "no", run.pac_hits, Run.PAC_HITS, run.rocks_broken(),
					int(ceil(run.gap))])
		else:
			print("[space] %s" % sig.get_name())
		_quit_when_silent()


# ---------------------------------------------------------------------- draw

## The world's top edge on the screen: Neon stays at NEON_SCREEN_Y.
func camera_y() -> float:
	return round(run.neon["pos"].y - NEON_SCREEN_Y)


## A world point on the screen.
func to_screen(world: Vector2) -> Vector2:
	return world + Vector2(ORIGIN_X, -camera_y())


## The asteroid tiles that show, [{rect, cracked, hp, salt}], in drawing order.
func visible_rocks() -> Array:
	var out := []
	var cam := camera_y()
	var top := maxi(0, int(floor(cam / Run.TILE)))
	var bottom := mini(run.height_tiles - 1, int(floor((cam + Art.SCREEN.y) / Run.TILE)))
	for ty in range(top, bottom + 1):
		for tx in run.width_tiles:
			if not run.solid(tx, ty):
				continue
			var at := to_screen(Vector2(tx * Run.TILE, ty * Run.TILE))
			out.append({"rect": Rect2(at, Vector2(Run.TILE, Run.TILE)), "cracked": run.is_rock(tx, ty),
					"hp": run.rock_hp(tx, ty), "salt": ty * run.width_tiles + tx})
	return out


## The sky, the asteroids, the seam's line, what Pac-Man dropped, the shots,
## Pac-Man, Neon on top (blinking while nothing can touch him), the HUD.
func _draw() -> void:
	if run == null:
		return
	var cam := camera_y()
	Art.draw_background(self, cam, anim_t)
	for rock in visible_rocks():
		Art.draw_asteroid(self, rock["rect"], rock["cracked"], rock["hp"], anim_t, rock["salt"])
	if not run.checkpoint_reached:
		var y: float = to_screen(Vector2(0.0, run.checkpoint_y)).y
		for tx in Run.SEAM_DOORS:
			var x: float = to_screen(Vector2(tx * Run.TILE, 0.0)).x
			draw_rect(Rect2(x + 4.0, y - 2.0, Run.TILE - 8.0, 4.0), Color(1, 1, 1, 0.35 + 0.2 * sin(anim_t * 4.0)))
	for p in run.pellets:
		Art.draw_pellet(self, to_screen(p["pos"]), anim_t)
		if p["big"]:                # a large one: the same star, with three more round it
			for o in [Vector2(-7, -5), Vector2(7, -5), Vector2(0, 7)]:
				Art.draw_pellet(self, to_screen(p["pos"]) + o, anim_t + 0.7)
	for h in run.hazards:
		Art.draw_hazard(self, to_screen(h["pos"]), h["kind"], anim_t)
	for b in run.bullets:
		Art.draw_bullet(self, to_screen(b["pos"]), true)
	Art.draw_pacman(self, to_screen(run.pac["pos"]), anim_t)
	if not run.invulnerable() or int(anim_t * BLINK_FPS) % 2 == 1:
		var thrust := clampf(run.neon["vel"].length() / Run.SPEED, 0.15, 1.0)
		Art.draw_neon(self, to_screen(run.neon["pos"]), run.neon["heading"], thrust, anim_t)
	Art.draw_hud(self, run.hud_info())
