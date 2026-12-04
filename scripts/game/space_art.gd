extends RefCounted
## The original pixel art of machine 4, "SPACE" - direction B, Asteroid Run.
## The maze of machine 1 is laid down on its back and scrolls down the screen:
## its walls are asteroid blocks, its corridors are the lanes Neon flies up,
## its pellets are small twinkling pellet-stars, and Pac-Man flies ahead of him
## in a little yellow ship of his own, chomping. Behind it all lies a deep
## violet night with a nebula and three layers of stars, each slower the
## farther it is.
##
## As in machines 2 and 3 everything is painted here, in code (one art pixel is
## PX screen pixels): no asset files, no imports. The look is theirs -
## saturated, chunky 16-bit, dark purple outlines, two or three tones per
## material, light from the upper left.
##
## Colour rule of the story: cyan is Neon's soul, yellow is Pac-Man's. Nothing
## else here wears either: Neon's ship and his shots are cyan, Pac-Man's ship
## is Pac-Man himself in his yellow, the pellet-stars are machine 1's peach
## pellets, rocks are violet slate, breakable rocks warm crust with ember
## seams, and the hazards red, steel, ember and violet.
##
## This file only draws. Every function is static: the caller hands in screen
## positions (world minus camera), the camera and a running clock `time` in
## seconds, and says what the HUD should read - this file holds no text of its
## own. Pictures are painted once, the first time they are needed, and kept.
##
##   SpaceArt.draw_background(self, camera_y, t)        # sky, nebula, stars
##   SpaceArt.draw_asteroid(self, wall_rect, false, 0, t)   # one maze wall tile
##   SpaceArt.draw_asteroid(self, rock_rect, true, hp, t)   # a breakable rock
##   SpaceArt.draw_pellet(self, pos, t)
##   SpaceArt.draw_hazard(self, pos, "mine", t)          # see HAZARD_KINDS
##   SpaceArt.draw_pacman(self, pos, t)
##   SpaceArt.draw_neon(self, pos, heading, thrust, t)
##   SpaceArt.draw_bullet(self, pos, true)
##   SpaceArt.draw_hud(self, {"title": "STAR SWARM", ...})  # see draw_hud
##
## `camera_y` is the world y of the top of the view; flying up the maze it
## falls, and everything in the sky drifts down. Pictures are drawn 1:1 in
## whole art pixels, so they stay crisp whatever the canvas texture filter.

const Platform = preload("res://scripts/game/platform_art.gd")
const UiFont = preload("res://scripts/game/ui_font.gd")

const PX := 2.0                     ## screen pixels per art pixel
const SCREEN := Vector2(1280, 720)
const HUD_HEIGHT := 52.0            ## the dark strip along the top, as machines 2 and 3

const CLEAR := Color(0, 0, 0, 0)
const WHITE := Color("ffffff")
# Shared with machines 2 and 3, so all machines are one world.
const OUT := Platform.OUT           ## the dark purple outline of everything up front
const NEON_OUT := Platform.NEON_OUT
const NEON_PUPIL := Platform.NEON_PUPIL
const NEON_SOLID := Color(0.25, 1.0, 1.0)
## Neon's cyan [base, light, dark] - Platform.NEON, made solid for the hull.
const SHIP := [Color(0.25, 1.0, 1.0), Color("d4ffff"), Color("1cbfe6")]
const PAC := Platform.PAC           ## Pac-Man's yellow [base, light, dark]
const PELLET := Color(1.0, 0.85, 0.7)       ## machine 1's pellet
const PLUG := Platform.PLUG         ## the plugs' red: mines and enemy shots
const PRONG := Platform.PRONG       ## steel
const IRON := Platform.IRON
const VIOLET := Platform.VIOLET
const MAW := Platform.MAW           ## the dark of a deep crack

# Materials are [base, light, dark, deep].
## The maze walls: cold violet slate, cratered, never broken.
const ROCK := [Color("5d5a86"), Color("8986b6"), Color("413e68"), Color("2b2849")]
## The breakable rocks: a warm crust with ember seams, so they read apart.
const CRUST := [Color("9a6a62"), Color("c99a84"), Color("6c4250"), Color("44263c")]
## Heat: [ember, hot, white-hot] - for the seams, the comets and the thrusters
## that are not Neon's. Orange and peach, never Pac-Man's yellow.
const FIRE := [Color("ff7a1a"), Color("ffb88a"), Color("ffe6d2")]

## The sky, top to bottom: the deep ahead, a little lighter behind.
const SPACE := [Color("07051a"), Color("0a0721"), Color("0e0928"), Color("120b2f"), Color("170d37")]
const NEBULA := [Color("3c2280"), Color("6a2a7c"), Color("22307a")]
const NEBULA_PARALLAX := 0.06
const NEBULA_PERIOD := 900.0        ## sky pixels between two rows of clouds
## The three star layers, far to near: how fast each drifts against the
## camera, how many stars a screen of it holds, how big they are (art px).
const STAR_PARALLAX := [0.12, 0.3, 0.6]
const STAR_COUNT := [72, 38, 16]
const STAR_SIZE := [1, 1, 2]
const STAR_TINTS := [Color("ffffff"), Color("c8d4ff"), Color("e0c8ff"), Color("ffc8dc")]

## How many hits a breakable rock takes when whole: at this hp or above it
## shows one seam, a hit less shows two, the last hit three and a chipped
## corner (see crack_stage).
const CRACK_HP := 3
const ROCK_VARIANTS := 8            ## how many looks a rock of one size can have

const NEON_HEADINGS := 16           ## the ship is painted for this many directions
const SKIRT_FPS := 8.0              ## Painter's skirt flip
const CHOMP_FPS := 12.0
const CHOMP := [3.0, 22.0, 42.0, 22.0]      ## Pac-Man's mouth, half-angle in degrees, frame by frame
const PAC_RADIUS := 8.0             ## art px
const PAC_ART := Vector2i(21, 22)   ## his ship's picture before its outline, art px
const PAC_MIDDLE := Vector2(10.5, 8.5)      ## Pac-Man's own middle on it
const PAC_BOOSTER := 11.0           ## the booster's foot, art px below his middle

