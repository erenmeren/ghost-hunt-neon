extends RefCounted
## Draws the Starlight Arcade for the cinematics: the stormy night outside,
## the front of the building, and the cutaway behind it (hall, basement, the
## machines, each on a short cord to its own wall socket, and the wiring inside
## walls and floor that links the sockets). Where things are comes from
## scripts/logic/arcade_plan.gd and cable_route.gd; this file only paints.
##
## Use: set the fields below, then
##   draw_back(ci)      sky, building, wiring, machines, cords
##   begin(ci) ... end(ci)   your own drawing in world units (trails, figures)
##   draw_front(ci)     the front wall and the street (only when `outside` > 0)
##                      and the rain in front of everything

const Plan = preload("res://scripts/logic/arcade_plan.gd")
const Route = preload("res://scripts/logic/cable_route.gd")
const Cam = preload("res://scripts/logic/shot_camera.gd")
const Registry = preload("res://scripts/logic/machine_registry.gd")
const Painter = preload("res://scripts/game/painter.gd")
const Art = preload("res://scripts/game/cutscene_art.gd")

const SIGN_TEXT_A := "STARLIGHT"
const SIGN_TEXT_B := "ARCADE"
const DOOR_TEXT := "CLOSED"

const WALL := Color(0.055, 0.052, 0.12)
const WALL_SEAM := Color(0.075, 0.07, 0.155)
const CUT := Color(0.17, 0.155, 0.3)
const CABINET := Color(0.085, 0.082, 0.21)
const CABINET_EDGE := Color(0.2, 0.2, 0.48)
const BRICK := Color(0.115, 0.078, 0.125)
const MORTAR := Color(0.075, 0.05, 0.09)
const PCB_GREEN := Color(0.04, 0.26, 0.14)
const TRACE := Color(0.12, 0.55, 0.3)
const PINK := Color(1.0, 0.35, 0.8)
const BOARD_W := 1000.0
## Screen power of a machine that is switched off / already beaten.
const POWER_OFF := 0.04
const POWER_BEATEN := 0.22

const WINDOWS := [Rect2(196, 262, 372, 178), Rect2(712, 262, 372, 178)]
const DOOR := Rect2(604, 316, 72, 184)
const CORD := Color(0.3, 0.3, 0.42)
const WIRE := Color(0.55, 0.46, 0.3)
const CONDUIT := Color(0.06, 0.055, 0.12)

var font: Font
## Every machine's power cord (a curve from its cabinet to its socket) and the
## straight runs of the building's wiring.
var cords: Array = []
var wiring: Array = []
var boards: Dictionary = {}

## The camera (see shot_camera.gd) and the time that drives rain and flicker.
var cam := Vector3(640, 360, 1.0)
var time := 0.0
## 1 = seen from the street (front wall closed), 0 = the cutaway.
var outside := 0.0
## 0..1, how much a lightning flash lights up the sky.
var sky_flash := 0.0
var sign_power := 1.0
## Per machine: how bright its screen and marquee are (0..1) and its colour.
var power := PackedFloat32Array()
var colors: Array = []
## Machines drawn see-through, with their circuit board showing.
var xray: Array = []
## The machine that plays the Pac-Man attract mode while it is on (-1: none).
var attract_cabinet := -1


func _init(shared_font: Font = null) -> void:
	font = shared_font if shared_font != null else ThemeDB.fallback_font
	for i in Registry.count():
		cords.append(Route.cord(i))
	wiring = Route.wiring_runs()
	power.resize(Registry.count())
	power.fill(POWER_OFF)
	for i in Registry.count():
		colors.append(Registry.entry(i).get("color", Color.WHITE))
		boards[i] = _make_board(17 + i * 5)


## World drawing from here on.
func begin(ci: CanvasItem) -> void:
	ci.draw_set_transform(Cam.offset(cam), 0.0, Vector2(cam.z, cam.z))


func end(ci: CanvasItem) -> void:
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_back(ci: CanvasItem) -> void:
	begin(ci)
	_sky(ci)
	_town(ci)
	_rain(ci, 21, 150, 0.26, false)
	_ground(ci)
	_shell(ci)
	_roof(ci)
	_hall(ci)
	_basement(ci)
	_wiring(ci)
	for i in Registry.count():
		_cabinet(ci, i)
	_cords(ci)
	end(ci)


func draw_front(ci: CanvasItem) -> void:
	begin(ci)
	if outside > 0.01:
		_facade(ci)
		_street(ci)
	_rain(ci, 55, 170, 0.34, true)
	end(ci)


## A lit stretch of cable: `pts` in world units.
func lit(ci: CanvasItem, pts: PackedVector2Array, col: Color, strength := 1.0) -> void:
	if pts.size() < 2:
		return
	var m := Cam.mark_scale(cam.z)
	ci.draw_polyline(pts, Color(col, 0.14 * strength), 12.0 * m)
	ci.draw_polyline(pts, Color(col, 0.34 * strength), 6.0 * m)
	ci.draw_polyline(pts, Color(col.lerp(Color.WHITE, 0.45), strength), 2.4 * m)


# ---------------------------------------------------------------- outside

