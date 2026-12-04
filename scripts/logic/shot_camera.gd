extends RefCounted
## Camera maths for the cinematics, free of nodes. A camera is a Vector3:
## x and y are the world point in the middle of the screen, z is the zoom
## (screen pixels per world unit).

const SCREEN := Vector2(1280, 720)
## The part of the screen that stays clear of the BODY meter and the captions.
const SAFE := Rect2(60, 84, 1160, 520)


## The camera that shows the world rectangle `target` as large as it fits into
## the screen rectangle `safe`, centred in it. `max_zoom` caps the zoom.
static func fit(target: Rect2, safe := SAFE, max_zoom := 64.0, screen := SCREEN) -> Vector3:
	var zoom := max_zoom
	if target.size.x > 0.0:
		zoom = minf(zoom, safe.size.x / target.size.x)
	if target.size.y > 0.0:
		zoom = minf(zoom, safe.size.y / target.size.y)
	var centre := target.get_center() - (safe.get_center() - screen * 0.5) / zoom
	return Vector3(centre.x, centre.y, zoom)


## The camera on the way from `a` to `b`, `k` = 0..1. The zoom changes by the
## same factor per step and the centre follows it, so a pull-out or push-in
## keeps its aim instead of drifting.
static func mix(a: Vector3, b: Vector3, k: float) -> Vector3:
	var u := clampf(k, 0.0, 1.0)
	if a.z <= 0.0 or b.z <= 0.0 or is_equal_approx(a.z, b.z):
		return a.lerp(b, u)
	var zoom := a.z * pow(b.z / a.z, u)
	var w := (1.0 / zoom - 1.0 / a.z) / (1.0 / b.z - 1.0 / a.z)
	return Vector3(lerpf(a.x, b.x, w), lerpf(a.y, b.y, w), zoom)


## Where the world origin lands on screen: the offset of the canvas transform.
static func offset(cam: Vector3, screen := SCREEN) -> Vector2:
	return screen * 0.5 - Vector2(cam.x, cam.y) * cam.z


static func to_screen(p: Vector2, cam: Vector3, screen := SCREEN) -> Vector2:
	return (p - Vector2(cam.x, cam.y)) * cam.z + screen * 0.5


static func to_world(s: Vector2, cam: Vector3, screen := SCREEN) -> Vector2:
	return (s - screen * 0.5) / cam.z + Vector2(cam.x, cam.y)


## The part of the world the camera sees.
static func view_rect(cam: Vector3, screen := SCREEN) -> Rect2:
	var size := screen / cam.z
	return Rect2(Vector2(cam.x, cam.y) - size * 0.5, size)


## How much a mark (a trail, a little figure) grows with the zoom, as a share
## of the zoom: up to zoom 2 it grows with the picture, beyond that only a
## quarter as fast, so close-ups do not drown in it.
static func mark_scale(zoom: float) -> float:
	if zoom <= 2.0:
		return 1.0
	return (2.0 + (zoom - 2.0) * 0.25) / zoom