## What draw_hazard knows; anything else is drawn as a mine.
const HAZARD_KINDS := ["mine", "rock", "comet", "spark"]

const HUD_COLOR := Color(0.8, 0.85, 0.95)
const HUD_BACK := Color(0.07, 0.05, 0.13, 0.94)
const HUD_DIM := Color(0.6, 0.65, 0.8)
## The run gauge: a slim panel at the right edge under the strip, the run's
## start at its foot and Pac-Man's lead at its head.
const GAUGE := Rect2(1240, 72, 24, 560)

# ------------------------------------------------------------- the sprites
# Rows hold only the filled pixels; the outline is added around them.

## Neon's ship, nose up: his own round dome for a cockpit with his two eyes
## looking ahead, swept fins at his sides, and his skirt of points at the
## back, which flips between four and three as it does in machine 1.
## (c, l, d: base, light, dark; w, p: eye white, pupil; s: the skirt.)
const NEON_HULL := [
	"......lcc......",
	".....lcccd.....",
	"....lcccccd....",
	"...lcppcppcd...",
	"...lcwwcwwcd...",
	"...lcwwcwwcd...",
	"...lcccccccd...",
	"..lcccccccccd..",
	".lcccccccccccd.",
	"lccdcccccccdccd",
	"ld..lcccccd..dd",
	"....lsssssd....",
]
const NEON_SKIRTS := ["....s.s.s.s....", ".....s.s.s....."]
const NEON_LEGEND := {"c": 0, "l": 1, "d": 2, "s": 0}
## The life icon: the same ship, small.
const NEON_ICON := [
	"...lcd...",
	"..lcccd..",
	".lwcccwd.",
	"llcccccdd",
	"lcccccccd",
	"l.ccccc.d",
	"...c.c...",
]
## A loose rock: the hazard that tumbles down the lanes.
const DEBRIS := [
	"...llc....",
	"..lllccc..",
	".llcccccd.",
	"llccdccccd",
	"lcccddcccd",
	"lccccccddd",
	".ccccdddd.",
	"..cdddd...",
	"...dd.....",
]
## A loose rock is lighter than the walls, so it stands out of them.
const DEBRIS_TONES := [Color("8986b6"), Color("b9b6e0"), Color("5d5a86")]
## Neon's shot: a cyan bolt with a white-hot head. (w, l, c, d)
const BOLT := [".w.", "wlw", "lcl", "lcl", ".c.", ".d.", ".d."]
## An enemy shot: a red orb.
const ORB := [".lr.", "lrrr", "rrrd", ".dd."]

static var _camera_y := 0.0         ## the last draw_background's camera
static var _textures := {}          ## key -> ImageTexture, painted once
static var _font: Font


# -------------------------------------------------------------------- draw

## The sky behind everything: the night, a nebula drifting slowest, then three
## layers of stars. Also remembers `camera_y` for the rocks and pellets drawn
## after it in the same frame (see draw_asteroid).
static func draw_background(ci: CanvasItem, camera_y: float, time: float) -> void:
	_camera_y = camera_y
	_draw_sky(ci)
	_draw_nebula(ci, camera_y)
	for layer in STAR_PARALLAX.size():
		_draw_stars(ci, camera_y, time, layer)


## One asteroid block filling `rect` (screen pixels, normally one maze wall
## tile). A whole block (`cracked` false) is the maze wall: cold slate and
## craters, `hp` unused. A breakable one (`cracked` true) is warm crust with
## glowing seams, more of them and hotter the lower its `hp` (see CRACK_HP);
## at hp 0 or below nothing is drawn.
##
## Each block keeps its own look while the maze scrolls: it is picked from
## where the block sits in the world - its x, and its y plus the camera_y of
## this frame's draw_background. A caller that draws without that background
## can pass any stable `salt` (a tile index) instead.
static func draw_asteroid(ci: CanvasItem, rect: Rect2, cracked: bool, hp: int, time: float,
		salt := -1) -> void:
	if cracked and hp <= 0:
		return
	var w := maxi(4, int(round(rect.size.x / PX)))
	var h := maxi(4, int(round(rect.size.y / PX)))
	if salt < 0:
		salt = _hash(int(round(rect.position.x / maxf(rect.size.x, 1.0))),
				int(round((rect.position.y + _camera_y) / maxf(rect.size.y, 1.0))), 7)
	var variant := salt % ROCK_VARIANTS
	var stage := crack_stage(hp) if cracked else 0
	var key := "rock:%d:%d:%d:%d" % [w, h, variant, stage]
	if not _textures.has(key):
		var pair := _paint_rock(w, h, variant, stage)
		_textures[key] = _texture(pair[0])
		_textures[key + ":glow"] = _texture(pair[1]) if pair[1] != null else null
	var at := _snap(rect.position)
	ci.draw_texture(_textures[key], at)
	var glow = _textures[key + ":glow"]
	if glow != null:
		var beat := 0.5 + 0.5 * sin(time * (2.0 + 1.6 * stage) + variant)
		var hot: Color = FIRE[0].lerp(FIRE[1], beat)
		if stage >= 3:
			hot = hot.lerp(FIRE[2], beat * beat * 0.6)
		ci.draw_texture(glow, at, hot)


## How broken a breakable rock with `hp` looks: 1 (one seam) .. 3 (three
## seams and a chipped corner).
static func crack_stage(hp: int) -> int:
	return clampi(CRACK_HP + 1 - hp, 1, 3)


