extends Node2D
## The opening cutscene (~23 s). Seen from the street: the closed arcade in
## rain and storm. Lightning hits the rod on the roof; the camera goes through
## the front wall and follows the energy through the building's wiring: into
## the roof, down inside the outer wall, under the hall floor to the Pac-Man
## machine's wall socket, along its short cord into the machine and into its
## screen. There a ghost copy leaves Pac-Man and one leaves Neon, they cross
## and each enters the other body. Enter skips. Emits `finished` once.
##
## It also sounds: thunder at the strike, a small blip under every character of
## Pac-Man's lines, and a power-up note when the lightning reaches his machine -
## all made from numbers (procedural_audio.gd), and silent from the skip on.
##
## The timeline is a Sequencer (scripts/logic/sequencer.gd) fed with
## CineTiming.INTRO_BEATS; every beat is drawn from the time since it started.
## The way of the energy is CableRoute.strike().

signal finished

const Art = preload("res://scripts/game/cutscene_art.gd")
const ArcadeView = preload("res://scripts/game/arcade_view.gd")
const Painter = preload("res://scripts/game/painter.gd")
const Sequencer = preload("res://scripts/logic/sequencer.gd")
const Progress = preload("res://scripts/logic/progress.gd")
const Cine = preload("res://scripts/logic/cine_timing.gd")
const Plan = preload("res://scripts/logic/arcade_plan.gd")
const Route = preload("res://scripts/logic/cable_route.gd")
const Cam = preload("res://scripts/logic/shot_camera.gd")
const Sound = preload("res://scripts/game/procedural_audio.gd")

const BEATS := Cine.INTRO_BEATS
const SCREEN := Vector2(1280, 720)
const SKIP_GUARD := 0.3
const FADE_OUT := 0.9

const CAP_ATTRACT := "STARLIGHT ARCADE. MIDNIGHT."
const CAP_SWAP := "Their souls swapped places."
const CAP_CATCH := "Catch him and take your body back."
const SAY_FREE := "Finally... FREE!"
const SAY_LAUGH := "Ha ha!"

## Outside: the camera sinks from the storm clouds to the whole building.
const CAM_SKY := Vector3(640, 140, 1.0)
const CAM_STREET := Vector3(640, 236, 1.0)
## Inside: how close the camera follows the energy.
const FOLLOW_ZOOM := 1.8
## The height the following camera leans towards, and by how much: it goes
## down the wall with the energy, but not all the way.
const FOLLOW_LEVEL := 400.0
const FOLLOW_LEAN := 0.35
const FOLLOW_MIN_X := 470.0
const FOLLOW_MAX_X := 880.0
const ENERGY := Color(0.7, 0.95, 1.0)
## When the clouds light up from inside (seconds, before the strike).
const FAR_FLASHES := [1.25, 1.4, 2.65]

# The zoomed view of the cabinet's screen.
const VIEW := Rect2(170, 120, 940, 480)
const PAC_HOME := Vector2(430, 385)
const NEON_HOME := Vector2(850, 385)
const BODY_R := 100.0
## How far the two copies swing apart while they cross.
const COPY_BOW := 80.0

var font: Font
var seq
var view
var done := false
var demo := false   # demos run without input: no skip hint
var thunder_played := false
var power_played := false     ## true once the machine's power-up note has rung
var talk_played := 0          ## how many speech blips the lines have brought out
var audio_on := false         ## true while one of the cutscene's cues is sounding
var neon_alpha := 0.3
var thunder: AudioStreamPlayer
var talk: AudioStreamPlayer   ## the blip under Pac-Man's typed lines
var power: AudioStreamPlayer  ## the note as the machine takes the lightning
var strike_route := PackedVector2Array()
var cam_screen := Vector3(640, 360, 1.0)
var _blip_free := 0           ## characters of SAY_FREE blipped out so far
var _blip_laugh := 0          ## ... and of SAY_LAUGH


func setup(shared_font: Font) -> void:
	font = shared_font
	seq = Sequencer.new(BEATS)
	# Neon is faint while he has no pieces of his body back.
	var p := Progress.new()
	neon_alpha = p.hall_opacity()
	strike_route = Route.strike()
	cam_screen = Cam.fit(Plan.screen_rect(Plan.HOME), Rect2(Vector2.ZERO, SCREEN))
	view = ArcadeView.new(font)
	view.attract_cabinet = Plan.HOME
	view.power[Plan.HOME] = 1.0


