extends RefCounted
## What the app does between screens, kept free of nodes so it can be tested:
## the title menu and what happens to the progress when a machine ends.

const Progress = preload("res://scripts/logic/progress.gd")
const SaveGame = preload("res://scripts/logic/save_game.gd")
const Registry = preload("res://scripts/logic/machine_registry.gd")

const ITEM_CONTINUE := "CONTINUE"
const ITEM_NEW := "NEW GAME"

const GO_HALL := "hall"      # only with --hall-mode
const GO_TITLE := "title"
const GO_ESCAPE := "escape"  # the escape cutscene, then next_step()
const GO_MACHINE := "machine"
const GO_SOON := "soon"      # the next machine is not built yet
const GO_END := "end"        # every machine is beaten


## The title menu: CONTINUE is only offered when there is a save.
static func menu_items(has_save: bool) -> Array:
	return [ITEM_CONTINUE, ITEM_NEW] if has_save else [ITEM_NEW]


## Up/down in a menu of `count` items, wrapping round.
static func move_menu(choice: int, step: int, count: int) -> int:
	return posmod(choice + step, count) if count > 0 else 0


## NEW GAME: the old save is thrown away.
static func new_game(progress, path := SaveGame.DEFAULT_PATH) -> void:
	progress.reset()
	SaveGame.delete(path)


## CONTINUE: take over the saved pieces. False when there is no usable save.
static func continue_game(progress, path := SaveGame.DEFAULT_PATH) -> bool:
	var saved = SaveGame.load_progress(path)
	if saved == null:
		return false
	progress.pieces = saved.pieces
	return true


## A machine was won: one more piece (saved at once) and the next target.
## `piece` is false when the machine was not the target; nothing changes then.
## The escape cutscene follows; with `hall_mode` Neon is back in the hall.
static func on_won(progress, index: int, path := SaveGame.DEFAULT_PATH,
		hall_mode := false) -> Dictionary:
	var piece: bool = SaveGame.record_win(progress, index, path)
	return {"go": GO_HALL if hall_mode else GO_ESCAPE, "piece": piece, "cutscene": piece,
			"next_target": progress.current_target()}


## A machine was lost: the save is gone and the whole game starts again.
static func on_lost(progress, path := SaveGame.DEFAULT_PATH) -> Dictionary:
	SaveGame.game_over(progress, path)
	return {"go": GO_TITLE, "piece": false, "cutscene": false,
			"next_target": progress.current_target()}


## Left through the pause menu: back to the title, the save stays as it is.
static func on_quit(progress) -> Dictionary:
	return {"go": GO_TITLE, "piece": false, "cutscene": false,
			"next_target": progress.current_target()}


## What comes after the intro, after the escape cutscene or after CONTINUE:
## the machine to play ("machine"), a COMING SOON card ("soon") or the end of
## the game ("end"). With `hall_mode` it is always the hall.
static func next_step(progress, debug_placeholders := false, hall_mode := false) -> Dictionary:
	var index: int = progress.current_target()
	if hall_mode:
		return {"go": GO_HALL, "index": index}
	if index < 0:
		return {"go": GO_END, "index": -1}
	if Registry.scene_for(index, debug_placeholders) != "":
		return {"go": GO_MACHINE, "index": index}
	return {"go": GO_SOON, "index": index}


## Card for the steps that have no machine to start: [headline, line, prompt].
## Empty for every other step.
static func end_card(step: Dictionary) -> Array:
	match step.get("go", ""):
		GO_END:
			return ["ALL PIECES BACK", "THE END", "PRESS ENTER"]
		GO_SOON:
			return ["NEXT: %s" % Registry.entry(step.get("index", -1)).get("name", ""),
					"COMING SOON", "PRESS ENTER"]
	return []
