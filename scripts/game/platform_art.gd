extends RefCounted
## The original pixel art of machine 2. Every sprite, tile and backdrop layer
## is painted here, in code, onto small images (one art pixel is PX screen
## pixels): no asset files, no imports. The look: saturated, chunky 16-bit -
## dark one-pixel outlines and two or three tones per material.
##
## Colour rule of the story: cyan is Neon's soul, yellow is Pac-Man's. Nothing
## else in this machine uses either.
##
## The art only reads the levels (platform_level.gd), it never changes them:
## `layout()` tells which picture belongs on which tile.

const Level = preload("res://scripts/logic/platform_level.gd")
const Painter = preload("res://scripts/game/painter.gd")

const PX := 2.0                     ## screen pixels per art pixel
const T := 16                       ## one level tile in art pixels

const CLEAR := Color(0, 0, 0, 0)
const OUT := Color("1a1026")        ## the dark outline of everything up front
const WHITE := Color("ffffff")

# Materials are [base, light, dark].
## Neon's cyan is machine 1's (CYAN in game.gd and cutscene_art.gd), the dark
## blue of his pupils is Painter's; the body stays a little see-through.
const NEON := [Color(0.25, 1.0, 1.0, 0.9), Color("d4ffffee"), Color("1cbfe6e6")]
const NEON_OUT := Color("062a4a")
const NEON_PUPIL := Painter.PUPIL_DARK
const PAC := [Color("ffd21a"), Color("fff08a"), Color("d9950a")]
const PLUG := [Color("e8364f"), Color("ff8a8f"), Color("a01840")]
const PRONG := [Color("c9d3e0"), Color("ffffff"), Color("7c8aa3")]
const BOOT := [Color("3b2a5a"), Color("6a54a0"), Color("22183a")]
const COPPER := Color("f09a3c")
const GRASS := [Color("3fcb4f"), Color("9af07a"), Color("1f8f3f")]
const GRASS_OUT := Color("14502a")
const EARTH := [Color("b86a32"), Color("d98c4a"), Color("8e4a22")]
const CAP := [Color("8590b8"), Color("c3cce8"), Color("4e5680")]
const STONE := [Color("5b6390"), Color("7480ac"), Color("343a5e")]
const METAL_STREET := [Color("d9703a"), Color("ffb07a"), Color("9a3f1e")]
const METAL_CASTLE := [Color("6e5aa8"), Color("a994e0"), Color("40306e")]
const STEEL := [Color("ffffff"), Color("c4d2e2"), Color("8fa0b8"), Color("5e6c88"), Color("3e4864")]
const WOOD_STREET := [Color("c98a3c"), Color("f2c078"), Color("8a5220")]
const WOOD_CASTLE := [Color("8a5a3a"), Color("b98458"), Color("553222")]
const PLATE := [Color("f2e8d0"), Color("ffffff"), Color("c9b48f")]
const IRON := [Color("6a7090"), Color("9aa2c8"), Color("454a6a")]
const KEEP := [Color("6b7699"), Color("a9b4d6"), Color("3e4666")]   ## the boss's stone
const KEEP_LINE := Color("4c5578")
const EMBER := Color("ff7a1a")
const EMBER_HI := Color("ffc46a")
const VIOLET := [Color("8a5cf0"), Color("b99aff"), Color("5a34b0")]
const MAW := Color("2a0a18")
const CABLES := [Color("e8364f"), Color("3fcb4f"), Color("8a5cf0")]
const CLOUD := [Color("fff4d6"), Color("ffffff"), Color("e6cfa8")]
const LAVA := [Color("ffd9a0"), Color("ff9a2a"), Color("ff6a14"), Color("d9400e"), Color("a8280e")]

# ------------------------------------------------------------- the sprites
# Rows hold only the filled pixels; the outline is added around them.

# Neon is the Neon of machine 1 (Painter.spirit at a radius of 7 art pixels),
# the same ghost in every pose: a round dome 14 wide, straight sides, a skirt
# of points that flips between three and four waves, two white oval eyes with
# dark-blue pupils that look where he goes. Nothing else: no mouth, no limbs.
# The parts below are 14 wide; _neon() puts a pose together from them.
const NEON_DOME := [".....cccc", "...cccccccc", "..cccccccccc", ".cccccccccccc", ".cccccccccccc"]
const NEON_ROW := "cccccccccccccc"
const NEON_EYE := [".ww.", "wwww", "wwww", "wwww", ".ww."]
## The hem and the points under it (l, s, d: the light, base and dark tone,
## flat, so the points stay as bright as the body). Two frames, as Painter's
## skirt: three waves, then four.
const NEON_SKIRTS := [
	["lssssssssssssd", "ls.sss..sss.sd", "l...ss..ss...d"],
	["lssssssssssssd", "l.sss.ss.sss.d", "l..s..ss..s..d"],
]
## In the air the points trail a row longer.
const NEON_SKIRT_LONG := ["lssssssssssssd", "ls.sss..sss.sd", "l..sss..sss..d", "l...s....s...d"]
const NEON_LEFT := 3                ## the art column of Neon's left side
const NEON_BROW := 4                ## rows from the top of the dome to the eyes

## The walker: a wall plug on boots. Two steel blades, a cord for a tail, a scowl.
const PLUG_BODY := [
	"",
	".......sss...sss",
	".......shs...shs",
	".......sss...sss",
	".......sss...sss",
	"......rrrrrrrrrr",
	".....rroorrrrroor",
	".....rrrrooroorrr",
	".yy..rrrwwwrrwwwr",
	".k...rrrwwprrwwpr",
	".k...rrrrrrrrrrrr",
	".kk..rrrrmwmwmrrr",
	"..kkkrrrrrrrrrrr",
]
const PLUG_FEET := [
	["......bbb....bbb", "......bbbb...bbbb"],
	[".......bbb..bbb", ".......bbbb.bbbb"],
]
const PLUG_FLAT := [
	"", "", "", "", "", "", "", "", "", "",
	"...ss............ss",
	"....sss........sss",
	".....rrrrrrrrrrrr",
	"....rrroorrrroorrr",
	"...bbbbrrrrrrrrbbbb",
]
const SPARKS := [
	["", "...y", "...y", ".yywyy", "...y", "...y"],
	["", "", "..y.y", "...w", "..y.y"],
]
const CHAIN_RING := ["..llll", ".li..id", ".l....d", ".l....d", ".i....d", ".id..dd", "..dddd"]
## The effects' pictures (eye only): Neon's dust puff, the burst of a kill and
## its floating score. Kept clear of Neon's cyan and Pac-Man's yellow: cream
## dust, a white-and-plug-pink burst for a stomp, embers for a fireball kill.
const EFFECT_FRAMES := 3
const DUST_ART := Vector2i(22, 8)
const BURST_ART := Vector2i(15, 15)
const BURST_TONES := {"stomp": [WHITE, Color("fff4d6"), Color("ff8a8f")],      ## core, rays, tips
		"fire": [Color("ffc46a"), Color("ff7a1a"), Color("d9400e")]}
const SCORE_100 := ["", "..w..www.www", ".ww..w.w.w.w", "..w..w.w.w.w", "..w..w.w.w.w", ".www.www.www"]

# The power-ups are parts of the same machine as the plugs and conduits:
# porcelain, steel, copper and the ember ramp, never cyan, never yellow.
const PIPE := [Color("f09a3c"), Color("ffb07a"), Color("b86a32")]     ## COPPER, lit and shaded
const BLOOM_COLLAR := Color("fff4d6")       ## the cream of CLOUD[0]: the pilot bloom's enamel collar
const PICKUP_KINDS := ["mushroom", "flower", "star"]
const PICKUP_ART := Vector2i(16, 16)        ## one tile; the body stays inside 14 x 14
const GLOW_PAD := 2                         ## a pickup's halo reaches this far around it
const GLOW_ALPHA := [0.42, 0.18]            ## the halo's inner and outer ring
const GLOW_TINT := {"mushroom": Color("9af07a"), "flower": Color("ff7a1a"), "star": Color("b99aff")}
const FIRE_ART := Vector2i(15, 7)           ## the hot rivet and the light it trails
const FIRE_HEAD := Rect2i(8, 0, 7, 7)       ## where the rivet's head is when it flies right
const HATCH_ART := Vector2i(8, 8)           ## the loose lid of a block's centre panel

# The blocks Neon can strike from below, one tile each (see block_sprite_key):
# an item block is a metal frame around a dark signal window that asks its
# question in the block's own hot colour; a brick is pale, coursed and split.
const BLOCK_THEMES := ["street", "castle"]
const BLOCK_CATEGORIES := ["item", "brick"]
const BLOCK_HOT := {"street": Color("ffe0c0"), "castle": Color("ff8a2a")}    ## the rivet colours of the metal
const BLOCK_SHINE := {"street": WHITE, "castle": EMBER_HI}                  ## the lit ends of the sign
const BLOCK_SCREEN := Color("22183a")       ## the unlit window: the dark of BOOT
const BLOCK_SIGN := [".####.", "##..##", "....##", "...##.", "..##..", "......", "..##..", "..##.."]
## The split through a brick, top to bottom, and its two chipped corners.
const BLOCK_CRACK := [
	Vector2i(10, 1), Vector2i(10, 2), Vector2i(9, 3), Vector2i(9, 4), Vector2i(8, 5), Vector2i(8, 6),
	Vector2i(7, 7), Vector2i(6, 7), Vector2i(6, 8), Vector2i(5, 9), Vector2i(5, 10), Vector2i(4, 11),
	Vector2i(4, 12), Vector2i(3, 13), Vector2i(3, 14), Vector2i(9, 7), Vector2i(10, 8),
	Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(14, 14), Vector2i(13, 14), Vector2i(14, 13),
]

