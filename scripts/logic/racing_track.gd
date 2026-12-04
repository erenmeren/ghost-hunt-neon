extends RefCounted
## Machine 3's circuit, "Town Circuit": one closed road through a small town,
## seen from straight above. Data only - where the road runs, how wide it is,
## where the start line, the checkpoint gates, the shortcut and the hazard props
## are. No cars, no laps, no rules: the race reads this, the art paints it
## (scripts/game/racing_art.gd).
##
## Coordinates. The circuit is designed on a grid of 128 x 88 tiles; one tile
## is TILE = 32 world pixels, so the world is WORLD_SIZE = 4096 x 2816 pixels.
## World pixels are screen pixels (the 1280 x 720 screen shows 40 x 22.5 tiles
## of it, as in machine 2), x grows to the right and y grows down. Everything
## this file hands out is in world pixels; only the constants that end in
## _TILE / _TILES are in tiles.
##
## Direction. The road is driven clockwise on the screen. A heading is a unit
## vector; "right" of a heading (x, y) is (-y, x), so a positive side offset is
## the inside of a clockwise bend.
##
## The road. `centerline()` is the middle of the asphalt as a closed loop of
## points SAMPLE_STEP apart (it closes from the last point back to the first)
## and starts on the start line, so "distance" - pixels driven along the middle
## since the line - is index * step. The asphalt is ROAD_WIDTH wide; a curb of
## CURB_WIDTH lies outside it on both sides and can be driven on. The loop
## never crosses or touches itself: its nearest two stretches are 768 apart.
##
## The shortcut. A dirt lane SHORTCUT_WIDTH wide between two fences. Where the
## road turns right into the hump of the south side the lane goes straight on,
## bends through the back gardens and meets the road again where it comes back
## down. It saves about 1000 pixels of a lap of about 10430. No checkpoint gate
## stands on the stretch it skips, so both ways round pass every gate in order.

const TILE := 32.0
const SIZE_TILES := Vector2i(128, 88)
const WORLD_SIZE := Vector2(4096.0, 2816.0)

const ROAD_WIDTH := 160.0           ## the asphalt, edge to edge
const ROAD_HALF := ROAD_WIDTH * 0.5
const CURB_WIDTH := 12.0            ## the striped curb outside each edge
const SHORTCUT_WIDTH := 72.0        ## the dirt lane, fence to fence
const SAMPLE_STEP := 16.0           ## about this far between two points of a path

## The start/finish line crosses the top straight here, heading east.
const START_TILE := Vector2(40, 14)
## The bends after the start line, clockwise: [corner in tiles, radius of the
## middle of the road in tiles]. The road runs straight from one to the next
## and rounds each corner with that radius.
const CORNERS := [
	[Vector2(72, 14), 10.0],        # the end of the main straight: a kink to the south-east
	[Vector2(92, 36), 10.0],        # and back to the east
	[Vector2(114, 36), 7.0],        # east end: down the right side
	[Vector2(114, 74), 7.0],        # south-east: onto the bottom straight, heading west
	[Vector2(64, 74), 6.0],         # the hump: up ... (the shortcut goes straight on here)
	[Vector2(64, 52), 6.0],         # ... over ...
	[Vector2(40, 52), 6.0],         # ... and down again
	[Vector2(40, 74), 6.0],         # (the shortcut is back) west again
	[Vector2(12, 74), 7.0],         # south-west: up the left side
	[Vector2(12, 30), 8.0],         # the sweeper back ...
	[Vector2(26, 14), 8.0],         # ... onto the main straight
]

## Places on the grid behind the start line: how far back the first one is,
## the gap between two rows and how far each stands off the middle.
const GRID_SLOTS := 4
const GRID_FIRST := 56.0
const GRID_ROW := 72.0
const GRID_SIDE := 34.0

## The checkpoint gates in driving order, as points on the middle of the road
## (tiles). The start line is not one of them.
const CHECKPOINT_TILES := [
	Vector2(82, 25),                # the kink
	Vector2(114, 55),               # the right side
	Vector2(88, 74),                # the bottom straight, before the hump and the shortcut
	Vector2(26, 74),                # after both have met again
	Vector2(12, 52),                # the left side
]