func _sky(ci: CanvasItem) -> void:
	var v := Cam.view_rect(cam).grow(4.0)
	var top := Color(0.012, 0.012, 0.05).lerp(Color(0.42, 0.5, 0.8), sky_flash)
	var low := Color(0.09, 0.068, 0.19).lerp(Color(0.62, 0.7, 0.92), sky_flash)
	var y1 := minf(v.end.y, Plan.GROUND_Y + 2.0)
	if v.position.y >= y1:
		return
	ci.draw_polygon(PackedVector2Array([v.position, Vector2(v.end.x, v.position.y),
			Vector2(v.end.x, y1), Vector2(v.position.x, y1)]), PackedColorArray([top, top, low, low]))
	# Two banks of storm cloud, the far one a shade lighter; each drifts as one
	# mass, so a flash lights it as one.
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for layer in 2:
		var c := Color(0.07, 0.068, 0.15).lerp(Color(0.34, 0.4, 0.66), sky_flash)
		if layer == 1:
			c = Color(0.04, 0.04, 0.095).lerp(Color(0.17, 0.2, 0.4), sky_flash)
		var drift := time * (7.0 + 6.0 * layer)
		for i in 20:
			var x := fposmod(rng.randf_range(0.0, 2000.0) + drift, 2000.0) - 360.0
			var y := rng.randf_range(-190.0, 20.0 + 44.0 * layer)
			ci.draw_circle(Vector2(x, y), rng.randf_range(50.0, 112.0), c)


func _town(ci: CanvasItem) -> void:
	var col := Color(0.03, 0.03, 0.075).lerp(Color(0.1, 0.11, 0.2), sky_flash)
	var g := Plan.GROUND_Y
	_ellipse(ci, Vector2(60.0, g + 6.0), Vector2(420.0, 96.0), col.darkened(0.25))
	_ellipse(ci, Vector2(1290.0, g + 6.0), Vector2(380.0, 120.0), col.darkened(0.25))
	# [x, width, height, roof height, lit window]
	var houses := [[-190, 96, 84, 34, false], [-84, 104, 122, 40, true], [36, 98, 92, 34, false],
			[1146, 92, 104, 36, true], [1250, 112, 134, 44, false], [1376, 96, 88, 30, false]]
	for h in houses:
		var x: float = h[0]
		var w: float = h[1]
		var tall: float = h[2]
		ci.draw_rect(Rect2(x, g - tall, w, tall + 2.0), col)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 6.0, g - tall),
				Vector2(x + w * 0.5, g - tall - h[3]), Vector2(x + w + 6.0, g - tall)]), col)
		ci.draw_rect(Rect2(x + w * 0.7, g - tall - h[3] * 0.9, 9.0, h[3] * 0.7), col)
		if h[4]:
			ci.draw_rect(Rect2(x + w * 0.22, g - tall * 0.62, 13.0, 16.0), Color(1.0, 0.8, 0.42, 0.55))
	# A power pole; its wires sag over to the arcade's roof.
	var pole := Vector2(1196.0, g)
	ci.draw_line(pole, pole + Vector2(0, -246.0), col.lightened(0.06), 4.0)
	ci.draw_line(pole + Vector2(-20.0, -236.0), pole + Vector2(20.0, -236.0), col.lightened(0.06), 3.0)
	for side in [-18.0, 18.0]:
		var from: Vector2 = pole + Vector2(side, -238.0)
		var to := Vector2(1128.0, 150.0)
		var wire := PackedVector2Array()
		for i in 9:
			var k := i / 8.0
			wire.append(from.lerp(to, k) + Vector2(0.0, sin(k * PI) * 16.0))
		ci.draw_polyline(wire, Color(0.02, 0.02, 0.05), 1.2)
	ci.draw_line(Vector2(1128.0, 150.0), Vector2(1128.0, 160.0), Color(0.3, 0.3, 0.42), 3.0)


