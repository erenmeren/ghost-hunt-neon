extends RefCounted
## The classic power pellet rules of the maze machine, as pure logic.
##
## Ghost 0 is Neon (player), ghosts 1.. are the AI ghosts. A ghost is either
## normal, frightened (after a power pellet) or just eyes (eaten, on its way
## back to the ghost house). The round ends in a win (all of Pac-Man's lives
## are gone) or a loss (every pellet eaten, or Neon out of lives).

const HuntState = preload("res://scripts/logic/hunt_state.gd")

const GHOSTS := 4
const NEON := 0
const FRIGHT_TIME := 7.0
const FLASH_TIME := 2.0
## Frightened ghosts move at this share of their normal speed.
const FRIGHT_SPEED := 0.6
## Eyes run home at this many tiles per second.
const EYES_SPEED := 14.0
const NEON_LIVES := 3
const EAT_SCORES := [200, 400, 800, 1600]

enum Result { NONE, WIN, LOSE }

var hunt
var neon_lives := NEON_LIVES
var fright_left := 0.0
var frightened: Array[bool] = []
var eyes: Array[bool] = []
## Ghosts eaten during the current power pellet (for 200/400/800/1600).
var chain := 0
var score := 0
var result := Result.NONE
var lose_reason := ""


func _init(hunt_state = null) -> void:
	hunt = hunt_state if hunt_state != null else HuntState.new()
	frightened.resize(GHOSTS)
	eyes.resize(GHOSTS)
	frightened.fill(false)
	eyes.fill(false)


## A power pellet was eaten: every ghost that is not already eyes turns blue.
func start_power() -> void:
	fright_left = FRIGHT_TIME
	chain = 0
	for i in GHOSTS:
		frightened[i] = not eyes[i]


## Advances the timer. Returns true on the tick the effect runs out.
func tick(dt: float) -> bool:
	if fright_left <= 0.0:
		return false
	fright_left -= dt
	if fright_left > 0.0:
		return false
	fright_left = 0.0
	frightened.fill(false)
	return true


func is_active() -> bool:
	return fright_left > 0.0


## Blue ghosts turn white in the last FLASH_TIME seconds, blinking.
func is_flashing(t: float) -> bool:
	return fright_left > 0.0 and fright_left <= FLASH_TIME and int(t * 8.0) % 2 == 0


func is_frightened(i: int) -> bool:
	return frightened[i]


func is_eyes(i: int) -> bool:
	return eyes[i]


## Only a ghost that is neither blue nor eyes can catch Pac-Man.
func can_catch(i: int) -> bool:
	return not frightened[i] and not eyes[i]


func can_be_eaten(i: int) -> bool:
	return frightened[i] and not eyes[i]


## Speed multiplier for ghost i.
func speed_factor(i: int) -> float:
	return FRIGHT_SPEED if frightened[i] else 1.0


## Pac-Man eats frightened ghost i. Returns the points (0 if not edible).
func eat_ghost(i: int) -> int:
	if not can_be_eaten(i):
		return 0
	frightened[i] = false
	eyes[i] = true
	var points: int = EAT_SCORES[mini(chain, EAT_SCORES.size() - 1)]
	chain += 1
	score += points
	return points


## The eyes reached the house: the ghost comes back normal.
func respawn(i: int) -> void:
	eyes[i] = false
	frightened[i] = false


## Neon was eaten. Returns true when that was his last life (round lost).
func neon_eaten() -> bool:
	if result != Result.NONE:
		return false
	neon_lives = maxi(neon_lives - 1, 0)
	eyes[NEON] = true
	frightened[NEON] = false
	if neon_lives == 0:
		result = Result.LOSE
		lose_reason = "neon"
		return true
	return false


## Pac-Man was caught (by Neon or another ghost). Returns true when that was
## his last life (round won).
func pacman_caught(by_player: bool) -> bool:
	if result != Result.NONE:
		return false
	if hunt.catch(by_player):
		result = Result.WIN
		return true
	return false


## Tell the rules how many pellets are left; none left loses the round.
func pellets_changed(left: int) -> void:
	if left <= 0 and result == Result.NONE:
		result = Result.LOSE
		lose_reason = "pellets"


## Pac-Man died but the round goes on: ghosts go back to normal.
func reset_ghosts() -> void:
	fright_left = 0.0
	chain = 0
	frightened.fill(false)
	eyes.fill(false)
