extends Node2D
## Ghost Hunt: Neon. Runs the flow:
##   title -> intro cutscene -> machine 1 -> escape cutscene -> next machine ...
## A machine that is not built yet gets a COMING SOON card and the game goes
## back to the title; the save stays, so CONTINUE leads straight back there.
## Every machine is started through the registry (see machine.gd for the
## interface); the progress rules live in scripts/logic/flow.gd.
##
## Command line (after `--`):
##   --hall-mode      The old flow: Neon walks through the arcade hall between
##                    the machines (title -> intro -> hall <-> machine).
##   --debug-placeholders  Unbuilt machines can be played (placeholder scene).
## Demos, all without input and on their own save file:
##   --intro-demo     Title -> intro cutscene -> machine 1 (plays itself); with
##                    --hall-mode the intro ends in the hall.
##   --escape-demo    Machine 1 is forced to "won" after 2 s; escape cutscene;
##                    COMING SOON card; title with CONTINUE.
##   --flow-demo      The whole flow: title -> NEW GAME -> intro (skipped after
##                    4 s) -> machine 1 (forced win) -> escape cutscene -> COMING
##                    SOON card -> title -> CONTINUE -> COMING SOON card -> title.
##                    With --debug-placeholders it runs through all seven
##                    machines to the end card instead (about 70 s).
##   --transition-demo=N  Starts with the escape cutscene of machine N (1..7,
##                    1 when left out) as if it had just been won: N=3 shows
##                    the way from machine 3 to machine 4, N=7 the last one
##                    back to machine 1. Then the flow goes on: COMING SOON or
##                    end card and the title; with --debug-placeholders the
##                    next machines and their cutscenes.
##   --hall-demo      Hall mode. Neon walks to the target cabinet by himself,
##                    waits a second and enters it.
##   --progress-demo  Hall mode, debug placeholders on. Hall with 0 pieces, Neon
##                    walks to machine 1, which is forced to "won" after 2 s;
##                    cutscene; he walks to cabinet 2, the placeholder wins by
##                    itself; second cutscene, ending with BODY 2/7.
##   --demo           Start machine 1 directly, playing by itself.
##   --power-test     With --demo: Pac-Man reaches a power pellet within seconds.
##   --gameover-demo  With --demo: the maze reaches GAME OVER quickly.

const Hall = preload("res://scripts/game/hall.gd")
const CutsceneIntro = preload("res://scripts/game/cutscene_intro.gd")
const CutsceneEscape = preload("res://scripts/game/cutscene_escape.gd")
const StoryCard = preload("res://scripts/game/story_card.gd")
const UiFont = preload("res://scripts/game/ui_font.gd")
const HallSession = preload("res://scripts/logic/hall_session.gd")
const Registry = preload("res://scripts/logic/machine_registry.gd")
const Progress = preload("res://scripts/logic/progress.gd")
const SaveGame = preload("res://scripts/logic/save_game.gd")
const Flow = preload("res://scripts/logic/flow.gd")

const TITLE_SCENE := "res://scenes/title.tscn"
const DEMO_SAVE := "user://demo_save.json"
const SCREEN := Vector2(1280, 720)
## Demos: machine 1 is declared won after this long.
const FORCED_WIN_AFTER := 2.0
const PROGRESS_DEMO_WINS := 2
## Demos: how long the title and a card stay before the demo moves on.
const DEMO_TITLE_WAIT := 3.0
const DEMO_CARD_TIME := 3.0
## --flow-demo: the intro is skipped after this long; the first and the last
## escape cutscene play in full, the ones between are skipped after
## FLOW_DEMO_ESCAPE_SKIP.
const FLOW_DEMO_INTRO_SKIP := 4.0
const FLOW_DEMO_ESCAPE_SKIP := 3.0

enum State { TITLE, INTRO, HALL, MACHINE, ESCAPE, CARD }

var state := State.TITLE
var session
var progress
var save_path := SaveGame.DEFAULT_PATH
var debug_placeholders := false
var hall_mode := false
var machine: Node2D
var machine_index := -1
var machine_layer: CanvasLayer
var scene_layer: CanvasLayer
var title: Node2D
var hall: Node2D        # only in hall mode
var scene: Node2D       # the running cutscene or card
var fader: Node2D
var font: Font

