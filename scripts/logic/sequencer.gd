extends RefCounted
## A tiny timeline for cutscenes: a list of beats, each with a length in
## seconds. Free of nodes, so it can be tested. Feed it `advance(delta)` and ask
## which beat is running and how far into it the cutscene is.
##
## Beats are given as [[id, seconds], ...].

var beats: Array = []
var time := 0.0
var skipped := false


func _init(list: Array = []) -> void:
	for b in list:
		beats.append({"id": str(b[0]), "len": float(b[1])})


func total() -> float:
	var sum := 0.0
	for b in beats:
		sum += b["len"]
	return sum


func advance(dt: float) -> void:
	time = minf(time + maxf(dt, 0.0), total())


## Jumps to the end (Enter pressed).
func skip() -> void:
	skipped = true
	time = total()


func is_finished() -> bool:
	return time >= total()


## Index of the running beat; the beat count once everything is over.
func index() -> int:
	var start := 0.0
	for i in beats.size():
		start += beats[i]["len"]
		if time < start:
			return i
	return beats.size()


## Id of the running beat, "" when finished.
func current() -> String:
	var i := index()
	return "" if i >= beats.size() else beats[i]["id"]


## Seconds since the running beat began.
func beat_time() -> float:
	var i := index()
	return 0.0 if i >= beats.size() else time - _start_index(i)


## 0..1 through the running beat (1 when finished).
func beat_progress() -> float:
	var i := index()
	if i >= beats.size():
		return 1.0
	var len: float = beats[i]["len"]
	return 1.0 if len <= 0.0 else clampf(beat_time() / len, 0.0, 1.0)


## When the beat with this id starts (-1 if there is none).
func start_of(id: String) -> float:
	var start := 0.0
	for b in beats:
		if b["id"] == id:
			return start
		start += b["len"]
	return -1.0


## Seconds since the beat `id` began (negative before it).
func time_in(id: String) -> float:
	return time - start_of(id)


func has_reached(id: String) -> bool:
	var s := start_of(id)
	return s >= 0.0 and time >= s


func _start_index(i: int) -> float:
	var start := 0.0
	for k in i:
		start += beats[k]["len"]
	return start
