extends "res://scripts/game/machine.gd"
## Machine 3: Racing. Hosts the race core (racing_race.gd), reads the keyboard
## into its input dictionary and turns the race's outcome into the machine
## interface signals. Everything playable lives in scripts/logic; this node
## only draws and listens.
##
## The race starts the moment the machine does - no menu: Neon in the cyan
## car against seven AI cars - Pac-Man and six plug cars, their ranks dealt
## afresh for every race - three laps of the town circuit. Pac-Man jumps the
## start: he drives off at once while the rest of the field waits out a
## countdown of 3, 2, 1 in big print (racing_race.gd, START_DELAY), then GO!,
## with "PAC-MAN JUMPED THE START!" under it until shortly after. The
## first car of the eight over the line ends it: Neon's means `won`, any other
## `lost`. Escape leaves at once (`quit_to_arcade`). Exactly one of the three
## ever goes out.
##
## The look is painted by racing_art.gd over the town circuit of
## racing_track.gd: the view follows Neon's car, the strip on top shows lap,
## place among the eight and time, with the track map on one side and the
## standings board (every car's place, and each AI car's rank) on the other.
##
## The race also sounds: an engine loop that rides Neon's speed and throttle,
## and a short tire squeal when his car slides through a turn at speed - all
## made from numbers by procedural_audio.gd, no audio files. Every race sound
## stops the moment the machine ends or leaves the tree.
##
## The same slide that squeals also leaves a faint tire mark behind his rear
## wheels: a thin dark trail along the road he has just slid over, fading out
## within half a second. Only Neon's car marks the road, and never more than
## SKID_MARK_MAX pieces of trail at once.
##
## The race clock runs in fixed ticks of FIXED_DT whatever the frame rate, so
## the same keys at the same ticks always give the same race.
##
## Context (see machine.gd): with `demo` the player car drives itself, so the
## race runs to its end with nobody at the keys - like the other machines'
## demos. The shortcut is closed: a Stage 5a `shortcut_lap` in the context is
## ignored.
##
## Run this scene by itself and it races right away:
##   godot --path . res://scenes/machines/machine_3.tscn -- --racing-demo
## `--racing-demo` lets every car drive itself to the finish; Stage 5a's
## `--racing-demo-shortcut` is kept as the very same demo, so old command
## lines still run - no car takes the closed shortcut. The machine prints the
## field with its ranks, each lap and how the race ended, then closes - no
## keys needed. `--step=N` moves the race N ticks a frame (a quick tour for a
## short movie). `--racing-seed=N` deals the AI ranks from seed N, so the very
## same race - field, places, every frame - comes back run after run (a
## preview to look at, or to compare). Without a demo flag the scene is
## simply the race, to be driven. Inside the game these flags do nothing: the
## app never puts a machine on the root.

const Race = preload("res://scripts/logic/racing_race.gd")
const Art = preload("res://scripts/game/racing_art.gd")
const Registry = preload("res://scripts/logic/machine_registry.gd")
const Sound = preload("res://scripts/game/procedural_audio.gd")

const FIXED_DT := 1.0 / 60.0        ## one tick of the race clock
const MAX_FRAME := 0.1              ## a frame never counts for more than this
const LOOK_AHEAD := 90.0            ## the view leads Neon's car by this much
const MACHINE_INDEX := 2            ## this machine's place in the registry

## The sound of the race: an engine loop that rides Neon's speed and throttle,
## and a short tire squeal when his car slides through a turn at speed. All of
## it is made from numbers (procedural_audio.gd) - no audio files.
const SKID_SPEED := 240.0           ## forward speed from which a slide squeals
const SKID_SLIDE := 45.0            ## sideways speed that counts as sliding
const SKID_GAP := 0.7               ## shortest time between two squeals (s)
const ENGINE_IDLE_DB := -18.0       ## the engine's volume with the car standing
const ENGINE_TOP_DB := -6.0         ## ... at full speed, throttle down
const SKID_MARK_LIFE := 0.5         ## a tire mark fades out this long after it is laid (s)
const SKID_MARK_MAX := 40           ## most pieces of tire mark on the road at once
const QUIT_WAIT_MAX := 2.0          ## closing: longest the exit waits on the audio server (s)

