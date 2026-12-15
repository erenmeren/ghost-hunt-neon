extends "res://scripts/game/machine.gd"
## Machine 2: Mario. Hosts the platformer core (platform_run.gd), reads the
## keyboard into its input dictionary and turns the run's outcome into the
## machine interface signals. Everything playable lives in scripts/logic;
## this node only draws, listens and sounds.
##
## The look is stage 4b's: original chunky 16-bit pixel art, painted in code
## by platform_art.gd and drawn here over the unchanged levels. What this node
## keeps for itself (animation clock, facing, the squash and hurt poses, the
## shrink after-image and the throw flares) is for the eye only - the run
## never reads it.
##
## The sounds are stage 8B's: one short cue per event of the run - jump,
## stomp, fireball kill, hit and respawn, block bump and smash, pickup,
## fireball, Pac-Man's flame whooshing out and sizzling on Neon - all made from numbers by procedural_audio.gd, like every other
## machine's audio. Under them, quietly, one music loop per level theme
## (street, castle) runs from the start to the end of the machine; ending the
## machine or leaving the tree silences everything.
##
## Context (see machine.gd): with `demo` the levels clear themselves one
## after the other, like the placeholder machine wins by itself.
##
## Art preview: run this scene by itself with `-- --powerup-art-preview` and it
## loops a short staged moment that shows the power-up art (see the preview
## section). Inside the game the flag does nothing.
##
## Block-feature preview: run this scene by itself with `-- --block-feature-preview`
## for the fixed block-state movie of TASK.md - intact item block, spent item
## block after a bump, cracked brick before its smash and empty air after it -
## in either theme (`--theme=street|castle`) and, with `--out=DIR`, written out
## frame by frame as PNGs. Inside the game this flag does nothing either.

const PlatformRun = preload("res://scripts/logic/platform_run.gd")
const UiFont = preload("res://scripts/game/ui_font.gd")
const Art = preload("res://scripts/game/platform_art.gd")
const Registry = preload("res://scripts/logic/machine_registry.gd")
const Sound = preload("res://scripts/game/procedural_audio.gd")

const SCREEN := Vector2(1280, 720)
## Demo: how long one level takes when nobody plays.
const DEMO_LEVEL_TIME := 3.0

var font: Font
var run
var done := false
var demo := false
var demo_timer := 0.0

# For the eye only (see the draw section).
var art
var anim_t := 0.0
var facing := 1                 ## the way Neon looks: 1 right, -1 left
var squashed: Array = []        ## [{pos, dir, t}] stomped walkers, flat for a moment
var hurt := {}                  ## {pos, facing, t} Neon's hurt pose where he was struck
var pops: Array = []            ## [{tile, toward, kind, pos, t}] blocks that just let an item go
var boss_flash := 0.0           ## > 0: a fireball has just landed on the boss (for the eye)
var shrink := {}                ## {pos, size, facing, t} the grown Neon an absorbed hit just shrank
var fire_flashes: Array = []    ## [{pos, dir, t}] where a fireball just left Neon's hand
var dust: Array = []            ## [{pos, t}] puffs at Neon's feet (pos: level px, feet centre)
var bursts: Array = []          ## [{pos, kind, t}] walker kills: "stomp" or "fire" (pos: its centre)
var throw_pose := 0.0           ## > 0: the street thrower has just let a flame go (mouth wide)
var boss_breath := 0.0          ## > 0: the castle boss has just breathed a flame
var _layout := {}
var _layout_index := -1
var preview := false            ## the power-up art preview is running (never in the game)
var preview_frame := 0
var block_preview := false      ## the block-feature preview is running (never in the game)
var block_preview_theme := "street"
var block_preview_frame := 0
var _block_movie_out := ""      ## set only standalone with --out=: write each frame here
var _block_backdrop: Image      ## the demo stage's sky and ground, composited once

# The run's sounds (see the sound section).
var audio_on := false               ## true while the run's cues are armed
var cue_players := {}               ## cue name -> AudioStreamPlayer
var cues_played := 0                ## every cue the run asked for (tests count this)
var cue_counts := {}                ## cue name -> times that cue sounded

## Every event cue, by name; "pickup" reuses power_up() from procedural_audio.
const CUES := ["jump", "stomp", "zap", "hurt", "respawn", "bump", "brick", "pickup", "fireball",
		"whoosh", "sizzle"]
const CUE_GAP := 0.12               ## s of play between two rounds of one cue
## The level music's volume: well under the cues (their players sit at 0 dB).
const MUSIC_DB := -8.0
const QUIT_WAIT_MAX := 2.0          ## closing: longest the exit waits on the audio server (s)

var music_player: AudioStreamPlayer
var music_theme := ""               ## the theme whose loop is on ("" = no music)
## Each theme's loop, built once and kept for every later run (see music_stream).
static var _music_cache := {}

var _cue_clock := 0.0               ## seconds played, the clock the gaps use
var _cue_at := {}                   ## cue name -> when that cue last sounded
var _fading: Array = []             ## weak holds on voices just stopped (see machine_3.gd)


func _ready() -> void:
	font = UiFont.load_font()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST      # crisp pixels
	# Only as the scene run by itself: the app never puts a machine on the root.
	if get_parent() == get_tree().root:
		var args := OS.get_cmdline_user_args()
		if preview_requested(args):
			preview = true
			start(Registry.context(1, false))
		elif block_feature_preview_requested(args):
			block_preview = true
			block_preview_theme = _movie_arg(args, "--theme=", "street")
			if not Art.BLOCK_THEMES.has(block_preview_theme):
				block_preview_theme = "street"
			var out := _movie_arg(args, "--out=", "")
			if out != "" and not out.begins_with("/"):
				out = ProjectSettings.globalize_path("res://").path_join(out)
			_block_movie_out = out
			start(Registry.context(1, false))


func _on_start() -> void:
	run = PlatformRun.standard()
	demo = bool(context.get("demo", false))
	done = false
	demo_timer = 0.0
	anim_t = 0.0
	facing = 1
	squashed.clear()
	hurt = {}
	pops.clear()
	shrink = {}
	fire_flashes.clear()
	dust.clear()
	bursts.clear()
	throw_pose = 0.0
	boss_breath = 0.0
	preview_frame = 0
	block_preview_frame = 0
	if block_preview:
		_stage_block_preview()
	if not preview and not block_preview:     # the previews are for looking only
		_start_audio()
		if not demo:                           # demo mode stays silent, as before
			_play_music(Art.theme_of(run.level()))
	queue_redraw()


func _process(delta: float) -> void:
	if done or run == null:
		return
	var dt := PREVIEW_DT if preview or block_preview else minf(delta, 0.05)
	_age_poses(dt)
	if preview:
		_step_preview()
		queue_redraw()
		return
	if block_preview:
		_step_block_preview()
		queue_redraw()
		return
	if demo:
		demo_timer += dt
		if demo_timer >= DEMO_LEVEL_TIME:
			demo_timer = 0.0
			run.debug_advance()
	else:
		_play(dt, _read_input())
	match run.outcome:
		PlatformRun.Outcome.WON:
			_finish(won)
		PlatformRun.Outcome.LOST:
			_finish(lost)
	queue_redraw()


## One step of the run with `input`, and a look at what it did - for the eye,
## and a cue for each thing it did (see the sound section).
func _play(dt: float, input: Dictionary) -> void:
	var before := {"level": run.level_index, "pos": run.player["pos"],
			"size": run.player["size"], "on_ground": run.player["on_ground"],
			"vel": run.player["vel"],
			"alive": run.enemies.map(func(e: Dictionary) -> bool: return e["alive"]),
			"pickups": run.pickups.duplicate(), "projectiles": run.projectiles.duplicate()}
	_cue_clock += dt
	var events: Array = run.step(dt, input)
	if audio_on:
		_sound_events(events)
		for p in run.projectiles:                 # a fireball just left the hand
			if not before["projectiles"].has(p):
				_play_cue("fireball")
		if music_theme != "" and run.level_index != before["level"]:
			_play_music(Art.theme_of(run.level()))
	_note_poses(events, input, before)