func _ready() -> void:
	if seq == null:
		setup(ThemeDB.fallback_font)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	thunder = AudioStreamPlayer.new()
	thunder.stream = _make_thunder()
	thunder.volume_db = -4.0
	add_child(thunder)
	talk = AudioStreamPlayer.new()
	talk.stream = Sound.blip()
	talk.volume_db = -10.0
	add_child(talk)
	power = AudioStreamPlayer.new()
	power.stream = Sound.power_up()
	power.volume_db = -7.0
	add_child(power)


## Enter (after a short guard) or a direct call ends the cutscene.
func skip() -> void:
	seq.skip()
	_check_done()


func _check_done() -> void:
	if not done and seq.is_finished():
		done = true
		_stop_audio()
		finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or done:
		return
	if seq.time > SKIP_GUARD and key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		skip()


func _process(delta: float) -> void:
	if done:
		return
	seq.advance(minf(delta, 0.05))
	if not thunder_played and seq.has_reached("strike") and not seq.skipped:
		thunder_played = true
		if thunder != null and is_inside_tree():
			thunder.play()
	_audio_cues()
	queue_redraw()
	_check_done()


## The cutscene's own cues beyond the thunder: a short blip for every character
## Pac-Man types, and the power-up note when the lightning reaches his machine.
## Each fires on its edge - never again while it holds, never per frame. Like
## the thunder, outside the tree (a test) the counts run but nothing plays.
func _audio_cues() -> void:
	if seq.skipped:
		return
	var f: float = seq.time_in("swap") - Cine.beat_length(BEATS, "swap")
	if f > 0.2 and f < 1.9:
		var typed := mini(int((f - 0.2) * 24.0), SAY_FREE.length())
		while _blip_free < typed:
			if SAY_FREE[_blip_free] != " ":
				talk_played += 1
				_play_cue(talk, 1.0)
			_blip_free += 1
	elif f >= 2.0 and f < Cine.FREE_RUN + 0.2:
		var typed := mini(int((f - 2.0) * 24.0), SAY_LAUGH.length())
		while _blip_laugh < typed:
			if SAY_LAUGH[_blip_laugh] != " ":
				talk_played += 1
				_play_cue(talk, 0.8)
			_blip_laugh += 1
	if not power_played and seq.current() == "surge" \
			and seq.beat_time() >= Cine.SURGE_RUN_END:
		power_played = true
		_play_cue(power, 1.0)


## One cue sounding at `pitch` (outside the tree only the flag is kept).
func _play_cue(player: AudioStreamPlayer, pitch: float) -> void:
	audio_on = true
	if player != null and is_inside_tree():
		player.pitch_scale = pitch
		player.play()


## Everything falls silent with the cutscene - skipped or run to its end.
func _stop_audio() -> void:
	audio_on = false
	for player in [thunder, talk, power]:
		if player != null and player.is_inside_tree():
			player.stop()