var race                            ## the running Race, or null before start
var art                             ## painted pictures (racing_art.gd), made in _ready
var done := false                   ## one of the three signals has gone out
var anim_t := 0.0                   ## a clock for the art's own small motions
## Which keys are held: a Callable(keycode) -> bool. The real keyboard, unless
## a test puts its own key table here.
var keys_down: Callable = Input.is_physical_key_pressed

var standalone := false             ## true: this scene is running by itself
var ticks_per_frame := 1            ## --step=N, standalone only
var rank_seed := -1                 ## --racing-seed=N, standalone only (-1: a fresh deal each start)

var engine_player                   ## the looping engine note (made in _on_start)
var skid_player                     ## the tire squeal (made in _on_start)
var engine_audible := false         ## true while the race's sounds are on
var skid_played := 0                ## how many squeals a race has brought out
## The tire marks on the road, oldest first: one piece per tick Neon's car slid,
## {from, from_heading, to, heading, time} - where the car was before and after
## that tick, and the race time it was laid.
var skid_marks := []
var skid_marks_drawn := 0           ## how many of them the last frame painted

var _pending := 0.0                 ## frame time not yet turned into ticks
var _told := []                     ## per car: the laps already printed
var _skid_next := 0.0               ## race time before which no new squeal starts
var _fading := []                   ## weak holds on the voices the last stop let go


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST      # crisp pixels
	art = Art.new()
	# Only as the scene run by itself: the app never puts a machine on the root.
	if get_parent() == get_tree().root:
		standalone = true
		var args := OS.get_cmdline_user_args()
		var opt := demo_options(args)
		for a in args:
			if String(a).begins_with("--step="):
				ticks_per_frame = maxi(1, int(String(a).trim_prefix("--step=")))
		rank_seed = seed_option(args)
		print("[racing] start: %s%s" % ["demo" if opt["demo"] else "keys",
				"" if rank_seed < 0 else ", seed %d" % rank_seed])
		start(Registry.context(MACHINE_INDEX, opt["demo"]))
		print("[racing] field: %s" % ", ".join(field_names()))


## What the standalone flags ask for: {demo}. `--racing-demo` lets the race
## drive itself; Stage 5a's `--racing-demo-shortcut` means just the same now -
## the shortcut is closed to every car.
static func demo_options(args: Array) -> Dictionary:
	return {"demo": args.has("--racing-demo") or args.has("--racing-demo-shortcut")}


## The seed `--racing-seed=N` asks the AI ranks to be dealt from (N >= 0), or
## -1 without one: then each start deals afresh, as in the game.
static func seed_option(args: Array) -> int:
	for a in args:
		if String(a).begins_with("--racing-seed="):
			var n := String(a).trim_prefix("--racing-seed=")
			if n.is_valid_int() and int(n) >= 0:
				return int(n)
	return -1


func _on_start() -> void:
	var rng: RandomNumberGenerator = null
	if rank_seed >= 0:
		rng = RandomNumberGenerator.new()
		rng.seed = rank_seed
	race = Race.new(bool(context.get("demo", false)), rng)
	done = false
	anim_t = 0.0
	_pending = 0.0
	_told = []
	_told.resize(race.cars.size())
	_told.fill(0)
	skid_marks = []
	_start_audio()
	queue_redraw()


## The race's sounds: the engine loop starts with every start and the squeal
## player stands ready. Outside the tree (a test) both exist but stay silent -
## only inside does anything actually play.
func _start_audio() -> void:
	if engine_player == null:
		engine_player = AudioStreamPlayer.new()
		engine_player.stream = Sound.engine_loop()
		add_child(engine_player)
	if skid_player == null:
		skid_player = AudioStreamPlayer.new()
		skid_player.stream = Sound.skid()
		add_child(skid_player)
	engine_audible = true
	skid_played = 0
	_skid_next = 0.0
	var idle: Dictionary = engine_audio_for(0.0, false)
	engine_player.pitch_scale = idle["pitch_scale"]
	engine_player.volume_db = idle["volume_db"]
	if engine_player.is_inside_tree():
		engine_player.play()


