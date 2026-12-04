extends RefCounted
## The main hall: floor grid, what blocks Neon, and what he can interact with.
## Positions are grid coordinates (see iso.gd); a tile is 1 x 1.

const WIDTH := 12
const HEIGHT := 9
const NEON_RADIUS := 0.3
## How close (grid units) Neon must be to an object's reach area.
const REACH := 0.8
const START := Vector2(8.5, 7.3)

const PROMPT_PLAY := "ENTER: PLAY"
const PROMPT_LOOK := "ENTER: LOOK"

const Registry = preload("res://scripts/logic/machine_registry.gd")
const Progress = preload("res://scripts/logic/progress.gd")

## Faces: which way a cabinet looks. FRONT_Y stands against the right back
## wall (row y = 0), FRONT_X against the left back wall (column x = 0).
const FRONT_Y := Vector2i(0, 1)
const FRONT_X := Vector2i(1, 0)

## Where the hall machines stand, in registry order: along the right back
## wall towards the corner, then down the left back wall.
const CABINET_SPOTS := [
	[Vector2i(6, 0), FRONT_Y], [Vector2i(4, 0), FRONT_Y], [Vector2i(2, 0), FRONT_Y],
	[Vector2i(0, 1), FRONT_X], [Vector2i(0, 3), FRONT_X], [Vector2i(0, 5), FRONT_X],
]

const STATUS_TARGET := "target"   # lit, can be entered
const STATUS_SOON := "soon"       # the target, but not built yet
const STATUS_BEATEN := "beaten"
const STATUS_DARK := "dark"

const SUB_BEATEN := Color(0.45, 0.75, 0.55)
const SUB_SOON := Color(0.75, 0.3, 0.3)

var solid := PackedByteArray()
var props: Array = []


## The hall for this progress (a new game when none is given).
static func standard(progress = null, debug_placeholders := false):
	var m = new()
	m.solid.resize(WIDTH * HEIGHT)
	for i in Registry.HALL_COUNT:
		var e: Dictionary = Registry.entry(i)
		m._cabinet(i, e["id"], e["name"], e["color"], CABINET_SPOTS[i][0], CABINET_SPOTS[i][1])
	m._add({
		"id": "counter", "kind": "counter", "name": "PRIZE COUNTER",
		"color": Color(0.75, 0.7, 1.0), "message": "COMING SOON",
		"tiles": [Vector2i(6, 5), Vector2i(7, 5), Vector2i(8, 5)],
		"reach": Rect2(6, 5, 3, 1), "stand": Vector2(7.5, 6.4),
		"anchor": Vector2(7.5, 5.5), "height": 96.0,
	})
	m._add({
		"id": "door", "kind": "door", "name": "BACK ROOM",
		"color": Color(1.0, 0.8, 0.3), "message": "LOCKED",
		"tiles": [], "reach": Rect2(0, 7.2, 0, 0.6), "stand": Vector2(0.45, 7.5),
		"anchor": Vector2(0, 7.5), "height": 186.0,
	})
	m._add({
		"id": "stairs", "kind": "stairs", "name": "STAIRS",
		"color": Color(0.7, 0.75, 0.9), "message": "LOCKED",
		"index": Registry.HALL_COUNT,
		"tiles": [Vector2i(11, 7), Vector2i(11, 8)],
		"reach": Rect2(11, 7, 1, 2), "stand": Vector2(10.5, 7.6),
		"anchor": Vector2(11.5, 8.0), "height": 54.0,
	})
	m.apply_progress(progress if progress != null else Progress.new(), debug_placeholders)
	return m


## How a machine's cabinet looks and answers for this progress.
static func cabinet_state(progress, index: int, debug_placeholders := false) -> Dictionary:
	match progress.status(index):
		Progress.Status.BEATEN:
			return {"status": STATUS_BEATEN, "active": false, "sub": "BEATEN",
					"sub_color": SUB_BEATEN, "message": "BEATEN"}
		Progress.Status.DARK:
			return {"status": STATUS_DARK, "active": false, "sub": "",
					"sub_color": SUB_SOON, "message": progress.refusal(index, debug_placeholders)}
	if progress.can_enter(index, debug_placeholders):
		return {"status": STATUS_TARGET, "active": true, "sub": "",
				"sub_color": SUB_SOON, "message": ""}
	return {"status": STATUS_SOON, "active": false, "sub": "COMING SOON",
			"sub_color": SUB_SOON, "message": "COMING SOON"}