## The mushroom: a power-line insulator - a porcelain cap with one green glaze
## band over two ribbed skirts, on a steel bolt with a hex nut. p, l, d:
## porcelain, lit, shaded; G, g, h: the band; S, s, t: steel; o: a dark line.
const INSULATOR := [
	"", "",
	"....llpppppp",
	"...lwwppppppd",
	"..lpppppppppdd",
	"..Gggggggggghh",
	"..pppppppddddd",
	"....oooooooo",
	"...lppppppppd",
	"....oooooooo",
	"....lppppppd",
	"......Ssst",
	"......Ssst",
	".....Sssstt",
]
const INSULATOR_BAND := ["..Gggggggggghh", "..wGGGGGGGGGgg"]     ## its slow pulse (row 5)
## The fire flower: a pilot light - five ember petals round a pale core in an
## iron burner cup, on a copper pipe with two bent copper-wire leaves.
## c, w: the core; e, f, r: ember, deeper, the red edge; I, i, j: iron;
## C, k, K: copper lit, base, shaded.
## b: the collar - a cream enamel reflector behind the petals. It fills the
## gaps between them and rims the bloom inside the dark outline, so the head
## is one pale lens with the petals on it and reads over orange roofs and
## peach walls alike. The petals, cup, pipe and leaves are where they were.
const PILOT_BLOOM := [
	[
		"", "",
		".....bbeebb",
		"....rbbeebbr",
		"...bfeeccefrb",
		"...bbecwccebb",
		"...bfeccceefb",
		"....rfbeebfr",
		".....IiiiiI",
		"......ijjj",
		".......Ck",
		"....kk.Ck.kk",
		".....kkCkKK",
		".......CK",
	],
	[
		"", "",
		"",
		"....bfbeebfb",
		"...beeecceeeb",
		"...brecwccerb",
		"...bbecccebbb",
		"....efbeebfe",
		".....IiiiiI",
		"......ijjj",
		".......Ck",
		"....kk.Ck.kk",
		".....kkCkKK",
		".......CK",
	],
]
## The star: a weld spark - four sharp points and four short nubs, which swap
## from one frame to the next (an eighth of a turn). w, g: white and pale
## steel; v, V: violet in the inner corners and on the nubs.
const WELD_SPARK := [
	[
		"", "",
		".......wg",
		".......wg",
		"....V..wg..V",
		".....vwwggv",
		".....wwwwgg",
		"..wwwwwwwwwwww",
		"..ggggggwggggg",
		".....wgwggg",
		".....vgwggv",
		"....V..wg..V",
		".......wg",
		".......wg",
	],
	[
		"", "",
		"",
		"...ww......wg",
		"....ww....wg",
		".....wwVvwg",
		"......wwwg",
		"....Vvwwwgvv",
		"....vvwwggvV",
		"......wggg",
		".....wgvVgg",
		"....wg....gg",
		"...wg......gg",
	],
]
## The fire projectile: a hot rivet head; the highlight walks round it.
const RIVET := [
	[".eee", "eccef", "ecefr", "eeffr", ".frr"],
	[".eee", "eeccf", "eecfr", "eeffr", ".frr"],
]

## Pac-Man's own fire (machine 2's flames): in the street he rides a small
## neon-storm cloud - violet thunderhead, a pink-lit rim, sparks crackling under
## it - and chomps at Neon from up there; his flames are his own yellow, hot
## white at the heart, licked by red tongues inside a maroon line, so they
## never pass for Neon's orange rivets.
const THROWER_ART := Vector2i(30, 30)
const THROWER_PAC := Vector2(15.0, 10.0)    ## the centre of Pac-Man's disc on the thrower picture
const THROWER_FRAMES := 3                   ## idle frames; "pac_thrower_throw" is the throw
const STORM := [Color("5a4a8a"), Color("8a78c0"), Color("35285e")]   ## the cloud: base, lit, shaded
const STORM_RIM := Color("ff6ad0")          ## its neon edge
const FLAME_ART := Vector2i(14, 14)
const FLAME_FRAMES := 3
const FLAME_DIRS := 8                       ## the flame is painted flying every eighth of a turn
const FLAME_REACH := 3.0                    ## art px from the picture's centre forward to the head
const FLAME_OUT := Color("5a0a22")          ## the flame's maroon line
const FLAME_RED := Color("d92a3a")          ## the red of its tongues

const NEON_SIZE := Vector2i(20, 20)
const PLUG_SIZE := Vector2i(22, 16)
const BOSS_SIZE := Vector2i(58, 64)
const BOSS_FLOOR := 62              ## the art row of the boss that stands on the floor

var images := {}                    ## name -> Image, in art pixels
var textures := {}                  ## name -> ImageTexture of the same image


func _init() -> void:
	_build_neon()
	_build_plug()
	_build_tiles()
	_build_blocks()
	_build_powerups()
	_build_goal()
	_build_boss()
	_build_pac_fire()
	_build_underground()
	_build_street_backdrop()
	_build_castle_backdrop()
	_build_effects()


## The screen size of a picture.
func size_of(key: String) -> Vector2:
	var img: Image = images[key]
	return Vector2(img.get_size()) * PX


# ------------------------------------------------------------- level -> art

static func theme_of(level) -> String:
	return "castle" if level.level_name == "CASTLE" else "street"


## The character of the level's own rows at (x, y); "." outside the level.
static func glyph(level, x: int, y: int) -> String:
	var rows: Array = Level.CASTLE_ROWS if level.level_name == "CASTLE" else Level.NORMAL_ROWS
	if y < 0 or y >= rows.size() or x < 0 or x >= rows[y].length():
		return "."
	return rows[y][x]


## Which picture goes on which tile of the level, the cable ends standing on
## the conduit stacks, and the pits in the floor. Reads the level, nothing more:
##   keys    one picture name per tile ("" = nothing), row by row
##   cables  [{tile, key}] decoration above the top tile of a conduit stack
##   pits    [{x0, x1, top}] floor gaps (tile columns x0..x1, mouth at row top)
static func layout(level) -> Dictionary:
	var theme := theme_of(level)
	var keys := PackedStringArray()
	keys.resize(level.width * level.height)
	var cables: Array = []
	for y in level.height:
		for x in level.width:
			var key := _tile_key(level, theme, x, y)
			keys[y * level.width + x] = key
			if key == "conduit_top_l":
				cables.append({"tile": Vector2i(x, y), "key": "cables_2"})
			elif key == "conduit_top_s":
				cables.append({"tile": Vector2i(x, y), "key": "cables_1"})
	var pits: Array = []
	var bottom: int = level.height - 1
	var x := 0
	while x < level.width:
		if glyph(level, x, bottom) == "#":
			x += 1
			continue
		var x0 := x
		while x < level.width and glyph(level, x, bottom) != "#":
			x += 1
		# The ground beside the pit tells where its mouth is.
		var side := x0 - 1 if x0 > 0 else x
		var top := bottom
		while top > 0 and glyph(level, side, top - 1) == "#":
			top -= 1
		pits.append({"x0": x0, "x1": x - 1, "top": top})
	return {"theme": theme, "keys": keys, "cables": cables, "pits": pits}


static func _tile_key(level, theme: String, x: int, y: int) -> String:
	match glyph(level, x, y):
		"#":
			var top := glyph(level, x, y - 1) != "#"
			var l := x > 0 and glyph(level, x - 1, y) != "#"
			var r: bool = x < level.width - 1 and glyph(level, x + 1, y) != "#"
			return "%s_ground_%s%s%s_%d" % [theme, "top" if top else "fill",
					"_l" if l else "", "_r" if r else "", (x * 7 + y * 3) % 2]
		"B":
			return theme + "_metal"
		"P":
			var run := 0
			while glyph(level, x - run - 1, y) == "P":
				run += 1
			var part := "s"
			if run % 2 == 1:
				part = "r"
			elif glyph(level, x + 1, y) == "P":
				part = "l"
			return "conduit_%s%s" % ["top_" if glyph(level, x, y - 1) != "P" else "", part]
		"-":
			var left := glyph(level, x - 1, y) == "-"
			var right := glyph(level, x + 1, y) == "-"
			var part := "m" if left and right else ("r" if left else ("l" if right else "s"))
			return "%s_plank_%s" % [theme, part]
	return ""


## The picture (a key of `images`/`textures`, one tile) of a block Neon can
## strike. `theme` is "street" or "castle", `category` "item" or "brick";
## `used` picks the spent item block and means nothing for a brick:
##   item           -> "street_block_item"       "castle_block_item"
##   item, used     -> "street_block_item_used"  "castle_block_item_used"
##   brick          -> "street_block_brick"      "castle_block_brick"
## Any other theme or category gives "" (no picture), as in layout().
static func block_sprite_key(theme: String, category: String, used: bool = false) -> String:
	if not BLOCK_THEMES.has(theme) or not BLOCK_CATEGORIES.has(category):
		return ""
	if category == "item" and used:
		return theme + "_block_item_used"
	return "%s_block_%s" % [theme, category]


