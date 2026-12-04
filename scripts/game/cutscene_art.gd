extends RefCounted
## Drawing helpers shared by the cutscenes (and the hall cutscene): the
## characters, their ghost copies, glows, arcs, captions, the BODY meter.

const Painter = preload("res://scripts/game/painter.gd")

const YELLOW := Color(1.0, 0.86, 0.1)
const CYAN := Color(0.25, 1.0, 1.0)
const SCREEN := Vector2(1280, 720)
const INK := Color(0.05, 0.05, 0.15)


## Pac-Man running away, chomping. `pos` is the centre, `r` the radius, `fwd`
## the running direction and `t` the time in seconds (drives the mouth).
static func draw_escapee(ci: CanvasItem, pos: Vector2, r: float, fwd: Vector2, t: float) -> void:
	var mouth := absf(sin(t * 11.0))
	Painter.critter(ci, pos, r, fwd, t, mouth, YELLOW, Painter.EYE_WHITE, Painter.PUPIL_DARK)


## Pac-Man looking at the camera: round, two eyes, a mouth that opens to talk.
static func pac_front(ci: CanvasItem, pos: Vector2, r: float, talk: float) -> void:
	ci.draw_circle(pos, r, YELLOW)
	for s in [-1.0, 1.0]:
		var e: Vector2 = pos + Vector2(s * r * 0.34, -r * 0.3)
		ci.draw_circle(e, r * 0.17, Color.WHITE)
		ci.draw_circle(e + Vector2(0, r * 0.03), r * 0.085, INK)
	var m := pos + Vector2(0, r * 0.38)
	var open := clampf(talk, 0.0, 1.0)
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(m + Vector2(cos(a) * r * 0.42, sin(a) * r * (0.06 + 0.26 * open)))
	ci.draw_colored_polygon(pts, Color(0.35, 0.05, 0.08))


## Neon as the classic ghost; `alpha` is how solid he is.
static func neon(ci: CanvasItem, pos: Vector2, r: float, fwd: Vector2, t: float,
		alpha: float) -> void:
	Painter.spirit(ci, pos, r, fwd, t, Color(CYAN, alpha), Color(1, 1, 1, alpha),
			Color(Painter.PUPIL_DARK, alpha))


## A see-through copy of Pac-Man, the way his soul looks when it leaves the
## body: the same shape, pale, with a bright rim. Arguments as for
## Painter.critter; `alpha` is how much of it is there.
static func pac_copy(ci: CanvasItem, pos: Vector2, r: float, fwd: Vector2, mouth: float,
		alpha: float) -> void:
	if alpha <= 0.0:
		return
	var dir := fwd if fwd != Vector2.ZERO else Vector2.RIGHT
	var base := dir.angle()
	var half := deg_to_rad(2.0 + 40.0 * clampf(mouth, 0.0, 1.0))
	var pts := PackedVector2Array([pos])
	for i in 33:
		var a := base + half + (TAU - 2.0 * half) * i / 32.0
		pts.append(pos + Vector2(cos(a), sin(a)) * r)
	for k in 3:
		ci.draw_circle(pos, r * (1.3 - 0.1 * k), Color(YELLOW, 0.05 * alpha))
	ci.draw_colored_polygon(pts, Color(1.0, 0.95, 0.6, 0.4 * alpha))
	pts.append(pos)
	ci.draw_polyline(pts, Color(1.0, 1.0, 0.85, 0.9 * alpha), maxf(2.0, r * 0.045))
	var up := Vector2(dir.y, -dir.x) if dir.x >= 0.0 else Vector2(-dir.y, dir.x)
	ci.draw_circle(pos + up * r * 0.5 + dir * r * 0.08, r * 0.12, Color(0.05, 0.05, 0.05, 0.75 * alpha))


## A see-through copy of Neon: the ghost shape, pale, with a bright rim.
static func neon_copy(ci: CanvasItem, pos: Vector2, r: float, fwd: Vector2, t: float,
		alpha: float) -> void:
	if alpha <= 0.0:
		return
	for k in 3:
		ci.draw_circle(pos, r * (1.3 - 0.1 * k), Color(CYAN, 0.05 * alpha))
	Painter.spirit(ci, pos, r, fwd, t, Color(0.6, 1.0, 1.0, 0.4 * alpha), Color(1, 1, 1, 0.8 * alpha),
			Color(Painter.PUPIL_DARK, 0.8 * alpha))
	var rim := Painter._ghost_shape(pos, r, t)
	rim.append(rim[0])
	ci.draw_polyline(rim, Color(0.85, 1.0, 1.0, 0.9 * alpha), maxf(2.0, r * 0.045))


