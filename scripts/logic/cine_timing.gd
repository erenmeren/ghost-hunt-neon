extends RefCounted
## Beat and shot timings of the two cinematics, in seconds, and the small
## pieces of choreography that depend on nothing but time. Data and pure
## functions only; scripts/game/cutscene_intro.gd and cutscene_escape.gd draw
## from them. A beat list goes into a Sequencer (scripts/logic/sequencer.gd).

# ------------------------------------------------------------------ intro
## attract  outside the arcade: rain, storm, the machines idle behind the glass
## strike   the lightning hits the rod on the roof
## surge    the camera goes inside and follows the energy through the wiring
##          to the Pac-Man machine's socket and cord, then into its screen
## swap     inside the screen: the ghost copies leave, cross and enter
## free     Pac-Man talks and runs off
## catch    Neon is left behind
const INTRO_BEATS := [["attract", 3.4], ["strike", 1.6], ["surge", 5.0], ["swap", 6.0],
		["free", 3.8], ["catch", 3.0]]

## strike: how long the bolt itself is in the sky.
const BOLT_TIME := 0.42
## surge: the front wall has faded by now, the camera is inside.
const SURGE_REVEAL := 1.1
## surge: the energy leaves the rod / is in the machine's CPU.
const SURGE_RUN_START := 0.3
const SURGE_RUN_END := 4.1
## surge: the camera starts to push into the machine's screen.
const SURGE_PUSH := 4.0

## swap: lightning dances on the two bodies.
const SWAP_SHOCK := 0.4
## swap: the copies start to leave / start to cross / start to sink into the
## other body / are inside.
const SWAP_LEAVE := 1.3
const SWAP_CROSS := 2.1
const SWAP_ENTER := 3.7
const SWAP_DONE := 4.3
const SWAP_CAPTION := 4.4
## How far above its body a copy floats before it crosses, in pixels.
const SWAP_RISE := 105.0
## A copy's size while it crosses, as a share of its body.
const SWAP_SIZE := 0.75

## free: Pac-Man starts to run.
const FREE_RUN := 2.8

# ----------------------------------------------------------------- escape
## bubble   Pac-Man shouts his line on the beaten machine's screen
## dive     he dives into the screen, runs along the board to the plug; the
##          camera pulls back to the wide shot with both machines
## travel   wide shot: Pac-Man, then Neon, out along the cord, through the
##          wiring in wall and floor, in along the target's cord
## wake     the target is on; the camera pushes into its screen: its name
const ESCAPE_BEATS := [["bubble", 3.0], ["dive", 2.4], ["travel", 5.0], ["wake", 3.6]]

## dive: Pac-Man is inside the board from here on.
const DIVE_IN := 0.55
## dive: he reaches the plug and the camera starts to pull back.
const DIVE_PULL := 1.55
## travel: Pac-Man's run from cabinet to cabinet.
const PAC_TIME := 3.6
## Neon is this far behind him all the way.
const NEON_DELAY := 0.6
## travel: Neon arrives and the piece of his body comes back.
const FILL_AT := PAC_TIME + NEON_DELAY
const CAPTION_AT := 0.9
## wake: the wide shot holds until here / the push into the screen ends here.
const WAKE_HOLD := 0.7
const WAKE_PUSH := 1.5


## Length of the beat `id` in a beat list (0 when there is none).
static func beat_length(beats: Array, id: String) -> float:
	for b in beats:
		if str(b[0]) == id:
			return float(b[1])
	return 0.0


## 0 before `from`, 1 after `to`, straight in between.
static func ramp(t: float, from: float, to: float) -> float:
	if to <= from:
		return 1.0 if t >= to else 0.0
	return clampf((t - from) / (to - from), 0.0, 1.0)


## Soft start and stop for a 0..1 value.
static func soft(u: float) -> float:
	var x := clampf(u, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## How far along the lightning's way (0..1) the energy is, `bt` seconds into
## the surge beat.
static func surge_progress(bt: float) -> float:
	var u := ramp(bt, SURGE_RUN_START, SURGE_RUN_END)
	# Mostly steady, a little soft at both ends.
	return lerpf(u, soft(u), 0.35)


## How far along his journey (0..1) Pac-Man is, `t` seconds after the dive
## beat began. `k_plug` is the share of the journey at the board's plug,
## `k_cable` the share where his cord starts (the hole in the cabinet's side).
## Neon is at escape_progress(t - NEON_DELAY, ...).
static func escape_progress(t: float, k_plug: float, k_cable: float) -> float:
	var dive := beat_length(ESCAPE_BEATS, "dive")
	if t <= DIVE_IN:
		return 0.0
	if t < DIVE_PULL:
		return k_plug * soft(ramp(t, DIVE_IN, DIVE_PULL))
	if t < dive:
		return lerpf(k_plug, k_cable, ramp(t, DIVE_PULL, dive))
	var u := ramp(t, dive, dive + PAC_TIME)
	return lerpf(k_cable, 1.0, lerpf(u, soft(u), 0.3))


## Where a ghost copy is `s` seconds into the swap beat. `own` is the centre
## of the body it leaves, `other` the body it enters, `bow` how far it swings
## up (positive) or down (negative) while it crosses.
## Returns {"pos": Vector2, "size": share of the body's size, "alpha": 0..1}.
static func swap_copy(s: float, own: Vector2, other: Vector2, bow: float) -> Dictionary:
	var up := Vector2(0.0, -SWAP_RISE)
	if s <= SWAP_LEAVE:
		return {"pos": own, "size": 1.0, "alpha": 0.0}
	if s < SWAP_CROSS:
		var k := soft(ramp(s, SWAP_LEAVE, SWAP_CROSS))
		return {"pos": own + up * k, "size": lerpf(1.0, SWAP_SIZE, k),
				"alpha": ramp(s, SWAP_LEAVE, SWAP_LEAVE + 0.25)}
	if s < SWAP_ENTER:
		var k := soft(ramp(s, SWAP_CROSS, SWAP_ENTER))
		return {"pos": (own + up).lerp(other + up, k) + Vector2(0.0, -sin(k * PI) * bow),
				"size": SWAP_SIZE, "alpha": 1.0}
	if s < SWAP_DONE:
		var k := soft(ramp(s, SWAP_ENTER, SWAP_DONE))
		return {"pos": other + up * (1.0 - k), "size": lerpf(SWAP_SIZE, 1.0, k),
				"alpha": 1.0 - ramp(s, SWAP_DONE - 0.25, SWAP_DONE)}
	return {"pos": other, "size": 1.0, "alpha": 0.0}
