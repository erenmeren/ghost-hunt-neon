extends "res://scripts/game/machine.gd"
## Debug stand-in for a machine that is not built yet: W wins, L loses,
## Esc goes back to the arcade. In demo mode it wins by itself.

const FONT_PATH := "res://assets/fonts/PressStart2P-Regular.ttf"
const SCREEN := Vector2(1280, 720)
const AUTO_WIN_AFTER := 1.5

var font: Font
var time := 0.0
var done := false


func _ready() -> void:
	var f := FontFile.new()
	font = f if f.load_dynamic_font(FONT_PATH) == OK else ThemeDB.fallback_font


func _on_start() -> void:
	time = 0.0
	done = false
	queue_redraw()


func _process(delta: float) -> void:
	time += delta
	if not done and context.get("demo", false) and time >= AUTO_WIN_AFTER:
		_finish(won)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if done or key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_W:
			_finish(won)
		KEY_L:
			_finish(lost)
		KEY_ESCAPE:
			_finish(quit_to_arcade)
		_:
			return
	get_viewport().set_input_as_handled()


func _finish(sig: Signal) -> void:
	done = true
	sig.emit()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color.BLACK)
	var color: Color = context.get("color", Color.WHITE)
	draw_string(font, Vector2(0, 330), str(context.get("name", "MACHINE")),
			HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 40, color)
	draw_string(font, Vector2(0, 400), "W: win  L: lose",
			HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 16, Color(0.8, 0.85, 0.95))