## The middle of the shortcut lane, entry to exit: [point in tiles, radius].
## Its two ends lie on the middle of the road.
const SHORTCUT_TILES := [
	[Vector2(70, 74), 0.0],
	[Vector2(60, 74), 4.0],
	[Vector2(56, 70), 4.0],
	[Vector2(48, 70), 4.0],
	[Vector2(44, 74), 4.0],
	[Vector2(34, 74), 0.0],
]

const HAZARD_MANHOLE := "manhole"   ## an open manhole, its lid beside it
const HAZARD_PUDDLE := "puddle"     ## standing water
const HAZARD_SPOOL := "spool"       ## a cable spool left on the road
## The hazard props: what, where (tiles) and how big (radius in world pixels).
## What touching one does is the race's business, not this file's.
const HAZARDS := [
	{"type": HAZARD_PUDDLE, "tile": Vector2(57.0, 15.2), "radius": 24.0},
	{"type": HAZARD_SPOOL, "tile": Vector2(84.0, 24.9), "radius": 18.0},
	{"type": HAZARD_MANHOLE, "tile": Vector2(104.0, 36.9), "radius": 14.0},
	{"type": HAZARD_PUDDLE, "tile": Vector2(113.0, 60.0), "radius": 24.0},
	{"type": HAZARD_SPOOL, "tile": Vector2(92.0, 72.7), "radius": 18.0},
	{"type": HAZARD_MANHOLE, "tile": Vector2(52.0, 51.0), "radius": 14.0},
	{"type": HAZARD_PUDDLE, "tile": Vector2(52.0, 70.0), "radius": 16.0},     # in the shortcut
	{"type": HAZARD_SPOOL, "tile": Vector2(13.2, 58.0), "radius": 18.0},
	{"type": HAZARD_MANHOLE, "tile": Vector2(11.2, 40.0), "radius": 14.0},
]

const SURFACE_ROAD := "road"
const SURFACE_CURB := "curb"
const SURFACE_SHORTCUT := "shortcut"
const SURFACE_OFF := "off"

static var _cache := {}             ## the paths, worked out once


# ------------------------------------------------------------------ the road

## The middle of the road: a closed loop of points in driving order, the first
## one on the start line, each `step()` from the next.
static func centerline() -> PackedVector2Array:
	if not _cache.has("center"):
		var corners: Array = [[START_TILE, 0.0]]
		corners.append_array(CORNERS)
		var raw := _rounded(corners, true)
		var total := _length(raw, true)
		# A multiple of four points, so the curb stripes meet at the line.
		var n := int(round(total / SAMPLE_STEP / 4.0)) * 4
		_cache["center"] = _resample(raw, true, n)
		_cache["length"] = _length(_cache["center"], true)
	return _cache["center"]


## The length of one lap along the middle of the road.
static func lap_length() -> float:
	centerline()
	return _cache["length"]


## The distance between two neighbouring points of the centerline.
static func step() -> float:
	return lap_length() / centerline().size()


## The point of the middle of the road `distance` pixels after the start line.
## Any distance works: it wraps around the lap.
static func point_at(distance: float) -> Vector2:
	var pts := centerline()
	var f := fposmod(distance, lap_length()) / step()
	var i := int(f) % pts.size()
	return pts[i].lerp(pts[(i + 1) % pts.size()], f - floorf(f))


## The way the road runs there, as a unit vector.
static func heading_at(distance: float) -> Vector2:
	var pts := centerline()
	var n := pts.size()
	var f := fposmod(distance, lap_length()) / step()
	var i := int(f) % n
	# Blend the two segments around the point, so the heading turns smoothly.
	var here := (pts[(i + 1) % n] - pts[i]).normalized()
	var next := (pts[(i + 2) % n] - pts[(i + 1) % n]).normalized()
	return here.lerp(next, f - floorf(f)).normalized()


## The right-hand side of a heading.
static func right_of(heading: Vector2) -> Vector2:
	return Vector2(-heading.y, heading.x)


## The centerline moved sideways by `offset` pixels (positive: to the right of
## the driving direction), point for point. `road_edge()` is the usual use.
static func offset_loop(offset: float) -> PackedVector2Array:
	return _offset(centerline(), true, offset)


