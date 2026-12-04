extends RefCounted
## How the electricity gets around the Starlight Arcade, and the routes the
## energy takes in the cinematics. Data only, deterministic: the same machines
## always give the same route. Positions are world units of
## scripts/logic/arcade_plan.gd.
##
## Every machine is plugged into its own wall socket with its own short cord:
##   cord(index)      from the hole in the cabinet's side, over the floor with
##                    a slight wave, up into the socket beside it
## No cord goes anywhere else, and no two cords touch. The sockets are linked
## by the building's wiring, which lies inside the walls and the floor and
## runs straight and square:
##   the conductor    from the lightning rod into the roof slab, across to the
##                    right outer wall and down inside it
##   the trunk        under the hall floor, in the slab above the basement
##   a conduit        from the trunk to every socket: up the hall wall, or
##                    down the basement wall for the last machine
##
## What the cinematics ask for:
##   between(from, to)  out of one cabinet and into another: its cord, the
##                      wiring from socket to socket, the other machine's cord
##   journey(from, to)  the same, from CPU to CPU (through both cabinets)
##   strike()           from the tip of the lightning rod to machine 1's CPU
## `to` may be -1 (no next machine): the route then leads back to machine 1.
## The rest are helpers to walk along a polyline (`point_at`, `head`, ...).

const Plan = preload("res://scripts/logic/arcade_plan.gd")
const Registry = preload("res://scripts/logic/machine_registry.gd")

## Curve points per control point of a cord.
const SMOOTH_STEPS := 8
## No cord is longer than this.
const CORD_MAX_LENGTH := 80.0
## Crossings this close to the end of a line are a plug in its socket, not a
## crossing.
const END_CLEARANCE := 3.0


# ------------------------------------------------------------------ cords