# ------------------------------------------------------------ paint helpers

static func _new(w: int, h: int) -> Image:
	return Image.create_empty(w, h, false, Image.FORMAT_RGBA8)


func _add(key: String, img: Image) -> void:
	images[key] = img
	textures[key] = ImageTexture.create_from_image(img)


## Adds a picture twice: as drawn (facing right, "_r") and mirrored ("_l").
func _add_facing(key: String, img: Image) -> void:
	_add(key + "_r", img)
	var flipped: Image = img.duplicate()
	flipped.flip_x()
	_add(key + "_l", flipped)


## The colour as an image stores it (8 bits a channel), as one number.
static func _code(c: Color) -> int:
	var probe := _new(1, 1)
	probe.set_pixel(0, 0, c)
	return probe.get_pixel(0, 0).to_rgba32()


static func _is(img: Image, x: int, y: int, code: int) -> bool:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return false
	return img.get_pixel(x, y).to_rgba32() == code


static func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func _box(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), c)


static func _ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(int(floor(cy - ry)), int(ceil(cy + ry)) + 1):
		for x in range(int(floor(cx - rx)), int(ceil(cx + rx)) + 1):
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				_put(img, x, y, c)


static func _disc(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	_ellipse(img, cx, cy, r, r, c)


static func _stamp(dst: Image, src: Image, at := Vector2i.ZERO) -> void:
	dst.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), at)


static func _hash(a: int, b: int, c: int) -> int:
	return ((a * 73856093) ^ (b * 19349663) ^ (c * 83492791)) & 0x7fffffff


## A dark line around everything painted so far.
static func _outline(img: Image, c: Color) -> void:
	var src: Image = img.duplicate()
	for y in img.get_height():
		for x in img.get_width():
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = Vector2i(x, y) + d
				if n.x >= 0 and n.y >= 0 and n.x < src.get_width() and n.y < src.get_height() \
						and src.get_pixel(n.x, n.y).a > 0.0:
					img.set_pixel(x, y, c)
					break


## Three tones for one material: every area of its base colour gets a light
## rim up-left and a dark rim down-right.
static func _bevel(img: Image, tones: Array, light_n := 1, dark_n := 1) -> void:
	var base := _code(tones[0])
	var src: Image = img.duplicate()
	for y in img.get_height():
		for x in img.get_width():
			if not _is(src, x, y, base):
				continue
			var tone := 0
			for k in range(1, dark_n + 1):
				if not _is(src, x + k, y, base) or not _is(src, x, y + k, base):
					tone = 2
			if tone == 0:
				for k in range(1, light_n + 1):
					if not _is(src, x - k, y, base) or not _is(src, x, y - k, base):
						tone = 1
			if tone != 0:
				img.set_pixel(x, y, tones[tone])


## A sprite from text rows. `pal` maps a character to a material ([base,
## light, dark], shaded by _bevel) or to one flat colour (a detail painted on
## top of the material `on`).
static func _sprite(rows: Array, size: Vector2i, pal: Dictionary, on: String, outline: Color) -> Image:
	var img := _new(size.x, size.y)
	assert(rows.size() <= size.y)
	for y in rows.size():
		var row: String = rows[y]
		assert(row.length() <= size.x)
		for x in row.length():
			if not pal.has(row[x]):
				continue
			var m = pal[row[x]]
			if m is Array:
				img.set_pixel(x, y, m[0])
			elif on != "":
				img.set_pixel(x, y, pal[on][0])
	for key in pal:
		if pal[key] is Array:
			_bevel(img, pal[key])
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if pal.has(row[x]) and pal[row[x]] is Color:
				img.set_pixel(x, y, pal[row[x]])
	_outline(img, outline)
	return img


## A base-coloured field with small dark dashes and light flecks.
static func _speckled(w: int, h: int, tones: Array, salt: int) -> Image:
	var img := _new(w, h)
	img.fill(tones[0])
	var n := maxi(3, (w * h) >> 5)
	for i in n:
		var k := _hash(i, salt, 11)
		var x := k % w
		var y := (k >> 8) % h
		img.set_pixel(x, y, tones[2])
		if i % 2 == 0:
			_put(img, x + 1, y, tones[2])
	for i in n >> 1:
		var k := _hash(i, salt, 29)
		img.set_pixel(k % w, (k >> 8) % h, tones[1])
	return img


## Coursed stone blocks (bw x bh, every other course shifted by half a block).
static func _masonry(w: int, h: int, tones: Array, bw := 16, bh := 8) -> Image:
	var img := _new(w, h)
	for y in h:
		var shift := ((y / bh) % 2) * (bw >> 1)
		for x in w:
			var xx := (x + shift) % bw
			var yy := y % bh
			var c: Color = tones[0]
			if yy == bh - 1 or xx == bw - 1:
				c = tones[2]
			elif yy == 0 or xx == 0:
				c = tones[1]
			img.set_pixel(x, y, c)
	return img


# ------------------------------------------------------------ Neon and plugs

## One pose of Neon, facing right, as sprite rows. `top` is the art row of the
## dome's top, `rows` how many rows of body lie between the dome and the skirt,
## `ahead` how far the eyes lean the way he goes (0 or 1), `pupils` where the
## pupil sits in each eye ([left, right], in the eye's own 4 x 5 pixels).
static func _neon(top: int, rows: int, ahead: int, pupils: Array, skirt: Array) -> Array:
	var body: Array = []
	body.append_array(NEON_DOME)
	for i in rows:
		body.append(NEON_ROW)
	body.append_array(skirt)
	var grid: Array = []
	for row in body:
		grid.append(String(row).rpad(NEON_ROW.length(), ".").split(""))
	for e in 2:
		var ex: int = 2 + ahead + e * 6
		var pupil: Rect2i = pupils[e]
		for y in NEON_EYE.size():
			for x in 4:
				if NEON_EYE[y][x] == "w":
					grid[NEON_BROW + y][ex + x] = "p" if pupil.has_point(Vector2i(x, y)) else "w"
	var out: Array = []
	for i in top:
		out.append("")
	for cells in grid:
		out.append(".".repeat(NEON_LEFT) + "".join(cells))
	return out


func _build_neon() -> void:
	var pal := {"c": NEON, "s": NEON[0], "l": NEON[1], "d": NEON[2], "w": WHITE, "p": NEON_PUPIL}
	var level := [Rect2i(2, 2, 2, 2), Rect2i(2, 2, 2, 2)]
	var up := [Rect2i(1, 0, 2, 2), Rect2i(1, 0, 2, 2)]
	var down := [Rect2i(1, 3, 2, 2), Rect2i(1, 3, 2, 2)]
	var struck := [Rect2i(1, 2, 1, 1), Rect2i(2, 2, 1, 1)]      # small pupils in wide eyes
	var poses := {
		"neon_idle_0": _neon(4, 6, 0, level, NEON_SKIRTS[0]),
		"neon_idle_1": _neon(4, 6, 0, level, NEON_SKIRTS[1]),
		"neon_run_0": _neon(4, 6, 1, level, NEON_SKIRTS[0]),
		"neon_run_1": _neon(4, 6, 1, level, NEON_SKIRTS[1]),
		"neon_jump": _neon(3, 6, 1, up, NEON_SKIRT_LONG),
		"neon_fall": _neon(3, 7, 1, down, NEON_SKIRTS[1]),
		"neon_hurt": _neon(4, 5, 0, struck, NEON_SKIRT_LONG),
	}
	for key in poses:
		_add_facing(key, _sprite(poses[key], NEON_SIZE, pal, "c", NEON_OUT))


func _build_plug() -> void:
	var pal := {"r": PLUG, "s": PRONG, "b": BOOT, "w": WHITE, "p": OUT, "o": OUT,
			"m": OUT, "h": OUT, "k": BOOT[0], "y": COPPER}
	for i in 2:
		_add_facing("plug_walk_%d" % i, _sprite(PLUG_BODY + PLUG_FEET[i], PLUG_SIZE, pal, "r", OUT))
	_add_facing("plug_flat", _sprite(PLUG_FLAT, PLUG_SIZE, pal, "r", OUT))


# -------------------------------------------------------------------- tiles

func _build_tiles() -> void:
	for flags in 8:
		var top := (flags & 1) != 0
		var l := (flags & 2) != 0
		var r := (flags & 4) != 0
		for v in 2:
			var tail := "%s%s%s_%d" % ["top" if top else "fill", "_l" if l else "", "_r" if r else "", v]
			_add("street_ground_" + tail, _street_ground(top, l, r, v))
			_add("castle_ground_" + tail, _castle_ground(top, l, r))
	_add("street_metal", _metal(METAL_STREET, Color("ffe0c0")))
	_add("castle_metal", _metal(METAL_CASTLE, Color("ff8a2a")))
	for top in [false, true]:
		var name := "conduit_top_" if top else "conduit_"
		var pair := _conduit(T * 2, top)
		_add(name + "l", pair.get_region(Rect2i(0, 0, T, T)))
		_add(name + "r", pair.get_region(Rect2i(T, 0, T, T)))
		_add(name + "s", _conduit(T, top))
	_add("cables_1", _cables(T))
	_add("cables_2", _cables(T * 2))
	for part in ["l", "m", "r", "s"]:
		_add("street_plank_" + part, _plank(part, WOOD_STREET, false))
		_add("castle_plank_" + part, _plank(part, WOOD_CASTLE, true))