## Neon's ship with its middle at `pos`, nose along `heading` (zero: up), and
## behind it a short cyan thruster trail as long as `thrust` (0 .. 1) says.
static func draw_neon(ci: CanvasItem, pos: Vector2, heading: Vector2, thrust: float,
		time: float) -> void:
	var ahead := heading.normalized() if heading.length_squared() > 0.0001 else Vector2.UP
	var turn := posmod(int(round(atan2(ahead.x, -ahead.y) / (TAU / NEON_HEADINGS))), NEON_HEADINGS)
	var dir := Vector2.UP.rotated(turn * TAU / NEON_HEADINGS)
	_blit(ci, _halo("neon_halo", 13.0, SHIP[0], 0.11), pos)
	_draw_trail(ci, pos, dir, clampf(thrust, 0.0, 1.0), time)
	var frame := int(time * SKIRT_FPS) % 2
	var key := "neon:%d:%d" % [turn, frame]
	if not _textures.has(key):
		var rows: Array = NEON_HULL.duplicate()
		rows.append(NEON_SKIRTS[frame])
		var img := _from_rows(rows, NEON_LEGEND, SHIP, {"w": WHITE, "p": NEON_PUPIL})
		img = _rotated(img, turn * TAU / NEON_HEADINGS)
		_textures[key] = _texture(_outlined(img, NEON_OUT))
	_blit(ci, _textures[key], pos)


## Pac-Man's ship with its middle at `pos`, flying up the screen: Pac-Man
## himself, mouth to the front and chomping, steel fins at his sides and a
## little booster at his back with an ember flame. A yellow glow round him
## marks him from afar.
static func draw_pacman(ci: CanvasItem, pos: Vector2, time: float) -> void:
	var glow := 0.85 + 0.15 * sin(time * 5.0)
	_blit(ci, _halo("pac_halo", PAC_RADIUS + 5.0, PAC[0], 0.13), pos, Color(1, 1, 1, glow))
	var frame := int(time * CHOMP_FPS) % CHOMP.size()
	var key := "pac:%d" % frame
	if not _textures.has(key):
		_textures[key] = _texture(_outlined(_paint_pacman(CHOMP[frame]), OUT))
	var tex: Texture2D = _textures[key]
	var middle := pos + (Vector2(PAC_ART) * 0.5 - PAC_MIDDLE) * PX    # the picture's middle
	var foot := _snap(pos) + Vector2(0.0, ceil(PAC_BOOSTER) + 1.0) * PX        # under the booster
	var flick := int(time * 20.0) % 3
	var length := 4 + flick
	for k in length:
		var half := 3 if k < 2 else (2 if k < 4 else 1)
		var col: Color = FIRE[2] if k == 0 else (FIRE[1] if k < 3 else FIRE[0])
		col.a = 1.0 - 0.14 * k
		ci.draw_rect(Rect2(foot + Vector2(-half * PX, k * PX), Vector2(half * 2.0 * PX, PX)), col)
	_blit(ci, tex, middle)


## A pellet-star at `pos`: machine 1's peach pellet as a tiny plus, twinkling -
## now and then its arms reach out and the heart flashes white.
static func draw_pellet(ci: CanvasItem, pos: Vector2, time: float) -> void:
	var phase := float(_hash(int(round(pos.x / 8.0)), int(round((pos.y + _camera_y) / 8.0)), 3) % 628) * 0.01
	var beat := 0.5 + 0.5 * sin(time * 3.2 + phase)
	var c := _snap(pos)                                    # the heart's art pixel
	var p := Vector2(PX, PX)
	ci.draw_rect(Rect2(c - p, p * 3.0), Color(PELLET, 0.14 + 0.12 * beat))
	for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		ci.draw_rect(Rect2(c + o * PX, p), PELLET)
		if beat > 0.55:
			ci.draw_rect(Rect2(c + o * PX * 2.0, p), Color(PELLET, (beat - 0.55) * 1.6))
		if beat > 0.9:
			ci.draw_rect(Rect2(c + o * PX * 3.0, p), Color(WHITE, (beat - 0.9) * 5.0))
	ci.draw_rect(Rect2(c, p), PELLET.lerp(WHITE, beat))


## A hazard in the lanes with its middle at `pos`. `kind` is one of
## HAZARD_KINDS: "mine" (a red space mine, spikes turning, light blinking),
## "rock" (a loose tumbling rock), "comet" (an ember falling down the screen,
## tail up) or "spark" (a crackling violet plug spark).
static func draw_hazard(ci: CanvasItem, pos: Vector2, kind: String, time: float) -> void:
	match kind:
		"rock":
			var turn := int(time * 6.0) % 8
			var key := "debris:%d" % turn
			if not _textures.has(key):
				var img := _from_rows(DEBRIS, {"c": 0, "l": 1, "d": 2}, DEBRIS_TONES)
				_textures[key] = _texture(_outlined(_rotated(img, turn * TAU / 8.0), OUT))
			_blit(ci, _textures[key], pos)
		"comet":
			_draw_comet(ci, pos, time)
		"spark":
			var frame := int(time * 14.0) % 2
			var key := "spark:%d" % frame
			if not _textures.has(key):
				_textures[key] = _texture(_paint_spark(frame))
			_blit(ci, _halo("spark_halo", 8.0, VIOLET[1], 0.16), pos)
			_blit(ci, _textures[key], pos)
		_:
			var frame := int(time * 4.0) % 2
			var key := "mine:%d" % frame
			if not _textures.has(key):
				_textures[key] = _texture(_outlined(_paint_mine(frame), OUT))
			_blit(ci, _halo("mine_halo", 9.0, PLUG[0], 0.12), pos)
			_blit(ci, _textures[key], pos)
			var lit := int(time * 3.0) % 2 == 0
			var c := _snap(pos)
			ci.draw_rect(Rect2(c - Vector2(PX, PX), Vector2(PX, PX) * 2.0), WHITE if lit else PLUG[2])


## A shot with its middle at `pos`: Neon's (`friendly`) is a cyan bolt flying
## up, anyone else's a red orb.
static func draw_bullet(ci: CanvasItem, pos: Vector2, friendly: bool) -> void:
	var key := "bolt" if friendly else "orb"
	if not _textures.has(key):
		if friendly:
			var img := _from_rows(BOLT, {"c": 0, "l": 1, "d": 2}, SHIP, {"w": WHITE})
			_textures[key] = _texture(img)
		else:
			_textures[key] = _texture(_outlined(_from_rows(ORB, {"r": 0, "l": 1, "d": 2}, PLUG), OUT))
	_blit(ci, _halo("bolt_halo" if friendly else "orb_halo", 5.0, SHIP[0] if friendly else PLUG[0], 0.2),
			pos)
	_blit(ci, _textures[key], pos)