## The keys of the platformer. Tests drive the logic directly instead.
func _read_input() -> Dictionary:
	return {
		"left": Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A),
		"right": Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D),
		"jump": Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W) \
				or Input.is_physical_key_pressed(KEY_SPACE),
		"fire": Input.is_physical_key_pressed(KEY_F),
	}


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if done or key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_ESCAPE:
		_finish(quit_to_arcade)
		get_viewport().set_input_as_handled()


## Ends the machine: exactly one of won/lost/quit_to_arcade ever fires. Every
## cue goes silent with it.
func _finish(sig: Signal) -> void:
	if done:
		return
	done = true
	_stop_audio()
	sig.emit()


# --------------------------------------------------------------------- sound

## The run's cues stand ready: one player per cue, every stream a short
## one-shot - no loop to wear out, nothing continuous. Outside the tree (a
## test) they exist but stay silent; only inside does anything play.
func _start_audio() -> void:
	if cue_players.is_empty():
		for cue in CUES:
			var player := AudioStreamPlayer.new()
			player.stream = cue_stream(cue)
			add_child(player)
			cue_players[cue] = player
	if music_player == null:
		music_player = AudioStreamPlayer.new()
		music_player.volume_db = MUSIC_DB
		add_child(music_player)
	audio_on = true
	cues_played = 0
	cue_counts = {}
	_cue_at = {}


## The one-shot sound of a named cue, all brief and silent at both ends.
static func cue_stream(cue: String) -> AudioStreamWAV:
	match cue:
		"jump": return Sound.jump()
		"stomp": return Sound.stomp()
		"zap": return Sound.zap()
		"hurt": return Sound.hurt()
		"respawn": return Sound.respawn()
		"bump": return Sound.bump()
		"brick": return Sound.brick_break()
		"pickup": return Sound.power_up()
		"fireball": return Sound.fireball()
		"whoosh": return Sound.flame_whoosh()
		"sizzle": return Sound.sizzle()
	return null


## The run's events become cues: one sound per event, never a stream of it.
func _sound_events(events: Array) -> void:
	for e in events:
		match e:
			"jumped": _play_cue("jump")
			"stomped": _play_cue("stomp")
			"zapped": _play_cue("zap")
			"hit", "fell", "lost": _play_cue("hurt")
			"respawn": _play_cue("respawn")
			"bumped": _play_cue("bump")
			"block_broken": _play_cue("brick")
			"level_up": _play_cue("pickup")
			"flame_thrown": _play_cue("whoosh")
			"flame_hit": _play_cue("sizzle")


## One cue, at most once per CUE_GAP of play: even a frame that lands on two
## walkers and a brick cannot stack the same sound into a roar. Counted
## always (tests), played only inside the tree - like machine_4.gd's cues.
func _play_cue(cue: String) -> void:
	if not audio_on or not cue_players.has(cue):
		return
	if _cue_clock - float(_cue_at.get(cue, -1e9)) < CUE_GAP:
		return
	_cue_at[cue] = _cue_clock
	cues_played += 1
	cue_counts[cue] = int(cue_counts.get(cue, 0)) + 1
	var player = cue_players[cue]
	if player.is_inside_tree():
		player.play()


## The level music for `theme`: its loop starts from the top, replacing any
## other; asking again for the one already on changes nothing. Outside the
## tree (a test) the stream is set but nothing plays.
func _play_music(theme: String) -> void:
	if not audio_on or music_player == null or theme == music_theme:
		return
	music_theme = theme
	music_player.stop()
	music_player.stream = music_stream(theme)
	if music_player.is_inside_tree():
		music_player.play()


## The loop of a level theme ("street" or "castle"), built on first use and
## cached: a run, its restarts and every later machine start share it.
static func music_stream(theme: String) -> AudioStreamWAV:
	if not _music_cache.has(theme):
		_music_cache[theme] = Sound.castle_music() if theme == "castle" else Sound.street_music()
	return _music_cache[theme]


## True while the level music is playing.
func music_playing() -> bool:
	return music_player != null and music_player.playing


## Every sound off: the machine is over, or leaves the tree with it. The
## voices just stopped are kept in `_fading` as weak holds only, so a closing
## run can find them to wait out (see machine_3.gd).
## Players already out of the tree count too: at a process close the children
## leave before this machine's `_exit_tree` runs, and their voices stay in the
## audio server's hands until its mixer has processed the stop.
func _stop_audio() -> void:
	audio_on = false
	music_theme = ""
	_fading = []
	var players: Array = cue_players.values()
	if music_player != null:
		players.append(music_player)
	for player in players:
		if player.has_stream_playback():
			_fading.append(weakref(player.get_stream_playback()))
		player.stop()


## True while any of the run's cues is still playing.
func audio_playing() -> bool:
	for player in cue_players.values():
		if player.playing:
			return true
	return false


## True while the audio server still holds a voice the last stop let go of.
func audio_fading() -> bool:
	for voice in _fading:
		if voice.get_ref() != null:
			return true
	return false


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


# -------------------------------------------------------------------- draw

## Everything below draws the run's current state with the pixel art of
## platform_art.gd. Level space is screen space but for the camera's x; all
## pictures land on whole pixels.

const TILE := PlatformRun.Level.TILE
const PX := Art.PX
const BACKGROUND := Color(0.05, 0.05, 0.1)
const NEON_COLOR := Color(0.25, 1.0, 1.0)      ## cyan = the player (Neon)
const HUD_COLOR := Color(0.8, 0.85, 0.95)
const HUD_BACK := Color(0.07, 0.05, 0.13, 0.94)
const HUD_HEIGHT := 52.0
const SQUASH_TIME := 0.45       ## how long a stomped walker stays on screen
const HURT_TIME := 0.7          ## how long Neon's hurt pose drifts up
const NEON_FOOT := 18           ## the art row under Neon's body / a walker's boots
const PLUG_FOOT := 15
const POP_TIME := 0.25          ## how long a block shows that it let its item go
const BOSS_FLASH_TIME := 0.3    ## how long the boss flares after a fireball hit
const SHRINK_TIME := 0.5        ## how long the grown after-image takes to shrink away
const FIRE_FLASH_TIME := 0.15   ## how long a throw flares at Neon's hand
const DUST_TIME := 0.3          ## how long a puff of dust lasts at Neon's feet
const LAND_SPEED := 300.0       ## px/s: a fall at least this fast raises dust on landing
const BURST_TIME := 0.5         ## how long a kill shows: burst, then its score floating away
const BURST_RAYS := 0.3         ## of which the burst's rays take this long
const THROWER_FPS := 5.0        ## the thrower's idle: chomp and cloud bob
const THROW_POSE_TIME := 0.3    ## how long the thrower gapes after letting a flame go
const BREATH_TIME := 0.35       ## how long the boss holds its fire-breath pose
const FLAME_FPS := 12.0         ## how fast Pac-Man's flames flicker
const SCORE_RISE := 28.0        ## px the score pop floats up over BURST_TIME
## While the grace after an absorbed hit lasts, Neon blinks between these.
const GRACE_BLINK := [1.0, 0.35]
## The cue in four steps: how far the hatch stands off the block (art pixels),
## how bright the panel flashes, and the item's fading after-image on its way
## out ([art pixels back towards the block, strength]; the item itself is
## where the run put it from the first frame).
const POP_LIFT := [2, 3, 2, 1]
const POP_FLASH := [1.0, 1.0, 0.6, 0.3]
const POP_GHOST := [[5, 0.45], [2, 0.3]]
const GLOW_BREATH := [0.65, 1.0]    ## a waiting pickup's halo, breathing once a second
const TURN_GHOST := 0.3         ## the star's last frame lingers this strong, briefly
## The power-up's mark on Neon himself: his collision box grows with the
## mushroom (`run.player["size"]`, drawn at `neon_scale()`), a flower leaves an
## ember light on him while it is held, and a starred one breathes with the
## star's own violet light.
const FIRE_TINT := Color(1.3, 1.08, 0.9)   ## the flower's ember light on him
const STAR_TINTS := [Color(1.3, 1.08, 1.45), Color.WHITE]   ## the star's pulse on him
## The HUD's power-up words: each carries its pickup's colour chip.
const STATUS_CHIP := 10.0       ## the chip's side, in screen pixels
## Frames a second of each pickup's own idle motion, and of the rivet's spin.
const PICKUP_FPS := {"mushroom": 3.0, "flower": 8.0, "star": 4.0}
const RIVET_FPS := 12.0

