extends RefCounted
## The seven machines of the arcade, in story order. Data only: the hall and
## the app read this list to place cabinets and to start a machine.
##
## `scene` is the path of the machine's scene (see scripts/game/machine.gd for
## the interface it follows) or null while the machine is not built yet.

const HuntState = preload("res://scripts/logic/hunt_state.gd")

const PLACEHOLDER_SCENE := "res://scenes/machines/placeholder.tscn"
## Machines 1..6 stand in the main hall; the last one is in the basement.
const HALL_COUNT := 6
const STORY_COUNT := 3  ## machines in the story for now; the rest come later

const MACHINES := [
	{"id": "pacman", "name": HuntState.PREY_NAME, "color": Color(1.0, 0.86, 0.1),
			"scene": "res://scenes/machines/machine_1.tscn"},
	{"id": "platform", "name": "MARIO", "color": Color(0.35, 1.0, 0.45),
			"scene": "res://scenes/machines/machine_2.tscn"},
	{"id": "racing", "name": "RACING", "color": Color(1.0, 0.55, 0.15),
			"scene": "res://scenes/machines/machine_3.tscn"},
	{"id": "space", "name": "SPACE", "color": Color(0.45, 0.6, 1.0),
			"scene": "res://scenes/machines/machine_4.tscn"},
	{"id": "fighter", "name": "FIGHTER", "color": Color(1.0, 0.3, 0.3), "scene": null},
	{"id": "dungeon", "name": "DUNGEON", "color": Color(0.7, 0.4, 1.0), "scene": null},
	{"id": "final", "name": "BURNT BOARD", "color": Color(1.0, 0.35, 0.8), "scene": null},
]


static func count() -> int:
	return MACHINES.size()


static func entry(index: int) -> Dictionary:
	if index < 0 or index >= MACHINES.size():
		return {}
	return MACHINES[index]


static func index_of(id: String) -> int:
	for i in MACHINES.size():
		if MACHINES[i]["id"] == id:
			return i
	return -1


static func is_built(index: int) -> bool:
	return entry(index).get("scene") != null


static func in_basement(index: int) -> bool:
	return index >= HALL_COUNT and index < MACHINES.size()


## The scene to load for a machine, or "" when there is nothing to play.
## Unbuilt machines get the placeholder only when `debug_placeholders` is on.
static func scene_for(index: int, debug_placeholders := false) -> String:
	if index < 0 or index >= MACHINES.size():
		return ""
	if is_built(index):
		return MACHINES[index]["scene"]
	return PLACEHOLDER_SCENE if debug_placeholders else ""


## What a machine is started with.
static func context(index: int, demo := false) -> Dictionary:
	var e := entry(index)
	return {
		"index": index,
		"id": e.get("id", ""),
		"name": e.get("name", ""),
		"color": e.get("color", Color.WHITE),
		"difficulty": index + 1,
		"demo": demo,
	}