## How the engine sounds at `speed` px/s with (`throttle`) or without the
## throttle down: pitch and volume rise together, always staying under the mix.
static func engine_audio_for(speed: float, throttle: bool) -> Dictionary:
	var u := clampf(speed / Race.MAX_SPEED, 0.0, 1.0)
	return {
		"pitch_scale": lerpf(0.85, 1.6, u),
		"volume_db": lerpf(ENGINE_IDLE_DB, ENGINE_TOP_DB, u) + (2.0 if throttle else -4.0),
	}


## Every race sound off: the machine is over, or leaves the tree with it. The
## voices just stopped are kept in `_fading` as weak holds only, so a closing
## standalone run can tell when the audio server has let go of them. Players
## already out of the tree count too: at a process close the children leave
## before this machine's `_exit_tree` runs, and their voices stay in the audio
## server's hands until its mixer has processed the stop.
func _stop_audio() -> void:
	engine_audible = false
	_fading = []
	for player in [engine_player, skid_player]:
		if player != null:
			if player.has_stream_playback():
				_fading.append(weakref(player.get_stream_playback()))
			player.stop()


## True while the audio server still holds a voice the last stop let go of.
func audio_fading() -> bool:
	for voice in _fading:
		if voice.get_ref() != null:
			return true
	return false


## Standalone only: close the process once the stopped voices are gone. The
## audio server frees a stopped voice a few mixes later; quitting before that
## leaves the stream and its playback in its hands at exit, where Godot reports
## them as leaked. The cap keeps a stalled audio driver from holding the exit.
func _quit_when_silent() -> void:
	var deadline := Time.get_ticks_msec() + int(QUIT_WAIT_MAX * 1000.0)
	while audio_fading() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	get_tree().quit(0)


## Leaving the tree stops every race sound. When it is the whole process that
## is closing (nothing of ours queued for deletion), the exit also waits until
## the mixer has played each stopped voice's last fade-out buffer: a voice
## still waiting for that when ObjectDB cleans up leaves Godot reporting its
## stream and playback as leaked. The sign is the voice's position moving past
## where it stopped (as in game.gd) - not `audio_fading()`, whose weak holds
## the audio server only lets go of between frames, and no frame comes while
## the exit blocks. That takes a mix or so; the cap keeps a stalled audio
## driver from holding the exit.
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


## The field as the log prints it, grid order: "NEON", then each AI car with
## the rank it was dealt for this race ("PAC-MAN HARD", ...).
func field_names() -> Array:
	var names := []
	for car in race.cars:
		names.append(car["name"] if car["rank"] < 0
				else "%s %s" % [car["name"], Race.RANKS[car["rank"]]["name"]])
	return names


func _process(delta: float) -> void:
	if done or race == null:
		return
	var ticks := ticks_per_frame
	if not standalone:
		# Whole ticks only; what is left of the frame waits for the next one.
		_pending += clampf(delta, 0.0, MAX_FRAME)
		ticks = int(floor(_pending / FIXED_DT + 0.0001))
		_pending = maxf(0.0, _pending - ticks * FIXED_DT)
	if not race.demo:
		var input := read_keys(keys_down)
		race.set_player_input(input)
		_update_audio(bool(input["throttle"]))
	else:
		_update_audio(true)
	for i in ticks:
		var neon: Dictionary = race.cars[Race.PLAYER]
		var from: Vector2 = neon["pos"]
		var from_heading: Vector2 = neon["heading"]
		race.step(FIXED_DT)
		anim_t += FIXED_DT
		if sliding(neon):
			add_skid_mark(from, from_heading, neon["pos"], neon["heading"])
		_expire_skid_marks()
		if standalone:
			_tell()
	match race.outcome:
		Race.OUTCOME_PLAYER_WON:
			_finish(won)
		Race.OUTCOME_RIVAL_WON:
			_finish(lost)
	queue_redraw()


## The keys of the circuit: W/Up throttle, S/Down brake (and reverse once
## nearly stopped), A/Left and D/Right to steer. `is_down` answers for one
## keycode - the keyboard in the game, a key table in a test.
static func read_keys(is_down: Callable) -> Dictionary:
	return {
		"throttle": is_down.call(KEY_W) or is_down.call(KEY_UP),
		"brake": is_down.call(KEY_S) or is_down.call(KEY_DOWN),
		"left": is_down.call(KEY_A) or is_down.call(KEY_LEFT),
		"right": is_down.call(KEY_D) or is_down.call(KEY_RIGHT),
	}