var hall_demo := false
var transition_from := -1   # --transition-demo: the machine that was "just won"
var intro_demo := false
var escape_demo := false
var flow_demo := false
var progress_demo := false
var auto_demo := false  # a demo of the normal flow: nothing waits for input
var demo_wins := 0
var demo_stage := 0
var state_time := 0.0
var fade := 0.0


## The machine a `--transition-demo` or `--transition-demo=N` argument names
## (0-based; N is clamped to the machines there are), -1 without one.
static func transition_arg(args: PackedStringArray) -> int:
	for a in args:
		if a == "--transition-demo":
			return 0
		if a.begins_with("--transition-demo="):
			return clampi(int(a.trim_prefix("--transition-demo=")) - 1, 0, Registry.STORY_COUNT - 1)
	return -1


## What the command line asks for. At most one demo runs: the maze demos win
## over the hall demos, those over --transition-demo, that over --flow-demo,
## --escape-demo and --intro-demo.
## The hall is only walked with --hall-mode (or in one of the hall demos).
static func options(args: PackedStringArray) -> Dictionary:
	var maze_only := args.has("--demo") or args.has("--power-test") or args.has("--gameover-demo")
	var with_wins := args.has("--progress-demo") and not maze_only
	var hall_walk := args.has("--hall-demo") and not maze_only and not with_wins
	var hall_demos := hall_walk or with_wins
	var transition := -1 if maze_only or hall_demos else transition_arg(args)
	var flow := args.has("--flow-demo") and not maze_only and not hall_demos and transition < 0
	var escape := args.has("--escape-demo") and not maze_only and not hall_demos and not flow \
			and transition < 0
	var intro_only := args.has("--intro-demo") and not maze_only and not hall_demos \
			and not flow and not escape and transition < 0
	return {
		"maze_only": maze_only,
		"progress_demo": with_wins,
		"hall_demo": hall_walk,
		"flow_demo": flow,
		"escape_demo": escape,
		"intro_demo": intro_only,
		"transition_demo": transition >= 0,
		"transition_from": transition,
		"hall_mode": hall_demos or (args.has("--hall-mode") and not maze_only
				and not flow and not escape and transition < 0),
		"debug_placeholders": with_wins or args.has("--debug-placeholders"),
		"demo_save": maze_only or hall_demos or flow or escape or intro_only or transition >= 0,
	}


func _ready() -> void:
	var opt := options(OS.get_cmdline_user_args())
	var maze_only: bool = opt["maze_only"]
	progress_demo = opt["progress_demo"]
	hall_demo = opt["hall_demo"]
	flow_demo = opt["flow_demo"]
	escape_demo = opt["escape_demo"]
	intro_demo = opt["intro_demo"]
	transition_from = opt["transition_from"]
	auto_demo = intro_demo or escape_demo or flow_demo or transition_from >= 0
	hall_mode = opt["hall_mode"]
	debug_placeholders = opt["debug_placeholders"]
	var hall_demos := hall_demo or progress_demo
	if opt["demo_save"]:
		# Demos never touch the real save.
		save_path = DEMO_SAVE
		if not intro_demo:
			SaveGame.delete(save_path)
	session = HallSession.new()
	progress = Progress.new()
	font = UiFont.load_font()

	machine_layer = CanvasLayer.new()
	machine_layer.layer = 1
	add_child(machine_layer)

	if hall_mode:
		hall = Node2D.new()
		hall.set_script(Hall)
		hall.setup(session, progress, font, debug_placeholders)
		hall.no_input = hall_demos
		add_child(hall)
		hall.machine_entered.connect(_on_machine_entered)
		hall.cutscene_done.connect(_on_cutscene_done)

	var title_layer := CanvasLayer.new()
	title_layer.layer = 2
	add_child(title_layer)
	title = load(TITLE_SCENE).instantiate()
	title.setup(font)
	title_layer.add_child(title)
	title.chosen.connect(_on_title_chosen)

	scene_layer = CanvasLayer.new()
	scene_layer.layer = 10
	add_child(scene_layer)

	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 20
	add_child(fade_layer)
	fader = Node2D.new()
	fader.draw.connect(func() -> void:
		if fade > 0.0:
			fader.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0, 0, 0, fade)))
	fade_layer.add_child(fader)

	if maze_only:
		_start_machine(0, true, true)
	elif hall_demos:
		_set_state(State.HALL)
		hall.walk_to(progress.current_target())
	elif escape_demo:
		_start_machine(0, true)
	elif transition_from >= 0:
		# As if machine `transition_from` had just been won.
		progress.pieces = transition_from + 1
		demo_wins = 1
		_play_escape(transition_from, transition_from, progress.current_target())
	else:
		_show_title()
	fade = 0.0


