extends Node2D
## The cutscene after a machine is beaten (~14 s), the same for every pair of
## machines. Pac-Man shouts a line at the camera and dives into the machine's
## circuit board; he runs along a trace to the power plug. The camera pulls
## back to a wide shot of the arcade in which both the machine he leaves and
## the one he flees to stand. He runs out along the machine's own short cord
## into its wall socket, through the building's wiring inside wall and floor
## to the target's socket, and along that machine's cord into it. Neon follows
## and one more piece of his BODY comes back; the target machine powers on and
## the camera pushes into its screen: its name. After the last machine the way
## leads back to machine 1 and the screen says THE END. Enter skips. Emits
## `finished` once.
##
## It also sounds: a small blip under every character of Pac-Man's shouted
## line, and its own rising note when he reaches the target machine and it
## powers on - all made from numbers (procedural_audio.gd), silent after a skip.
##
## Timings: CineTiming.ESCAPE_BEATS; the way: CableRoute.journey(from, to).

signal finished

const Art = preload("res://scripts/game/cutscene_art.gd")
const ArcadeView = preload("res://scripts/game/arcade_view.gd")
const Painter = preload("res://scripts/game/painter.gd")
const Sequencer = preload("res://scripts/logic/sequencer.gd")
const Progress = preload("res://scripts/logic/progress.gd")
const Registry = preload("res://scripts/logic/machine_registry.gd")
const EscapeLines = preload("res://scripts/logic/escape_lines.gd")
const Cine = preload("res://scripts/logic/cine_timing.gd")
const Plan = preload("res://scripts/logic/arcade_plan.gd")
const Route = preload("res://scripts/logic/cable_route.gd")
const Cam = preload("res://scripts/logic/shot_camera.gd")
const Sound = preload("res://scripts/game/procedural_audio.gd")

const BEATS := Cine.ESCAPE_BEATS
const SCREEN := Vector2(1280, 720)
const SKIP_GUARD := 0.3
const FADE_OUT := 0.5

const PAC_TIME := Cine.PAC_TIME        # Pac-Man's run from cabinet to cabinet
const NEON_DELAY := Cine.NEON_DELAY    # Neon starts a moment later
const FILL_AT := Cine.FILL_AT          # Neon arrives: the piece comes back
const CAPTION_AT := Cine.CAPTION_AT
const CAPTION := "A piece of you came back."
const TAG := "MACHINE %d"
const END_TEXT := "THE END"

const LIT := Color(1.0, 0.9, 0.25)
## The wide shot never comes closer than this.
const WIDE_MAX_ZOOM := 2.0

var font: Font
var seq
var view
var done := false
var demo := false
var pieces_before := 0
var from_index := 0
var to_index := 1
## The cabinet the way ends in: `to_index`, or machine 1 after the last one.
var target := 1
var neon_alpha := 0.3
var line := ""

## The cutscene's own cues (see _audio_cues): counts run even outside the tree,
## where nothing plays - like the intro's thunder flag.
var talk_played := 0            ## how many speech blips the line has brought out
var activation_played := false  ## true once the target machine's wake note rang
var audio_on := false           ## true while one of the cutscene's cues is sounding
var talk: AudioStreamPlayer     ## the blip under Pac-Man's typed line
var wake_cue: AudioStreamPlayer ## the note as the target machine powers on
var _blip_seen := 0           ## characters of `line` blipped out so far

## The whole way, CPU to CPU, in world units; `cable` is the part between the
## two cabinets (cord, wall wiring, cord); `boards` are the two circuit boards
## at its ends.
var path := PackedVector2Array()
var path_len := PackedFloat32Array()
var cable := PackedVector2Array()
var boards: Array = []     # [{index, rect}]
## Shares of the way at the first board's plug and where the cable starts.
var k_plug := 0.0
var k_cable := 0.0
## The part of the arcade the wide shot is about: both machines and the cable.
var focus := Rect2()
var cam_board := Vector3(640, 360, 1.0)
var cam_wide := Vector3(640, 360, 1.0)
var cam_screen := Vector3(640, 360, 1.0)


