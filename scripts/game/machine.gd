extends Node2D
## Interface every machine scene follows.
##
## The app instantiates the scene from the registry entry, connects the three
## signals and calls `start(context)` with Registry.context(index, demo):
##   index, id, name, color, difficulty (1..7), demo (plays itself).
## The machine then runs until it emits exactly one of the signals.

@warning_ignore("unused_signal")
signal won
@warning_ignore("unused_signal")
signal lost
@warning_ignore("unused_signal")
signal quit_to_arcade

var context := {}


func start(ctx: Dictionary) -> void:
	context = ctx
	_on_start()


## Override: set the machine up for `context`.
func _on_start() -> void:
	pass