func _set_state(next: State) -> void:
	_clear_scene()
	state = next
	state_time = 0.0
	fade = 1.0
	title.set_active(next == State.TITLE)
	if hall != null:
		hall.set_active(next == State.HALL)


func _log(what: String) -> void:
	print("[%s] %s" % ["hall" if hall_mode else "flow", what])


# ----------------------------------------------------- cutscenes and cards

## Puts a cutscene or card on screen; it reports back with `finished`.
func _show_scene(node: Node2D, on_finished: Callable) -> void:
	_clear_scene()
	scene = node
	scene.finished.connect(on_finished)
	scene_layer.add_child(scene)


func _clear_scene() -> void:
	if scene != null:
		scene.queue_free()
		scene = null


func _play_intro() -> void:
	_log("intro")
	_set_state(State.INTRO)
	var intro := Node2D.new()
	intro.set_script(CutsceneIntro)
	intro.setup(font)
	intro.demo = auto_demo
	_show_scene(intro, _on_intro_done)


func _on_intro_done() -> void:
	if state == State.INTRO:
		_go_next()


## `before` is the number of pieces Neon had before machine `beaten` was won.
func _play_escape(before: int, beaten: int, next: int) -> void:
	_log("escape cutscene: machine %d -> %s" % [beaten + 1,
			"machine %d" % (next + 1) if next >= 0 else "the end"])
	_set_state(State.ESCAPE)
	var escape := Node2D.new()
	escape.set_script(CutsceneEscape)
	escape.setup(font, before, beaten, next, auto_demo)
	_show_scene(escape, _on_escape_done)


func _on_escape_done() -> void:
	if state == State.ESCAPE:
		_go_next()


## COMING SOON or THE END; afterwards the title. The save is left alone.
func _show_card(step: Dictionary) -> void:
	var lines := Flow.end_card(step)
	_log("card: %s" % " / ".join(PackedStringArray(lines.slice(0, 2))))
	_set_state(State.CARD)
	var card := Node2D.new()
	card.set_script(StoryCard)
	card.setup(font, lines, DEMO_CARD_TIME if auto_demo else 0.0)
	card.body_pieces = progress.pieces
	card.body_total = progress.total()
	_show_scene(card, _on_card_done)


func _on_card_done() -> void:
	if state == State.CARD:
		_show_title()


## After the intro, an escape cutscene or CONTINUE: on to the current target.
func _go_next() -> void:
	var step := Flow.next_step(progress, debug_placeholders, hall_mode)
	match step["go"]:
		Flow.GO_HALL:
			_log("in the hall, target %d" % (step["index"] + 1))
			_set_state(State.HALL)
		Flow.GO_MACHINE:
			_start_machine(step["index"], auto_demo)
		_:
			_show_card(step)


# --------------------------------------------------------------- title

func _show_title() -> void:
	var items := Flow.menu_items(SaveGame.exists(save_path))
	_log("title (%s)" % ", ".join(PackedStringArray(items)))
	title.open(items)
	_set_state(State.TITLE)


func _on_title_chosen(item: String) -> void:
	if state != State.TITLE:
		return
	if item == Flow.ITEM_CONTINUE and Flow.continue_game(progress, save_path):
		_log("continue, body %d/%d" % [progress.pieces, progress.total()])
		if hall != null:
			hall.refresh()
		_go_next()
		return
	_log("new game")
	Flow.new_game(progress, save_path)
	_new_session()
	_play_intro()


## A new game or a game over: the hunt starts again from nothing.
func _new_session() -> void:
	session = HallSession.new()
	if hall != null:
		hall.reset(session)