## A low rumble with a crack at the start, made from noise.
static func _make_thunder() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 2.2)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var low := 0.0
	for i in n:
		var t := float(i) / rate
		low = low * 0.985 + rng.randf_range(-1.0, 1.0) * 0.015
		var crack := rng.randf_range(-1.0, 1.0) * exp(-t * 28.0)
		var rumble := low * 9.0 * exp(-t * 1.6) * (0.6 + 0.4 * sin(t * 13.0))
		data.encode_s16(i * 2, int(clampf(crack * 0.7 + rumble * 0.6, -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	if seq == null:
		return
	var bt: float = seq.beat_time()
	match seq.current():
		"attract":
			_draw_outside(bt)
		"strike":
			_draw_strike(bt)
		"surge":
			_draw_surge(bt)
		"swap", "free", "catch":
			_draw_swap(seq.time_in("swap"))
	# Fade to black at the very end (the app fades the next screen in).
	var left: float = seq.total() - seq.time
	if left < FADE_OUT:
		draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0, 0, 0, 1.0 - left / FADE_OUT))
	if bt > 0.0 and not done and not demo:
		draw_string(font, Vector2(0, 708), "ENTER: SKIP", HORIZONTAL_ALIGNMENT_RIGHT,
				SCREEN.x - 20, 8, Color(0.45, 0.5, 0.65, 0.8))


## The camera outside: it sinks from the clouds to the building while the
## caption types, and stays there for the strike.
func _street_cam() -> Vector3:
	var sink: float = Cine.soft(seq.time / Cine.beat_length(BEATS, "attract"))
	return Cam.mix(CAM_SKY, CAM_STREET, sink)


## Beat 1: the stormy night, seen from the street.
func _draw_outside(bt: float) -> void:
	var far := 0.0
	for at in FAR_FLASHES:
		far = maxf(far, clampf(1.0 - absf(bt - at) * 9.0, 0.0, 1.0))
	view.cam = _street_cam()
	view.time = seq.time
	view.outside = 1.0
	view.sky_flash = far * 0.42
	view.xray = []
	view.draw_back(self)
	view.draw_front(self)
	# Typed out from 0.4 s on (a negative count would mean "all of it").
	Art.caption(self, font, CAP_ATTRACT, maxi(0, int((bt - 0.4) * 20.0)), clampf(bt * 3.0, 0.0, 1.0))


## A ball of lightning at `p` (world units), crackling.
func _energy_ball(p: Vector2, r: float) -> void:
	Art.glow(self, p, r, ENERGY)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seq.time * 30.0) * 13 + 5
	for i in 4:
		var dir := Vector2.from_angle(rng.randf_range(0.0, TAU))
		Art.zap(self, p + dir * r * 0.6, p + dir * r * rng.randf_range(2.6, 4.6),
				rng.randi(), Color(ENERGY, 0.9), r * 0.16, 0.3, 5)


## Beat 2: the bolt comes down on the rod. Two strokes, the sky goes white,
## then the energy sits on the tip of the rod.
func _draw_strike(bt: float) -> void:
	var shake := maxf(0.0, 1.0 - bt / 0.7)
	var cam := _street_cam()
	cam.x += sin(bt * 91.0) * 7.0 * shake
	cam.y += cos(bt * 73.0) * 5.0 * shake
	var stroke := 0
	if bt < 0.16:
		stroke = 1
	elif bt > 0.22 and bt < Cine.BOLT_TIME:
		stroke = 2
	var glare := 0.0
	if bt < 0.07:
		glare = 0.12
	elif bt < 0.16:
		glare = 0.5
	else:
		var f := 1.0 - Cine.ramp(bt, 0.16, 1.0)
		glare = 0.34 * f * f
	view.cam = cam
	view.time = seq.time
	view.outside = 1.0
	view.sky_flash = clampf(glare * 1.6 + (0.45 if stroke > 0 else 0.0), 0.0, 1.0)
	# The neon sign jumps and stutters.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(bt * 24.0) + 3
	view.sign_power = 1.0 if bt > 1.2 else rng.randf_range(0.15, 1.6)
	view.draw_back(self)
	view.begin(self)
	view.lit(self, PackedVector2Array([Plan.ROD_TIP, Plan.ROD_TIP + Vector2(0, 12.0 * Cine.ramp(bt, 0.1, 1.5))]),
			ENERGY)
	_energy_ball(Plan.ROD_TIP, 5.0 + 2.5 * Cine.ramp(bt, 0.05, 0.5) + sin(bt * 40.0))
	view.end(self)
	view.draw_front(self)
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.86, 0.94, 1.0, glare))
	if stroke > 0:
		view.begin(self)
		var from := Plan.ROD_TIP + Vector2(-190.0 + 70.0 * stroke, -330.0)
		var mid := from.lerp(Plan.ROD_TIP, 0.45) + Vector2(36.0 - 30.0 * stroke, 0.0)
		Art.zap(self, from, mid, 2026 + stroke, Color(0.6, 0.88, 1.0), 5.0, 0.2, 7)
		Art.zap(self, mid, Plan.ROD_TIP, 3033 + stroke, Color(0.6, 0.88, 1.0), 5.0, 0.2, 7)
		# Side branches that die out in the air.
		Art.zap(self, mid, mid + Vector2(-150.0, 96.0), 41 + stroke, Color(0.6, 0.88, 1.0, 0.8), 1.8, 0.22, 6)
		Art.zap(self, from.lerp(mid, 0.5), from.lerp(mid, 0.5) + Vector2(170.0, 70.0), 57 + stroke,
				Color(0.6, 0.88, 1.0, 0.7), 1.5, 0.25, 6)
		view.end(self)
	view.sign_power = 1.0