const SKY := [Color("2f7fe0"), Color("3f8fe6"), Color("55a2ee"), Color("6fb5f4"),
		Color("8ecbf8"), Color("b0defc")]
## Clouds: [x, y, picture, drift px/s] on a loop of CLOUD_LOOP pixels.
const CLOUDS := [[90.0, 84.0, 2, 9.0], [520.0, 150.0, 1, 6.0], [860.0, 70.0, 0, 12.0],
		[1250.0, 190.0, 1, 5.0], [1500.0, 110.0, 2, 8.0], [1900.0, 160.0, 0, 7.0]]
const CLOUD_LOOP := 2200.0
## The castle hall's sideways loop, shared by the hanging chains and sparks.
const CHAIN_LOOP := 1400.0


func _age_poses(dt: float) -> void:
	anim_t += dt
	for s in squashed:
		s["t"] += dt
	squashed = squashed.filter(func(s: Dictionary) -> bool: return s["t"] < SQUASH_TIME)
	if not hurt.is_empty():
		hurt["t"] += dt
		if hurt["t"] >= HURT_TIME:
			hurt = {}
	for p in pops:
		p["t"] += dt
	pops = pops.filter(func(p: Dictionary) -> bool: return p["t"] < POP_TIME)
	boss_flash = maxf(boss_flash - dt, 0.0)
	if not shrink.is_empty():
		shrink["t"] += dt
		if shrink["t"] >= SHRINK_TIME:
			shrink = {}
	for f in fire_flashes:
		f["t"] += dt
	fire_flashes = fire_flashes.filter(func(f: Dictionary) -> bool: return f["t"] < FIRE_FLASH_TIME)
	for d in dust:
		d["t"] += dt
	dust = dust.filter(func(d: Dictionary) -> bool: return d["t"] < DUST_TIME)
	for b in bursts:
		b["t"] += dt
	bursts = bursts.filter(func(b: Dictionary) -> bool: return b["t"] < BURST_TIME)
	throw_pose = maxf(throw_pose - dt, 0.0)
	boss_breath = maxf(boss_breath - dt, 0.0)


## Reads what one step did, for the poses only: where Neon looks, which
## walker was just flattened, where Neon was struck, where a shield shrank
## him, where a fireball left his hand, when a fireball landed on the boss,
## where his jump or a hard landing kicked up dust, where a walker died,
## and when Pac-Man - on his cloud or in his keep - just let a flame go.
func _note_poses(events: Array, input: Dictionary, before: Dictionary) -> void:
	if input["left"] != input["right"]:
		facing = -1 if input["left"] else 1
	if run.level_index != before["level"]:
		squashed.clear()
		hurt = {}
		pops.clear()
		shrink = {}
		fire_flashes.clear()
		dust.clear()
		bursts.clear()
		boss_flash = 0.0
		throw_pose = 0.0
		boss_breath = 0.0
		return
	if events.has("boss_hit"):
		boss_flash = BOSS_FLASH_TIME
	if events.has("flame_thrown"):          # the street thrower, or else the boss
		if run.thrower != null:
			throw_pose = THROW_POSE_TIME
		else:
			boss_breath = BREATH_TIME
	if events.has("absorbed"):
		shrink = {"pos": before["pos"], "size": before.get("size", run.player["size"]),
				"facing": facing, "t": 0.0}
	for p in run.projectiles:
		if not before.get("projectiles", run.projectiles).has(p):
			var body: Rect2 = run.player_rect()
			var dir: int = 1 if p["vel"].x >= 0.0 else -1
			fire_flashes.append({"dir": dir, "t": 0.0,
					"pos": Vector2(body.get_center().x + dir * body.size.x * 0.5, body.get_center().y)})
	_note_releases(before.get("pickups", run.pickups))
	_note_effects(events, before)
	if events.has("hit") or events.has("fell"):
		hurt = {"pos": before["pos"], "facing": facing, "t": 0.0}
		squashed.clear()
	elif events.has("stomped") and run.enemies.size() == before["alive"].size():
		for i in run.enemies.size():
			if before["alive"][i] and not run.enemies[i]["alive"]:
				squashed.append({"pos": run.enemies[i]["pos"], "dir": run.enemies[i]["dir"], "t": 0.0})


## Dust and kill bursts: a puff where Neon took off or came down hard (a
## landing that is not a death or respawn), a burst on every walker this step
## killed - "stomp" when Neon's own feet did it, "fire" when a fireball did.
func _note_effects(events: Array, before: Dictionary) -> void:
	if not before.has("on_ground"):
		return
	var died: bool = events.has("hit") or events.has("fell") or events.has("respawn")
	if events.has("jumped"):
		dust.append({"pos": _feet(before["pos"], before["size"]), "t": 0.0})
	elif not died and run.player["on_ground"] and not before["on_ground"] \
			and before["vel"].y >= LAND_SPEED:
		dust.append({"pos": _feet(run.player["pos"], run.player["size"]), "t": 0.0})
	if run.enemies.size() != before["alive"].size():
		return
	for i in run.enemies.size():
		if before["alive"][i] and not run.enemies[i]["alive"]:
			var body: Rect2 = run.enemy_rect(run.enemies[i])
			var stomped: bool = events.has("stomped") and run.player_rect().intersects(body)
			bursts.append({"pos": body.get_center(), "t": 0.0,
					"kind": "fire" if events.has("zapped") and not stomped else "stomp"})


## The middle of a body's bottom edge, in level pixels.
static func _feet(pos: Vector2, size: Vector2) -> Vector2:
	return Vector2(pos.x + size.x * 0.5, pos.y + size.y)


## A pickup the run did not have a step ago was just released: its block pops.
func _note_releases(had: Array) -> void:
	for p in run.pickups:
		if had.has(p):
			continue
		var from := release_block(run.level(), p)
		if not from.is_empty():
			pops.append({"tile": from["tile"], "toward": from["toward"], "kind": p["kind"],
					"pos": p["pos"], "t": 0.0})


## The block a waiting pickup came out of: the one next to its tile that is
## assigned its kind. {tile, toward (block -> pickup)}, or {} when there is none.
static func release_block(level, pickup: Dictionary) -> Dictionary:
	var at := Vector2i(((pickup["pos"] + pickup["size"] * 0.5) / TILE).floor())
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var tile: Vector2i = at - d
		if level.pickup_kind(tile.x, tile.y) == pickup["kind"]:
			return {"tile": tile, "toward": d}
	return {}


func _draw() -> void:
	if run == null:
		draw_rect(Rect2(Vector2.ZERO, SCREEN), BACKGROUND)
		return
	if art == null:
		art = Art.new()
	var level = run.level()
	var cam_x := clampf(run.player["pos"].x - SCREEN.x * 0.5, 0.0,
			maxf(0.0, level.width * PlatformRun.Level.TILE - SCREEN.x))
	var cam := roundf(cam_x)
	if _layout_index != run.level_index:
		_layout = Art.layout(level) if not block_preview else _block_demo_layout()
		_layout_index = run.level_index
	var ground: float = level.bottom_px() - 2.0 * TILE     # the top of the floor
	if _layout["theme"] == "castle":
		_draw_castle_backdrop(cam, ground)
	else:
		_draw_street_backdrop(cam, ground)
	_draw_underground(level, cam)
	_draw_tiles(level, cam)
	_draw_sprites(block_sprites(cam))
	_draw_goal(level, cam)
	if _layout["theme"] == "castle":
		_draw_boss(cam)
	_draw_sprites(powerup_sprites(cam))
	_draw_walkers(cam)
	_draw_sprites(thrower_sprites(cam))
	_draw_sprites(flame_sprites(cam))
	_draw_sprites(fire_glow_sprites(cam))
	_draw_sprites(projectile_sprites(cam))
	_draw_sprites(dust_sprites(cam))
	_draw_neon(cam)
	_draw_sprites(fire_flash_sprites(cam))
	_draw_sprites(burst_sprites(cam))
	_draw_pit_fronts(cam)
	_draw_hud()


