extends RefCounted
## State shared between the arcade hall and the machines: the
## hunt progress, and which machine he is in (or last stood in front of).

const HuntState = preload("res://scripts/logic/hunt_state.gd")

## Radius of Neon's light in the hall, in pixels. Fixed for now; a later
## stage ties it to the body pieces he has won back.
const NEON_RADIUS := 300.0

const EXIT_CLEAR := "clear"
const EXIT_OVER := "over"
const EXIT_MENU := "menu"

var hunt = HuntState.new()
var in_machine := ""
var last_machine := ""
var last_exit := ""
var hint_seen := false


func is_in_machine() -> bool:
	return in_machine != ""


func enter_machine(id: String) -> bool:
	if id == "" or is_in_machine():
		return false
	in_machine = id
	last_machine = id
	return true


## Back to the hall.
func leave_machine(reason: String) -> void:
	if not is_in_machine():
		return
	in_machine = ""
	last_exit = reason
	match reason:
		EXIT_CLEAR:
			hunt.next_level()
		EXIT_OVER:
			hunt = HuntState.new()


func light_radius() -> float:
	return NEON_RADIUS