## The stairs: LOCKED until every hall machine is beaten, then the way down
## to the last machine (named after it, with that machine's state).
static func stairs_state(progress, debug_placeholders := false) -> Dictionary:
	if not progress.basement_unlocked():
		return {"status": STATUS_DARK, "active": false, "name": "STAIRS", "sub": "",
				"sub_color": SUB_SOON, "message": "LOCKED", "color": Color(0.7, 0.75, 0.9)}
	var index: int = Registry.HALL_COUNT
	var st := cabinet_state(progress, index, debug_placeholders)
	st["name"] = Registry.entry(index)["name"]
	st["color"] = Registry.entry(index)["color"]
	return st


## Brings every cabinet and the stairs in line with the progress.
func apply_progress(progress, debug_placeholders := false) -> void:
	for p in props:
		var st := {}
		if p["kind"] == "cabinet":
			st = cabinet_state(progress, p["index"], debug_placeholders)
		elif p["kind"] == "stairs":
			st = stairs_state(progress, debug_placeholders)
		else:
			continue
		for key in st:
			p[key] = st[key]
		p["prompt"] = PROMPT_PLAY if p["active"] else PROMPT_LOOK


func _cabinet(index: int, id: String, title: String, color: Color, tile: Vector2i,
		face: Vector2i) -> void:
	var front := Vector2(tile) + Vector2(0.5, 0.5) + Vector2(face) * 0.5
	_add({
		"id": id, "kind": "cabinet", "name": title, "color": color, "index": index,
		"face": face, "tiles": [tile], "message": "",
		"reach": Rect2(front, Vector2.ZERO),
		"stand": front + Vector2(face) * 0.45,
		"anchor": Vector2(tile) + Vector2(0.5, 0.5), "height": 178.0,
	})


func _add(p: Dictionary) -> void:
	if not p.has("active"):
		p["active"] = false
	if not p.has("sub"):
		p["sub"] = ""
	if not p.has("sub_color"):
		p["sub_color"] = SUB_SOON
	if not p.has("status"):
		p["status"] = STATUS_DARK
	if not p.has("index"):
		p["index"] = -1
	p["prompt"] = PROMPT_PLAY if p["active"] else PROMPT_LOOK
	for t in p["tiles"]:
		solid[t.y * WIDTH + t.x] = 1
	props.append(p)


func prop(id: String) -> Dictionary:
	for p in props:
		if p["id"] == id:
			return p
	return {}


## Where a machine is entered: its cabinet, or the stairs for the last one.
func prop_for(index: int) -> Dictionary:
	for p in props:
		if index >= 0 and p["index"] == index:
			return p
	return {}


# ------------------------------------------------------------ collision

func in_bounds(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < WIDTH and t.y < HEIGHT


func is_walkable(t: Vector2i) -> bool:
	return in_bounds(t) and solid[t.y * WIDTH + t.x] == 0


## Can a round body of this radius stand at grid position `p`?
func can_stand(p: Vector2, radius: float = NEON_RADIUS) -> bool:
	if p.x - radius < 0.0 or p.y - radius < 0.0:
		return false
	if p.x + radius > WIDTH or p.y + radius > HEIGHT:
		return false
	for ty in range(floori(p.y - radius), floori(p.y + radius) + 1):
		for tx in range(floori(p.x - radius), floori(p.x + radius) + 1):
			if is_walkable(Vector2i(tx, ty)):
				continue
			if rect_distance(p, Rect2(tx, ty, 1, 1)) < radius:
				return false
	return true


## Moves by `delta`, sliding along whatever is in the way.
func slide(p: Vector2, delta: Vector2, radius: float = NEON_RADIUS) -> Vector2:
	if can_stand(p + delta, radius):
		return p + delta
	var out := p
	if delta.x != 0.0 and can_stand(out + Vector2(delta.x, 0), radius):
		out.x += delta.x
	if delta.y != 0.0 and can_stand(out + Vector2(0, delta.y), radius):
		out.y += delta.y
	return out


static func rect_distance(p: Vector2, r: Rect2) -> float:
	var c := Vector2(clampf(p.x, r.position.x, r.end.x),
			clampf(p.y, r.position.y, r.end.y))
	return p.distance_to(c)


# ---------------------------------------------------------- interaction

## The interactable Neon is closest to, or {} when nothing is in reach.
func nearest(p: Vector2, reach: float = REACH) -> Dictionary:
	var best := {}
	var best_d := reach
	for candidate in props:
		var d := rect_distance(p, candidate["reach"])
		if d < best_d:
			best_d = d
			best = candidate
	return best


# -------------------------------------------------------------- paths

## Shortest 4-way tile path (both ends included), empty when there is none.
func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if not is_walkable(from) or not is_walkable(to):
		return path
	var came := {from: from}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == to:
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + d
			if is_walkable(nxt) and not came.has(nxt):
				came[nxt] = cur
				queue.append(nxt)
	if not came.has(to):
		return path
	var step := to
	while step != from:
		path.push_front(step)
		step = came[step]
	path.push_front(from)
	return path