## An edge of the asphalt as a closed loop: side 1 is the right-hand edge
## (the inside of the lap as a whole), side -1 the left-hand one.
static func road_edge(side: int) -> PackedVector2Array:
	var key := "edge_%d" % signi(side)
	if not _cache.has(key):
		_cache[key] = offset_loop(ROAD_HALF * signi(side))
	return _cache[key]


## Where a world point is against the road: `distance` along the lap of the
## nearest point of the middle, `offset` from it (negative left, positive
## right, in pixels) and that nearest `point`. Looks at every segment once.
static func nearest(pos: Vector2) -> Dictionary:
	var hit := _nearest_on(centerline(), true, pos)
	return {"distance": hit["along"], "offset": hit["offset"], "point": hit["point"]}


# ------------------------------------------------------------ start and gates

## The start/finish line: `pos` and `heading` on the middle of the road, its
## two ends `a` (left) and `b` (right) at the outside of the curbs.
static func start() -> Dictionary:
	return _gate(0.0)


## Where the cars stand before the start: [{pos, heading}], the front one
## first, in two staggered rows behind the line.
static func grid_slots() -> Array:
	var slots: Array = []
	for k in GRID_SLOTS:
		var d := -(GRID_FIRST + GRID_ROW * k)
		var heading := heading_at(d)
		var side := -GRID_SIDE if k % 2 == 0 else GRID_SIDE
		slots.append({"pos": point_at(d) + right_of(heading) * side, "heading": heading})
	return slots


## The checkpoint gates in driving order: [{index, distance, pos, heading, a, b}]
## - a gate is the line from `a` (left) to `b` (right) across road and curbs.
static func checkpoints() -> Array:
	if not _cache.has("gates"):
		var gates: Array = []
		for i in CHECKPOINT_TILES.size():
			var gate := _gate(nearest(CHECKPOINT_TILES[i] * TILE)["distance"])
			gate["index"] = i
			gates.append(gate)
		_cache["gates"] = gates
	return _cache["gates"]


static func _gate(distance: float) -> Dictionary:
	var pos := point_at(distance)
	var heading := heading_at(distance)
	var reach := right_of(heading) * (ROAD_HALF + CURB_WIDTH)
	return {"distance": fposmod(distance, lap_length()), "pos": pos, "heading": heading,
			"a": pos - reach, "b": pos + reach}


# --------------------------------------------------------------- the shortcut

## The middle of the dirt lane from its entry to its exit, points about
## SAMPLE_STEP apart (an open path: first and last point are its two ends).
static func shortcut() -> PackedVector2Array:
	if not _cache.has("lane"):
		var raw := _rounded(SHORTCUT_TILES, false)
		var n := int(ceil(_length(raw, false) / SAMPLE_STEP))
		_cache["lane"] = _resample(raw, false, n)
	return _cache["lane"]


static func shortcut_length() -> float:
	return _length(shortcut(), false)


## Where the lane leaves the road and where it comes back: each
## {pos, heading, distance} with `distance` along the lap.
static func shortcut_ends() -> Dictionary:
	var lane := shortcut()
	var last := lane.size() - 1
	return {
		"entry": {"pos": lane[0], "heading": (lane[1] - lane[0]).normalized(),
				"distance": nearest(lane[0])["distance"]},
		"exit": {"pos": lane[last], "heading": (lane[last] - lane[last - 1]).normalized(),
				"distance": nearest(lane[last])["distance"]},
	}


## A world point against the lane, as `nearest()`: `along` the lane from its
## entry, `offset` from its middle, the nearest `point`.
static func nearest_on_shortcut(pos: Vector2) -> Dictionary:
	return _nearest_on(shortcut(), false, pos)


# -------------------------------------------------------------------- hazards

## The hazard props in world pixels: [{type, pos, radius}].
static func hazards() -> Array:
	var out: Array = []
	for h in HAZARDS:
		out.append({"type": h["type"], "pos": h["tile"] * TILE, "radius": h["radius"]})
	return out


# ------------------------------------------------------------------- surfaces