## Slanted rain. The back layer falls everywhere and is painted over by the
## building; the front layer falls in front of the house only while we stand
## outside.
func _rain(ci: CanvasItem, seed_value: int, count: int, alpha: float, front: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var top := -220.0
	var span := Plan.GROUND_Y + 30.0 - top
	var col := Color(0.55, 0.66, 0.96).lerp(Color.WHITE, sky_flash * 0.5)
	for i in count:
		var x0 := rng.randf_range(-380.0, 1640.0)
		var speed := rng.randf_range(520.0, 780.0)
		var fall := fposmod(rng.randf_range(0.0, span) + time * speed, span)
		var long := rng.randf_range(13.0, 22.0)
		var a := Vector2(x0 - fall * 0.2, top + fall)
		var b := a + Vector2(-0.2, 1.0) * long
		var strength := alpha
		if front:
			if b.y > Plan.GROUND_Y + 14.0:
				continue
			if a.y > Plan.BUILDING.position.y - 6.0 and a.x > Plan.BUILDING.position.x \
					and a.x < Plan.BUILDING.end.x:
				strength *= outside
		if strength > 0.01:
			ci.draw_line(a, b, Color(col, strength), 1.1)


func _ground(ci: CanvasItem) -> void:
	var v := Cam.view_rect(cam).grow(4.0)
	if v.end.y <= Plan.GROUND_Y:
		return
	ci.draw_rect(Rect2(v.position.x, Plan.GROUND_Y, v.size.x, v.end.y - Plan.GROUND_Y),
			Color(0.045, 0.035, 0.055))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 70:
		var p := Vector2(rng.randf_range(-360.0, 1640.0), rng.randf_range(Plan.GROUND_Y + 14.0, 800.0))
		_ellipse(ci, p, Vector2(rng.randf_range(3.0, 9.0), rng.randf_range(2.0, 4.5)),
				Color(0.075, 0.062, 0.09))
	ci.draw_line(Vector2(v.position.x, Plan.GROUND_Y), Vector2(v.end.x, Plan.GROUND_Y),
			Color(0.13, 0.12, 0.2), 2.0)


## The front wall, as seen from the street: bricks, two shop windows, the door.
func _facade(ci: CanvasItem) -> void:
	var o := outside
	var b := Plan.BUILDING
	var brick := BRICK.lerp(Color(0.42, 0.4, 0.6), sky_flash * 0.55)
	# The dark of the closed hall behind the glass.
	ci.draw_rect(Plan.HALL, Color(0.0, 0.0, 0.03, 0.42 * o))
	var pieces := [Rect2(b.position.x, b.position.y, b.size.x, 92.0),
			Rect2(b.position.x, 440.0, 454.0, 60.0), Rect2(676.0, 440.0, 454.0, 60.0),
			Rect2(b.position.x, 262.0, 46.0, 178.0), Rect2(568.0, 262.0, 36.0, 178.0),
			Rect2(604.0, 262.0, 72.0, 54.0), Rect2(676.0, 262.0, 36.0, 178.0),
			Rect2(1084.0, 262.0, 46.0, 178.0)]
	for piece in pieces:
		var r: Rect2 = piece
		ci.draw_rect(r, Color(brick, o))
		var row := 0
		var y := r.position.y + 10.0
		while y < r.end.y - 1.0:
			ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(MORTAR, o), 1.0)
			if r.size.x > 100.0:
				var x := r.position.x + (13.0 if row % 2 == 0 else 26.0)
				while x < r.end.x:
					ci.draw_line(Vector2(x, y - 10.0), Vector2(x, y), Color(MORTAR, o), 1.0)
					x += 26.0
			y += 10.0
			row += 1
	# A painted band under the roof.
	ci.draw_rect(Rect2(b.position.x, 226.0, b.size.x, 22.0), Color(0.07, 0.06, 0.14, o))
	ci.draw_line(Vector2(b.position.x, 226.0), Vector2(b.end.x, 226.0), Color(Art.CYAN, 0.35 * o), 1.5)
	ci.draw_line(Vector2(b.position.x, 248.0), Vector2(b.end.x, 248.0), Color(PINK, 0.35 * o), 1.5)
	var frame := Color(0.24, 0.22, 0.36).lerp(Color(0.6, 0.62, 0.8), sky_flash * 0.5)
	for win in WINDOWS:
		var w: Rect2 = win
		ci.draw_rect(w, Color(0.05, 0.09, 0.2, 0.34 * o))
		for k in 3:
			var x := w.position.x + 60.0 + k * 118.0
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x, w.position.y),
					Vector2(x + 26.0, w.position.y), Vector2(x - 34.0, w.end.y),
					Vector2(x - 60.0, w.end.y)]), Color(0.7, 0.8, 1.0, (0.035 + 0.1 * sky_flash) * o))
		# Drops running down the glass.
		for k in 9:
			var x := w.position.x + 20.0 + k * 41.0
			var y := w.position.y + fposmod(k * 61.0 + time * (26.0 + 7.0 * (k % 3)), w.size.y - 16.0)
			ci.draw_line(Vector2(x, y), Vector2(x, y + 10.0), Color(0.6, 0.7, 1.0, 0.3 * o), 1.0)
		ci.draw_rect(w, Color(frame, o), false, 4.0)
		ci.draw_line(Vector2(w.get_center().x, w.position.y), Vector2(w.get_center().x, w.end.y),
				Color(frame, o), 3.0)
		ci.draw_rect(Rect2(w.position.x - 6.0, w.end.y, w.size.x + 12.0, 5.0), Color(frame, o))
	# The door.
	ci.draw_rect(DOOR, Color(0.1, 0.09, 0.19, o))
	ci.draw_rect(DOOR, Color(frame, o), false, 3.0)
	var glass := Rect2(DOOR.position.x + 9.0, DOOR.position.y + 12.0, DOOR.size.x - 18.0, 110.0)
	ci.draw_rect(glass, Color(0.03, 0.05, 0.12, o))
	ci.draw_rect(glass, Color(frame, o), false, 1.5)
	var tag := Rect2(glass.position.x + 1.0, glass.position.y + 36.0, glass.size.x - 2.0, 14.0)
	ci.draw_rect(tag, Color(0.75, 0.16, 0.2, o))
	ci.draw_string(font, tag.position + Vector2(0.0, 11.0), DOOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER,
			tag.size.x, 8, Color(1.0, 0.95, 0.9, o))
	ci.draw_circle(Vector2(DOOR.end.x - 12.0, DOOR.position.y + 132.0), 2.6, Color(0.8, 0.75, 0.5, o))
	# A lamp over the door.
	var lamp := Vector2(DOOR.get_center().x, DOOR.position.y - 16.0)
	ci.draw_rect(Rect2(lamp.x - 9.0, lamp.y - 4.0, 18.0, 6.0), Color(0.3, 0.28, 0.4, o))
	for k in 4:
		ci.draw_circle(lamp + Vector2(0.0, 4.0), 30.0 - k * 6.0, Color(1.0, 0.8, 0.45, 0.035 * o))
	ci.draw_circle(lamp + Vector2(0.0, 3.0), 3.0, Color(1.0, 0.9, 0.65, o))