## `before` is the number of BODY pieces Neon had before this win.
func setup(shared_font: Font, before: int, from_machine: int, to_machine: int,
		is_demo := false) -> void:
	font = shared_font
	pieces_before = before
	from_index = from_machine
	to_index = to_machine
	demo = is_demo
	seq = Sequencer.new(BEATS)
	var p := Progress.new()
	p.pieces = before
	neon_alpha = p.hall_opacity()
	line = EscapeLines.for_machine(from_machine)
	target = Plan.destination(to_machine)
	_build_world()


func _ready() -> void:
	if seq == null:
		setup(ThemeDB.fallback_font, 0, 0, 1)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	talk = AudioStreamPlayer.new()
	talk.stream = Sound.blip()
	talk.volume_db = -10.0
	add_child(talk)
	wake_cue = AudioStreamPlayer.new()
	wake_cue.stream = Sound.activate()
	wake_cue.volume_db = -7.0
	add_child(wake_cue)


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
	_audio_cues()
	queue_redraw()
	_check_done()


## The cutscene's own cues: a short blip for every character of Pac-Man's line
## as it types out, and the wake note when he reaches the target machine and it
## powers on. Each fires on its edge - never again while it holds, never per
## frame; a skip cuts them off (see _check_done).
func _audio_cues() -> void:
	if seq.skipped:
		return
	if seq.current() == "bubble":
		var bt: float = seq.beat_time()
		if bt > 1.0:
			var typed := mini(int((bt - 1.0) * 24.0), line.length())
			while _blip_seen < typed:
				if line[_blip_seen] != " ":
					talk_played += 1
					_play_cue(talk, 1.0)
				_blip_seen += 1
	var arrive: float = Cine.beat_length(BEATS, "dive") + PAC_TIME
	if not activation_played and seq.time_in("dive") >= arrive:
		activation_played = true
		_play_cue(wake_cue, 1.0)


## One cue sounding (outside the tree only the flag is kept).
func _play_cue(player: AudioStreamPlayer, pitch: float) -> void:
	audio_on = true
	if player != null and is_inside_tree():
		player.pitch_scale = pitch
		player.play()


## Everything falls silent with the cutscene - skipped or run to its end.
func _stop_audio() -> void:
	audio_on = false
	for player in [talk, wake_cue]:
		if player != null and player.is_inside_tree():
			player.stop()


# -------------------------------------------------------------------- world

## The way and the three camera positions: on the first board, the wide shot
## with both machines and the whole cable, and the target's screen.
func _build_world() -> void:
	var inside := Plan.inner_wire(from_index)
	cable = Route.between(from_index, to_index)
	path = Route.journey(from_index, to_index)
	path_len = PackedFloat32Array([0.0])
	for i in range(1, path.size()):
		path_len.append(path_len[i - 1] + path[i].distance_to(path[i - 1]))
	k_plug = Route.share_at(path, Plan.TRACE_UV.size() - 1)
	k_cable = Route.share_at(path, inside.size() - 1)
	boards = [{"index": from_index, "rect": Plan.board_rect(from_index)},
			{"index": target, "rect": Plan.board_rect(target)}]
	var wide := Route.bounds(cable).merge(Plan.cabinet_rect(from_index)).merge(Plan.cabinet_rect(target))
	focus = wide.grow_individual(16.0, 26.0, 16.0, 16.0)
	cam_board = Cam.fit(Plan.board_rect(from_index).grow(2.0))
	cam_wide = Cam.fit(focus, Cam.SAFE, WIDE_MAX_ZOOM)
	cam_screen = Cam.fit(Plan.screen_rect(target), Rect2(Vector2.ZERO, SCREEN))
	view = ArcadeView.new(font)
	view.xray = [from_index, target]
	if to_index < 0:
		# The last way leads home: machine 1 wakes in Neon's colour.
		view.colors[target] = Art.CYAN


