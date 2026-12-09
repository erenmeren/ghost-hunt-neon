extends RefCounted
## Machine 3's race: Neon against a field of seven AI cars over the Town
## Circuit (racing_track.gd). Eight cars - Neon in cyan, Pac-Man and six plug
## cars - start on the grid and drive three valid laps; the first car of the
## eight to finish ends the race. Neon wins only if that car is his. No combat,
## no lives: just driving.
##
## The rules of a valid lap: every checkpoint gate must be crossed in order,
## each one forwards (a gate crossed backwards or out of turn counts for
## nothing), and then the start/finish line forwards again. A car that cuts
## across the course waits at the gate it skipped; crossing the finish twice
## in a row awards one lap, not two. The same rules hold for all eight cars.
##
## Driving is arcade physics: throttle along the car's nose, brakes that turn
## into reverse once nearly stopped, steering with authority that grows with
## speed. A car has inertia: turning the nose does not turn its way at once,
## it slides until the tyres catch it - and grip fades off the asphalt: curb,
## dirt and grass all hold less and allow less speed. Touching a hazard prop
## slows the car for a moment; it never damages anything. Cars do not touch
## each other. Everything is pure numbers: `step(dt)` moves the race on,
## whoever calls it (the machine scene, or a test with a fixed time step).
##
## The shortcut is closed. The designed dirt lane of the track is fenced off:
## no car can drive into it, no AI ever aims for it and nothing keeps a record
## of it. So are the hump's gardens, the grass all round the outside of the
## hump the lane cuts across (see _in_gardens): without them closed, a car
## could skirt the lane's fences on the grass and still beat the road over
## the hump. Every car drives the regular course.
##
## The AI field. Each AI car is dealt one of seven difficulty ranks, MEDIUM up
## to HARD (RANKS). A rank is how the car races, not a label: it sets the car's
## top speed, so a higher rank pulls away from a lower one lap by lap. Pac-Man
## is always HARD; the six plug cars get the six ranks below it, shuffled
## afresh for every new race (or by a seeded RandomNumberGenerator handed in,
## so a test can race the same deal again).
##
## With `demo` the player car drives itself with the same AI as the field, so
## nobody has to be at the keys. The AI aims at a point down its line and
## steers there, moving over for the hazard props it can see coming. It only
## ever presses the same four keys a human has: nothing is moved by hand, and
## its laps are counted by the same gates.

const Track = preload("res://scripts/logic/racing_track.gd")

const LAPS := 3                     ## laps to win
const RACERS := 8                   ## cars in the race: Neon and seven AI rivals
const PLAYER := 0                   ## car index: Neon, the player
const PACMAN := 1                   ## car index: Pac-Man, always the HARD rank
const RIVAL := PACMAN               ## the rival: Neon's arch-rival, Pac-Man

## The start cheat: while the race clock is under this only Pac-Man drives;
## every other car - Neon's included, human or demo AI - gets no input at all
## and waits on its grid slot. Judged with the time at the start of each step.
const START_DELAY := 3.0            ## seconds of Pac-Man's early start

## Who races, car by car in grid order: `id`, the `name` the logs and the
## standings board print and the `variant` racing_art.gd paints the car as.
## Every car has a look of its own: Neon's white car with his cyan, Pac-Man's
## yellow one (the only "pacman" car) and one colour for each plug car.
const ROSTER := [
	{"id": "neon", "name": "NEON", "variant": "neon"},
	{"id": "pacman", "name": "PAC-MAN", "variant": "pacman"},
	{"id": "plug_1", "name": "PLUG 1", "variant": "plug_violet"},
	{"id": "plug_2", "name": "PLUG 2", "variant": "plug_orange"},
	{"id": "plug_3", "name": "PLUG 3", "variant": "plug_red"},
	{"id": "plug_4", "name": "PLUG 4", "variant": "plug_green"},
	{"id": "plug_5", "name": "PLUG 5", "variant": "plug_pink"},
	{"id": "plug_6", "name": "PLUG 6", "variant": "plug_blue"},
]

