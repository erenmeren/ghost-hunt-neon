extends RefCounted
## Draws the characters with simple shapes on any CanvasItem:
## classic arcade ghosts and the classic Pac-Man.

const EYE_WHITE := Color(1, 1, 1)
const PUPIL_DARK := Color(0.13, 0.13, 0.87)


## A classic arcade ghost: dome head, wavy skirt, eyes looking where it goes.
## `fwd` is the movement direction (zero = idle).
static func spirit(ci: CanvasItem, c: Vector2, r: float, fwd: Vector2, t: float,
		body: Color, eye: Color, pupil: Color) -> void:
	var look := fwd
	ci.draw_colored_polygon(_ghost_shape(c, r, t), body)
	# Eyes: white ovals, pupils shifted to the movement direction.
	for s in [-1.0, 1.0]:
		var e: Vector2 = c + Vector2(s * r * 0.38, -r * 0.12) + look * r * 0.1
		_ellipse(ci, e, Vector2(r * 0.26, r * 0.32), eye)
		ci.draw_circle(e + look * r * 0.13, r * 0.13, pupil)


## A frightened ghost: dark blue body (white while flashing), small pale
## eyes and a wavy pale mouth.
static func scared(ci: CanvasItem, c: Vector2, r: float, t: float, flashing: bool,
		blue: Color = Color(0.13, 0.13, 0.87)) -> void:
	var body := Color(1, 1, 1) if flashing else blue
	var face := Color(0.87, 0.13, 0.13) if flashing else Color(1.0, 0.8, 0.65)
	ci.draw_colored_polygon(_ghost_shape(c, r, t), body)
	for s in [-1.0, 1.0]:
		ci.draw_rect(Rect2(c + Vector2(s * r * 0.34 - r * 0.1, -r * 0.3), Vector2(r * 0.2, r * 0.2)), face)
	var pts := PackedVector2Array()
	for i in 7:
		pts.append(c + Vector2(-r * 0.6 + r * 0.2 * i, r * (0.38 + (-0.1 if i % 2 == 0 else 0.1))))
	ci.draw_polyline(pts, face, maxf(1.0, r * 0.1))


## Only the eyes of an eaten ghost, looking where it runs.
static func eyes_only(ci: CanvasItem, c: Vector2, r: float, fwd: Vector2) -> void:
	for s in [-1.0, 1.0]:
		var e: Vector2 = c + Vector2(s * r * 0.38, -r * 0.12) + fwd * r * 0.1
		_ellipse(ci, e, Vector2(r * 0.26, r * 0.32), EYE_WHITE)
		ci.draw_circle(e + fwd * r * 0.13, r * 0.13, PUPIL_DARK)


static func _ghost_shape(c: Vector2, r: float, t: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	# Dome: half circle from left to right over the top.
	for i in 17:
		var a := PI + PI * i / 16.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	# Right side down, then the wavy skirt back to the left.
	var bottom := c.y + r
	pts.append(Vector2(c.x + r, bottom))
	# Skirt flips between 3 and 4 points, like the arcade animation.
	var waves := 3 if int(t * 8.0) % 2 == 0 else 4
	var w := 2.0 * r / waves
	for k in waves:
		var x0 := c.x + r - k * w
		pts.append(Vector2(x0 - w * 0.5, bottom - r * 0.28))
		pts.append(Vector2(x0 - w, bottom))
	return pts


## The classic Pac-Man: a yellow circle with a chomping wedge mouth facing
## `fwd`. `mouth` is 0 (shut) .. 1 (wide open). A small eye sits above
## the mouth.
static func critter(ci: CanvasItem, c: Vector2, r: float, fwd: Vector2, t: float,
		mouth: float, body: Color, eye: Color, pupil: Color) -> void:
	var dir := fwd if fwd != Vector2.ZERO else Vector2.RIGHT
	var base := dir.angle()
	var half := deg_to_rad(2.0 + 40.0 * clampf(mouth, 0.0, 1.0))
	var pts := PackedVector2Array([c])
	for i in 33:
		var a := base + half + (TAU - 2.0 * half) * i / 32.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	ci.draw_colored_polygon(pts, body)
	# Eye above the mouth, on the "upper" side of the facing direction.
	var up := Vector2(dir.y, -dir.x) if dir.x >= 0.0 else Vector2(-dir.y, dir.x)
	var e := c + up * r * 0.5 + dir * r * 0.08
	if eye != EYE_WHITE:
		ci.draw_circle(e, r * 0.2, eye)
	else:
		ci.draw_circle(e, r * 0.12, Color(0.05, 0.05, 0.05))


static func _ellipse(ci: CanvasItem, c: Vector2, rad: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(c + Vector2(cos(a) * rad.x, sin(a) * rad.y))
	ci.draw_colored_polygon(pts, col)