## Point at `k` (0..1) along the whole route.
func _along(k: float) -> Vector2:
	if k <= 0.0:
		return path[0]
	if k >= 1.0:
		return path[path.size() - 1]
	var d := k * path_len[path_len.size() - 1]
	for i in range(1, path.size()):
		if d <= path_len[i]:
			var seg := path_len[i] - path_len[i - 1]
			return path[i - 1].lerp(path[i], 0.0 if seg <= 0.0 else (d - path_len[i - 1]) / seg)
	return path[path.size() - 1]


## The route from its start up to `k`, as a polyline.
func _subpath(k: float) -> PackedVector2Array:
	return Route.head(path, k)


func _machine_color(index: int) -> Color:
	return Registry.entry(index).get("color", Color.WHITE)


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	if seq == null:
		return
	var bt: float = seq.beat_time()
	var filled := pieces_before
	var flash := 0.0
	var caption := false
	match seq.current():
		"bubble":
			_draw_closeup(bt)
		"dive":
			_draw_dive(bt)
		"travel":
			_draw_world(cam_wide, seq.time_in("dive"))
			if bt >= FILL_AT:
				filled += 1
				flash = clampf(1.0 - (bt - FILL_AT) / 0.6, 0.0, 1.0)
			if bt >= CAPTION_AT:
				Art.caption(self, font, CAPTION, int((bt - CAPTION_AT) * 22.0))
		"wake":
			filled += 1
			caption = _draw_wake(bt)
			if caption:
				Art.caption(self, font, CAPTION)
	if seq.current() != "":
		Art.body_meter(self, font, filled, Registry.STORY_COUNT, flash)
	var left: float = seq.total() - seq.time
	if left < FADE_OUT:
		draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0, 0, 0, 1.0 - left / FADE_OUT))
	if not demo and not done:
		draw_string(font, Vector2(0, 708), "ENTER: SKIP", HORIZONTAL_ALIGNMENT_RIGHT,
				SCREEN.x - 20, 8, Color(0.45, 0.5, 0.65, 0.8))


## The beaten machine's screen, close up.
func _screen_scene(index: int, flare: float) -> void:
	var col := _machine_color(index)
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.02, 0.02, 0.05))
	draw_rect(Rect2(60, 30, 1160, 660), Color(0.07, 0.07, 0.16))
	draw_rect(Rect2(60, 30, 1160, 660), Color(col, 0.6), false, 4.0)
	var screen := Rect2(110, 80, 1060, 560)
	draw_rect(screen, Color(col.r * 0.1, col.g * 0.1, col.b * 0.1))
	for i in 12:
		draw_line(Vector2(screen.position.x, screen.position.y + i * 50.0),
				Vector2(screen.end.x, screen.position.y + i * 50.0), Color(col, 0.08), 1.0)
	for i in 22:
		draw_line(Vector2(screen.position.x + i * 50.0, screen.position.y),
				Vector2(screen.position.x + i * 50.0, screen.end.y), Color(col, 0.08), 1.0)
	draw_string(font, Vector2(screen.position.x, screen.position.y + 54), "LEVEL CLEAR",
			HORIZONTAL_ALIGNMENT_CENTER, screen.size.x, 16, Color(col, 0.55))
	Art.scanlines(self, screen, 0.14)
	if flare > 0.0:
		draw_rect(screen, Color(1, 1, 0.9, flare))


