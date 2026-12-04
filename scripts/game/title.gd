extends Node2D
## The title screen and its menu: CONTINUE (only with a save) and NEW GAME.
## Up/down to move, Enter to choose; the app listens to `chosen`.

signal chosen(item: String)

const Painter = preload("res://scripts/game/painter.gd")
const Flow = preload("res://scripts/logic/flow.gd")
const UiFont = preload("res://scripts/game/ui_font.gd")

const SCREEN := Vector2(1280, 720)
const CYAN := Color(0.25, 1.0, 1.0)
const TITLE := "GHOST HUNT: NEON"
const TAGLINE := "Midnight. Lightning. Catch Pac-Man."

var font: Font
var items: Array = [Flow.ITEM_NEW]
var choice := 0
var anim_time := 0.0


func _ready() -> void:
	if font == null:
		font = UiFont.load_font()


func setup(shared_font: Font) -> void:
	font = shared_font


## Shows the menu again with these items, the first one selected.
func open(menu: Array) -> void:
	items = menu
	choice = 0
	anim_time = 0.0
	queue_redraw()


func set_active(on: bool) -> void:
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	anim_time += minf(delta, 0.05)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_UP, KEY_W:
			choice = Flow.move_menu(choice, -1, items.size())
		KEY_DOWN, KEY_S:
			choice = Flow.move_menu(choice, 1, items.size())
		KEY_ENTER, KEY_KP_ENTER:
			chosen.emit(items[choice])
		_:
			return
	get_viewport().set_input_as_handled()


func _centred(y: float, text: String, size: int, color: Color) -> void:
	draw_string(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, size, color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.01, 0.01, 0.04))
	var pulse := 0.5 + 0.5 * sin(anim_time * 3.0)
	for k in 3:
		var off := (3 - k) * 2.0
		for dv in [Vector2(off, 0), Vector2(-off, 0), Vector2(0, off), Vector2(0, -off)]:
			draw_string(font, Vector2(0, 250) + dv, TITLE, HORIZONTAL_ALIGNMENT_CENTER,
					SCREEN.x, 56, Color(CYAN, 0.05 + 0.05 * pulse))
	_centred(250, TITLE, 56, CYAN)
	_centred(322, TAGLINE, 16, Color(0.8, 0.85, 1.0))
	var mouth := 0.5 + 0.5 * sin(anim_time * 12.0)
	Painter.critter(self, Vector2(700, 410), 26.0, Vector2.RIGHT, anim_time, mouth,
			Color(1.0, 0.86, 0.1), Painter.EYE_WHITE, Painter.PUPIL_DARK)
	Painter.spirit(self, Vector2(590, 410), 30.0, Vector2.RIGHT, anim_time, CYAN,
			Painter.EYE_WHITE, Painter.PUPIL_DARK)

	var y := 520.0 if items.size() > 1 else 544.0
	for i in items.size():
		var on := i == choice
		var blink := on and fmod(anim_time, 1.0) < 0.6
		_centred(y + i * 48.0, ("> " if blink else "  ") + str(items[i]) + "  ", 24,
				Color.WHITE if on else Color(0.45, 0.5, 0.65))
	_centred(670, "UP / DOWN  SELECT     ENTER  START", 8, Color(0.5, 0.55, 0.7))
