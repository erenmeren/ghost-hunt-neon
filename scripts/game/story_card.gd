extends Node2D
## A plain text card between screens: `MACHINE 2: PLATFORM`, or
## `NEXT: PLATFORM / COMING SOON / PRESS ENTER`. Enter closes it; with
## `auto_after` > 0 it also closes by itself. Emits `finished` once.

signal finished

const Art = preload("res://scripts/game/cutscene_art.gd")

const SCREEN := Vector2(1280, 720)
const SKIP_GUARD := 0.25
const SIZES := [32, 24, 16]

var font: Font
var lines: Array = []
var auto_after := 0.0
var color := Art.CYAN
var body_pieces := -1    # >= 0 draws the BODY meter with this many pieces
var body_total := 7
var time := 0.0
var done := false


func setup(shared_font: Font, card_lines: Array, auto := 0.0, accent := Art.CYAN) -> void:
	font = shared_font
	lines = card_lines
	auto_after = auto
	color = accent


func skip() -> void:
	if not done:
		done = true
		finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or done:
		return
	if time > SKIP_GUARD and key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		skip()


func _process(delta: float) -> void:
	if done:
		return
	time += minf(delta, 0.05)
	queue_redraw()
	if auto_after > 0.0 and time >= auto_after:
		skip()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.01, 0.01, 0.04))
	var y := 330.0 if lines.size() <= 1 else 290.0
	for i in lines.size():
		var text := str(lines[i])
		var size: int = SIZES[mini(i, SIZES.size() - 1)]
		var col := color if i == 0 else Color(0.85, 0.9, 1.0)
		if i == lines.size() - 1 and i > 0 and fmod(time, 1.0) > 0.6:
			col = Color(col, 0.35)
		draw_string(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, size, col)
		y += 70.0 if i == 0 else 60.0
	if body_pieces >= 0:
		Art.body_meter(self, font, body_pieces, body_total, 0.0, Vector2(500, 560))