func _draw_closeup(bt: float) -> void:
	_screen_scene(from_index, 0.0)
	var home := Vector2(640, 410)
	var r := 110.0
	if bt < 0.8:
		# Runs in from the left, chomping, and stops.
		var k := clampf(bt / 0.7, 0.0, 1.0)
		k = 1.0 - (1.0 - k) * (1.0 - k)
		Art.draw_escapee(self, home + Vector2(lerpf(-560.0, 0.0, k), 0), r, Vector2.RIGHT, bt)
	else:
		var hop := -sin(clampf((bt - 0.8) / 0.25, 0.0, 1.0) * PI) * 22.0
		var talk := 0.0
		if bt > 1.0 and bt < 1.0 + line.length() / 24.0:
			talk = absf(sin(bt * 14.0))
		Art.pac_front(self, home + Vector2(0, hop), r, talk)
	if bt > 1.0:
		Art.bubble(self, font, line, Vector2(880, 205), Vector2(715, 330), int((bt - 1.0) * 24.0))


## Into the screen, then onto the board behind it; from the plug on the
## camera pulls back until both machines are in the picture.
func _draw_dive(bt: float) -> void:
	if bt < Cine.DIVE_IN:
		var u: float = bt / Cine.DIVE_IN
		_screen_scene(from_index, u * 0.6)
		Art.pac_front(self, Vector2(640, 410).lerp(Vector2(640, 350), u), lerpf(110.0, 24.0, u * u), 0.0)
	else:
		var length: float = Cine.beat_length(BEATS, "dive")
		_draw_world(Cam.mix(cam_board, cam_wide, Cine.soft(Cine.ramp(bt, Cine.DIVE_PULL, length))), bt)
	var flash := clampf(1.0 - absf(bt - Cine.DIVE_IN) / 0.25, 0.0, 1.0)
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(1, 1, 0.9, flash))


## How bright every machine is `t` seconds after the dive began: the beaten
## ones glow faintly, the one Pac-Man leaves flickers and dies down, the
## target comes on when he arrives.
func _set_power(t: float, pac_k: float) -> void:
	var arrive: float = Cine.beat_length(BEATS, "dive") + PAC_TIME
	for i in Registry.count():
		var p: float = ArcadeView.POWER_BEATEN if i < from_index else ArcadeView.POWER_OFF
		if i == target:
			p = ArcadeView.POWER_OFF
			if t >= arrive:
				var on: float = Cine.ramp(t, arrive, arrive + 0.9)
				if on < 1.0:
					var rng := RandomNumberGenerator.new()
					rng.seed = int(t * 30.0) + 11
					on *= 0.35 + 0.65 * rng.randf()
				p = maxf(p, on)
		elif i == from_index:
			if pac_k < k_cable:
				# Losing its tenant: a nervous flicker.
				p = 0.5 + 0.4 * absf(sin(t * 23.0))
			else:
				p = lerpf(0.6, ArcadeView.POWER_BEATEN, Cine.ramp(t, Cine.beat_length(BEATS, "dive"),
						Cine.beat_length(BEATS, "dive") + 1.2))
		view.power[i] = p