## One picture at a screen position, in whole pixels.
func _blit(key: String, pos: Vector2, tint := Color.WHITE) -> void:
	draw_texture_rect(art.textures[key], Rect2(pos.round(), art.size_of(key)), false, tint)


## A picture repeated across the screen, scrolled left by `shift` pixels.
func _strip(key: String, shift: float, y: float) -> void:
	var w: float = art.size_of(key).x
	var x := -fposmod(roundf(shift), w)
	while x < SCREEN.x:
		_blit(key, Vector2(x, y))
		x += w


## Where a sprite goes to stand centred on a body's box; `foot` is the art
## row just under its feet.
func _stand(body: Rect2, key: String, foot: int, cam: float) -> Vector2:
	return Vector2(body.get_center().x - art.size_of(key).x * 0.5 - cam, body.end.y - foot * PX)


## The street: the sky's picture, drifting cream clouds, the far skyline of
## towers, the house fronts and the pavement's trees, hedge and lamps - each
## layer scrolling at its own pace. The three strips are full-height, their
## bases standing just under the floor line so they cover the frame to the ground.
func _draw_street_backdrop(cam: float, ground: float) -> void:
	_strip("sky", 0.0, 0.0)
	for c in CLOUDS:
		var key := "cloud_%d" % c[2]
		var x := fposmod(c[0] - cam * 0.06 - anim_t * c[3], CLOUD_LOOP) - 160.0
		_blit(key, Vector2(x, c[1]))
	_strip("far", cam * 0.12, ground - art.size_of("far").y + 4.0)
	_strip("mid", cam * 0.28, ground - art.size_of("mid").y + 4.0)
	_strip("near", cam * 0.5, ground - art.size_of("near").y + 4.0)


## The castle: the hall's wall with its arched ember windows, torchlight on it,
## the columns in front with their flames, hanging chains and sparks rising
## through the hall.
func _draw_castle_backdrop(cam: float, ground: float) -> void:
	var y := 0.0
	while y < ground:
		_strip("wall", cam * 0.4, y)
		y += art.size_of("wall").y
	var cw := float(art.size_of("columns").x)
	var base := -fposmod(roundf(cam * 0.55), cw)
	var torches := [90.0, 520.0, 950.0, 1380.0]     # the holders' screen offsets in the strip
	# Let the viewport clip both pictures: even an offscreen holder can cast
	# light or show part of its flame inside the frame.
	for k in range(int(SCREEN.x / cw) + 2):         # the glow each torch throws on the wall
		for j in torches.size():
			var x: float = base + k * cw + torches[j]
			_blit("glow", Vector2(x - 80.0 + (int(anim_t * 8.0 + j * 3) % 3 - 1) * PX, 124.0))
	_strip("columns", cam * 0.55, 0.0)
	for k in range(int(SCREEN.x / cw) + 2):         # and the flames burning in their holders
		for j in torches.size():
			var x: float = base + k * cw + torches[j]
			_blit("flame_%d" % (int(anim_t * 9.0 + j) % 3), Vector2(x - 11.0, 172.0))
	_strip("chains", cam * 0.7, 0.0)   # hangs from its own ceiling row, under the HUD
	for i in 18:
		var k: int = Art._hash(i, 7, 13)
		var rise := fposmod(anim_t * (18.0 + k % 30) + (k >> 5) % 480, ground)
		var x := fposmod(k % 1400 - cam * 0.85 + sin(anim_t * 0.8 + i) * 12.0, CHAIN_LOOP) - 60.0
		var s := 4.0 if i % 3 == 0 else 2.0
		draw_rect(Rect2(snappedf(x, PX), snappedf(ground - rise, PX), s, s),
				Color(Art.EMBER_HI if i % 4 == 0 else Art.EMBER, clampf(1.0 - rise / ground, 0.0, 1.0)))


## Below the floor: the earth (street) or the foundations over lava (castle)
## in cross-section, and the back wall of every pit. No gameplay down here -
## the run alone decides where a fall ends.
func _draw_underground(level, cam: float) -> void:
	var theme: String = _layout["theme"]
	var bottom: float = level.bottom_px()
	_strip("under_" + theme, cam, bottom)
	for pit in _layout["pits"]:
		var x0: float = pit["x0"] * TILE - cam
		var x1: float = (pit["x1"] + 1) * TILE - cam
		if x1 < -PX or x0 > SCREEN.x + PX:
			continue
		var x := x0
		while x < x1:
			_blit("shaft_" + theme, Vector2(x, pit["top"] * TILE))
			x += TILE
		draw_rect(Rect2(x0 - PX, bottom, PX, SCREEN.y - bottom), Art.OUT)
		draw_rect(Rect2(x1, bottom, PX, SCREEN.y - bottom), Art.OUT)


## What a pit shows in front of whoever falls in: lava in the castle,
## thickening dark in the street.
func _draw_pit_fronts(cam: float) -> void:
	var castle: bool = _layout["theme"] == "castle"
	var key := "lava_%d" % (int(anim_t * 3.0) % 2) if castle else "pit_fog"
	var row: int = Art.LAVA_ROW if castle else Art.FOG_ROW
	for pit in _layout["pits"]:
		for tx in range(pit["x0"], pit["x1"] + 1):
			var x: float = tx * TILE - cam
			if x > -TILE and x < SCREEN.x:
				_blit(key, Vector2(x, pit["top"] * TILE + row * PX))


func _draw_tiles(level, cam: float) -> void:
	var keys: PackedStringArray = _layout["keys"]
	var tx0 := maxi(0, int(floor(cam / TILE)))
	var tx1 := mini(level.width - 1, int(floor((cam + SCREEN.x) / TILE)))
	for ty in level.height:
		for tx in range(tx0, tx1 + 1):
			if level.block_category(tx, ty) != "":
				continue            # blocks are drawn from the run's live state
			var key := keys[ty * level.width + tx]
			if key != "":
				_blit(key, Vector2(tx * TILE - cam, ty * TILE))
	for c in _layout["cables"]:
		var t: Vector2i = c["tile"]
		_blit(c["key"], Vector2(t.x * TILE - cam, t.y * TILE - art.size_of(c["key"]).y))


## The blocks as the run has them right now, in drawing order, as
## [{key, pos, tint}] (screen pixels): each block tile gets the art API's
## picture for its kind and state - intact item block, spent item block or
## cracked brick - and a smashed brick is not drawn at all. Reads the run,
## changes nothing.
func block_sprites(cam: float) -> Array:
	if art == null:
		art = Art.new()
	var level = run.level()
	var theme: String = _layout["theme"] if _layout_index == run.level_index \
			else Art.theme_of(level)
	var out: Array = []
	var tx0 := maxi(0, int(floor(cam / TILE)))
	var tx1 := mini(level.width - 1, int(floor((cam + SCREEN.x) / TILE)))
	for ty in level.height:
		for tx in range(tx0, tx1 + 1):
			var category: String = level.block_category(tx, ty)
			if category == "":
				continue
			var state: String = run.block_state(tx, ty)
			if state == "broken":
				continue
			out.append({"key": Art.block_sprite_key(theme, category, state == "used"),
					"pos": Vector2(tx * TILE - cam, ty * TILE), "tint": Color.WHITE})
	return out


## The goal column: Pac-Man's yellow trail sparks up from the floor; in the
## street it leads into the wall socket on the pole.
func _draw_goal(level, cam: float) -> void:
	var floor_y: float = (level.goal.y + 1) * TILE
	var gx: float = level.goal.x * TILE - cam
	if _layout["theme"] == "street":
		var size: Vector2 = art.size_of("goal_street")
		_blit("goal_street", Vector2(gx + (TILE - size.x) * 0.5, floor_y - size.y))
	for i in 7:
		var k: int = Art._hash(i, 3, 41)
		var rise := fposmod(anim_t * (30.0 + k % 25) + (k >> 4) % 200, 200.0)
		var pos := Vector2(gx + (k >> 9) % 20, floor_y - 16.0 - rise)
		_blit("spark_%d" % ((i + int(anim_t * 6.0)) % 2), pos.snappedf(PX),
				Color(1, 1, 1, clampf(1.6 - rise / 125.0, 0.0, 1.0)))