func _street(ci: CanvasItem) -> void:
	var o := outside
	var v := Cam.view_rect(cam).grow(4.0)
	var g := Plan.GROUND_Y
	ci.draw_rect(Rect2(v.position.x, g, v.size.x, 16.0), Color(0.13, 0.125, 0.21, o))
	ci.draw_line(Vector2(v.position.x, g + 16.0), Vector2(v.end.x, g + 16.0), Color(0.2, 0.19, 0.3, o), 2.0)
	ci.draw_rect(Rect2(v.position.x, g + 17.0, v.size.x, maxf(0.0, v.end.y - g - 17.0)),
			Color(0.035, 0.035, 0.08, o))
	# The neon sign and the lamp, mirrored in the wet road.
	var flick := _sign_flicker()
	for k in 14:
		var x := 300.0 + k * 28.0 + sin(time * 2.0 + k) * 2.0
		var col := Art.CYAN if k < 8 else PINK
		ci.draw_rect(Rect2(x, g + 22.0, 9.0, 70.0 + 16.0 * sin(k * 1.7)), Color(col, 0.07 * flick * o))
	ci.draw_rect(Rect2(626.0, g + 20.0, 28.0, 54.0), Color(1.0, 0.8, 0.45, 0.07 * o))
	# Puddles and the rings the rain makes in them.
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	for i in 7:
		var c := Vector2(rng.randf_range(-40.0, 1320.0), g + rng.randf_range(34.0, 130.0))
		var rad := Vector2(rng.randf_range(40.0, 90.0), rng.randf_range(5.0, 9.0))
		_ellipse(ci, c, rad, Color(0.09, 0.12, 0.27, 0.5 * o))
	for i in 26:
		var c := Vector2(rng.randf_range(-60.0, 1340.0), g + rng.randf_range(4.0, 150.0))
		var age := fposmod(time * rng.randf_range(1.2, 2.2) + rng.randf(), 1.0)
		ci.draw_arc(c, 2.0 + 9.0 * age, PI, TAU, 8, Color(0.6, 0.7, 1.0, 0.4 * (1.0 - age) * o), 1.0)
	# The street lamp.
	var pole := Vector2(96.0, g)
	ci.draw_rect(Rect2(pole.x - 2.0, 312.0, 4.0, g - 312.0), Color(0.1, 0.1, 0.18, o))
	ci.draw_line(Vector2(pole.x, 314.0), Vector2(pole.x + 26.0, 314.0), Color(0.1, 0.1, 0.18, o), 3.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(pole.x + 16.0, 320.0),
			Vector2(pole.x + 36.0, 320.0), Vector2(pole.x + 96.0, g), Vector2(pole.x - 40.0, g)]),
			Color(1.0, 0.85, 0.5, 0.06 * o))
	ci.draw_rect(Rect2(pole.x + 16.0, 314.0, 20.0, 6.0), Color(1.0, 0.9, 0.6, o))


# --------------------------------------------------------------- building

func _shell(ci: CanvasItem) -> void:
	var b := Plan.BUILDING
	ci.draw_rect(Rect2(b.position.x, b.position.y, b.size.x, Plan.BASEMENT.end.y + 12.0 - b.position.y), CUT)
	ci.draw_rect(Rect2(b.position.x, Plan.GROUND_Y, b.size.x, Plan.BASEMENT.end.y + 12.0 - Plan.GROUND_Y),
			Color(0.13, 0.12, 0.23))
	var edge := Color(0.3, 0.28, 0.5).lerp(Color.WHITE, sky_flash * 0.6)
	ci.draw_rect(Rect2(b.position.x - 12.0, b.position.y - 12.0, b.size.x + 24.0, 13.0),
			Color(0.12, 0.11, 0.23).lerp(Color(0.4, 0.42, 0.6), sky_flash * 0.5))
	ci.draw_line(Vector2(b.position.x - 12.0, b.position.y - 12.0),
			Vector2(b.end.x + 12.0, b.position.y - 12.0), edge, 1.5)


func _sign_flicker() -> float:
	var f := sign_power * (0.86 + 0.14 * sin(time * 31.0))
	if fposmod(time * 0.9, 2.7) < 0.07:
		f *= 0.3
	return f


func _roof(ci: CanvasItem) -> void:
	var roof := Plan.BUILDING.position.y - 12.0
	var metal := Color(0.16, 0.16, 0.3).lerp(Color(0.55, 0.58, 0.75), sky_flash * 0.5)
	# The neon sign on its frame.
	for x in [300.0, 480.0, 660.0]:
		ci.draw_line(Vector2(x, roof), Vector2(x, roof - 12.0), metal, 3.0)
	var board := Rect2(246, 96, 468, 52)
	var flick := _sign_flicker()
	var glow := clampf(flick, 0.0, 1.6)
	for k in 3:
		ci.draw_rect(board.grow(5.0 + 5.0 * k), Color(Art.CYAN.lerp(PINK, 0.4), 0.022 * glow))
	ci.draw_rect(board, Color(0.025, 0.025, 0.06))
	ci.draw_rect(board, metal, false, 2.0)
	var on := clampf(flick, 0.0, 1.0)
	var star := Vector2(board.position.x + 24.0, board.get_center().y)
	var star_pts := PackedVector2Array()
	for i in 8:
		star_pts.append(star + Vector2.from_angle(i * TAU / 8.0 - PI * 0.5) * (12.0 if i % 2 == 0 else 4.0))
	ci.draw_colored_polygon(star_pts, Color(0.2, 0.18, 0.1).lerp(Art.YELLOW, on))
	var at := Vector2(board.position.x + 48.0, board.position.y + 39.0)
	var parts := [[SIGN_TEXT_A, 0.0, Art.CYAN], [SIGN_TEXT_B, (SIGN_TEXT_A.length() + 1) * 24.0, PINK]]
	for part in parts:
		var col: Color = part[2]
		var pos: Vector2 = at + Vector2(part[1], 0.0)
		for dv in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
			ci.draw_string(font, pos + dv, part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(col, 0.16 * glow))
		ci.draw_string(font, pos, part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24,
				Color(0.1, 0.13, 0.2).lerp(col.lerp(Color.WHITE, 0.25), on))
	# An air conditioner and a vent.
	ci.draw_rect(Rect2(790, roof - 22.0, 64, 22), metal.darkened(0.2))
	for k in 5:
		ci.draw_line(Vector2(798.0 + k * 12.0, roof - 18.0), Vector2(798.0 + k * 12.0, roof - 4.0),
				metal.darkened(0.5), 2.0)
	ci.draw_rect(Rect2(884, roof - 18.0, 9, 18), metal.darkened(0.1))
	ci.draw_rect(Rect2(880, roof - 21.0, 17, 4), metal)
	# The lightning rod, its stays and the box the conductor goes into.
	var tip := Plan.ROD_TIP
	for side in [-26.0, 26.0]:
		ci.draw_line(Vector2(tip.x, 104.0), Vector2(tip.x + side, roof), metal.darkened(0.3), 1.0)
	ci.draw_line(Vector2(tip.x, roof), tip, metal.lightened(0.25), 2.4)
	ci.draw_rect(Rect2(tip.x - 8.0, roof - 5.0, 16.0, 5.0), metal)
	ci.draw_circle(tip, 3.2, metal.lightened(0.5))
	var box := Rect2(tip.x + 9.0, roof - 11.0, 16.0, 11.0)
	ci.draw_rect(box, metal.lightened(0.1))
	ci.draw_rect(box, metal.darkened(0.5), false, 1.0)