# ------------------------------------------------------------ machines

func _on_machine_entered(index: int) -> void:
	if state == State.HALL and progress.can_enter(index, debug_placeholders):
		_start_machine(index, hall_demo or progress_demo)


## Starts a machine through the registry: instance its scene, listen for the
## result, hand it its context.
func _start_machine(index: int, demo: bool, standalone: bool = false) -> void:
	var path := Registry.scene_for(index, debug_placeholders)
	if path == "" or machine != null:
		return
	var ctx := Registry.context(index, demo)
	if not session.enter_machine(ctx["id"]):
		return
	_log("entering machine %d: %s" % [index + 1, ctx["id"]])
	machine = load(path).instantiate()
	machine_index = index
	machine.won.connect(_on_machine_won)
	machine.lost.connect(_on_machine_lost)
	machine.quit_to_arcade.connect(_on_machine_quit)
	machine_layer.add_child(machine)
	_set_state(State.MACHINE)
	# Extras for machines that know them (see machine_1.gd).
	ctx["session"] = session
	ctx["standalone"] = standalone
	machine.start(ctx)


## Frees the running machine; returns its index (-1 when none was running).
func _close_machine(reason: String) -> int:
	if machine == null:
		return -1
	machine.queue_free()
	machine = null
	session.leave_machine(reason)
	return machine_index


func _on_machine_won() -> void:
	var index := _close_machine(HallSession.EXIT_CLEAR)
	if index < 0:
		return
	var before: int = progress.pieces
	var result := Flow.on_won(progress, index, save_path, hall_mode)
	_log("machine %d won, body %d/%d" % [index + 1, progress.pieces, progress.total()])
	if result["cutscene"]:
		demo_wins += 1
	if result["go"] == Flow.GO_HALL:
		hall.refresh()
		hall.place_at(index)
		_set_state(State.HALL)
		if result["cutscene"]:
			hall.play_cutscene(index, result["next_target"])
	elif result["cutscene"]:
		_play_escape(before, index, result["next_target"])
	else:
		_go_next()


func _on_machine_lost() -> void:
	if _close_machine(HallSession.EXIT_OVER) < 0:
		return
	_log("machine %d lost: game over" % (machine_index + 1))
	Flow.on_lost(progress, save_path)
	_new_session()
	_show_title()


## Quit through the pause menu: the title again, the save stays.
func _on_machine_quit() -> void:
	var index := _close_machine(HallSession.EXIT_MENU)
	if index < 0:
		return
	_log("machine %d quit, body %d/%d" % [index + 1, progress.pieces, progress.total()])
	Flow.on_quit(progress)
	if hall != null:
		hall.place_at(index)
	_show_title()


func _on_cutscene_done() -> void:
	if progress_demo and demo_wins < PROGRESS_DEMO_WINS:
		hall.walk_to(progress.current_target())


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	state_time += dt
	fade = maxf(0.0, fade - dt * 2.5)
	fader.queue_redraw()
	match state:
		State.TITLE:
			if state_time >= DEMO_TITLE_WAIT:
				_demo_title()
		State.INTRO:
			if flow_demo and state_time >= FLOW_DEMO_INTRO_SKIP and scene != null:
				scene.skip()
		State.ESCAPE:
			if flow_demo and demo_wins > 1 and not progress.is_complete() \
					and state_time >= FLOW_DEMO_ESCAPE_SKIP and scene != null:
				scene.skip()
		State.MACHINE:
			# The demos do not wait for machine 1 to be played out.
			if (progress_demo or escape_demo or flow_demo) and machine_index == 0 \
					and state_time >= FORCED_WIN_AFTER:
				_on_machine_won()


## What a demo picks on the title: the intro demo starts a new game once; the
## flow demo starts a new game, then (back on the title) continues once.
func _demo_title() -> void:
	if not (intro_demo or flow_demo) or demo_stage > 1:
		return
	demo_stage += 1
	if demo_stage == 1:
		_on_title_chosen(Flow.ITEM_NEW)
	elif flow_demo and SaveGame.exists(save_path):
		_on_title_chosen(Flow.ITEM_CONTINUE)