## The castle's boss as the run has it right now (stage 4c): the same stage
## 4b picture, standing where the fight stands it. It chomps its stalk, holds
## its mouth wide through a charge, gapes full of fire for a moment when it
## breathes a flame, flashes when a fireball lands and goes
## dark and still once Pac-Man is caught. Reads the run, changes nothing;
## {} when this level has no boss (the block-feature stage's castle theme).
func boss_sprite() -> Dictionary:
	if art == null:
		art = Art.new()
	if run.boss == null:
		return {}
	var b: Dictionary = run.boss
	var frame: int = 0
	var tint := Color.WHITE
	if not b["alive"]:
		tint = Color(0.45, 0.45, 0.52)      # the keep stands empty now
	elif boss_flash > 0.0:
		frame = 2                           # mouth wide: it has been hit
		tint = Color(1.6, 1.35, 0.9)        # a fireball's flare on the stone
	elif boss_breath > 0.0:
		frame = -1                          # mouth full of fire: it just breathed a flame
	elif b["phase"] == "attack":
		frame = [2, 2, 0][int(anim_t * 12.0) % 3]   # charging, jaws working
	else:
		frame = [0, 1, 2, 1][int(anim_t * 5.0) % 4]
	var size: Vector2 = art.size_of("boss_0")
	return {"key": "boss_breath" if frame < 0 else "boss_%d" % frame, "tint": tint,
			"pos": Vector2(b["pos"].x + (b["size"].x - size.x) * 0.5,
					b["pos"].y + b["size"].y - Art.BOSS_FLOOR * PX)}


## The boss's remaining health as a row of small pips over its head, in the
## castle's own ember colours (plain rectangles - no new pictures). [] when
## there is no live boss to show one for.
func boss_pips() -> Array:
	var out: Array = []
	if run.boss == null or not run.boss["alive"]:
		return out
	var b: Dictionary = run.boss
	var w := 10.0
	var gap := 4.0
	var x0: float = b["pos"].x + (b["size"].x - (w * PlatformRun.BOSS_HP + gap * (PlatformRun.BOSS_HP - 1))) * 0.5
	for i in run.boss["hp"]:
		out.append({"pos": Vector2(x0 + i * (w + gap), b["pos"].y - 14.0), "size": Vector2(w, 6.0)})
	return out


func _draw_boss(cam: float) -> void:
	var s := boss_sprite()
	if s.is_empty():
		return
	_blit(s["key"], s["pos"] - Vector2(cam, 0.0), s["tint"])
	for p in boss_pips():
		draw_rect(Rect2(p["pos"] - Vector2(cam, 0.0), p["size"]), Art.EMBER)


func _draw_walkers(cam: float) -> void:
	for s in squashed:
		var key := "plug_flat_" + ("r" if s["dir"] > 0 else "l")
		_blit(key, _stand(Rect2(s["pos"], PlatformRun.ENEMY_SIZE), key, PLUG_FOOT, cam),
				Color(1, 1, 1, clampf(3.0 - 3.0 * s["t"] / SQUASH_TIME, 0.0, 1.0)))
	for i in run.enemies.size():
		var e: Dictionary = run.enemies[i]
		if not e["alive"]:
			continue
		var key := "plug_walk_%d_%s" % [int(anim_t * 6.0 + i) % 2, "r" if e["dir"] > 0 else "l"]
		_blit(key, _stand(run.enemy_rect(e), key, PLUG_FOOT, cam))


## The thrower's box on screen (screen pixels; empty in the castle, where it
## is null). Reads the run, changes nothing.
func thrower_sprite_rect(cam: float) -> Rect2:
	if run.thrower == null:
		return Rect2()
	return Rect2(run.thrower["pos"] - Vector2(cam, 0.0), PlatformRun.THROWER_SIZE)


## Each flame's box on screen, in flight order (screen pixels). Reads the run,
## changes nothing.
func flame_rects(cam: float) -> Array:
	var out: Array = []
	for f in run.flames:
		out.append(Rect2(f["pos"] - Vector2(cam, 0.0), PlatformRun.FLAME_SIZE))
	return out


## The street thrower as it is drawn right now, as [{key, pos, tint}] (screen
## pixels): Pac-Man on his storm cloud, his disc's centre on the centre of the
## run's thrower box, facing the side Neon is on. Idle he chomps while the
## cloud bobs; for THROW_POSE_TIME after a throw he gapes, fire in his mouth.
## [] in the castle. Reads the run, changes nothing.
func thrower_sprites(cam: float) -> Array:
	if art == null:
		art = Art.new()
	if run.thrower == null:
		return []
	var box := thrower_sprite_rect(cam)
	var side := "l" if run.player_rect().get_center().x < box.get_center().x + cam else "r"
	var pose := "throw" if throw_pose > 0.0 else "idle_%d" % (int(anim_t * THROWER_FPS) % Art.THROWER_FRAMES)
	return [{"key": "pac_thrower_%s_%s" % [pose, side], "tint": Color.WHITE,
			"pos": (box.get_center() - Art.THROWER_PAC * PX).round()}]


## Pac-Man's flames as they are drawn right now, in flight order, as
## [{key, pos, tint}] (screen pixels): each painted flying the eighth of a
## turn nearest its velocity, its head on the centre of the flame's box,
## flickering through its frames (each flame a beat apart). Reads the run,
## changes nothing.
func flame_sprites(cam: float) -> Array:
	if art == null:
		art = Art.new()
	var out: Array = []
	var rects := flame_rects(cam)
	for i in rects.size():
		var dir: int = Art.flame_dir(run.flames[i]["vel"])
		var frame := (int(anim_t * FLAME_FPS) + i) % Art.FLAME_FRAMES
		out.append({"key": "pac_flame_%d_%d" % [frame, dir], "tint": Color.WHITE,
				"pos": (rects[i].get_center() - Art.flame_head(dir) * PX).round()})
	return out


## The power-ups as the run has them right now, in drawing order, as
## [{key, pos, tint}] (screen pixels): the cue on every block that just let an
## item go - its panel flashes while the item rises out of it - then each
## waiting pickup in its halo. Reads the run, changes nothing.
func powerup_sprites(cam: float) -> Array:
	if art == null:
		art = Art.new()
	var theme: String = Art.theme_of(run.level())
	var out: Array = []
	var fresh := {}                                 # pickups whose block is still popping
	for pop in pops:
		var step := clampi(int(pop["t"] / POP_TIME * POP_LIFT.size()), 0, POP_LIFT.size() - 1)
		var block := Vector2(pop["tile"]) * TILE - Vector2(cam, 0.0)
		out.append({"key": "pop_flash_" + theme, "pos": block, "tint": Color(1, 1, 1, POP_FLASH[step])})
		fresh[pop["pos"]] = step
	for p in run.pickups:
		var kind: String = p["kind"]
		if not PICKUP_FPS.has(kind):
			continue
		var turn: float = anim_t * PICKUP_FPS[kind]
		var frame := int(turn) % 2
		var key := "pickup_%s_%d" % [kind, frame]
		var pos: Vector2 = p["pos"] + (p["size"] - art.size_of(key)) * 0.5 - Vector2(cam, 0.0)
		if pos.x < -2.0 * TILE or pos.x > SCREEN.x + TILE:
			continue
		var step: int = fresh.get(p["pos"], -1)
		var glow: float = 1.0 if step >= 0 else GLOW_BREATH[int(anim_t * 2.0) % 2]
		out.append({"key": key + "_glow", "pos": pos - Vector2(Art.GLOW_PAD, Art.GLOW_PAD) * PX,
				"tint": Color(1, 1, 1, glow)})
		if step >= 0 and step < POP_GHOST.size():
			var back: Vector2i = release_block(run.level(), p).get("toward", Vector2i.ZERO)
			out.append({"key": key, "pos": pos - Vector2(back) * POP_GHOST[step][0] * PX,
					"tint": Color(1, 1, 1, POP_GHOST[step][1])})
		elif kind == "star" and fposmod(turn, 1.0) < 0.35:
			out.append({"key": "pickup_star_%d" % (1 - frame), "pos": pos, "tint": Color(1, 1, 1, TURN_GHOST)})
		out.append({"key": key, "pos": pos, "tint": Color.WHITE})
	return out


