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
# block bump and smash, fireball (the pickup plays power_up() above). All are
# brief, all silent at both ends, all well inside the ceiling: machine_2.gd
# arms them through players and spaces repeats, so they can never pile up.

## Neon leaving the ground: one short rising chirp, over before he lands.
static func jump() -> AudioStreamWAV:
	var length := 0.14
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		phase += TAU * lerpf(340.0, 880.0, u) / RATE
		var s := signf(sin(phase)) * 0.55 + sin(phase) * 0.45   ## a hard-edged chirp
		var env := minf(1.0, minf(t / 0.004, (length - t) / 0.03))
		data.encode_s16(i * 2, int(clampf(s * env * 0.42, -1.0, 1.0) * 30000.0))
	return _pcm(data)


## A walker flattened: a low thud with a tick of grit on top.
static func stomp() -> AudioStreamWAV:
	var length := 0.16
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		phase += TAU * lerpf(190.0, 55.0, u) / RATE
		var grit := rng.randf_range(-1.0, 1.0) * clampf(1.0 - t / 0.03, 0.0, 1.0)
		var s := sin(phase) * 0.8 + grit * 0.35
		var env := minf(1.0, t / 0.003) * pow(1.0 - u, 2.0)
		data.encode_s16(i * 2, int(clampf(s * env * 0.45, -1.0, 1.0) * 30000.0))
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
