extends RefCounted
## The original pixel art of machine 3, "Town Circuit": a race through a small
## town seen from straight above. As in machine 2 everything is painted here,
## in code, onto small images (one art pixel is PX screen pixels): no asset
## files, no imports. The look is machine 2's: saturated, chunky 16-bit, dark
## purple outlines, two or three tones per material, light from the upper left.
##
## Colour rule of the story: cyan is Neon's soul, yellow is Pac-Man's. Nothing
## else in this machine uses either - Neon's car carries his cyan, Pac-Man's
## car is Pac-Man himself in his yellow, and the other rivals are plugs on
## wheels, one colour each: red, violet, orange, green, pink and blue.
##
## Race day: the grid is painted for the whole field of eight, each box
## numbered; the strip has a standings board beside it; and the ground the
## race has closed - the dirt lane and the hump's gardens - is fenced along
## the very line the race stops cars at (see closure_line).
##
## This file only draws. It reads the circuit (racing_track.gd) and where the
## race puts its grid (racing_race.gd) and never changes either; it knows
## nothing of speed, laps or rules. Whoever runs the race hands in where the
## cars are and what the HUD should say:
##
##   var art = RacingArt.new()                      # paints everything once
##   var cam := RacingArt.camera_for(player_pos)    # top-left corner of the view
##   art.draw_world(self, cam)                      # town, road, curbs, props
##   art.draw_hazards(self, cam, t)                 # manholes, puddles, spools
##   art.draw_skid_marks(self, cam, marks, now, life)   # a slide's fading trail
##   art.draw_car(self, cam, pos, heading, "neon", t)
##   art.draw_hud(self, {"lap": 1, "laps": 3, ...}, cars, board)  # strip, map, standings
##
## World space is racing_track.gd's (world pixels = screen pixels); `t` is a
## running clock in seconds for the few things that move by themselves.

const Track = preload("res://scripts/logic/racing_track.gd")
const Race = preload("res://scripts/logic/racing_race.gd")
const Platform = preload("res://scripts/game/platform_art.gd")
const UiFont = preload("res://scripts/game/ui_font.gd")

const PX := 2.0                     ## screen pixels per art pixel
const SCREEN := Vector2(1280, 720)
const HUD_HEIGHT := 52.0            ## the dark strip along the top, as machine 2's
const TILE_ART := 16                ## one track tile in art pixels

const CLEAR := Color(0, 0, 0, 0)
const WHITE := Color("ffffff")
# Shared with machine 2, so both machines are one world.
const OUT := Platform.OUT           ## the dark purple outline of everything up front
const NEON := Platform.NEON         ## [base, light, dark], a little see-through
const NEON_OUT := Platform.NEON_OUT
const NEON_PUPIL := Platform.NEON_PUPIL
const PRONG := Platform.PRONG
const BOOT := Platform.BOOT
const IRON := Platform.IRON
const VIOLET := Platform.VIOLET

# Materials are [base, light, dark].
const ASPHALT := [Color("56617c"), Color("6f7b98"), Color("424b66")]    ## gray-blue
const ROAD_LINE := Color("7783a0")  ## the worn dashes down the middle
const CURB_CREAM := Color("f2e8d0")
const CURB_RED := Color("e0453e")
const PAINT := Color("f2e8d0")      ## start line, grid boxes
const GRASS := [Color("4fb955"), Color("7ad66a"), Color("3a9a4c")]
const LAWN := [Color("62c65c"), Color("8ade74"), Color("44a650")]
const DIRT := [Color("c47a3c"), Color("dc9a58"), Color("94532a")]       ## machine 2's earth in the sun
const FENCE := [Color("eecf9a"), Color("fff0cf"), Color("a8763c")]      ## pale boards
const LEAF := [Color("2f9f6a"), Color("5fcf7a"), Color("238058")]       ## machine 2's hedges
const LEAF_OUT := Color("14502a")
const ROOFS := [
	[Color("d96a4a"), Color("f09a78"), Color("a84a34")],                # machine 2's town: tile red,
	[Color("b05a8a"), Color("d488b0"), Color("84406a")],                # plum
	[Color("6a80c0"), Color("94a8e0"), Color("4a5c98")],                # and slate
]
const FLAT_ROOF := [Color("d9cdbd"), Color("f4eadb"), Color("a8998c")]      ## warm stone, never the road's grey
const GLASS := [Color("5a78b8"), Color("a8c8f0")]
const TYRE := [Color("2a2038"), Color("4a3c68")]
const BODY := [Color("eef2fa"), WHITE, Color("a9b6d0")]                 ## Neon's car
const NEON_SOLID := Color(0.25, 1.0, 1.0)
const WATER := [Color("3f6fd8"), Color("8ab6f6"), Color("2a4aa0")]
const WATER_OUT := Color("1f3478")
const HOLE := Color("120a1c")
const WOOD := [Color("c98a3c"), Color("f2c078"), Color("8a5220")]       ## machine 2's street wood
const SHADOW := Color(0.102, 0.063, 0.149, 0.32)                        ## OUT, thinned
## The closed gardens' lawn: mown in stripes of two greens of its own, so the
## closed ground never looks like the open grass round it.
const GARDEN := [Color("6ccf62"), Color("5cc158"), Color("8fe47c")]
const BLOOMS := [Color("ffb0d0"), Color("ffffff"), Color("c9a0ff")]     ## flowers in the lawn - never yellow

const HUD_COLOR := Color(0.8, 0.85, 0.95)
const HUD_BACK := Color(0.07, 0.05, 0.13, 0.94)
const MAP_ART := Vector2i(96, 66)   ## the track map, in art pixels
const MAP_PAD := 8.0                ## the panel's margin around the map
const MAP_POS := Vector2(1056, 62)  ## the panel's top-left corner on the screen
const MAP_ROAD := Color("c3cce8")

## The standings board: a panel like the track map's, mirrored to the left
## edge under the strip - one row per car, first place on top, with the car's
## colour, its name and an AI car's rank (Neon's row lit in his cyan). In the
## hall's small print (BOARD_TEXT) so all eight fit beside the road.
const BOARD_POS := Vector2(16, 62)  ## the panel's top-left corner on the screen
const BOARD_WIDTH := 184.0
const BOARD_PAD := 10.0             ## above the first row and below the last
const BOARD_ROW := 16.0             ## one row
const BOARD_TEXT := 8               ## font size of the rows
const BOARD_DIM := Color(0.6, 0.65, 0.8)    ## the rank tags
const BOARD_YOU := "YOU"            ## the tag on Neon's own row

## The cars. A car picture is CAR_ART square with the car's middle at its
## centre, painted once for each of CAR_HEADINGS directions and two frames
## (Neon's skirt, a plug's cord and Pac-Man's mouth move), the first time it
## is needed. One look per car of the field (racing_race.gd, ROSTER).
const CAR_VARIANTS := ["neon", "pacman", "plug_red", "plug_violet", "plug_orange", "plug_green",
		"plug_pink", "plug_blue"]
const CAR_TONES := {
	"plug_red": Platform.PLUG,
	"plug_violet": Platform.VIOLET,
	"plug_orange": Platform.METAL_STREET,
	"plug_green": [Color("3ccf6e"), Color("9cf5a8"), Color("1f8a48")],
	"plug_pink": [Color("ff5fa8"), Color("ffaad2"), Color("c02c78")],
	"plug_blue": [Color("3a78f2"), Color("92b8ff"), Color("2048b0")],
}
const PAC := Platform.PAC           ## Pac-Man's yellow [base, light, dark], machine 2's
const PELLET := Color(1.0, 0.85, 0.7)       ## machine 1's pellet
const CAR_ART := 36
const CAR_HEADINGS := 32
const CAR_FPS := 8.0
const CAR_SHADOW := Vector2(2, 3)   ## a car's shadow falls this far (art pixels)
const SKID_REAR := 7.7              ## the rear wheels' middle, art px behind the car's
const SKID_TRACK := 6.0             ## ... and art px out to either side of it
const SKID_ALPHA := 0.3             ## a fresh tire mark: the tyres' dark rubber, thinned

const ROOF_HIP := 0
const ROOF_GABLE := 1
const ROOF_FLAT := 2
## House shapes in tiles; the last one is a shed.
const HOUSE_SIZES := [Vector2i(5, 4), Vector2i(4, 4), Vector2i(5, 3), Vector2i(4, 3),
		Vector2i(3, 4), Vector2i(4, 5), Vector2i(3, 3)]
const LOT := 7                      ## a house lot is this many tiles square
const TOWN_SEED := 3107

## The grid's numbers, painted beside each box on the side away from the
## middle of the road: digits of 3 x 5 cells, each cell DIGIT_CELL art pixels.
const GRID_DIGITS := [
	[".#.", "##.", ".#.", ".#.", "###"],
	["##.", "..#", ".#.", "#..", "###"],
	["##.", "..#", ".#.", "..#", "##."],
	["#.#", "#.#", "###", "..#", "..#"],
	["###", "#..", "##.", "..#", "##."],
	[".##", "#..", "###", "#.#", "###"],
	["###", "..#", "..#", ".#.", ".#."],
	["###", "#.#", "###", "#.#", "###"],
]
const DIGIT_CELL := 2
const DIGIT_OUT := 31.0             ## world px from a box's middle line out to its number's middle

## The closed ground's fence. The race stops a car on the road side of the
## closure line (closure_line); the fence stands right behind it, GARDEN_FENCE
## world pixels deep on the closed side, so its near face is the line itself.
const CLOSED_EDGE := Track.ROAD_HALF + Track.CURB_WIDTH     ## the hump's gardens begin here
const GARDEN_FENCE := 10.0
const POST_EVERY := 3               ## a fence post every this many fence points
const BARRICADE := 14.0             ## world px deep: the striped board across each lane mouth
const STRIPE := 4.0                 ## art px of one stripe of it