## The sound of one frame: the engine's note rides Neon's speed and throttle,
## and a real slide through a turn at speed brings out a short squeal - once
## per corner with a gap before the next, never restarted every frame.
func _update_audio(throttle: bool) -> void:
	if not engine_audible or race == null:
		return
	var car: Dictionary = race.cars[Race.PLAYER]
	var sound: Dictionary = engine_audio_for(car["vel"].length(), throttle)
	engine_player.pitch_scale = sound["pitch_scale"]
	engine_player.volume_db = sound["volume_db"]
	if sliding(car) and race.time >= _skid_next:
		_skid_next = race.time + SKID_GAP
		skid_played += 1
		if skid_player.is_inside_tree():
			skid_player.play()


## True while `car` really slides: fast along its nose and sliding sideways
## too. The squeal and the tire marks both answer to just this.
static func sliding(car: Dictionary) -> bool:
	var forward: float = car["vel"].dot(car["heading"])
	var slide: float = (car["vel"] - car["heading"] * forward).length()
	return absf(forward) > SKID_SPEED and slide > SKID_SLIDE


## Lays one piece of tire mark: the car went from `from` to `to` this tick
## while sliding. The oldest piece gives way once SKID_MARK_MAX are down.
func add_skid_mark(from: Vector2, from_heading: Vector2, to: Vector2, heading: Vector2) -> void:
	skid_marks.append({"from": from, "from_heading": from_heading, "to": to, "heading": heading,
			"time": race.time})
	while skid_marks.size() > SKID_MARK_MAX:
		skid_marks.pop_front()


## Lifts the tire marks older than SKID_MARK_LIFE off the road.
func _expire_skid_marks() -> void:
	while not skid_marks.is_empty() and race.time - skid_marks[0]["time"] >= SKID_MARK_LIFE:
		skid_marks.pop_front()


## Escape leaves the machine at once - once, like every other ending.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_ESCAPE:
		_finish(quit_to_arcade)


## Ends the machine: exactly one of won/lost/quit_to_arcade ever fires. Run by
## itself the scene also says how it ended and closes; in the game the app
## decides what comes after the signal.
func _finish(sig: Signal) -> void:
	if done:
		return
	done = true
	_stop_audio()
	sig.emit()
	if standalone:
		var first: String = race.cars[race.winner]["name"] if race != null and race.winner >= 0 else "-"
		print("[racing] %s at %.1f s (first: %s)" % [sig.get_name(), race.time if race != null else 0.0,
				first])
		_quit_when_silent()


## Standalone only: print each car's laps once, as the race counts them.
func _tell() -> void:
	for i in race.cars.size():
		var car: Dictionary = race.cars[i]
		if car["lap"] > _told[i]:
			_told[i] = car["lap"]
			print("[racing] %s finished lap %d/%d at %.1f s" % [car["name"], car["lap"],
					Race.LAPS, race.time])


# ---------------------------------------------------------------------- draw

## The town from just ahead of Neon's car: ground and props, the hazards on
## the road, the fading tire marks of his last slide, the AI field and then
## Neon's car on top of it all, then the strip with the track map and the
## standings board, and over everything the countdown at the start.
func _draw() -> void:
	if race == null or art == null:
		return
	art.draw_world(self, camera())
	art.draw_hazards(self, camera(), anim_t)
	skid_marks_drawn = art.draw_skid_marks(self, camera(), skid_marks, race.time, SKID_MARK_LIFE)
	for car in drawn_cars():
		art.draw_car(self, camera(), car["pos"], car["heading"], car["variant"], anim_t)
	art.draw_hud(self, race.hud_info(), race.art_cars(), race.board())
	art.draw_start(self, race.start_phase())


## The cars in the order they are painted: the seven AI cars in car order,
## then Neon's, so his lies on top.
func drawn_cars() -> Array:
	var order := []
	for i in race.cars.size():
		if i != Race.PLAYER:
			order.append(race.cars[i])
	order.append(race.cars[Race.PLAYER])
	return order


## The view's top-left corner in the world: it follows Neon's car, a little
## ahead of his nose.
func camera() -> Vector2:
	var neon: Dictionary = race.cars[Race.PLAYER]
	return Art.camera_for(neon["pos"] + neon["heading"].normalized() * LOOK_AHEAD)