## The control points of a machine's power cord, from the cabinet to its
## socket (none for a machine that is not there). It comes out just above the
## floor, lies on it for a hand's width and climbs to the plug: a slight wave,
## a little different for every machine.
static func cord_points(index: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if not Plan.has_cabinet(index):
		return pts
	var g := Plan.grommet(index)
	var s := Plan.socket(index)
	var floor_y := Plan.cabinet_rect(index).end.y
	var span := s.x - g.x
	var n := _nudge(index, 0, 1.2)
	var m := _nudge(index, 1, 1.2)
	pts.append(g)
	pts.append(Vector2(g.x + span * 0.22, floor_y - 3.6))
	pts.append(Vector2(g.x + span * 0.48 + n.x, floor_y - 2.4))
	pts.append(Vector2(g.x + span * 0.78 + m.x, floor_y - 4.2 + n.y * 0.4))
	pts.append(Vector2(s.x + 1.8, lerpf(floor_y, s.y, 0.42) + m.y))
	pts.append(Vector2(s.x - 1.2, s.y + 8.0))
	pts.append(s)
	return pts


## A machine's power cord as a smooth curve, from its grommet to its socket.
static func cord(index: int) -> PackedVector2Array:
	return smooth(cord_points(index))


# ----------------------------------------------------------------- wiring

## The conduit of a machine's socket: [socket, elbow, junction with the trunk].
static func conduit(index: int) -> PackedVector2Array:
	if not Plan.has_cabinet(index):
		return PackedVector2Array()
	return PackedVector2Array([Plan.socket(index), Plan.elbow(index), Plan.junction(index)])


## The wiring inside walls and floor from the socket of machine `from` to the
## socket of machine `to`: down (or up) its conduit, along the trunk, up (or
## down) the other conduit. Empty when there is no such way.
static func wiring(from: int, to: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var goal := Plan.destination(to)
	if not Plan.has_cabinet(from) or from == goal:
		return pts
	pts = conduit(from)
	var back := conduit(goal)
	back.reverse()
	_extend(pts, back)
	return pts


## The wiring from the tip of the lightning rod to machine 1's socket: down
## the rod, through the roof slab to the right wall, down inside the wall and
## along the trunk.
static func feed() -> PackedVector2Array:
	var pts := PackedVector2Array([Plan.ROD_TIP, Plan.ROD_BASE, Plan.ROOF_ENTRY,
			Vector2(Plan.RISER_X, Plan.ROOF_ENTRY.y), Vector2(Plan.RISER_X, Plan.TRUNK_Y)])
	var back := conduit(Plan.HOME)
	back.reverse()
	_extend(pts, back)
	return pts


## All the fixed wiring of the building, for drawing: the conductor from the
## rod's foot to the trunk, the trunk, then one conduit per machine (trunk to
## socket). Every run is straight and square.
static func wiring_runs() -> Array:
	var left := Plan.RISER_X
	for i in Registry.count():
		left = minf(left, Plan.junction(i).x)
	var runs := [
		PackedVector2Array([Plan.ROD_BASE, Plan.ROOF_ENTRY, Vector2(Plan.RISER_X, Plan.ROOF_ENTRY.y),
				Vector2(Plan.RISER_X, Plan.TRUNK_Y)]),
		PackedVector2Array([Vector2(left, Plan.TRUNK_Y), Vector2(Plan.RISER_X, Plan.TRUNK_Y)]),
	]
	for i in Registry.count():
		var one := conduit(i)
		one.reverse()
		runs.append(one)
	return runs


# ----------------------------------------------------------------- routes

## The way out of machine `from` and into machine `to`, from grommet to
## grommet: its own cord, the wiring between the two sockets, the other
## machine's own cord. Empty when there is no such way.
static func between(from: int, to: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var inside := wiring(from, to)
	if inside.is_empty():
		return pts
	pts = cord(from)
	_extend(pts, inside)
	var last := cord(Plan.destination(to))
	last.reverse()
	_extend(pts, last)
	return pts


## The whole trip of a transition: from the CPU of machine `from` through its
## cabinet, cord and socket, along the wiring, into the CPU of machine `to`.
static func journey(from: int, to: int) -> PackedVector2Array:
	var cable := between(from, to)
	if cable.is_empty():
		return cable
	var pts := Plan.inner_wire(from)
	_extend(pts, cable)
	var inside := Plan.inner_wire(Plan.destination(to))
	inside.reverse()
	_extend(pts, inside)
	return pts


## The way of the lightning: from the tip of the rod along the wiring to
## machine 1's socket, along its cord into the cabinet, down to its CPU.
static func strike() -> PackedVector2Array:
	var pts := feed()
	var last := cord(Plan.HOME)
	last.reverse()
	_extend(pts, last)
	var inside := Plan.inner_wire(Plan.HOME)
	inside.reverse()
	_extend(pts, inside)
	return pts


# ------------------------------------------------------------- polylines

## A smooth curve through the control points (Catmull-Rom); starts and ends
## exactly on the first and the last of them.
static func smooth(ctrl: PackedVector2Array, steps := SMOOTH_STEPS) -> PackedVector2Array:
	var n := ctrl.size()
	if n < 3 or steps < 2:
		return ctrl.duplicate()
	var out := PackedVector2Array()
	for i in n - 1:
		var before := ctrl[maxi(i - 1, 0)]
		var after := ctrl[mini(i + 2, n - 1)]
		for s in steps:
			out.append(ctrl[i].cubic_interpolate(ctrl[i + 1], before, after, float(s) / steps))
	out.append(ctrl[n - 1])
	return out


static func length(pts: PackedVector2Array) -> float:
	var sum := 0.0
	for i in range(1, pts.size()):
		sum += pts[i].distance_to(pts[i - 1])
	return sum


## The point at share `k` (0..1) of a polyline's length.
static func point_at(pts: PackedVector2Array, k: float) -> Vector2:
	if pts.is_empty():
		return Vector2.ZERO
	if k <= 0.0:
		return pts[0]
	if k >= 1.0:
		return pts[pts.size() - 1]
	var left := k * length(pts)
	for i in range(1, pts.size()):
		var seg := pts[i].distance_to(pts[i - 1])
		if left <= seg and seg > 0.0:
			return pts[i - 1].lerp(pts[i], left / seg)
		left -= seg
	return pts[pts.size() - 1]


## The polyline from its start up to share `k` (0..1) of its length.
static func head(pts: PackedVector2Array, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if pts.is_empty():
		return out
	out.append(pts[0])
	if k <= 0.0:
		return out
	var left := minf(k, 1.0) * length(pts)
	for i in range(1, pts.size()):
		var seg := pts[i].distance_to(pts[i - 1])
		if left >= seg:
			out.append(pts[i])
			left -= seg
		else:
			if seg > 0.0 and left > 0.0:
				out.append(pts[i - 1].lerp(pts[i], left / seg))
			break
	return out


## The share of the polyline's length that lies before its point `index`.
static func share_at(pts: PackedVector2Array, index: int) -> float:
	var total := length(pts)
	if total <= 0.0 or index <= 0:
		return 0.0
	if index >= pts.size() - 1:
		return 1.0
	return length(pts.slice(0, index + 1)) / total


## The smallest rectangle around all the points.
static func bounds(pts: PackedVector2Array) -> Rect2:
	if pts.is_empty():
		return Rect2()
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	return r


## How often two polylines cross. Meeting points within END_CLEARANCE of an end
## of either line are left out.
static func crossings(a: PackedVector2Array, b: PackedVector2Array) -> int:
	if a.size() < 2 or b.size() < 2 or not bounds(a).grow(1.0).intersects(bounds(b)):
		return 0
	var ends := [a[0], a[a.size() - 1], b[0], b[b.size() - 1]]
	var count := 0
	for i in range(1, a.size()):
		var box := Rect2(a[i - 1], Vector2.ZERO).expand(a[i]).grow(0.5)
		for j in range(1, b.size()):
			if not box.intersects(Rect2(b[j - 1], Vector2.ZERO).expand(b[j]).grow(0.5)):
				continue
			var hit = Geometry2D.segment_intersects_segment(a[i - 1], a[i], b[j - 1], b[j])
			if hit == null:
				continue
			var near_end := false
			for e in ends:
				near_end = near_end or (hit as Vector2).distance_to(e) < END_CLEARANCE
			if not near_end:
				count += 1
	return count


# ---------------------------------------------------------------- inside

## Appends `more` to `pts`, leaving out a first point that repeats the last.
static func _extend(pts: PackedVector2Array, more: PackedVector2Array) -> void:
	for i in more.size():
		if i == 0 and not pts.is_empty() and pts[pts.size() - 1].is_equal_approx(more[0]):
			continue
		pts.append(more[i])


## A small, repeatable nudge for control point `n` of cord `key`: no two
## cords lie quite alike.
static func _nudge(key: int, n: int, amount := 7.0) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (key + 1) + 131 * n
	return Vector2(rng.randf_range(-amount, amount), rng.randf_range(-amount, amount))