var images := {}                    ## name -> Image, in art pixels
var textures := {}                  ## name -> ImageTexture of the same image
var font: Font

var _busy := PackedByteArray()      ## tiles the town may not build on


func _init() -> void:
	font = UiFont.load_font()
	_build_props()
	_build_hazards()
	_build_ground()
	_build_minimap()
	_build_halo()


## The screen size of a picture.
func size_of(key: String) -> Vector2:
	var img: Image = images[key]
	return Vector2(img.get_size()) * PX


# -------------------------------------------------------------------- draw

## The view's top-left corner in the world when it looks at `focus`: `focus`
## sits in the middle of the screen below the HUD strip, the view stops at the
## edges of the world and lands on whole pixels.
static func camera_for(focus: Vector2) -> Vector2:
	var view := focus - Vector2(SCREEN.x * 0.5, HUD_HEIGHT + (SCREEN.y - HUD_HEIGHT) * 0.5)
	return Vector2(clampf(view.x, 0.0, Track.WORLD_SIZE.x - SCREEN.x),
			clampf(view.y, -HUD_HEIGHT, Track.WORLD_SIZE.y - SCREEN.y)).round()


## The town, the road and everything that stands still.
func draw_world(ci: CanvasItem, cam: Vector2) -> void:
	ci.draw_texture_rect(textures["ground"], Rect2(-cam, Track.WORLD_SIZE), false)


## The hazard props of the circuit, on the road and under the cars.
func draw_hazards(ci: CanvasItem, cam: Vector2, t: float) -> void:
	for h in Track.hazards():
		var key := hazard_key(h, t)
		var at: Vector2 = h["pos"] - cam
		if h["type"] == Track.HAZARD_SPOOL:
			_blit(ci, key + "_shadow", at + CAR_SHADOW * PX)
		_blit(ci, key, at)


## The faint tire marks of a slide, under the cars: two thin dark lines, one
## behind each rear wheel, fading out over `life` seconds. `marks` are pieces
## of trail {from, from_heading, to, heading, time} (machine_3.gd), `now` the
## race time. Returns how many pieces were painted.
func draw_skid_marks(ci: CanvasItem, cam: Vector2, marks: Array, now: float, life: float) -> int:
	var strokes := skid_strokes(marks, cam, now, life)
	for stroke in strokes:
		ci.draw_line(stroke["a"], stroke["b"], stroke["color"], PX)
	return int(strokes.size() / 2.0)


## The lines draw_skid_marks paints, as [{a, b, color}] in screen pixels: for
## every piece of trail still on the road, one line behind each rear wheel
## from where the car was to where it went - fading with the piece's age.
static func skid_strokes(marks: Array, cam: Vector2, now: float, life: float) -> Array:
	var strokes := []
	for mark in marks:
		var fade := 1.0 - (now - float(mark["time"])) / life
		if fade <= 0.0:
			continue
		var color := Color(TYRE[0], SKID_ALPHA * minf(fade, 1.0))
		for side in [-1.0, 1.0]:
			strokes.append({"a": (rear_wheel(mark["from"], mark["from_heading"], side) - cam).round(),
					"b": (rear_wheel(mark["to"], mark["heading"], side) - cam).round(), "color": color})
	return strokes


## Where a car's rear wheel on `side` (-1 left, 1 right) touches the road when
## its middle is at world `pos` and its nose points along `heading`.
static func rear_wheel(pos: Vector2, heading: Vector2, side: float) -> Vector2:
	var ahead := heading.normalized()
	return pos + (-ahead * SKID_REAR + Track.right_of(ahead) * SKID_TRACK * side) * PX


## The picture of a hazard at time `t` (a puddle glints, the rest is still).
func hazard_key(hazard: Dictionary, t: float) -> String:
	match hazard["type"]:
		Track.HAZARD_PUDDLE:
			return "puddle_%d_%d" % [int(hazard["radius"]), int(t * 2.0) % 2]
		Track.HAZARD_SPOOL:
			return "spool"
	return "manhole"


## One car: its middle at world `pos`, its nose pointing along `heading`
## (any length). `variant` is one of CAR_VARIANTS; "neon" is the player.
func draw_car(ci: CanvasItem, cam: Vector2, pos: Vector2, heading: Vector2, variant: String,
		t: float) -> void:
	var key := car_key(variant, heading, t)
	var at := pos - cam
	_blit(ci, key + "_shadow", at + CAR_SHADOW * PX)
	if variant == "neon":
		_blit(ci, "halo", at)
	_blit(ci, key, at)


## The picture of a car for a direction and a moment, painted on first use.
func car_key(variant: String, heading: Vector2, t: float) -> String:
	var turn := posmod(int(round(heading.angle() / TAU * CAR_HEADINGS)), CAR_HEADINGS)
	var key := "car_%s_%d_%d" % [variant, turn, int(t * CAR_FPS) % 2]
	if not images.has(key):
		_build_car(key, variant, turn, int(t * CAR_FPS) % 2)
	return key


## The HUD: the dark strip with what `info` says, the track map with one
## mark for each of `cars` ([{pos, variant}], world positions) and, given a
## `board` (racing_race.gd, board()), the standings beside it. `info`:
##   title   the machine's name on the strip        ("TOWN CIRCUIT")
##   lap, laps       "LAP 1/3"
##   place, racers   "POS 1/2", in Neon's cyan
##   time    seconds, shown as "TIME 0:00.0"
func draw_hud(ci: CanvasItem, info: Dictionary, cars: Array, board: Array = []) -> void:
	ci.draw_rect(Rect2(0.0, 0.0, SCREEN.x, HUD_HEIGHT), HUD_BACK)
	ci.draw_rect(Rect2(0.0, HUD_HEIGHT - 2.0 * PX, SCREEN.x, PX), IRON[0])
	ci.draw_rect(Rect2(0.0, HUD_HEIGHT - PX, SCREEN.x, PX), OUT)
	ci.draw_string(font, Vector2(0, 36), hud_title(info), HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 24,
			HUD_COLOR)
	ci.draw_string(font, Vector2(24, 36), hud_place(info), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16,
			NEON_SOLID)
	ci.draw_string(font, Vector2(0, 36), hud_time(info), HORIZONTAL_ALIGNMENT_RIGHT, SCREEN.x - 24.0, 16,
			HUD_COLOR)
	draw_minimap(ci, MAP_POS, cars)
	if not board.is_empty():
		draw_board(ci, board)


## The start, over the middle of the screen (racing_race.gd, start_phase()):
## the countdown 3, 2, 1 in big print, then GO! for a second, and under it the
## line calling out Pac-Man's early start while `cheat` holds.
func draw_start(ci: CanvasItem, phase: Dictionary) -> void:
	var big := ""
	if phase.get("countdown", 0) > 0:
		big = str(phase["countdown"])
	elif phase.get("go", false):
		big = "GO!"
	var base := SCREEN.y * 0.5 + 36.0
	if big != "":
		ci.draw_string_outline(font, Vector2(0, base), big, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 72,
				12, OUT)
		ci.draw_string(font, Vector2(0, base), big, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 72,
				NEON_SOLID if big == "GO!" else HUD_COLOR)
	if phase.get("cheat", false):
		ci.draw_string_outline(font, Vector2(0, base + 56.0), "PAC-MAN JUMPED THE START!",
				HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 16, 6, OUT)
		ci.draw_string(font, Vector2(0, base + 56.0), "PAC-MAN JUMPED THE START!",
				HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 16, HUD_COLOR)


static func hud_title(info: Dictionary) -> String:
	return "%s - LAP %d/%d" % [info.get("title", "TOWN CIRCUIT"), info.get("lap", 1), info.get("laps", 3)]


static func hud_place(info: Dictionary) -> String:
	return "POS %d/%d" % [info.get("place", 1), info.get("racers", 1)]


static func hud_time(info: Dictionary) -> String:
	var time: float = maxf(0.0, info.get("time", 0.0))
	var tenths := int(time * 10.0)
	return "TIME %d:%02d.%d" % [tenths / 600, (tenths / 10) % 60, tenths % 10]


## The track map: a small dark panel at `at` (its top-left corner on the
## screen) with the whole course - the closed dirt lane is not on it - and a
## mark for every car - Neon's is the cyan one and lies on top.
func draw_minimap(ci: CanvasItem, at: Vector2, cars: Array) -> void:
	_panel(ci, Rect2(at, size_of("minimap") + Vector2(MAP_PAD, MAP_PAD) * 2.0))
	ci.draw_texture_rect(textures["minimap"], Rect2(at + Vector2(MAP_PAD, MAP_PAD), size_of("minimap")),
			false)
	var ordered := cars.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["variant"] != "neon" and b["variant"] == "neon")
	for car in ordered:
		_mark(ci, (at + Vector2(MAP_PAD, MAP_PAD) + map_point(car["pos"]) * PX).snappedf(PX), car["variant"])


## The screen rectangle of the track map's panel (its frame included).
static func minimap_rect() -> Rect2:
	var size := Vector2(MAP_ART) * PX + Vector2(MAP_PAD, MAP_PAD) * 2.0
	return Rect2(MAP_POS, size).grow(PX)