## The HUD. Always the dark strip along the top; the rest only when `info`
## carries it - every word and number comes from the caller:
##   title          String, middle of the strip            ("STAR SWARM")
##   left           String, left of the strip, Neon's cyan ("SCORE 1200")
##   right          String, right of the strip             ("TIME 0:42.0")
##   lives          int, small Neon ships under the strip's left end
##   progress       float 0 .. 1, Neon's cyan mark on the run gauge (GAUGE)
##   pac_progress   float 0 .. 1, Pac-Man's yellow mark on the same gauge
##   banner         String, a panel in the middle of the screen ("GET READY")
##   banner_sub     String, a smaller second line on that panel
static func draw_hud(ci: CanvasItem, info: Dictionary) -> void:
	var font := _ui_font()
	ci.draw_rect(Rect2(0.0, 0.0, SCREEN.x, HUD_HEIGHT), HUD_BACK)
	ci.draw_rect(Rect2(0.0, HUD_HEIGHT - 2.0 * PX, SCREEN.x, PX), IRON[0])
	ci.draw_rect(Rect2(0.0, HUD_HEIGHT - PX, SCREEN.x, PX), OUT)
	if info.has("title"):
		ci.draw_string(font, Vector2(0, 36), str(info["title"]), HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x,
				24, HUD_COLOR)
	if info.has("left"):
		ci.draw_string(font, Vector2(24, 36), str(info["left"]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16,
				NEON_SOLID)
	if info.has("right"):
		ci.draw_string(font, Vector2(0, 36), str(info["right"]), HORIZONTAL_ALIGNMENT_RIGHT,
				SCREEN.x - 24.0, 16, HUD_COLOR)
	if info.has("lives"):
		_draw_lives(ci, int(info["lives"]))
	if info.has("progress") or info.has("pac_progress"):
		_draw_gauge(ci, info)
	if info.has("banner"):
		_draw_banner(ci, font, str(info["banner"]), str(info.get("banner_sub", "")))


# -------------------------------------------------------------------- the sky

static func _draw_sky(ci: CanvasItem) -> void:
	var band := SCREEN.y / SPACE.size()
	for i in SPACE.size():
		ci.draw_rect(Rect2(0.0, band * i, SCREEN.x, band), SPACE[i])
	# Chunky steps between the bands: two lines of the lower colour reach up,
	# one of the upper colour reaches down.
	for i in range(1, SPACE.size()):
		var edge := band * i
		ci.draw_rect(Rect2(0.0, edge - 4.0 * PX, SCREEN.x, PX), SPACE[i])
		ci.draw_rect(Rect2(0.0, edge - 2.0 * PX, SCREEN.x, PX), SPACE[i])
		ci.draw_rect(Rect2(0.0, edge + PX, SCREEN.x, PX), SPACE[i - 1])


## Soft clouds in chunky steps, two a row, drifting slowest of all.
static func _draw_nebula(ci: CanvasItem, camera_y: float) -> void:
	var offset := camera_y * NEBULA_PARALLAX
	var step := 4.0 * PX
	var first := int(floor((offset - 300.0) / NEBULA_PERIOD))
	var last := int(floor((offset + SCREEN.y + 300.0) / NEBULA_PERIOD))
	for k in range(first, last + 1):
		for i in 2:
			var h := _hash(k, i, 41)
			var cx := 80.0 + float(h % 1120)
			var cy := k * NEBULA_PERIOD + float((h >> 11) % int(NEBULA_PERIOD)) - offset
			var rx := 150.0 + float((h >> 5) % 120)
			var ry := 70.0 + float((h >> 13) % 60)
			if cy + ry < 0.0 or cy - ry > SCREEN.y:
				continue
			var tint: Color = NEBULA[(h >> 21) % NEBULA.size()]
			for ring in 2:
				var scale := 1.0 if ring == 0 else 0.58
				var alpha := 0.07 if ring == 0 else 0.06
				var rows := int(ry * scale / step)
				for r in range(-rows, rows + 1):
					var v := float(r) / (ry * scale / step)
					var wob := 1.0 + 0.12 * sin(r * 0.9 + float(h % 17))
					var half := rx * scale * sqrt(maxf(0.0, 1.0 - v * v)) * wob
					half = floor(half / step) * step
					if half <= 0.0:
						continue
					var y := floorf((cy + r * step) / PX) * PX
					var x := floorf((cx - half) / PX) * PX
					ci.draw_rect(Rect2(x, y, half * 2.0, step), Color(tint, alpha))


## One star layer: the same few stars repeat a screen apart, laid out by hash.
static func _draw_stars(ci: CanvasItem, camera_y: float, time: float, layer: int) -> void:
	var offset: float = camera_y * STAR_PARALLAX[layer]
	var period := SCREEN.y
	var first := int(floor(offset / period))
	var p := Vector2(PX, PX)
	for k in range(first, first + 2):
		for i in STAR_COUNT[layer]:
			var h := _hash(k, i, 101 + layer)
			var x := floorf(float(h % int(SCREEN.x)) / PX) * PX
			var y := floorf((k * period + float((h >> 11) % int(period)) - offset) / PX) * PX
			if y < -3.0 * PX or y > SCREEN.y + 3.0 * PX:
				continue
			var tint: Color = STAR_TINTS[(h >> 22) % STAR_TINTS.size()]
			var beat := 0.5 + 0.5 * sin(time * (1.1 + 0.4 * layer) + float(h % 628) * 0.01)
			match layer:
				0:
					ci.draw_rect(Rect2(x, y, PX, PX), Color(tint, 0.35 + 0.1 * ((h >> 7) % 3)))
				1:
					ci.draw_rect(Rect2(x, y, PX, PX), Color(tint, 0.55 + 0.45 * beat))
				_:
					var at := Vector2(x, y)
					ci.draw_rect(Rect2(at, p), tint)
					var arm := Color(tint, 0.3 + 0.4 * beat)
					for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
						ci.draw_rect(Rect2(at + o * PX, p), arm)
						if beat > 0.85:
							ci.draw_rect(Rect2(at + o * PX * 2.0, p), Color(tint, (beat - 0.85) * 4.0))


# ---------------------------------------------------------------- the ships

## Neon's thruster: puffs out of his skirt, white-hot first, then his cyan,
## fading; idle, a single flicker.
static func _draw_trail(ci: CanvasItem, pos: Vector2, dir: Vector2, thrust: float, time: float) -> void:
	var back := -dir
	var side := Vector2(-dir.y, dir.x)
	var root := pos + back * 8.0 * PX
	var count := 1 + int(round(thrust * 4.0)) + (int(time * 24.0) % 2 if thrust > 0.05 else 0)
	for k in count:
		var size := maxf(1.0, (3.0 if thrust > 0.05 else 2.0) - k * 0.5)
		var jitter := roundf(sin(time * 37.0 + k * 2.1) * 0.7)
		var at := root + back * (k * 3.0 * PX) + side * jitter * PX
		var col: Color = WHITE if k == 0 else (SHIP[1] if k == 1 else (SHIP[0] if k < 4 else SHIP[2]))
		col.a = 1.0 - float(k) / (count + 1.0)
		var half := Vector2(size, size) * PX * 0.5
		ci.draw_rect(Rect2(_snap(at - half), half * 2.0), col)


## Pac-Man with his mouth open `half_angle` degrees each way of straight up,
## on his fins and booster, in art pixels (not yet outlined).
static func _paint_pacman(half_angle: float) -> Image:
	var img := _img(PAC_ART.x, PAC_ART.y)
	var c := PAC_MIDDLE
	var r := PAC_RADIUS
	var half := deg_to_rad(half_angle)
	var fin_l := PackedVector2Array([Vector2(-5.5, 1.5), Vector2(-9.6, 9.5), Vector2(-3.5, 7.5)])
	var fin_r := PackedVector2Array([Vector2(5.5, 1.5), Vector2(9.6, 9.5), Vector2(3.5, 7.5)])
	for y in PAC_ART.y:
		for x in PAC_ART.x:
			var d := Vector2(x + 0.5, y + 0.5) - c
			var col := CLEAR
			if Geometry2D.is_point_in_polygon(d, fin_l) or Geometry2D.is_point_in_polygon(d, fin_r):
				col = PRONG[2] if d.y > 7.0 else (PRONG[1] if d.y < 4.0 else PRONG[0])
			if absf(d.x) <= 2.5 and d.y >= 6.0 and d.y <= PAC_BOOSTER:     # the booster
				col = IRON[2] if absf(d.x) > 1.5 or d.y > PAC_BOOSTER - 1.0 else IRON[0]
				if d.y < 8.0 and absf(d.x) <= 1.5:
					col = IRON[1]
			var dist := d.length()
			if dist <= r:
				var ang := atan2(d.x, -d.y)
				if absf(ang) < half and dist > 0.5:
					col = CLEAR                                        # the mouth
				elif dist > r - 1.5:
					var lean := (d.x + d.y) / r
					col = PAC[1] if lean < -0.35 else (PAC[2] if lean > 0.3 else PAC[0])
				else:
					col = PAC[0]
				if (d - Vector2(-3.6, -0.4)).length() <= 1.1:
					col = OUT                                          # the eye
			if col.a > 0.0:
				img.set_pixel(x, y, col)
	return img


# --------------------------------------------------------------- the rocks

## An asteroid block `w` x `h` art px, look `variant`, `stage` 0 (wall) or 1 .. 3
## (breakable, more broken): [the rock, the seams' glow or null]. The glow is
## white where the seams are, to be tinted as it beats.
static func _paint_rock(w: int, h: int, variant: int, stage: int) -> Array:
	var tones: Array = ROCK if stage == 0 else CRUST
	var salt := variant * 7919 + w * 31 + h * 17
	var m := 1                                                         # a gap of space round each block
	var lim := maxi(1, mini(w, h) / 4)
	var corners := []
	for i in 4:
		corners.append(1 + _hash(salt, i, 1) % lim)
	if stage >= 3:
		corners[_hash(salt, 9, 2) % 4] = maxi(lim + 2, mini(w, h) / 2 - 1)     # a chipped corner
	var mask := PackedByteArray()
	mask.resize(w * h)
	for y in h:
		for x in w:
			var l := x - m
			var t := y - m
			var r := (w - m - 1) - x
			var b := (h - m - 1) - y
			var inside := l >= 0 and t >= 0 and r >= 0 and b >= 0
			inside = inside and l + t >= corners[0] and r + t >= corners[1] \
					and l + b >= corners[2] and r + b >= corners[3]
			# A few nicks along the edges, so no two blocks share a silhouette.
			if inside and (t == 0 or b == 0) and _hash(salt, x / 3, int(t == 0)) % 4 == 0:
				inside = false
			if inside and (l == 0 or r == 0) and _hash(salt, y / 3, 2 + int(l == 0)) % 4 == 0:
				inside = false
			mask[y * w + x] = 1 if inside else 0
	var img := _img(w, h)
	var span := float(w + h - 4 * m)
	for y in h:
		for x in w:
			if not _in(mask, w, h, x, y):
				continue
			var col: Color = tones[0]
			if not (_in(mask, w, h, x, y - 1) and _in(mask, w, h, x - 1, y)
					and _in(mask, w, h, x, y + 1) and _in(mask, w, h, x + 1, y)):
				col = OUT
			elif not _in(mask, w, h, x, y - 2) or not _in(mask, w, h, x - 2, y):
				col = tones[1]
			elif not _in(mask, w, h, x, y + 2) or not _in(mask, w, h, x + 2, y):
				col = tones[2]
			else:
				var lean := float(x + y - 2 * m) / span
				if lean > 0.8 or (lean > 0.68 and (x + y) % 2 == 0):
					col = tones[2]
				elif lean < 0.14 or (lean < 0.24 and (x + y) % 2 == 0):
					col = tones[1]
			img.set_pixel(x, y, col)
	# Craters: deep on their upper left, a lit lip on the lower right.
	var craters := (2 if stage == 0 else 1) + (w * h) / 500
	for i in craters:
		var cr := 1.5 + float(_hash(salt, i, 3) % 2)
		cr = minf(cr, float(mini(w, h)) / 6.0)
		var room := Vector2(w - 2 * m, h - 2 * m) - Vector2(cr, cr) * 2.0 - Vector2(6, 6)
		if room.x < 1.0 or room.y < 1.0:
			break
		var cc := Vector2(m + 3 + cr + float(_hash(salt, i, 4) % int(room.x)),
				m + 3 + cr + float(_hash(salt, i, 5) % int(room.y)))
		for y in range(int(cc.y - cr - 2.0), int(cc.y + cr + 2.0)):
			for x in range(int(cc.x - cr - 2.0), int(cc.x + cr + 2.0)):
				if not _in(mask, w, h, x, y) or img.get_pixel(x, y) == OUT:
					continue
				var d := Vector2(x + 0.5, y + 0.5) - cc
				var dist := d.length()
				if dist <= cr:
					img.set_pixel(x, y, tones[3] if d.x + d.y < 0.5 else tones[2])
				elif dist <= cr + 1.0 and d.x + d.y > 0.5:
					img.set_pixel(x, y, tones[1])
	# Grit: a few lone light and dark pixels.
	for i in (w * h) / 40:
		var x := m + 2 + _hash(salt, i, 6) % maxi(1, w - 2 * m - 4)
		var y := m + 2 + _hash(salt, i, 7) % maxi(1, h - 2 * m - 4)
		if img.get_pixel(x, y) == tones[0]:
			img.set_pixel(x, y, tones[1] if i % 2 == 0 else tones[2])
	if stage == 0:
		return [img, null]
	return [img, _paint_seams(img, mask, w, h, salt, stage, tones)]


## The ember seams of a breakable rock, carved into `img`: one a stage, each a
## jagged line from one edge across the block; at stage 3 one of them forks.
## Returns their glow: white seams in a halo that grows brighter stage by stage.
static func _paint_seams(img: Image, mask: PackedByteArray, w: int, h: int, salt: int, stage: int,
		tones: Array) -> Image:
	var glow := _img(w, h)
	var cells := {}
	for k in stage:
		var a := _edge_point(w, h, _hash(salt, k, 10))
		var b := _edge_point(w, h, _hash(salt, k, 11) ^ 0x55)
		if a.distance_to(b) < float(mini(w, h)) * 0.6:
			b = Vector2(w, h) - a                                      # cross the block
		if stage == 1:
			b = a.lerp(b, 0.62)                                        # the first seam stops short
		_seam(cells, a, b, salt + k * 13, mask, w, h)
		if stage >= 3 and k == 0:
			var mid := a.lerp(b, 0.5)
			var fork := mid + (b - a).orthogonal().normalized() * float(mini(w, h)) * 0.35
			_seam(cells, mid, fork, salt + 77, mask, w, h)
	for cell in cells:
		var x: int = cell.x
		var y: int = cell.y
		if img.get_pixel(x, y) == OUT:
			continue
		img.set_pixel(x, y, MAW)
		glow.set_pixel(x, y, WHITE)
	for cell in cells:
		var x: int = cell.x
		var y: int = cell.y
		var lip := Vector2i(x + 1, y + 1)
		var shade := Vector2i(x - 1, y)
		if _in(mask, w, h, lip.x, lip.y) and not cells.has(lip) and img.get_pixel(lip.x, lip.y) != OUT:
			img.set_pixel(lip.x, lip.y, tones[1])
		if _in(mask, w, h, shade.x, shade.y) and not cells.has(shade) \
				and img.get_pixel(shade.x, shade.y) != OUT:
			img.set_pixel(shade.x, shade.y, tones[3])
		for o in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var n: Vector2i = cell + o
			if _in(mask, w, h, n.x, n.y) and not cells.has(n) and img.get_pixel(n.x, n.y) != OUT:
				glow.set_pixel(n.x, n.y, Color(1, 1, 1, [0.0, 0.3, 0.42, 0.55][stage]))
	return glow


static func _edge_point(w: int, h: int, n: int) -> Vector2:
	var along := 0.25 + 0.5 * float(n % 100) / 100.0
	match (n >> 8) % 4:
		0:
			return Vector2(w * along, 1.0)
		1:
			return Vector2(w - 2.0, h * along)
		2:
			return Vector2(w * along, h - 2.0)
	return Vector2(1.0, h * along)


## A jagged line from `a` to `b`: one cell a step, wandering a cell aside now and then.
static func _seam(cells: Dictionary, a: Vector2, b: Vector2, salt: int, mask: PackedByteArray,
		w: int, h: int) -> void:
	var steps := int(ceil(a.distance_to(b)))
	if steps <= 0:
		return
	var aside := (b - a).orthogonal().normalized()
	var drift := 0.0
	for s in steps + 1:
		var roll := _hash(salt, s, 12) % 5
		if roll == 0:
			drift = clampf(drift - 1.0, -2.0, 2.0)
		elif roll == 1:
			drift = clampf(drift + 1.0, -2.0, 2.0)
		var p := a.lerp(b, float(s) / steps) + aside * drift
		var cell := Vector2i(int(floor(p.x)), int(floor(p.y)))
		if _in(mask, w, h, cell.x, cell.y):
			cells[cell] = true


# ------------------------------------------------------------- the hazards

## A space mine: a red ball, a steel band, four spikes - square on (frame 0)
## or turned a quarter (frame 1).
static func _paint_mine(frame: int) -> Image:
	var img := _img(15, 15)
	var c := Vector2(7.5, 7.5)
	for y in 15:
		for x in 15:
			var d := Vector2(x + 0.5, y + 0.5) - c
			var dist := d.length()
			var col := CLEAR
			var on_axis := absf(d.x) < 1.0 or absf(d.y) < 1.0
			var on_diag := absf(absf(d.x) - absf(d.y)) < 1.0
			if dist > 4.0 and dist < 7.2 and (on_axis if frame == 0 else on_diag):
				col = PRONG[1] if d.x + d.y < 0.0 else PRONG[2]
			if dist <= 4.6:
				var lean := (d.x + d.y) / 4.6
				col = PLUG[1] if lean < -0.6 else (PLUG[2] if lean > 0.45 else PLUG[0])
				if absf(d.y) < 0.6:
					col = PRONG[0] if d.x < 0.0 else PRONG[2]                # the band
			if col.a > 0.0:
				img.set_pixel(x, y, col)
	return img


## A plug spark: a white heart and violet arms, jagged, straight (frame 0) or
## crossed (frame 1).
static func _paint_spark(frame: int) -> Image:
	var img := _img(13, 13)
	var arms := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	if frame == 1:
		arms = [Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]
	for i in arms.size():
		var a: Vector2i = arms[i]
		var kink := Vector2i(a.y, a.x) * (1 if i % 2 == 0 else -1)
		for s in range(1, 6):
			var p := Vector2i(6, 6) + a * s + (kink if s == 3 or s == 4 else Vector2i.ZERO)
			img.set_pixel(p.x, p.y, VIOLET[1] if s < 3 else VIOLET[0])
		var tip := Vector2i(6, 6) + a * 6
		img.set_pixel(tip.x, tip.y, VIOLET[2])
	for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		img.set_pixel(6 + o.x, 6 + o.y, WHITE)
	return img


## A comet falling down the screen: a round white-hot head in ember, its
## tail streaming up behind it in three strands, cooling to violet and
## flickering.
static func _draw_comet(ci: CanvasItem, pos: Vector2, time: float) -> void:
	var c := _snap(pos)
	var flick := int(time * 18.0)
	_blit(ci, _halo("comet_halo", 7.0, FIRE[0], 0.18), pos)
	for k in range(12, 0, -1):
		var fade := float(k) / 12.0
		var col: Color = FIRE[1].lerp(FIRE[0], minf(1.0, fade * 2.0)).lerp(VIOLET[0], maxf(0.0, fade * 2.0 - 1.0))
		col.a = 1.0 - fade * 0.85
		var half := maxi(0, 2 - k / 4)
		for strand in range(-half, half + 1):
			if (flick + k + strand) % 4 == 0 and k > 2:
				continue                                               # the flicker
			var at := c + Vector2(strand, -2 - k) * PX
			ci.draw_rect(Rect2(at, Vector2(PX, PX)), col)
	var rows := [Vector2i(-1, 2), Vector2i(-2, 4), Vector2i(-2, 4), Vector2i(-2, 4), Vector2i(-1, 2)]
	for r in rows.size():
		var span: Vector2i = rows[r]
		ci.draw_rect(Rect2(c + Vector2(span.x - 1, r - 3) * PX, Vector2(span.y + 2, 1) * PX), OUT)
	ci.draw_rect(Rect2(c + Vector2(-2, -3) * PX, Vector2(4, 1) * PX), OUT)
	ci.draw_rect(Rect2(c + Vector2(-2, 3) * PX, Vector2(4, 1) * PX), OUT)
	for r in rows.size():
		var span: Vector2i = rows[r]
		ci.draw_rect(Rect2(c + Vector2(span.x, r - 2) * PX, Vector2(span.y, 1) * PX), FIRE[0])
	ci.draw_rect(Rect2(c + Vector2(-2, -1) * PX, Vector2(2, 2) * PX), FIRE[1])
	ci.draw_rect(Rect2(c + Vector2(-1, -1) * PX, Vector2(2, 2) * PX), FIRE[2])


# ------------------------------------------------------------------ the HUD

static func _draw_lives(ci: CanvasItem, lives: int) -> void:
	if not _textures.has("life"):
		var img := _from_rows(NEON_ICON, {"c": 0, "l": 1, "d": 2}, SHIP, {"w": WHITE})
		_textures["life"] = _texture(_outlined(img, NEON_OUT))
	var tex: Texture2D = _textures["life"]
	for i in clampi(lives, 0, 9):
		ci.draw_texture(tex, Vector2(20.0 + i * (tex.get_width() + 6.0), HUD_HEIGHT + 10.0))


## The run gauge: a slim dark panel, a rail with a notch every tenth, Neon's
## mark climbing it as he goes, Pac-Man's above.
static func _draw_gauge(ci: CanvasItem, info: Dictionary) -> void:
	_panel(ci, GAUGE)
	var x := GAUGE.position.x + GAUGE.size.x * 0.5
	var top := GAUGE.position.y + 12.0
	var foot := GAUGE.end.y - 12.0
	ci.draw_rect(Rect2(x - PX, top, 2.0 * PX, foot - top), IRON[2])
	for i in 11:
		var y := floorf(lerpf(foot, top, i / 10.0) / PX) * PX
		ci.draw_rect(Rect2(x - (3.0 if i % 5 == 0 else 2.0) * PX, y, (6.0 if i % 5 == 0 else 4.0) * PX, PX),
				IRON[0])
	if info.has("pac_progress"):
		var y := lerpf(foot, top, clampf(float(info["pac_progress"]), 0.0, 1.0))
		_mark(ci, _snap(Vector2(x, y)), PAC[0], false)
	if info.has("progress"):
		var y := lerpf(foot, top, clampf(float(info["progress"]), 0.0, 1.0))
		_mark(ci, _snap(Vector2(x, y)), NEON_SOLID, true)


static func _draw_banner(ci: CanvasItem, font: Font, text: String, sub: String) -> void:
	var size := 24
	var sub_size := 12
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if sub != "":
		width = maxf(width, font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size).x)
	var box := Rect2(0.0, 0.0, floor((width + 64.0) / PX) * PX, 64.0 if sub == "" else 92.0)
	box.position = _snap((SCREEN - box.size) * 0.5 - Vector2(0.0, 40.0))
	_panel(ci, box)
	ci.draw_rect(Rect2(box.position + Vector2(PX, PX), Vector2(box.size.x - 2.0 * PX, PX)),
			Color(NEON_SOLID, 0.5))
	ci.draw_string(font, Vector2(box.position.x, box.position.y + 44.0), text, HORIZONTAL_ALIGNMENT_CENTER,
			box.size.x, size, HUD_COLOR)
	if sub != "":
		ci.draw_string(font, Vector2(box.position.x, box.position.y + 74.0), sub,
				HORIZONTAL_ALIGNMENT_CENTER, box.size.x, sub_size, HUD_DIM)