## A jagged electric arc from `a` to `b`; every `seed_value` gives another
## shape. `sway` is how far it strays, as a share of its length.
static func zap(ci: CanvasItem, a: Vector2, b: Vector2, seed_value: int, col: Color,
		width := 3.0, sway := 0.16, parts := 9) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var side := (b - a).orthogonal().normalized()
	var reach := a.distance_to(b) * sway
	var pts := PackedVector2Array([a])
	for i in range(1, parts):
		var k := float(i) / parts
		pts.append(a.lerp(b, k) + side * rng.randf_range(-1.0, 1.0) * reach * (0.35 + 0.65 * sin(k * PI)))
	pts.append(b)
	ci.draw_polyline(pts, Color(col, 0.3 * col.a), width * 3.4)
	ci.draw_polyline(pts, Color(1, 1, 1, col.a), width)


## A soft glowing ball.
static func glow(ci: CanvasItem, pos: Vector2, r: float, col: Color, strength := 1.0) -> void:
	for k in 5:
		ci.draw_circle(pos, r * (2.4 - k * 0.38), Color(col, 0.04 * strength * (k + 1)))
	ci.draw_circle(pos, r, Color(col, minf(1.0, strength)))
	ci.draw_circle(pos, r * 0.5, Color(1, 1, 0.95, minf(1.0, strength)))


## Cyan halo around Pac-Man: he has Neon's power now.
static func cyan_aura(ci: CanvasItem, pos: Vector2, r: float, t: float, strength := 1.0) -> void:
	var pulse := 0.8 + 0.2 * sin(t * 6.0)
	for k in 6:
		ci.draw_circle(pos, r * (1.06 + 0.09 * k), Color(CYAN, 0.20 * strength * pulse * (1.0 - k / 6.0)))
	ci.draw_arc(pos, r * 1.08, 0.0, TAU, 56, Color(CYAN, 0.9 * strength), 5.0)
	for i in 6:
		var a := t * 2.0 + i * TAU / 6.0
		ci.draw_circle(pos + Vector2.from_angle(a) * r * 1.22, 4.0, Color(0.8, 1, 1, 0.8 * strength))


static func bezier(a: Vector2, b: Vector2, c: Vector2, k: float) -> Vector2:
	return a.lerp(b, k).lerp(b.lerp(c, k), k)


## Text with a dark strip behind it at the bottom of the screen. `shown` is the
## number of letters visible (-1 = all).
static func caption(ci: CanvasItem, font: Font, text: String, shown := -1, alpha := 1.0,
		col := Color(0.9, 0.97, 1.0)) -> void:
	var s := text if shown < 0 else text.left(shown)
	ci.draw_rect(Rect2(0, 628, SCREEN.x, 56), Color(0, 0, 0, 0.62 * alpha))
	ci.draw_string(font, Vector2(0, 664), s, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 16,
			Color(col, alpha))


## A white speech bubble centred on `center`, its tail pointing at `tip` (below
## the box). The box is sized for the whole text so it does not grow while typing.
static func bubble(ci: CanvasItem, font: Font, text: String, center: Vector2, tip: Vector2,
		shown := -1, size := 16) -> void:
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var dim := Vector2(ts.x + 48.0, ts.y + 36.0)
	var box := Rect2(center - dim * 0.5, dim)
	var bx := clampf(tip.x - 16.0, box.position.x + 12.0, box.end.x - 44.0)
	var by := box.end.y
	ci.draw_rect(box.grow(4.0), INK)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(bx - 4, by - 2), Vector2(bx + 36, by - 2),
			tip + Vector2(2, 6)]), INK)
	ci.draw_rect(box, Color.WHITE)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(bx, by - 2), Vector2(bx + 32, by - 2), tip]),
			Color.WHITE)
	var s := text if shown < 0 else text.left(shown)
	ci.draw_string(font, Vector2(box.position.x + 24.0, box.position.y + 18.0 + ts.y * 0.8), s,
			HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)


## The BODY meter of the hall HUD: `filled` of `total` segments, `flash` (0..1)
## whitens the newest one.
static func body_meter(ci: CanvasItem, font: Font, filled: int, total: int, flash := 0.0,
		origin := Vector2(24, 44)) -> void:
	ci.draw_rect(Rect2(origin + Vector2(-10, -14), Vector2(42 + total * 24 + 80, 44)), Color(0, 0, 0, 0.55))
	ci.draw_string(font, origin + Vector2(0, 14), "BODY", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, CYAN)
	for i in total:
		var seg := Rect2(origin + Vector2(42 + i * 24, 2), Vector2(20, 13))
		if i < filled:
			ci.draw_rect(seg, CYAN)
			if i == filled - 1 and flash > 0.0:
				ci.draw_rect(seg.grow(5.0 * flash), Color(1, 1, 1, 0.45 * flash))
				ci.draw_rect(seg, Color(1, 1, 1, flash))
		else:
			ci.draw_rect(seg, Color(0.05, 0.12, 0.16))
		ci.draw_rect(seg, Color(CYAN, 0.55), false, 1.0)
	ci.draw_string(font, origin + Vector2(42 + total * 24 + 6, 14), "%d/%d" % [filled, total],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.75, 0.85, 0.95))


static func scanlines(ci: CanvasItem, rect: Rect2, alpha := 0.12) -> void:
	var y := rect.position.y
	while y < rect.end.y:
		ci.draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(0, 0, 0, alpha), 1.0)
		y += 4.0
