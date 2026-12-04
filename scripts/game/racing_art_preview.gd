extends Node2D
## A look at machine 3's art, nothing more: this scene is a design harness. It
## is not a machine, it is in no registry and the game never loads it.
##
## Run it by itself and it plays by itself - nobody at the keys, the same every
## time: the whole field of eight (racing_race.gd, ROSTER) drives round the
## town circuit on rails, every car on the road - the shortcut is closed. They
## leave the grid in grid order, each at a pace of its own, Neon the quickest.
## The view follows Neon; the HUD, the track map and the standings board show
## the field. There is no race in here: the cars are points moved along the
## track's own path by the clock (see `sample_car`), and what the HUD says is
## read off those points for show.
##
##   godot --path . res://scenes/machines/racing_art_preview.tscn
##
## After `--`: `--step=N` moves the clock N ticks a frame (a quick tour for a
## short movie), `--from=SECONDS` starts it later.

const Track = preload("res://scripts/logic/racing_track.gd")
const Race = preload("res://scripts/logic/racing_race.gd")
const Art = preload("res://scripts/game/racing_art.gd")

const DT := 1.0 / 60.0              ## one tick of the clock, whatever the frame rate
## Pixels a second along the road, car by car in grid order: Neon first.
const SPEEDS := [430.0, 404.0, 392.0, 380.0, 368.0, 356.0, 344.0, 332.0]
const LAUNCH := 2.5                 ## seconds to reach that pace off the grid
const WEAVE := 24.0                 ## how far a car wanders off its line
const LOOK_AHEAD := 90.0            ## the view leads Neon by this much
const LAPS := 3                     ## what the HUD counts to, round and round

var art
var tick := 0
var ticks_per_frame := 1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST      # crisp pixels
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--step="):
			ticks_per_frame = maxi(1, int(arg.trim_prefix("--step=")))
		elif arg.begins_with("--from="):
			tick = maxi(0, int(float(arg.trim_prefix("--from=")) / DT))
	art = Art.new()


func _process(_delta: float) -> void:
	tick += ticks_per_frame
	queue_redraw()


func _draw() -> void:
	if art == null:
		return
	var t := tick * DT
	var cars := []
	for i in Race.RACERS:
		cars.append(sample_car(i, t))
	var neon: Dictionary = cars[0]
	var cam: Vector2 = Art.camera_for(neon["pos"] + neon["heading"] * LOOK_AHEAD)
	art.draw_world(self, cam)
	art.draw_hazards(self, cam, t)
	for i in range(cars.size() - 1, -1, -1):                 # Neon on top
		art.draw_car(self, cam, cars[i]["pos"], cars[i]["heading"], cars[i]["variant"], t)
	art.draw_hud(self, hud_info(t), cars, board(t))


## Car `index` of the field at time `t`: {pos, heading, variant, driven} -
## `driven` the road it has covered since the line. A pure function of the
## clock: it leaves its grid slot and keeps to the road.
static func sample_car(index: int, t: float) -> Dictionary:
	var driven := _driven(index, t)
	# From its grid slot's side of the road over to a line of its own.
	var slot_side := -Track.GRID_SIDE if index % 2 == 0 else Track.GRID_SIDE
	var settle := clampf((driven - _driven(index, 0.0)) / 400.0, 0.0, 1.0)
	var side := lerpf(slot_side, WEAVE * sin(driven / 410.0 + index), settle)
	return {
		"pos": _on_road(driven, side),
		"heading": (_on_road(driven + 6.0, side) - _on_road(driven - 6.0, side)).normalized(),
		"variant": Race.ROSTER[index]["variant"],
		"name": Race.ROSTER[index]["name"],
		"driven": driven,
	}


## How far round car `index` is at time `t`, from the line (negative: still
## behind it, where its grid slot stands).
static func _driven(index: int, t: float) -> float:
	var start := -(Track.GRID_FIRST + Track.GRID_ROW * index)
	var speed: float = SPEEDS[index]
	# Up to pace evenly over LAUNCH seconds, then steady.
	var moving := t * t * 0.5 * speed / LAUNCH if t < LAUNCH else speed * (t - LAUNCH * 0.5)
	return start + moving


## What the strip shows at time `t`, read off the sample cars.
static func hud_info(t: float) -> Dictionary:
	var neon := _driven(0, t)
	var lap := int(floor(maxf(neon, 0.0) / Track.lap_length())) % LAPS + 1
	return {"title": "TOWN CIRCUIT", "lap": lap, "laps": LAPS, "place": _order(t).find(0) + 1,
			"racers": Race.RACERS, "time": t}


## The board at time `t`, as racing_race.gd's board() lays it out; the AI
## cars show the ranks of a fixed sample deal.
static func board(t: float) -> Array:
	var ranks: Array = Race.deal_ranks(_sample_dealer())
	var rows := []
	var order := _order(t)
	for k in order.size():
		var i: int = order[k]
		rows.append({"place": k + 1, "index": i, "id": Race.ROSTER[i]["id"], "name": Race.ROSTER[i]["name"],
				"variant": Race.ROSTER[i]["variant"],
				"rank": "" if i == Race.PLAYER else Race.RANKS[ranks[i - 1]]["name"], "player": i == Race.PLAYER})
	return rows


## The field furthest round first.
static func _order(t: float) -> Array:
	var order: Array = range(Race.RACERS)
	order.sort_custom(func(a: int, b: int) -> bool: return _driven(a, t) > _driven(b, t))
	return order


static func _sample_dealer() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5021
	return rng


static func _on_road(distance: float, side: float) -> Vector2:
	return Track.point_at(distance) + Track.right_of(Track.heading_at(distance)) * side
