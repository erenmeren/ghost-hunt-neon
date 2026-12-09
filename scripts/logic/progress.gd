extends RefCounted
## Story progress: how many machines are beaten, which is the same as how many
## pieces of his body Neon has back. Machines are beaten strictly in order.

const Registry = preload("res://scripts/logic/machine_registry.gd")

enum Status { BEATEN, TARGET, DARK }

## Neon's opacity in the hall with no pieces and with all of them.
const OPACITY_MIN := 0.3
const OPACITY_MAX := 1.0
## Radius of his light with no pieces, as a share of the full radius.
const LIGHT_MIN := 0.6

var pieces := 0


func total() -> int:
	return Registry.STORY_COUNT


## Index of the machine to beat next, or -1 when the game is finished.
func current_target() -> int:
	return pieces if pieces < total() else -1


func is_complete() -> bool:
	return pieces >= total()


func status(index: int) -> Status:
	if index < pieces:
		return Status.BEATEN
	return Status.TARGET if index == pieces else Status.DARK


## The stairs to the basement open once every hall machine is beaten.
func basement_unlocked() -> bool:
	return pieces >= Registry.HALL_COUNT


## Only the current target can be entered, and only when it can be reached and
## there is something to play (see Registry.scene_for).
func can_enter(index: int, debug_placeholders := false) -> bool:
	if index != current_target():
		return false
	if Registry.in_basement(index) and not basement_unlocked():
		return false
	return Registry.scene_for(index, debug_placeholders) != ""


## Text shown when Neon interacts with a cabinet he cannot enter ("" if he can).
func refusal(index: int, debug_placeholders := false) -> String:
	match status(index):
		Status.BEATEN:
			return "BEATEN"
		Status.DARK:
			return "..."
	return "" if can_enter(index, debug_placeholders) else "COMING SOON"


## A machine was won. Returns true when it was the target: one more piece.
func win(index: int) -> bool:
	if index != current_target():
		return false
	pieces += 1
	return true


func reset() -> void:
	pieces = 0


## 0..1, how much of his body Neon has back.
func ratio() -> float:
	return float(pieces) / float(total())


## How solid Neon looks in the hall (alpha and glow strength).
func hall_opacity() -> float:
	return lerpf(OPACITY_MIN, OPACITY_MAX, ratio())


## How far his light reaches in the hall, as a share of the full radius.
func hall_light_scale() -> float:
	return lerpf(LIGHT_MIN, 1.0, ratio())


func to_dict() -> Dictionary:
	return {"version": 1, "pieces": pieces}


func from_dict(data: Dictionary) -> void:
	pieces = clampi(int(data.get("pieces", 0)), 0, total())