## A dark HUD panel with machine 3's frame round `box`.
static func _panel(ci: CanvasItem, box: Rect2) -> void:
	ci.draw_rect(box.grow(PX), OUT)
	ci.draw_rect(box, IRON[2])
	ci.draw_rect(box.grow(-PX), Color(HUD_BACK, 1.0))


## A mark on the gauge, centred at `at`, as machine 3's map marks: a square in
## its colour; Neon's a size larger with a white heart.
static func _mark(ci: CanvasItem, at: Vector2, col: Color, neon: bool) -> void:
	var half := (4.0 if neon else 3.0) * PX
	ci.draw_rect(Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0), OUT)
	ci.draw_rect(Rect2(at - Vector2(half - PX, half - PX), Vector2(half - PX, half - PX) * 2.0), col)
	if neon:
		ci.draw_rect(Rect2(at - Vector2(PX, PX), Vector2(PX, PX) * 2.0), WHITE)


static func _ui_font() -> Font:
	if _font == null:
		_font = UiFont.load_font()
	return _font


# ------------------------------------------------------------------ helpers

static func _hash(a: int, b: int, c: int) -> int:
	return ((a * 73856093) ^ (b * 19349663) ^ (c * 83492791)) & 0x7fffffff


## A screen point on the art-pixel grid.
static func _snap(v: Vector2) -> Vector2:
	return (v / PX).floor() * PX