## Exposed sides (a pit beside the tile) get the outline and a shaded column.
func _edges(img: Image, top: bool, l: bool, r: bool, shade: Color) -> void:
	var from := 5 if top else 0
	if l:
		_box(img, 0, 0, 1, T, OUT)
		_box(img, 1, from, 1, T - from, shade)
	if r:
		_box(img, T - 1, 0, 1, T, OUT)
		_box(img, T - 2, from, 1, T - from, shade)


## Street ground: warm earth, grass on top where the tile is open above.
func _street_ground(top: bool, l: bool, r: bool, v: int) -> Image:
	var img := _speckled(T, T, EARTH, 40 + v)
	if top:
		_box(img, 0, 0, T, 1, GRASS_OUT)
		_box(img, 0, 1, T, 1, GRASS[1])
		_box(img, 0, 2, T, 2, GRASS[0])
		_box(img, 0, 4, T, 1, GRASS[2])
		for x in T:
			if (x + v * 2) % 4 < 2:         # tufts hanging into the earth
				img.set_pixel(x, 4, GRASS[0])
				img.set_pixel(x, 5, GRASS[2])
			else:
				img.set_pixel(x, 5, EARTH[2])
	_edges(img, top, l, r, EARTH[2])
	return img


## Castle ground: slate masonry under a lighter capstone.
func _castle_ground(top: bool, l: bool, r: bool) -> Image:
	var img := _masonry(T, T, STONE)
	if top:
		_box(img, 0, 0, T, 1, OUT)
		_box(img, 0, 1, T, 1, CAP[1])
		_box(img, 0, 2, T, 2, CAP[0])
		_box(img, 0, 4, T, 1, CAP[2])
		_box(img, 0, 5, T, 1, OUT)
		_box(img, 7, 2, 1, 3, CAP[2])
		_box(img, 15, 2, 1, 3, CAP[2])
	_edges(img, top, l, r, STONE[2])
	return img


## A riveted metal block: bevelled plate, sunken panel, a rivet in each corner.
func _metal(tones: Array, rivet: Color) -> Image:
	var img := _new(T, T)
	img.fill(OUT)
	_box(img, 1, 1, 14, 14, tones[0])
	_box(img, 1, 1, 14, 1, tones[1])
	_box(img, 1, 1, 1, 14, tones[1])
	_box(img, 1, 14, 14, 1, tones[2])
	_box(img, 14, 1, 1, 14, tones[2])
	_box(img, 5, 5, 6, 6, tones[2])
	_box(img, 6, 6, 5, 5, tones[1])
	_box(img, 6, 6, 4, 4, tones[0])
	for c in [Vector2i(3, 3), Vector2i(12, 3), Vector2i(3, 12), Vector2i(12, 12)]:
		img.set_pixel(c.x, c.y, rivet)
		img.set_pixel(c.x + 1, c.y, tones[2])
		img.set_pixel(c.x, c.y + 1, tones[2])
		img.set_pixel(c.x - 1, c.y, tones[1])
		img.set_pixel(c.x, c.y - 1, tones[1])
	return img


## One storey of a steel conduit stack, `w` art pixels wide: a round pipe lit
## from the left under a bolted coupling band (a taller collar on the top one).
func _conduit(w: int, top: bool) -> Image:
	var img := _new(w, T)
	var band := 6 if top else 3
	for x in w:
		var u := float(x) / float(w - 1)
		var tone := 4
		if u < 0.10:
			tone = 2
		elif u < 0.22:
			tone = 1
		elif u < 0.30:
			tone = 0
		elif u < 0.42:
			tone = 1
		elif u < 0.72:
			tone = 2
		elif u < 0.90:
			tone = 3
		var edge := x == 0 or x == w - 1
		for y in T:
			var c: Color = STEEL[tone]
			if y < band:
				c = STEEL[mini(tone + 1, 4)]
				if edge or y == 0 or y == band - 1:
					c = OUT
				elif top and y == 1:
					c = STEEL[maxi(tone - 1, 0)]
				elif top and y == 3 and x % 4 == 2:
					c = STEEL[4]
			elif edge:
				c = CLEAR
			elif x == 1 or x == w - 2:
				c = OUT
			img.set_pixel(x, y, c)
	return img


## The cut cable ends that stick out of a conduit stack.
func _cables(w: int) -> Image:
	var img := _new(w, 8)
	var n := (w - 4) / 6
	for i in n:
		var x := 4 + i * 6 + (i % 2)
		var tall := 3 + (i * 7 + 1) % 3
		var c: Color = CABLES[i % 3]
		_box(img, x, 8 - tall, 2, tall, c)
		_box(img, x, 6 - tall, 1, 2, COPPER)
		_put(img, x + 1, 7 - tall, COPPER)
	_outline(img, OUT)
	return img


## A wooden one-way plank: only the top of the tile, with a bracket under
## each end of a run.
func _plank(part: String, tones: Array, banded: bool) -> Image:
	var img := _new(T, T)
	_box(img, 0, 0, T, 1, OUT)
	_box(img, 0, 1, T, 1, tones[1])
	_box(img, 0, 2, T, 2, tones[0])
	_box(img, 0, 4, T, 1, tones[2])
	_box(img, 0, 5, T, 1, OUT)
	for i in 3:
		var k := _hash(i, part.unicode_at(0), 5)
		_box(img, 2 + k % 11, 2 + (k >> 6) % 2, 2, 1, tones[2])
	_box(img, T - 1, 1, 1, 4, tones[2])
	var left := part == "l" or part == "s"
	var right := part == "r" or part == "s"
	for side in [left, right]:
		if not side:
			img.flip_x()
			continue
		_box(img, 0, 0, 1, 6, OUT)
		if banded:
			_box(img, 2, 1, 2, 4, CAP[0])
			_box(img, 2, 1, 2, 1, CAP[1])
		else:
			img.set_pixel(2, 2, OUT)
		for k in 4:                          # the bracket
			_box(img, 0, 6 + k, 1, 1, OUT)
			_box(img, 1, 6 + k, 4 - k, 1, tones[2])
			_put(img, 5 - k, 6 + k, OUT)
		_box(img, 0, 10, 2, 1, OUT)
		img.flip_x()
	return img


# ------------------------------------------------------------ strike blocks

## The item block (live and spent) and the breakable brick of each theme,
## under the names block_sprite_key() gives.
func _build_blocks() -> void:
	var metal := {"street": METAL_STREET, "castle": METAL_CASTLE}
	var brick := {"street": [PLATE, WOOD_STREET[2]], "castle": [CAP, STONE[2]]}     # [stone, mortar]
	for theme in BLOCK_THEMES:
		_add(block_sprite_key(theme, "item"),
				_item_block(metal[theme], BLOCK_HOT[theme], BLOCK_SHINE[theme]))
		_add(block_sprite_key(theme, "item", true), _spent_block(metal[theme]))
		_add(block_sprite_key(theme, "brick"),
				_brick_block(brick[theme][0], brick[theme][1], theme == "castle"))


## The shell of an item block: a bevelled metal frame around a black window.
func _block_frame(tones: Array) -> Image:
	var img := _new(T, T)
	img.fill(OUT)
	_box(img, 1, 1, 14, 14, tones[0])
	_box(img, 1, 1, 14, 1, tones[1])
	_box(img, 1, 1, 1, 14, tones[1])
	_box(img, 1, 14, 14, 1, tones[2])
	_box(img, 14, 1, 1, 14, tones[2])
	_box(img, 3, 3, 10, 10, OUT)
	return img


## A block with something in it: the window is live and asks its question in
## the block's hot colour (the colour it flashes when struck, pop_flash_*);
## three lit dashes mark the underside, where it wants to be hit.
func _item_block(tones: Array, hot: Color, shine: Color) -> Image:
	var img := _block_frame(tones)
	_box(img, 4, 4, 9, 9, BLOCK_SCREEN)             # the frame's shadow stays up-left
	var glow: Color = BLOCK_SCREEN.lerp(hot, 0.35)
	for layer in 2:                                 # the sign's afterglow, then the sign
		for y in BLOCK_SIGN.size():
			var row: String = BLOCK_SIGN[y]
			for x in row.length():
				if row[x] != "#":
					continue
				if layer == 0:
					_put(img, 6 + x, 5 + y, glow)
				else:
					_put(img, 5 + x, 4 + y, shine if (y == 0 or y == 6) else hot)
	for x in [3, 7, 11]:
		_box(img, x, 13, 2, 1, hot)
	return img


## The same block with its item gone: the metal a tone down, the window dead
## but for one dim line, the dashes out.
func _spent_block(tones: Array) -> Image:
	var deep: Color = tones[2]
	var dim := [deep, tones[0], deep.darkened(0.4)]
	var img := _block_frame(dim)
	_box(img, 5, 8, 6, 1, deep)
	for x in [3, 7, 11]:
		_box(img, x, 13, 2, 1, dim[2])
	return img


