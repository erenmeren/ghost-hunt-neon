extends RefCounted
## Sound effects made of nothing but numbers, in the way cutscene_intro.gd's
## thunder goes: 16-bit PCM at 22050 Hz built sample by sample, so the game
## needs no audio files. Every stream is kept well inside ±30000 counts and
## played through players whose volume sits below the mix's ceiling, so cues
## can overlap without clipping. Pure functions only - callers own the players.

const RATE := 22050               ## samples a second in every stream here


## The race engine: one second of low growl that loops seamlessly (every wave
## closes a whole number of times), meant to be pitched up with speed. It is
## the only stream here that runs round and round - the machine plays it once
## per race and lets it loop until the finish stops it.
static func engine_loop() -> AudioStreamWAV:
	var n := RATE                   ## exactly one second, so the loop is seamless
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var putt := 0.78 + 0.22 * sin(TAU * 3.0 * t)     ## three putts a second
		var s := 0.0
		for k in range(1, 7):                             ## sawtooth-ish growl
			s += sin(TAU * 76.0 * float(k) * t) / float(k)
		s = s * 0.5 + 0.18 * sin(TAU * 38.0 * t)          ## a deep throb under it
		data.encode_s16(i * 2, int(clampf(s * putt * 0.42, -1.0, 1.0) * 30000.0))
	var wav := _pcm(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD           ## the race's one loop
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


## The tire squeal of a slide: rough filtered noise with a wailing pitch on
## top - deliberately brief and quiet, because fast slides repeat it and a
## long loud squeal would drown the engine out. Both ends fade to silence so
## it never clicks when it starts or stops.
static func skid() -> AudioStreamWAV:
	var length := 0.18
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var band := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		band = band * 0.72 + noise * 0.28                 ## roughen the hiss
		var wail := sin(TAU * (1350.0 - 400.0 * t / length + 60.0 * sin(TAU * 9.0 * t)) * t)
		var env := minf(1.0, minf(t / 0.02, (length - t) / 0.08))   ## silent at both ends
		data.encode_s16(i * 2, int(clampf((band * 0.9 + wail * 0.35) * env * 0.4,
				-1.0, 1.0) * 30000.0))
	return _pcm(data)


## One arcade speech blip: a hard little two-tone pip with a fast decay, the
## kind that rides along under typed-out dialogue. Players pitch it around.
static func blip() -> AudioStreamWAV:
	var n := int(RATE * 0.07)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var s := sin(TAU * 620.0 * t) + 0.35 * sin(TAU * 1240.0 * t)
		var env := minf(1.0, minf(t / 0.004, (0.07 - t) / 0.03))
		data.encode_s16(i * 2, int(clampf(s * env * 0.5, -1.0, 1.0) * 30000.0))
	return _pcm(data)


## The power-up note: a rising sweep that brightens into its top, for the
## moment energy reaches a machine.
static func power_up() -> AudioStreamWAV:
	var n := int(RATE * 0.9)
	var length := float(n) / RATE
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		var freq := 150.0 * pow(6.0, u)                   ## 150 Hz up to 900 Hz
		phase += TAU * freq / RATE
		var s := sin(phase) + 0.3 * sin(phase * 2.0)      ## and its bright octave
		var env := minf(1.0, minf(u / 0.08, (1.0 - u) / 0.3))
		data.encode_s16(i * 2, int(clampf(s * env * 0.45, -1.0, 1.0) * 30000.0))
	return _pcm(data)


## The wake note: a machine coming to life - a deep hum swelling while a
## second voice climbs in behind it and rings out at the end.
static func activate() -> AudioStreamWAV:
	var n := int(RATE * 1.2)
	var length := float(n) / RATE
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		var hum := sin(TAU * (48.0 + 16.0 * u) * t) * _ramp(u, 0.0, 0.5) \
				* (1.0 - _ramp(u, 0.75, 1.0))
		var climb := 0.0
		if u > 0.3:                                       ## the voice that wakes it
			var v := (u - 0.3) / 0.7
			phase += TAU * 110.0 * pow(6.0, v) / RATE
			climb = (sin(phase) + 0.25 * sin(phase * 2.0)) * minf(1.0, minf(v / 0.1,
					(1.0 - v) / 0.25))
		data.encode_s16(i * 2, int(clampf((hum * 0.4 + climb * 0.35) * 0.8,
				-1.0, 1.0) * 30000.0))
	return _pcm(data)


## Machine 4's cruising drone: one second of low thruster hum that loops
## seamlessly (every wave closes a whole number of times), soft enough to sit
## under everything. The machine pitches it up as the gap to Pac-Man closes.
static func space_drone() -> AudioStreamWAV:
	var n := RATE                   ## exactly one second, so the loop is seamless
	var data := PackedByteArray()
	data.resize(n * 2)
	# The thruster's rush: smoothed noise, its overhang past the second faded
	# into its opening samples so the loop's seam does not click.
	var fade := RATE / 20
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var rush := PackedFloat32Array()
	rush.resize(n + fade)
	var hiss := 0.0
	for i in n + fade:
		hiss = hiss * 0.94 + rng.randf_range(-1.0, 1.0) * 0.06
		rush[i] = hiss
	for i in fade:
		rush[i] = lerpf(rush[n + i], rush[i], float(i) / fade)
	for i in n:
		var t := float(i) / RATE
		var hum := sin(TAU * 55.0 * t) + 0.5 * sin(TAU * 110.0 * t) + 0.25 * sin(TAU * 165.0 * t)
		var swell := 0.8 + 0.2 * sin(TAU * 2.0 * t)       ## two slow swells a second
		var s := (hum * 0.32 + rush[i] * 1.2) * swell
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	var wav := _pcm(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


## A rock breaking: a short low crunch of falling noise with a thud under it,
## fading to nothing so it never clicks.
static func rock_crunch() -> AudioStreamWAV:
	var length := 0.32
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var grit := 0.0
	var hold := 0.0
	for i in n:
		var t := float(i) / RATE
		if i % 6 == 0:                                    ## gravelly: sample-and-hold noise
			hold = rng.randf_range(-1.0, 1.0)
		grit = grit * 0.55 + hold * 0.45
		var thud := sin(TAU * (90.0 - 120.0 * t) * t)     ## a falling low knock
		var env := minf(1.0, t / 0.004) * pow(1.0 - t / length, 2.0)
		data.encode_s16(i * 2, int(clampf((grit * 0.75 + thud * 0.55) * env * 0.8,
				-1.0, 1.0) * 30000.0))
	return _pcm(data)


## One heartbeat, lub-dub: two soft low thumps, the second a little weaker.
## The machine plays it again and again, closer together as the capture goes.
static func heartbeat() -> AudioStreamWAV:
	var length := 0.42
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var s := _thump(t, 0.0, 1.0) + _thump(t, 0.2, 0.7)
		data.encode_s16(i * 2, int(clampf(s * 0.7, -1.0, 1.0) * 30000.0))
	return _pcm(data)


## One soft low thump starting at `at` seconds with `gain`, gone by 0.18 s.
static func _thump(t: float, at: float, gain: float) -> float:
	var u := t - at
	if u < 0.0 or u > 0.18:
		return 0.0
	var env := minf(1.0, u / 0.01) * pow(1.0 - u / 0.18, 3.0)
	return gain * env * (sin(TAU * 60.0 * u) + 0.4 * sin(TAU * 120.0 * u))


# ----------------------------------------------------------- Machine 2's cues
#
# One short one-shot per event of Neon's run - jump, stomp, hit, respawn,
# block bump and smash, fireball, Pac-Man's flame thrown and landing (the
# pickup plays power_up() above). All are
# brief, all silent at both ends, all well inside the ceiling: machine_2.gd
# arms them through players and spaces repeats, so they can never pile up.

## Neon leaving the ground: a springy "boing" - a square voice leaping up two
## octaves in a blink, then wobbling on the top like a spring let go. Loud
## and mid-range on purpose, so even small speakers carry it over the music.
static func jump() -> AudioStreamWAV:
	var length := 0.22
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		var freq := 250.0 * pow(4.0, minf(u / 0.45, 1.0))       ## 250 Hz up to 1000 Hz
		freq *= 1.0 + 0.06 * sin(TAU * 26.0 * t) * _ramp(u, 0.2, 0.5)   ## the spring's wobble
		phase = fmod(phase + freq / RATE, 1.0)
		var s := (1.0 if phase < 0.5 else -1.0) * 0.55 + sin(TAU * phase) * 0.45
		var env := minf(1.0, t / 0.003) * minf(1.0, (length - t) / 0.06) * (1.0 - 0.35 * u)
		data.encode_s16(i * 2, int(clampf(s * env * 0.8, -1.0, 1.0) * 30000.0))
	return _pcm(data)


## A walker flattened: a crunch of grit, then a square "bwop" that drops an
## octave - a squash you hear on any speaker, nothing hiding in the bass.
static func stomp() -> AudioStreamWAV:
	var length := 0.2
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var phase := 0.0
	var hold := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		var freq := 560.0 if t < 0.05 else lerpf(300.0, 200.0, (t - 0.05) / (length - 0.05))
		phase = fmod(phase + freq / RATE, 1.0)
		if i % 2 == 0:
			hold = rng.randf_range(-1.0, 1.0)
		var grit := hold * clampf(1.0 - t / 0.04, 0.0, 1.0)     ## the crunch, first 40 ms
		var tone := (1.0 if phase < 0.5 else -1.0) * 0.6 + sin(TAU * phase) * 0.4
		var s := tone * 0.75 + grit * 0.5
		var env := minf(1.0, t / 0.002) * pow(1.0 - u, 1.2)
		data.encode_s16(i * 2, int(clampf(s * env * 0.85, -1.0, 1.0) * 30000.0))
	return _pcm(data)


## A walker burnt by a fireball: a bright pop - a crack of noise and a thin
## square that flicks up and falls away. Higher and shorter than the stomp,
## so the two kills never sound alike.
static func zap() -> AudioStreamWAV:
	var length := 0.16
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 53
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var freq := lerpf(900.0, 1800.0, t / 0.04) if t < 0.04 \
				else lerpf(1800.0, 600.0, (t - 0.04) / (length - 0.04))
		phase = fmod(phase + freq / RATE, 1.0)
		var crack := rng.randf_range(-1.0, 1.0) * clampf(1.0 - t / 0.025, 0.0, 1.0)
		var s := ((1.0 if phase < 0.25 else 0.0) - 0.25) * 1.6 + crack * 0.6
		var env := minf(1.0, t / 0.002) * pow(1.0 - t / length, 1.3)
		data.encode_s16(i * 2, int(clampf(s * env * 0.85, -1.0, 1.0) * 30000.0))
	return _pcm(data)


## A hit taken or a fall: the classic falling buzz - clearly bad news, gone
## in under half a second so it never wears out between lives.
static func hurt() -> AudioStreamWAV:
	var length := 0.38
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		phase += TAU * lerpf(430.0, 120.0, u) / RATE
		var tri := asin(clampf(sin(phase), -1.0, 1.0)) * 2.0 / PI   ## a buzzy triangle
		var s := sin(phase) * 0.55 + tri * 0.45
		var env := minf(1.0, t / 0.004) * pow(1.0 - u, 1.5)
		data.encode_s16(i * 2, int(clampf(s * env * 0.42, -1.0, 1.0) * 30000.0))
	return _pcm(data)


## Back in the street again: two short rising notes, a small "here we go".
static func respawn() -> AudioStreamWAV:
	var length := 0.3
	var half := length / 2.0
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += TAU * (440.0 if t < half else 660.0) / RATE
		var v := fmod(t, half) / half                    ## each note on its own shape
		var env := clampf(minf(v, 1.0 - v) * 8.0, 0.0, 1.0)
		data.encode_s16(i * 2, int(clampf(sin(phase) * env * 0.45, -1.0, 1.0) * 30000.0))
	return _pcm(data)


## Head against a block: one dull knock, over at once.
static func bump() -> AudioStreamWAV:
	var length := 0.09
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		phase += TAU * lerpf(185.0, 120.0, u) / RATE
		var env := minf(1.0, t / 0.003) * pow(1.0 - u, 2.0)
		data.encode_s16(i * 2, int(clampf(sin(phase) * env * 0.45, -1.0, 1.0) * 30000.0))
	return _pcm(data)


## A brick smashed away: a short burst of grit falling to nothing - machine
## 4's rock crunch's brighter, much briefer cousin.
static func brick_break() -> AudioStreamWAV:
	var length := 0.22
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 43
	var grit := 0.0
	for i in n:
		var t := float(i) / RATE
		grit = grit * 0.5 + rng.randf_range(-1.0, 1.0) * 0.5
		var env := minf(1.0, t / 0.003) * pow(1.0 - t / length, 2.0)
		data.encode_s16(i * 2, int(clampf(grit * env * 0.45, -1.0, 1.0) * 30000.0))
	return _pcm(data)


## A fireball leaving: one bright chirp falling fast, a rivet hissing off.
static func fireball() -> AudioStreamWAV:
	var length := 0.13
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		phase += TAU * lerpf(980.0, 420.0, u) / RATE
		var s := signf(sin(phase)) * 0.5 + sin(phase) * 0.5
		var env := minf(1.0, t / 0.003) * pow(1.0 - u, 1.5)
		data.encode_s16(i * 2, int(clampf(s * env * 0.4, -1.0, 1.0) * 30000.0))
	return _pcm(data)


## Pac-Man throws a flame: a breathy whoosh - noise through a two-pole filter
## that opens and closes again as the swell passes, over a soft falling
## "fwoom". Wider and airier than Neon's own square-voiced fireball.
static func flame_whoosh() -> AudioStreamWAV:
	var length := 0.3
	var n := int(RATE * length)
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var mix := PackedFloat32Array()
	mix.resize(n)
	var lo := 0.0
	var lo2 := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		var k := 1.0 - exp(-TAU * lerpf(500.0, 3200.0, sin(PI * minf(u * 1.3, 1.0))) / RATE)
		lo += (rng.randf_range(-1.0, 1.0) - lo) * k
		lo2 += (lo - lo2) * k
		phase += TAU * lerpf(520.0, 260.0, u) / RATE
		var env := minf(1.0, t / 0.01) * pow(sin(PI * u), 1.4)
		mix[i] = (lo2 * 2.4 + sin(phase) * 0.18) * env
	return _one_shot(mix, 0.6)


## A flame lands on Neon: a hot sizzle - bright hissing noise, crackling with
## random pops, dying away in a third of a second. Plays alongside the hit
## (or shield) cue, high up where the hurt buzz is not.
static func sizzle() -> AudioStreamWAV:
	var length := 0.34
	var n := int(RATE * length)
	var rng := RandomNumberGenerator.new()
	rng.seed = 89
	var mix := PackedFloat32Array()
	mix.resize(n)
	var lo := 0.0
	var pop := 0.0
	var k := 1.0 - exp(-TAU * 2500.0 / RATE)
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		var noise := rng.randf_range(-1.0, 1.0)
		lo += (noise - lo) * k
		var hiss := (noise - lo) * (0.7 + 0.3 * sin(TAU * 31.0 * t))     ## high-passed, flickering
		if rng.randf() < 0.004:
			pop = rng.randf_range(0.6, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		pop *= 0.94
		var env := minf(1.0, t / 0.003) * pow(1.0 - u, 1.6)
		mix[i] = (hiss * 0.7 + pop) * env
	return _one_shot(mix, 0.6)


## Finished cue samples, normalised to `peak` of full scale, as a one-shot.
static func _one_shot(mix: PackedFloat32Array, peak: float) -> AudioStreamWAV:
	var top := 0.0
	for v in mix:
		top = maxf(top, absf(v))
	var scale := peak / maxf(top, 0.0001) * 30000.0
	var data := PackedByteArray()
	data.resize(mix.size() * 2)
	for i in mix.size():
		data.encode_s16(i * 2, int(mix[i] * scale))
	return _pcm(data)


# ---------------------------------------------------------- Machine 2's music
#
# Two original chiptune loops, written for this game: a bright, bouncy one for
# the street and a dark, driving one for the castle. Each is eight bars of
# sixteenth-note steps: a pulse lead, a pulse accompaniment, a triangle bass
# and noise drums, mixed down to one 16-bit stream that loops seamlessly -
# its length is a whole number of steps and every note and drum hit fades to
# silence inside its own span, so the seam is just another note boundary.
# Building one takes a moment of GDScript, so machine_2.gd builds each once
# and keeps it.

const MUSIC_PEAK := 0.6             ## each loop is normalised to this peak

## The street: 150 beats a minute, C major, I - vi - IV - V twice over.
const STREET_STEP := 2205           ## samples a sixteenth (exactly 0.1 s)
const STREET_ROOTS := [48, 45, 41, 43, 48, 45, 50, 43]           ## C Am F G C Am Dm G
const STREET_CHORDS := [[4, 7], [3, 7], [4, 7], [4, 7], [4, 7], [3, 7], [3, 7], [4, 7]]
const STREET_LEAD := [
	"E5 - G5 - C6 - - - G5 - E5 - G5 - A5 -",
	"C6 - - - A5 - E5 - . . A5 - B5 - C6 -",
	"A5 - - - F5 - A5 - C6 - A5 - F5 - G5 -",
	"B5 - - - G5 - D5 - . . G5 - A5 - B5 -",
	"C6 - E6 - D6 - C6 - G5 - - - E5 - G5 -",
	"A5 - C6 - B5 - A5 - E5 - - - . . E5 -",
	"F5 - A5 - D6 - C6 - A5 - F5 - A5 - C6 -",
	"B5 - - - D6 - - - G5 - - - . . . .",
]
const STREET_BASS := [0, 12, 7, 12, 0, 12, 7, 12]               ## a hopping eighth line

## The castle: 125 beats a minute, A minor with its raised seventh, the bass
## creeping up a half step at the end of every bar.
const CASTLE_STEP := 2646           ## samples a sixteenth (0.12 s)
const CASTLE_ROOTS := [45, 45, 41, 40, 45, 38, 46, 40]           ## Am Am F E Am Dm Bb E
const CASTLE_CHORDS := [[3, 7], [3, 7], [4, 7], [4, 7], [3, 7], [3, 7], [4, 7], [4, 7]]
const CASTLE_LEAD := [
	"A4 - - - - - C5 - B4 - - - A4 - - -",
	"E5 - - - - - D5 - C5 - - - B4 - - -",
	"C5 - - - A4 - - - F5 - - - E5 - - -",
	"G#4 - - - - - - - B4 - - - D5 - - -",
	"A5 - - - G5 - - - F5 - - - E5 - - -",
	"D5 - - - F5 - - - A5 - - - G5 - F5 -",
	"F5 - - - D5 - - - Bb4 - - - D5 - F5 -",
	"E5 - - - - - - - G#4 - - - B4 - - -",
]
const CASTLE_BASS := [0, 0, 12, 0, 0, 12, 0, 1]                ## a driving, creeping eighth line
const CASTLE_ARP := [0, 1, 2, 3, 2, 1, 0, 1, 0, 1, 2, 3, 2, 1, 0, 1]   ## chord tones, 3 = octave


## The street's loop: bright 25 % pulse lead, off-beat chord stabs, a bass
## hopping octaves and fifths, kick-snare-hat underneath.
static func street_music() -> AudioStreamWAV:
	var step := STREET_STEP
	var total := step * 16 * STREET_LEAD.size()
	var mix := PackedFloat32Array()
	mix.resize(total)
	_voice(mix, step, _line(STREET_LEAD), 0.25, 0.34, 0.65)
	var stab_a: Array = []
	var stab_b: Array = []
	var bass: Array = []
	var drums: Array = []
	for bar in STREET_ROOTS.size():
		var root: int = STREET_ROOTS[bar]
		for beat in 4:                                  ## stabs on every off-beat
			stab_a.append([bar * 16 + beat * 4 + 2, 1, root + 12 + STREET_CHORDS[bar][0]])
			stab_b.append([bar * 16 + beat * 4 + 2, 1, root + 12 + STREET_CHORDS[bar][1]])
		for k in 8:
			bass.append([bar * 16 + k * 2, 2, root + STREET_BASS[k]])
		for s in 16:
			if s == 0 or s == 8 or (s == 10 and bar % 2 == 1):
				drums.append([bar * 16 + s, "kick"])
			elif s == 4 or s == 12:
				drums.append([bar * 16 + s, "snare"])
			elif s % 2 == 0:
				drums.append([bar * 16 + s, "hat"])
	_voice(mix, step, stab_a, 0.125, 0.16, 0.0)
	_voice(mix, step, stab_b, 0.125, 0.13, 0.0)
	_voice(mix, step, bass, -1.0, 0.42, 0.5)
	_drums(mix, step, drums, 1.0)
	return _music_wav(mix)


## The castle's loop: a slow 50 % pulse lead in minor, a thin arpeggio
## ticking through each chord, a bass pounding eighths and a sparse, heavy
## beat - tense, never busy.
static func castle_music() -> AudioStreamWAV:
	var step := CASTLE_STEP
	var total := step * 16 * CASTLE_LEAD.size()
	var mix := PackedFloat32Array()
	mix.resize(total)
	_voice(mix, step, _line(CASTLE_LEAD), 0.5, 0.3, 0.55)
	var arp: Array = []
	var bass: Array = []
	var drums: Array = []
	for bar in CASTLE_ROOTS.size():
		var root: int = CASTLE_ROOTS[bar]
		var tones := [0, CASTLE_CHORDS[bar][0], CASTLE_CHORDS[bar][1], 12]
		for s in 16:
			arp.append([bar * 16 + s, 1, root + 12 + tones[CASTLE_ARP[s]]])
		for k in 8:
			bass.append([bar * 16 + k * 2, 2, root + CASTLE_BASS[k]])
		drums.append([bar * 16, "kick"])
		drums.append([bar * 16 + 3, "kick"])
		drums.append([bar * 16 + 8, "kick"])
		drums.append([bar * 16 + 12, "snare"])
		for s in [2, 6, 10, 14]:
			drums.append([bar * 16 + s, "hat"])
	_voice(mix, step, arp, 0.125, 0.1, 0.0)
	_voice(mix, step, bass, -1.0, 0.5, 0.6)
	_drums(mix, step, drums, 0.8)
	return _music_wav(mix)


## A lead line from its bar strings: a note name starts a note, "-" holds the
## one before, "." is a rest. Returns [[start step, length in steps, midi]].
static func _line(bars: Array) -> Array:
	var out: Array = []
	var at := 0
	for bar in bars:
		for token in String(bar).split(" ", false):
			if token == "-":
				if not out.is_empty() and out[-1][0] + out[-1][1] == at:
					out[-1][1] += 1
			elif token != ".":
				out.append([at, 1, midi(token)])
			at += 1
	return out


## A note name ("C5", "G#4", "Bb4") as a MIDI number; C5 = 72, A4 = 69.
static func midi(name: String) -> int:
	var semis := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
	var n: int = semis[name[0]]
	var rest := name.substr(1)
	if rest.begins_with("#"):
		n += 1
		rest = rest.substr(1)
	elif rest.begins_with("b"):
		n -= 1
		rest = rest.substr(1)
	return 12 * (int(rest) + 1) + n


## Adds one voice's notes ([start step, steps, midi]) into `mix`: a pulse of
## the given duty (or a triangle with duty < 0), a 3 ms attack, a fall from
## full to `sustain` over the first 0.1 s (0 = a plucked note that dies away)
## and a release that reaches silence exactly at the note's end.
static func _voice(mix: PackedFloat32Array, step: int, notes: Array, duty: float,
		gain: float, sustain: float) -> void:
	var attack := int(RATE * 0.003)
	var fall := RATE * 0.1
	var release := int(RATE * 0.025)
	for note in notes:
		var start: int = note[0] * step
		var end := mini(start + int(note[1]) * step, mix.size())
		var len := end - start
		var inc := 440.0 * pow(2.0, (float(note[2]) - 69.0) / 12.0) / RATE
		var phase := 0.0
		for i in len:
			phase += inc
			if phase >= 1.0:
				phase -= 1.0
			var w: float
			if duty < 0.0:
				w = 4.0 * absf(phase - 0.5) - 1.0
			else:
				w = ((1.0 if phase < duty else 0.0) - duty) * 2.0
			var env := lerpf(1.0, sustain, minf(i / fall, 1.0))
			if i < attack:
				env *= float(i) / attack
			if len - i < release:
				env *= float(len - i) / release
			mix[start + i] += w * env * gain
	return


## Adds the drum hits ([step, "kick" | "snare" | "hat"]) into `mix`, each one
## decaying to silence inside its own short span.
static func _drums(mix: PackedFloat32Array, step: int, hits: Array, gain: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	for hit in hits:
		var start: int = hit[0] * step
		var kind: String = hit[1]
		var length: float = {"kick": 0.11, "snare": 0.12, "hat": 0.035}[kind]
		var len := mini(int(RATE * length), mix.size() - start)
		var phase := 0.25                               ## a triangle starts at its zero
		var hold := 0.0
		for i in len:
			var u := float(i) / len
			var env := (1.0 - u) * (1.0 - u) * minf(1.0, i / (RATE * 0.001))
			var s := 0.0
			match kind:
				"kick":                                 ## a triangle thump falling in pitch
					phase = fmod(phase + lerpf(160.0, 50.0, u) / RATE, 1.0)
					s = (4.0 * absf(phase - 0.5) - 1.0) * 0.9
				"snare":                                ## coarse noise over a short tone
					if i % 3 == 0:
						hold = rng.randf_range(-1.0, 1.0)
					phase = fmod(phase + 190.0 / RATE, 1.0)
					s = hold * 0.45 + (4.0 * absf(phase - 0.5) - 1.0) * 0.2 * (1.0 - u)
				"hat":                                  ## a tick of fine noise
					s = rng.randf_range(-1.0, 1.0) * 0.22
			mix[start + i] += s * env * gain
	return


## The finished mix, normalised to MUSIC_PEAK and wrapped as a forward loop
## over the whole buffer.
static func _music_wav(mix: PackedFloat32Array) -> AudioStreamWAV:
	var peak := 0.0
	for v in mix:
		peak = maxf(peak, absf(v))
	var scale := MUSIC_PEAK / maxf(peak, 0.0001) * 30000.0
	var data := PackedByteArray()
	data.resize(mix.size() * 2)
	for i in mix.size():
		data.encode_s16(i * 2, int(mix[i] * scale))
	var wav := _pcm(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = mix.size()
	return wav


## 0 before `from`, 1 after `to`, straight in between (as in cine_timing.gd).
static func _ramp(t: float, from: float, to: float) -> float:
	if to <= from:
		return 1.0 if t >= to else 0.0
	return clampf((t - from) / (to - from), 0.0, 1.0)


## Wrap finished samples in a 16-bit WAV stream at the house rate.
static func _pcm(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