static func _in(mask: PackedByteArray, w: int, h: int, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h and mask[y * w + x] != 0


static func _img(w: int, h: int) -> Image:
	return Image.create(w, h, false, Image.FORMAT_RGBA8)


## A picture from rows of letters: `legend` maps a letter to an index into
## `tones`, `extra` maps a letter straight to a colour; anything else is clear.
static func _from_rows(rows: Array, legend: Dictionary, tones: Array, extra := {}) -> Image:
	var w := 0
	for row in rows:
		w = maxi(w, String(row).length())
	var img := _img(w, rows.size())
	for y in rows.size():
		var row := String(rows[y])
		for x in row.length():
			var ch := row[x]
			if legend.has(ch):
				img.set_pixel(x, y, tones[legend[ch]])
			elif extra.has(ch):
				img.set_pixel(x, y, extra[ch])
	return img


## `src` turned `angle` radians clockwise about its middle, pixel for pixel
## (nearest), on a square big enough for any turn.
static func _rotated(src: Image, angle: float) -> Image:
	if is_zero_approx(angle):
		return src
	var w := src.get_width()
	var h := src.get_height()
	var s := int(ceil(sqrt(float(w * w + h * h)))) + 1
	if (s - w) % 2 != 0:
		s += 1
	var out := _img(s, s)
	var from := Vector2(w, h) * 0.5
	var to := Vector2(s, s) * 0.5
	for y in s:
		for x in s:
			var p := ((Vector2(x + 0.5, y + 0.5) - to).rotated(-angle) + from).snapped(Vector2(0.001, 0.001))
			var sx := int(floor(p.x))
			var sy := int(floor(p.y))
			if sx >= 0 and sy >= 0 and sx < w and sy < h:
				out.set_pixel(x, y, src.get_pixel(sx, sy))
	return out


## `src` with a one-pixel line of `c` round everything painted on it.
static func _outlined(src: Image, c: Color) -> Image:
	var w := src.get_width() + 2
	var h := src.get_height() + 2
	var out := _img(w, h)
	out.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(1, 1))
	var solid := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < w and y < h and out.get_pixel(x, y).a > 0.5
	var ring := []
	for y in h:
		for x in w:
			if out.get_pixel(x, y).a > 0.5:
				continue
			if solid.call(x - 1, y) or solid.call(x + 1, y) or solid.call(x, y - 1) or solid.call(x, y + 1):
				ring.append(Vector2i(x, y))
	for p in ring:
		out.set_pixel(p.x, p.y, c)
	return out


## A soft glow, two rings of `col` at `alpha` and half that, `radius` art px.
static func _halo(key: String, radius: float, col: Color, alpha: float) -> Texture2D:
	if not _textures.has(key):
		var n := int(ceil(radius)) * 2 + 2
		var img := _img(n, n)
		var c := Vector2(n, n) * 0.5
		for y in n:
			for x in n:
				var d := (Vector2(x + 0.5, y + 0.5) - c).length()
				if d <= radius * 0.7:
					img.set_pixel(x, y, Color(col, alpha))
				elif d <= radius:
					img.set_pixel(x, y, Color(col, alpha * 0.5))
		_textures[key] = _texture(img)
	return _textures[key]


## An art-pixel picture blown up PX times, nearest, ready to draw 1:1.
static func _texture(img: Image) -> ImageTexture:
	var big: Image = img.duplicate()
	big.resize(int(img.get_width() * PX), int(img.get_height() * PX), Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(big)


## A picture with its middle at a screen point, on the art-pixel grid.
static func _blit(ci: CanvasItem, tex: Texture2D, middle: Vector2, modulate := Color(1, 1, 1, 1)) -> void:
	ci.draw_texture(tex, _snap(middle - tex.get_size() * 0.5), modulate)