## A brick Neon can break: three courses of pale stone in darker mortar, split
## from top to bottom, two corners chipped. The castle's is the mirror image.
func _brick_block(tones: Array, mortar: Color, mirrored: bool) -> Image:
	var img := _new(T, T)
	img.fill(OUT)
	_box(img, 1, 1, 14, 14, mortar)
	for y in [1, 11]:
		_box(img, 1, y, 7, 4, tones[0])
		_box(img, 9, y, 6, 4, tones[0])
	_box(img, 1, 6, 3, 4, tones[0])
	_box(img, 5, 6, 6, 4, tones[0])
	_box(img, 12, 6, 3, 4, tones[0])
	_bevel(img, tones)
	for p in BLOCK_CRACK:
		_put(img, T - 1 - p.x if mirrored else p.x, p.y, OUT)
	return img


# ---------------------------------------------------------------- power-ups

## The three pickups (two frames each, with a soft halo of their own colour),
## the fire projectile and the cue of a block that lets its item go. Pictures
## only: where they are, and when, is the run's business (platform_run.gd).
func _build_powerups() -> void:
	var porcelain := {"p": PLATE[0], "l": PLATE[1], "d": PLATE[2], "w": WHITE, "o": OUT,
			"G": GRASS[1], "g": GRASS[0], "h": GRASS[2], "S": PRONG[1], "s": PRONG[0], "t": PRONG[2]}
	var bloom := {"c": LAVA[0], "w": WHITE, "e": LAVA[1], "f": LAVA[2], "r": LAVA[3], "b": BLOOM_COLLAR,
			"I": IRON[1], "i": IRON[0], "j": IRON[2], "C": PIPE[1], "k": PIPE[0], "K": PIPE[2]}
	var spark := {"w": WHITE, "g": STEEL[1], "v": VIOLET[1], "V": VIOLET[0]}
	for i in 2:
		var cap: Array = INSULATOR.duplicate()
		cap[5] = INSULATOR_BAND[i]
		_add_pickup("mushroom", i, _sprite(cap, PICKUP_ART, porcelain, "", OUT))
		_add_pickup("flower", i, _sprite(PILOT_BLOOM[i], PICKUP_ART, bloom, "", OUT))
		_add_pickup("star", i, _sprite(WELD_SPARK[i], PICKUP_ART, spark, "", OUT))
		_add_facing("rivet_%d" % i, _rivet(i))
	_add("pop_flash_street", _panel_flash(Color("ffe0c0")))
	_add("pop_flash_castle", _panel_flash(Color("ff8a2a")))
	_add("pop_hatch_street", _hatch(METAL_STREET, Color("ffe0c0")))
	_add("pop_hatch_castle", _hatch(METAL_CASTLE, Color("ff8a2a")))


func _add_pickup(kind: String, frame: int, img: Image) -> void:
	var key := "pickup_%s_%d" % [kind, frame]
	_add(key, img)
	_add(key + "_glow", _halo(img, GLOW_TINT[kind]))


## The light around a sprite: two thin rings of `tint`, fainter outwards, on a
## picture GLOW_PAD larger on every side. Nothing of it lies under the sprite.
static func _halo(src: Image, tint: Color) -> Image:
	var img := _new(src.get_width() + GLOW_PAD * 2, src.get_height() + GLOW_PAD * 2)
	_stamp(img, src, Vector2i(GLOW_PAD, GLOW_PAD))
	var body: Image = img.duplicate()
	for ring in GLOW_ALPHA.size():
		_outline(img, Color(tint, GLOW_ALPHA[ring]))
	for y in img.get_height():
		for x in img.get_width():
			if body.get_pixel(x, y).a > 0.0:
				img.set_pixel(x, y, CLEAR)
	return img


## One frame of the hot rivet, flying right: the outlined head at the front,
## a short trail of cooling light behind it (no outline - it is only light).
func _rivet(frame: int) -> Image:
	var img := _new(FIRE_ART.x, FIRE_ART.y)
	var mid := FIRE_ART.y / 2
	var tones := [LAVA[3], LAVA[2], LAVA[1], LAVA[0]]
	for k in 4:                                      # two pixels a step, fading backwards
		var x := 1 + k * 2 + frame
		_box(img, x, mid, 2, 1, Color(tones[k], 0.4 + 0.15 * k))
	_box(img, 6 + frame, mid - 1, 3 - frame, 1, Color(LAVA[2], 0.45))
	_box(img, 6 + frame, mid + 1, 3 - frame, 1, Color(LAVA[3], 0.45))
	var head := _sprite(RIVET[frame], Vector2i(5, 5),
			{"c": LAVA[0], "e": LAVA[1], "f": LAVA[2], "r": LAVA[3]}, "", CLEAR)
	var framed := _new(FIRE_HEAD.size.x, FIRE_HEAD.size.y)
	_stamp(framed, head, Vector2i(1, 1))
	_outline(framed, OUT)
	img.blit_rect(framed, Rect2i(Vector2i.ZERO, FIRE_HEAD.size), FIRE_HEAD.position)
	for corner in [Vector2i(0, 0), Vector2i(6, 0), Vector2i(0, 6), Vector2i(6, 6)]:
		_put(img, FIRE_HEAD.position.x + corner.x, corner.y, CLEAR)
	return img


## The flash of a metal block's sunken centre panel, in its rivet colour,
## spilling over the plate around it.
func _panel_flash(hot: Color) -> Image:
	var img := _new(T, T)
	_box(img, 2, 2, 12, 12, Color(hot, 0.45))        # the plate catches the light
	_box(img, 4, 4, 8, 8, Color(hot, 0.8))
	_box(img, 5, 5, 6, 6, hot)                       # the open panel itself
	_box(img, 6, 6, 4, 4, WHITE)
	return img


## The panel's lid, sprung loose: a small plate of the block's own metal.
func _hatch(tones: Array, rivet: Color) -> Image:
	var img := _new(HATCH_ART.x, HATCH_ART.y)
	_box(img, 1, 1, 6, 6, tones[0])
	_box(img, 1, 1, 6, 1, tones[1])
	_box(img, 1, 1, 1, 6, tones[1])
	_box(img, 1, 6, 6, 1, tones[2])
	_box(img, 6, 1, 1, 6, tones[2])
	_box(img, 3, 3, 2, 2, rivet)
	_outline(img, OUT)
	return img


# --------------------------------------------------------------------- goal

## The street's goal: a utility pole with the wall socket Pac-Man fled into.
## The yellow sparks (his trail) are drawn around it by the machine.
func _build_goal() -> void:
	var img := _new(32, 130)
	_box(img, 14, 14, 4, 116, WOOD_STREET[0])
	_box(img, 14, 14, 1, 116, WOOD_STREET[1])
	_box(img, 17, 14, 1, 116, WOOD_STREET[2])
	_box(img, 4, 18, 24, 3, WOOD_STREET[0])
	_box(img, 4, 18, 24, 1, WOOD_STREET[1])
	_box(img, 4, 20, 24, 1, WOOD_STREET[2])
	for x in [5, 25]:
		_box(img, x, 15, 2, 3, PRONG[0])
		_box(img, x, 15, 1, 1, PRONG[1])
	_box(img, 8, 30, 16, 18, PLATE[0])
	_bevel(img, PLATE)
	_box(img, 13, 35, 2, 5, OUT)
	_box(img, 17, 35, 2, 5, OUT)
	_box(img, 15, 42, 2, 2, OUT)
	_outline(img, OUT)
	_add("goal_street", img)
	for i in 2:
		_add("spark_%d" % i, _sprite(SPARKS[i], Vector2i(7, 7),
				{"y": PAC[0], "w": WHITE}, "", OUT))


# --------------------------------------------------------------------- boss

## The castle's boss, appearance only (its fight is stage 4c): a walking keep -
## a round stone body under a battlement crown, shackled fists - and in its
## middle the round yellow face of the one who lives in it now, chomping.
func _build_boss() -> void:
	_add("boss_0", _boss(6.0, 0))
	_add("boss_1", _boss(22.0, 0))
	_add("boss_2", _boss(40.0, 1))
	_add("boss_breath", _boss(46.0, 1, true))


func _stone(img: Image) -> void:
	_bevel(img, KEEP, 1, 2)
	var base := _code(KEEP[0])
	for y in img.get_height():
		for x in img.get_width():
			if _is(img, x, y, base) and (y % 6 == 3 or (x + ((y + 3) / 6 % 2) * 4) % 8 == 0):
				img.set_pixel(x, y, KEEP_LINE)


func _boss_arm(cx: int, lift: int, chain: bool) -> Image:
	var img := _new(BOSS_SIZE.x, BOSS_SIZE.y)
	_disc(img, cx + 0.5, 29.5 - lift, 4.5, KEEP[0])
	_box(img, cx - 3, 28 - lift, 7, 14, KEEP[0])
	_disc(img, cx - 0.5, 44.5 - lift, 5.5, KEEP[0])
	_stone(img)
	_box(img, cx - 4, 37 - lift, 9, 1, IRON[1])       # the shackle
	_box(img, cx - 4, 38 - lift, 9, 1, IRON[0])
	_box(img, cx - 4, 39 - lift, 9, 1, IRON[2])
	_box(img, cx - 3, 46 - lift, 1, 2, KEEP[2])       # knuckles
	_box(img, cx, 47 - lift, 1, 2, KEEP[2])
	if chain:                                         # a broken length of chain
		for k in 4:
			_box(img, cx + 5 + k % 2, 40 - lift + k * 3, 2, 3, IRON[(k % 2) * 2])
	_outline(img, OUT)
	return img