## The camera inside: on the energy, a little ahead of it, steadied.
func _follow_cam(k: float) -> Vector3:
	var c := Vector2.ZERO
	for j in 7:
		c += Route.point_at(strike_route, clampf(k + (j - 2) * 0.02, 0.0, 1.0))
	c /= 7.0
	# Never so far left or right that the picture is mostly the night outside.
	return Vector3(clampf(c.x, FOLLOW_MIN_X, FOLLOW_MAX_X), lerpf(c.y, FOLLOW_LEVEL, FOLLOW_LEAN), FOLLOW_ZOOM)


## Beat 3: the front wall fades, the camera follows the energy through the
## wiring to the Pac-Man machine's socket and cord, and pushes into its screen.
func _draw_surge(bt: float) -> void:
	var length: float = Cine.beat_length(BEATS, "surge")
	var k: float = Cine.surge_progress(bt)
	var cam := Cam.mix(CAM_STREET, _follow_cam(k), Cine.soft(Cine.ramp(bt, 0.0, 1.5)))
	if bt > Cine.SURGE_PUSH:
		cam = Cam.mix(cam, cam_screen, Cine.soft(Cine.ramp(bt, Cine.SURGE_PUSH, length)))
	var flare: float = Cine.ramp(bt, Cine.SURGE_RUN_END - 0.05, Cine.SURGE_RUN_END + 0.25)
	view.cam = cam
	view.time = seq.time
	view.outside = 1.0 - Cine.soft(Cine.ramp(bt, 0.1, Cine.SURGE_REVEAL))
	view.sky_flash = 0.0
	view.xray = [Plan.HOME]
	view.draw_back(self)
	view.begin(self)
	view.lit(self, Route.head(strike_route, k), ENERGY)
	if k < 1.0:
		_energy_ball(Route.point_at(strike_route, k), 5.5 * Cam.mark_scale(cam.z))
	if flare > 0.0:
		# The machine takes the hit: its screen goes white.
		var s := Plan.screen_rect(Plan.HOME)
		for g in 3:
			draw_rect(s.grow(4.0 + 6.0 * g), Color(ENERGY, 0.12 * flare))
		draw_rect(s, Color(0.9, 0.97, 1.0, flare))
	view.end(self)
	view.draw_front(self)
	var white: float = Cine.ramp(bt, length - 0.4, length - 0.05)
	if white > 0.0:
		draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.9, 0.97, 1.0, white))