func _hall(ci: CanvasItem) -> void:
	var h := Plan.HALL
	ci.draw_rect(h, WALL)
	var x := h.position.x + 73.0
	while x < h.end.x - 4.0:
		ci.draw_line(Vector2(x, h.position.y), Vector2(x, h.end.y), WALL_SEAM, 1.5)
		x += 73.0
	# Dark panelling below, with a strip of pink neon along its top.
	ci.draw_rect(Rect2(h.position.x, 452.0, h.size.x, h.end.y - 452.0), Color(0.04, 0.038, 0.09))
	ci.draw_line(Vector2(h.position.x, 452.0), Vector2(h.end.x, 452.0), Color(PINK, 0.2), 1.5)
	# A moulding under the ceiling and the lamps (off for the night).
	ci.draw_rect(Rect2(h.position.x, h.position.y, h.size.x, 5.0), Color(0.11, 0.105, 0.22))
	for lx in [330.0, 640.0, 950.0]:
		ci.draw_rect(Rect2(lx - 18.0, h.position.y + 5.0, 36.0, 4.0), Color(0.14, 0.14, 0.27))
	# The floor: a strip of checkered tiles.
	ci.draw_rect(Rect2(h.position.x, h.end.y - 5.0, h.size.x, 5.0), Color(0.12, 0.11, 0.22))
	var n := 0
	x = h.position.x
	while x < h.end.x:
		if n % 2 == 0:
			ci.draw_rect(Rect2(x, h.end.y - 5.0, minf(12.0, h.end.x - x), 5.0), Color(0.18, 0.16, 0.3))
		x += 12.0
		n += 1
	# The stairwell with its rail.
	var well := Plan.STAIRWELL
	ci.draw_rect(well, Color(0.012, 0.012, 0.035))
	var rail := Color(0.34, 0.36, 0.56)
	ci.draw_line(Vector2(well.position.x, well.position.y), Vector2(well.position.x, well.position.y - 30.0), rail, 2.0)
	ci.draw_line(Vector2(well.position.x, well.position.y - 28.0), Vector2(well.end.x, well.position.y - 28.0), rail, 1.5)
	ci.draw_line(Vector2(well.position.x, well.position.y - 15.0), Vector2(well.end.x, well.position.y - 15.0), rail, 1.0)


func _basement(ci: CanvasItem) -> void:
	var b := Plan.BASEMENT
	ci.draw_rect(b, Color(0.032, 0.03, 0.068))
	var y := b.position.y + 14.0
	while y < b.end.y:
		ci.draw_line(Vector2(b.position.x, y), Vector2(b.end.x, y), Color(0.046, 0.044, 0.094), 1.0)
		y += 14.0
	# Pipes under the ceiling.
	ci.draw_line(Vector2(b.position.x, b.position.y + 5.0), Vector2(b.end.x - 70.0, b.position.y + 5.0),
			Color(0.12, 0.12, 0.22), 3.5)
	ci.draw_line(Vector2(b.position.x, b.position.y + 12.0), Vector2(b.end.x - 190.0, b.position.y + 12.0),
			Color(0.09, 0.09, 0.17), 2.0)
	# The stairs down from the hall.
	var well := Plan.STAIRWELL
	var steps := 9
	var rise := (b.end.y - well.position.y) / steps
	var stair := Color(0.1, 0.095, 0.19)
	for i in steps:
		var x1 := well.end.x - 20.0 * i
		var top := well.position.y + rise * (i + 1)
		ci.draw_rect(Rect2(x1 - 20.0, top, 20.0, b.end.y - top), stair)
		ci.draw_line(Vector2(x1 - 20.0, top), Vector2(x1, top), Color(0.24, 0.22, 0.4), 1.5)
	# The fuse box.
	var fuse := Rect2(826, 580, 46, 60)
	ci.draw_line(Vector2(fuse.get_center().x, b.position.y + 5.0), Vector2(fuse.get_center().x, fuse.position.y),
			Color(0.12, 0.12, 0.22), 3.0)
	ci.draw_rect(fuse, Color(0.2, 0.2, 0.3))
	ci.draw_rect(fuse, Color(0.35, 0.35, 0.5), false, 1.5)
	var fc := fuse.get_center()
	ci.draw_colored_polygon(PackedVector2Array([fc + Vector2(3, -17), fc + Vector2(-8, 3),
			fc + Vector2(-1, 3), fc + Vector2(-4, 17), fc + Vector2(8, -4), fc + Vector2(1, -4)]),
			Art.YELLOW.darkened(0.25))
	# Old broken machines and crates.
	_dead_cabinet(ci, Vector2(292.0, b.end.y), -0.13)
	_dead_cabinet(ci, Vector2(716.0, b.end.y), 0.08)
	ci.draw_rect(Rect2(372, b.end.y - 34.0, 38, 34), Color(0.1, 0.085, 0.11))
	ci.draw_rect(Rect2(372, b.end.y - 34.0, 38, 34), Color(0.17, 0.14, 0.17), false, 1.5)
	ci.draw_rect(Rect2(412, b.end.y - 24.0, 28, 24), Color(0.09, 0.075, 0.1))
	ci.draw_rect(Rect2(412, b.end.y - 24.0, 28, 24), Color(0.17, 0.14, 0.17), false, 1.5)
	ci.draw_line(Vector2(b.position.x, b.end.y), Vector2(b.end.x, b.end.y), Color(0.14, 0.13, 0.24), 2.0)