func _boss(mouth_deg: float, lift: int, breath := false) -> Image:
	var img := _new(BOSS_SIZE.x, BOSS_SIZE.y)
	var legs := _new(BOSS_SIZE.x, BOSS_SIZE.y)
	_box(legs, 17, 50, 8, 9, KEEP[0])
	_box(legs, 33, 50, 8, 9, KEEP[0])
	_box(legs, 14, 57, 12, 5, KEEP[0])
	_box(legs, 30, 57, 12, 5, KEEP[0])
	_stone(legs)
	_outline(legs, OUT)
	_stamp(img, legs)
	_stamp(img, _boss_arm(49, lift, true))

	var body := _new(BOSS_SIZE.x, BOSS_SIZE.y)
	_ellipse(body, 29.0, 35.5, 18.0, 18.0, KEEP[0])
	_box(body, 19, 9, 21, 12, KEEP[0])                # the parapet
	_box(body, 17, 9, 25, 3, KEEP[0])
	for x in [17, 27, 37]:                            # merlons
		_box(body, x, 5, 5, 4, KEEP[0])
	_stone(body)
	_box(body, 28, 13, 3, 5, EMBER)                   # the arrow slit glows
	_box(body, 28, 13, 3, 1, MAW)
	_box(body, 29, 16, 1, 2, EMBER_HI)
	for p in [Vector2i(41, 25), Vector2i(42, 26), Vector2i(42, 27), Vector2i(43, 28),
			Vector2i(42, 29), Vector2i(43, 30), Vector2i(38, 47), Vector2i(39, 48),
			Vector2i(40, 48), Vector2i(41, 49)]:
		body.set_pixel(p.x, p.y, EMBER)               # ember cracks
	body.set_pixel(42, 27, EMBER_HI)
	_box(body, 39, 0, 1, 5, IRON[1])                  # the pennant
	_box(body, 40, 0, 6, 3, VIOLET[0])
	_box(body, 40, 0, 6, 1, VIOLET[1])
	_box(body, 40, 2, 4, 1, VIOLET[2])
	_put(body, 45, 2, CLEAR)
	_face(body, 26.0, 36.0, mouth_deg, breath)
	_outline(body, OUT)
	_stamp(img, body)
	_stamp(img, _boss_arm(8, lift, false))
	return img


## Pac-Man in the keep's round gate: a yellow disc, its wedge mouth opening
## towards Neon (left), one small eye above it. With `breath` the mouth is full
## of fire: white-hot at the back, Pac-Man's yellow, red at the lips.
func _face(img: Image, cx: float, cy: float, mouth_deg: float, breath := false) -> void:
	_disc(img, cx, cy, 13.6, KEEP[2])
	var half := deg_to_rad(mouth_deg)
	for y in range(int(cy) - 14, int(cy) + 15):
		for x in range(int(cx) - 14, int(cx) + 15):
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy)
			var r := d.length()
			if r > 13.6:
				continue
			if r > 12.3:                             # the gate's arch stones
				var a := fposmod(rad_to_deg(d.angle()), 30.0)
				img.set_pixel(x, y, OUT if a < 5.0 else (KEEP[1] if d.y < -6.0 else KEEP[2]))
			elif r > 11.2:
				img.set_pixel(x, y, OUT)
			elif absf(angle_difference(d.angle(), PI)) < half:
				if breath:
					img.set_pixel(x, y, WHITE if r < 3.2 else (PAC[1] if r < 6.0
							else (PAC[0] if r < 8.6 else FLAME_RED)))
				else:
					img.set_pixel(x, y, EMBER_HI if r < 2.2 else (EMBER if r < 4.6 else MAW))
			else:
				var lit := d.x * 0.6 + d.y * 0.8
				img.set_pixel(x, y, PAC[1] if lit < -6.5 else (PAC[2] if lit > 6.5 else PAC[0]))
	_box(img, int(cx) - 5, int(cy) - 7, 3, 3, MAW)   # the eye, under an angry brow
	_put(img, int(cx) - 5, int(cy) - 7, WHITE)
	for p in [Vector2i(-7, -8), Vector2i(-6, -8), Vector2i(-5, -9), Vector2i(-4, -9),
			Vector2i(-3, -10), Vector2i(-2, -10)]:
		img.set_pixel(int(cx) + p.x, int(cy) + p.y, MAW)


# ------------------------------------------------------------ Pac-Man's fire

## Pac-Man's own fire, eye only: the street thrower on its storm cloud
## ("pac_thrower_idle_0..2" and "pac_thrower_throw", each "_r" with the mouth
## to the right and down, "_l" mirrored) and his flames ("pac_flame_<frame>_<dir>",
## the flame flying towards `dir` eighths of a turn from the right, clockwise).
func _build_pac_fire() -> void:
	for f in THROWER_FRAMES:
		_add_facing("pac_thrower_idle_%d" % f, _thrower(f, false))
	_add_facing("pac_thrower_throw", _thrower(0, true))
	for f in FLAME_FRAMES:
		for d in FLAME_DIRS:
			_add("pac_flame_%d_%d" % [f, d], _pac_flame(f, d))


## The eighth of a turn a flame flying with `vel` is painted for (0 = right,
## 2 = down, 4 = left, 6 = up).
static func flame_dir(vel: Vector2) -> int:
	return posmod(roundi(vel.angle() / (TAU / FLAME_DIRS)), FLAME_DIRS)


## Where the flame's head sits on its picture for direction `dir` (art pixels):
## the point the machine puts on the centre of the flame's box.
static func flame_head(dir: int) -> Vector2:
	return Vector2(FLAME_ART) * 0.5 + Vector2.RIGHT.rotated(dir * TAU / FLAME_DIRS) * FLAME_REACH


## Pac-Man on his storm cloud, facing right. Idle he chomps (mouth wide, nearly
## shut, wide) while the cloud bobs and sparks under it; throwing, his mouth
## gapes full of fire and the cloud kicks down and crackles.
func _thrower(frame: int, throw: bool) -> Image:
	var img := _new(THROWER_ART.x, THROWER_ART.y)
	var c := THROWER_PAC
	var half := deg_to_rad(50.0 if throw else [30.0, 8.0, 30.0][frame])
	var aim := deg_to_rad(20.0)                       # towards Neon: ahead and below
	for y in THROWER_ART.y:
		for x in THROWER_ART.x:
			var d := Vector2(x + 0.5, y + 0.5) - c
			var r := d.length()
			if r > 7.6:
				continue
			if absf(angle_difference(d.angle(), aim)) < half:
				if throw and r > 1.2 and r < 4.8:         # the flame being born in his throat
					img.set_pixel(x, y, WHITE if r < 2.4 else (EMBER_HI if r < 3.6 else FLAME_RED))
				continue
			var lit := d.x * 0.6 + d.y * 0.8
			img.set_pixel(x, y, PAC[1] if lit < -3.8 else (PAC[2] if lit > 3.8 else PAC[0]))
	_box(img, 16, 5, 2, 2, MAW)                       # the eye, under an angry brow
	_put(img, 16, 5, WHITE)
	for p in [Vector2i(13, 3), Vector2i(14, 3), Vector2i(15, 4), Vector2i(16, 4), Vector2i(17, 4)]:
		_put(img, p.x, p.y, MAW)
	_outline(img, OUT)

	var cloud := _new(THROWER_ART.x, THROWER_ART.y)
	var bob: int = 3 + (1 if throw else [0, 1, 0][frame])
	for b in [[5.0, 19.0, 3.6], [10.5, 16.0, 4.6], [16.5, 17.5, 4.0], [22.0, 16.5, 4.2], [26.0, 19.5, 3.4]]:
		_disc(cloud, b[0], b[1] + bob, b[2], STORM[0])
	_box(cloud, 3, 20 + bob, 25, 3, STORM[0])
	_box(cloud, 0, 23 + bob, THROWER_ART.x, 4, CLEAR)   # a flat underside
	_bevel(cloud, STORM, 1, 2)
	var top: Image = cloud.duplicate()
	for y in THROWER_ART.y:                           # the neon rim along its top
		for x in THROWER_ART.x:
			if top.get_pixel(x, y).a > 0.0 and (y == 0 or top.get_pixel(x, y - 1).a == 0.0):
				cloud.set_pixel(x, y, STORM_RIM)
	_outline(cloud, OUT)
	_stamp(img, cloud)
	# Sparks under the cloud: light only, no outline.
	var bolts: Array = [[], [8], [20], [7, 21]][3 if throw else frame]   # under the cloud's rim
	for bx in bolts:
		var y0: int = 23 + bob
		for p in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 2)]:
			_put(img, bx + p.x, y0 + p.y, WHITE)
		_put(img, bx + 1, y0, VIOLET[1])
		_put(img, bx - 2, y0 + 2, VIOLET[1])
	return img