const MAX_SPEED := 430.0            ## pixels a second on asphalt at full throttle
const ACCEL := 265.0                ## throttle acceleration (px/s^2)
const BRAKE := 540.0                ## braking deceleration (px/s^2)
const REVERSE_MAX := 150.0          ## how fast a car backs up
const REVERSE_CUTOFF := 26.0        ## below this forward speed, brake means reverse
const COAST := 115.0                ## rolling/engine drag while coasting (px/s^2)
const STEER_RATE := 2.3             ## radians a second at full steering authority
const STEER_FULL := 170.0           ## the speed that gives full steering authority
const GRIP_RATE := 9.0              ## how fast sideways sliding is gripped away
const OVERSPEED_DRAG := 1100.0      ## how hard a car too fast for its surface is slowed (px/s^2)

## What each surface does: `grip` scales how quickly slide is caught, `speed`
## caps how fast a car may go there. Asphalt first, then curb, dirt lane, grass.
## (The dirt lane is fenced off - see _fenced - so no car drives onto it; nor
## onto the grass of the hump's gardens - see _in_gardens.)
const SURFACES := {
	Track.SURFACE_ROAD: {"grip": 1.0, "speed": 1.0},
	Track.SURFACE_CURB: {"grip": 0.75, "speed": 0.88},
	Track.SURFACE_SHORTCUT: {"grip": 0.62, "speed": 0.84},
	Track.SURFACE_OFF: {"grip": 0.38, "speed": 0.55},
}

const CAR_RADIUS := 16.0            ## a car's body, for touching hazards
const HAZARD_SLOW_TIME := 1.1       ## how long a hit slows the car (seconds)
const HAZARD_SLOW_CAP := 0.42       ## speed cap while slowed (share of normal)
const HAZARD_HIT_SCALE := 0.4       ## the jolt: share of speed kept on contact

## The AI's difficulty ranks, MEDIUM (RANK_MEDIUM) up to HARD (RANK_HARD).
## `cap` is a rank's top speed as a share of MAX_SPEED: two hundredths a
## rank, so a higher rank pulls away from a lower one lap by lap. Measured
## over three laps (AI driver, no start wait): HARD about 79 s, MEDIUM about
## 90 s, the AI at full pace about 73 s. Pac-Man is always HARD; with his
## START_DELAY head start only a fast, clean drive beats him.
const RANK_MEDIUM := 0
const RANK_HARD := 6
const RANKS := [
	{"name": "MEDIUM", "cap": 0.80},
	{"name": "MEDIUM+", "cap": 0.82},
	{"name": "FIRM", "cap": 0.84},
	{"name": "FIRM+", "cap": 0.86},
	{"name": "TOUGH", "cap": 0.88},
	{"name": "TOUGH+", "cap": 0.90},
	{"name": "HARD", "cap": 0.92},
]
const AI_LOOK := 150.0              ## how far down the road every AI driver aims
## Below this speed the AI keeps its foot down even when its aim is off: a car
## that is not moving cannot steer (a grid slot in the bend starts so).
const AI_CRAWL := 40.0
## Neon driving himself in the demo: full pace, well clear of HARD, so he wins
## the demo even waiting the START_DELAY seconds at the start like the field.
const DEMO_PLAYER_AI := {"cap": 1.0, "look": AI_LOOK}

## The AI and the hazard props: it moves over when one is this close ahead,
## stays over until it is this far behind, and leaves this much air beside it.
const AVOID_AHEAD := 340.0
const AVOID_BEHIND := 50.0
const AVOID_MARGIN := 14.0

## The hump of the south side, as Track.CORNERS lays it out: its first bend
## turns the road up off the bottom straight (where the dirt lane goes straight
## on), its last brings it back down onto it (where the lane comes back). The
## hump's gardens (see _in_gardens) run between the two.
const HUMP_FIRST_BEND := 4          ## Track.CORNERS: "the hump: up ..."
const HUMP_LAST_BEND := 7           ## Track.CORNERS: "(the shortcut is back) west again"

const OUTCOME_PLAYING := "playing"
const OUTCOME_PLAYER_WON := "player_won"
const OUTCOME_RIVAL_WON := "rival_won"      ## an AI car finished first: Neon lost