## What lies under a world point: SURFACE_ROAD (asphalt), SURFACE_CURB,
## SURFACE_SHORTCUT (the dirt lane) or SURFACE_OFF (grass, gardens, houses).
static func surface_at(pos: Vector2) -> String:
	var off := absf(nearest(pos)["offset"])
	if off <= ROAD_HALF:
		return SURFACE_ROAD
	if off <= ROAD_HALF + CURB_WIDTH:
		return SURFACE_CURB
	if absf(nearest_on_shortcut(pos)["offset"]) <= SHORTCUT_WIDTH * 0.5:
		return SURFACE_SHORTCUT
	return SURFACE_OFF


# -------------------------------------------------------------- path geometry

## Straight runs between `corners` ([point in tiles, radius in tiles]) with
## every corner rounded, in world pixels and finely sampled.
static func _rounded(corners: Array, closed: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := corners.size()
	for i in n:
		var v: Vector2 = corners[i][0] * TILE
		var r: float = corners[i][1] * TILE
		if r <= 0.0 or (not closed and (i == 0 or i == n - 1)):
			out.append(v)
			continue
		var d_in: Vector2 = (v - corners[(i + n - 1) % n][0] * TILE).normalized()
		var d_out: Vector2 = (corners[(i + 1) % n][0] * TILE - v).normalized()
		var turn := d_in.angle_to(d_out)            # > 0: clockwise on the screen
		var reach := r * tan(absf(turn) * 0.5)
		var from := v - d_in * reach
		var center := from + right_of(d_in) * r * signf(turn)
		var steps := maxi(2, int(ceil(absf(turn) * r / 4.0)))
		for k in steps + 1:
			out.append(center + (from - center).rotated(turn * k / steps))
	return out


static func _length(pts: PackedVector2Array, closed: bool) -> float:
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	if closed:
		total += pts[pts.size() - 1].distance_to(pts[0])
	return total


## The same path as `n` equal steps: n points for a loop, n + 1 for an open path.
static func _resample(pts: PackedVector2Array, closed: bool, n: int) -> PackedVector2Array:
	var src := pts.duplicate()
	if closed:
		src.append(pts[0])
	var gap := _length(src, false) / n
	var out := PackedVector2Array([src[0]])
	var want := gap
	var walked := 0.0
	var count := n if closed else n + 1
	for i in range(1, src.size()):
		var seg := src[i - 1].distance_to(src[i])
		while out.size() < count and walked + seg >= want - 0.0001:
			out.append(src[i - 1].lerp(src[i], (want - walked) / seg if seg > 0.0 else 0.0))
			want += gap
		walked += seg
	if not closed:
		while out.size() < count:
			out.append(src[src.size() - 1])
		out[count - 1] = src[src.size() - 1]
	return out


## A path moved sideways (positive: to the right of its direction).
static func _offset(pts: PackedVector2Array, closed: bool, offset: float) -> PackedVector2Array:
	var n := pts.size()
	var out := PackedVector2Array()
	out.resize(n)
	for i in n:
		var before := pts[(i + n - 1) % n] if closed else pts[maxi(i - 1, 0)]
		var after := pts[(i + 1) % n] if closed else pts[mini(i + 1, n - 1)]
		out[i] = pts[i] + right_of((after - before).normalized()) * offset
	return out


static func _nearest_on(pts: PackedVector2Array, closed: bool, pos: Vector2) -> Dictionary:
	var n := pts.size()
	var best := INF
	var best_i := 0
	var best_t := 0.0
	for i in (n if closed else n - 1):
		var a := pts[i]
		var ab := pts[(i + 1) % n] - a
		var t := clampf((pos - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := pos.distance_squared_to(a + ab * t)
		if d < best:
			best = d
			best_i = i
			best_t = t
	var a := pts[best_i]
	var ab := pts[(best_i + 1) % n] - a
	var point := a + ab * best_t
	var side := signf(ab.cross(pos - a))
	var along := 0.0
	if closed:
		along = (best_i + best_t) * step()
	else:
		for i in best_i:
			along += pts[i].distance_to(pts[i + 1])
		along += ab.length() * best_t
	return {"along": along, "offset": sqrt(best) * side, "point": point}
