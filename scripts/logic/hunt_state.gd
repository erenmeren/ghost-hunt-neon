extends RefCounted
## Round rules: the prey's lives, level progression and difficulty.

## Display name of the yellow pellet-eater (upper case for the HUD).
const PREY_NAME := "PAC-MAN"
const PREY_LIVES := 3

var level := 1
var lives := PREY_LIVES
var catches_by_player := 0


## The prey was caught. Returns true when that was its last life (level clear).
func catch(by_player: bool) -> bool:
	if lives <= 0:
		return true
	lives -= 1
	if by_player:
		catches_by_player += 1
	return lives == 0


func is_level_clear() -> bool:
	return lives == 0


func next_level() -> void:
	level += 1
	lives = PREY_LIVES


## 0..1, how far the prey looks ahead and how rarely it gets careless.
func smartness() -> float:
	return minf(0.35 + 0.13 * (level - 1), 1.0)


## Prey speed in tiles per second.
func prey_speed() -> float:
	return minf(6.0 + 0.4 * (level - 1), 7.4)