## Track geometry this race reads over and over, measured once: prefix lengths
## along the centerline (so a nearest-point lookup knows how far around it is),
## the gates in crossing order, the box round the fenced-off dirt lane and the
## stretch of the lap the hump's gardens lie beside.
static var _cum := PackedFloat64Array()     ## distance to each centerline point
static var _gate_order: Array = []          ## checkpoints, then start/finish
static var _lane_box := Rect2()             ## the dirt lane and its fences
static var _hump_from := 0.0                ## the lap's distance where the hump's road begins ...
static var _hump_to := 0.0                  ## ... and where it ends (see _in_gardens)
static var _road_marks: Array = []          ## hazards on the road: [{distance, side}]
static var _dealer: RandomNumberGenerator   ## deals the ranks of unseeded races

var cars: Array = []                ## Neon's car, Pac-Man's, then the six plug cars
var time := 0.0                     ## seconds since the start
var outcome := OUTCOME_PLAYING      ## who has won (see OUTCOME_*)
var winner := -1                    ## the car that finished first, -1 while racing
var demo := false                   ## true: the player car drives itself

var _player_input := {}             ## what set_player_input last said
var _hazard_props: Array = []       ## Track.hazards(), measured once


## A race on the Town Circuit. `demo` lets the player car drive itself. `rng`
## deals the AI ranks; without one every race is dealt afresh at random.
func _init(demo := false, rng: RandomNumberGenerator = null) -> void:
	_ensure_world()
	self.demo = demo
	var slots := grid_slots()
	var ranks := deal_ranks(rng if rng != null else _fresh_dealer())
	cars.append(_car(slots[PLAYER], ROSTER[PLAYER], DEMO_PLAYER_AI if demo else {}, -1))
	for i in range(1, RACERS):
		var rank: int = ranks[i - 1]
		cars.append(_car(slots[i], ROSTER[i], {"cap": RANKS[rank]["cap"], "look": AI_LOOK}, rank))
	_hazard_props = Track.hazards()


## Measure the track's shared data once per program run, not per race.
static func _ensure_world() -> void:
	if not _cum.is_empty():
		return
	var cl := Track.centerline()
	_cum.resize(cl.size())
	var total := 0.0
	for i in cl.size():
		_cum[i] = total
		total += cl[i].distance_to(cl[(i + 1) % cl.size()])
	_gate_order = Track.checkpoints().duplicate()
	_gate_order.append(Track.start())
	var lane := Track.shortcut()
	_lane_box = Rect2(lane[0], Vector2.ZERO)
	for p in lane:
		_lane_box = _lane_box.expand(p)
	_lane_box = _lane_box.grow(Track.SHORTCUT_WIDTH)
	_hump_from = Track.nearest(_bend_end(HUMP_FIRST_BEND, -1))["distance"]
	_hump_to = Track.nearest(_bend_end(HUMP_LAST_BEND, 1))["distance"]
	# Where the AI passes each hazard on the road: clear of it, on the side of
	# the middle, never further out than the asphalt. (The puddle in the closed
	# dirt lane is nowhere near the course.)
	_road_marks = []
	for h in Track.hazards():
		var on_road := Track.nearest(h["pos"])
		if absf(on_road["offset"]) > Track.ROAD_HALF + Track.CURB_WIDTH:
			continue
		var clear: float = h["radius"] + CAR_RADIUS + AVOID_MARGIN
		var away := -1.0 if on_road["offset"] >= 0.0 else 1.0
		var limit := Track.ROAD_HALF - CAR_RADIUS
		_road_marks.append({"distance": on_road["distance"],
				"side": clampf(on_road["offset"] + away * clear, -limit, limit)})


## Where the eight cars stand before the start: [{pos, heading}], Neon's slot
## first. The track's own grid (two staggered files behind the line) carried
## on to eight places: the front four are the boxes the track paints.
static func grid_slots() -> Array:
	var slots: Array = []
	for k in RACERS:
		var d := -(Track.GRID_FIRST + Track.GRID_ROW * k)
		var heading := Track.heading_at(d)
		var side := -Track.GRID_SIDE if k % 2 == 0 else Track.GRID_SIDE
		slots.append({"pos": Track.point_at(d) + Track.right_of(heading) * side, "heading": heading})
	return slots