## The fireballs in flight: each a hot rivet with its head on the fireball's
## box and its short trail of light behind it.
func projectile_sprites(cam: float) -> Array:
	if art == null:
		art = Art.new()
	var out: Array = []
	var head: Rect2 = Rect2(Art.FIRE_HEAD)
	for p in run.projectiles:
		var right: bool = p["vel"].x >= 0.0
		var key := "rivet_%d_%s" % [int(anim_t * RIVET_FPS) % 2, "r" if right else "l"]
		var lead: float = head.get_center().x if right else Art.FIRE_ART.x - head.get_center().x
		out.append({"key": key, "tint": Color.WHITE, "pos": p["pos"] + p["size"] * 0.5
				- Vector2(lead, head.get_center().y) * PX - Vector2(cam, 0.0)})
	return out


func _draw_sprites(sprites: Array) -> void:
	for s in sprites:
		_blit(s["key"], s["pos"], s["tint"])


## The fireballs' own light: the flower's halo art burning behind every rivet
## in flight, so a shot reads as fire at a glance - the same glow the waiting
## flower wears, on the move. Reads the run, changes nothing; drawn under the
## rivets themselves (`projectile_sprites`).
func fire_glow_sprites(cam: float) -> Array:
	if art == null:
		art = Art.new()
	var out: Array = []
	var key := "pickup_flower_%d_glow" % (int(anim_t * PICKUP_FPS["flower"]) % 2)
	for p in run.projectiles:
		var pos: Vector2 = p["pos"] + (p["size"] - art.size_of(key)) * 0.5 - Vector2(cam, 0.0)
		out.append({"key": key, "tint": Color(1, 1, 1, GLOW_BREATH[int(anim_t * 8.0) % 2]),
				"pos": pos})
	return out


## The throw itself: for a moment after F lets a fireball go, the flower's
## halo and an ember spark flare at Neon's leading hand - drawn over him, so
## the press visibly does something even before the shot is far from him.
## Reads the cabinet's own record of throws (`fire_flashes`), changes nothing.
func fire_flash_sprites(cam: float) -> Array:
	if art == null:
		art = Art.new()
	var out: Array = []
	for f in fire_flashes:
		var fade: float = clampf(1.0 - f["t"] / FIRE_FLASH_TIME, 0.0, 1.0)
		var at: Vector2 = f["pos"] - Vector2(cam, 0.0)
		var glow := "pickup_flower_0_glow"
		out.append({"key": glow, "pos": at - art.size_of(glow) * 0.5,
				"tint": Color(1, 1, 1, fade)})
		var spark := "spark_%d" % (int(f["t"] * 40.0) % 2)
		out.append({"key": spark, "pos": at - art.size_of(spark) * 0.5 + Vector2(f["dir"] * PX * 2.0, 0.0),
				"tint": Color(Art.EMBER_HI, fade)})
	return out


## Neon's dust as it is right now, as [{key, pos, tint}] (screen pixels, on
## the art's pixel grid): each puff sits on the feet line it was raised at,
## spreads over three frames and fades through the last. Reads the cabinet's
## own record (`dust`), changes nothing.
func dust_sprites(cam: float) -> Array:
	if art == null:
		art = Art.new()
	var out: Array = []
	for d in dust:
		var u: float = d["t"] / DUST_TIME
		var frame := clampi(int(u * Art.EFFECT_FRAMES), 0, Art.EFFECT_FRAMES - 1)
		var key := "dust_%d" % frame
		var size: Vector2 = art.size_of(key)
		var pos: Vector2 = d["pos"] - Vector2(size.x * 0.5 + cam, size.y - PX)
		var fade: float = 1.0 if frame < Art.EFFECT_FRAMES - 1 else clampf((1.0 - u) * 3.0, 0.0, 1.0)
		out.append({"key": key, "pos": pos.snappedf(PX), "tint": Color(1, 1, 1, fade)})
	return out


## The kills as they show right now, as [{key, pos, tint}] (screen pixels, on
## the art's pixel grid): for BURST_RAYS a burst of rays flies out of where
## the walker was (white and pink for a stomp, embers for a fireball), and its
## "100" floats up from there for the whole BURST_TIME, fading at the end.
## Reads the cabinet's own record (`bursts`), changes nothing.
func burst_sprites(cam: float) -> Array:
	if art == null:
		art = Art.new()
	var out: Array = []
	for b in bursts:
		var at: Vector2 = b["pos"] - Vector2(cam, 0.0)
		if b["t"] < BURST_RAYS:
			var frame := clampi(int(b["t"] / BURST_RAYS * Art.EFFECT_FRAMES), 0, Art.EFFECT_FRAMES - 1)
			var key := "burst_%s_%d" % [b["kind"], frame]
			out.append({"key": key, "pos": (at - art.size_of(key) * 0.5).snappedf(PX),
					"tint": Color.WHITE})
		var u: float = b["t"] / BURST_TIME
		var score_size: Vector2 = art.size_of("score_100")
		var lift := Vector2(score_size.x * 0.5, score_size.y + 12.0 + SCORE_RISE * u)
		out.append({"key": "score_100", "pos": (at - lift).snappedf(PX),
				"tint": Color(1, 1, 1, clampf((1.0 - u) / 0.4, 0.0, 1.0))})
	return out


## Neon's pose from what his body is doing: idle, run, jump (up), fall.
func neon_pose() -> String:
	var side := "r" if facing > 0 else "l"
	if not run.player["on_ground"]:
		return ("neon_jump_" if run.player["vel"].y < 0.0 else "neon_fall_") + side
	if absf(run.player["vel"].x) > 1.0:
		return "neon_run_%d_%s" % [int(anim_t * 10.0) % 2, side]
	return "neon_idle_%d_%s" % [int(anim_t * 3.0) % 2, side]


## How large Neon is drawn right now, as a factor of his picture's own size:
## one and a half times while a mushroom shield stands ready. The drawing and
## the run's collision box grow together - `run.player["size"]` is what this
## reads, so what you see is exactly what hits (and hides).
func neon_scale() -> float:
	return run.player["size"].y / PlatformRun.PLAYER_SIZE.y


## Neon as he is drawn right now, in drawing order, as [{key, pos, size, tint}]
## (screen pixels): his hurt pose where he was struck, then the live body -
## larger while the mushroom's shield stands ready, breathing with the star's
## light while it burns. The feet line stays on the ground at any size; the
## idle bob stays one screen pixel. Reads the run, changes nothing.
func neon_sprites(cam: float) -> Array:
	if art == null:
		art = Art.new()
	var out: Array = []
	if not hurt.is_empty():
		var t: float = hurt["t"] / HURT_TIME
		var key := "neon_hurt_" + ("r" if hurt["facing"] > 0 else "l")
		var body := Rect2(hurt["pos"] - Vector2(0.0, 40.0 * t), PlatformRun.PLAYER_SIZE)
		out.append({"key": key, "pos": _stand(body, key, NEON_FOOT, cam).round(),
				"size": art.size_of(key), "tint": Color(1, 1, 1, 1.0 - t * t)})
	var pose := neon_pose()
	var s := neon_scale()
	var size: Vector2 = art.size_of(pose) * s
	var body: Rect2 = run.player_rect()
	var pos := Vector2(body.get_center().x - size.x * 0.5 - cam,
			body.end.y - NEON_FOOT * PX * s)
	if pose.begins_with("neon_idle_1"):
		pos.y -= PX                                 # idle: a slow bob
	var tint: Color = Color.WHITE
	if run.star_time > 0.0:
		tint = STAR_TINTS[int(anim_t * 8.0) % 2]    # the star's light wins over all
	elif run.flower:
		tint = FIRE_TINT                            # and the flower burns on him too
	if run.absorb_time > 0.0:                       # just shrunk: he blinks while safe
		tint.a = GRACE_BLINK[int(anim_t * 12.0) % 2]
	out.append({"key": pose, "pos": pos.round(), "size": size, "tint": tint})
	return out