## A machine nobody will ever switch on again, leaning in the basement.
func _dead_cabinet(ci: CanvasItem, base: Vector2, lean: float) -> void:
	ci.draw_set_transform(Cam.to_screen(base, cam), lean, Vector2(cam.z, cam.z))
	var body := Color(0.06, 0.058, 0.12)
	ci.draw_rect(Rect2(-42, -128, 84, 128), body)
	ci.draw_rect(Rect2(-42, -128, 84, 128), Color(0.11, 0.105, 0.2), false, 1.0)
	ci.draw_rect(Rect2(-30, -98, 60, 42), Color(0.02, 0.02, 0.045))
	ci.draw_polyline(PackedVector2Array([Vector2(-30, -90), Vector2(-8, -78), Vector2(-14, -66),
			Vector2(10, -56)]), Color(0.16, 0.16, 0.26), 1.0)
	ci.draw_rect(Rect2(-36, -122, 72, 14), Color(0.035, 0.035, 0.075))
	begin(ci)


# --------------------------------------------------------------- machines

func _cabinet(ci: CanvasItem, i: int) -> void:
	var r := Plan.cabinet_rect(i)
	var col: Color = colors[i]
	var p: float = power[i]
	var burnt := Registry.in_basement(i)
	var see := xray.has(i)
	var cx := r.get_center().x
	# What its screen throws on the wall and the floor.
	if p > 0.1:
		for k in 4:
			_ellipse(ci, Plan.screen_rect(i).get_center(), Vector2(118.0 - k * 20.0, 96.0 - k * 16.0),
					Color(col, 0.022 * p))
			_ellipse(ci, Vector2(cx, r.end.y + 1.0), Vector2(86.0 - k * 14.0, 6.0 - k), Color(col, 0.06 * p))
	var body := Color(0.075, 0.062, 0.09) if burnt else CABINET
	ci.draw_rect(r, body)
	ci.draw_rect(Rect2(r.position.x, r.position.y, 5.0, r.size.y), body.darkened(0.3))
	ci.draw_rect(Rect2(r.end.x - 5.0, r.position.y, 5.0, r.size.y), body.lightened(0.06))
	ci.draw_rect(Rect2(r.position.x - 2.0, r.end.y - 4.0, r.size.x + 4.0, 4.0), body.darkened(0.5))
	ci.draw_rect(r, CABINET_EDGE.lerp(col, 0.25 * p), false, 1.2)

	# The marquee with the machine's name.
	var m := Plan.marquee_rect(i)
	ci.draw_rect(m, Color(0.02, 0.02, 0.05).lerp(Color(col.r * 0.4, col.g * 0.4, col.b * 0.4), p))
	ci.draw_string(font, m.position + Vector2(0.0, 13.0), str(Registry.entry(i).get("name", "")),
			HORIZONTAL_ALIGNMENT_CENTER, m.size.x, 8, Color(col.lerp(Color.WHITE, 0.3 * p), 0.3 + 0.7 * p))

	# The screen.
	var s := Plan.screen_rect(i)
	ci.draw_rect(s.grow(5.0), Color(0.02, 0.02, 0.05))
	if i == attract_cabinet and p >= 0.9:
		var unit := s.size.x / 300.0
		ci.draw_set_transform(Cam.to_screen(s.position, cam), 0.0, Vector2(unit, unit) * cam.z)
		draw_attract(ci, Rect2(Vector2.ZERO, s.size / unit), time)
		begin(ci)
	elif p >= 0.9:
		ci.draw_rect(s, Color(col.r * 0.13, col.g * 0.13, col.b * 0.13))
		for k in 6:
			var level := 0.2 + 0.6 * absf(sin(time * 2.2 + k * 1.3 + i))
			var bx := s.position.x + 8.0 + k * 10.6
			ci.draw_rect(Rect2(bx, s.end.y - 5.0 - 38.0 * level, 6.0, 38.0 * level), col)
	else:
		ci.draw_rect(s, Color(0.012, 0.012, 0.03).lerp(Color(col.r * 0.55, col.g * 0.55, col.b * 0.55), p))
	ci.draw_line(s.position + Vector2(6.0, 4.0), s.position + Vector2(22.0, 4.0), Color(1, 1, 1, 0.07), 1.0)
	if burnt:
		ci.draw_polyline(PackedVector2Array([s.position + Vector2(8, 0), s.position + Vector2(26, 20),
				s.position + Vector2(20, 30), s.position + Vector2(40, 50)]), Color(0.3, 0.3, 0.4, 0.7), 1.0)
		for spot in [Vector2(14, 60), Vector2(92, 96), Vector2(30, 26)]:
			ci.draw_circle(r.position + spot, 9.0, Color(0.02, 0.015, 0.02, 0.55))

	# Control panel: stick and buttons.
	ci.draw_rect(Rect2(r.position.x + 2.0, r.position.y + 94.0, r.size.x - 4.0, 11.0), body.lightened(0.09))
	var stick := Vector2(r.position.x + 32.0, r.position.y + 95.0)
	ci.draw_line(stick, stick + Vector2(0, -7), Color(0.5, 0.5, 0.6), 1.6)
	ci.draw_circle(stick + Vector2(0, -8), 2.8, Color(0.8, 0.12, 0.12))
	ci.draw_circle(Vector2(r.position.x + 66.0, r.position.y + 99.0), 2.3, Color(0.9, 0.8, 0.1))
	ci.draw_circle(Vector2(r.position.x + 77.0, r.position.y + 99.0), 2.3, Color(0.2, 0.5, 0.9))

	if see:
		# See-through: the circuit board, its plug and the cord up to the top.
		var hole := Rect2(r.position.x + 5.0, r.position.y + 107.0, r.size.x - 10.0, 38.0)
		ci.draw_rect(hole, Color(0.01, 0.025, 0.03))
		_board(ci, i)
		ci.draw_rect(hole, Color(Art.CYAN, 0.3), false, 0.8)
		var cord := Plan.inner_wire(i).slice(Plan.TRACE_UV.size() - 1)
		ci.draw_polyline(cord, Color(0.01, 0.01, 0.03), 3.4)
		ci.draw_polyline(cord, Color(0.3, 0.3, 0.42), 1.8)
	else:
		var coin := Rect2(cx - 15.0, r.position.y + 113.0, 30.0, 30.0)
		ci.draw_rect(coin, body.darkened(0.35))
		ci.draw_rect(coin, CABINET_EDGE.darkened(0.3), false, 1.0)
		for side in [-6.0, 6.0]:
			ci.draw_rect(Rect2(cx + side - 2.0, coin.position.y + 8.0, 4.0, 8.0),
					Color(0.25, 0.06, 0.05).lerp(Color(1.0, 0.35, 0.2), p))
	# Where the cord leaves the cabinet.
	var g := Plan.grommet(i)
	ci.draw_rect(Rect2(g.x - 2.5, g.y - 3.0, 3.5, 6.0), Color(0.02, 0.02, 0.05))