## The ranks of the seven AI cars, in car order: Pac-Man's first, always
## RANK_HARD, then the six plug cars' - each of the six ranks below HARD once,
## shuffled with `rng` (Fisher-Yates).
static func deal_ranks(rng: RandomNumberGenerator) -> Array:
	var lower: Array = range(RANK_MEDIUM, RANK_HARD)
	for i in range(lower.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var keep = lower[i]
		lower[i] = lower[j]
		lower[j] = keep
	var ranks: Array = [RANK_HARD]
	ranks.append_array(lower)
	return ranks


## The dealer of races that were not handed one: seeded at random once per
## program run, so each new race draws a new deal from it.
static func _fresh_dealer() -> RandomNumberGenerator:
	if _dealer == null:
		_dealer = RandomNumberGenerator.new()
		_dealer.randomize()
	return _dealer


## One car on the grid at `slot`: `who` from ROSTER, driven by AI from
## `params` ({}: a human's) at AI `rank` (-1: none).
static func _car(slot: Dictionary, who: Dictionary, params: Dictionary, rank: int) -> Dictionary:
	return {
		"pos": slot["pos"], "heading": slot["heading"], "vel": Vector2.ZERO,
		"id": who["id"], "name": who["name"], "variant": who["variant"],
		"rank": rank,                   ## index into RANKS, -1 for Neon's car
		"lap": 0,                       ## valid laps completed
		"next_gate": 0,                 ## the gate it must cross next (gates() index)
		"slow_timer": 0.0,              ## > 0: a hazard just slowed it
		"on_hazard": false,             ## true while touching one
		"on_road": true,                ## false once fully off the asphalt and curb
		"surface": Track.SURFACE_ROAD,  ## what was under it at its last step
		"cap": float(params.get("cap", 1.0)),
		"ai": params.duplicate(),       ## {} for the human's car
		"seg_hint": 0,                  ## last centerline segment found nearby
		"near_pos": Vector2.INF,        ## where "near" was last measured ...
		"near": {},                     ## ... the centerline against that point
	}


## What a human presses: {throttle, brake, left, right}, all bools.
func set_player_input(input: Dictionary) -> void:
	_player_input = input


## Move the race on by `dt` seconds. Until START_DELAY only Pac-Man drives;
## the rest of the field waits on its grid slot (see start_phase()). The first
## car to complete its third lap ends the race - if more than one does in the
## same tick, Neon's car comes first, then the others in car order. Once it is
## over nothing moves.
func step(dt: float) -> void:
	if outcome != OUTCOME_PLAYING:
		return
	var started := time >= START_DELAY      ## judged with the time at this step's start
	time += dt
	for i in cars.size():
		var car: Dictionary = cars[i]
		var input := {}                     ## waiting: no throttle, brake or steering
		if started or i == PACMAN:
			input = _player_input if i == PLAYER and not demo else ai_input(car, car["ai"])
		_step_car(car, dt, input)
	for i in cars.size():
		if cars[i]["lap"] >= LAPS:
			winner = i
			outcome = OUTCOME_PLAYER_WON if i == PLAYER else OUTCOME_RIVAL_WON
			return


## What the screen shows at the start (see machine_3.gd): `countdown` is the
## whole seconds left until the field may go (3, 2, 1; 0 once away), `go` is
## true for the first second of the race, and `cheat` while Pac-Man's early
## start is still worth pointing out.
func start_phase() -> Dictionary:
	return {
		"countdown": ceili(START_DELAY - time) if time < START_DELAY else 0,
		"go": time >= START_DELAY and time < START_DELAY + 1.0,
		"cheat": time < START_DELAY + 2.0,
	}


# ------------------------------------------------------------------ physics

## One car for `dt` with `input`: steering that needs speed to bite, throttle
## and brakes along its nose, grip that depends on the surface under it, then
## the fences of the closed lane and of the hump's gardens, hazards and gates.
func _step_car(car: Dictionary, dt: float, input: Dictionary) -> void:
	var near := _near(car)
	var surf := _surface(car, near)
	car["surface"] = surf
	car["on_road"] = surf == Track.SURFACE_ROAD or surf == Track.SURFACE_CURB
	var s: Dictionary = SURFACES[surf]

	# The nose turns first. The car's way does not turn with it at once: what
	# was all forwards is now partly sideways, and only grip takes that away.
	var steer := (1.0 if input.get("right", false) else 0.0) \
			- (1.0 if input.get("left", false) else 0.0)
	var authority := clampf(car["vel"].dot(car["heading"]) / STEER_FULL, -1.0, 1.0)
	car["heading"] = car["heading"].rotated(steer * STEER_RATE * dt * authority)
	var forward: float = car["vel"].dot(car["heading"])
	var lateral: Vector2 = car["vel"] - car["heading"] * forward

	if input.get("throttle", false):
		forward += ACCEL * dt
	elif input.get("brake", false):
		if forward > REVERSE_CUTOFF:
			forward -= BRAKE * dt
		else:
			forward = maxf(forward - ACCEL * 0.5 * dt, -REVERSE_MAX)
	else:
		forward = move_toward(forward, 0.0, COAST * dt)

	var top: float = MAX_SPEED * float(s["speed"]) * car["cap"]
	if car["slow_timer"] > 0.0:         ## a hazard's after-effect
		car["slow_timer"] -= dt
		top *= HAZARD_SLOW_CAP
	if forward > top:                   ## too fast for what is under it: bleed it off
		forward = maxf(top, forward - OVERSPEED_DRAG * dt)
	forward = maxf(forward, -REVERSE_MAX)

	lateral *= clampf(1.0 - GRIP_RATE * float(s["grip"]) * dt, 0.0, 1.0)
	car["vel"] = car["heading"] * forward + lateral
	var from: Vector2 = car["pos"]
	var to: Vector2 = (from + car["vel"] * dt).clamp(Vector2(8.0, 8.0),
			Track.WORLD_SIZE - Vector2(8.0, 8.0))
	var near_to := _nearest_hinted(to, int(near["index"]))
	if (surf != Track.SURFACE_SHORTCUT and _fenced(to, near_to)) \
			or (_in_gardens(to, near_to) and not _in_gardens(from, near)):
		to = from                       ## the closed lane's fence, or the gardens': no way in
		near_to = near
		car["vel"] = Vector2.ZERO
	car["pos"] = to
	car["near_pos"] = to
	car["near"] = near_to
	car["seg_hint"] = int(near_to["index"])

	_hazards(car)
	_gates(car, from, to)


## The centerline against a car where it stands now (see _nearest_hinted),
## measured once per position: the AI, the physics and the standings all ask.
static func _near(car: Dictionary) -> Dictionary:
	if car["near_pos"] != car["pos"]:
		car["near"] = _nearest_hinted(car["pos"], int(car["seg_hint"]))
		car["near_pos"] = car["pos"]
		car["seg_hint"] = int(car["near"]["index"])
	return car["near"]


## What lies under a car: the same answer Track.surface_at gives, reusing the
## nearest-point lookup the physics already did (only fully off the road does
## it check the dirt lane's distance too).
static func _surface(car: Dictionary, near: Dictionary) -> String:
	var off := absf(near["offset"])
	if off <= Track.ROAD_HALF:
		return Track.SURFACE_ROAD
	if off <= Track.ROAD_HALF + Track.CURB_WIDTH:
		return Track.SURFACE_CURB
	if _lane_box.has_point(car["pos"]) \
			and absf(Track.nearest_on_shortcut(car["pos"])["offset"]) <= Track.SHORTCUT_WIDTH * 0.5:
		return Track.SURFACE_SHORTCUT
	return Track.SURFACE_OFF


## Is `pos` (with `near`, its centerline lookup) inside the closed dirt lane?
## The lane is fenced off from the road and the grass alike: a car may not
## drive into it. (Only a car put inside by hand is ever on it, and that one
## may drive out.)
static func _fenced(pos: Vector2, near: Dictionary) -> bool:
	if absf(near["offset"]) <= Track.ROAD_HALF + Track.CURB_WIDTH or not _lane_box.has_point(pos):
		return false
	return absf(Track.nearest_on_shortcut(pos)["offset"]) <= Track.SHORTCUT_WIDTH * 0.5


## Is `pos` (with `near`, its centerline lookup) in the hump's gardens? They
## are closed like the dirt lane: a car may not drive into them. (Only a car
## put inside by hand is ever in them, and that one may drive out.) The art
## fences them along this very line (racing_art.gd, closure_line).
##
## The gardens are the grass on the outer side of the hump, worked out from
## the track itself: every point beyond the curb on the left of the road (the
## hump's outside - the lap's inside is on the right) whose nearest bit of
## road lies between the start of the hump's first bend and the end of its
## last (_hump_from, _hump_to: the very points where the dirt lane leaves the
## road and comes back). "Beyond the curb" is measured as Track.surface_at
## does, by true distance from the middle of the road, so the gardens begin
## exactly where the track's grass does. That takes in:
##  - the pocket the hump wraps round, with the fenced lane across it: the
##    grass beside the lane there was the cut, quicker than the road. It is
##    north of the bottom straight's line - the straight's right - but the
##    straight does not run there: the pocket's nearest road is always the
##    hump's own (up, over, down), and the pocket lies on that road's left;
##  - and south of the hump's mouth, the land between the two lines straight
##    down from those bend ends (beyond them the bottom straight is nearer)
##    out to the edge of the world: closing the pocket alone would leave a
##    line just beyond the straight's curb about as quick as the road.
## With both closed no grass line leads past the hump; the only other way
## round, through the lap's inside, is longer than the hump road itself.
## The asphalt and both curbs of the hump stay open, and nothing else on the
## lap changes. The barrier holds every car alike, at the keys or driven by
## the AI; the AI itself never steers for the gardens - it drives the road.
static func _in_gardens(pos: Vector2, near: Dictionary) -> bool:
	var d: float = near["distance"]
	return d > _hump_from and d < _hump_to and near["offset"] < 0.0 \
			and pos.distance_to(near["point"]) > Track.ROAD_HALF + Track.CURB_WIDTH


## Where bend `i` of Track.CORNERS begins (`side` -1: the road leaves the
## straight before it) or ends (1: it is straight again), on the middle of the
## road. Track rounds a corner with an arc that meets each straight its radius
## times tan(half the turn) from the corner point; this is that same point.
static func _bend_end(i: int, side: int) -> Vector2:
	var at: Vector2 = Track.CORNERS[i][0] * Track.TILE
	var d_in: Vector2 = (at - Track.CORNERS[i - 1][0] * Track.TILE).normalized()
	var d_out: Vector2 = (Track.CORNERS[i + 1][0] * Track.TILE - at).normalized()
	var reach: float = Track.CORNERS[i][1] * Track.TILE * tan(absf(d_in.angle_to(d_out)) * 0.5)
	return at - d_in * reach if side < 0 else at + d_out * reach


## Hazard props: the first touch of one jolts the car and caps its speed for a
## moment; nothing happens again until it has left and come back.
func _hazards(car: Dictionary) -> void:
	var touching := false
	for h in _hazard_props:
		if car["pos"].distance_to(h["pos"]) <= h["radius"] + CAR_RADIUS:
			touching = true
			break
	if touching and not car["on_hazard"]:
		car["vel"] *= HAZARD_HIT_SCALE
		car["slow_timer"] = HAZARD_SLOW_TIME
	car["on_hazard"] = touching


# ------------------------------------------------------------- gates & laps

## The gates in crossing order: the five checkpoints, then the start/finish.
static func gates() -> Array:
	_ensure_world()
	return _gate_order


## A car may only advance by crossing the one gate it is expected at, forwards.
func _gates(car: Dictionary, from: Vector2, to: Vector2) -> void:
	if outcome != OUTCOME_PLAYING or car["lap"] >= LAPS:
		return
	var gate: Dictionary = gates()[car["next_gate"]]
	if not crossed(from, to, gate):
		return
	car["next_gate"] += 1
	if car["next_gate"] == gates().size():   ## the finish, after every checkpoint
		car["next_gate"] = 0
		car["lap"] += 1


## Did the step from `from` to `to` cross gate `gate` in its driving direction?
static func crossed(from: Vector2, to: Vector2, gate: Dictionary) -> bool:
	var move := to - from
	if move.dot(gate["heading"]) <= 0.0:      ## backwards (or standing still)
		return false
	return _segments_cross(from, to, gate["a"], gate["b"])


## Do the two segments meet?
static func _segments_cross(a1: Vector2, a2: Vector2, b1: Vector2, b2: Vector2) -> bool:
	var r := a2 - a1
	var s := b2 - b1
	var den := r.cross(s)
	if absf(den) < 0.000001:                  ## parallel (or degenerate)
		return false
	var t := (b1 - a1).cross(s) / den
	var u := (b1 - a1).cross(r) / den
	return t >= 0.0 and t <= 1.0 and u >= 0.0 and u <= 1.0


# ------------------------------------------------------------------ standing

## How far along the race a car is, as one comparable number: whole laps, then
## checkpoints crossed this lap, then how little road is left to the next gate.
func progress(car: Dictionary) -> float:
	var gates_done := mini(car["next_gate"], Track.checkpoints().size())
	return car["lap"] * 10000000.0 + gates_done * 1000000.0 - _to_next_gate(car)


## The road a car still has to cover before its next expected gate.
func _to_next_gate(car: Dictionary) -> float:
	var gate: Dictionary = gates()[car["next_gate"]]
	return fposmod(gate["distance"] - float(_near(car)["distance"]), Track.lap_length())


## The order of the race: car indices, the one furthest round first. Of two
## cars just as far round, the one with the lower index (Neon's first) leads.
func standings() -> Array:
	var ahead := []
	for car in cars:
		ahead.append(progress(car))
	var order: Array = range(cars.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		return ahead[a] > ahead[b] or (ahead[a] == ahead[b] and a < b))
	return order


## Which place a car is in, 1 (first) to RACERS.
func place(index := PLAYER) -> int:
	return standings().find(index) + 1


# ------------------------------------------------------------------ geometry

## Where a world point sits against the centerline, like Track.nearest plus the
## segment's `index`: {index, distance, offset, point}. Cars move continuously,
## so it searches a short window around last step's answer (`hint`) and only
## scans the whole lap when that window turns up nothing close.
static func _nearest_hinted(pos: Vector2, hint: int) -> Dictionary:
	const WINDOW := 48                        ## segments each way (~750 px)
	var cl := Track.centerline()
	var n := cl.size()
	var best := {"index": -1, "dist": INF}
	for k in range(-WINDOW, WINDOW + 1):
		var i: int = posmod(hint + k, n)
		var hit := _on_segment(pos, cl[i], cl[(i + 1) % n])
		if hit["dist"] < best["dist"]:
			best = {"index": i, "dist": float(hit["dist"])}
	if best["dist"] > 260.0:                  ## nowhere near the window: rescan
		for i in n - 1:
			var hit := _on_segment(pos, cl[i], cl[i + 1])
			if hit["dist"] < best["dist"]:
				best = {"index": i, "dist": float(hit["dist"])}
		if pos.distance_to(cl[n - 1]) < 260.0:    ## the closing segment too
			var hit := _on_segment(pos, cl[n - 1], cl[0])
			if hit["dist"] < best["dist"]:
				best = {"index": n - 1, "dist": float(hit["dist"])}
	return _describe(pos, cl, int(best["index"]))


## Distance from `pos` to segment a..b: {dist, t} with t along the segment.
static func _on_segment(pos: Vector2, a: Vector2, b: Vector2) -> Dictionary:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq <= 0.01:
		return {"dist": pos.distance_to(a), "t": 0.0}
	var t := clampf((pos - a).dot(ab) / len_sq, 0.0, 1.0)
	return {"dist": pos.distance_to(a + ab * t), "t": t}


## Turn a winning segment into the Track.nearest answer shape: how far around
## the lap it is, how far sideways from the middle, and the middle's point.
static func _describe(pos: Vector2, cl: PackedVector2Array, i: int) -> Dictionary:
	var a := cl[i]
	var b := cl[(i + 1) % cl.size()]
	var hit := _on_segment(pos, a, b)
	var point := a.lerp(b, float(hit["t"]))
	return {
		"index": i,
		"distance": fposmod(_cum[i] + a.distance_to(b) * float(hit["t"]),
				Track.lap_length()),
		"offset": (pos - point).dot(Track.right_of((b - a).normalized())),
		"point": point,
	}


# ----------------------------------------------------------------------- AI

## What the AI presses this step: aim at a point down its line and steer
## there; ease off through sharp bends; move over for a hazard on the road
## ahead; if ever lost off the road, head straight back for the asphalt. It
## keeps to the regular course: the closed shortcut and the hump's gardens are
## not on its map. Reads `car` and notes in it where on the lap it last was.
static func ai_input(car: Dictionary, params: Dictionary) -> Dictionary:
	_ensure_world()
	var input := {"throttle": true, "brake": false, "left": false, "right": false}
	var near := _near(car)
	var dist: float = near["distance"]
	var target: Vector2
	if absf(near["offset"]) > Track.ROAD_HALF + Track.CURB_WIDTH + 70.0:
		target = near["point"]                ## lost off-road: head for the asphalt
	else:
		var at := dist + float(params.get("look", AI_LOOK))
		target = Track.point_at(at) + Track.right_of(Track.heading_at(at)) * _dodge(dist)

	var dir: Vector2 = target - car["pos"]
	var across: float = car["heading"].cross(dir)
	if across > 8.0:
		input["right"] = true
	elif across < -8.0:
		input["left"] = true
	var forward: float = car["vel"].dot(car["heading"])
	var err := absf(car["heading"].angle_to(dir)) if dir.length_squared() > 1.0 else 0.0
	if err > 0.9 and forward > 60.0:          ## a bend it cannot steer through flat out
		input["throttle"] = false
		input["brake"] = true
	elif err > 0.45 and forward > AI_CRAWL:   ## ease off - unless too slow to steer at all
		input["throttle"] = false
	return input


## How far to the side of the middle the AI drives `distance` pixels round the
## lap, to pass the road hazard it is coming up to (0: nothing near).
static func _dodge(distance: float) -> float:
	var lap := Track.lap_length()
	for m in _road_marks:
		var ahead := fposmod(m["distance"] - distance + AVOID_BEHIND, lap) - AVOID_BEHIND
		if ahead <= AVOID_AHEAD:
			return m["side"]
	return 0.0


# ---------------------------------------------------------------------- HUD

## What the strip shows for the player's car (see RacingArt.draw_hud): his
## lap, and his place among all eight.
func hud_info() -> Dictionary:
	return {
		"title": "TOWN CIRCUIT",
		"lap": mini(cars[PLAYER]["lap"] + 1, LAPS),
		"laps": LAPS,
		"place": place(),
		"racers": cars.size(),
		"time": time,
	}


## All eight cars for the art and the track map: [{pos, variant, ...}].
func art_cars() -> Array:
	return cars.duplicate()


## The standings board beside the strip (see RacingArt.draw_hud): every car,
## first place first, as {place, index, id, name, variant, rank, player} -
## `rank` the name of an AI car's rank (RANKS), "" for Neon's car, and
## `player` true on Neon's row. The order is standings(), so the board, the
## strip's place and the race always agree.
func board() -> Array:
	var rows := []
	var order := standings()
	for k in order.size():
		var i: int = order[k]
		var car: Dictionary = cars[i]
		rows.append({"place": k + 1, "index": i, "id": car["id"], "name": car["name"],
				"variant": car["variant"], "rank": RANKS[car["rank"]]["name"] if car["rank"] >= 0 else "",
				"player": i == PLAYER})
	return rows