## One of Pac-Man's flames flying towards `dir`: a round yellow head, white-hot
## at its front, trailing tongues that cool from yellow to red, all inside a
## maroon line - with a loose ember or two behind it. The tongues sway from
## frame to frame.
func _pac_flame(frame: int, dir: int) -> Image:
	var img := _new(FLAME_ART.x, FLAME_ART.y)
	var d := Vector2.RIGHT.rotated(dir * TAU / FLAME_DIRS)
	var side := Vector2(-d.y, d.x)
	var head := flame_head(dir)
	var sway: Array = [[0.0, 0.7, -0.7, 0.9], [0.0, -0.6, 0.8, -0.8], [0.0, 0.2, -0.3, 0.1]][frame]
	var tones := [PAC[0], PAC[2], FLAME_RED, FLAME_RED]
	for k in [4, 3, 2, 1]:                            # the tongues, back to front
		var at: Vector2 = head - d * (k * 1.8) + side * sway[k - 1]
		_disc(img, at.x, at.y, 2.9 - 0.45 * k, tones[k - 1])
	_disc(img, head.x, head.y, 3.4 + 0.2 * (frame % 2), PAC[0])
	_disc(img, head.x + d.x * 0.5, head.y + d.y * 0.5, 2.2, PAC[1])
	_disc(img, head.x + d.x * 0.9, head.y + d.y * 0.9, 1.1, WHITE)
	var lick: Vector2 = head - d * 1.4 + side * (3.3 if frame == 0 else (-3.3 if frame == 1 else 0.0))
	if frame < 2:                                     # a tongue licking out at one side
		_put(img, int(floor(lick.x)), int(floor(lick.y)), FLAME_RED)
	_outline(img, FLAME_OUT)
	var ember: Vector2 = head - d * (9.0 + frame * 0.8) + side * (1.5 - frame * 1.5)
	_put(img, int(floor(ember.x)), int(floor(ember.y)), Color(FLAME_RED, 0.8))
	return img


# ---------------------------------------------------- under the floor, pits

const UNDER_SIZE := Vector2i(256, 88)       ## 176 screen pixels: floor to screen edge
const SHAFT_ROWS := 120                     ## a pit from the floor's top to the edge
const LAVA_ROW := 66                        ## where the castle's lava starts in a shaft
const FOG_ROW := 66                         ## where a street pit swallows the light


func _build_underground() -> void:
	_add("under_street", _under_street())
	_add("under_castle", _under_castle())
	_add("shaft_street", _shaft([Color("4a2a22"), Color("3c2020"), Color("2e1820"),
			Color("22121c"), Color("180c16"), Color("120a14")], Color("5a342a"), false))
	_add("shaft_castle", _shaft([Color("221a36"), Color("2a1c36"), Color("3a1e34"),
			Color("55222e"), Color("7a2a24"), Color("9a3420")], Color("140f24"), true))
	for i in 2:
		_add("lava_%d" % i, _lava(i))
	var fog := _new(T, SHAFT_ROWS - FOG_ROW)
	for y in fog.get_height():
		for x in T:
			var a := float(y) / 36.0 + (0.12 if (x + y) % 2 == 0 else 0.0)
			fog.set_pixel(x, y, Color(0.07, 0.04, 0.08, clampf(floorf(a * 5.0) / 5.0, 0.0, 1.0)))
	_add("pit_fog", fog)


## The street's earth in cross-section: topsoil, clay, deep earth and bedrock,
## with stones and an old buried cable. Repeats sideways.
func _under_street() -> Image:
	var w := UNDER_SIZE.x
	var h := UNDER_SIZE.y
	var img := _speckled(w, h, EARTH, 40)
	var clay := [Color("9a4f28"), Color("b86a32"), Color("7a3a1e")]
	var deep := [Color("6a3420"), Color("86462a"), Color("4e2418")]
	var rock := [Color("4a2c48"), Color("66406a"), Color("341e36")]
	for x in w:
		var u := TAU * x / w
		var b1 := 14 + int(round(3.0 * sin(u * 2.0) + 2.0 * sin(u * 5.0 + 1.0)))
		var b2 := 40 + int(round(4.0 * sin(u * 3.0 + 2.0) + 2.0 * sin(u * 7.0)))
		var b3 := 68 + int(round(3.0 * sin(u * 4.0 + 0.5)))
		for y in range(b1, h):
			var band: Array = clay if y < b2 else (deep if y < b3 else rock)
			var c: Color = band[0]
			if y == b1 or y == b2 or y == b3:
				c = band[2]
			elif y == b1 + 1 or y == b2 + 1 or y == b3 + 1:
				c = band[1]
			else:
				var k := _hash(x, y, 3) % 37
				if k == 0:
					c = band[2]
				elif k == 1:
					c = band[1]
			img.set_pixel(x, y, c)
		var cy := 55 + int(round(4.0 * sin(u * 2.0 + 1.0)))     # the buried cable
		img.set_pixel(x, cy, BOOT[1] if x % 8 < 6 else BOOT[2])
		img.set_pixel(x, cy + 1, BOOT[0])
		img.set_pixel(x, cy + 2, OUT)
	var stones := _new(w, h)
	var grey := [Color("9a90b4"), Color("c8c0dc"), Color("665c84")]
	for i in 13:
		var k := _hash(i, 5, 77)
		var rx := 3 + (k >> 14) % 5
		_ellipse(stones, 10 + k % (w - 20), 20 + (k >> 8) % 62, rx, mini(rx, 2 + (k >> 17) % 3), grey[0])
	_bevel(stones, grey)
	_outline(stones, Color("3a1e22"))
	_stamp(img, stones)
	return img


## The castle's foundations: masonry going dark with depth, ember-lit from
## the lava seam at the very bottom, with glowing cracks. Repeats sideways.
func _under_castle() -> Image:
	var w := UNDER_SIZE.x
	var h := UNDER_SIZE.y
	var img := _new(w, h)
	var bands := [STONE, [Color("4a5078"), Color("5e6690"), Color("2a2e4e")],
			[Color("3e3a60"), Color("524c78"), Color("24203e")],
			[Color("5a2c46"), Color("7a3a4a"), Color("361a30")]]
	for i in 4:
		var part := _masonry(w, 22, bands[i])
		img.blit_rect(part, Rect2i(0, 0, w, 22), Vector2i(0, i * 22))
	for x in w:
		var u := TAU * x / w
		var top := 80 + int(round(2.0 * sin(u * 4.0) + 1.5 * sin(u * 9.0 + 1.0)))
		img.set_pixel(x, top - 1, OUT)
		for y in range(top, h):
			img.set_pixel(x, y, LAVA[0] if y == top else (LAVA[1] if y < top + 3 else LAVA[2]))
	for n in 9:                                      # glowing cracks climb from the seam
		var x := 10 + n * 28 + _hash(n, 2, 9) % 9
		var tall := 16 + _hash(n, 4, 9) % 20
		for i in tall:
			x += [0, 1, 0, -1, 0, 0, 1, 1, 0, -1][_hash(i, n, 7) % 10]
			_put(img, x, 79 - i, EMBER_HI if i < 6 else (EMBER if i < tall - 6 else LAVA[4]))
	return img


## The back wall of a pit, one tile wide: `bands` from its mouth to the bottom.
func _shaft(bands: Array, fleck: Color, bricks: bool) -> Image:
	var img := _new(T, SHAFT_ROWS)
	var rows := SHAFT_ROWS / bands.size()
	for y in SHAFT_ROWS:
		var i := mini(y / rows, bands.size() - 1)
		for x in T:
			var c: Color = bands[i]
			# Two dithered rows soften each step to the next band.
			if i < bands.size() - 1 and y % rows >= rows - 2 and (x + y) % 2 == 0:
				c = bands[i + 1]
			if bricks and (y % 8 == 7 or (x + (y / 8 % 2) * 8) % 16 == 15):
				c = c.darkened(0.3)
			elif not bricks and _hash(x, y, 17) % 41 == 0 and i < 3:
				c = fleck
			img.set_pixel(x, y, c)
	return img


## The lava in the castle's pits (two frames of waves), drawn in front of Neon.
func _lava(phase: int) -> Image:
	var w := T
	var h := SHAFT_ROWS - LAVA_ROW
	var img := _new(w, h)
	for x in w:
		var crest := 2 + int(round(1.5 * sin(TAU * (x + phase * 8) / 16.0)))
		for y in range(crest, h):
			var d := y - crest + (1 if (x + y) % 2 == 0 else 0)
			var c: Color = LAVA[4]
			if y == crest:
				c = LAVA[0]
			elif d < 5:
				c = LAVA[1]
			elif d < 16:
				c = LAVA[2]
			elif d < 32:
				c = LAVA[3]
			img.set_pixel(x, y, c)
	for i in 6:
		var k := _hash(i, phase, 23)
		_put(img, k % w, 8 + (k >> 6) % 30, LAVA[0])
		_put(img, k % w + 1, 8 + (k >> 6) % 30, LAVA[1])
	return img


# ---------------------------------------------------------------- backdrops

func _build_street_backdrop() -> void:
	_add("cloud_0", _cloud(48, 18, [[10, 12, 6], [20, 9, 8], [31, 8, 7], [40, 12, 6]]))
	_add("cloud_1", _cloud(34, 14, [[8, 9, 5], [17, 7, 6], [26, 9, 5]]))
	_add("cloud_2", _cloud(64, 22, [[11, 15, 7], [23, 11, 9], [36, 9, 9], [47, 12, 8], [56, 16, 6]]))
	_add("hills_far", _hills(256, 100, [Color("7fcf9a"), Color("b4ecb8"), Color("63b888")],
			[[1.0, 20.0, 0.4], [3.0, 9.0, 1.9], [5.0, 4.0, 4.0]], 34, false))
	_add("hills_near", _hills(256, 40, [Color("2f9f6a"), Color("5fcf7a"), Color("238058")],
			[[2.0, 5.0, 1.0], [8.0, 6.0, 0.0]], 14, true))
	_add("town", _town())


