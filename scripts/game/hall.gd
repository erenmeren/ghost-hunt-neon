extends Node2D
const Painter = preload("res://scripts/game/painter.gd")
## The arcade's main hall in isometric view. Everything is drawn with
## polygons; the rules (grid, collision, interaction) live in scripts/logic.

## Neon walked into a machine (registry index).
signal machine_entered(index: int)
signal cutscene_done

const CutsceneArt = preload("res://scripts/game/cutscene_art.gd")
const Iso = preload("res://scripts/logic/iso.gd")
const HallMap = preload("res://scripts/logic/hall_map.gd")

const SCREEN := Vector2(1280, 720)
const WALL_H := 240.0
const CABLE_Z := 208.0
const SOCKET_Z := 46.0
const WALK_SPEED := 330.0     # screen pixels per second
const AUTO_SPEED := 3.2       # tiles per second in the demo walk
const MESSAGE_TIME := 2.2
const HINT_TIME := 9.0

## Cutscene after a win: the escapee hops out of the beaten cabinet into its
## socket, sparks run along the cable, the next cabinet lights up.
const CUT_LENGTH := 4.2
const CUT_HOP_END := 1.5
const CUT_LIGHT_AT := 3.2
const CUT_TEXT_SWITCH := 1.9
const CUT_TEXT_A := "A piece of you came back."
const CUT_TEXT_B := "He escaped into the wires!"

const CYAN := Color(0.25, 1.0, 1.0)
const YELLOW := Color(1.0, 0.86, 0.1)
const DARKNESS := Color(0.13, 0.12, 0.2)
const FLOOR_A := Color(0.36, 0.32, 0.5)
const FLOOR_B := Color(0.27, 0.24, 0.4)
const WALL_LEFT := Color(0.3, 0.27, 0.45)
const WALL_RIGHT := Color(0.38, 0.34, 0.55)

var map
var session
var progress
var debug_placeholders := false
var font: Font
var auto := false
## Demo without input: no key hints that would not do anything.
var no_input := false

var pos := HallMap.START
var look := Vector2.ZERO
var moving := false
var t := 0.0
var active_prop := {}
var message := ""
var message_prop := {}
var message_timer := 0.0
var hint_timer := 0.0
var auto_path: Array[Vector2] = []
var auto_wait := 0.0
var spark_path := PackedVector2Array()
var cut_on := false
var cut_t := 0.0
var cut_from := {}
var cut_to := {}
var cut_path := PackedVector2Array()

var backdrop: Node2D
var wall_glow: Node2D
var world: Node2D
var neon_node: Node2D
var neon_light: PointLight2D
var overlay: Node2D
var camera: Camera2D
var hud_layer: CanvasLayer
var hud: Node2D
var glows: Array[Node2D] = []
var screen_lights: Array = []
var cabinet_nodes: Array[Node2D] = []
var unshaded: CanvasItemMaterial


func setup(shared_session, shared_progress, shared_font: Font,
		with_placeholders: bool = false) -> void:
	session = shared_session
	progress = shared_progress
	font = shared_font
	debug_placeholders = with_placeholders


func _ready() -> void:
	map = HallMap.standard(progress, debug_placeholders)
	unshaded = CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_build_spark_path()

	var dark := CanvasModulate.new()
	dark.color = DARKNESS
	add_child(dark)

	backdrop = Node2D.new()
	backdrop.draw.connect(_draw_backdrop)
	add_child(backdrop)

	wall_glow = _glow_node(_draw_wall_glow)
	add_child(wall_glow)

	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	var light_tex := _radial_texture()
	for p in map.props:
		match p["kind"]:
			"cabinet":
				_build_cabinet(p, light_tex)
			"counter":
				for tile in p["tiles"]:
					_build_counter_part(p, tile)

	neon_node = _glow_node(_draw_neon)
	world.add_child(neon_node)
	neon_light = PointLight2D.new()
	neon_light.texture = light_tex
	neon_light.color = Color(0.3, 0.9, 1.0)
	neon_light.scale = Vector2(1.0, 0.6)
	neon_node.add_child(neon_light)

	overlay = _glow_node(_draw_overlay)
	overlay.z_index = 50
	add_child(overlay)

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 5.0
	camera.limit_left = int(-HallMap.HEIGHT * Iso.TILE_W * 0.5 - 170)
	camera.limit_right = int(HallMap.WIDTH * Iso.TILE_W * 0.5 + 170)
	camera.limit_top = int(-WALL_H - 150)
	camera.limit_bottom = int((HallMap.WIDTH + HallMap.HEIGHT) * Iso.TILE_H * 0.5 + 130)
	add_child(camera)

	hud_layer = CanvasLayer.new()
	hud_layer.layer = 5
	add_child(hud_layer)
	hud = Node2D.new()
	hud.draw.connect(_draw_hud)
	hud_layer.add_child(hud)

	_sync_neon()


func _glow_node(painter: Callable) -> Node2D:
	var n := Node2D.new()
	n.material = unshaded
	n.draw.connect(painter)
	return n