## The moment a mushroom shield takes a hit: the grown Neon he was, where the
## blow landed, shrinking down to his own size and fading while the real,
## small Neon plays on from that same spot. One after-image (a translucent
## picture, never a body - the run's box is already small), feet planted on
## the line they stood on; [] when no shield was just spent. Reads the
## cabinet's own record (`shrink`), changes nothing.
func shrink_sprites(cam: float) -> Array:
	if art == null:
		art = Art.new()
	if shrink.is_empty():
		return []
	var t: float = clampf(shrink["t"] / SHRINK_TIME, 0.0, 1.0)
	var from: float = shrink["size"].y / PlatformRun.PLAYER_SIZE.y
	var s: float = lerpf(from, 1.0, t)
	var key := "neon_idle_0_" + ("r" if shrink["facing"] > 0 else "l")
	var size: Vector2 = art.size_of(key) * s
	var body := Rect2(shrink["pos"], shrink["size"])
	var pos := Vector2(body.get_center().x - size.x * 0.5 - cam, body.end.y - NEON_FOOT * PX * s)
	return [{"key": key, "pos": pos.round(), "size": size,
			"tint": Color(1.3, 1.3, 1.3, 0.65 * (1.0 - t))}]


func _draw_neon(cam: float) -> void:
	for s in shrink_sprites(cam) + neon_sprites(cam):
		draw_texture_rect(art.textures[s["key"]], Rect2(s["pos"], s["size"]), false, s["tint"])


## The active power-ups as short English words for the HUD, in a fixed order:
## MUSHROOM while its shield stands ready, FIRE while the flower is held and
## STAR with the whole seconds it has left while it burns. A spent shield or
## an expired star drops its word; the flower keeps its own through levels.
func status_indicators() -> Array:
	var out: Array = []
	if run.mushroom:
		out.append("MUSHROOM")
	if run.flower:
		out.append("FIRE")
	if run.star_time > 0.0:
		out.append("STAR %d" % ceili(run.star_time))
	return out


## The controls, in plain English, on a footer bar under the play field (as
## the hall shows its keys at the foot of the screen) so every key can be
## found - F included: it throws only once the flower is held, and the line
## says so up front.
const CONTROLS_LINE := "ARROWS / A D  MOVE    UP / W / SPACE  JUMP    F  FIRE (WITH FLOWER)"
const FOOTER_LINE := 22.0       ## height of one footer line, in screen pixels
const FOOTER_SIZE := 12         ## the control line's font size
const NOTE_SIZE := 14           ## a power-up note's font size

## What each held power-up does, in one plain line, while it is held - in the
## status words' fixed order, each with its pickup's kind for the colour chip.
## The star's protection shows nothing until an enemy walks harmlessly into
## Neon, so its note says exactly what it does and for how long; the flower's
## names the key. [{text, kind}]; [] with nothing held.
func power_notes() -> Array:
	var out: Array = []
	if run.mushroom:
		out.append({"kind": "mushroom", "text": "MUSHROOM: TAKES ONE ENEMY HIT - YOU SHRINK, NO LIFE LOST"})
	if run.flower:
		out.append({"kind": "flower", "text": "FIRE FLOWER: PRESS F TO THROW A FIREBALL"})
	if run.star_time > 0.0:
		out.append({"kind": "star", "text": "STAR: ENEMIES CANNOT HURT YOU ON CONTACT - %d S LEFT"
				% ceili(run.star_time)})
	return out


## The footer's lines, top to bottom: the power-up notes, then the control
## line - left out in demo mode, where no key does anything (as the hall
## leaves out its key hints).
func help_lines() -> Array:
	var out: Array = power_notes().map(func(n: Dictionary) -> String: return n["text"])
	if not demo:
		out.append(CONTROLS_LINE)
	return out


## The pickup a status word belongs to, for its colour chip.
static func status_kind(word: String) -> String:
	if word.begins_with("MUSHROOM"):
		return "mushroom"
	if word.begins_with("FIRE"):
		return "flower"
	return "star"


func _draw_hud() -> void:
	draw_rect(Rect2(0.0, 0.0, SCREEN.x, HUD_HEIGHT), HUD_BACK)
	draw_rect(Rect2(0.0, HUD_HEIGHT - 2.0 * PX, SCREEN.x, PX), Art.IRON[0])
	draw_rect(Rect2(0.0, HUD_HEIGHT - PX, SCREEN.x, PX), Art.OUT)
	var name: String = context.get("name", "MACHINE")
	draw_string(font, Vector2(0, 36), "%s - LEVEL %d" % [name, run.level_index + 1],
			HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 24, HUD_COLOR)
	draw_string(font, Vector2(24, 36), "NEON x %d" % run.lives,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, NEON_COLOR)
	_draw_footer()
	# The power-up words, right-aligned on the bar each with its pickup's own
	# colour chip; they leave as their effect is spent or its time runs out.
	var words: Array = status_indicators()
	if words.is_empty():
		return
	var widths: Array = []
	var total := 0.0
	for w in words:
		var w_px: float = font.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16).x
		widths.append(w_px)
		total += STATUS_CHIP + 6.0 + w_px
	total += 24.0 * (words.size() - 1)
	var x := SCREEN.x - 24.0 - total
	for i in words.size():
		draw_rect(Rect2(x, 24.0, STATUS_CHIP, STATUS_CHIP), Art.GLOW_TINT[status_kind(words[i])])
		draw_string(font, Vector2(x + STATUS_CHIP + 6.0, 36.0), String(words[i]),
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, HUD_COLOR)
		x += STATUS_CHIP + 6.0 + widths[i] + 24.0


## The footer bar under the play field, in the top bar's own colours: one
## line per held power-up's note (with its pickup's colour chip), then the
## control line. Drawn over the underground cross-section only - the level's
## floor ends well above it.
func _draw_footer() -> void:
	var notes: Array = power_notes()
	var lines: Array = help_lines()
	if lines.is_empty():
		return
	var top: float = SCREEN.y - FOOTER_LINE * lines.size() - 4.0
	draw_rect(Rect2(0.0, top, SCREEN.x, SCREEN.y - top), HUD_BACK)
	draw_rect(Rect2(0.0, top, SCREEN.x, PX), Art.OUT)
	draw_rect(Rect2(0.0, top + PX, SCREEN.x, PX), Art.IRON[0])
	for i in lines.size():
		var base: float = top + 4.0 + FOOTER_LINE * (i + 1) - 6.0
		var text := String(lines[i])
		if i < notes.size():
			var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, NOTE_SIZE).x
			var x: float = (SCREEN.x - w - STATUS_CHIP - 8.0) * 0.5
			draw_rect(Rect2(x, base - STATUS_CHIP - 1.0, STATUS_CHIP, STATUS_CHIP),
					Art.GLOW_TINT[notes[i]["kind"]])
			draw_string(font, Vector2(x + STATUS_CHIP + 8.0, base), text,
					HORIZONTAL_ALIGNMENT_LEFT, -1.0, NOTE_SIZE, HUD_COLOR)
		else:
			draw_string(font, Vector2(0.0, base), text, HORIZONTAL_ALIGNMENT_CENTER,
					SCREEN.x, FOOTER_SIZE, HUD_COLOR)


# ----------------------------------------------------------------- preview

## The power-up art preview (`--powerup-art-preview`, this scene run alone):
## a two-second moment of the street, looped, played by the real run with a
## fixed step and a fixed script - nobody at the keys, the same every time.
## Staged: Neon stands under the street's mushroom brick with the flower in
## hand, a flower and a star wait nearby. Then the run does the rest: he
## bumps the brick (the mushroom comes out, the block pops) and throws one
## fireball. For looking at the art only; it never ends and never signals.

const PREVIEW_FLAG := "--powerup-art-preview"
const PREVIEW_DT := 1.0 / 60.0
const PREVIEW_LOOP := 120                       ## frames until the moment starts over
const PREVIEW_BRICK := Vector2i(29, 12)         ## the street's mushroom brick
const PREVIEW_WAITING := [["flower", Vector2i(31, 11)], ["star", Vector2i(37, 8)]]


static func preview_requested(args: PackedStringArray) -> bool:
	return args.has(PREVIEW_FLAG)


## What the script presses on frame `f` of the loop: the jump into the brick
## (it lands on the third step), then one press of fire.
static func preview_input(f: int) -> Dictionary:
	return {"left": false, "right": false, "jump": f >= 1 and f <= 3, "fire": f == 4}


