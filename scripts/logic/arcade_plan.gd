extends RefCounted
## Where things stand in the Starlight Arcade as the cinematics show it: a
## side-on cutaway of the building. Roof with the lightning rod on top, the
## main hall with machines 1..6 in a row, the basement with the last machine.
## Every machine has its own wall socket beside it; the sockets hang on the
## building's wiring, which runs inside the walls and the floor.
## Data only; scripts/game/arcade_view.gd draws it and
## scripts/logic/cable_route.gd lays the cords and the wiring through it.
##
## World units are the pixels of a 1280 x 720 picture at zoom 1: x runs right,
## y runs down, the street is at GROUND_Y.

const Registry = preload("res://scripts/logic/machine_registry.gd")

const SCREEN := Vector2(1280, 720)
## Street level; the hall floor is on it.
const GROUND_Y := 500.0
## Outer walls, from the roof line down to the street.
const BUILDING := Rect2(150, 170, 980, 330)
const HALL := Rect2(166, 184, 948, 316)
const BASEMENT := Rect2(166, 522, 948, 176)
## The opening in the hall floor where the stairs go down.
const STAIRWELL := Rect2(1056, 500, 54, 22)
## The lightning rod on the roof: where the strike lands and where it is bolted on.
const ROD_TIP := Vector2(1010, 60)
const ROD_BASE := Vector2(1010, 158)
## Where the rod's conductor ends: in the wiring inside the roof slab.
const ROOF_ENTRY := Vector2(1010, 177)
## The building's wiring. It comes down inside the right outer wall (RISER_X)
## and runs under the hall floor, in the slab between hall and basement
## (TRUNK_Y); from there one conduit goes to every socket.
const RISER_X := 1122.0
const TRUNK_Y := 511.0
## A socket sits this far from its cabinet's lower right corner, on the wall.
const SOCKET_OFFSET := Vector2(16, -30)
## The conduit to a socket runs this far beside it inside the wall, so a cord
## never lies across it.
const CONDUIT_OFFSET := 11.0
## How high above the floor the cord leaves a cabinet.
const CORD_EXIT_HEIGHT := 8.0

## The machine everything started in (and where the last transition ends).
const HOME := 0
const CABINET_SIZE := Vector2(108, 150)
## Centre of machine 1 and the distance from one hall machine to the next.
const HALL_FIRST_X := 240.0
const HALL_STEP := 146.0
## Centre of the basement machine.
const BASEMENT_X := 520.0

## The trace on a cabinet's circuit board from its CPU to its power plug, as
## shares of the board's width and height.
const TRACE_UV := [Vector2(0.26, 0.5), Vector2(0.38, 0.5), Vector2(0.45, 0.26),
		Vector2(0.64, 0.26), Vector2(0.71, 0.74), Vector2(0.86, 0.74), Vector2(0.92, 0.5),
		Vector2(1.0, 0.5)]


static func has_cabinet(index: int) -> bool:
	return index >= 0 and index < Registry.count()


## The cabinet a transition ends in: `to_index` itself, or HOME when there is
## no next machine (-1, after the last one).
static func destination(to_index: int) -> int:
	return to_index if has_cabinet(to_index) else HOME


## The whole cabinet of machine `index`, standing on its floor (an empty
## rectangle when there is no such machine).
static func cabinet_rect(index: int) -> Rect2:
	if not has_cabinet(index):
		return Rect2()
	if Registry.in_basement(index):
		return Rect2(BASEMENT_X - CABINET_SIZE.x * 0.5, BASEMENT.end.y - CABINET_SIZE.y,
				CABINET_SIZE.x, CABINET_SIZE.y)
	return Rect2(HALL_FIRST_X + HALL_STEP * index - CABINET_SIZE.x * 0.5,
			GROUND_Y - CABINET_SIZE.y, CABINET_SIZE.x, CABINET_SIZE.y)


## The lit name strip at the top of a cabinet.
static func marquee_rect(index: int) -> Rect2:
	var r := cabinet_rect(index)
	return Rect2(r.position.x + 6.0, r.position.y + 7.0, 96.0, 18.0)


static func screen_rect(index: int) -> Rect2:
	var r := cabinet_rect(index)
	return Rect2(r.position.x + 18.0, r.position.y + 36.0, 72.0, 50.0)


## The circuit board in the cabinet's lower half.
static func board_rect(index: int) -> Rect2:
	var r := cabinet_rect(index)
	return Rect2(r.position.x + 10.0, r.position.y + 110.0, 86.0, 32.0)


## The chip on the board Pac-Man dives into.
static func cpu(index: int) -> Vector2:
	var b := board_rect(index)
	return b.position + (TRACE_UV[0] as Vector2) * b.size


## Where the board's trace ends: the power plug on the board's edge.
static func board_plug(index: int) -> Vector2:
	var b := board_rect(index)
	return b.position + (TRACE_UV[TRACE_UV.size() - 1] as Vector2) * b.size


## Where the power cord leaves the cabinet: a hole low in its right side.
static func grommet(index: int) -> Vector2:
	var r := cabinet_rect(index)
	return Vector2(r.end.x, r.end.y - CORD_EXIT_HEIGHT)


## The machine's own wall socket: beside it, a little above the floor.
static func socket(index: int) -> Vector2:
	var r := cabinet_rect(index)
	return Vector2(r.end.x, r.end.y) + SOCKET_OFFSET


## Where the conduit of the machine's socket turns down (or, in the basement,
## up) inside the wall: level with the socket, beside it.
static func elbow(index: int) -> Vector2:
	return socket(index) + Vector2(CONDUIT_OFFSET, 0.0)


## Where that conduit meets the trunk under the hall floor.
static func junction(index: int) -> Vector2:
	return Vector2(elbow(index).x, TRUNK_Y)


## The way through a cabinet from its CPU out to the grommet: along the board's
## trace to the plug, then down the inside of the cabinet to the hole in its
## side. The first TRACE_UV.size() points are on the board.
static func inner_wire(index: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if not has_cabinet(index):
		return pts
	var b := board_rect(index)
	for uv in TRACE_UV:
		pts.append(b.position + (uv as Vector2) * b.size)
	var g := grommet(index)
	var duct := b.end.x + 6.0
	pts.append(Vector2(duct, board_plug(index).y))
	pts.append(Vector2(duct, g.y))
	pts.append(g)
	return pts