## What the Pac-Man machine shows in attract mode: Pac-Man chased by the
## ghosts, then chasing them after a power pellet. Drawn into `rect`, which is
## 300 wide.
func draw_attract(ci: CanvasItem, rect: Rect2, t: float) -> void:
	ci.draw_rect(rect, Color.BLACK)
	var blue := Color(0.13, 0.13, 0.87)
	ci.draw_rect(Rect2(rect.position + Vector2(8, 10), Vector2(rect.size.x - 16, 4)), blue)
	ci.draw_rect(Rect2(rect.position + Vector2(8, rect.size.y - 14), Vector2(rect.size.x - 16, 4)), blue)
	ci.draw_rect(Rect2(rect.position + Vector2(8, 10), Vector2(4, rect.size.y - 20)), blue)
	ci.draw_rect(Rect2(rect.end - Vector2(12, rect.size.y - 10), Vector2(4, rect.size.y - 20)), blue)
	ci.draw_rect(Rect2(rect.position + Vector2(40, 54), Vector2(rect.size.x - 80, 4)), blue)
	ci.draw_rect(Rect2(rect.position + Vector2(40, rect.size.y - 58), Vector2(rect.size.x - 80, 4)), blue)
	ci.draw_string(font, rect.position + Vector2(0, 38), "1UP  HIGH SCORE", HORIZONTAL_ALIGNMENT_CENTER,
			rect.size.x, 8, Color(0.9, 0.9, 1.0))
	var y := rect.position.y + rect.size.y * 0.5
	var phase := fposmod(t, 8.0)
	var forward := phase < 4.0
	var u := fposmod(phase, 4.0) / 4.0
	var span := rect.size.x + 160.0
	var x0 := rect.position.x - 80.0
	var cols := [Color(1, 0, 0), Color(1, 0.72, 1), Color(0, 1, 1), Color(1, 0.72, 0.32)]
	for i in 8:
		var dx := rect.position.x + 24.0 + i * 34.0
		if forward and dx > x0 + u * span:
			ci.draw_circle(Vector2(dx, y), 2.5, Color(1, 0.85, 0.7))
		elif not forward and dx < x0 + (1.0 - u) * span:
			ci.draw_circle(Vector2(dx, y), 2.5, Color(1, 0.85, 0.7))
	ci.draw_circle(Vector2(rect.position.x + 24, y - 30), 6, Color(1, 0.85, 0.7))
	var px := x0 + (u if forward else 1.0 - u) * span
	var dir := Vector2.RIGHT if forward else Vector2.LEFT
	var mouth := absf(sin(t * 12.0))
	var r := 13.0
	if px > rect.position.x + r and px < rect.end.x - r:
		Painter.critter(ci, Vector2(px, y), r, dir, t, mouth, Art.YELLOW, Painter.EYE_WHITE, Painter.PUPIL_DARK)
	for i in 4:
		var gx := px - dir.x * (44.0 + i * 34.0) if forward else px + 44.0 + i * 34.0
		if gx > rect.position.x + r and gx < rect.end.x - r:
			if forward:
				Painter.spirit(ci, Vector2(gx, y), r, dir, t + i, cols[i], Painter.EYE_WHITE, Painter.PUPIL_DARK)
			else:
				Painter.scared(ci, Vector2(gx, y), r, t + i, false)


