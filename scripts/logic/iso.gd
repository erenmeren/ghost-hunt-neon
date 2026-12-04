extends RefCounted
## Isometric (2:1 diamond) maths for the arcade hall.
## Grid x runs down-right on screen, grid y runs down-left. Grid (0, 0) is the
## far corner of the room, where the two back walls meet.

const TILE_W := 128.0
const TILE_H := 64.0
## Vertical screen speed relative to horizontal, so walking "into" the room
## does not look faster than walking across it.
const DEPTH_SQUASH := 0.62


## Grid position (and height above the floor, in pixels) to screen pixels.
static func to_screen(g: Vector2, z: float = 0.0) -> Vector2:
	return Vector2((g.x - g.y) * TILE_W * 0.5, (g.x + g.y) * TILE_H * 0.5 - z)


## Screen pixels (on the floor plane) back to a grid position.
static func to_grid(s: Vector2) -> Vector2:
	var a := s.x / (TILE_W * 0.5)
	var b := s.y / (TILE_H * 0.5)
	return Vector2((a + b) * 0.5, (b - a) * 0.5)


static func tile_of(g: Vector2) -> Vector2i:
	return Vector2i(floori(g.x), floori(g.y))


static func tile_centre(t: Vector2i) -> Vector2:
	return Vector2(t.x + 0.5, t.y + 0.5)


## Grid step for a screen-space input direction: pressing up moves straight
## up the screen, not along a grid axis.
static func move_delta(input: Vector2, speed_px: float, dt: float) -> Vector2:
	if input == Vector2.ZERO:
		return Vector2.ZERO
	var s := input.normalized() * speed_px * dt
	s.y *= DEPTH_SQUASH
	return to_grid(s)