## The standings board: one row a car, first place on top (see board_lines).
func draw_board(ci: CanvasItem, board: Array) -> void:
	_panel(ci, board_rect().grow(-PX))
	for line in board_lines(board):
		var row: Rect2 = line["rect"]
		if line["player"]:
			ci.draw_rect(row, Color(NEON_SOLID, 0.16))
			ci.draw_rect(Rect2(row.position, Vector2(PX, row.size.y)), NEON_SOLID)
		var base := row.position.y + 12.0
		ci.draw_string(font, Vector2(line["place_x"], base), line["place"], HORIZONTAL_ALIGNMENT_LEFT,
				-1.0, BOARD_TEXT, line["colour"])
		_mark(ci, line["chip"], line["variant"], 3.0)
		ci.draw_string(font, Vector2(line["name_x"], base), line["name"], HORIZONTAL_ALIGNMENT_LEFT,
				-1.0, BOARD_TEXT, line["colour"])
		ci.draw_string(font, Vector2(row.position.x, base), line["tag"], HORIZONTAL_ALIGNMENT_RIGHT,
				row.size.x - 6.0, BOARD_TEXT, line["tag_colour"])


## The screen rectangle of the standings board's panel (its frame included),
## as tall as the track map's on the other side.
static func board_rect() -> Rect2:
	return Rect2(BOARD_POS, Vector2(BOARD_WIDTH, BOARD_PAD * 2.0 + BOARD_ROW * Race.RACERS)).grow(PX)


## What the board shows, row by row, for a `board` from racing_race.gd: the
## row's screen `rect`, the `place` ("1"), the car's `name`, its `tag` (an AI
## car's rank, "YOU" on Neon's row), where the place, the colour `chip` and
## the name go, the text `colour` and whether it is the `player`'s row.
static func board_lines(board: Array) -> Array:
	var lines := []
	for k in board.size():
		var row: Dictionary = board[k]
		var rect := Rect2(BOARD_POS + Vector2(PX, BOARD_PAD + BOARD_ROW * k),
				Vector2(BOARD_WIDTH - 2.0 * PX, BOARD_ROW))
		var player: bool = row["player"]
		lines.append({
			"rect": rect, "player": player, "variant": row["variant"],
			"place": str(row["place"]), "place_x": rect.position.x + 8.0,
			"chip": rect.position + Vector2(32.0, BOARD_ROW * 0.5),
			"name": row["name"], "name_x": rect.position.x + 44.0,
			"tag": BOARD_YOU if player else row["rank"],
			"colour": NEON_SOLID if player else HUD_COLOR,
			"tag_colour": NEON_SOLID if player else BOARD_DIM,
		})
	return lines


## A dark HUD panel with the track map's frame round `box`.
static func _panel(ci: CanvasItem, box: Rect2) -> void:
	ci.draw_rect(box.grow(PX), OUT)
	ci.draw_rect(box, IRON[2])
	ci.draw_rect(box.grow(-PX), Color(HUD_BACK, 1.0))


## A car's mark - on the track map and on the board alike - centred at `at`:
## a small square in its colour, `size` art px from its middle to its edge
## (on the map Neon's is a size larger), Neon's with a white heart.
static func _mark(ci: CanvasItem, at: Vector2, variant: String, size := 2.0) -> void:
	var neon := variant == "neon"
	var half := maxf(size, 3.0 if neon else 0.0) * PX
	ci.draw_rect(Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0), OUT)
	ci.draw_rect(Rect2(at - Vector2(half - PX, half - PX), Vector2(half - PX, half - PX) * 2.0),
			car_colour(variant))
	if neon:
		ci.draw_rect(Rect2(at - Vector2(PX, PX), Vector2(PX, PX)), WHITE)


## A world point on the track map, in the map's own art pixels.
static func map_point(world: Vector2) -> Vector2:
	return world * (float(MAP_ART.x) / Track.WORLD_SIZE.x)


## The colour a car is known by (its mark on the map and the board): Neon's
## cyan, Pac-Man's yellow, a plug car's own colour.
static func car_colour(variant: String) -> Color:
	match variant:
		"neon":
			return NEON_SOLID
		"pacman":
			return PAC[0]
	return CAR_TONES.get(variant, CAR_TONES["plug_red"])[0]


## One picture with its middle at a screen position, in whole pixels.
func _blit(ci: CanvasItem, key: String, middle: Vector2) -> void:
	var size := size_of(key)
	ci.draw_texture_rect(textures[key], Rect2((middle - size * 0.5).round(), size), false)


# ------------------------------------------------------------ paint helpers

static func _new(w: int, h: int) -> Image:
	return Image.create_empty(w, h, false, Image.FORMAT_RGBA8)


func _add(key: String, img: Image) -> void:
	images[key] = img
	textures[key] = ImageTexture.create_from_image(img)


## The colour as an image stores it (8 bits a channel), as one number.
static func _code(c: Color) -> int:
	var probe := _new(1, 1)
	probe.set_pixel(0, 0, c)
	return probe.get_pixel(0, 0).to_rgba32()


static func _hash(a: int, b: int, c: int) -> int:
	return ((a * 73856093) ^ (b * 19349663) ^ (c * 83492791)) & 0x7fffffff


static func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func _box(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), c)


