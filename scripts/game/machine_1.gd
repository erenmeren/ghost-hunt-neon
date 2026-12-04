extends "res://scripts/game/machine.gd"
## Machine 1 as a registry scene: hosts the maze game (game.gd) as a child and
## turns its exit reasons into the machine interface signals.
##
## Extra context keys the app may add:
##   session     shared HallSession (the hunt carries on after a pause-exit).
##   standalone  true for the --demo flags: the game loops by itself and never
##               asks to be left.

const Game = preload("res://scripts/game/game.gd")

const EXIT_SIGNALS := {"clear": "won", "over": "lost", "menu": "quit_to_arcade"}

var game: Node2D


func _ready() -> void:
	game = Node2D.new()
	game.set_script(Game)
	game.hosted = true
	game.exit_requested.connect(_on_exit)
	add_child(game)


func _on_start() -> void:
	if game == null:
		return
	game.hosted = not context.get("standalone", false)
	game.session = context.get("session")
	game.start_machine(context.get("demo", false))


## Name of the interface signal for one of game.gd's exit reasons ("" if unknown).
static func signal_for(reason: String) -> String:
	return EXIT_SIGNALS.get(reason, "")


func _on_exit(reason: String) -> void:
	var sig := signal_for(reason)
	if sig != "":
		emit_signal(sig)