## The arcade through `cam`, `t` seconds after the dive began: the way is lit
## in yellow as far as Pac-Man has come and in cyan as far as Neon has.
func _draw_world(cam: Vector3, t: float) -> void:
	var pac_k: float = Cine.escape_progress(t, k_plug, k_cable)
	var neon_k: float = Cine.escape_progress(t - NEON_DELAY, k_plug, k_cable)
	var arrive: float = Cine.beat_length(BEATS, "dive") + PAC_TIME
	view.cam = cam
	view.time = seq.time
	_set_power(t, pac_k)
	view.draw_back(self)
	view.begin(self)
	var m: float = Cam.mark_scale(cam.z)
	# How much of a wide shot this is: 1 in the wide shot, 0 in the close-ups.
	var show: float = 1.0 - Cine.ramp(cam.z, cam_wide.z * 1.4, cam_wide.z * 2.4)
	if show > 0.0:
		# The rest of the arcade steps back and the way from one machine to
		# the other shows faintly, so the eye knows where to go.
		_dim_outside(focus, 0.5 * show)
		draw_polyline(cable, Color(0.66, 0.66, 0.86, 0.4 * show), 1.2 * m)
	view.lit(self, _subpath(pac_k), LIT)
	if neon_k > 0.0:
		var behind := _subpath(neon_k)
		draw_polyline(behind, Color(Art.CYAN, 0.3), 5.0 * m)
		draw_polyline(behind, Color(0.75, 1.0, 1.0), 1.5 * m)
	var lead := _along(pac_k)
	var tail := _along(neon_k)
	var goal := path[path.size() - 1]
	# Neon: a small ghost in a cyan glow.
	if neon_k > 0.0 and neon_k < 1.0:
		var fade: float = Cine.ramp(neon_k, 0.0, 0.02)
		var dirn := (_along(neon_k + 0.004) - tail).normalized()
		Art.glow(self, tail, 7.5 * m, Art.CYAN, 0.35 * fade)
		Art.neon(self, tail, 7.5 * m, dirn, t, maxf(neon_alpha, 0.6) * fade)
	# Pac-Man: the little Pac-Man in a yellow spark.
	if t > Cine.DIVE_IN and pac_k < 1.0:
		var dir := (_along(pac_k + 0.004) - lead).normalized()
		Art.glow(self, lead, 7.0 * m, Art.YELLOW, 0.8)
		Painter.critter(self, lead, 6.5 * m, dir, t, absf(sin(t * 12.0)), Art.YELLOW,
				Painter.EYE_WHITE, Painter.PUPIL_DARK)
	elif t >= arrive and t < arrive + 0.5:
		Art.glow(self, goal, 12.0 * m * (1.0 - (t - arrive) / 0.5), Art.YELLOW, 0.9)
	# He is in: a ring in the target's colour runs out from its screen.
	if t >= arrive and t < arrive + 0.9:
		var f: float = (t - arrive) / 0.9
		var col: Color = view.colors[target]
		var c := Plan.screen_rect(target).get_center()
		draw_arc(c, 20.0 + 90.0 * f, 0.0, TAU, 40, Color(col, 0.8 * (1.0 - f)), 3.0 * m)
		draw_circle(c, 46.0, Color(col, 0.22 * (1.0 - f)))
	# Neon arrives: the piece comes back.
	var fill: float = Cine.beat_length(BEATS, "dive") + FILL_AT
	if t >= fill and t < fill + 0.5:
		var f: float = 1.0 - (t - fill) / 0.5
		draw_circle(goal, 44.0 * (1.0 - f) + 4.0, Color(Art.CYAN, 0.4 * f))
		draw_arc(goal, 56.0 * (1.0 - f) + 8.0, 0, TAU, 40, Color(1, 1, 1, f), 2.0 * m)
	view.end(self)
	view.draw_front(self)
	# Name tags over the two machines, as long as the shot is wide enough.
	if show > 0.0:
		_tag(from_index, cam, show)
		_tag(target, cam, show)


## Darkens the world left and right of `rect` (world units), with a soft edge.
func _dim_outside(rect: Rect2, alpha: float) -> void:
	var soft := 70.0
	var far := 4000.0
	var top := rect.position.y - far
	var bottom := rect.end.y + far
	var dark := Color(0.0, 0.0, 0.02, alpha)
	var clear := Color(0.0, 0.0, 0.02, 0.0)
	for side in [-1.0, 1.0]:
		var edge: float = rect.position.x if side < 0.0 else rect.end.x
		draw_polygon(PackedVector2Array([Vector2(edge, top), Vector2(edge + side * soft, top),
				Vector2(edge + side * soft, bottom), Vector2(edge, bottom)]),
				PackedColorArray([clear, dark, dark, clear]))
		var x0 := minf(edge + side * soft, edge + side * far)
		draw_rect(Rect2(x0, top, far - soft, bottom - top), dark)