func _radial_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	grad.colors = PackedColorArray([
		Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 256
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


func _build_cabinet(p: Dictionary, light_tex: Texture2D) -> void:
	var node := Node2D.new()
	node.position = Iso.to_screen(p["anchor"])
	node.draw.connect(_draw_cabinet.bind(node, p))
	world.add_child(node)
	cabinet_nodes.append(node)
	var glow := Node2D.new()
	glow.material = unshaded
	glow.draw.connect(_draw_cabinet_glow.bind(glow, p))
	node.add_child(glow)
	glows.append(glow)
	# The screen throws its colour on the floor in front.
	var lamp := PointLight2D.new()
	lamp.texture = light_tex
	lamp.color = p["color"]
	lamp.scale = Vector2(1.0, 0.6)
	lamp.position = Iso.to_screen(p["anchor"] + Vector2(p["face"]) * 1.1) - node.position
	node.add_child(lamp)
	screen_lights.append({"lamp": lamp, "prop": p})


func _build_counter_part(p: Dictionary, tile: Vector2i) -> void:
	var node := Node2D.new()
	node.position = Iso.to_screen(Iso.tile_centre(tile))
	node.draw.connect(_draw_counter_part.bind(node, p, tile))
	world.add_child(node)


## The idle sparkle trail: along the cable from the end of the right wall
## into the socket of the machine to beat (none once the hall is done).
func _build_spark_path() -> void:
	spark_path = PackedVector2Array()
	var cab: Dictionary = map.prop_for(progress.current_target())
	if cab.is_empty() or cab["kind"] != "cabinet":
		return
	spark_path = _cable_route(Vector2(HallMap.WIDTH, 0), _socket_grid(cab))
	spark_path.append_array(_socket_drop(cab))


## Along the wall cable between two points on the wall lines (screen points).
func _cable_route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array([Iso.to_screen(a, CABLE_Z)])
	if (a.x > 0.0 and b.y > 0.0) or (a.y > 0.0 and b.x > 0.0):
		pts.append(Iso.to_screen(Vector2.ZERO, CABLE_Z))
	pts.append(Iso.to_screen(b, CABLE_Z))
	return pts


## From the cable down to a cabinet's socket and into its plug.
func _socket_drop(p: Dictionary) -> PackedVector2Array:
	return PackedVector2Array([Iso.to_screen(_socket_grid(p), SOCKET_Z),
			Iso.to_screen(_plug_grid(p), 16.0)])


# ------------------------------------------------------------- control

## Shows or parks the hall (while Neon is inside a machine).
func set_active(on: bool) -> void:
	visible = on
	hud_layer.visible = on
	camera.enabled = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if on:
		camera.make_current()
		message_timer = 0.0
		if not session.hint_seen:
			session.hint_seen = true
			hint_timer = HINT_TIME
		_sync_neon()
		camera.reset_smoothing()


## Puts Neon in front of a machine (after leaving it).
func place_at(index: int) -> void:
	var p: Dictionary = map.prop_for(index)
	pos = p["stand"] if not p.is_empty() else HallMap.START
	look = Vector2.ZERO
	_sync_neon()
	camera.reset_smoothing()


## The progress changed: cabinets, stairs and the sparkle trail follow.
func refresh() -> void:
	map.apply_progress(progress, debug_placeholders)
	_build_spark_path()
	for node in cabinet_nodes:
		node.queue_redraw()
	_sync_neon()


## A new game: fresh session, Neon back at the entrance.
func reset(new_session) -> void:
	session = new_session
	auto = false
	auto_path.clear()
	cut_on = false
	pos = HallMap.START
	look = Vector2.ZERO
	message_timer = 0.0
	hint_timer = 0.0
	refresh()


## Demo: Neon walks to a machine by himself, waits a second and enters it.
func walk_to(index: int) -> void:
	var p: Dictionary = map.prop_for(index)
	if p.is_empty():
		return
	auto = true
	auto_path.clear()
	for tile in map.find_path(Iso.tile_of(pos), Iso.tile_of(p["stand"])):
		auto_path.append(Iso.tile_centre(tile))
	auto_path.append(p["stand"])
	auto_wait = 1.0


## Plays the cutscene after machine `beaten` was won; `next` is the new
## target (-1 or the basement machine: the sparks leave along the wall).
func play_cutscene(beaten: int, next: int) -> void:
	cut_from = map.prop_for(beaten)
	if cut_from.is_empty() or cut_from["kind"] != "cabinet":
		cutscene_done.emit()
		return
	cut_to = map.prop_for(next)
	if not cut_to.is_empty() and cut_to["kind"] != "cabinet":
		cut_to = {}
	var from := _socket_grid(cut_from)
	cut_path = PackedVector2Array([Iso.to_screen(from, SOCKET_Z)])
	if cut_to.is_empty():
		cut_path.append_array(_cable_route(from, Vector2(HallMap.WIDTH, 0)))
	else:
		cut_path.append_array(_cable_route(from, _socket_grid(cut_to)))
		cut_path.append_array(_socket_drop(cut_to))
	cut_on = true
	cut_t = 0.0
	moving = false
	look = Vector2.ZERO
	message_timer = 0.0


func _end_cutscene() -> void:
	if not cut_on:
		return
	cut_on = false
	cutscene_done.emit()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if cut_on:
		if cut_t > 0.3 and key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
			get_viewport().set_input_as_handled()
			_end_cutscene()
		return
	if auto:
		return
	if key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_E]:
		get_viewport().set_input_as_handled()
		_interact()


func _interact() -> void:
	if active_prop.is_empty():
		return
	if active_prop["active"]:
		machine_entered.emit(active_prop["index"])
		return
	message = active_prop["message"]
	message_prop = active_prop
	message_timer = MESSAGE_TIME


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	t += dt
	message_timer = maxf(0.0, message_timer - dt)
	hint_timer = maxf(0.0, hint_timer - dt)
	if cut_on:
		cut_t += dt
		if cut_t >= CUT_LENGTH:
			_end_cutscene()
	elif auto:
		_auto_step(dt)
	else:
		_player_step(dt)
	active_prop = map.nearest(pos)
	_sync_neon()
	for item in screen_lights:
		var p: Dictionary = item["prop"]
		var lamp: PointLight2D = item["lamp"]
		var power := _power(p)
		if power >= 1.0:
			lamp.energy = 1.15 + 0.12 * sin(t * 7.0)
			lamp.texture_scale = 300.0 * 2.0 / 256.0
		else:
			lamp.energy = 1.2 * power
			lamp.texture_scale = 150.0 * 2.0 / 256.0
	wall_glow.queue_redraw()
	neon_node.queue_redraw()
	overlay.queue_redraw()
	hud.queue_redraw()
	for g in glows:
		g.queue_redraw()


func _player_step(dt: float) -> void:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
		v.y += 1.0
	moving = v != Vector2.ZERO
	if moving:
		look = v.normalized()
		pos = map.slide(pos, Iso.move_delta(v, WALK_SPEED, dt))


func _auto_step(dt: float) -> void:
	moving = not auto_path.is_empty()
	if not moving:
		look = Vector2.ZERO
		if active_prop.is_empty() or not active_prop["active"]:
			return
		auto_wait -= dt
		if auto_wait <= 0.0:
			auto = false
			machine_entered.emit(active_prop["index"])
		return
	var goal: Vector2 = auto_path[0]
	var step := AUTO_SPEED * dt
	if pos.distance_to(goal) <= step:
		pos = goal
		auto_path.pop_front()
		return
	var dir := (goal - pos).normalized()
	look = (Iso.to_screen(dir)).normalized()
	pos = map.slide(pos, dir * step)


func _sync_neon() -> void:
	if neon_node == null:
		return
	neon_node.position = Iso.to_screen(pos)
	camera.position = neon_node.position + Vector2(0, -80)
	# The more of his body he has back, the more solid he is and the
	# further his light reaches.
	var pulse := 1.0 + 0.05 * sin(t * 5.0)
	var radius: float = session.light_radius() * progress.hall_light_scale()
	neon_light.texture_scale = radius * pulse * 2.0 / 256.0
	neon_light.energy = 1.5
	neon_node.self_modulate = Color(1, 1, 1, progress.hall_opacity())


func _flicker(p: Dictionary) -> float:
	var phase: float = p["anchor"].x * 3.1 + p["anchor"].y * 5.7
	var slow := 0.6 + 0.4 * sin(t * 1.3 + phase)
	var cut := 0.25 if fmod(t * 0.7 + phase, 3.0) < 0.12 else 1.0
	return slow * cut


## 0..1, how bright a cabinet's screen and marquee are right now.
func _power(p: Dictionary) -> float:
	if cut_on and p == cut_from and cut_t < CUT_HOP_END:
		# Losing its tenant: a nervous flicker.
		return 0.45 + 0.4 * absf(sin(t * 23.0))
	if cut_on and p == cut_to and cut_t < CUT_LIGHT_AT:
		return 0.04
	match p["status"]:
		HallMap.STATUS_TARGET:
			return 1.0
		HallMap.STATUS_SOON:
			return 0.25 + 0.3 * _flicker(p)
		HallMap.STATUS_BEATEN:
			return 0.3
	return 0.04


# ------------------------------------------------------------- drawing

func _quad(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([a, b, c, d]), col)


## Point inside a quad (corners a, b, c, d in order): u along a->b, v along a->d.
func _in_quad(q: Array, u: float, v: float) -> Vector2:
	return (q[0] as Vector2).lerp(q[1], u).lerp((q[3] as Vector2).lerp(q[2], u), v)


## An isometric box; `o` is the screen position of the node it is drawn on.
func _box(ci: CanvasItem, o: Vector2, r: Rect2, z0: float, z1: float,
		top: Color, left: Color, right: Color) -> void:
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	_quad(ci, Iso.to_screen(Vector2(x0, y1), z0) - o, Iso.to_screen(Vector2(x1, y1), z0) - o,
			Iso.to_screen(Vector2(x1, y1), z1) - o, Iso.to_screen(Vector2(x0, y1), z1) - o, left)
	_quad(ci, Iso.to_screen(Vector2(x1, y1), z0) - o, Iso.to_screen(Vector2(x1, y0), z0) - o,
			Iso.to_screen(Vector2(x1, y0), z1) - o, Iso.to_screen(Vector2(x1, y1), z1) - o, right)
	_quad(ci, Iso.to_screen(Vector2(x0, y0), z1) - o, Iso.to_screen(Vector2(x1, y0), z1) - o,
			Iso.to_screen(Vector2(x1, y1), z1) - o, Iso.to_screen(Vector2(x0, y1), z1) - o, top)


## A rectangle in a cabinet's own frame: `a` along its width, `d` out from
## the wall, both 0..1 inside its tile.
func _oriented(p: Dictionary, a0: float, a1: float, d0: float, d1: float) -> Rect2:
	var tile: Vector2i = p["tiles"][0]
	if p["face"] == HallMap.FRONT_Y:
		return Rect2(tile.x + a0, tile.y + d0, a1 - a0, d1 - d0)
	return Rect2(tile.x + d0, tile.y + a0, d1 - d0, a1 - a0)


## Quad on a cabinet's front (at depth `d`): [bottom-left, bottom-right,
## top-right, top-left] as seen on screen.
func _front_quad(p: Dictionary, o: Vector2, a0: float, a1: float, d: float,
		z0: float, z1: float) -> Array:
	var tile: Vector2i = p["tiles"][0]
	var g0: Vector2
	var g1: Vector2
	if p["face"] == HallMap.FRONT_Y:
		g0 = Vector2(tile.x + a0, tile.y + d)
		g1 = Vector2(tile.x + a1, tile.y + d)
	else:
		g0 = Vector2(tile.x + d, tile.y + a1)
		g1 = Vector2(tile.x + d, tile.y + a0)
	return [Iso.to_screen(g0, z0) - o, Iso.to_screen(g1, z0) - o,
			Iso.to_screen(g1, z1) - o, Iso.to_screen(g0, z1) - o]


func _draw_cabinet(ci: Node2D, p: Dictionary) -> void:
	var o := ci.position
	var tint: Color = p["color"]
	var top := Color(0.5, 0.46, 0.7).lerp(tint, 0.12)
	var lit := Color(0.4, 0.36, 0.58).lerp(tint, 0.1)
	var shade := Color(0.26, 0.23, 0.4)
	var front_y: bool = p["face"] == HallMap.FRONT_Y
	var left := lit if front_y else shade
	var right := shade if front_y else lit
	_box(ci, o, _oriented(p, 0.14, 0.86, 0.06, 0.66), 0.0, 150.0, top, left, right)
	# Control panel sticking out below the screen.
	_box(ci, o, _oriented(p, 0.14, 0.86, 0.66, 0.84), 0.0, 62.0, top, left, right)
	# Screen bezel.
	var bezel := _front_quad(p, o, 0.2, 0.8, 0.66, 72.0, 130.0)
	_quad(ci, bezel[0], bezel[1], bezel[2], bezel[3], Color(0.1, 0.09, 0.16))
	if p["status"] == HallMap.STATUS_SOON:
		# A paper note taped across the front.
		var note := _front_quad(p, o, 0.26, 0.74, 0.845, 26.0, 46.0)
		_quad(ci, note[0], note[1], note[2], note[3], Color(0.85, 0.82, 0.7))
		ci.draw_line(_in_quad(note, 0.15, 0.4), _in_quad(note, 0.85, 0.4), Color(0.3, 0.1, 0.1), 2.0)
		ci.draw_line(_in_quad(note, 0.15, 0.7), _in_quad(note, 0.6, 0.7), Color(0.3, 0.1, 0.1), 2.0)


func _draw_cabinet_glow(ci: Node2D, p: Dictionary) -> void:
	var o: Vector2 = (ci.get_parent() as Node2D).position
	var tint: Color = p["color"]
	var power := _power(p)
	var screen := _front_quad(p, o, 0.24, 0.76, 0.661, 76.0, 126.0)
	var marquee := _front_quad(p, o, 0.16, 0.84, 0.661, 134.0, 147.0)
	_quad(ci, marquee[0], marquee[1], marquee[2], marquee[3],
			Color(0.05, 0.05, 0.1).lerp(tint, minf(0.1 + 0.9 * power, 1.0)))
	if power < 1.0:
		_quad(ci, screen[0], screen[1], screen[2], screen[3],
				Color(0.02, 0.02, 0.05).lerp(tint, 0.5 * power))
		return
	if p["index"] != 0:
		# A waiting machine: bars in its own colour, rising and falling.
		_quad(ci, screen[0], screen[1], screen[2], screen[3], Color(0.02, 0.03, 0.1))
		for i in 5:
			var u := 0.18 + i * 0.16
			var level := 0.25 + 0.5 * absf(sin(t * 2.2 + i * 1.3 + p["index"]))
			ci.draw_line(_in_quad(screen, u, 0.1), _in_quad(screen, u, 0.1 + 0.8 * level),
					tint, 4.0)
	else:
		# The working machine: a tiny maze with a yellow blip running laps.
		_quad(ci, screen[0], screen[1], screen[2], screen[3], Color(0.02, 0.03, 0.14))
		var blue := Color(0.3, 0.45, 1.0)
		var loop := [Vector2(0.14, 0.2), Vector2(0.86, 0.2), Vector2(0.86, 0.8), Vector2(0.14, 0.8)]
		for bar in [[0.3, 0.38, 0.7, 0.38], [0.3, 0.62, 0.7, 0.62], [0.5, 0.38, 0.5, 0.62]]:
			ci.draw_line(_in_quad(screen, bar[0], bar[1]), _in_quad(screen, bar[2], bar[3]), blue, 2.0)
		var lap := fmod(t * 0.35, 1.0) * 4.0
		for i in 16:
			var k := i / 4.0
			var side := int(k) % 4
			var uv: Vector2 = (loop[side] as Vector2).lerp(loop[(side + 1) % 4], k - int(k))
			if fposmod(k - lap, 4.0) < 2.6:
				ci.draw_circle(_in_quad(screen, uv.x, uv.y), 1.3, Color(1.0, 0.85, 0.7))
		var side_now := int(lap) % 4
		var at: Vector2 = (loop[side_now] as Vector2).lerp(loop[(side_now + 1) % 4], lap - int(lap))
		ci.draw_circle(_in_quad(screen, at.x, at.y), 3.2, YELLOW)
	# Scanline shimmer.
	var scan := fmod(t * 0.6, 1.0)
	ci.draw_line(_in_quad(screen, 0.0, scan), _in_quad(screen, 1.0, scan), Color(1, 1, 1, 0.12), 2.0)


func _draw_counter_part(ci: Node2D, p: Dictionary, tile: Vector2i) -> void:
	var o := ci.position
	var r := Rect2(tile.x, tile.y + 0.12, 1.0, 0.76)
	_box(ci, o, r, 0.0, 62.0, Color(0.5, 0.45, 0.72), Color(0.4, 0.35, 0.6), Color(0.28, 0.25, 0.44))
	# Glass strip along the front and a few prizes on top.
	var a := Iso.to_screen(Vector2(tile.x, r.end.y), 44.0) - o
	var b := Iso.to_screen(Vector2(tile.x + 1.0, r.end.y), 44.0) - o
	ci.draw_line(a, b, Color(0.6, 0.6, 0.9), 2.0)
	var first: Vector2i = p["tiles"][0]
	var prizes := [Color(1.0, 0.5, 0.7), Color(0.5, 0.9, 1.0), Color(1.0, 0.85, 0.4)]
	var col: Color = prizes[(tile.x - first.x) % prizes.size()]
	var box := Rect2(tile.x + 0.36, tile.y + 0.36, 0.26, 0.26)
	_box(ci, o, box, 62.0, 80.0, col, col.darkened(0.25), col.darkened(0.5))


func _draw_backdrop() -> void:
	var ci := backdrop
	var w := float(HallMap.WIDTH)
	var h := float(HallMap.HEIGHT)
	var zero := Vector2.ZERO
	# Floor slab edge.
	_box(ci, zero, Rect2(0, 0, w, h), -22.0, 0.0, FLOOR_B, Color(0.16, 0.14, 0.26), Color(0.11, 0.1, 0.2))
	for y in HallMap.HEIGHT:
		for x in HallMap.WIDTH:
			_quad(ci, Iso.to_screen(Vector2(x, y)), Iso.to_screen(Vector2(x + 1, y)),
					Iso.to_screen(Vector2(x + 1, y + 1)), Iso.to_screen(Vector2(x, y + 1)),
					FLOOR_A if (x + y) % 2 == 0 else FLOOR_B)
	# Back walls.
	_quad(ci, Iso.to_screen(Vector2(0, h)), Iso.to_screen(zero),
			Iso.to_screen(zero, WALL_H), Iso.to_screen(Vector2(0, h), WALL_H), WALL_LEFT)
	_quad(ci, Iso.to_screen(zero), Iso.to_screen(Vector2(w, 0)),
			Iso.to_screen(Vector2(w, 0), WALL_H), Iso.to_screen(zero, WALL_H), WALL_RIGHT)
	var seam := Color(0, 0, 0, 0.22)
	for y in range(0, HallMap.HEIGHT + 1):
		ci.draw_line(Iso.to_screen(Vector2(0, y)), Iso.to_screen(Vector2(0, y), WALL_H), seam, 2.0)
	for x in range(1, HallMap.WIDTH + 1):
		ci.draw_line(Iso.to_screen(Vector2(x, 0)), Iso.to_screen(Vector2(x, 0), WALL_H), seam, 2.0)
	var skirting := Color(0.18, 0.16, 0.3)
	_quad(ci, Iso.to_screen(Vector2(0, h)), Iso.to_screen(zero),
			Iso.to_screen(zero, 14.0), Iso.to_screen(Vector2(0, h), 14.0), skirting)
	_quad(ci, Iso.to_screen(zero), Iso.to_screen(Vector2(w, 0)),
			Iso.to_screen(Vector2(w, 0), 14.0), Iso.to_screen(zero, 14.0), skirting)

	# Window frame on the right wall.
	_quad(ci, Iso.to_screen(Vector2(8.2, 0), 74.0), Iso.to_screen(Vector2(10.8, 0), 74.0),
			Iso.to_screen(Vector2(10.8, 0), 192.0), Iso.to_screen(Vector2(8.2, 0), 192.0),
			Color(0.2, 0.18, 0.34))

	# Door to the back room on the left wall.
	_quad(ci, Iso.to_screen(Vector2(0, 8.1)), Iso.to_screen(Vector2(0, 6.9)),
			Iso.to_screen(Vector2(0, 6.9), 174.0), Iso.to_screen(Vector2(0, 8.1), 174.0),
			Color(0.5, 0.45, 0.7))
	_quad(ci, Iso.to_screen(Vector2(0, 8.0)), Iso.to_screen(Vector2(0, 7.0)),
			Iso.to_screen(Vector2(0, 7.0), 166.0), Iso.to_screen(Vector2(0, 8.0), 166.0),
			Color(0.12, 0.1, 0.2))
	_quad(ci, Iso.to_screen(Vector2(0, 7.9), 90.0), Iso.to_screen(Vector2(0, 7.1), 90.0),
			Iso.to_screen(Vector2(0, 7.1), 152.0), Iso.to_screen(Vector2(0, 7.9), 152.0),
			Color(0.2, 0.17, 0.32))

	# Cable along both walls, with a drop to every socket.
	var cable := Color(0.07, 0.06, 0.12)
	ci.draw_line(Iso.to_screen(Vector2(0, h), CABLE_Z), Iso.to_screen(zero, CABLE_Z), cable, 4.0)
	ci.draw_line(Iso.to_screen(zero, CABLE_Z), Iso.to_screen(Vector2(w, 0), CABLE_Z), cable, 4.0)
	for p in map.props:
		if p["kind"] != "cabinet":
			continue
		var s := _socket_grid(p)
		var plug := _plug_grid(p)
		ci.draw_line(Iso.to_screen(s, CABLE_Z), Iso.to_screen(s, SOCKET_Z), cable, 3.0)
		ci.draw_line(Iso.to_screen(s, SOCKET_Z), Iso.to_screen(plug, 16.0), cable, 3.0)
		var c := Iso.to_screen(s, SOCKET_Z)
		var along := Vector2(0.5, 0.25) if p["face"] == HallMap.FRONT_Y else Vector2(-0.5, 0.25)
		_quad(ci, c - along * 16.0 + Vector2(0, 10), c + along * 16.0 + Vector2(0, 10),
				c + along * 16.0 - Vector2(0, 10), c - along * 16.0 - Vector2(0, 10),
				Color(0.8, 0.8, 0.9))
		ci.draw_line(c - along * 5.0 - Vector2(0, 3), c - along * 5.0 + Vector2(0, 3), cable, 2.0)
		ci.draw_line(c + along * 5.0 - Vector2(0, 3), c + along * 5.0 + Vector2(0, 3), cable, 2.0)

	# Stairs down: a dark well with steps, fenced off.
	var st := Rect2(11, 7, 1, 2)
	_quad(ci, Iso.to_screen(st.position), Iso.to_screen(Vector2(st.end.x, st.position.y)),
			Iso.to_screen(st.end), Iso.to_screen(Vector2(st.position.x, st.end.y)),
			Color(0.03, 0.03, 0.06))
	for i in 6:
		var y := st.position.y + 0.15 + i * 0.3
		var shade := 0.34 - i * 0.05
		_quad(ci, Iso.to_screen(Vector2(11.08, y), -i * 7.0), Iso.to_screen(Vector2(11.92, y), -i * 7.0),
				Iso.to_screen(Vector2(11.92, y + 0.22), -i * 7.0), Iso.to_screen(Vector2(11.08, y + 0.22), -i * 7.0),
				Color(shade, shade * 0.9, shade * 1.4))
	var rail := Color(0.75, 0.7, 0.4)
	for y in [7.0, 8.0, 9.0]:
		ci.draw_line(Iso.to_screen(Vector2(11, y)), Iso.to_screen(Vector2(11, y), 34.0), rail, 3.0)
	ci.draw_line(Iso.to_screen(Vector2(11, 7), 30.0), Iso.to_screen(Vector2(11, 9), 30.0), rail, 2.0)
	ci.draw_line(Iso.to_screen(Vector2(11, 7), 16.0), Iso.to_screen(Vector2(11, 9), 16.0), rail, 2.0)
	ci.draw_line(Iso.to_screen(Vector2(11, 7), 30.0), Iso.to_screen(Vector2(12, 7), 30.0), rail, 2.0)
	ci.draw_line(Iso.to_screen(Vector2(12, 7)), Iso.to_screen(Vector2(12, 7), 34.0), rail, 3.0)


## Where on the wall line a cabinet's socket sits (grid position).
func _socket_grid(p: Dictionary) -> Vector2:
	var tile: Vector2i = p["tiles"][0]
	if p["face"] == HallMap.FRONT_Y:
		return Vector2(tile.x + 1.3, 0)
	return Vector2(0, tile.y + 1.3)


## The cabinet's side edge nearest its socket, on the wall line.
func _socket_side(p: Dictionary) -> Vector2:
	var tile: Vector2i = p["tiles"][0]
	if p["face"] == HallMap.FRONT_Y:
		return Vector2(tile.x + 1.0, 0)
	return Vector2(0, tile.y + 1.0)


## Where a cabinet's cable ends, on the floor beside it.
func _plug_grid(p: Dictionary) -> Vector2:
	var s := _socket_grid(p)
	return s + Vector2(p["face"]) * 0.3 - (s - _socket_side(p)) * 1.4


func _draw_wall_glow() -> void:
	var ci := wall_glow
	# Night and rain behind the window.
	var win := [Iso.to_screen(Vector2(8.3, 0), 80.0), Iso.to_screen(Vector2(10.7, 0), 80.0),
			Iso.to_screen(Vector2(10.7, 0), 186.0), Iso.to_screen(Vector2(8.3, 0), 186.0)]
	_quad(ci, win[0], win[1], win[2], win[3], Color(0.03, 0.05, 0.13))
	for i in 14:
		var u := fmod(i * 0.377 + 0.05, 1.0)
		var v := fmod(i * 0.619 + t * (0.9 + 0.05 * i), 0.85)
		ci.draw_line(_in_quad(win, u, 1.0 - v), _in_quad(win, u, 1.0 - v - 0.13),
				Color(0.45, 0.6, 0.9, 0.5), 1.0)
	ci.draw_line(_in_quad(win, 0.5, 0.0), _in_quad(win, 0.5, 1.0), Color(0.12, 0.11, 0.2), 3.0)

	# Padlock on the back-room door.
	var lock := Iso.to_screen(Vector2(0, 7.5), 78.0)
	ci.draw_arc(lock + Vector2(0, -7), 6.0, PI, TAU, 10, Color(0.8, 0.65, 0.2), 2.5)
	ci.draw_rect(Rect2(lock + Vector2(-8, -7), Vector2(16, 13)), Color(0.8, 0.65, 0.2))

	# The yellow sparkle trail running along the cable into the socket.
	if spark_path.size() < 3 or (cut_on and cut_t < CUT_LIGHT_AT):
		return
	var count := 16
	for i in count:
		var k := fmod(t * 0.16 + float(i) / count, 1.0)
		_draw_spark(ci, _along(spark_path, k), i)
	var socket := spark_path[spark_path.size() - 2]
	var beat := 0.5 + 0.5 * sin(t * 6.0)
	ci.draw_circle(socket, 9.0 + 4.0 * beat, Color(1.0, 0.85, 0.2, 0.18 + 0.12 * beat))


func _draw_spark(ci: CanvasItem, c: Vector2, i: int) -> void:
	var twinkle := 0.5 + 0.5 * sin(t * 13.0 + i * 2.4)
	var jitter := Vector2(sin(t * 9.0 + i * 1.7), cos(t * 11.0 + i * 2.9)) * 2.5
	ci.draw_circle(c + jitter, 5.0 + 3.0 * twinkle, Color(1.0, 0.8, 0.1, 0.16))
	ci.draw_circle(c + jitter, 1.8 + 1.6 * twinkle, Color(1.0, 0.92, 0.4, 0.55 + 0.45 * twinkle))
	if i % 3 == 0:
		var arm := 4.0 + 3.0 * twinkle
		ci.draw_line(c + jitter - Vector2(arm, 0), c + jitter + Vector2(arm, 0), Color(1, 1, 0.8, 0.8), 1.0)
		ci.draw_line(c + jitter - Vector2(0, arm), c + jitter + Vector2(0, arm), Color(1, 1, 0.8, 0.8), 1.0)


## Point at share `k` (0..1) of a polyline's length.
func _along(path: PackedVector2Array, k: float) -> Vector2:
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	var left := clampf(k, 0.0, 1.0) * total
	for i in path.size() - 1:
		var seg := path[i].distance_to(path[i + 1])
		if left <= seg and seg > 0.0:
			return path[i].lerp(path[i + 1], left / seg)
		left -= seg
	return path[path.size() - 1]


## Neon in the hall: the classic ghost shape in glowing cyan.
func _draw_neon() -> void:
	# Opacity comes from self_modulate (see _sync_neon); the glow around him
	# grows with the pieces as well.
	var ci := neon_node
	var body := CYAN
	var r := 22.0
	var c := Vector2(0, -40.0 + sin(t * 3.0) * 4.0)
	var glow: float = 0.03 + 0.07 * progress.ratio()
	for k in 3:
		ci.draw_circle(c, r * (2.0 - 0.35 * k), Color(CYAN, glow))
	Painter.spirit(ci, c, r, look, t, body, Painter.EYE_WHITE, Painter.PUPIL_DARK)


func _centred(ci: CanvasItem, at: Vector2, text: String, size: int, color: Color) -> void:
	ci.draw_string(font, at - Vector2(300, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 600, size, color)


func _draw_overlay() -> void:
	var ci := overlay
	for p in map.props:
		if p["name"] == "":
			continue
		var at := Iso.to_screen(p["anchor"], p["height"])
		var col: Color = p["color"]
		var sub: String = p["sub"]
		if p["kind"] == "cabinet":
			var power := _power(p)
			col = col.darkened(clampf(0.8 - 0.8 * power, 0.0, 0.75))
			if cut_on and p == cut_from and cut_t < CUT_HOP_END:
				sub = ""
		elif p["kind"] != "stairs" or p["status"] == HallMap.STATUS_DARK:
			col = col.darkened(0.3)
		if sub != "":
			_centred(ci, at, sub, 8, p["sub_color"])
			at.y -= 12.0
		_centred(ci, at, p["name"], 8, col)

	if cut_on:
		_draw_cutscene(ci)
		return
	var text := ""
	var target := {}
	if message_timer > 0.0:
		text = message
		target = message_prop
	elif not active_prop.is_empty():
		text = active_prop["prompt"]
		target = active_prop
	if text == "":
		return
	var lift := 34.0 if target["sub"] != "" else 22.0
	var at := Iso.to_screen(target["anchor"], target["height"] + lift)
	at.y += sin(t * 4.0) * 2.0
	var width := text.length() * 8.0 + 16.0
	var box := Rect2(at.x - width * 0.5, at.y - 14.0, width, 20.0)
	var edge := YELLOW if message_timer > 0.0 else CYAN
	ci.draw_rect(box, Color(0, 0, 0, 0.85))
	ci.draw_rect(box, edge, false, 1.0)
	_centred(ci, at, text, 8, Color.WHITE if message_timer > 0.0 else edge)


# ------------------------------------------------------------ cutscene

func _draw_cutscene(ci: CanvasItem) -> void:
	var socket := Iso.to_screen(_socket_grid(cut_from), SOCKET_Z)
	if cut_t < CUT_HOP_END:
		# Out of the screen, one hop on the floor, then into the wall socket.
		var tile: Vector2i = cut_from["tiles"][0]
		var face := Vector2(cut_from["face"])
		var screen_at := Iso.to_screen(Vector2(tile) + Vector2(0.5, 0.5) + face * 0.2, 100.0)
		var floor_at := Iso.to_screen(cut_from["stand"] + (_socket_grid(cut_from)
				- _socket_side(cut_from)) * 1.6, 18.0)
		var k := cut_t / CUT_HOP_END
		var at: Vector2
		var fwd: Vector2
		var r := 15.0
		if k < 0.45:
			var u := k / 0.45
			at = screen_at.lerp(floor_at, u) + Vector2(0, -sin(u * PI) * 34.0)
			fwd = floor_at - screen_at
		else:
			var u := (k - 0.45) / 0.55
			at = floor_at.lerp(socket, u) + Vector2(0, -sin(u * PI) * 46.0)
			fwd = socket - floor_at
			r = lerpf(15.0, 4.0, u * u)
		CutsceneArt.draw_escapee(ci, at, r, fwd.normalized(), t)
		return

	var puff := (cut_t - CUT_HOP_END) / 0.5
	if puff < 1.0:
		ci.draw_arc(socket, 6.0 + 26.0 * puff, 0.0, TAU, 24, Color(1.0, 0.9, 0.4, 1.0 - puff), 2.0)
	if cut_t < CUT_LIGHT_AT:
		var head := (cut_t - CUT_HOP_END) / (CUT_LIGHT_AT - CUT_HOP_END)
		for i in 12:
			var k := head - i * 0.022
			if k >= 0.0:
				_draw_spark(ci, _along(cut_path, k), i)
		ci.draw_circle(_along(cut_path, head), 6.0, Color(1.0, 1.0, 0.85, 0.9))
	elif not cut_to.is_empty():
		# The next cabinet comes on with a flash.
		var k := (cut_t - CUT_LIGHT_AT) / (CUT_LENGTH - CUT_LIGHT_AT)
		var at := Iso.to_screen(cut_to["anchor"], 100.0)
		ci.draw_arc(at, 20.0 + 90.0 * k, 0.0, TAU, 32, Color(cut_to["color"], 0.8 * (1.0 - k)), 3.0)
		ci.draw_circle(at, 46.0, Color(cut_to["color"], 0.25 * (1.0 - k)))


## The thing that got away, as a ball of sparks. Same arguments as
## CutsceneArt.draw_escapee(ci, pos, r, fwd, t), so the two can be swapped.
func _draw_escapee(ci: CanvasItem, at: Vector2, r: float, fwd: Vector2, time: float) -> void:
	var col: Color = cut_from["color"]
	for k in 4:
		ci.draw_circle(at - fwd * r * 0.7 * k, r * (1.0 - 0.2 * k), Color(col, 0.28 - 0.06 * k))
	ci.draw_circle(at, r * 1.7, Color(col, 0.12))
	ci.draw_circle(at, r * 0.75, col)
	ci.draw_circle(at, r * 0.4, Color(1, 1, 0.9))
	for i in 6:
		var dir := Vector2.from_angle(time * 7.0 + i * TAU / 6.0)
		ci.draw_line(at + dir * r * 0.9, at + dir * r * (1.3 + 0.3 * sin(time * 19.0 + i)),
				Color(1, 1, 0.8, 0.9), 1.5)


func _draw_hud() -> void:
	hud.draw_string(font, Vector2(24, 44), "MAIN HALL", HORIZONTAL_ALIGNMENT_LEFT, -1, 16,
			Color(0.8, 0.78, 1.0))

	# BODY: one segment for every piece Neon has back.
	hud.draw_string(font, Vector2(24, 80), "BODY", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, CYAN)
	var total: int = progress.total()
	for i in total:
		var seg := Rect2(66 + i * 24, 68, 20, 13)
		var filled: bool = i < progress.pieces
		if filled and cut_on and i == progress.pieces - 1 and cut_t < CUT_TEXT_SWITCH:
			# The piece that just came back blinks in.
			filled = fmod(cut_t, 0.3) < 0.18
		if filled:
			hud.draw_rect(seg, CYAN)
		else:
			hud.draw_rect(seg, Color(0.05, 0.12, 0.16))
		hud.draw_rect(seg, Color(CYAN, 0.55), false, 1.0)
	hud.draw_string(font, Vector2(66 + total * 24 + 6, 80), "%d/%d" % [progress.pieces, total],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.75, 0.85, 0.95))

	if cut_on:
		var line := CUT_TEXT_A if cut_t < CUT_TEXT_SWITCH else CUT_TEXT_B
		var col := CYAN if cut_t < CUT_TEXT_SWITCH else YELLOW
		hud.draw_rect(Rect2(0, 644, SCREEN.x, 44), Color(0, 0, 0, 0.6))
		hud.draw_string(font, Vector2(0, 676), line, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 16, col)
		if not no_input:
			hud.draw_string(font, Vector2(0, 706), "ENTER: SKIP", HORIZONTAL_ALIGNMENT_RIGHT,
					SCREEN.x - 20, 8, Color(0.45, 0.5, 0.65))
		return
	if hint_timer > 0.0:
		var alpha := clampf(hint_timer, 0.0, 1.0) * clampf(HINT_TIME - hint_timer, 0.0, 1.0)
		hud.draw_string(font, Vector2(0, 676), "Follow the yellow sparks",
				HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 16, Color(YELLOW, alpha))
	hud.draw_string(font, Vector2(0, 704), "ARROWS / WASD  MOVE     ENTER / E  INTERACT",
			HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 8, Color(0.5, 0.55, 0.7))