## The zoomed view into the screen, from the first frame of the soul swap until
## the end of the cutscene. `s` is the time since the swap beat began.
func _draw_swap(s: float) -> void:
	# --- the black screen, with a little maze behind the two of them
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.02, 0.02, 0.04))
	draw_rect(VIEW, Color.BLACK)
	var blue := Color(0.13, 0.13, 0.87, 0.55)
	draw_rect(Rect2(VIEW.position + Vector2(20, 20), Vector2(VIEW.size.x - 40, 8)), blue)
	draw_rect(Rect2(VIEW.position + Vector2(20, VIEW.size.y - 28), Vector2(VIEW.size.x - 40, 8)), blue)
	for i in 20:
		var dx := VIEW.position.x + 60.0 + i * 46.0
		draw_circle(Vector2(dx, VIEW.end.y - 70), 3.0, Color(1, 0.85, 0.7, 0.5))

	# --- state of the two bodies
	var pac_pos := PAC_HOME
	var neon_pos := NEON_HOME
	var f: float = s - Cine.beat_length(BEATS, "swap")   # time since the "free" beat began
	# 1 while a body stands empty: its copy is out and the other not yet in.
	var empty: float = Cine.ramp(s, Cine.SWAP_LEAVE, Cine.SWAP_LEAVE + 0.4) \
			* (1.0 - Cine.ramp(s, Cine.SWAP_DONE - 0.1, Cine.SWAP_DONE + 0.2))
	var swapped: float = Cine.ramp(s, Cine.SWAP_DONE - 0.1, Cine.SWAP_DONE + 0.3)
	var alpha: float = lerpf(1.0, neon_alpha, Cine.ramp(s, Cine.SWAP_DONE + 0.1, Cine.SWAP_DONE + 1.0))
	var bob := sin(s * 3.0) * 4.0 * (1.0 - empty) + 7.0 * empty
	var shock := s > Cine.SWAP_SHOCK and s < Cine.SWAP_LEAVE + 0.2
	var jolt := Vector2.ZERO
	if shock:
		jolt = Vector2(sin(s * 97.0), cos(s * 83.0)) * 3.0
	var pac_mode := "side"
	if f > 0.15 and f < Cine.FREE_RUN:
		pac_mode = "front"
	elif f >= Cine.FREE_RUN:
		pac_mode = "run"
		var u: float = f - Cine.FREE_RUN
		pac_pos.x -= 500.0 * u + 250.0 * u * u
	var catch_t: float = f - Cine.beat_length(BEATS, "free")
	if catch_t > 0.2:
		var k: float = Cine.soft(Cine.ramp(catch_t, 0.2, 1.2))
		neon_pos.x = lerpf(NEON_HOME.x, 640.0, k)

	# --- Neon: blank while his copy is out, faint once Pac-Man's is in
	var neon_at := neon_pos + Vector2(0, bob) - jolt
	var yellowed: float = Cine.ramp(s, Cine.SWAP_DONE - 0.1, Cine.SWAP_DONE + 0.15) \
			* (1.0 - Cine.ramp(s, Cine.SWAP_DONE + 0.3, Cine.SWAP_DONE + 1.2))
	if yellowed > 0.0:
		for k in 5:
			draw_circle(neon_at, BODY_R * (1.1 + 0.08 * k), Color(Art.YELLOW, 0.07 * yellowed))
		draw_arc(neon_at, BODY_R * 1.14, 0.0, TAU, 56, Color(Art.YELLOW, 0.8 * yellowed), 4.0)
	var neon_body := Color(Art.CYAN.darkened(0.5 * empty), alpha)
	Painter.spirit(self, neon_at, BODY_R * 1.05, Vector2.LEFT * (1.0 - empty), s if empty < 0.5 else 0.0,
			neon_body, Color(1, 1, 1, alpha).lerp(neon_body.darkened(0.3), empty),
			Color(Painter.PUPIL_DARK, alpha).lerp(neon_body.darkened(0.3), empty))

	# --- Pac-Man: slack while his copy is out, in a cyan halo once Neon's is in
	var pac_at := pac_pos + Vector2(0, -bob if empty <= 0.0 else bob) + jolt
	if swapped > 0.0:
		Art.cyan_aura(self, pac_at, BODY_R, s, swapped)
	match pac_mode:
		"front":
			var talking := 0.0
			if f < 1.9 or (f > 2.0 and f < Cine.FREE_RUN):
				talking = absf(sin(f * 14.0))
			Art.pac_front(self, pac_at, BODY_R, talking)
		"run":
			Art.draw_escapee(self, pac_pos, BODY_R, Vector2.LEFT, s)
		_:
			var mouth := lerpf(0.25 + 0.2 * sin(s * 6.0), 0.03, empty)
			if shock:
				mouth = 0.9
			Painter.critter(self, pac_at, BODY_R, Vector2.RIGHT, s, mouth,
					Art.YELLOW.darkened(0.5 * empty), Painter.EYE_WHITE, Painter.PUPIL_DARK)

	# --- the lightning in the machine, then the two ghost copies
	if shock:
		_shock_arcs(s, pac_at, neon_at)
	_copies(s)

	# --- white fade-in from the flash, bezel on top, scanlines
	_bezel()
	Art.scanlines(self, VIEW, 0.14)
	if s < 0.6:
		draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.9, 0.97, 1.0, 1.0 - s / 0.6))

	# --- speech and captions
	if f > 0.2 and f < 1.9:
		Art.bubble(self, font, SAY_FREE, Vector2(430, 195), Vector2(430, 290), int((f - 0.2) * 24.0))
	elif f >= 2.0 and f < Cine.FREE_RUN + 0.2:
		Art.bubble(self, font, SAY_LAUGH, Vector2(430, 205), Vector2(430, 290), int((f - 2.0) * 24.0))
	if s > Cine.SWAP_CAPTION and f < Cine.FREE_RUN + 0.1:
		Art.caption(self, font, CAP_SWAP, int((s - Cine.SWAP_CAPTION) * 22.0))
	elif catch_t > 0.3:
		Art.caption(self, font, CAP_CATCH, int((catch_t - 0.3) * 22.0))