static func _disc(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	for y in range(int(floor(cy - r)), int(ceil(cy + r)) + 1):
		for x in range(int(floor(cx - r)), int(ceil(cx + r)) + 1):
			if Vector2(x + 0.5 - cx, y + 0.5 - cy).length_squared() <= r * r:
				_put(img, x, y, c)


## A dark line around everything painted so far.
static func _outline(img: Image, c: Color) -> void:
	var src: Image = img.duplicate()
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.0:
				continue
			if (x > 0 and src.get_pixel(x - 1, y).a > 0.0) or (x < w - 1 and src.get_pixel(x + 1, y).a > 0.0) \
					or (y > 0 and src.get_pixel(x, y - 1).a > 0.0) \
					or (y < h - 1 and src.get_pixel(x, y + 1).a > 0.0):
				img.set_pixel(x, y, c)


## The flat shadow a picture throws.
static func _shadow_of(img: Image) -> Image:
	var out := _new(img.get_width(), img.get_height())
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.0:
				out.set_pixel(x, y, SHADOW)
	return out


## Fills the inside of `loops` (closed outlines in art pixels) by the even-odd
## rule, row by row: two loops, one inside the other, make a ring.
static func _fill(img: Image, loops: Array, c: Color) -> void:
	var w := img.get_width()
	var top := img.get_height()
	var bottom := -1
	for loop in loops:
		for p in loop:
			top = mini(top, int(floor(p.y)))
			bottom = maxi(bottom, int(ceil(p.y)))
	top = maxi(top, 0)
	bottom = mini(bottom, img.get_height() - 1)
	if bottom < top:
		return
	var rows: Array = []
	for i in bottom - top + 1:
		rows.append([])
	for loop in loops:
		var n: int = loop.size()
		for i in n:
			var a: Vector2 = loop[i]
			var b: Vector2 = loop[(i + 1) % n]
			if a.y == b.y:
				continue
			if a.y > b.y:
				var swap := a
				a = b
				b = swap
			# The rows whose middle lies between the two ends.
			var slope := (b.x - a.x) / (b.y - a.y)
			for y in range(maxi(int(ceil(a.y - 0.5)), top), mini(int(ceil(b.y - 0.5)) - 1, bottom) + 1):
				rows[y - top].append(a.x + slope * (y + 0.5 - a.y))
	for i in rows.size():
		var xs: Array = rows[i]
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			var x0 := maxi(int(ceil(xs[k] - 0.5)), 0)
			var x1 := mini(int(ceil(xs[k + 1] - 0.5)), w)
			if x1 > x0:
				img.fill_rect(Rect2i(x0, top + i, x1 - x0, 1), c)


## A path moved sideways by `d` art pixels (positive: to its right).
static func _side(pts: PackedVector2Array, closed: bool, d: float) -> PackedVector2Array:
	var n := pts.size()
	var out := PackedVector2Array()
	out.resize(n)
	for i in n:
		var before := pts[(i + n - 1) % n] if closed else pts[maxi(i - 1, 0)]
		var after := pts[(i + 1) % n] if closed else pts[mini(i + 1, n - 1)]
		out[i] = pts[i] + Track.right_of((after - before).normalized()) * d
	return out


## A band `half` art pixels to each side of a path.
static func _stroke(img: Image, pts: PackedVector2Array, closed: bool, half: float, c: Color) -> void:
	if pts.size() < 2:
		return
	if closed:
		_fill(img, [_side(pts, true, half), _side(pts, true, -half)], c)
		return
	var edge := _side(pts, false, half)
	var back := _side(pts, false, -half)
	back.reverse()
	edge.append_array(back)
	_fill(img, [edge], c)


## World points as art pixels.
static func _art(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in pts.size():
		out[i] = pts[i] / PX
	return out


## A wobbly round patch: its outline in art pixels.
static func _blob(middle: Vector2, radius: float, salt: float, grow := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		var r := radius * (1.0 + 0.12 * sin(3.0 * a + salt) + 0.07 * sin(5.0 * a + 2.3 * salt)) + grow
		out.append(middle + Vector2(cos(a), sin(a)) * r)
	return out


# ------------------------------------------------------------------ ground

## The whole world in one picture: grass, the dirt beside the road, the closed
## gardens' lawn, the road with its curbs and paint, the closed shortcut
## between its fences, the gardens' fence, and the town.
func _build_ground() -> void:
	var size := Vector2i(Track.WORLD_SIZE / PX)
	var g := _new(size.x, size.y)
	_paint_grass(g)
	_paint_runoffs(g)
	_paint_verge(g)
	_paint_gardens(g)
	_paint_road(g)
	_paint_marks(g)
	_speckle(g)
	_mark_busy()
	_paint_roadside(g)
	_paint_lane_fences(g)
	_paint_closures(g)
	_paint_town(g)
	_add("ground", g)


func _paint_grass(g: Image) -> void:
	var tiles: Array = []
	for salt in 4:
		var tile := _new(32, 32)
		tile.fill(GRASS[0])
		for i in 9:
			var k := _hash(i, salt, 11)
			tile.set_pixel(k % 31, (k >> 8) % 32, GRASS[2])
			tile.set_pixel(k % 31 + 1, (k >> 8) % 32, GRASS[2])
		for i in 5:
			var k := _hash(i, salt, 29)
			tile.set_pixel(k % 32, (k >> 8) % 31, GRASS[1])
			tile.set_pixel(k % 32, (k >> 8) % 31 + 1, GRASS[1])
		if salt == 3:                                # a daisy
			tile.set_pixel(20, 9, WHITE)
			tile.set_pixel(21, 10, Color("ffb0d0"))
		tiles.append(tile)
	for ty in range(0, g.get_height(), 32):
		for tx in range(0, g.get_width(), 32):
			var pick := _hash(tx / 32, ty / 32, 7) % 5
			g.blit_rect(tiles[mini(pick, 3)], Rect2i(0, 0, 32, 32), Vector2i(tx, ty))


## Bare earth where the cars run wide: outside the three square bends.
func _paint_runoffs(g: Image) -> void:
	for i in [2, 3, 8]:
		var corner: Vector2 = Track.CORNERS[i][0]
		var before: Vector2 = Track.CORNERS[i - 1][0]
		var after: Vector2 = Track.CORNERS[(i + 1) % Track.CORNERS.size()][0]
		var outward := ((corner - before).normalized() + (corner - after).normalized()).normalized()
		var middle := (corner + outward * 0.6) * TILE_ART
		_fill(g, [_blob(middle, 4.6 * TILE_ART, float(i), 1.0)], DIRT[2])
		_fill(g, [_blob(middle, 4.6 * TILE_ART, float(i))], DIRT[0])


## A worn strip of earth along both curbs, now wide, now gone.
func _paint_verge(g: Image) -> void:
	var mid := Track.centerline()
	var n := mid.size()
	var reach := Track.ROAD_HALF + Track.CURB_WIDTH + PX
	for grow in [PX, 0.0]:
		var loops: Array = []
		for side in [-1.0, 1.0]:
			var loop := PackedVector2Array()
			for i in n:
				var u := TAU * i / n
				var wide := 9.0 + 9.0 * sin(5.0 * u + 1.7 * side) + 7.0 * sin(13.0 * u + 0.6 + side)
				var right := Track.right_of((mid[(i + 1) % n] - mid[(i + n - 1) % n]).normalized())
				loop.append((mid[i] + right * side * (reach + (wide + grow if wide > 0.0 else 0.0))) / PX)
			loops.append(loop)
		_fill(g, loops, DIRT[2] if grow > 0.0 else DIRT[0])


func _paint_road(g: Image) -> void:
	var half := Track.ROAD_HALF
	var curb := Track.CURB_WIDTH
	var n := Track.centerline().size()
	# The shortcut's earth goes first: the lane is closed, so the curb runs on
	# unbroken across its two mouths (as the race lets a car drive the curb
	# there) and the asphalt covers its ends.
	var lane := _art(Track.shortcut())
	var lane_half := Track.SHORTCUT_WIDTH * 0.5 / PX
	_stroke(g, lane, false, lane_half + 1.0, DIRT[2])
	_stroke(g, lane, false, lane_half, DIRT[0])
	for rut in [-7.0, 7.0]:
		_stroke(g, _side(lane, false, rut), false, 1.0, DIRT[1])
	_fill(g, [_art(Track.offset_loop(half + curb + PX)), _art(Track.offset_loop(-half - curb - PX))], OUT)
	_fill(g, [_art(Track.offset_loop(half + curb)), _art(Track.offset_loop(-half - curb))], CURB_CREAM)
	# Red stripes, two steps long, every other two steps.
	for side in [-1.0, 1.0]:
		var inner := _art(Track.offset_loop(side * half))
		var outer := _art(Track.offset_loop(side * (half + curb)))
		for i in range(0, n, 4):
			_fill(g, [PackedVector2Array([inner[i], inner[i + 1], inner[(i + 2) % n],
					outer[(i + 2) % n], outer[i + 1], outer[i]])], CURB_RED)
	_fill(g, [_art(Track.offset_loop(half)), _art(Track.offset_loop(-half))], ASPHALT[2])
	_fill(g, [_art(Track.offset_loop(half - PX)), _art(Track.offset_loop(-half + PX))], ASPHALT[0])


## The paint on the asphalt: worn dashes down the middle, the chequered start
## line and behind it a numbered box for each car of the field.
func _paint_marks(g: Image) -> void:
	var mid := _art(Track.centerline())
	var n := mid.size()
	var clear_of_grid := int(ceil((Track.GRID_FIRST + Track.GRID_ROW * Race.RACERS) / Track.step()))
	for i in range(4, n - clear_of_grid, 4):
		_stroke(g, PackedVector2Array([mid[i], mid[i + 1]]), false, 1.0, ROAD_LINE)
	var line := Track.start()
	var ahead: Vector2 = line["heading"]
	var right := Track.right_of(ahead)
	var from: Vector2 = line["pos"] / PX - right * (Track.ROAD_HALF / PX - 2.0) - ahead * 4.0
	var checks := int((Track.ROAD_WIDTH / PX - 4.0) / 4.0)
	for row in checks:
		for col in 2:
			var at := from + right * (row * 4.0) + ahead * (col * 4.0)
			_fill(g, [PackedVector2Array([at, at + ahead * 4.0, at + ahead * 4.0 + right * 4.0,
					at + right * 4.0])], PAINT if (row + col) % 2 == 0 else OUT)
	var slots: Array = Race.grid_slots()
	for k in slots.size():
		var slot: Dictionary = slots[k]
		var nose: Vector2 = slot["pos"] / PX + slot["heading"] * 15.0
		var along: Vector2 = slot["heading"]
		var across := Track.right_of(along)
		_stroke(g, PackedVector2Array([nose - across * 11.0, nose + across * 11.0]), false, 1.0, PAINT)
		for s in [-1.0, 1.0]:
			_stroke(g, PackedVector2Array([nose + across * s * 10.0, nose + across * s * 10.0 - along * 9.0]),
					false, 1.0, PAINT)
		var digit := grid_number_rect(k)
		var glyph: Array = GRID_DIGITS[k]
		for row in glyph.size():
			for col in String(glyph[row]).length():
				if String(glyph[row])[col] == "#":
					_box(g, digit.position.x + col * DIGIT_CELL, digit.position.y + row * DIGIT_CELL,
							DIGIT_CELL, DIGIT_CELL, PAINT)


## Where slot `k`'s number (k + 1) is painted, in art pixels of the ground:
## upright, beside its box on the side away from the middle of the road.
static func grid_number_rect(k: int) -> Rect2i:
	var slot: Dictionary = Race.grid_slots()[k]
	var side := -1.0 if k % 2 == 0 else 1.0           # as the grid staggers its files
	var middle: Vector2 = slot["pos"] + Track.right_of(slot["heading"]) * side * DIGIT_OUT
	var size := Vector2i(3, 5) * DIGIT_CELL
	return Rect2i(Vector2i((middle / PX).round()) - size / 2, size)


## Grit: small dark and light flecks on the asphalt and on the bare earth.
func _speckle(g: Image) -> void:
	var road := _code(ASPHALT[0])
	var earth := _code(DIRT[0])
	var rng := RandomNumberGenerator.new()
	rng.seed = TOWN_SEED
	var w := g.get_width()
	var h := g.get_height()
	for i in (w * h) / 44:
		var x := rng.randi_range(1, w - 3)
		var y := rng.randi_range(1, h - 2)
		var here := g.get_pixel(x, y).to_rgba32()
		if here != road and here != earth:
			continue
		var tones: Array = ASPHALT if here == road else DIRT
		if g.get_pixel(x + 1, y).to_rgba32() != here:
			continue
		if i % 3 == 0:
			g.set_pixel(x, y, tones[1])
		else:
			g.set_pixel(x, y, tones[2])
			g.set_pixel(x + 1, y, tones[2])


# -------------------------------------------------------------------- town

func _tile_index(x: int, y: int) -> int:
	return y * Track.SIZE_TILES.x + x


## Marks the tiles the road, its verge and the shortcut need for themselves.
func _mark_busy() -> void:
	_busy.resize(Track.SIZE_TILES.x * Track.SIZE_TILES.y)
	_busy.fill(0)
	_mark_path(Track.centerline(), Track.ROAD_HALF + Track.CURB_WIDTH + 46.0)
	_mark_path(Track.shortcut(), Track.SHORTCUT_WIDTH * 0.5 + 26.0)
	for run in closure_fence():                      # the closed gardens' fence
		_mark_path(run, GARDEN_FENCE)
	for i in [2, 3, 8]:                              # the run-off earth
		var corner: Vector2 = Track.CORNERS[i][0]
		_mark_path(PackedVector2Array([corner * Track.TILE]), 6.0 * Track.TILE)


func _mark_path(pts: PackedVector2Array, reach: float) -> void:
	var span := int(ceil(reach / Track.TILE)) + 1
	for p in pts:
		var tile := Vector2i(p / Track.TILE)
		for y in range(maxi(tile.y - span, 0), mini(tile.y + span, Track.SIZE_TILES.y - 1) + 1):
			for x in range(maxi(tile.x - span, 0), mini(tile.x + span, Track.SIZE_TILES.x - 1) + 1):
				if (Vector2(x + 0.5, y + 0.5) * Track.TILE).distance_to(p) <= reach + Track.TILE * 0.5:
					_busy[_tile_index(x, y)] = 1


func _free(tiles: Rect2i) -> bool:
	if tiles.position.x < 0 or tiles.position.y < 0 or tiles.end.x > Track.SIZE_TILES.x \
			or tiles.end.y > Track.SIZE_TILES.y:
		return false
	for y in range(tiles.position.y, tiles.end.y):
		for x in range(tiles.position.x, tiles.end.x):
			if _busy[_tile_index(x, y)] != 0:
				return false
	return true


func _take(tiles: Rect2i) -> void:
	for y in range(tiles.position.y, tiles.end.y):
		for x in range(tiles.position.x, tiles.end.x):
			_busy[_tile_index(x, y)] = 1


## Stamps a picture and the shadow it throws to the lower right.
func _plant(g: Image, key: String, at: Vector2i, shadow := 3) -> void:
	var img: Image = images[key]
	var box := Rect2i(Vector2i.ZERO, img.get_size())
	if shadow > 0:
		g.blend_rect(images[key + "_shadow"], box, at + Vector2i(shadow, shadow))
	g.blend_rect(img, box, at)


## What stands right beside the road: tyre walls around the run-offs, a post
## at each end of every checkpoint gate, chequered boards at the start line.
func _paint_roadside(g: Image) -> void:
	var mid := Track.centerline()
	var n := mid.size()
	var wall := _art(Track.offset_loop(-(Track.ROAD_HALF + Track.CURB_WIDTH + 44.0)))
	for i in [2, 3, 8]:
		var corner: Vector2 = Track.CORNERS[i][0] * Track.TILE
		var reach: float = Track.CORNERS[i][1] * Track.TILE * 1.5
		var count := 0
		for k in n:
			if mid[k].distance_to(corner) > reach:
				continue
			_plant(g, "tyre_%d" % (count / 2 % 2), Vector2i(wall[k].round()) - Vector2i(5, 5), 2)
			count += 1
	for gate in Track.checkpoints():
		for end in [[gate["a"], -1.0], [gate["b"], 1.0]]:
			var out: Vector2 = Track.right_of(gate["heading"]) * end[1] * 12.0
			_plant(g, "post", Vector2i(((end[0] + out) / PX).round()) - Vector2i(4, 4), 2)
	var line := Track.start()
	for end in [[line["a"], -1.0], [line["b"], 1.0]]:
		var out: Vector2 = Track.right_of(line["heading"]) * end[1] * 20.0
		_plant(g, "flag", Vector2i(((end[0] + out) / PX).round()) - Vector2i(6, 6), 2)


## The two fences of the shortcut, from the gardens' fence on (see
## _paint_closures), which they meet.
func _paint_lane_fences(g: Image) -> void:
	var lane := _art(Track.shortcut())
	var clear := CLOSED_EDGE + GARDEN_FENCE * 0.5
	for side in [-1.0, 1.0]:
		var line := _side(lane, false, side * (Track.SHORTCUT_WIDTH * 0.5 / PX + 3.5))
		var run := PackedVector2Array()
		for p in line:
			if absf(Track.nearest(p * PX)["offset"]) > clear:
				run.append(p)
		_fence(g, run)


## A board fence along `run` (art pixels): a pale rail with a post every
## POST_EVERY points, as the yards' and the lane's.
static func _fence(g: Image, run: PackedVector2Array) -> void:
	_stroke(g, run, false, 2.5, OUT)
	_stroke(g, run, false, 1.5, FENCE[0])
	for i in range(0, run.size(), POST_EVERY):
		var post := Vector2i(run[i].round())
		_box(g, post.x - 2, post.y - 2, 5, 5, OUT)
		_box(g, post.x - 1, post.y - 1, 3, 3, FENCE[1])
		_put(g, post.x + 1, post.y + 1, FENCE[2])


# ------------------------------------------------------------ closed ground

## The line the race stops cars at round the closed ground of the hump, in
## world pixels (racing_race.gd: _in_gardens, with the fenced dirt lane inside
## that ground). It runs up from below the bottom edge of the world to the
## curb where the dirt lane leaves the road, along the outer edge of the
## hump's curb - across the lane's mouth like everywhere else - and down past
## the bottom edge again from where the lane comes back. The closed ground
## lies on its left as it runs (the hump's outside, as the road runs), the
## road, its curbs and the open grass on its right.
##
## Its two straight runs are where the race's gardens end beyond the curb: at
## the nearest bit of road that is no longer the hump's - the line square to
## the road's segment at each end of the lane, the very points the race takes
## as the hump's ends (Track.shortcut_ends).
static func closure_line() -> PackedVector2Array:
	var ends := Track.shortcut_ends()
	var from: float = ends["entry"]["distance"]
	var to: float = ends["exit"]["distance"]
	var east := closure_foot(from)
	var west := closure_foot(to)
	var line := PackedVector2Array([east["at"] + east["out"] * east["reach"],
			east["at"] + east["out"] * CLOSED_EDGE])
	line.append_array(_curb_edge(from, to, CLOSED_EDGE))
	line.append_array(PackedVector2Array([west["at"] + west["out"] * CLOSED_EDGE,
			west["at"] + west["out"] * west["reach"]]))
	return line


## Where the closure line leaves the road `distance` along the lap (one end
## of the lane): `at` on the middle of the road, the road's segment there as
## `dir`, `out` square to it on the closed side and the `reach` along `out`
## that takes the line past the bottom edge of the world.
static func closure_foot(distance: float) -> Dictionary:
	var mid := Track.centerline()
	var i := int(distance / Track.step()) % mid.size()
	var dir := (mid[(i + 1) % mid.size()] - mid[i]).normalized()
	var at := Track.point_at(distance)
	var out := -Track.right_of(dir)
	var reach := (Track.WORLD_SIZE.y + 4.0 * PX - at.y) / maxf(out.y, 0.05)
	return {"at": at, "dir": dir, "out": out, "reach": reach}


## The road's left-hand side `offset` world px out, strictly between two
## distances along the lap (the centerline's own points, moved out).
static func _curb_edge(from: float, to: float, offset: float) -> PackedVector2Array:
	var edge := Track.offset_loop(-offset)
	var step := Track.step()
	var out := PackedVector2Array()
	for i in range(int(ceil(from / step)), int(floor(to / step)) + 1):
		var d := i * step
		if d > from and d < to:
			out.append(edge[i % edge.size()])
	return out


## The middle of the closed ground's fence, in world pixels, in three runs:
## up from the bottom edge at the lane's entry, along the hump's curb, down
## to the bottom edge at its exit. It stands GARDEN_FENCE deep behind the
## closure line, so the line is its near face everywhere.
static func closure_fence() -> Array:
	var ends := Track.shortcut_ends()
	var from: float = ends["entry"]["distance"]
	var to: float = ends["exit"]["distance"]
	var half := GARDEN_FENCE * 0.5
	var east := closure_foot(from)
	var west := closure_foot(to)
	var curb := PackedVector2Array([east["at"] + east["out"] * (CLOSED_EDGE + half)])
	curb.append_array(_curb_edge(from, to, CLOSED_EDGE + half))
	curb.append(west["at"] + west["out"] * (CLOSED_EDGE + half))
	# The two runs down stand on the closed side of their line: into the hump
	# from the entry, back from the exit.
	var east_run := PackedVector2Array([east["at"] + east["dir"] * half + east["out"] * east["reach"],
			east["at"] + east["dir"] * half + east["out"] * CLOSED_EDGE])
	var west_run := PackedVector2Array([west["at"] - west["dir"] * half + west["out"] * CLOSED_EDGE,
			west["at"] - west["dir"] * half + west["out"] * west["reach"]])
	return [_dense(east_run, Track.SAMPLE_STEP), curb, _dense(west_run, Track.SAMPLE_STEP)]


## Where the closed dirt lane's middle meets the gardens' fence: {pos, into}
## for its `entry` and its `exit` - the point in world pixels and the way
## into the lane from there.
static func lane_mouths() -> Dictionary:
	var lane := Track.shortcut()
	var at := CLOSED_EDGE + GARDEN_FENCE * 0.5
	var out := {}
	for end in [["entry", 1], ["exit", -1]]:
		var first: int = 0 if end[1] > 0 else lane.size() - 1
		var i := first
		var was: float = absf(Track.nearest(lane[i])["offset"])
		while true:
			var j: int = i + end[1]
			var off: float = absf(Track.nearest(lane[j])["offset"])
			if off >= at:
				var f := (at - was) / maxf(off - was, 0.0001)
				out[end[0]] = {"pos": lane[i].lerp(lane[j], f), "into": (lane[j] - lane[i]).normalized()}
				break
			i = j
			was = off
	return out


## A path as points about `gap` apart, every corner kept.
static func _dense(pts: PackedVector2Array, gap: float) -> PackedVector2Array:
	var out := PackedVector2Array([pts[0]])
	for i in range(1, pts.size()):
		var n := maxi(1, int(ceil(pts[i - 1].distance_to(pts[i]) / gap)))
		for k in range(1, n + 1):
			out.append(pts[i - 1].lerp(pts[i], float(k) / n))
	return out


## The closed gardens: inside the closure line a mown lawn of their own, in
## stripes, with a few flowers - the town's houses, yards and trees go on top
## of it later, the road and the lane's earth over its edges.
func _paint_gardens(g: Image) -> void:
	var poly := _art(closure_line())
	var box := Rect2i(Vector2i(poly[0]), Vector2i.ZERO)
	for p in poly:
		box = box.expand(Vector2i(p.floor()))
	box = box.grow(2).intersection(Rect2i(Vector2i.ZERO, g.get_size()))
	var mask := _new(box.size.x, box.size.y)
	var local := PackedVector2Array()
	for p in poly:
		local.append(p - Vector2(box.position))
	_fill(mask, [local], WHITE)
	var lawn := _new(box.size.x, box.size.y)
	for y in box.size.y:
		lawn.fill_rect(Rect2i(0, y, box.size.x, 1), GARDEN[((box.position.y + y) / 6) % 2])
	for i in (box.size.x * box.size.y) / 90:
		var k := _hash(i, box.position.x, 41)
		var x := k % (box.size.x - 2)
		var y := (k >> 11) % (box.size.y - 2)
		if i % 9 == 0:                                   # a flower on its leaf
			lawn.set_pixel(x, y, BLOOMS[(k >> 5) % BLOOMS.size()])
			lawn.set_pixel(x, y + 1, LEAF[2])
		else:                                            # a mown tuft
			lawn.set_pixel(x, y, GARDEN[2])
			lawn.set_pixel(x + 1, y, GARDEN[2])
	g.blit_rect_mask(lawn, mask, Rect2i(Vector2i.ZERO, box.size), box.position)


## The closed ground's fence along the closure line, and across each mouth of
## the dirt lane a red and white barricade with a no-entry sign behind it.
func _paint_closures(g: Image) -> void:
	var fence := closure_fence()
	for run in fence:
		_fence(g, _art(run))
	# The barricade is a board half as deep again as the fence, its near face
	# on the closure line too, so it stands out from the striped curb beside it.
	var mouths := lane_mouths()
	var reach := Track.SHORTCUT_WIDTH * 0.5 + 3.5 * PX           # the lane's own fences
	var ends_of := Track.shortcut_ends()
	var bar_line := _art(_dense(_curb_edge(ends_of["entry"]["distance"], ends_of["exit"]["distance"],
			CLOSED_EDGE + BARRICADE * 0.5), PX * 0.5))
	for end in ["entry", "exit"]:
		var mouth: Dictionary = mouths[end]
		var span := PackedVector2Array()
		for p in bar_line:
			if (p * PX).distance_to(mouth["pos"]) <= reach:
				span.append(p)
		_stroke(g, span, false, BARRICADE * 0.5 / PX, OUT)
		var walked := 0.0
		for i in span.size():
			if i > 0:
				walked += span[i].distance_to(span[i - 1])
			_disc(g, span[i].x, span[i].y, BARRICADE * 0.5 / PX - 1.2,
					CURB_RED if int(walked / STRIPE) % 2 == 0 else CURB_CREAM)
		for p in [span[0], span[span.size() - 1]]:
			_plant(g, "post", Vector2i(p.round()) - Vector2i(4, 4), 2)
		var sign_at: Vector2 = (mouth["pos"] + mouth["into"] * 26.0) / PX
		_plant(g, "no_entry", Vector2i(sign_at.round()) - Vector2i(7, 7), 2)


## The town: lots with a house (some fenced, some on bare earth) and trees
## wherever the road leaves room. The same town every time.
func _paint_town(g: Image) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TOWN_SEED
	for ly in Track.SIZE_TILES.y / LOT:
		for lx in Track.SIZE_TILES.x / LOT:
			var shape := rng.randi_range(0, HOUSE_SIZES.size() - 1)
			var roof: int = [0, 0, 0, 1, 1, 2, 3][rng.randi_range(0, 6)]
			var yard := rng.randi_range(0, 9)
			var dx := rng.randi_range(0, 8)
			var dy := rng.randi_range(0, 8)
			if rng.randi_range(0, 5) == 0:
				continue                             # an empty lot, for the trees
			var size: Vector2i = HOUSE_SIZES[shape]
			var tiles := Rect2i(lx * LOT + 1 + dx % (LOT - 1 - size.x), ly * LOT + 1 + dy % (LOT - 1 - size.y),
					size.x, size.y)
			if not _free(tiles.grow(1)):
				continue
			_take(tiles.grow(1))
			var at := tiles.position * TILE_ART + Vector2i(2, 2)
			var box := Rect2i(at, size * TILE_ART - Vector2i(4, 4))
			if yard < 6:
				_paint_yard(g, box.grow(9), yard, rng.randi_range(0, 3))
			_plant(g, "house_%d_%d" % [shape, roof], at, 4)
	for i in 420:
		var kind := rng.randi_range(0, 2)
		var tile := Vector2i(rng.randi_range(0, Track.SIZE_TILES.x - 2), rng.randi_range(0, Track.SIZE_TILES.y - 2))
		var nudge := Vector2i(rng.randi_range(0, 8), rng.randi_range(0, 8))
		var need := Rect2i(tile, Vector2i(2, 2) if kind > 0 else Vector2i(1, 1))
		if not _free(need):
			continue
		_take(need)
		_plant(g, "tree_%d" % kind, tile * TILE_ART + (nudge if kind > 0 else nudge / 4), 3)


## A house's yard: mown lawn or bare earth, with a board fence around it and a
## gap in the fence for a gate.
func _paint_yard(g: Image, box: Rect2i, kind: int, gate_side: int) -> void:
	var tones: Array = DIRT if kind == 0 else LAWN
	g.fill_rect(box.grow(1), OUT)
	g.fill_rect(box, FENCE[0])
	_box(g, box.position.x, box.position.y, box.size.x, 1, FENCE[1])
	_box(g, box.position.x, box.end.y - 1, box.size.x, 1, FENCE[2])
	for x in range(box.position.x, box.end.x, 8):
		_box(g, x, box.position.y, 1, 3, FENCE[2])
		_box(g, x, box.end.y - 3, 1, 3, FENCE[2])
	for y in range(box.position.y, box.end.y, 8):
		_box(g, box.position.x, y, 3, 1, FENCE[2])
		_box(g, box.end.x - 3, y, 3, 1, FENCE[2])
	var inner := box.grow(-3)
	g.fill_rect(inner.grow(1), OUT)
	g.fill_rect(inner, tones[0])
	for i in (inner.size.x * inner.size.y) / 70:
		var k := _hash(i, box.position.x, box.position.y)
		var x := inner.position.x + 1 + k % (inner.size.x - 3)
		var y := inner.position.y + 1 + (k >> 9) % (inner.size.y - 2)
		g.set_pixel(x, y, tones[2] if i % 3 > 0 else tones[1])
		g.set_pixel(x + 1, y, tones[2] if i % 3 > 0 else tones[1])
	# The gate: the yard runs out through the fence.
	var gap := 12
	match gate_side:
		0:
			_box(g, box.position.x + box.size.x / 2 - gap / 2, box.position.y - 1, gap, 5, tones[0])
		1:
			_box(g, box.position.x + box.size.x / 2 - gap / 2, box.end.y - 4, gap, 5, tones[0])
		2:
			_box(g, box.position.x - 1, box.position.y + box.size.y / 2 - gap / 2, 5, gap, tones[0])
		3:
			_box(g, box.end.x - 4, box.position.y + box.size.y / 2 - gap / 2, 5, gap, tones[0])


# ------------------------------------------------------------------- props

func _build_props() -> void:
	for shape in HOUSE_SIZES.size():
		var size: Vector2i = HOUSE_SIZES[shape] * TILE_ART - Vector2i(4, 4)
		for roof in ROOFS.size() + 1:
			var kind := ROOF_FLAT if roof == ROOFS.size() else (ROOF_GABLE if (shape + roof) % 2 == 0 else ROOF_HIP)
			var tones: Array = FLAT_ROOF if kind == ROOF_FLAT else ROOFS[roof]
			_add_solid("house_%d_%d" % [shape, roof], _roof(size.x, size.y, tones, kind, shape * 4 + roof))
	for kind in 3:
		_add_solid("tree_%d" % kind, _tree([5.0, 7.0, 9.0][kind]))
	for kind in 2:
		_add_solid("tyre_%d" % kind, _tyre([CURB_CREAM, CURB_RED][kind]))
	_add_solid("post", _post())
	_add_solid("flag", _flag())
	_add_solid("no_entry", _no_entry())


## Adds a picture together with its shadow.
func _add_solid(key: String, img: Image) -> void:
	_add(key, img)
	_add(key + "_shadow", _shadow_of(img))


## A roof from above, w x h art pixels with its outline: four slopes (hip),
## two (gable, the ridge along the longer side) or a flat one with a parapet.
static func _roof(w: int, h: int, tones: Array, kind: int, salt: int) -> Image:
	var img := _new(w, h)
	img.fill(OUT)
	var iw := w - 2
	var ih := h - 2
	if kind == ROOF_FLAT:
		_box(img, 1, 1, iw, ih, tones[0])
		_box(img, 1, 1, iw, 2, tones[1])
		_box(img, 1, 1, 2, ih, tones[1])
		_box(img, 1, ih - 1, iw, 2, tones[2])
		_box(img, iw - 1, 1, 2, ih, tones[2])
		_box(img, 5, 5, iw - 8, ih - 8, tones[0].lerp(tones[2], 0.35))
		_box(img, 5, 5, iw - 8, 1, tones[2])
		_box(img, 5, 5, 1, ih - 8, tones[2])
		_box(img, iw - 16, 9, 9, 8, OUT)             # a vent box
		_box(img, iw - 15, 10, 7, 6, IRON[0])
		_box(img, iw - 15, 10, 7, 1, IRON[1])
		_box(img, iw - 14, 12, 5, 1, IRON[2])
		_box(img, iw - 14, 14, 5, 1, IRON[2])
		_skylight(img, 10, ih - 14)
		return img
	var wide := iw >= ih
	var lit: Color = tones[0].lerp(tones[1], 0.4)
	var shade: Color = tones[0].lerp(tones[2], 0.5)
	var dark: Color = tones[2]
	var line := 0.09
	for y in ih:
		var m := mini(y, ih - 1 - y)                 # how far in from the nearer long edge
		if kind == ROOF_GABLE:
			m = 0 if wide else iw
		m = mini(m, iw / 2)
		var upper := y < ih / 2
		var course := y % 4 == 3
		if m > 0:
			_box(img, 1, 1 + y, m, 1, lit)
			_box(img, 1 + iw - m, 1 + y, m, 1, dark)
		if iw - 2 * m > 0:
			var face: Color = tones[0] if upper else shade
			_box(img, 1 + m, 1 + y, iw - 2 * m, 1, face.darkened(line) if course else face)
	# The tile courses of the side slopes run the other way.
	for x in range(3, iw / 2, 4):
		var from := x + 1 if kind == ROOF_HIP else 0
		var rows := ih - 2 * from
		if (kind == ROOF_HIP or not wide) and rows > 0:
			_box(img, 1 + x, 1 + from, 1, rows, lit.darkened(line))
			_box(img, iw - x, 1 + from, 1, rows, dark.darkened(line))
	# The ridge.
	if wide:
		var inset := ih / 2 if kind == ROOF_HIP else 0
		_box(img, 1 + inset, ih / 2, iw - 2 * inset, 1, tones[1])
		_box(img, 1 + inset, ih / 2 + 1, iw - 2 * inset, 1, dark)
	else:
		var inset := iw / 2 if kind == ROOF_HIP else 0
		_box(img, iw / 2, 1 + inset, 1, ih - 2 * inset, tones[1])
		_box(img, iw / 2 + 1, 1 + inset, 1, ih - 2 * inset, dark)
	# Eaves: lit up-left, dark down-right.
	_box(img, 1, 1, iw, 1, tones[1])
	_box(img, 1, 1, 1, ih, tones[1])
	_box(img, 1, ih, iw, 1, dark)
	_box(img, iw, 1, 1, ih, dark)
	# A chimney, and a skylight on some.
	var chimney := Vector2i(iw * 3 / 4, ih / 4 - 2) if wide else Vector2i(iw / 4 - 2, ih / 4)
	_box(img, chimney.x, chimney.y, 7, 7, OUT)
	_box(img, chimney.x + 1, chimney.y + 1, 5, 5, tones[2])
	_box(img, chimney.x + 1, chimney.y + 1, 5, 1, tones[1])
	_box(img, chimney.x + 2, chimney.y + 2, 3, 3, HOLE)
	if salt % 3 != 0:
		if wide:
			_skylight(img, iw / 4, ih * 3 / 4 - 3)
		else:
			_skylight(img, iw * 3 / 4 - 4, ih * 2 / 3)
	return img


static func _skylight(img: Image, x: int, y: int) -> void:
	_box(img, x, y, 9, 7, OUT)
	_box(img, x + 1, y + 1, 7, 5, GLASS[0])
	_box(img, x + 1, y + 1, 3, 2, GLASS[1])


## A tree from above: a round crown, lit up-left.
static func _tree(r: float) -> Image:
	var size := int(r * 2.0) + 4
	var img := _new(size, size)
	var c := size * 0.5
	_disc(img, c, c, r, LEAF[0])
	for y in size:
		for x in size:
			if img.get_pixel(x, y).a == 0.0:
				continue
			var d := Vector2(x + 0.5 - c, y + 0.5 - c)
			if d.length() > r * 0.7 and absf(d.x + d.y) > r * 0.35:
				img.set_pixel(x, y, LEAF[1] if d.x + d.y < 0.0 else LEAF[2])
			elif (d + Vector2(r, r) * 0.3).length() < r * 0.34:
				img.set_pixel(x, y, LEAF[1])
			elif _hash(x, y, int(r)) % 9 == 0:
				img.set_pixel(x, y, LEAF[2])
	_outline(img, LEAF_OUT)
	return img


## One tyre of a tyre wall, painted in a curb colour.
static func _tyre(paint: Color) -> Image:
	var img := _new(10, 10)
	_disc(img, 5.0, 5.0, 4.0, paint)
	_disc(img, 5.0, 5.0, 2.9, TYRE[1])
	_disc(img, 5.0, 5.0, 1.5, TYRE[0])
	_outline(img, OUT)
	return img


## A checkpoint post: a short cream bollard with a red cap.
static func _post() -> Image:
	var img := _new(8, 8)
	_box(img, 1, 1, 6, 6, CURB_CREAM)
	_box(img, 2, 2, 4, 4, CURB_RED)
	_box(img, 2, 2, 2, 1, Color("ff8a8f"))
	_outline(img, OUT)
	return img


## A no-entry sign seen from above, for the closed lane: a red disc, lit up
## left, with a white bar across.
static func _no_entry() -> Image:
	var img := _new(14, 14)
	_disc(img, 7.0, 7.0, 6.0, CURB_RED)
	_disc(img, 6.4, 6.4, 4.6, Color("ff6a6a"))
	_disc(img, 7.0, 7.0, 4.6, CURB_RED)
	_box(img, 3, 6, 8, 2, WHITE)
	_outline(img, OUT)
	return img


## A chequered board beside the start line.
static func _flag() -> Image:
	var img := _new(12, 12)
	for y in 10:
		for x in 10:
			img.set_pixel(1 + x, 1 + y, PAINT if (x / 2 + y / 2) % 2 == 0 else OUT)
	_outline(img, OUT)
	return img


# ----------------------------------------------------------------- hazards

func _build_hazards() -> void:
	_add("manhole", _manhole())
	_add_solid("spool", _spool())
	for h in Track.hazards():
		if h["type"] != Track.HAZARD_PUDDLE:
			continue
		for frame in 2:
			var key := "puddle_%d_%d" % [int(h["radius"]), frame]
			if not images.has(key):
				_add(key, _puddle(h["radius"] / PX, frame))


## An open manhole - the dark shaft in its iron ring sits in the middle of the
## picture - with the lid pushed off to the lower right.
static func _manhole() -> Image:
	var img := _new(36, 36)
	var c := 18.0
	_disc(img, c + 9.0, c + 6.0, 5.6, IRON[0])       # the lid
	_disc(img, c + 8.5, c + 5.5, 4.4, IRON[1])
	for k in range(-4, 5, 2):
		_box(img, int(c) + 5, int(c) + 5 + k, 8, 1, IRON[0])
	_disc(img, c + 9.0, c + 6.0, 1.2, IRON[2])
	_outline(img, OUT)
	_disc(img, c, c, 7.6, OUT)
	_disc(img, c, c, 6.6, IRON[1])                   # the ring
	_disc(img, c + 0.5, c + 0.5, 6.1, IRON[2])
	_disc(img, c, c, 4.9, OUT)
	_disc(img, c, c, 4.2, HOLE)                      # the shaft
	for y in range(-1, 4, 2):                        # the rungs of its ladder
		_box(img, int(c) - 2, int(c) + y, 4, 1, IRON[2])
	return img


## Standing water `r` art pixels across, with the sky's light on it.
static func _puddle(r: float, frame: int) -> Image:
	var size := int(r * 2.6) + 4
	var img := _new(size, size)
	var c := Vector2(size, size) * 0.5
	var squash := Vector2(1.0, 0.72)
	for y in size:
		for x in size:
			var d := (Vector2(x + 0.5, y + 0.5) - c) / squash
			var a := d.angle()
			var edge := r * (1.0 + 0.13 * sin(3.0 * a + r) + 0.08 * sin(5.0 * a + 1.0))
			var far := d.length()
			if far > edge:
				continue
			var tone: Color = WATER[0]
			if far > edge - 1.6 and d.x + d.y > 0.0:
				tone = WATER[2]
			elif (d + Vector2(r, r) * 0.2).length() < r * 0.5:
				tone = WATER[1] if (x + y * 2 + frame * 3) % 6 < 3 else WATER[0]
			img.set_pixel(x, y, tone)
	var glint := Vector2i(c + Vector2(-r * 0.45, -r * 0.1)) + Vector2i(frame * 2, frame)
	_box(img, glint.x, glint.y, 3, 1, WHITE)
	_put(img, glint.x + 4 + frame, glint.y + 2, WHITE)
	_outline(img, WATER_OUT)
	return img


## A cable spool on its side: two board flanges, the cable wound between them
## and its loose end trailing off.
static func _spool() -> Image:
	var img := _new(24, 22)
	_box(img, 6, 5, 12, 12, VIOLET[0])               # the wound cable
	for x in range(6, 18, 2):
		_box(img, x, 5, 1, 12, VIOLET[2])
	_box(img, 6, 6, 12, 2, VIOLET[1])
	for x in range(6, 18, 2):
		_put(img, x, 7, VIOLET[0])
	for p in [Vector2i(18, 17), Vector2i(19, 18), Vector2i(20, 18), Vector2i(21, 19), Vector2i(21, 20)]:
		_put(img, p.x, p.y, VIOLET[0])               # the loose end
	for x in [2, 18]:
		_box(img, x, 2, 4, 18, WOOD[0])              # the flanges
		_box(img, x, 2, 1, 18, WOOD[1])
		_box(img, x, 2, 4, 1, WOOD[1])
		_box(img, x + 3, 3, 1, 17, WOOD[2])
		_box(img, x + 1, 10, 2, 2, WOOD[2])
	_outline(img, OUT)
	return img


# -------------------------------------------------------------------- cars

## Neon's calm light under his car: two faint cyan rings.
func _build_halo() -> void:
	var img := _new(44, 44)
	_disc(img, 22.0, 22.0, 20.0, Color(NEON_SOLID, 0.08))
	_disc(img, 22.0, 22.0, 15.0, Color(NEON_SOLID, 0.17))
	_add("halo", img)


func _build_car(key: String, variant: String, turn: int, frame: int) -> void:
	var a := TAU * turn / CAR_HEADINGS
	var ahead := Vector2(cos(a), sin(a))
	var img := _new(CAR_ART, CAR_ART)
	var c := CAR_ART * 0.5
	var neon := variant == "neon"
	var tones: Array = CAR_TONES.get(variant, CAR_TONES["plug_red"])
	var eye := pacman_eye_side(ahead)
	for y in CAR_ART:
		for x in CAR_ART:
			var d := Vector2(x + 0.5 - c, y + 0.5 - c)
			if d.length_squared() > 16.5 * 16.5:
				continue
			var u := d.dot(ahead)                    # along the car, nose first
			var v := d.dot(Track.right_of(ahead))    # across it
			var col: Color
			match variant:
				"neon":
					col = _neon_car(u, v, ahead, frame)
				"pacman":
					col = _pacman_car(u, v, ahead, frame, eye)
				_:
					col = _plug_car(u, v, ahead, frame, tones)
			if col.a > 0.0:
				img.set_pixel(x, y, col)
	_outline(img, NEON_OUT if neon else OUT)
	_add(key, img)
	_add(key + "_shadow", _shadow_of(img))


## Which tone a surface shows that faces (nu, nv) in the car's own axes: 1 lit
## from the upper left of the screen, 2 turned away from it, 0 neither.
static func _lit(nu: float, nv: float, ahead: Vector2) -> int:
	var n := (ahead * nu + Track.right_of(ahead) * nv).normalized()
	var light := -(n.x + n.y) * 0.7071
	return 1 if light > 0.35 else (2 if light < -0.35 else 0)


## Neon's car at (u, v) - u art pixels ahead of its middle, v to its right: a
## small white open-wheeler whose cockpit is Neon himself, seen from above -
## the dome to the front with his two eyes, the points of his skirt trailing
## over the dark tail.
static func _neon_car(u: float, v: float, ahead: Vector2, frame: int) -> Color:
	var av := absf(v)
	var a := u + 1.0                                 # along the ghost, from the dome's middle
	if a >= -6.7 and a <= 4.7 and av <= 4.7:
		var inside := false
		var rim := false
		var nu := 0.0
		var nv := signf(v)
		if a >= 0.0:
			var rr := a * a + v * v
			inside = rr <= 4.7 * 4.7
			rim = rr > 3.6 * 3.6
			nu = a
			nv = v
		elif a >= -4.5:
			inside = true
			rim = av > 3.6
		else:
			# The skirt: three points, then four, as Painter's ghost.
			var wave := 9.4 / (3.0 if frame == 0 else 4.0)
			var valley := absf(fposmod(v + 4.7, wave) - wave * 0.5) / (wave * 0.5)
			inside = a >= -4.5 - 2.2 * (1.0 - valley)
		if inside:
			var eu := (a - 1.6) / 1.6
			var ev := (av - 2.1) / 1.4
			if eu * eu + ev * ev <= 1.0:
				return NEON_PUPIL if a > 2.1 else WHITE
			return NEON[_lit(nu, nv, ahead)] if rim else NEON[0]
	if u >= -12.8 and u <= -10.3 and av <= 6.9:      # the rear wing
		return NEON_SOLID if av > 5.4 else NEON_OUT
	var half := -1.0
	if u >= 3.0 and u <= 12.6:
		half = lerpf(3.4, 1.7, (u - 3.0) / 9.6)      # the nose
	elif u >= -10.5 and u < 3.0:
		half = 3.4
	if u >= -4.4 and u <= 3.6:
		half = 5.7                                   # the side pods
	if av <= half:
		if u > 10.6:
			return NEON_SOLID
		if u < -4.4:
			return NEON_OUT                          # the dark tail, behind his skirt
		if av < 0.9 and u > 4.4:
			return NEON[2]
		return BODY[_lit(0.0, signf(v), ahead)] if av > half - 1.2 else BODY[0]
	if u >= 9.4 and u <= 11.8 and av <= 6.4:         # the front wing
		return NEON_SOLID if av > 5.0 else NEON_OUT
	if (u >= 4.4 and u <= 9.2 and av >= 3.8 and av <= 7.3) \
			or (u >= -10.4 and u <= -5.0 and av >= 4.2 and av <= 7.8):
		return TYRE[1] if int(floor(u * 0.8)) & 1 == 0 else TYRE[0]
	return CLEAR


## Pac-Man's car at (u, v): a kart whose body is Pac-Man himself, seen from
## above the way machine 1 shows him - the yellow disc (PAC, lit up left),
## his wedge mouth to the front, chomping open (frame 0) and nearly shut
## (frame 1), his one eye on the side `eye` (see pacman_eye_side) - on four
## wheels, a pellet dangling on a rod in front of his mouth, a dark wing
## behind. His car alone wears his yellow.
static func _pacman_car(u: float, v: float, ahead: Vector2, frame: int, eye: float) -> Color:
	const R := 7.4                                   # Pac-Man, a disc this wide
	var av := absf(v)
	var across := Track.right_of(ahead)
	var pu := u - 11.2
	if pu * pu + v * v <= 1.9 * 1.9:                 # the pellet ...
		var lit := ahead * pu + across * v
		return WHITE if lit.x + lit.y < -1.2 else PELLET
	if u > 4.0 and u < 9.6 and av <= 0.5:            # ... on its rod
		return IRON[1]
	var rr := u * u + v * v
	if rr <= R * R:
		var half := deg_to_rad(38.0 if frame == 0 else 9.0)
		if u > 0.0 and absf(atan2(v, u)) < half:
			return OUT                               # the mouth
		var eu := u - 1.2
		var ev := v - eye * 3.7
		if eu * eu + ev * ev <= 1.25 * 1.25:
			return OUT                               # the eye
		if rr > (R - 1.6) * (R - 1.6):
			return PAC[_lit(u, v, ahead)]
		var shine := ahead * u + across * v + Vector2(3.0, 3.0)
		return PAC[1] if shine.length_squared() < 2.0 * 2.0 else PAC[0]
	if u >= -11.6 and u <= -9.4 and av <= 7.8:       # the rear wing
		return PAC[2] if av > 6.2 else OUT
	if u > -9.4 and u < -6.0 and av <= 1.0:         # and its strut
		return IRON[2]
	if ((u >= 2.2 and u <= 6.6) or (u >= -6.6 and u <= -2.2)) and av >= 5.0 and av <= 8.8:
		return TYRE[1] if int(floor(u * 0.8)) & 1 == 0 else TYRE[0]
	return CLEAR


## Which side of his car Pac-Man's eye is on for `ahead` (1: its right, -1:
## its left): the side that faces up the screen, as machine 1 keeps him (see
## Painter.critter), so he is never painted upside down.
static func pacman_eye_side(ahead: Vector2) -> float:
	var up := Vector2(ahead.y, -ahead.x) if ahead.x >= 0.0 else Vector2(-ahead.y, ahead.x)
	return 1.0 if up.dot(Track.right_of(ahead)) > 0.0 else -1.0


## A rival at (u, v): a wall plug on four wheels in the three `tones` - the
## rounded head with its grip ridges and a scowl, two steel blades out front,
## the cord wagging behind.
static func _plug_car(u: float, v: float, ahead: Vector2, frame: int, tones: Array) -> Color:
	var av := absf(v)
	var du := u - clampf(u, -6.4, 3.4)
	var dv := v - clampf(v, -2.7, 2.7)
	var rr := du * du + dv * dv
	if rr <= 2.7 * 2.7:
		var eu := (u - 2.3) / 1.6
		var ev := (av - 2.4) / 1.5
		if eu * eu + ev * ev <= 1.0:
			return OUT if u > 2.4 and av < 3.0 else WHITE
		if u >= -7.2 and u <= -1.2 and av <= 2.9:
			return tones[1] if int(floor(u)) & 1 == 0 else tones[2]
		return tones[_lit(du, dv, ahead)] if rr > 1.5 * 1.5 else tones[0]
	if u > 5.6 and u <= 12.4 and av >= 2.0 and av <= 4.8:      # the blades
		if u > 9.2 and u < 10.8 and av > 2.9 and av < 3.9:
			return PRONG[2]
		if av > 3.8:
			return PRONG[_lit(0.0, signf(v), ahead)]
		return PRONG[_lit(0.0, -signf(v), ahead)] if av < 2.9 else PRONG[0]
	if u >= -10.4 and u < -8.6 and av <= 2.6:        # the cord's collar
		return BOOT[1]
	if u >= -14.6 and u < -10.4:                     # and the cord
		var sway := sin((u + 10.4) * 1.1) * 1.5 * (1.0 if frame == 0 else -1.0)
		if absf(v - sway) <= 1.3:
			return BOOT[1] if v - sway < -0.2 else BOOT[0]
	if ((u >= 0.2 and u <= 5.4) or (u >= -8.8 and u <= -3.6)) and av >= 4.4 and av <= 8.3:
		return TYRE[1] if int(floor(u * 0.8)) & 1 == 0 else TYRE[0]
	return CLEAR


# ----------------------------------------------------------------- minimap

## The whole circuit on MAP_ART art pixels: the road as a pale band and the
## start line as a tick. The closed shortcut is no part of the course, so it
## is not on the map.
func _build_minimap() -> void:
	var img := _new(MAP_ART.x, MAP_ART.y)
	var mid := PackedVector2Array()
	for p in Track.centerline():
		mid.append(map_point(p))
	for p in mid:
		_disc(img, p.x, p.y, 3.2, OUT)
	for p in mid:
		_disc(img, p.x, p.y, 2.1, MAP_ROAD)
	var line := Track.start()
	var at := map_point(line["pos"])
	var across := Track.right_of(line["heading"])
	_stroke(img, PackedVector2Array([at - across * 4.5, at + across * 4.5]), false, 1.5, OUT)
	_stroke(img, PackedVector2Array([at - across * 3.5, at + across * 3.5]), false, 0.5, PAINT)
	_add("minimap", img)