func _stage_preview() -> void:
	run = PlatformRun.standard()
	run.player["pos"] = run.level().stand_pos(PREVIEW_BRICK.x, run.level().spawn.y, PlatformRun.PLAYER_SIZE)
	run.flower = true
	for w in PREVIEW_WAITING:
		run.pickups.append({"kind": w[0], "size": PlatformRun.PICKUP_SIZE,
				"pos": (Vector2(w[1]) + Vector2(0.5, 0.5)) * TILE - PlatformRun.PICKUP_SIZE * 0.5})
	facing = 1
	squashed.clear()
	hurt = {}
	pops.clear()


func _step_preview() -> void:
	var f := preview_frame % PREVIEW_LOOP
	if f == 0:
		_stage_preview()
	_play(PREVIEW_DT, preview_input(f))
	preview_frame += 1


# ---------------------------------------------------------- block-feature preview

## The block-feature preview (`--block-feature-preview`, this scene run alone): a
## fixed little stage - one question-window item block and one cracked breakable
## brick, both with an open underside - played by the real run on a fixed step.
## Neon bumps the item block (its mushroom comes out once and the block goes
## spent), walks over and smashes the brick (it is simply gone). Every frame of
## every theme shows all four states in turn: hidden-item block intact, the same
## block used, the brick cracked before its hit, and nothing where it stood.
## With `--out=DIR` each frame is also written as a PNG (the movie); inside the
## game the flag does nothing at all.

const BLOCK_PREVIEW_FLAG := "--block-feature-preview"
const BLOCK_PREVIEW_FRAMES := 150             ## one fixed-length movie, both themes
const BLOCK_PREVIEW_ITEM := Vector2i(6, 5)    ## the stage's question-window block
const BLOCK_PREVIEW_BRICK := Vector2i(10, 5)  ## and its cracked breakable brick
## The demo stage: Neon spawns under the item block; the ground runs to the foot
## of the screen so both themes' tiles show. No enemies, no pits - just blocks.
const BLOCK_PREVIEW_ROWS := [
	"....................",
	"....................",
	"....................",
	"....................",
	"....................",
	"......B...B.........",
	"....................",
	"......S.............",
	"####################",
	"####################",
	"####################",
	"####################",
	"####################",
	"####################",
	"####################",
	"####################",
	"####################",
	"####################",
	"####################",
	"####################",
	"####################",
	"####################",
]


static func block_feature_preview_requested(args: PackedStringArray) -> bool:
	return args.has(BLOCK_PREVIEW_FLAG)


## What the script presses on frame `f`: a jump into the item block, a walk to
## the brick, a jump into it, then stillness over what is left.
static func block_preview_input(f: int) -> Dictionary:
	return {"left": false, "right": f >= 50 and f < 82,
			"jump": (f >= 30 and f <= 33) or (f >= 86 and f <= 89), "fire": false}


func _stage_block_preview() -> void:
	var stage = PlatformRun.Level._parse(BLOCK_PREVIEW_ROWS, block_preview_theme.to_upper(),
			{BLOCK_PREVIEW_ITEM: "mushroom"})
	run.levels = [stage]
	run.start_level(0)
	_block_backdrop = null
	facing = 1
	squashed.clear()
	hurt = {}
	pops.clear()


func _step_block_preview() -> void:
	if block_preview_frame >= BLOCK_PREVIEW_FRAMES:
		return
	_play(PREVIEW_DT, block_preview_input(block_preview_frame))
	block_preview_frame += 1
	if _block_movie_out != "":
		_write_block_frame(block_preview_frame)
		if block_preview_frame >= BLOCK_PREVIEW_FRAMES:
			print("block preview (%s): wrote %d frames to %s"
					% [block_preview_theme, block_preview_frame, _block_movie_out])
			get_tree().quit(0)


## The stage's tile pictures, computed from its own rows (Art.layout reads the
## real levels' rows by name, so it cannot see this one). Ground tiles only:
## blocks are drawn live from the run, as everywhere else.
func _block_demo_layout() -> Dictionary:
	var level = run.level()
	var keys := PackedStringArray()
	keys.resize(level.width * level.height)
	for y in level.height:
		for x in level.width:
			var row := String(BLOCK_PREVIEW_ROWS[y])
			if row[x] != "#":
				continue
			var above := "" if y == 0 else String(BLOCK_PREVIEW_ROWS[y - 1])[x]
			var top: bool = above != "#"
			var l: bool = x == 0 or row[x - 1] != "#"
			var r: bool = x + 1 >= level.width or row[x + 1] != "#"
			keys[y * level.width + x] = "%s_ground_%s%s%s_%d" % [block_preview_theme,
					"top" if top else "fill", "_l" if l else "", "_r" if r else "", (x * 7 + y * 3) % 2]
	return {"theme": block_preview_theme, "keys": keys, "cables": [], "pits": []}


## One movie frame: the stage composited on the CPU from the same sprite lists
## _draw() uses - sky or hall, ground, blocks as the run has them, the cue and
## waiting pickup, Neon - so it renders identically headless.
func _block_frame_image() -> Image:
	if art == null:
		art = Art.new()
	var level = run.level()
	if _block_backdrop == null:
		_block_backdrop = _block_backdrop_image(level)
	var img := Image.create(int(SCREEN.x), int(SCREEN.y), false, Image.FORMAT_RGBA8)
	img.blit_rect(_block_backdrop, Rect2i(0, 0, _block_backdrop.get_width(), _block_backdrop.get_height()), Vector2i.ZERO)
	for s in block_sprites(0.0):
		_blit_into(img, s["key"], s["pos"], s["tint"])
	for s in powerup_sprites(0.0):
		_blit_into(img, s["key"], s["pos"], s["tint"])
	var pose := neon_pose()
	_blit_into(img, pose, _stand(run.player_rect(), pose, NEON_FOOT, 0.0), Color.WHITE)
	return img


## The stage's unchanging half of a frame: sky or hall behind, ground tiles below.
func _block_backdrop_image(level) -> Image:
	var img := Image.create(int(SCREEN.x), int(SCREEN.y), false, Image.FORMAT_RGBA8)
	if block_preview_theme == "castle":
		img.fill(Color("160d24"))
	else:
		var band := float(img.get_height()) / SKY.size()
		for i in SKY.size():
			img.fill_rect(Rect2i(0, int(i * band), img.get_width(), int(band) + 1), SKY[i])
	var keys: PackedStringArray = _block_demo_layout()["keys"]
	for ty in level.height:
		for tx in level.width:
			var key := String(keys[ty * level.width + tx])
			if key != "":
				_blit_into(img, key, Vector2(tx * TILE, ty * TILE), Color.WHITE)
	return img


## One art picture scaled up by PX and blended onto `img` at `pos`.
func _blit_into(img: Image, key: String, pos: Vector2, tint: Color) -> void:
	var src: Image = art.images[key]
	var p := pos.round()
	for dy in int(src.get_height() * PX):
		for dx in int(src.get_width() * PX):
			var c := src.get_pixel(int(dx / PX), int(dy / PX))
			if c.a == 0.0:
				continue
			c = Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, c.a * tint.a)
			var at := Vector2i(int(p.x), int(p.y)) + Vector2i(dx, dy)
			if at.x < 0 or at.y < 0 or at.x >= img.get_width() or at.y >= img.get_height():
				continue
			if c.a >= 1.0:
				img.set_pixel(at.x, at.y, c)
			else:
				img.set_pixel(at.x, at.y, img.get_pixel(at.x, at.y).lerp(c, c.a))


func _write_block_frame(n: int) -> void:
	if not DirAccess.dir_exists_absolute(_block_movie_out):
		var fs := DirAccess.open("/")
		fs.make_dir_recursive_absolute(_block_movie_out)
	var err := _block_frame_image().save_png(_block_movie_out.path_join("frame_%03d.png" % n))
	if err != OK:
		push_error("block preview: cannot write frame %d (%s)" % [n, error_string(err)])


static func _movie_arg(args: PackedStringArray, prefix: String, fallback: String) -> String:
	for a in args:
		if String(a).begins_with(prefix):
			return String(a).substr(prefix.length())
	return fallback