func _bezel() -> void:
	var col := Color(0.07, 0.07, 0.16)
	draw_rect(Rect2(0, 0, SCREEN.x, VIEW.position.y), col)
	draw_rect(Rect2(0, VIEW.end.y, SCREEN.x, SCREEN.y - VIEW.end.y), col)
	draw_rect(Rect2(0, 0, VIEW.position.x, SCREEN.y), col)
	draw_rect(Rect2(VIEW.end.x, 0, SCREEN.x - VIEW.end.x, SCREEN.y), col)
	draw_rect(VIEW.grow(6), Color(0.02, 0.02, 0.05), false, 12.0)
	draw_rect(VIEW.grow(18), Color(0.16, 0.16, 0.36), false, 3.0)


## The strike is in the machine: arcs crawl over both bodies and jump between
## them.
func _shock_arcs(s: float, pac_at: Vector2, neon_at: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s * 24.0) * 31 + 7
	var col := Color(ENERGY, 0.9)
	for body in [pac_at, neon_at]:
		for i in 3:
			var a := rng.randf_range(0.0, TAU)
			var b := a + rng.randf_range(0.6, 1.5)
			Art.zap(self, body + Vector2.from_angle(a) * BODY_R * 1.04,
					body + Vector2.from_angle(b) * BODY_R * 1.04, rng.randi(), col, 2.5, 0.3, 6)
	if rng.randf() < 0.7:
		Art.zap(self, pac_at + Vector2(BODY_R, rng.randf_range(-40, 40)),
				neon_at + Vector2(-BODY_R, rng.randf_range(-40, 40)), rng.randi(), col, 3.0, 0.14, 9)


## The ghost copies: one leaves Pac-Man, one leaves Neon; they rise, cross
## (Pac-Man's above, Neon's below) and sink into the other body.
func _copies(s: float) -> void:
	if s <= Cine.SWAP_LEAVE or s >= Cine.SWAP_DONE + 0.5:
		return
	# Faded copies behind each of them show where they came from.
	for j in range(5, -1, -1):
		var ts := s - j * 0.07
		var fade := 1.0 if j == 0 else 0.2 * (1.0 - j / 6.0)
		var pc: Dictionary = Cine.swap_copy(ts, PAC_HOME, NEON_HOME, COPY_BOW)
		var nc: Dictionary = Cine.swap_copy(ts, NEON_HOME, PAC_HOME, -COPY_BOW)
		Art.neon_copy(self, nc["pos"], BODY_R * 1.05 * nc["size"], Vector2.LEFT, ts, nc["alpha"] * fade)
		Art.pac_copy(self, pc["pos"], BODY_R * pc["size"], Vector2.RIGHT, 0.22 + 0.16 * sin(ts * 7.0),
				pc["alpha"] * fade)
	# The crossing: a spark where the two pass each other.
	var meet := (Cine.SWAP_CROSS + Cine.SWAP_ENTER) * 0.5
	var cross := clampf(1.0 - absf(s - meet) * 3.0, 0.0, 1.0)
	if cross > 0.0:
		var c := (PAC_HOME + NEON_HOME) * 0.5 + Vector2(0, -Cine.SWAP_RISE)
		for i in 8:
			var d := Vector2.from_angle(i * TAU / 8.0 + s)
			draw_line(c + d * 10.0, c + d * (20.0 + 22.0 * cross), Color(1, 1, 1, cross), 3.0)
	# Entering: a ring in the copy's colour on the body it goes into.
	var enter := clampf(1.0 - absf(s - Cine.SWAP_DONE) * 3.0, 0.0, 1.0)
	if enter > 0.0:
		var rings := [[NEON_HOME, Art.YELLOW], [PAC_HOME, Art.CYAN]]
		for ring in rings:
			var at: Vector2 = ring[0]
			var col: Color = ring[1]
			draw_circle(at, BODY_R * (0.6 + 0.8 * (1.0 - enter)), Color(col, 0.3 * enter))
			draw_arc(at, BODY_R * (1.0 + 0.5 * (1.0 - enter)), 0, TAU, 48,
					Color(col.lerp(Color.WHITE, 0.5), enter), 4.0)
