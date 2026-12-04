extends RefCounted
## What Pac-Man shouts at the camera after each machine is beaten, one line
## per machine in story order (see machine_registry.gd). Edit freely; keep the
## lines short, they go into a speech bubble. English only, ASCII only.

const LINES := [
	"You'll never catch me!",
	"Too slow, ghost boy!",
	"Is that all you've got?",
	"Catch me if you can!",
	"Eat my dust!",
	"Wocka wocka! Bye!",
	"No... my body...",
]


## The line for machine `index` (0-based); "" when there is none.
static func for_machine(index: int) -> String:
	if index < 0 or index >= LINES.size():
		return ""
	return LINES[index]