## Random traces and chips for a board, in shares of its size.
func _make_board(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var traces: Array = []
	var chips: Array = []
	var dirs := [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP,
			Vector2(1, 1).normalized(), Vector2(-1, 1).normalized()]
	for i in 30:
		var p := Vector2(rng.randf_range(0.04, 0.96), rng.randf_range(0.08, 0.92))
		var pts := PackedVector2Array([p])
		for k in rng.randi_range(2, 4):
			var dir: Vector2 = dirs[rng.randi() % dirs.size()]
			p += Vector2(dir.x * rng.randf_range(0.04, 0.13), dir.y * rng.randf_range(0.1, 0.32))
			p = Vector2(clampf(p.x, 0.02, 0.98), clampf(p.y, 0.05, 0.95))
			pts.append(p)
		traces.append(pts)
	for i in 6:
		chips.append(Rect2(rng.randf_range(0.05, 0.84), rng.randf_range(0.08, 0.7),
				rng.randf_range(0.05, 0.1), rng.randf_range(0.12, 0.2)))
	return {"traces": traces, "chips": chips}


## The circuit board of a see-through cabinet. Small in the wide shots, so the
## fine print is left out there.
func _board(ci: CanvasItem, i: int) -> void:
	var b := Plan.board_rect(i)
	var unit := b.size.x / BOARD_W
	var detail := unit * cam.z            # screen pixels per board unit
	var size := Vector2(BOARD_W, b.size.y / unit)
	ci.draw_set_transform(Cam.to_screen(b.position, cam), 0.0, Vector2(detail, detail))
	ci.draw_rect(Rect2(Vector2.ZERO, size), PCB_GREEN)
	ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.4, 0.22), false, 6.0)
	var data: Dictionary = boards[i]
	if detail > 0.22:
		for tr in data["traces"]:
			var pts := PackedVector2Array()
			for uv in (tr as PackedVector2Array):
				pts.append(uv * size)
			ci.draw_polyline(pts, Color(TRACE, 0.55), 3.0)
			ci.draw_circle(pts[0], 5.0, Color(0.8, 0.7, 0.3, 0.7))
			ci.draw_circle(pts[pts.size() - 1], 5.0, Color(0.8, 0.7, 0.3, 0.7))
		for chip in data["chips"]:
			var c := Rect2((chip as Rect2).position * size, (chip as Rect2).size * size)
			ci.draw_rect(c, Color(0.05, 0.06, 0.07))
			ci.draw_rect(c, Color(0.3, 0.32, 0.35), false, 2.0)
			var x := c.position.x + 6.0
			while x < c.end.x - 4.0:
				ci.draw_line(Vector2(x, c.position.y - 5), Vector2(x, c.position.y), Color(0.7, 0.7, 0.75), 2.5)
				ci.draw_line(Vector2(x, c.end.y), Vector2(x, c.end.y + 5), Color(0.7, 0.7, 0.75), 2.5)
				x += 12.0
	# The trace from the CPU to the plug: the way in and out.
	var route := PackedVector2Array()
	for uv in Plan.TRACE_UV:
		route.append((uv as Vector2) * size)
	ci.draw_polyline(route, Color(TRACE, 0.9), 6.0 if detail > 0.22 else 16.0)
	var cpu := Rect2(route[0] - Vector2(50, 50), Vector2(100, 100))
	ci.draw_rect(cpu.grow(7.0), Color(0.02, 0.1, 0.06))
	ci.draw_rect(cpu, Color(0.06, 0.07, 0.09))
	ci.draw_rect(cpu, Color(0.55, 0.6, 0.65), false, 3.0)
	if detail > 0.45:
		ci.draw_string(font, cpu.position + Vector2(0, 58), "CPU", HORIZONTAL_ALIGNMENT_CENTER, 100, 16,
				Color(0.6, 0.65, 0.7))
	var plug := Rect2(size.x - 46.0, route[route.size() - 1].y - 34.0, 46.0, 68.0)
	ci.draw_rect(plug, Color(0.12, 0.12, 0.18))
	ci.draw_rect(plug, Color(0.5, 0.5, 0.6), false, 3.0)
	ci.draw_rect(Rect2(plug.position + Vector2(10, 18), Vector2(26, 8)), Color(0.85, 0.75, 0.3))
	ci.draw_rect(Rect2(plug.position + Vector2(10, 42), Vector2(26, 8)), Color(0.85, 0.75, 0.3))
	begin(ci)


# ------------------------------------------------------- wiring and cords

## The building's wiring, seen through wall and floor: a channel with a wire
## in it where it runs through the cut (roof slab, outer wall, the slab under
## the hall), a dashed line where it runs inside a room's back wall, and a
## little box wherever a conduit leaves the trunk.
func _wiring(ci: CanvasItem) -> void:
	for n in wiring.size():
		var run: PackedVector2Array = wiring[n]
		if n < 2:
			ci.draw_polyline(run, Color(0.25, 0.23, 0.4), 6.4)
			ci.draw_polyline(run, CONDUIT, 5.0)
			ci.draw_polyline(run, Color(WIRE, 0.8), 1.3)
			continue
		for k in range(1, run.size()):
			_dashed(ci, run[k - 1], run[k], Color(WIRE, 0.6), 1.2)
		ci.draw_rect(Rect2(run[0] - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(0.3, 0.3, 0.44))
		ci.draw_rect(Rect2(run[0] - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), WIRE)
	var corner := Vector2(Plan.RISER_X, Plan.TRUNK_Y)
	ci.draw_rect(Rect2(corner - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), Color(0.3, 0.3, 0.44))


func _dashed(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, width: float) -> void:
	var total := a.distance_to(b)
	var dir := (b - a).normalized()
	var d := 0.0
	while d < total:
		ci.draw_line(a + dir * d, a + dir * minf(d + 4.0, total), col, width)
		d += 7.0


## Every machine's wall socket and the short cord that lies between the two.
func _cords(ci: CanvasItem) -> void:
	for i in cords.size():
		var s := Plan.socket(i)
		var plate := Rect2(s.x - 5.0, s.y - 7.0, 10.0, 13.0)
		ci.draw_rect(plate, Color(0.62, 0.62, 0.74))
		ci.draw_rect(plate, Color(0.25, 0.25, 0.38), false, 1.0)
		ci.draw_rect(Rect2(s.x - 2.5, s.y - 4.5, 1.6, 3.0), Color(0.1, 0.1, 0.18))
		ci.draw_rect(Rect2(s.x + 0.9, s.y - 4.5, 1.6, 3.0), Color(0.1, 0.1, 0.18))
		var pts: PackedVector2Array = cords[i]
		ci.draw_polyline(pts, Color(0.008, 0.008, 0.025), 4.4)
		ci.draw_polyline(pts, CORD, 2.4)
		# The plug.
		ci.draw_rect(Rect2(s.x - 3.5, s.y - 1.0, 7.0, 6.0), Color(0.1, 0.1, 0.17))
		ci.draw_rect(Rect2(s.x - 3.5, s.y - 1.0, 7.0, 6.0), CORD, false, 0.8)


func _ellipse(ci: CanvasItem, c: Vector2, rad: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * rad.x, sin(a) * rad.y))
	ci.draw_colored_polygon(pts, col)