func _cloud(w: int, h: int, bumps: Array) -> Image:
	var img := _new(w, h)
	for b in bumps:
		_disc(img, b[0], b[1], b[2], CLOUD[0])
	_box(img, 0, h - 3, w, 3, CLEAR)                 # a flat underside
	_bevel(img, CLOUD, 1, 2)
	return img


## A rolling skyline that repeats sideways. `waves` are [cycles, height,
## phase]; `bushy` adds round bumps like treetops.
func _hills(w: int, h: int, tones: Array, waves: Array, mid: int, bushy: bool) -> Image:
	var img := _new(w, h)
	for x in w:
		var y := float(mid)
		for wave in waves:
			var s := sin(TAU * x / w * wave[0] + wave[2])
			y -= wave[1] * (absf(s) if bushy and wave[0] > 4.0 else s)
		var top := clampi(int(round(y)), 1, h - 2)
		_box(img, x, top, 1, h - top, tones[0])
		_box(img, x, top, 1, 2, tones[1])
		for i in 3:                                  # a few darker strokes
			var k := _hash(x, i, 31)
			if k % 9 == 0:
				_box(img, x, top + 5 + (k >> 4) % (h - top), 1, 2, tones[2])
	return img


## The town behind the street: a row of houses with gables, flat roofs,
## chimneys and TV aerials. Repeats sideways; the same town every time.
func _town() -> Image:
	var w := 384
	var h := 110
	var img := _new(w, h)
	var walls := [[Color("f2e2c4"), Color("d8c4a0")], [Color("f2c4a0"), Color("d8a080")],
			[Color("c4d4f0"), Color("a0b4d8")]]
	var roofs := [[Color("d96a4a"), Color("f09a78"), Color("a84a34")],
			[Color("6a80c0"), Color("94a8e0"), Color("4a5c98")],
			[Color("b05a8a"), Color("d488b0"), Color("84406a")]]
	var glass := [Color("5a78b8"), Color("a8c8f0")]
	var mast := Color("3a4a78")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4207
	var x := 0
	while x < w:
		var bw := 24 + 4 * rng.randi_range(0, 4)
		if x + bw > w - 24:
			bw = w - x
		var bh := 40 + 4 * rng.randi_range(0, 8)
		var wall: Array = walls[rng.randi_range(0, 2)]
		var roof: Array = roofs[rng.randi_range(0, 2)]
		var y0 := h - bh
		_box(img, x, y0, bw, bh, wall[0])
		_box(img, x + bw - 3, y0, 3, bh, wall[1])
		var roof_top := y0 - 3
		if rng.randi_range(0, 1) == 0:               # a gable
			var k := 0
			while bw - 4 * k > 0:
				_box(img, x + 2 * k - 1, y0 - 1 - k, bw - 4 * k + 2, 1, roof[0] if k > 0 else roof[2])
				k += 1
			_box(img, x + 2 * k - 3, y0 - k, 4, 1, roof[1])
			roof_top = y0 - k
		else:                                        # a flat roof with a parapet
			_box(img, x - 1, y0 - 3, bw + 2, 3, roof[0])
			_box(img, x - 1, y0 - 3, bw + 2, 1, roof[1])
			_box(img, x + 3, y0 - 8, 6, 5, roof[2])
		var wy := y0 + 6
		while wy < h - 16:
			var wx := x + 4
			while wx < x + bw - 7:
				_box(img, wx, wy, 4, 5, glass[0])
				_box(img, wx, wy, 2, 2, glass[1])
				wx += 8
			wy += 11
		if rng.randi_range(0, 2) > 0:                # a TV aerial
			var ax := x + (bw >> 1) + rng.randi_range(-3, 3)
			var tall := rng.randi_range(10, 16)
			_box(img, ax, roof_top - tall, 1, tall, mast)
			for k in 3:
				_box(img, ax - 4 + k, roof_top - tall + 1 + k * 3, 9 - 2 * k, 1, mast)
		else:                                        # or a chimney
			_box(img, x + bw - 9, roof_top - 4, 4, 8, roof[2])
			_box(img, x + bw - 10, roof_top - 5, 6, 1, mast)
		x += bw
	return img


func _build_castle_backdrop() -> void:
	_add("wall", _castle_wall())
	_add("window", _window())
	for n in [4, 7, 10]:
		_add("chain_%d" % n, _chain(n))


## The castle's back wall: big dim blocks, a few of them a shade off.
func _castle_wall() -> Image:
	var img := _new(128, 120)
	var shades := [Color("2e2850"), Color("29234a"), Color("342e5a")]
	for y in 120:
		var course := y / 12
		for x in 128:
			var xs := (x + (course % 2) * 16) % 128
			var c: Color = shades[_hash(xs / 32, course, 5) % 5 % 3]
			if y % 12 == 11 or xs % 32 == 31:
				c = Color("1a1532")
			elif y % 12 == 0 or xs % 32 == 0:
				c = Color("3d3668")
			img.set_pixel(x, y, c)
	return img


## An arched, barred window with the ember light of the castle behind it.
func _window() -> Image:
	var img := _new(28, 46)
	var glow := [Color("5a1a3a"), Color("8a2432"), Color("c2401e"), Color("ff7a1a"), Color("ffb04a")]
	for y in 44:
		for x in 28:
			var d := Vector2(x + 0.5 - 14.0, minf(y + 0.5 - 14.0, 0.0)).length()
			if absf(x + 0.5 - 14.0) > 14.0 or d > 14.0:
				continue
			var inner := maxf(d, absf(x + 0.5 - 14.0))
			var c: Color = glow[clampi((y - 4) / 8, 0, 4)]
			if inner > 13.0 or y == 43:
				c = Color("120e22")
			elif inner > 10.0 or y > 40:
				c = Color("5a5288") if x < 14 else Color("463e70")
			elif x % 6 == 1 or y == 24:
				c = Color("120e22")
			elif x % 6 == 2 or y == 25:
				c = Color("3a2a4a")
			img.set_pixel(x, y, c)
	_box(img, 0, 43, 28, 3, Color("5a5288"))        # the sill
	_box(img, 0, 45, 28, 1, Color("120e22"))
	return img


## A hanging chain of `links` rings with an iron weight at its end.
func _chain(links: int) -> Image:
	var img := _new(10, links * 12 + 12)
	var pal := {"l": IRON[1], "i": IRON[0], "d": IRON[2]}
	var ring := _sprite(CHAIN_RING, Vector2i(8, 7), pal, "", CLEAR)
	for k in links:
		_stamp(img, ring, Vector2i(1, k * 12))
		_box(img, 4, k * 12 + 5, 1, 9, IRON[1])
		_box(img, 5, k * 12 + 5, 1, 9, IRON[2])
	_box(img, 2, links * 12 + 2, 6, 7, IRON[0])
	_box(img, 2, links * 12 + 2, 6, 1, IRON[1])
	_box(img, 7, links * 12 + 2, 1, 7, IRON[2])
	_outline(img, Color("120e22"))
	return img


# ------------------------------------------------------------------ effects

## The cabinet's little moments, three frames each: "dust_0..2" (two puffs
## kicked out to the sides of Neon's feet, spreading and thinning),
## "burst_stomp_0..2" and "burst_fire_0..2" (a star of rays flying out from a
## walker's centre) and "score_100" (the points it was worth, in chunky digits).
func _build_effects() -> void:
	for f in EFFECT_FRAMES:
		_add("dust_%d" % f, _dust(f))
		for kind in BURST_TONES:
			_add("burst_%s_%d" % [kind, f], _burst(f, BURST_TONES[kind]))
	_add("score_100", _sprite(SCORE_100, Vector2i(13, 7), {"w": WHITE}, "", OUT))


func _dust(frame: int) -> Image:
	var img := _new(DUST_ART.x, DUST_ART.y)
	var spread: float = 3.0 + 2.5 * frame
	var r: float = [1.6, 2.4, 1.8][frame]
	for side in [-1.0, 1.0]:
		_disc(img, DUST_ART.x * 0.5 + side * spread, 5.0 - 0.5 * frame, r, CLOUD[0])
		if frame > 0:                       # a smaller puff trailing each one
			_disc(img, DUST_ART.x * 0.5 + side * (spread - 2.5), 5.5 - frame, r * 0.6, CLOUD[0])
	_bevel(img, CLOUD)
	_outline(img, CLOUD[2])
	return img


## Eight rays out of the centre: a bright core with short rays, then long
## rays with hot tips, then only the tips, scattered furthest.
func _burst(frame: int, tones: Array) -> Image:
	var img := _new(BURST_ART.x, BURST_ART.y)
	var c := Vector2i(BURST_ART.x / 2, BURST_ART.y / 2)
	var reach: Array = [[2, 3], [3, 5], [6, 6]][frame]     ## axial rays: from, to
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var diag: bool = d.x != 0 and d.y != 0
		var from: int = reach[0] - (1 if diag and frame < 2 else 0) - (2 if diag and frame == 2 else 0)
		var to: int = reach[1] - (2 if diag else 0)
		for k in range(from, to + 1):
			_put(img, c.x + d.x * k, c.y + d.y * k, tones[2] if k == to else tones[1])
	if frame == 0:
		for d in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			_put(img, c.x + d.x, c.y + d.y, tones[0])
	elif frame == 1:
		_put(img, c.x, c.y, tones[0])
	_outline(img, OUT)
	return img