## "MACHINE n" over a cabinet, with corner marks around it. (Over, not under:
## the floor below is where the wiring runs.)
func _tag(index: int, cam: Vector3, alpha: float) -> void:
	var r := Plan.cabinet_rect(index)
	var col: Color = view.colors[index]
	var a := Cam.to_screen(r.position, cam) + Vector2(-7, -7)
	var b := Cam.to_screen(r.end, cam) + Vector2(7, 7)
	var arm := 16.0
	var mark := Color(col, 0.75 * alpha)
	for corner in [[a, Vector2(1, 1)], [Vector2(b.x, a.y), Vector2(-1, 1)],
			[b, Vector2(-1, -1)], [Vector2(a.x, b.y), Vector2(1, -1)]]:
		var at: Vector2 = corner[0]
		var way: Vector2 = corner[1]
		draw_line(at, at + Vector2(arm * way.x, 0), mark, 2.0)
		draw_line(at, at + Vector2(0, arm * way.y), mark, 2.0)
	var text := TAG % (index + 1)
	var width := text.length() * 8.0 + 14.0
	var box := Rect2((a.x + b.x) * 0.5 - width * 0.5, a.y - 21.0, width, 16.0)
	draw_rect(box, Color(0, 0, 0, 0.7 * alpha))
	draw_string(font, Vector2(box.position.x, box.position.y + 12.0), text, HORIZONTAL_ALIGNMENT_CENTER,
			box.size.x, 8, Color(col, alpha))


## The wide shot holds, then the camera pushes into the target's screen, which
## shows the machine's name. Returns true while the wide shot is on.
func _draw_wake(bt: float) -> bool:
	if bt < Cine.WAKE_PUSH:
		var push: float = Cine.soft(Cine.ramp(bt, Cine.WAKE_HOLD, Cine.WAKE_PUSH))
		_draw_world(Cam.mix(cam_wide, cam_screen, push * push), seq.time_in("dive"))
		var glare: float = Cine.ramp(bt, Cine.WAKE_PUSH - 0.3, Cine.WAKE_PUSH)
		if glare > 0.0:
			draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(view.colors[target].lerp(Color.WHITE, 0.6), glare))
		return push < 0.5
	_draw_name_screen(bt - Cine.WAKE_PUSH)
	return false


## The target's screen, full size, with its marquee name.
func _draw_name_screen(bt: float) -> void:
	var name_text := END_TEXT
	var col: Color = view.colors[target]
	var sub := ""
	if to_index >= 0:
		name_text = str(Registry.entry(to_index).get("name", ""))
		sub = TAG % (to_index + 1)
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.02, 0.02, 0.05))
	draw_rect(Rect2(60, 30, 1160, 660), Color(0.07, 0.07, 0.16))
	draw_rect(Rect2(60, 30, 1160, 660), Color(col, 0.6), false, 4.0)
	var screen := Rect2(110, 80, 1060, 560)
	var on := clampf((bt - 0.1) / 0.5, 0.0, 1.0)
	if on > 0.0 and on < 1.0:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(bt * 30.0)
		on *= 0.4 + 0.6 * rng.randf()
	draw_rect(screen, Color(0.01, 0.01, 0.02).lerp(Color(col.r * 0.14, col.g * 0.14, col.b * 0.14), on))
	if on > 0.0:
		draw_rect(Rect2(screen.position.x, 300, screen.size.x, 130), Color(col, 0.12 * on))
		for off in [6.0, -6.0]:
			draw_string(font, Vector2(off, 395), name_text, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 56,
					Color(col, 0.18 * on))
		draw_string(font, Vector2(0, 395), name_text, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 56,
				Color(col, on))
		draw_string(font, Vector2(0, 460), sub, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 16,
				Color(0.85, 0.9, 1.0, on))
	Art.scanlines(self, screen, 0.14)
	if bt < 0.3:
		draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(col.lerp(Color.WHITE, 0.6), 1.0 - bt / 0.3))
