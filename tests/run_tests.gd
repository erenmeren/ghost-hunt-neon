extends SceneTree
## Headless test runner:
##   godot --headless --path . --script res://tests/run_tests.gd
## Exits with 0 when every check passes, 1 otherwise.

const Maze = preload("res://scripts/logic/maze.gd")
const Mover = preload("res://scripts/logic/mover.gd")
const PreyAI = preload("res://scripts/logic/prey_ai.gd")
const PackAI = preload("res://scripts/logic/pack_ai.gd")
const Rules = preload("res://scripts/logic/ghost_round.gd")
const HuntState = preload("res://scripts/logic/hunt_state.gd")
const Iso = preload("res://scripts/logic/iso.gd")
const HallMap = preload("res://scripts/logic/hall_map.gd")
const HallSession = preload("res://scripts/logic/hall_session.gd")
const Registry = preload("res://scripts/logic/machine_registry.gd")
const PlatformLevel = preload("res://scripts/logic/platform_level.gd")
const PlatformRun = preload("res://scripts/logic/platform_run.gd")
const PlatformArt = preload("res://scripts/game/platform_art.gd")
const Machine2 = preload("res://scripts/game/machine_2.gd")
const Painter = preload("res://scripts/game/painter.gd")
const Progress = preload("res://scripts/logic/progress.gd")
const SaveGame = preload("res://scripts/logic/save_game.gd")
const Flow = preload("res://scripts/logic/flow.gd")
const Sequencer = preload("res://scripts/logic/sequencer.gd")
const EscapeLines = preload("res://scripts/logic/escape_lines.gd")
const ArcadePlan = preload("res://scripts/logic/arcade_plan.gd")
const CableRoute = preload("res://scripts/logic/cable_route.gd")
const ShotCamera = preload("res://scripts/logic/shot_camera.gd")
const CineTiming = preload("res://scripts/logic/cine_timing.gd")
const App = preload("res://scripts/game/app.gd")
const CutsceneIntro = preload("res://scripts/game/cutscene_intro.gd")
const CutsceneEscape = preload("res://scripts/game/cutscene_escape.gd")
const StoryCard = preload("res://scripts/game/story_card.gd")
const RacingTrack = preload("res://scripts/logic/racing_track.gd")
const RacingRace = preload("res://scripts/logic/racing_race.gd")
const RacingArt = preload("res://scripts/game/racing_art.gd")
const Machine3 = preload("res://scripts/game/machine_3.gd")
const Sound = preload("res://scripts/game/procedural_audio.gd")
const RacingPreview = preload("res://scripts/game/racing_art_preview.gd")
const UiFont = preload("res://scripts/game/ui_font.gd")
const SpaceRun = preload("res://scripts/logic/space_run.gd")
const SpacePilot = preload("res://scripts/logic/space_pilot.gd")
const SpaceArt = preload("res://scripts/game/space_art.gd")
const Machine4 = preload("res://scripts/game/machine_4.gd")

const TEST_SAVE := "user://test_save.json"

var _checks := 0
var _failures := 0
var _current := ""
var _errors := ErrorCount.new()


## Counts the engine's and scripts' errors while the suite runs: a test that
## hits one has failed, even if it was cut short before any check said so.
class ErrorCount extends Logger:
	var count := 0
	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			count += 1


func _init() -> void:
	# `-- --exit-probe=N`: not the suite, just one machine closed with its sound
	# on (see test_machine_exit_leaks).
	for a in OS.get_cmdline_user_args():
		if String(a) == "--env-draw-probe":
			call_deferred("_env_draw_probe")
			return
		if String(a).begins_with("--exit-probe="):
			call_deferred("_exit_probe", int(String(a).trim_prefix("--exit-probe=")))
			return
	# Run the suite after the tree is initialised (root is only in the tree from
	# the first iteration on), so tests can add nodes to it and get_viewport().
	call_deferred("_run_all")


func _run_all() -> void:
	var tests := [
		"maze_size_and_counts", "maze_tunnel_wrap", "maze_walkability_and_paths",
		"maze_eat", "mover_buffered_turn", "mover_tunnel", "prey_ai_flees",
		"prey_ai_seeks_pellets", "pack_ai",
		"hunt_state", "frightened_timing", "eaten_ghost_cycle", "frightened_neon_harmless",
		"neon_lives_and_game_over", "game_over_pellets", "win_after_three_catches",
		"prey_hunts_frightened",
		"iso_round_trip", "iso_screen_movement", "hall_walkable_map",
		"hall_collision", "hall_paths", "hall_interaction",
		"hall_session_basics", "hall_session_exits",
		"registry_order", "registry_scenes", "progress_target_rule",
		"progress_body_pieces", "progress_basement", "story_count", "save_round_trip",
		"save_game_over", "placeholder_machine",
		"registry_machine_1", "machine_1_signals", "flow_menu", "flow_new_and_continue",
		"flow_won", "flow_lost_and_quit", "hall_cabinets_from_registry",
		"hall_cabinet_status", "hall_stairs_status", "hall_apply_progress",
		"progress_light", "title_scene",
		"sequencer_beats", "sequencer_skip_and_edges", "escape_lines",
		"flow_next_step", "flow_cards", "flow_walkthrough", "flow_hall_mode",
		"app_options", "cutscene_intro", "cutscene_escape", "story_card",
		"arcade_plan", "polyline_helpers", "cable_route_cords", "cable_route_wiring",
		"cable_route_pairs", "cable_route_journeys", "shot_camera",
		"cine_timing_beats", "cine_timing_progress", "cine_timing_swap_copies",
		"app_transition_option", "cutscene_intro_route", "cutscene_escape_pairs",
		"cutscene_intro_keys", "cutscene_escape_keys",
		"platform_level_data", "registry_machine_2", "machine_2_scene",
		"platform_physics_movement", "platform_jump_and_gravity", "platform_collision",
		"platform_enemy_interaction", "platform_progression",
		"platform_art_layout", "platform_art_pictures", "platform_art_scenery",
		"platform_art_foreground_materials", "platform_ground_courses",
		"machine_2_environment_draw", "platform_art_neon_identity",
		"machine_2_poses",
		"platform_art_powerups", "platform_art_flower_contrast",
		"machine_2_powerups", "machine_2_powerup_preview",
		"platform_mushroom_shield",
		"platform_pickup_blocks",
		"platform_pickup_reachability",
		"platform_star",
		"platform_fire",
		"platform_powerups_distinct",
		"machine_2_mushroom_growth",
		"machine_2_powerup_hud",
		"platform_block_classification",
		"platform_block_states",
		"platform_bricks_break",
		"platform_only_bricks_break",
		"platform_block_reset",
		"platform_castle_blocks_float",
		"platform_flames",
		"machine_2_pac_fire_art",
		"platform_castle_side_break",
		"platform_mushroom_grows_in_place",
		"platform_shield_absorbs_in_place",
		"platform_block_strike_center",
		"platform_floating_brick_side",
		"machine_2_shrink_feedback",
		"machine_2_fire_feedback",
		"machine_2_star_explained",
		"machine_2_block_sprites",
		"machine_2_item_pop_no_hatch",
		"machine_2_block_feature_preview",
		"platform_boss_lifecycle",
		"platform_boss_damage",
		"platform_boss_defeat_won",
		"platform_boss_goal_and_respawn",
		"machine_2_boss_machine3",
		"registry_machine_3",
		"racing_grid", "racing_controls", "racing_steering", "racing_inertia_and_grip",
		"racing_surfaces", "racing_hazards",
		"racing_gate_rules", "racing_gates_driven", "racing_finish_once",
		"racing_three_laps", "racing_outcomes", "racing_rival", "racing_demo",
		"racing_hud",
		"racing_field", "racing_ranks", "racing_rank_shuffle", "racing_ranks_drive",
		"racing_shortcut_closed", "racing_hump_closed", "racing_first_finisher", "racing_standings",
		"racing_player_unchanged",
		"racing_head_start",
		"racing_car_looks", "racing_grid_art", "racing_board", "racing_closures", "racing_art_preview",
		"machine_3_keys", "machine_3_scene", "machine_3_quit", "machine_3_clock_and_flags",
		"machine_3_handoff", "machine_3_field",
		"machine_3_engine_audio", "machine_3_skid_audio", "machine_3_tire_marks",
		"machine_3_exit_audio", "machine_exit_leaks",
		# machine_2_audio_cues plays one voice inside the tree and stops it on
		# leaving: like machine_4_audio below, it goes early enough that the
		# rest of the suite gives the audio server time to let that go.
		"machine_2_audio_cues", "machine_2_music", "machine_2_exit_audio",
		"machine_2_kill_cues_and_effects",
		"machine_2_flame_cues",
		"machine_3_skid_short_and_soft",
		"cutscene_intro_audio", "cutscene_escape_audio",
		# machine_4_audio goes first: its one voice played in the tree needs the
		# seconds the later tests take before the audio server has let it go.
		"machine_4_audio", "machine_4_exit_audio", "registry_machine_4", "space_course_layout", "space_controls_and_bounds",
		"space_wall_collision", "space_tunnel_wrap", "space_cracked_rocks", "space_pellets_gap",
		"space_hazards_lives", "space_checkpoint_respawn", "space_capture_three_hits",
		"space_course_end", "space_replay_and_demo", "space_hud",
		"machine_4_scene", "machine_4_quit", "machine_4_flags_and_clock",
	]
	OS.add_logger(_errors)
	for name in tests:
		_current = name
		var before := _failures
		var errors_before := _errors.count
		call("test_" + name)
		if _errors.count > errors_before:
			_failures += 1
			printerr("  [%s] failed: %d engine/script error(s) while it ran" % [name, _errors.count - errors_before])
		print("%s  %s" % ["ok  " if _failures == before else "FAIL", name])
	OS.remove_logger(_errors)
	print("\n%d checks, %d failed" % [_checks, _failures])
	quit(0 if _failures == 0 and _checks > 0 else 1)


func check(cond: bool, what: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("  [%s] failed: %s" % [_current, what])


func eq(a, b, what: String) -> void:
	check(a == b, "%s (got %s, expected %s)" % [what, str(a), str(b)])


func test_maze_size_and_counts() -> void:
	var m = Maze.standard()
	eq(m.width, 28, "width")
	eq(m.height, 31, "height")
	var pellets := 0
	var powers := 0
	for t in m.tiles:
		if t == Maze.PELLET:
			pellets += 1
		elif t == Maze.POWER:
			powers += 1
	eq(powers, 4, "power pellets")
	eq(pellets, 240, "small pellets")
	eq(m.total_pellets, 244, "total pellets")
	eq(m.pellets_left, 244, "pellets left at start")
	eq(m.prey_start, m.index(13, 21), "prey start")
	eq(m.player_start, m.index(13, 10), "player start")
	eq(m.ghost_starts.size(), 3, "pack starts")
	eq(m.at(13, 11), Maze.DOOR, "door tile")
	eq(m.at(0, 0), Maze.WALL, "corner is wall")
	eq(m.at(-1, 5), Maze.WALL, "out of range is wall")


func test_maze_tunnel_wrap() -> void:
	var m = Maze.standard()
	check(m.is_tunnel_row(12), "row 12 is the tunnel row")
	check(not m.is_tunnel_row(1), "row 1 is not a tunnel row")
	eq(m.neighbor(m.index(0, 12), Maze.LEFT), m.index(27, 12), "wrap left")
	eq(m.neighbor(m.index(27, 12), Maze.RIGHT), m.index(0, 12), "wrap right")
	eq(m.neighbor(m.index(0, 1), Maze.LEFT), -1, "no wrap on a walled row")
	eq(m.neighbor(m.index(5, 0), Maze.UP), -1, "off the top")
	var dist: PackedInt32Array = m.distances_from(m.index(0, 12), Maze.WALK_CORRIDOR)
	eq(dist[m.index(27, 12)], 1, "tunnel ends are one step apart")
	eq(m.wrap_dx(27.0), -1.0, "wrap_dx through the edge")


func test_maze_walkability_and_paths() -> void:
	var m = Maze.standard()
	var door: int = m.index(13, 11)
	check(not m.walkable(door, Maze.WALK_CORRIDOR), "door closed to corridor walkers")
	check(m.walkable(door, Maze.WALK_GHOST), "door open to pack spirits")
	check(not m.walkable(-1, Maze.WALK_GHOST), "-1 never walkable")
	var dist: PackedInt32Array = m.distances_from(m.player_start, Maze.WALK_CORRIDOR)
	check(dist[m.prey_start] > 0, "prey start reachable from player start")
	eq(dist[m.ghost_starts[0]], -1, "house not reachable through corridors")
	var d: int = m.step_toward(m.ghost_starts[1], m.house_exit(), Maze.WALK_GHOST)
	eq(d, Maze.UP, "spirit under the door leaves upward")
	for i in m.tiles.size():
		if m.tiles[i] == Maze.PELLET or m.tiles[i] == Maze.POWER:
			if dist[i] < 0:
				check(false, "pellet %d unreachable" % i)
				break
	check(true, "all pellets reachable")


func test_maze_eat() -> void:
	var m = Maze.standard()
	eq(m.eat(m.index(1, 1)), Maze.PELLET, "eat pellet")
	eq(m.eat(m.index(1, 1)), -1, "nothing left to eat")
	eq(m.eat(m.index(1, 2)), Maze.POWER, "eat power pellet")
	eq(m.pellets_left, 242, "pellets left")


func test_mover_buffered_turn() -> void:
	var m = Maze.standard()
	var b = Mover.new()
	b.speed = 1.0
	b.place(m.index(9, 1))
	b.want = Maze.RIGHT
	b.step(m, 0.5)
	eq(b.dir, Maze.RIGHT, "starts moving")
	# Ask for DOWN early: only (11,1) has an opening below.
	b.want = Maze.DOWN
	var arrived: Array[int] = b.step(m, 1.0)
	eq(arrived, [m.index(10, 1)] as Array[int], "reached next tile")
	eq(b.dir, Maze.RIGHT, "keeps going while the turn is blocked")
	b.step(m, 1.0)
	eq(b.tile, m.index(11, 1), "at the junction")
	eq(b.dir, Maze.DOWN, "buffered turn taken at the junction")
	# Mid-corridor reversal.
	b.want = Maze.UP
	check(b.try_reverse(m), "reverses mid-tile")
	eq(b.dir, Maze.UP, "now heading back")
	# Runs into a wall and stops.
	var w = Mover.new()
	w.speed = 10.0
	w.place(m.index(3, 1))
	w.want = Maze.LEFT
	w.step(m, 5.0)
	eq(w.tile, m.index(1, 1), "stopped at the wall")
	eq(w.dir, Maze.NONE, "no direction after hitting a wall")


func test_mover_tunnel() -> void:
	var m = Maze.standard()
	var b = Mover.new()
	b.speed = 1.0
	b.place(m.index(0, 12))
	b.want = Maze.LEFT
	b.step(m, 0.5)
	check(b.pos(m).x < 0.0, "slides past the left edge")
	eq(b.near_tile(m), m.index(27, 12), "nearest tile is across the tunnel")
	b.step(m, 0.6)
	eq(b.tile, m.index(27, 12), "comes back on the right")


func test_prey_ai_flees() -> void:
	var m = Maze.standard()
	var ai = PreyAI.new()
	ai.carelessness = 0.0
	var here: int = m.index(10, 1)
	var ghost: int = m.index(12, 1)
	for smart in [0.2, 0.5, 1.0]:
		var d: int = ai.decide(m, here, Maze.RIGHT, [ghost], smart, 0.0)
		var n: int = m.neighbor(here, d)
		check(d != Maze.NONE, "picks a move (smart %.1f)" % smart)
		check(m.walkable(n, Maze.WALK_CORRIDOR), "move is walkable (smart %.1f)" % smart)
		var gd: PackedInt32Array = m.distances_from(ghost, Maze.WALK_GHOST)
		check(gd[n] > gd[here], "moves away from the ghost (smart %.1f)" % smart)
	# Ghost right next to it at a junction with several exits.
	here = m.index(6, 7)
	ghost = m.index(7, 7)
	var d2: int = ai.decide(m, here, Maze.NONE, [ghost], 0.6, 0.0)
	check(m.neighbor(here, d2) != ghost, "never steps into an adjacent ghost")
	check(m.walkable(m.neighbor(here, d2), Maze.WALK_CORRIDOR), "junction move walkable")
	# Wander mode (demo Neon) also keeps away.
	var d3: int = ai.decide(m, m.index(10, 1), Maze.RIGHT, [m.index(12, 1)], 0.6, 0.0, true)
	eq(d3, Maze.LEFT, "wander mode flees too")


func test_prey_ai_seeks_pellets() -> void:
	var m = Maze.standard()
	var ai = PreyAI.new()
	ai.carelessness = 0.0
	# Clear the pellets to the left; the nearest one is then to the right.
	for x in range(1, 10):
		m.eat(m.index(x, 1))
	m.eat(m.index(1, 2))
	m.eat(m.index(1, 3))
	var d: int = ai.decide(m, m.index(9, 1), Maze.NONE, [], 0.5, 0.0)
	eq(d, Maze.RIGHT, "heads for the nearest pellet")
	# A far-away ghost is outside its perception and does not matter.
	var d2: int = ai.decide(m, m.index(9, 1), Maze.NONE, [m.index(26, 29)], 0.0, 0.0)
	eq(d2, Maze.RIGHT, "ignores a ghost it cannot perceive")


func test_pack_ai() -> void:
	var m = Maze.standard()
	var prey: int = m.index(20, 1)
	var t: Vector2i = PackAI.target(PackAI.Kind.CHASER, m, m.index(5, 1), prey, Maze.RIGHT)
	eq(t, Vector2i(20, 1), "chaser targets the prey tile")
	t = PackAI.target(PackAI.Kind.AMBUSHER, m, m.index(5, 1), prey, Maze.RIGHT)
	eq(t, Vector2i(24, 1), "ambusher aims ahead")
	t = PackAI.target(PackAI.Kind.SHY, m, m.index(18, 1), prey, Maze.RIGHT)
	eq(t, Vector2i(1, 29), "shy one backs off up close")
	eq(PackAI.choose_dir(m, m.index(5, 1), Maze.NONE, Vector2i(20, 1)), Maze.RIGHT,
			"moves towards the target")
	eq(PackAI.choose_dir(m, m.index(5, 1), Maze.LEFT, Vector2i(20, 1)), Maze.LEFT,
			"does not turn back in a corridor")
	eq(PackAI.choose_dir(m, m.index(1, 1), Maze.LEFT, Vector2i(20, 1)), Maze.DOWN,
			"takes the corner")


func test_hunt_state() -> void:
	var h = HuntState.new()
	eq(h.lives, 3, "three lives")
	check(not h.catch(true), "first catch: not clear")
	eq(h.lives, 2, "two left")
	check(not h.catch(false), "second catch: not clear")
	eq(h.lives, 1, "one left")
	check(h.catch(true), "third catch clears the level")
	eq(h.lives, 0, "none left")
	check(h.is_level_clear(), "level clear")
	eq(h.catches_by_player, 2, "player catches counted")
	var smart: float = h.smartness()
	var speed: float = h.prey_speed()
	h.next_level()
	eq(h.level, 2, "level 2")
	eq(h.lives, 3, "lives refilled")
	check(h.smartness() > smart, "smarter prey")
	check(h.prey_speed() > speed, "faster prey")
	for i in 30:
		h.next_level()
	check(h.smartness() <= 1.0, "smartness capped")
	check(h.prey_speed() < 7.6, "prey stays slower than Neon")


func _fresh_rules():
	return Rules.new(HuntState.new())


func test_frightened_timing() -> void:
	var r = _fresh_rules()
	for i in Rules.GHOSTS:
		check(r.can_catch(i), "ghost %d is dangerous at first" % i)
		eq(r.speed_factor(i), 1.0, "normal speed")
	check(not r.is_active(), "no power at first")
	r.start_power()
	check(r.is_active(), "power on")
	for i in Rules.GHOSTS:
		check(r.is_frightened(i), "ghost %d (Neon included) is blue" % i)
		check(not r.can_catch(i), "a blue ghost cannot catch")
		eq(r.speed_factor(i), 0.6, "blue ghosts are slower")
	eq(r.fright_left, 7.0, "seven seconds")
	check(not r.tick(4.0), "still blue at 4 s")
	check(not r.is_flashing(0.0), "not flashing with 3 s left")
	check(not r.tick(0.9), "still blue at 4.9 s")
	check(r.fright_left <= 2.1 and r.fright_left > 2.0, "just over 2 s left")
	check(not r.tick(0.2), "1.9 s left")
	check(r.is_flashing(0.0) != r.is_flashing(0.125), "flashing blinks in the last 2 s")
	check(r.is_frightened(0), "still blue while flashing")
	check(r.tick(2.0), "power ends and says so")
	check(not r.is_active(), "no power left")
	for i in Rules.GHOSTS:
		check(r.can_catch(i), "ghost %d dangerous again" % i)
	check(not r.tick(1.0), "the end is reported once")
	# A second pellet restarts the clock.
	r.start_power()
	r.tick(5.0)
	r.start_power()
	eq(r.fright_left, 7.0, "a new pellet refills the timer")


func test_eaten_ghost_cycle() -> void:
	var r = _fresh_rules()
	eq(r.eat_ghost(1), 0, "a normal ghost cannot be eaten")
	r.start_power()
	eq(r.eat_ghost(1), 200, "first ghost 200")
	check(r.is_eyes(1), "eaten ghost is eyes")
	check(not r.is_frightened(1), "eyes are not blue")
	check(not r.can_catch(1), "eyes cannot catch")
	check(not r.can_be_eaten(1), "eyes cannot be eaten again")
	eq(r.eat_ghost(1), 0, "no double eating")
	eq(r.eat_ghost(2), 400, "second 400")
	eq(r.eat_ghost(3), 800, "third 800")
	eq(r.eat_ghost(0), 1600, "fourth 1600")
	eq(r.score, 3000, "score adds up")
	# Eyes stay eyes when the power runs out, and are not turned blue again.
	r.tick(7.0)
	check(r.is_eyes(2), "eyes survive the end of the power")
	r.respawn(2)
	check(not r.is_eyes(2) and r.can_catch(2), "back home: a normal ghost")
	r.start_power()
	check(r.is_eyes(1), "a new pellet does not touch eyes")
	check(r.is_frightened(2), "but blues the respawned ghost")
	eq(r.eat_ghost(2), 200, "chain restarts with a new pellet")
	# The ghost is not frightened after respawn.
	r.respawn(1)
	check(not r.is_frightened(1), "respawned ghost is not frightened")


func test_frightened_neon_harmless() -> void:
	var r = _fresh_rules()
	r.start_power()
	check(not r.can_catch(0), "a blue Neon cannot catch Pac-Man")
	check(r.can_be_eaten(0), "but Pac-Man can eat him")
	r.tick(7.0)
	check(r.can_catch(0), "after the power ends he can catch again")
	# Eyes cannot catch either.
	r.start_power()
	r.eat_ghost(0)
	check(not r.can_catch(0), "Neon as eyes cannot catch")


func test_neon_lives_and_game_over() -> void:
	var r = _fresh_rules()
	eq(r.neon_lives, 3, "three lives")
	r.start_power()
	r.eat_ghost(0)
	check(not r.neon_eaten(), "first time: not over")
	eq(r.neon_lives, 2, "two left")
	check(r.is_eyes(0), "Neon is eyes on the way home")
	eq(r.result, Rules.Result.NONE, "round goes on")
	r.respawn(0)
	check(not r.is_eyes(0) and r.can_catch(0), "Neon respawns normal")
	r.start_power()
	r.eat_ghost(0)
	check(not r.neon_eaten(), "second time: not over")
	eq(r.neon_lives, 1, "one left")
	r.respawn(0)
	r.start_power()
	r.eat_ghost(0)
	check(r.neon_eaten(), "third time: over")
	eq(r.neon_lives, 0, "none left")
	eq(r.result, Rules.Result.LOSE, "round lost")
	eq(r.lose_reason, "neon", "because of Neon")
	check(not r.neon_eaten(), "no more after the end")
	eq(r.neon_lives, 0, "lives stay at zero")


func test_game_over_pellets() -> void:
	var r = _fresh_rules()
	var m = Maze.standard()
	r.pellets_changed(m.pellets_left)
	eq(r.result, Rules.Result.NONE, "pellets left: playing")
	for i in m.tiles.size():
		m.eat(i)
	eq(m.pellets_left, 0, "board cleared")
	r.pellets_changed(m.pellets_left)
	eq(r.result, Rules.Result.LOSE, "pellets gone: lost")
	eq(r.lose_reason, "pellets", "because of the pellets")
	check(not r.pacman_caught(true), "nothing counts after the end")


func test_win_after_three_catches() -> void:
	var r = _fresh_rules()
	check(not r.pacman_caught(true), "first catch")
	eq(r.result, Rules.Result.NONE, "not won yet")
	check(not r.pacman_caught(false), "second catch (another ghost)")
	check(r.pacman_caught(true), "third catch wins")
	eq(r.result, Rules.Result.WIN, "round won")
	eq(r.hunt.lives, 0, "Pac-Man has no lives")
	r.pellets_changed(0)
	eq(r.result, Rules.Result.WIN, "a win is not turned into a loss")


func test_prey_hunts_frightened() -> void:
	var m = Maze.standard()
	var ai = PreyAI.new()
	ai.carelessness = 0.0
	# Row 1 is an open corridor: a blue ghost to the right pulls Pac-Man right,
	# one to the left pulls him left.
	var here: int = m.index(10, 1)
	eq(ai.decide_hunt(m, here, Maze.NONE, [m.index(15, 1)], [], 0.5, 0.0), Maze.RIGHT,
			"chases a blue ghost on the right")
	eq(ai.decide_hunt(m, here, Maze.NONE, [m.index(4, 1)], [], 0.5, 0.0), Maze.LEFT,
			"chases a blue ghost on the left")
	# The nearest of two wins.
	eq(ai.decide_hunt(m, here, Maze.NONE, [m.index(24, 1), m.index(7, 1)], [], 0.5, 0.0),
			Maze.LEFT, "goes for the nearest one")
	# Does not run straight into a dangerous ghost standing next to the way.
	var d: int = ai.decide_hunt(m, here, Maze.NONE, [m.index(15, 1)], [m.index(11, 1)], 0.5, 0.0)
	check(d != Maze.RIGHT, "does not step next to a normal ghost")
	# Nothing reachable (target inside the house): normal behaviour.
	var d2: int = ai.decide_hunt(m, here, Maze.NONE, [m.ghost_starts[0]], [], 0.5, 0.0)
	check(d2 != Maze.NONE, "falls back to the normal brain")
	# Walking it through: he reaches a standing blue ghost.
	var b = Mover.new()
	b.place(m.index(3, 1))
	var target: int = m.index(20, 1)
	for i in 400:
		b.step(m, 0.05, func() -> int:
			return ai.decide_hunt(m, b.tile, b.dir, [target], [], 0.5, 0.0))
		if b.near_tile(m) == target:
			break
	eq(b.near_tile(m), target, "actually reaches the blue ghost")


func near(a: Vector2, b: Vector2, what: String) -> void:
	check(a.distance_to(b) < 0.0001, "%s (got %s, expected %s)" % [what, str(a), str(b)])


func test_iso_round_trip() -> void:
	eq(Iso.TILE_W, Iso.TILE_H * 2.0, "2:1 tiles")
	near(Iso.to_screen(Vector2.ZERO), Vector2.ZERO, "origin")
	near(Iso.to_screen(Vector2(1, 0)), Vector2(64, 32), "grid x runs down-right")
	near(Iso.to_screen(Vector2(0, 1)), Vector2(-64, 32), "grid y runs down-left")
	near(Iso.to_screen(Vector2(1, 1)), Vector2(0, 64), "diagonal runs straight down")
	near(Iso.to_screen(Vector2(2, 3), 50.0), Iso.to_screen(Vector2(2, 3)) - Vector2(0, 50),
			"height lifts straight up")
	for g in [Vector2(0, 0), Vector2(3, 5), Vector2(11.5, 8.5), Vector2(2.25, 7.75),
			Vector2(-1.5, 4.0)]:
		near(Iso.to_grid(Iso.to_screen(g)), g, "grid -> screen -> grid")
	for s in [Vector2(0, 0), Vector2(100, 37), Vector2(-320.5, 410.25)]:
		near(Iso.to_screen(Iso.to_grid(s)), s, "screen -> grid -> screen")
	eq(Iso.tile_of(Vector2(3.9, 0.1)), Vector2i(3, 0), "tile of a position")
	eq(Iso.tile_of(Iso.tile_centre(Vector2i(7, 4))), Vector2i(7, 4), "tile centre")


func test_iso_screen_movement() -> void:
	near(Iso.move_delta(Vector2.ZERO, 300.0, 0.1), Vector2.ZERO, "no input, no move")
	var up := Iso.to_screen(Iso.move_delta(Vector2.UP, 300.0, 0.1))
	check(absf(up.x) < 0.0001 and up.y < 0.0, "up moves straight up the screen")
	var right := Iso.to_screen(Iso.move_delta(Vector2.RIGHT, 300.0, 0.1))
	check(absf(right.y) < 0.0001 and right.x > 0.0, "right moves straight right")
	near(right, Vector2(30, 0), "speed in screen pixels")
	var diag := Iso.to_screen(Iso.move_delta(Vector2(1, 1), 300.0, 0.1))
	check(diag.x > 0.0 and diag.y > 0.0, "diagonal input moves down-right")
	check(absf(up.y) < right.x, "depth movement is squashed")


func test_hall_walkable_map() -> void:
	var m = HallMap.standard()
	eq(m.solid.size(), HallMap.WIDTH * HallMap.HEIGHT, "grid size")
	eq(HallMap.WIDTH, 12, "width")
	eq(HallMap.HEIGHT, 9, "height")
	check(not m.is_walkable(Vector2i(-1, 0)), "outside is not walkable")
	check(not m.is_walkable(Vector2i(12, 3)), "outside (right) is not walkable")
	check(not m.is_walkable(Vector2i(3, 9)), "outside (bottom) is not walkable")
	check(m.is_walkable(Vector2i(5, 3)), "open floor")
	var cabinets := 0
	var playable := 0
	var blocked := 0
	for p in m.props:
		if p["kind"] == "cabinet":
			cabinets += 1
			if p["active"]:
				playable += 1
		for tile in p["tiles"]:
			blocked += 1
			check(not m.is_walkable(tile), "%s blocks its tile" % p["id"])
	eq(cabinets, Registry.HALL_COUNT, "one cabinet for every hall machine")
	eq(playable, 1, "one working cabinet")
	var solid_count := 0
	for v in m.solid:
		solid_count += v
	eq(solid_count, blocked, "only objects block the floor")
	eq(m.prop("counter")["tiles"].size(), 3, "counter is three tiles long")
	check(m.prop("nothing").is_empty(), "unknown id")
	check(m.is_walkable(Iso.tile_of(HallMap.START)), "start tile is free")


func test_hall_collision() -> void:
	var m = HallMap.standard()
	var r: float = HallMap.NEON_RADIUS
	check(m.can_stand(HallMap.START), "can stand at the start")
	check(not m.can_stand(Vector2(0.1, 0.5)), "not inside the left wall")
	check(not m.can_stand(Vector2(5.5, 0.1)), "not inside the right wall")
	check(not m.can_stand(Vector2(11.9, 3.0)), "not past the front edge")
	check(not m.can_stand(Vector2(2.5, 0.5)), "not inside a cabinet")
	check(not m.can_stand(Vector2(2.5, 1.2)), "not overlapping a cabinet")
	check(m.can_stand(Vector2(2.5, 1.0 + r + 0.01)), "right in front of a cabinet")
	check(not m.can_stand(Vector2(7.5, 5.5)), "not inside the counter")
	check(not m.can_stand(Vector2(9.1, 5.5)), "not overlapping the counter's end")
	check(m.can_stand(Vector2(9.0 + r + 0.01, 5.5)), "next to the counter")
	check(not m.can_stand(Vector2(11.5, 7.5)), "not on the stairs")
	# Corners are round: diagonal to a blocked tile there is a little room.
	check(m.can_stand(Vector2(3.0 + r * 0.8, 1.0 + r * 0.8)), "round the cabinet's corner")
	# Walking into a wall stops; walking diagonally into it slides along.
	var p := Vector2(5.5, 0.5)
	for i in 40:
		p = m.slide(p, Vector2(0, -0.1))
	check(absf(p.y - r) < 0.11 and p.y >= r, "stopped at the wall")
	eq(p.x, 5.5, "no sideways drift")
	p = Vector2(8.5, 3.0)
	for i in 40:
		p = m.slide(p, Vector2(0.05, -0.1))
	check(p.x > 9.5, "slid along the wall")
	check(p.y >= r and p.y < r + 0.11, "kept out of the wall while sliding")
	# Walking into the counter from the front does not pass through.
	p = Vector2(7.5, 7.0)
	for i in 60:
		p = m.slide(p, Vector2(0, -0.1))
	check(p.y >= 6.0 + r, "stopped by the counter")
	for prop in m.props:
		check(m.can_stand(prop["stand"]), "%s has a free standing spot" % prop["id"])


func test_hall_paths() -> void:
	var m = HallMap.standard()
	var start := Iso.tile_of(HallMap.START)
	for prop in m.props:
		var goal := Iso.tile_of(prop["stand"])
		var path: Array[Vector2i] = m.find_path(start, goal)
		check(not path.is_empty(), "path to %s" % prop["id"])
		if path.is_empty():
			continue
		eq(path[0], start, "path starts at the start")
		eq(path[path.size() - 1], goal, "path ends at the goal")
		for i in path.size():
			check(m.is_walkable(path[i]), "path tile is walkable")
			if i > 0:
				var d: Vector2i = path[i] - path[i - 1]
				eq(absi(d.x) + absi(d.y), 1, "path moves one tile at a time")
	eq(m.find_path(start, start).size(), 1, "path to itself")
	check(m.find_path(start, Vector2i(2, 0)).is_empty(), "no path into a cabinet")
	# Straight line when nothing is in the way, a detour around the counter.
	eq(m.find_path(Vector2i(1, 7), Vector2i(5, 7)).size(), 5, "straight path")
	check(m.find_path(Vector2i(7, 6), Vector2i(7, 4)).size() > 3, "detour round the counter")


func test_hall_interaction() -> void:
	var m = HallMap.standard()
	check(m.nearest(Vector2(4.5, 3.5)).is_empty(), "nothing in reach mid-floor")
	check(m.nearest(HallMap.START).is_empty(), "nothing in reach at the start")
	for prop in m.props:
		eq(m.nearest(prop["stand"]).get("id", ""), prop["id"], "active object at its spot")
	var cab: Dictionary = m.nearest(m.prop("pacman")["stand"])
	check(cab["active"], "the working cabinet is playable")
	eq(cab["prompt"], "ENTER: PLAY", "play prompt")
	eq(cab["message"], "", "no refusal on the working cabinet")
	var later: Dictionary = m.prop("platform")
	check(not later["active"], "second cabinet is not playable")
	eq(later["prompt"], "ENTER: LOOK", "look prompt")
	eq(later["message"], "...", "a dark cabinet says nothing")
	eq(later["name"], "MARIO", "second cabinet name")
	eq(m.prop("fighter")["name"], "FIGHTER", "fifth cabinet name")
	eq(m.prop("counter")["message"], "COMING SOON", "counter message")
	eq(m.prop("counter")["name"], "PRIZE COUNTER", "counter label")
	eq(m.prop("door")["message"], "LOCKED", "door message")
	eq(m.prop("stairs")["message"], "LOCKED", "stairs message")
	# Between two cabinets nothing is in reach; with a longer reach that
	# covers both, the closer one wins.
	check(m.nearest(Vector2(3.5, 1.35)).is_empty(), "between two cabinets")
	eq(m.nearest(Vector2(3.3, 1.35), 1.5).get("id", ""), "racing", "closer to the first")
	eq(m.nearest(Vector2(3.7, 1.35), 1.5).get("id", ""), "platform", "closer to the second")
	# Range: just inside, just outside.
	eq(m.nearest(Vector2(2.5, 1.0 + HallMap.REACH - 0.01)).get("id", ""), "racing", "inside reach")
	check(m.nearest(Vector2(2.5, 1.0 + HallMap.REACH + 0.01)).is_empty(), "outside reach")
	check(m.nearest(Vector2(2.5, 1.5), 0.2).is_empty(), "custom reach")
	# The counter can be used along its whole length, from either side.
	eq(m.nearest(Vector2(6.2, 6.4)).get("id", ""), "counter", "counter, front left")
	eq(m.nearest(Vector2(8.8, 4.6)).get("id", ""), "counter", "counter, behind")
	eq(HallMap.rect_distance(Vector2(5, 5.5), Rect2(6, 5, 3, 1)), 1.0, "distance to a rect")
	eq(HallMap.rect_distance(Vector2(7, 5.5), Rect2(6, 5, 3, 1)), 0.0, "inside a rect")


func test_hall_session_basics() -> void:
	var s = HallSession.new()
	check(s.light_radius() > 0.0, "Neon's light has a radius")
	eq(s.light_radius(), HallSession.NEON_RADIUS, "fixed radius for now")
	check(not s.is_in_machine(), "starts in the hall")
	check(not s.enter_machine(""), "needs a machine id")
	check(s.enter_machine("maze"), "enter the machine")
	check(s.is_in_machine(), "inside")
	check(not s.enter_machine("maze"), "cannot enter twice")
	s.leave_machine(HallSession.EXIT_MENU)
	check(not s.is_in_machine(), "back in the hall")
	eq(s.last_machine, "maze", "remembers the cabinet")
	eq(s.last_exit, "menu", "remembers how it left")
	eq(s.light_radius(), HallSession.NEON_RADIUS, "the light does not change")
	check(s.enter_machine("maze"), "enter again")


func test_hall_session_exits() -> void:
	var s = HallSession.new()
	s.leave_machine(HallSession.EXIT_CLEAR)
	eq(s.hunt.level, 1, "leaving without entering does nothing")
	# Level clear: the next visit is the next level.
	s.enter_machine("maze")
	s.hunt.catch(true)
	s.hunt.catch(true)
	s.hunt.catch(true)
	s.leave_machine(HallSession.EXIT_CLEAR)
	eq(s.hunt.level, 2, "level clear moves on")
	eq(s.hunt.lives, HuntState.PREY_LIVES, "lives refilled")
	# Pause menu: nothing changes.
	s.enter_machine("maze")
	s.hunt.catch(false)
	s.leave_machine(HallSession.EXIT_MENU)
	eq(s.hunt.level, 2, "menu exit keeps the level")
	eq(s.hunt.lives, HuntState.PREY_LIVES - 1, "menu exit keeps the lives")
	# Game over: thrown back to level 1.
	s.enter_machine("maze")
	s.hunt.catch(false)
	s.leave_machine(HallSession.EXIT_OVER)
	eq(s.hunt.level, 1, "game over restarts the hunt")
	eq(s.hunt.lives, HuntState.PREY_LIVES, "with fresh lives")


func test_registry_order() -> void:
	eq(Registry.count(), 7, "seven machines")
	var ids := []
	var names := []
	for i in Registry.count():
		ids.append(Registry.entry(i)["id"])
		names.append(Registry.entry(i)["name"])
		check(Registry.entry(i)["color"] is Color, "machine %d has a colour" % i)
		check(Registry.entry(i).has("scene"), "machine %d has a scene slot" % i)
	eq(ids, ["pacman", "platform", "racing", "space", "fighter", "dungeon", "final"], "ids in order")
	eq(names, [HuntState.PREY_NAME, "MARIO", "RACING", "SPACE", "FIGHTER", "DUNGEON", "BURNT BOARD"],
			"marquee names in order")
	eq(Registry.index_of("space"), 3, "index by id")
	eq(Registry.index_of("nope"), -1, "unknown id")
	eq(Registry.entry(9), {}, "out of range entry is empty")
	check(not Registry.in_basement(5), "machine 6 is in the hall")
	check(Registry.in_basement(6), "the last machine is in the basement")


func test_registry_scenes() -> void:
	for i in Registry.count():
		if Registry.is_built(i):
			check(ResourceLoader.exists(Registry.scene_for(i)), "scene of machine %d exists" % i)
		else:
			eq(Registry.scene_for(i), "", "unbuilt machine %d has nothing to play" % i)
			eq(Registry.scene_for(i, true), Registry.PLACEHOLDER_SCENE, "placeholder in debug")
	check(ResourceLoader.exists(Registry.PLACEHOLDER_SCENE), "placeholder scene exists")
	eq(Registry.scene_for(-1, true), "", "no scene out of range")
	var ctx := Registry.context(2, true)
	eq(ctx["index"], 2, "context index")
	eq(ctx["id"], "racing", "context id")
	eq(ctx["difficulty"], 3, "difficulty grows with the machine")
	check(ctx["demo"], "context demo flag")


func test_progress_target_rule() -> void:
	var p = Progress.new()
	eq(p.current_target(), 0, "first target is the first machine")
	eq(p.status(0), Progress.Status.TARGET, "machine 1 is the target")
	eq(p.status(1), Progress.Status.DARK, "later machines are dark")
	check(p.can_enter(0, true), "target can be entered")
	check(not p.can_enter(1, true), "a later machine cannot")
	check(not p.win(3), "winning a machine that is not the target does nothing")
	eq(p.pieces, 0, "no piece for it")
	check(p.win(0), "winning the target counts")
	eq(p.current_target(), 1, "target moves on")
	eq(p.status(0), Progress.Status.BEATEN, "machine 1 is beaten")
	eq(p.refusal(0, true), "BEATEN", "beaten cabinet text")
	check(not p.can_enter(0, true), "a beaten machine cannot be entered again")
	check(not p.win(0), "a beaten machine cannot be won again")
	# Built targets: machines 2 and 3 are playable; the story ends after machine 3.
	check(Registry.is_built(1), "machine 2 is built")
	check(p.can_enter(1), "the built target can be entered in normal play")
	eq(p.refusal(1), "", "nothing refused on a built target")
	check(p.win(1), "winning the built target counts")
	eq(p.current_target(), 2, "target moves on")
	check(Registry.is_built(2), "machine 3 is built too")
	check(p.can_enter(2), "the new machine opens as soon as it is the target")
	check(p.win(2), "winning the new machine counts")
	eq(p.current_target(), -1, "the story ends after machine 3")
	check(p.is_complete(), "three pieces are enough for now")
	# Machines 4-7 stay in the registry; they join the story later.
	check(Registry.is_built(3), "machine 4 (SPACE) is built as well")
	check(not Registry.is_built(4), "machine 5 is not built yet")
	p.pieces = 4
	eq(p.status(4), Progress.Status.TARGET, "the next cabinet waits in line")
	eq(p.refusal(4), "COMING SOON", "unbuilt machine text")
	check(not p.can_enter(4), "nothing outside the story can be entered")
	check(p.refusal(5) != "", "dark cabinet refuses")


func test_progress_body_pieces() -> void:
	var p = Progress.new()
	eq(p.total(), Registry.STORY_COUNT, "three pieces in all for now")
	eq(p.hall_opacity(), 0.3, "faint with no pieces")
	var last: float = p.hall_opacity()
	for i in Registry.STORY_COUNT:
		check(not p.is_complete(), "not complete at %d" % i)
		check(p.win(i), "win machine %d" % i)
		eq(p.pieces, i + 1, "one piece per win")
		check(p.hall_opacity() > last, "more solid with piece %d" % (i + 1))
		last = p.hall_opacity()
	eq(p.hall_opacity(), 1.0, "fully solid with all pieces")
	check(p.is_complete(), "complete with %d" % Registry.STORY_COUNT)
	eq(p.current_target(), -1, "no target left")
	check(not p.win(Registry.STORY_COUNT - 1), "nothing more to win")
	eq(p.pieces, Registry.STORY_COUNT, "never more than the story count")
	p.from_dict({"pieces": 99})
	eq(p.pieces, Registry.STORY_COUNT, "loaded pieces clamped high")
	p.from_dict({"pieces": -4})
	eq(p.pieces, 0, "loaded pieces clamped low")


func test_progress_basement() -> void:
	var p = Progress.new()
	for i in Registry.HALL_COUNT:
		p.pieces = i
		check(not p.basement_unlocked(), "stairs locked with %d pieces" % i)
		check(not p.can_enter(6, true), "final machine closed with %d pieces" % i)
	p.pieces = Registry.HALL_COUNT
	check(p.basement_unlocked(), "stairs open after machines 1-6")
	eq(p.status(6), Progress.Status.TARGET, "the final machine is the next cabinet in line")


func test_story_count() -> void:
	eq(Registry.STORY_COUNT, 3, "the story has three machines for now")
	var p = Progress.new()
	p.pieces = Registry.STORY_COUNT
	eq(p.current_target(), -1, "no target after the third piece")
	check(p.is_complete(), "three pieces complete the story")
	eq(Flow.next_step(p)["go"], Flow.GO_END, "the flow ends the game after machine 3")
	SaveGame.delete(TEST_SAVE)
	var q = Progress.new()
	q.pieces = Registry.STORY_COUNT - 1
	var r := Flow.on_won(q, Registry.STORY_COUNT - 1, TEST_SAVE)
	check(r["piece"], "machine 3 gives the last piece")
	eq(r["next_target"], -1, "and nothing is aimed at after it")
	SaveGame.delete(TEST_SAVE)
	p.from_dict({"pieces": 7})
	eq(p.pieces, Registry.STORY_COUNT, "old saves are clamped to the story")


func test_save_round_trip() -> void:
	SaveGame.delete(TEST_SAVE)
	check(not SaveGame.exists(TEST_SAVE), "no save at first")
	check(SaveGame.load_progress(TEST_SAVE) == null, "nothing to load")
	var p = Progress.new()
	check(SaveGame.record_win(p, 0, TEST_SAVE), "first win recorded")
	check(SaveGame.exists(TEST_SAVE), "saved after a win")
	check(SaveGame.record_win(p, 1, TEST_SAVE), "second win recorded")
	check(not SaveGame.record_win(p, 5, TEST_SAVE), "wrong machine not recorded")
	var loaded = SaveGame.load_progress(TEST_SAVE)
	check(loaded != null, "save loads")
	eq(loaded.pieces, 2, "pieces survive")
	eq(loaded.current_target(), 2, "target survives")
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("not json {")
	f.close()
	check(SaveGame.load_progress(TEST_SAVE) == null, "broken save is ignored")
	SaveGame.delete(TEST_SAVE)
	check(not SaveGame.exists(TEST_SAVE), "deleted")
	SaveGame.delete(TEST_SAVE)
	check(not SaveGame.exists(TEST_SAVE), "deleting twice is fine")


func test_save_game_over() -> void:
	var p = Progress.new()
	SaveGame.record_win(p, 0, TEST_SAVE)
	SaveGame.record_win(p, 1, TEST_SAVE)
	SaveGame.game_over(p, TEST_SAVE)
	eq(p.pieces, 0, "game over resets the pieces")
	eq(p.current_target(), 0, "back to the first machine")
	eq(p.hall_opacity(), Progress.OPACITY_MIN, "faint again")
	check(not SaveGame.exists(TEST_SAVE), "game over deletes the save")
	check(SaveGame.load_progress(TEST_SAVE) == null, "nothing to continue")


func test_placeholder_machine() -> void:
	var m = load(Registry.PLACEHOLDER_SCENE).instantiate()
	check(m.has_signal("won") and m.has_signal("lost") and m.has_signal("quit_to_arcade"),
			"machine interface signals")
	var wins := [0]
	m.won.connect(func() -> void: wins[0] += 1)
	m.start(Registry.context(1, true))
	eq(m.context["name"], "MARIO", "started with its context")
	m._process(1.0)
	eq(wins[0], 0, "no win straight away")
	m._process(1.0)
	m._process(1.0)
	eq(wins[0], 1, "demo mode wins by itself, once")
	m.free()


func test_registry_machine_1() -> void:
	check(Registry.is_built(0), "machine 1 is built")
	eq(Registry.scene_for(0), "res://scenes/machines/machine_1.tscn", "registry scene of machine 1")
	eq(Registry.scene_for(0, true), "res://scenes/machines/machine_1.tscn",
			"no placeholder for a built machine")
	check(ResourceLoader.exists(Registry.scene_for(0)), "the machine 1 scene exists")
	for i in range(4, Registry.count()):
		check(not Registry.is_built(i), "machine %d is not built yet" % (i + 1))


func test_registry_machine_2() -> void:
	check(Registry.is_built(1), "machine 2 is built")
	eq(Registry.entry(1)["name"], "MARIO", "the marquee reads MARIO")
	eq(Registry.index_of("platform"), 1, "machine 2 keeps its id and place in the order")
	eq(Registry.scene_for(1), "res://scenes/machines/machine_2.tscn", "registry scene of machine 2")
	eq(Registry.scene_for(1, true), "res://scenes/machines/machine_2.tscn",
			"no placeholder for a built machine")
	check(ResourceLoader.exists(Registry.scene_for(1)), "the machine 2 scene exists")


func test_machine_1_signals() -> void:
	var m = load(Registry.scene_for(0)).instantiate()
	check(m.has_signal("won") and m.has_signal("lost") and m.has_signal("quit_to_arcade"),
			"machine interface signals")
	check(m.has_method("start"), "machine interface start")
	var got := []
	m.won.connect(func() -> void: got.append("won"))
	m.lost.connect(func() -> void: got.append("lost"))
	m.quit_to_arcade.connect(func() -> void: got.append("quit"))
	m._on_exit("clear")
	m._on_exit("over")
	m._on_exit("menu")
	m._on_exit("something else")
	eq(got, ["won", "lost", "quit"], "exit reasons map to the interface signals")
	m.free()


func test_flow_menu() -> void:
	eq(Flow.menu_items(false), ["NEW GAME"], "no save: only NEW GAME")
	eq(Flow.menu_items(true), ["CONTINUE", "NEW GAME"], "with a save: CONTINUE first")
	SaveGame.delete(TEST_SAVE)
	check(not Flow.menu_items(SaveGame.exists(TEST_SAVE)).has("CONTINUE"), "CONTINUE hidden")
	SaveGame.save(Progress.new(), TEST_SAVE)
	check(Flow.menu_items(SaveGame.exists(TEST_SAVE)).has("CONTINUE"), "CONTINUE shown")
	SaveGame.delete(TEST_SAVE)
	eq(Flow.move_menu(0, 1, 2), 1, "down")
	eq(Flow.move_menu(1, 1, 2), 0, "down wraps")
	eq(Flow.move_menu(0, -1, 2), 1, "up wraps")
	eq(Flow.move_menu(0, 1, 1), 0, "a single item stays selected")
	eq(Flow.move_menu(0, -1, 1), 0, "a single item stays selected (up)")


func test_flow_new_and_continue() -> void:
	SaveGame.delete(TEST_SAVE)
	var p = Progress.new()
	check(not Flow.continue_game(p, TEST_SAVE), "nothing to continue without a save")
	eq(p.pieces, 0, "progress untouched")
	var saved = Progress.new()
	saved.pieces = 2
	SaveGame.save(saved, TEST_SAVE)
	check(Flow.continue_game(p, TEST_SAVE), "continue with a save")
	eq(p.pieces, 2, "saved pieces are back")
	eq(p.current_target(), 2, "saved target")
	check(SaveGame.exists(TEST_SAVE), "continuing keeps the save")
	Flow.new_game(p, TEST_SAVE)
	eq(p.pieces, 0, "new game starts with nothing")
	check(not SaveGame.exists(TEST_SAVE), "new game deletes the save")


func test_flow_won() -> void:
	SaveGame.delete(TEST_SAVE)
	var p = Progress.new()
	var r := Flow.on_won(p, 0, TEST_SAVE)
	eq(r["go"], Flow.GO_ESCAPE, "a win goes to the escape cutscene")
	check(r["piece"], "a win gives a piece")
	check(r["cutscene"], "and plays the cutscene")
	eq(r["next_target"], 1, "next target")
	eq(p.pieces, 1, "one piece")
	check(SaveGame.exists(TEST_SAVE), "saved straight away")
	eq(SaveGame.load_progress(TEST_SAVE).pieces, 1, "the save has the piece")
	# Winning something that is not the target changes nothing.
	r = Flow.on_won(p, 0, TEST_SAVE)
	check(not r["piece"] and not r["cutscene"], "no piece for a beaten machine")
	r = Flow.on_won(p, 4, TEST_SAVE)
	check(not r["piece"], "no piece for a later machine")
	eq(p.pieces, 1, "still one piece")
	eq(SaveGame.load_progress(TEST_SAVE).pieces, 1, "save unchanged")
	for i in range(1, Registry.STORY_COUNT):
		r = Flow.on_won(p, i, TEST_SAVE)
		check(r["piece"], "machine %d gives a piece" % (i + 1))
	eq(p.pieces, Registry.STORY_COUNT, "all pieces")
	eq(r["next_target"], -1, "nothing left to beat")
	eq(SaveGame.load_progress(TEST_SAVE).pieces, Registry.STORY_COUNT, "saved to the end")
	SaveGame.delete(TEST_SAVE)


func test_flow_lost_and_quit() -> void:
	SaveGame.delete(TEST_SAVE)
	var p = Progress.new()
	Flow.on_won(p, 0, TEST_SAVE)
	Flow.on_won(p, 1, TEST_SAVE)
	var r := Flow.on_quit(p)
	eq(r["go"], Flow.GO_TITLE, "quitting goes back to the title")
	check(not r["piece"] and not r["cutscene"], "quitting gives nothing")
	eq(r["next_target"], 2, "same target after quitting")
	eq(p.pieces, 2, "quitting keeps the pieces")
	eq(SaveGame.load_progress(TEST_SAVE).pieces, 2, "quitting keeps the save")
	eq(Flow.menu_items(SaveGame.exists(TEST_SAVE)), ["CONTINUE", "NEW GAME"],
			"CONTINUE is offered after quitting")
	r = Flow.on_lost(p, TEST_SAVE)
	eq(r["go"], Flow.GO_TITLE, "losing goes back to the title")
	check(not r["cutscene"], "no cutscene after a loss")
	eq(r["next_target"], 0, "back to the first machine")
	eq(p.pieces, 0, "losing resets the pieces")
	check(not SaveGame.exists(TEST_SAVE), "losing deletes the save")
	eq(Flow.menu_items(SaveGame.exists(TEST_SAVE)), ["NEW GAME"], "no CONTINUE after a loss")


func test_hall_cabinets_from_registry() -> void:
	var m = HallMap.standard()
	eq(HallMap.CABINET_SPOTS.size(), Registry.HALL_COUNT, "a spot for every hall machine")
	var seen := {}
	for i in Registry.HALL_COUNT:
		var p: Dictionary = m.prop_for(i)
		eq(p.get("kind", ""), "cabinet", "machine %d has a cabinet" % (i + 1))
		eq(p["id"], Registry.entry(i)["id"], "cabinet id from the registry")
		eq(p["name"], Registry.entry(i)["name"], "marquee name from the registry")
		eq(p["color"], Registry.entry(i)["color"], "marquee colour from the registry")
		var tile: Vector2i = p["tiles"][0]
		check(tile.x == 0 or tile.y == 0, "cabinet %d stands against a back wall" % (i + 1))
		check(not seen.has(tile), "cabinet %d has its own tile" % (i + 1))
		seen[tile] = true
		check(m.can_stand(p["stand"]), "cabinet %d can be reached" % (i + 1))
		eq(m.nearest(p["stand"]).get("index", -1), i, "standing there selects it")
	eq(m.prop_for(Registry.HALL_COUNT).get("id", ""), "stairs", "the last machine is down the stairs")
	check(m.prop_for(-1).is_empty(), "no prop for no machine")
	check(m.prop_for(99).is_empty(), "no prop out of range")
	check(not m.prop("counter").is_empty(), "the prize counter is still there")
	check(not m.prop("door").is_empty(), "the back-room door is still there")


func test_hall_cabinet_status() -> void:
	var p = Progress.new()
	var st := HallMap.cabinet_state(p, 0)
	eq(st["status"], HallMap.STATUS_TARGET, "machine 1 is the lit target")
	check(st["active"], "and can be entered")
	eq(st["sub"], "", "no label under a playable machine")
	eq(HallMap.cabinet_state(p, 1)["status"], HallMap.STATUS_DARK, "later machines are dark")
	check(not HallMap.cabinet_state(p, 1)["active"], "dark machines cannot be entered")
	p.win(0)
	st = HallMap.cabinet_state(p, 0)
	eq(st["status"], HallMap.STATUS_BEATEN, "beaten")
	eq(st["sub"], "BEATEN", "BEATEN label")
	eq(st["message"], "BEATEN", "BEATEN on interaction")
	check(not st["active"], "a beaten machine cannot be entered")
	st = HallMap.cabinet_state(p, 1)
	eq(st["status"], HallMap.STATUS_TARGET, "machine 2 is built and becomes the target")
	check(st["active"], "and can be entered")
	eq(st["sub"], "", "no label under a playable machine")
	st = HallMap.cabinet_state(p, 2)
	eq(st["status"], HallMap.STATUS_DARK, "later machines stay dark")
	check(not st["active"], "dark machines cannot be entered")
	# A machine outside the story shows COMING SOON, with or without placeholders.
	var q = Progress.new()
	q.pieces = 4
	st = HallMap.cabinet_state(q, 4)
	eq(st["status"], HallMap.STATUS_SOON, "the unbuilt machine is coming soon")
	eq(st["sub"], "COMING SOON", "COMING SOON label")
	eq(st["message"], "COMING SOON", "COMING SOON on interaction")
	check(not st["active"], "nothing to enter yet")
	st = HallMap.cabinet_state(q, 4, true)
	eq(st["status"], HallMap.STATUS_SOON, "placeholders do not open a machine outside the story")
	check(not st["active"], "and it cannot be entered even then")
	eq(HallMap.cabinet_state(p, 4, true)["status"], HallMap.STATUS_DARK, "the one after stays dark")
	# In the map itself.
	var m = HallMap.standard(p)
	eq(m.prop("pacman")["sub"], "BEATEN", "map: beaten cabinet")
	eq(m.prop("pacman")["prompt"], "ENTER: LOOK", "map: beaten cabinet is looked at")
	eq(m.prop("platform")["status"], HallMap.STATUS_TARGET, "map: the built target is lit")
	check(m.prop("platform")["active"], "map: and playable")
	eq(m.prop("platform")["prompt"], "ENTER: PLAY", "map: play prompt on the new target")
	eq(m.prop("fighter")["status"], HallMap.STATUS_DARK, "map: dark")
	m = HallMap.standard(p, true)
	eq(m.prop("platform")["prompt"], "ENTER: PLAY", "map: placeholder target is played")
	var playable := 0
	for prop in m.props:
		if prop["active"]:
			playable += 1
	eq(playable, 1, "only the target can be entered")


func test_hall_stairs_status() -> void:
	var p = Progress.new()
	var st := HallMap.stairs_state(p)
	eq(st["message"], "LOCKED", "stairs locked at the start")
	eq(st["name"], "STAIRS", "plain stairs")
	check(not st["active"], "no way down")
	p.pieces = Registry.HALL_COUNT - 1
	eq(HallMap.stairs_state(p, true)["message"], "LOCKED", "still locked with five pieces")
	p.pieces = Registry.HALL_COUNT
	st = HallMap.stairs_state(p)
	eq(st["name"], "BURNT BOARD", "the stairs lead to the last machine")
	eq(st["sub"], "COMING SOON", "which is coming soon")
	eq(st["message"], "COMING SOON", "COMING SOON on interaction")
	check(not st["active"], "not playable yet")
	check(not HallMap.stairs_state(p, true)["active"], "placeholders do not open the basement yet")
	var m = HallMap.standard(p)
	eq(m.prop("stairs")["name"], "BURNT BOARD", "map: stairs renamed")
	for i in Registry.HALL_COUNT:
		eq(m.prop_for(i)["sub"], "BEATEN", "map: hall machine %d beaten" % (i + 1))
	p.pieces = Registry.count()
	eq(HallMap.stairs_state(p)["sub"], "BEATEN", "all done")


func test_hall_apply_progress() -> void:
	var p = Progress.new()
	var m = HallMap.standard(p, true)
	check(m.prop("pacman")["active"], "target at the start")
	SaveGame.delete(TEST_SAVE)
	Flow.on_won(p, 0, TEST_SAVE)
	m.apply_progress(p, true)
	check(not m.prop("pacman")["active"], "the beaten cabinet closes")
	eq(m.prop("pacman")["status"], HallMap.STATUS_BEATEN, "and shows as beaten")
	check(m.prop("platform")["active"], "the next cabinet opens")
	Flow.on_lost(p, TEST_SAVE)
	m.apply_progress(p, true)
	check(m.prop("pacman")["active"], "after a loss machine 1 is the target again")
	eq(m.prop("platform")["status"], HallMap.STATUS_DARK, "and the rest is dark")
	var solid_count := 0
	for v in m.solid:
		solid_count += v
	eq(solid_count, Registry.HALL_COUNT + 3 + 2, "collision is not touched by the progress")


func test_progress_light() -> void:
	var p = Progress.new()
	eq(p.hall_light_scale(), Progress.LIGHT_MIN, "small light with no pieces")
	check(absf(Progress.LIGHT_MIN - 0.6) < 0.001, "about 60 percent")
	var last := p.hall_light_scale()
	for i in Registry.STORY_COUNT:
		p.win(i)
		check(p.hall_light_scale() > last, "the light grows with piece %d" % (i + 1))
		last = p.hall_light_scale()
	eq(p.hall_light_scale(), 1.0, "full light with every piece")
	eq(p.hall_opacity(), Progress.OPACITY_MAX, "and fully solid")


func test_title_scene() -> void:
	var t = load("res://scenes/title.tscn").instantiate()
	check(t.has_signal("chosen"), "title reports the chosen item")
	t.open(Flow.menu_items(true))
	eq(t.items, ["CONTINUE", "NEW GAME"], "menu with a save")
	eq(t.choice, 0, "CONTINUE is selected first")
	t.open(Flow.menu_items(false))
	eq(t.items, ["NEW GAME"], "menu without a save")
	t.free()


func test_sequencer_beats() -> void:
	var q = Sequencer.new([["a", 2.0], ["b", 1.0], ["c", 3.0]])
	eq(q.total(), 6.0, "total length")
	eq(q.index(), 0, "starts in the first beat")
	eq(q.current(), "a", "first beat id")
	eq(q.beat_time(), 0.0, "at its start")
	eq(q.beat_progress(), 0.0, "no progress yet")
	check(not q.is_finished(), "not finished at the start")
	check(q.has_reached("a"), "the first beat is reached at once")
	check(not q.has_reached("b"), "the second one is not")
	q.advance(1.5)
	eq(q.current(), "a", "still the first beat")
	eq(q.beat_time(), 1.5, "time inside the beat")
	eq(q.beat_progress(), 0.75, "progress inside the beat")
	q.advance(0.5)
	eq(q.current(), "b", "a beat ends exactly at its length")
	eq(q.index(), 1, "second beat index")
	eq(q.beat_time(), 0.0, "the new beat starts at zero")
	check(q.has_reached("b"), "second beat reached")
	q.advance(1.5)
	eq(q.current(), "c", "third beat")
	eq(q.beat_time(), 0.5, "time carries over into the next beat")
	eq(q.start_of("a"), 0.0, "start of the first beat")
	eq(q.start_of("b"), 2.0, "start of the second beat")
	eq(q.start_of("c"), 3.0, "start of the third beat")
	eq(q.start_of("nope"), -1.0, "unknown beat")
	check(not q.has_reached("nope"), "an unknown beat is never reached")
	eq(q.time_in("b"), 1.5, "time since an earlier beat began")
	eq(q.time_in("a"), 3.5, "time since the first beat began")
	check(not q.skipped, "not skipped")
	q.advance(10.0)
	check(q.is_finished(), "finished at the end")
	eq(q.time, 6.0, "time stops at the total")
	eq(q.current(), "", "no beat once finished")
	eq(q.index(), 3, "index is the beat count once finished")
	eq(q.beat_time(), 0.0, "no beat time once finished")
	eq(q.beat_progress(), 1.0, "full progress once finished")
	check(not q.skipped, "running out is not skipping")


func test_sequencer_skip_and_edges() -> void:
	var q = Sequencer.new([["a", 2.0], ["b", 1.0]])
	q.advance(0.5)
	q.advance(-3.0)
	eq(q.time, 0.5, "time never runs backwards")
	q.skip()
	check(q.skipped, "skip is remembered")
	check(q.is_finished(), "skip jumps to the end")
	eq(q.time, q.total(), "at the total")
	eq(q.current(), "", "nothing runs after a skip")
	check(q.has_reached("b"), "every beat counts as reached")
	q.advance(1.0)
	eq(q.time, q.total(), "advancing after the end changes nothing")
	# Before a later beat the time in it is negative.
	q = Sequencer.new([["a", 2.0], ["b", 1.0]])
	q.advance(0.5)
	eq(q.time_in("b"), -1.5, "negative before the beat")
	# An empty timeline is over at once.
	var empty = Sequencer.new()
	eq(empty.total(), 0.0, "empty timeline has no length")
	check(empty.is_finished(), "and is finished")
	eq(empty.current(), "", "with no beat")
	eq(empty.beat_progress(), 1.0, "and full progress")
	# A beat without length is passed over.
	var zero = Sequencer.new([["a", 0.0], ["b", 1.0]])
	eq(zero.current(), "b", "a zero-length beat is skipped over")
	eq(zero.start_of("b"), 0.0, "the next beat starts at once")
	# The two cutscenes are built on it.
	var intro = Sequencer.new(CutsceneIntro.BEATS)
	check(intro.total() >= 18.0 and intro.total() <= 23.0, "the intro is about 20 seconds")
	for id in ["attract", "strike", "swap", "free", "catch"]:
		check(intro.start_of(id) >= 0.0, "the intro has the beat %s" % id)
	check(intro.start_of("attract") < intro.start_of("strike")
			and intro.start_of("strike") < intro.start_of("swap")
			and intro.start_of("swap") < intro.start_of("free")
			and intro.start_of("free") < intro.start_of("catch"), "intro beats in story order")
	var escape = Sequencer.new(CutsceneEscape.BEATS)
	for id in ["bubble", "dive", "travel", "wake"]:
		check(escape.start_of(id) >= 0.0, "the escape has the beat %s" % id)
	check(CutsceneEscape.FILL_AT < 4.7, "the piece comes back before the travel beat ends")


func test_escape_lines() -> void:
	eq(EscapeLines.LINES.size(), Registry.count(), "a line for every machine")
	eq(Registry.count(), 7, "seven machines")
	var seen := {}
	for i in Registry.count():
		var line: String = EscapeLines.for_machine(i)
		check(line != "", "machine %d has a line" % (i + 1))
		eq(line, EscapeLines.LINES[i], "machine %d gets its own line" % (i + 1))
		check(line.length() <= 26, "line %d fits the speech bubble" % (i + 1))
		eq(line, line.strip_edges(), "line %d has no stray spaces" % (i + 1))
		var ascii := true
		for k in line.length():
			var code := line.unicode_at(k)
			ascii = ascii and code >= 32 and code < 127
		check(ascii, "line %d is plain ASCII" % (i + 1))
		check(not seen.has(line), "line %d is not a repeat" % (i + 1))
		seen[line] = true
	eq(EscapeLines.for_machine(0), "You'll never catch me!", "the first line")
	eq(EscapeLines.for_machine(6), "No... my body...", "the last line")
	eq(EscapeLines.for_machine(-1), "", "no line before the first machine")
	eq(EscapeLines.for_machine(Registry.count()), "", "no line after the last machine")
	# The escape cutscene takes its line from here.
	for i in Registry.count():
		var c = Node2D.new()
		c.set_script(CutsceneEscape)
		c.setup(ThemeDB.fallback_font, i, i, i + 1 if i + 1 < Registry.count() else -1)
		eq(c.line, EscapeLines.for_machine(i), "cutscene line of machine %d" % (i + 1))
		c.free()


func test_flow_next_step() -> void:
	var p = Progress.new()
	var step := Flow.next_step(p)
	eq(step["go"], Flow.GO_MACHINE, "a new game starts machine 1")
	eq(step["index"], 0, "machine 1")
	# The three story machines are built and go straight to them.
	p.pieces = 1
	step = Flow.next_step(p)
	eq(step["go"], Flow.GO_MACHINE, "machine 2 is built: straight into it")
	eq(step["index"], 1, "machine 2")
	p.pieces = 2
	step = Flow.next_step(p)
	eq(step["go"], Flow.GO_MACHINE, "machine 3 is built too: straight into it")
	eq(step["index"], 2, "machine 3")
	p.pieces = Registry.STORY_COUNT
	eq(Flow.next_step(p)["go"], Flow.GO_END, "every story machine beaten: the end")
	eq(Flow.next_step(p)["index"], -1, "no machine at the end")
	eq(Flow.next_step(p, true)["go"], Flow.GO_END, "the end with placeholders too")
	for i in Registry.count() + 1:
		p.pieces = i
		check(Flow.next_step(p)["go"] != Flow.GO_HALL, "no hall with %d pieces" % i)
		check(Flow.next_step(p, true)["go"] != Flow.GO_HALL,
				"no hall with %d pieces and placeholders" % i)


func test_flow_cards() -> void:
	eq(Flow.end_card({"go": Flow.GO_SOON, "index": 1}),
			["NEXT: MARIO", "COMING SOON", "PRESS ENTER"], "coming soon card of machine 2")
	for i in range(1, Registry.count()):
		var card := Flow.end_card({"go": Flow.GO_SOON, "index": i})
		eq(card[0], "NEXT: %s" % Registry.entry(i)["name"], "card names machine %d" % (i + 1))
		eq(card[1], "COMING SOON", "card says coming soon")
	eq(Flow.end_card({"go": Flow.GO_END, "index": -1}),
			["ALL PIECES BACK", "THE END", "PRESS ENTER"], "the end card")
	eq(Flow.end_card({"go": Flow.GO_MACHINE, "index": 0}), [], "no card before a machine")
	eq(Flow.end_card({"go": Flow.GO_HALL, "index": 0}), [], "no card for the hall")
	var p = Progress.new()
	p.pieces = Registry.STORY_COUNT
	eq(Flow.end_card(Flow.next_step(p))[1], "THE END", "card straight from the step")


## The whole game as the app drives it, without nodes.
func test_flow_walkthrough() -> void:
	SaveGame.delete(TEST_SAVE)
	var p = Progress.new()
	eq(Flow.menu_items(SaveGame.exists(TEST_SAVE)), ["NEW GAME"], "first start: only NEW GAME")
	Flow.new_game(p, TEST_SAVE)
	eq(Flow.next_step(p)["go"], Flow.GO_MACHINE, "after the intro: machine 1")
	eq(Flow.next_step(p)["index"], 0, "machine 1 directly")
	# Quit through the pause menu before anything is won.
	var r := Flow.on_quit(p)
	eq(r["go"], Flow.GO_TITLE, "quit to title")
	eq(p.pieces, 0, "quitting changes nothing")
	# Machine 1 is won: the piece is saved before the cutscene runs.
	r = Flow.on_won(p, 0, TEST_SAVE)
	eq(r["go"], Flow.GO_ESCAPE, "the escape cutscene follows the win")
	check(r["cutscene"], "with its cutscene")
	eq(r["next_target"], 1, "Pac-Man flees to machine 2")
	eq(SaveGame.load_progress(TEST_SAVE).pieces, 1, "the piece is on disk")
	var step := Flow.next_step(p)
	eq(step["go"], Flow.GO_MACHINE, "machine 2 is built and ready to play")
	eq(step["index"], 1, "straight into machine 2")
	# Back on the title the save is still there.
	eq(Flow.menu_items(SaveGame.exists(TEST_SAVE)), ["CONTINUE", "NEW GAME"], "CONTINUE offered")
	var q = Progress.new()
	check(Flow.continue_game(q, TEST_SAVE), "continue")
	eq(q.pieces, 1, "with the saved piece")
	step = Flow.next_step(q)
	eq(step["go"], Flow.GO_MACHINE, "CONTINUE on a built target: straight into it")
	eq(step["index"], 1, "still machine 2")
	eq(SaveGame.load_progress(TEST_SAVE).pieces, 1, "the game keeps the save")
	# Quitting that machine keeps everything.
	r = Flow.on_quit(q)
	eq(r["go"], Flow.GO_TITLE, "quit to title from machine 2")
	eq(SaveGame.load_progress(TEST_SAVE).pieces, 1, "the save survives the quit")
	# On through every story machine to the end.
	for i in range(1, Registry.STORY_COUNT):
		eq(Flow.next_step(q, true)["index"], i, "machine %d is next" % (i + 1))
		r = Flow.on_won(q, i, TEST_SAVE)
		eq(r["go"], Flow.GO_ESCAPE, "escape after machine %d" % (i + 1))
		eq(SaveGame.load_progress(TEST_SAVE).pieces, i + 1, "piece %d saved" % (i + 1))
	eq(r["next_target"], -1, "nowhere left to flee")
	eq(Flow.next_step(q, true)["go"], Flow.GO_END, "after the last escape: the end")
	eq(Flow.end_card(Flow.next_step(q))[1], "THE END", "the end card")
	var again = Progress.new()
	check(Flow.continue_game(again, TEST_SAVE), "the finished game can be continued")
	eq(Flow.next_step(again)["go"], Flow.GO_END, "CONTINUE on a finished game: the end card")
	check(SaveGame.exists(TEST_SAVE), "the end keeps the save")
	# Losing throws everything away.
	p = Progress.new()
	Flow.continue_game(p, TEST_SAVE)
	p.pieces = 1
	r = Flow.on_lost(p, TEST_SAVE)
	eq(r["go"], Flow.GO_TITLE, "game over: title")
	eq(Flow.menu_items(SaveGame.exists(TEST_SAVE)), ["NEW GAME"], "and a new game only")
	eq(Flow.next_step(p)["index"], 0, "which starts at machine 1 again")


func test_flow_hall_mode() -> void:
	SaveGame.delete(TEST_SAVE)
	var p = Progress.new()
	eq(Flow.next_step(p, false, true)["go"], Flow.GO_HALL, "hall mode: the intro ends in the hall")
	var r := Flow.on_won(p, 0, TEST_SAVE, true)
	eq(r["go"], Flow.GO_HALL, "hall mode: a win goes back to the hall")
	check(r["piece"] and r["cutscene"], "with the piece and the hall cutscene")
	eq(SaveGame.load_progress(TEST_SAVE).pieces, 1, "saved all the same")
	var step := Flow.next_step(p, false, true)
	eq(step["go"], Flow.GO_HALL, "hall mode: CONTINUE leads into the hall")
	eq(step["index"], 1, "with the target known")
	p.pieces = Registry.count()
	eq(Flow.next_step(p, true, true)["go"], Flow.GO_HALL, "hall mode: the hall even at the end")
	eq(Flow.on_quit(p)["go"], Flow.GO_TITLE, "quit leads to the title in every mode")
	eq(Flow.on_lost(p, TEST_SAVE)["go"], Flow.GO_TITLE, "so does losing")
	SaveGame.delete(TEST_SAVE)


func test_app_options() -> void:
	var o: Dictionary = App.options(PackedStringArray())
	check(not o["hall_mode"], "the normal game never walks the hall")
	check(not o["demo_save"], "and uses the real save")
	check(not o["debug_placeholders"], "without placeholders")
	for key in ["maze_only", "progress_demo", "hall_demo", "flow_demo", "escape_demo", "intro_demo"]:
		check(not o[key], "no %s by default" % key)
	o = App.options(PackedStringArray(["--hall-mode"]))
	check(o["hall_mode"], "--hall-mode walks the hall")
	check(not o["demo_save"], "on the real save")
	check(App.options(PackedStringArray(["--debug-placeholders"]))["debug_placeholders"],
			"--debug-placeholders")
	check(not App.options(PackedStringArray(["--debug-placeholders"]))["hall_mode"],
			"placeholders alone do not bring the hall back")
	for flag in ["--intro-demo", "--escape-demo", "--flow-demo"]:
		o = App.options(PackedStringArray([flag]))
		check(o[flag.trim_prefix("--").replace("-", "_")], "%s is on" % flag)
		check(o["demo_save"], "%s uses the demo save" % flag)
		check(not o["hall_mode"], "%s does not walk the hall" % flag)
		check(not o["maze_only"], "%s runs the flow, not only the maze" % flag)
	for flag in ["--hall-demo", "--progress-demo"]:
		o = App.options(PackedStringArray([flag]))
		check(o[flag.trim_prefix("--").replace("-", "_")], "%s is on" % flag)
		check(o["hall_mode"], "%s runs in the hall" % flag)
		check(o["demo_save"], "%s uses the demo save" % flag)
	check(App.options(PackedStringArray(["--progress-demo"]))["debug_placeholders"],
			"--progress-demo turns the placeholders on")
	check(not App.options(PackedStringArray(["--hall-demo"]))["debug_placeholders"],
			"--hall-demo does not")
	for flag in ["--demo", "--power-test", "--gameover-demo"]:
		o = App.options(PackedStringArray([flag, "--flow-demo", "--hall-demo", "--hall-mode"]))
		check(o["maze_only"], "%s starts the maze directly" % flag)
		check(o["demo_save"], "%s uses the demo save" % flag)
		check(not o["hall_mode"] and not o["flow_demo"] and not o["hall_demo"],
				"%s wins over the other demos" % flag)
	o = App.options(PackedStringArray(["--flow-demo", "--escape-demo", "--intro-demo"]))
	check(o["flow_demo"] and not o["escape_demo"] and not o["intro_demo"], "one demo at a time")
	o = App.options(PackedStringArray(["--flow-demo", "--debug-placeholders"]))
	check(o["flow_demo"] and o["debug_placeholders"], "the flow demo can use placeholders")
	o = App.options(PackedStringArray(["--flow-demo", "--hall-mode"]))
	check(not o["hall_mode"], "the flow demo stays out of the hall")
	o = App.options(PackedStringArray(["--intro-demo", "--hall-mode"]))
	check(o["intro_demo"] and o["hall_mode"], "the intro demo can end in the hall")
	check(App.DEMO_SAVE != SaveGame.DEFAULT_PATH, "the demo save is its own file")


func test_cutscene_intro() -> void:
	eq(CutsceneIntro.CAP_ATTRACT, "STARLIGHT ARCADE. MIDNIGHT.", "opening caption")
	eq(CutsceneIntro.CAP_SWAP, "Their souls swapped places.", "soul swap caption")
	eq(CutsceneIntro.CAP_CATCH, "Catch him and take your body back.", "closing caption")
	eq(CutsceneIntro.SAY_FREE, "Finally... FREE!", "Pac-Man's line")
	eq(CutsceneIntro.SAY_LAUGH, "Ha ha!", "Pac-Man's laugh")
	var c = Node2D.new()
	c.set_script(CutsceneIntro)
	check(c.has_signal("finished") and c.has_method("skip"), "cutscene interface")
	c.setup(ThemeDB.fallback_font)
	var ends := [0]
	c.finished.connect(func() -> void: ends[0] += 1)
	eq(c.neon_alpha, Progress.OPACITY_MIN, "Neon fades to his weakest")
	c._process(0.04)
	eq(c.seq.current(), "attract", "starts on the attract screen")
	eq(ends[0], 0, "still running")
	for i in 200:
		c._process(0.05)
	eq(c.seq.current(), "swap", "ten seconds in: the soul swap")
	check(c.thunder_played, "the thunder was set off at the strike")
	c.skip()
	eq(ends[0], 1, "skip finishes the cutscene")
	check(c.done, "and it knows it is over")
	c.skip()
	c._process(0.05)
	eq(ends[0], 1, "finished is emitted once")
	c.free()
	# Left alone it ends by itself.
	c = Node2D.new()
	c.set_script(CutsceneIntro)
	c.setup(ThemeDB.fallback_font)
	c.finished.connect(func() -> void: ends[0] += 1)
	var steps := 0
	while not c.done and steps < 1000:
		c._process(0.05)
		steps += 1
	eq(ends[0], 2, "the intro ends by itself")
	check(absf(steps * 0.05 - c.seq.total()) < 0.11, "after its full length")
	check(not c.seq.skipped, "without a skip")
	c.free()


func test_cutscene_escape() -> void:
	eq(CutsceneEscape.CAPTION, "A piece of you came back.", "escape caption")
	var c = Node2D.new()
	c.set_script(CutsceneEscape)
	check(c.has_signal("finished") and c.has_method("skip"), "cutscene interface")
	c.setup(ThemeDB.fallback_font, 0, 0, 1)
	eq(c.pieces_before, 0, "pieces before the win")
	eq(c.from_index, 0, "from machine 1")
	eq(c.to_index, 1, "to machine 2")
	eq(c.line, EscapeLines.for_machine(0), "Pac-Man's line for machine 1")
	check(c.path.size() > 2 and c.cable.size() > 1, "a route through the cable")
	eq(c.boards.size(), 2, "two circuit boards")
	eq(c._along(0.0), c.path[0], "the route starts at its first point")
	eq(c._along(1.0), c.path[c.path.size() - 1], "and ends at its last")
	check(c._along(0.5).x > c.cable[0].x and c._along(0.5).x < c.cable[c.cable.size() - 1].x,
			"half way is on the cable between the machines")
	var ends := [0]
	c.finished.connect(func() -> void: ends[0] += 1)
	var order := []
	var steps := 0
	while not c.done and steps < 1000:
		c._process(0.05)
		steps += 1
		var beat: String = c.seq.current()
		if beat != "" and (order.is_empty() or order[order.size() - 1] != beat):
			order.append(beat)
	eq(order, ["bubble", "dive", "travel", "wake"], "bubble, dive, travel, wake")
	eq(ends[0], 1, "the escape ends by itself, once")
	check(absf(steps * 0.05 - c.seq.total()) < 0.11, "after its full length")
	c.skip()
	eq(ends[0], 1, "skipping afterwards does nothing")
	c.free()
	# Skipped, and for the last machine (nowhere left to go).
	c = Node2D.new()
	c.set_script(CutsceneEscape)
	c.setup(ThemeDB.fallback_font, 6, 6, -1, true)
	eq(c.to_index, -1, "no next machine after the last")
	eq(c.line, EscapeLines.for_machine(6), "the last line")
	check(c.neon_alpha > Progress.OPACITY_MIN, "Neon is more solid with six pieces")
	c.finished.connect(func() -> void: ends[0] += 1)
	c._process(0.05)
	c.skip()
	eq(ends[0], 2, "skip finishes the cutscene")
	c.free()


## Builds a key event by hand for `_unhandled_input`.
func _key_event(pressed: bool, echo: bool, code: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.pressed = pressed
	ev.echo = echo
	ev.physical_keycode = code
	return ev


## Enter-to-skip key handling of the intro cutscene.
func test_cutscene_intro_keys() -> void:
	var c = Node2D.new()
	c.set_script(CutsceneIntro)
	c.setup(ThemeDB.fallback_font)
	root.add_child(c)   # _unhandled_input calls get_viewport()
	var ends := [0]
	c.finished.connect(func() -> void: ends[0] += 1)
	# Inside the guard Enter does nothing.
	c._unhandled_input(_key_event(true, false, KEY_ENTER))
	eq(ends[0], 0, "Enter inside the skip guard is ignored")
	check(not c.done, "still running after a guarded Enter")
	# Exactly at the guard it still does not skip (the check is strict >).
	c.seq.advance(CutsceneIntro.SKIP_GUARD)
	check(c.seq.time <= CutsceneIntro.SKIP_GUARD, "right at the guard")
	c._unhandled_input(_key_event(true, false, KEY_ENTER))
	eq(ends[0], 0, "Enter exactly at the guard is ignored")
	# Past the guard: an echo, a release and other keys do nothing.
	c.seq.advance(0.1)
	check(c.seq.time > CutsceneIntro.SKIP_GUARD, "past the guard")
	c._unhandled_input(_key_event(true, true, KEY_ENTER))
	eq(ends[0], 0, "an echoed Enter is ignored")
	c._unhandled_input(_key_event(false, false, KEY_ENTER))
	eq(ends[0], 0, "releasing Enter does not skip")
	c._unhandled_input(_key_event(true, false, KEY_SPACE))
	c._unhandled_input(_key_event(true, false, KEY_A))
	eq(ends[0], 0, "other keys do nothing")
	# A mouse button is not a key: no error, no skip.
	var mb := InputEventMouseButton.new()
	mb.pressed = true
	c._unhandled_input(mb)
	eq(ends[0], 0, "a mouse click does nothing")
	check(not c.done, "still running after all that")
	# The real Enter: it skips, once.
	c._unhandled_input(_key_event(true, false, KEY_ENTER))
	eq(ends[0], 1, "Enter past the guard skips the cutscene")
	check(c.done and c.seq.skipped, "it is done and knows it was skipped")
	c._unhandled_input(_key_event(true, false, KEY_ENTER))
	eq(ends[0], 1, "a second Enter changes nothing")
	c.free()
	# A fresh instance: the keypad Enter works too.
	c = Node2D.new()
	c.set_script(CutsceneIntro)
	c.setup(ThemeDB.fallback_font)
	root.add_child(c)
	var ends2 := [0]
	c.finished.connect(func() -> void: ends2[0] += 1)
	c.seq.advance(CutsceneIntro.SKIP_GUARD + 0.1)
	c._unhandled_input(_key_event(true, false, KEY_KP_ENTER))
	eq(ends2[0], 1, "the keypad Enter skips too")
	check(c.done and c.seq.skipped, "and the cutscene is done")
	c.free()


## Enter-to-skip key handling of the escape cutscene.
func test_cutscene_escape_keys() -> void:
	var c = Node2D.new()
	c.set_script(CutsceneEscape)
	c.setup(ThemeDB.fallback_font, 0, 0, 1)
	root.add_child(c)   # _unhandled_input calls get_viewport()
	var ends := [0]
	c.finished.connect(func() -> void: ends[0] += 1)
	# Inside the guard Enter does nothing.
	c._unhandled_input(_key_event(true, false, KEY_ENTER))
	eq(ends[0], 0, "Enter inside the skip guard is ignored")
	check(not c.done, "still running after a guarded Enter")
	# Exactly at the guard it still does not skip (the check is strict >).
	c.seq.advance(CutsceneEscape.SKIP_GUARD)
	check(c.seq.time <= CutsceneEscape.SKIP_GUARD, "right at the guard")
	c._unhandled_input(_key_event(true, false, KEY_ENTER))
	eq(ends[0], 0, "Enter exactly at the guard is ignored")
	# Past the guard: an echo, a release and other keys do nothing.
	c.seq.advance(0.1)
	check(c.seq.time > CutsceneEscape.SKIP_GUARD, "past the guard")
	c._unhandled_input(_key_event(true, true, KEY_ENTER))
	eq(ends[0], 0, "an echoed Enter is ignored")
	c._unhandled_input(_key_event(false, false, KEY_ENTER))
	eq(ends[0], 0, "releasing Enter does not skip")
	c._unhandled_input(_key_event(true, false, KEY_SPACE))
	c._unhandled_input(_key_event(true, false, KEY_A))
	eq(ends[0], 0, "other keys do nothing")
	# A mouse button is not a key: no error, no skip.
	var mb := InputEventMouseButton.new()
	mb.pressed = true
	c._unhandled_input(mb)
	eq(ends[0], 0, "a mouse click does nothing")
	check(not c.done, "still running after all that")
	# The real Enter: it skips, once.
	c._unhandled_input(_key_event(true, false, KEY_ENTER))
	eq(ends[0], 1, "Enter past the guard skips the cutscene")
	check(c.done and c.seq.skipped, "it is done and knows it was skipped")
	c._unhandled_input(_key_event(true, false, KEY_ENTER))
	eq(ends[0], 1, "a second Enter changes nothing")
	c.free()
	# A fresh instance: the keypad Enter works too.
	c = Node2D.new()
	c.set_script(CutsceneEscape)
	c.setup(ThemeDB.fallback_font, 3, 2, 3)
	root.add_child(c)
	var ends2 := [0]
	c.finished.connect(func() -> void: ends2[0] += 1)
	c.seq.advance(CutsceneEscape.SKIP_GUARD + 0.1)
	c._unhandled_input(_key_event(true, false, KEY_KP_ENTER))
	eq(ends2[0], 1, "the keypad Enter skips too")
	check(c.done and c.seq.skipped, "and the cutscene is done")
	c.free()


func test_story_card() -> void:
	var c = Node2D.new()
	c.set_script(StoryCard)
	check(c.has_signal("finished") and c.has_method("skip"), "card interface")
	var ends := [0]
	c.finished.connect(func() -> void: ends[0] += 1)
	c.setup(ThemeDB.fallback_font, Flow.end_card({"go": Flow.GO_SOON, "index": 1}))
	eq(c.lines[0], "NEXT: MARIO", "the card shows the next machine")
	eq(c.lines[1], "COMING SOON", "and that it is coming soon")
	for i in 200:
		c._process(0.05)
	eq(ends[0], 0, "a card waits for Enter")
	c.skip()
	c.skip()
	c._process(0.05)
	eq(ends[0], 1, "closing it finishes once")
	c.free()
	# In the demos it closes by itself.
	c = Node2D.new()
	c.set_script(StoryCard)
	c.finished.connect(func() -> void: ends[0] += 1)
	c.setup(ThemeDB.fallback_font, Flow.end_card({"go": Flow.GO_END, "index": -1}), 1.0)
	c._process(0.05)
	eq(ends[0], 1, "not before its time")
	for i in 30:
		c._process(0.05)
	eq(ends[0], 2, "an automatic card closes by itself, once")
	c.free()


# ------------------------------------------------- stage 3d: cinematics

## Like near(), for points that went through 32-bit sums: within `tol` pixels.
func about(a: Vector2, b: Vector2, what: String, tol := 0.01) -> void:
	check(a.distance_to(b) <= tol, "%s (got %s, expected %s)" % [what, str(a), str(b)])


## All the machines a transition can lead from, with where it leads to
## (-1 after the last one): [[from, to], ...].
func _story_pairs() -> Array:
	var pairs := []
	for i in Registry.count():
		pairs.append([i, i + 1 if i + 1 < Registry.count() else -1])
	return pairs


func test_arcade_plan() -> void:
	eq(ArcadePlan.HOME, 0, "machine 1 is home")
	eq(ArcadePlan.destination(3), 3, "a machine is its own destination")
	eq(ArcadePlan.destination(-1), ArcadePlan.HOME, "no next machine: back home")
	eq(ArcadePlan.destination(Registry.count()), ArcadePlan.HOME, "past the last machine: home")
	check(not ArcadePlan.has_cabinet(-1) and not ArcadePlan.has_cabinet(Registry.count()),
			"no cabinets outside the registry")
	eq(ArcadePlan.cabinet_rect(-1), Rect2(), "no rectangle for a machine that is not there")
	eq(ArcadePlan.inner_wire(-1).size(), 0, "and no wire in it")
	check(ArcadePlan.HALL.end.y == ArcadePlan.GROUND_Y, "the hall floor is at street level")
	check(ArcadePlan.BUILDING.encloses(ArcadePlan.HALL), "the hall is inside the building")
	check(ArcadePlan.BASEMENT.position.y > ArcadePlan.GROUND_Y, "the basement is under the street")
	check(ArcadePlan.ROD_TIP.y < ArcadePlan.ROD_BASE.y
			and ArcadePlan.ROD_BASE.y < ArcadePlan.BUILDING.position.y, "the rod stands on the roof")
	eq(ArcadePlan.ROOF_ENTRY.x, ArcadePlan.ROD_BASE.x, "the conductor goes straight down from the rod's foot")
	check(ArcadePlan.ROOF_ENTRY.y > ArcadePlan.BUILDING.position.y
			and ArcadePlan.ROOF_ENTRY.y < ArcadePlan.HALL.position.y, "into the roof slab")
	check(ArcadePlan.RISER_X > ArcadePlan.HALL.end.x and ArcadePlan.RISER_X < ArcadePlan.BUILDING.end.x,
			"the wiring comes down inside the right outer wall")
	check(ArcadePlan.TRUNK_Y > ArcadePlan.GROUND_Y and ArcadePlan.TRUNK_Y < ArcadePlan.BASEMENT.position.y,
			"and runs inside the slab between hall and basement")
	check(Rect2(Vector2.ZERO, ArcadePlan.SCREEN).encloses(ArcadePlan.BUILDING.merge(ArcadePlan.BASEMENT)),
			"the whole building fits one screen")
	for i in Registry.count():
		var r := ArcadePlan.cabinet_rect(i)
		eq(r.size, ArcadePlan.CABINET_SIZE, "cabinet %d has the standard size" % (i + 1))
		var room: Rect2 = ArcadePlan.BASEMENT if Registry.in_basement(i) else ArcadePlan.HALL
		check(room.encloses(r), "cabinet %d stands inside its room" % (i + 1))
		eq(r.end.y, room.end.y, "cabinet %d stands on the floor" % (i + 1))
		for part in [ArcadePlan.marquee_rect(i), ArcadePlan.screen_rect(i), ArcadePlan.board_rect(i)]:
			check(r.encloses(part), "cabinet %d holds its marquee, screen and board" % (i + 1))
		check(not ArcadePlan.screen_rect(i).intersects(ArcadePlan.board_rect(i)),
				"cabinet %d: the board is below the screen" % (i + 1))
		check(ArcadePlan.board_rect(i).has_point(ArcadePlan.cpu(i)), "cabinet %d: the CPU is on the board" % (i + 1))
		eq(ArcadePlan.board_plug(i).x, ArcadePlan.board_rect(i).end.x, "cabinet %d: the plug is on the board's edge" % (i + 1))
		var g := ArcadePlan.grommet(i)
		eq(g.x, r.end.x, "cabinet %d: the cord leaves through its right side" % (i + 1))
		check(g.y < r.end.y and g.y > r.end.y - 20.0, "cabinet %d: just above the floor" % (i + 1))
		# Its own wall socket: beside it, low on the wall of its own room.
		var s := ArcadePlan.socket(i)
		check(room.has_point(s), "socket %d is on the wall of the machine's room" % (i + 1))
		check(s.x > r.end.x and s.x - r.end.x < 30.0, "socket %d is right beside its cabinet" % (i + 1))
		check(s.y < r.end.y - 10.0 and s.y > r.end.y - 50.0, "socket %d is a little above the floor" % (i + 1))
		for j in Registry.count():
			check(not ArcadePlan.cabinet_rect(j).grow(4.0).has_point(s),
					"socket %d is not hidden behind cabinet %d" % [i + 1, j + 1])
			if j != i:
				check(ArcadePlan.socket(j).distance_to(s) > 100.0, "sockets %d and %d are two sockets" % [i + 1, j + 1])
				check(HallMap.rect_distance(s, ArcadePlan.cabinet_rect(j)) > HallMap.rect_distance(s, r),
						"socket %d is nearer to its own machine than to machine %d" % [i + 1, j + 1])
		# The conduit to it: beside the socket inside the wall, then to the trunk.
		var bend := ArcadePlan.elbow(i)
		var joint := ArcadePlan.junction(i)
		eq(bend.y, s.y, "conduit %d leaves its socket level" % (i + 1))
		check(bend.x > s.x and bend.x < s.x + 20.0, "conduit %d turns right beside the socket" % (i + 1))
		eq(joint, Vector2(bend.x, ArcadePlan.TRUNK_Y), "conduit %d meets the trunk straight below or above" % (i + 1))
		check(joint.x > r.end.x + 4.0, "conduit %d comes down beside its cabinet, not behind it" % (i + 1))
		var wire := ArcadePlan.inner_wire(i)
		eq(wire[0], ArcadePlan.cpu(i), "cabinet %d: the inner wire starts at the CPU" % (i + 1))
		eq(wire[ArcadePlan.TRACE_UV.size() - 1], ArcadePlan.board_plug(i),
				"cabinet %d: runs along the trace to the plug" % (i + 1))
		eq(wire[wire.size() - 1], g, "cabinet %d: and ends at the hole in its side" % (i + 1))
		for p in wire:
			check(r.grow(0.01).has_point(p), "cabinet %d: the inner wire stays inside" % (i + 1))
	for i in range(1, Registry.HALL_COUNT):
		check(ArcadePlan.cabinet_rect(i).position.x > ArcadePlan.cabinet_rect(i - 1).end.x,
				"hall machine %d stands right of machine %d, with a gap" % [i + 1, i])


func test_polyline_helpers() -> void:
	var line := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10)])
	eq(CableRoute.length(line), 20.0, "length of a polyline")
	eq(CableRoute.length(PackedVector2Array()), 0.0, "an empty line has no length")
	eq(CableRoute.point_at(line, 0.0), Vector2(0, 0), "share 0 is the start")
	eq(CableRoute.point_at(line, 1.0), Vector2(10, 10), "share 1 is the end")
	eq(CableRoute.point_at(line, 0.25), Vector2(5, 0), "a quarter of the way")
	eq(CableRoute.point_at(line, 0.75), Vector2(10, 5), "three quarters, round the corner")
	eq(CableRoute.point_at(line, -1.0), Vector2(0, 0), "before the start is the start")
	eq(CableRoute.point_at(line, 2.0), Vector2(10, 10), "after the end is the end")
	eq(CableRoute.point_at(PackedVector2Array(), 0.5), Vector2.ZERO, "nothing on an empty line")
	eq(CableRoute.head(line, 0.0), PackedVector2Array([Vector2(0, 0)]), "head 0 is only the start")
	eq(CableRoute.head(line, 0.25), PackedVector2Array([Vector2(0, 0), Vector2(5, 0)]), "head up to a quarter")
	eq(CableRoute.head(line, 0.5), PackedVector2Array([Vector2(0, 0), Vector2(10, 0)]), "head up to the corner")
	eq(CableRoute.head(line, 0.75), PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 5)]),
			"head round the corner")
	eq(CableRoute.head(line, 1.0), line, "head 1 is the whole line")
	eq(CableRoute.head(line, 3.0), line, "and never more than that")
	eq(CableRoute.head(PackedVector2Array(), 0.5).size(), 0, "no head of an empty line")
	near(CableRoute.head(line, 0.6)[2], CableRoute.point_at(line, 0.6), "the head ends where point_at is")
	eq(CableRoute.share_at(line, 0), 0.0, "share at the first point")
	eq(CableRoute.share_at(line, 1), 0.5, "share at the corner")
	eq(CableRoute.share_at(line, 2), 1.0, "share at the last point")
	eq(CableRoute.share_at(line, 9), 1.0, "share past the last point")
	eq(CableRoute.bounds(line), Rect2(0, 0, 10, 10), "bounds of a polyline")
	eq(CableRoute.bounds(PackedVector2Array()), Rect2(), "no bounds without points")
	# Crossings.
	var a := PackedVector2Array([Vector2(0, 0), Vector2(100, 100)])
	var b := PackedVector2Array([Vector2(0, 100), Vector2(100, 0)])
	eq(CableRoute.crossings(a, b), 1, "an X crosses once")
	eq(CableRoute.crossings(b, a), 1, "whichever way round")
	eq(CableRoute.crossings(a, PackedVector2Array([Vector2(0, 30), Vector2(100, 130)])), 0, "parallels do not cross")
	eq(CableRoute.crossings(a, PackedVector2Array([Vector2(100, 100), Vector2(200, 0)])), 0,
			"meeting at an end is a plug, not a crossing")
	var zigzag := PackedVector2Array([Vector2(0, 0), Vector2(30, 100), Vector2(50, 0), Vector2(70, 100),
			Vector2(100, 0)])
	eq(CableRoute.crossings(PackedVector2Array([Vector2(-50, 50), Vector2(150, 50)]), zigzag), 4,
			"a zigzag crosses a straight line every time it passes")
	eq(CableRoute.crossings(a, PackedVector2Array()), 0, "nothing crosses an empty line")
	# Smoothing.
	var ctrl := PackedVector2Array([Vector2(0, 0), Vector2(50, 40), Vector2(100, 0), Vector2(150, 40)])
	var curve := CableRoute.smooth(ctrl)
	eq(curve.size(), (ctrl.size() - 1) * CableRoute.SMOOTH_STEPS + 1, "points of a smoothed line")
	eq(curve[0], ctrl[0], "the curve starts on the first control point")
	eq(curve[curve.size() - 1], ctrl[ctrl.size() - 1], "and ends on the last")
	for i in ctrl.size() - 1:
		eq(curve[i * CableRoute.SMOOTH_STEPS], ctrl[i], "the curve passes through control point %d" % i)
	check(CableRoute.length(curve) >= CableRoute.length(ctrl), "a curve is no shorter than its corners")
	eq(CableRoute.smooth(a), a, "two points stay a straight line")


## True when every stretch of the line is level or upright.
func _is_square(pts: PackedVector2Array) -> bool:
	for i in range(1, pts.size()):
		if pts[i].x != pts[i - 1].x and pts[i].y != pts[i - 1].y:
			return false
	return true


## True when `p` lies on one of the building's wiring runs.
func _on_wiring(p: Vector2) -> bool:
	for run in CableRoute.wiring_runs():
		var pts: PackedVector2Array = run
		for i in range(1, pts.size()):
			if Geometry2D.get_closest_point_to_segment(p, pts[i - 1], pts[i]).distance_to(p) < 0.01:
				return true
	return false


## Every machine has exactly one cord: short, on the floor, to its own socket.
func test_cable_route_cords() -> void:
	check(CableRoute.CORD_MAX_LENGTH <= 80.0, "cords are short")
	check(CableRoute.CORD_MAX_LENGTH < ArcadePlan.HALL_STEP - ArcadePlan.CABINET_SIZE.x * 0.5,
			"too short to reach another machine")
	for bad in [-1, Registry.count(), 99]:
		eq(CableRoute.cord_points(bad).size(), 0, "no cord for machine %d" % bad)
		eq(CableRoute.cord(bad).size(), 0, "and no curve")
		eq(CableRoute.conduit(bad).size(), 0, "and no conduit")
	for i in Registry.count():
		var what := "cord %d" % (i + 1)
		var r := ArcadePlan.cabinet_rect(i)
		var ctrl := CableRoute.cord_points(i)
		var curve := CableRoute.cord(i)
		eq(CableRoute.cord_points(i), ctrl, "%s: the same points every time" % what)
		eq(CableRoute.cord(i), curve, "%s: the same curve every time" % what)
		eq(ctrl[0], ArcadePlan.grommet(i), "%s starts at its cabinet" % what)
		eq(ctrl[ctrl.size() - 1], ArcadePlan.socket(i), "%s ends in its own socket" % what)
		eq(curve[0], ctrl[0], "%s: the curve starts where the cord starts" % what)
		eq(curve[curve.size() - 1], ctrl[ctrl.size() - 1], "%s: and ends where it ends" % what)
		# Short, with only a slight wave.
		var long := CableRoute.length(curve)
		var straight := ctrl[0].distance_to(ctrl[ctrl.size() - 1])
		check(long <= CableRoute.CORD_MAX_LENGTH, "%s is short (%.1f)" % [what, long])
		check(long > straight, "%s is not pulled tight" % what)
		check(long < straight * 2.0, "%s has only a slight wave (%.1f for %.1f)" % [what, long, straight])
		# On or near the floor, between the cabinet and its socket: nothing hangs on the wall.
		var box := CableRoute.bounds(curve)
		check(box.end.y <= r.end.y, "%s does not sink into the floor" % what)
		check(box.end.y > r.end.y - 4.0, "%s lies on the floor" % what)
		check(box.position.y >= ArcadePlan.socket(i).y - 0.5, "%s never climbs higher than its socket" % what)
		check(box.position.x >= r.end.x - 0.5, "%s does not go back into the cabinet" % what)
		check(box.end.x < ArcadePlan.elbow(i).x - 4.0, "%s stays clear of the conduit in the wall" % what)
		for j in Registry.count():
			if j == i:
				continue
			check(not box.grow(4.0).intersects(ArcadePlan.cabinet_rect(j)), "%s does not reach cabinet %d" % [what, j + 1])
			check(not box.grow(4.0).has_point(ArcadePlan.socket(j)), "%s does not reach socket %d" % [what, j + 1])
			# No machine is connected to another machine.
			var other := CableRoute.cord(j)
			check(not box.grow(4.0).intersects(CableRoute.bounds(other)), "%s keeps away from cord %d" % [what, j + 1])
			eq(CableRoute.crossings(curve, other), 0, "%s never crosses cord %d" % [what, j + 1])
		for run in CableRoute.wiring_runs():
			eq(CableRoute.crossings(curve, run), 0, "%s does not lie across the wiring" % what)
	# No two cords lie quite alike.
	var first := CableRoute.cord_points(0)
	var second := CableRoute.cord_points(1)
	var same := true
	for n in first.size():
		same = same and second[n].is_equal_approx(first[n] + Vector2(ArcadePlan.HALL_STEP, 0))
	check(not same, "cord 2 is not a copy of cord 1")


## The sockets are linked by wiring inside walls and floor, straight and square.
func test_cable_route_wiring() -> void:
	var n := Registry.count()
	var runs := CableRoute.wiring_runs()
	eq(runs.size(), n + 2, "the conductor, the trunk and a conduit for every machine")
	eq(CableRoute.wiring_runs(), runs, "the same wiring every time")
	var shell := ArcadePlan.BUILDING.merge(ArcadePlan.BASEMENT)
	for k in runs.size():
		var run: PackedVector2Array = runs[k]
		check(_is_square(run), "wiring run %d is straight and square" % k)
		for i in range(1, run.size()):
			for step in 11:
				var p := run[i - 1].lerp(run[i], step / 10.0)
				check(shell.grow(0.01).has_point(p) or k == 0, "wiring run %d stays inside the building" % k)
				for j in n:
					check(not ArcadePlan.cabinet_rect(j).has_point(p), "wiring run %d does not pass behind cabinet %d" % [k, j + 1])
	# The conductor: from the rod's foot into the roof, across to the outer wall, down to the trunk.
	var conductor: PackedVector2Array = runs[0]
	eq(conductor[0], ArcadePlan.ROD_BASE, "the conductor starts at the rod's foot")
	eq(conductor[1], ArcadePlan.ROOF_ENTRY, "goes into the roof slab")
	eq(conductor[conductor.size() - 1], Vector2(ArcadePlan.RISER_X, ArcadePlan.TRUNK_Y), "and comes down the wall to the trunk")
	for i in range(2, conductor.size()):
		check(conductor[i].x == ArcadePlan.RISER_X, "it comes down inside the outer wall (%d)" % i)
	# The trunk: level, in the slab, long enough for every junction.
	var trunk: PackedVector2Array = runs[1]
	eq(trunk.size(), 2, "the trunk is one straight run")
	eq(trunk[0].y, ArcadePlan.TRUNK_Y, "under the hall floor")
	eq(trunk[1], Vector2(ArcadePlan.RISER_X, ArcadePlan.TRUNK_Y), "from the riser")
	for i in n:
		var joint := ArcadePlan.junction(i)
		check(joint.x >= trunk[0].x and joint.x <= trunk[1].x, "the trunk reaches the conduit of socket %d" % (i + 1))
		var run: PackedVector2Array = runs[i + 2]
		eq(run[0], joint, "conduit %d starts on the trunk" % (i + 1))
		eq(run[run.size() - 1], ArcadePlan.socket(i), "conduit %d ends in socket %d" % [i + 1, i + 1])
		eq(CableRoute.conduit(i), PackedVector2Array([ArcadePlan.socket(i), ArcadePlan.elbow(i), joint]),
				"conduit %d: socket, bend, trunk" % (i + 1))
		for j in n:
			if j != i:
				check(not run.has(ArcadePlan.socket(j)), "conduit %d serves no other socket (%d)" % [i + 1, j + 1])
	# From socket to socket.
	for a in n:
		for b in range(-1, n):
			var what := "%d -> %d" % [a, b]
			var goal := ArcadePlan.destination(b)
			var way := CableRoute.wiring(a, b)
			eq(CableRoute.wiring(a, b), way, "%s: the same wiring every time" % what)
			if a == goal:
				eq(way.size(), 0, "%s: no wiring from a socket to itself" % what)
				continue
			eq(way[0], ArcadePlan.socket(a), "%s: the wiring starts in the first machine's socket" % what)
			eq(way[way.size() - 1], ArcadePlan.socket(goal), "%s: and ends in the second machine's socket" % what)
			check(_is_square(way), "%s: straight and square" % what)
			check(way.has(ArcadePlan.junction(a)) and way.has(ArcadePlan.junction(goal)), "%s: by way of the trunk" % what)
			for p in way:
				check(_on_wiring(p), "%s: only along the building's wiring" % what)
			for j in n:
				if j != a and j != goal:
					check(not way.has(ArcadePlan.socket(j)), "%s: through no other machine's socket (%d)" % [what, j + 1])
			var back := CableRoute.wiring(goal, a)
			back.reverse()
			eq(back, way, "%s is the way back of the other direction" % what)
	for bad in [-1, n, 99]:
		eq(CableRoute.wiring(bad, 0).size(), 0, "no wiring from machine %d" % bad)
	# The lightning's way in.
	var feed := CableRoute.feed()
	eq(CableRoute.feed(), feed, "the same feed every time")
	eq(feed[0], ArcadePlan.ROD_TIP, "the feed starts at the tip of the lightning rod")
	eq(feed[1], ArcadePlan.ROD_BASE, "comes down the rod")
	eq(feed[2], ArcadePlan.ROOF_ENTRY, "goes into the roof")
	eq(feed[feed.size() - 1], ArcadePlan.socket(ArcadePlan.HOME), "and ends in machine 1's socket")
	check(_is_square(feed), "straight and square all the way")
	for i in range(1, feed.size()):
		check(_on_wiring(feed[i]), "from the rod's foot on it is the building's wiring (%d)" % i)
	for j in range(1, n):
		check(not feed.has(ArcadePlan.socket(j)), "the feed goes through no other socket (%d)" % (j + 1))


## A route from A to B = A's cord + the wiring between the sockets + B's cord.
func test_cable_route_pairs() -> void:
	var n := Registry.count()
	for a in n:
		for b in range(-1, n):
			var what := "%d -> %d" % [a, b]
			var route := CableRoute.between(a, b)
			eq(CableRoute.between(a, b), route, "%s is the same route every time" % what)
			var goal := ArcadePlan.destination(b)
			if a == goal:
				eq(route.size(), 0, "%s: no way from a machine to itself" % what)
				eq(CableRoute.journey(a, b).size(), 0, "%s: and no journey" % what)
				continue
			eq(route[0], ArcadePlan.grommet(a), "%s starts where the cord leaves the first machine" % what)
			eq(route[route.size() - 1], ArcadePlan.grommet(goal), "%s ends where the cord enters the second" % what)
			# Exactly its three parts, in order, with no doubled points.
			var out := CableRoute.cord(a)
			var inside := CableRoute.wiring(a, b)
			var into := CableRoute.cord(goal)
			into.reverse()
			var parts := out.duplicate()
			parts.append_array(inside.slice(1))
			parts.append_array(into.slice(1))
			eq(route, parts, "%s = first cord + wall wiring + second cord" % what)
			eq(route[out.size() - 1], ArcadePlan.socket(a), "%s: into the wall at the first machine's own socket" % what)
			eq(route[out.size() + inside.size() - 2], ArcadePlan.socket(goal),
					"%s: out of the wall at the second machine's own socket" % what)
			for i in range(1, route.size()):
				check(not route[i].is_equal_approx(route[i - 1]), "%s: no doubled point (%d)" % [what, i])
				if route[i].is_equal_approx(route[i - 1]):
					break
			# Between the sockets it is in the wall, not on a cable.
			for i in range(out.size() - 1, out.size() + inside.size() - 1):
				check(_on_wiring(route[i]), "%s: between the sockets it runs in the building's wiring" % what)
			# No other machine's cord or socket is on the way.
			for k in n:
				if k != a and k != goal:
					check(not route.has(ArcadePlan.socket(k)) and not route.has(ArcadePlan.grommet(k)),
							"%s does not go through machine %d" % [what, k + 1])
					eq(CableRoute.crossings(route, CableRoute.cord(k)), 0, "%s does not touch cord %d" % [what, k + 1])
			var back := CableRoute.between(goal, a)
			back.reverse()
			eq(back, route, "%s is the way back of the other direction" % what)
	for bad in [-1, n, 99]:
		eq(CableRoute.between(bad, 0).size(), 0, "no route from machine %d" % bad)
		eq(CableRoute.journey(bad, 0).size(), 0, "and no journey")
	eq(CableRoute.between(n - 1, -1), CableRoute.between(n - 1, ArcadePlan.HOME), "after the last machine: home")
	# The basement machine is reached through the floor.
	var down := CableRoute.wiring(n - 2, n - 1)
	check(down[0].y < ArcadePlan.TRUNK_Y and down[down.size() - 1].y > ArcadePlan.TRUNK_Y,
			"to the basement machine the wiring goes down through the slab")


func test_cable_route_journeys() -> void:
	for pair in _story_pairs():
		var from: int = pair[0]
		var to: int = pair[1]
		var goal := ArcadePlan.destination(to)
		var what := "%d -> %d" % [from, to]
		var trip := CableRoute.journey(from, to)
		var cable := CableRoute.between(from, to)
		eq(CableRoute.journey(from, to), trip, "%s: the same journey every time" % what)
		eq(trip[0], ArcadePlan.cpu(from), "%s starts in the first machine's CPU" % what)
		eq(trip[trip.size() - 1], ArcadePlan.cpu(goal), "%s ends in the second machine's CPU" % what)
		var inside := ArcadePlan.inner_wire(from).size()
		eq(trip[inside - 1], cable[0], "%s: out of the cabinet where its cord starts" % what)
		eq(trip[inside - 1 + cable.size() - 1], cable[cable.size() - 1], "%s: into the next where its cord ends" % what)
		eq(trip.size(), inside + cable.size() - 1 + ArcadePlan.inner_wire(goal).size() - 1,
				"%s: both cabinets and the way between, no doubled points" % what)
		check(trip.has(ArcadePlan.socket(from)) and trip.has(ArcadePlan.socket(goal)), "%s: by way of both sockets" % what)
		check(trip.find(ArcadePlan.socket(from)) < trip.find(ArcadePlan.socket(goal)), "%s: his own socket first" % what)
		var k_plug := CableRoute.share_at(trip, ArcadePlan.TRACE_UV.size() - 1)
		var k_cable := CableRoute.share_at(trip, inside - 1)
		check(k_plug > 0.0 and k_plug < k_cable and k_cable < 0.5, "%s: board, cabinet, then cord and wiring" % what)
		check(CableRoute.length(CableRoute.wiring(from, to)) > CableRoute.length(CableRoute.cord(from))
				+ CableRoute.length(CableRoute.cord(goal)), "%s: more of the way is in the wall than on the cords" % what)
	# Half way from machine 1 to machine 2 is between the two, in the wiring under the floor.
	var mid := CableRoute.point_at(CableRoute.journey(0, 1), 0.5)
	check(mid.x > ArcadePlan.grommet(0).x and mid.x < ArcadePlan.grommet(1).x, "half way lies between the machines")
	about(Vector2(0, mid.y), Vector2(0, ArcadePlan.TRUNK_Y), "under the floor, in the trunk")
	# The lightning.
	var strike := CableRoute.strike()
	var feed := CableRoute.feed()
	var home := ArcadePlan.HOME
	eq(CableRoute.strike(), strike, "the lightning takes the same way every time")
	eq(strike[0], ArcadePlan.ROD_TIP, "the strike starts at the tip of the rod")
	eq(strike[strike.size() - 1], ArcadePlan.cpu(home), "and ends in machine 1's CPU")
	eq(strike.slice(0, feed.size()), feed, "first along the wiring to machine 1's socket")
	var last := CableRoute.cord(home)
	last.reverse()
	eq(strike.slice(feed.size() - 1, feed.size() - 1 + last.size()), last, "then along machine 1's own cord")
	eq(strike[feed.size() - 1 + last.size() - 1], ArcadePlan.grommet(home), "into the cabinet")
	eq(strike.size(), feed.size() + last.size() - 1 + ArcadePlan.inner_wire(home).size() - 1, "and down to the board, no doubled points")
	check(CableRoute.length(strike) > ArcadePlan.HALL.size.x, "it is longer than the hall is wide")
	for j in range(1, Registry.count()):
		check(not strike.has(ArcadePlan.socket(j)) and not strike.has(ArcadePlan.grommet(j)),
				"the strike goes through no other machine (%d)" % (j + 1))
		eq(CableRoute.crossings(strike, CableRoute.cord(j)), 0, "and touches no other cord (%d)" % (j + 1))


func test_shot_camera() -> void:
	var screen := ShotCamera.SCREEN
	var full := Rect2(Vector2.ZERO, screen)
	eq(ShotCamera.fit(full, full), Vector3(640, 360, 1.0), "the whole world on the whole screen")
	var cam := ShotCamera.fit(Rect2(100, 100, 320, 180), full)
	eq(cam, Vector3(260, 190, 4.0), "a quarter-size rectangle: zoom 4, centred")
	cam = ShotCamera.fit(Rect2(100, 100, 320, 90), full)
	eq(cam.z, 4.0, "the wider side decides")
	cam = ShotCamera.fit(Rect2(100, 100, 32, 18), full, 8.0)
	eq(cam.z, 8.0, "the zoom is capped")
	check(Rect2(Vector2.ZERO, screen).encloses(ShotCamera.SAFE), "the safe area is on screen")
	check(ShotCamera.SAFE.end.y <= 628.0, "and stays above the caption strip")
	var target := Rect2(300, 200, 400, 300)
	cam = ShotCamera.fit(target)
	near(ShotCamera.to_screen(target.get_center(), cam), ShotCamera.SAFE.get_center(),
			"the target's middle lands in the middle of the safe area")
	var a := ShotCamera.to_screen(target.position, cam)
	var b := ShotCamera.to_screen(target.end, cam)
	check(ShotCamera.SAFE.grow(0.01).has_point(a) and ShotCamera.SAFE.grow(0.01).has_point(b),
			"the whole target is inside the safe area")
	check(absf((b.y - a.y) - ShotCamera.SAFE.size.y) < 0.01 or absf((b.x - a.x) - ShotCamera.SAFE.size.x) < 0.01,
			"and fills it one way")
	# World <-> screen.
	cam = Vector3(500, 300, 2.5)
	near(ShotCamera.to_screen(Vector2(500, 300), cam), screen * 0.5, "the camera's point is mid-screen")
	near(ShotCamera.to_screen(Vector2(510, 300), cam), screen * 0.5 + Vector2(25, 0), "zoom scales distances")
	for p in [Vector2(0, 0), Vector2(123, 456), Vector2(-50, 900)]:
		near(ShotCamera.to_world(ShotCamera.to_screen(p, cam), cam), p, "world -> screen -> world")
	near(ShotCamera.offset(cam) + Vector2(500, 300) * cam.z, screen * 0.5, "the canvas offset puts it there")
	var view := ShotCamera.view_rect(cam)
	near(view.get_center(), Vector2(500, 300), "the view is centred on the camera")
	near(view.size, screen / 2.5, "and shows less the closer it is")
	near(ShotCamera.to_screen(view.position, cam), Vector2.ZERO, "its corner is the screen's corner")
	# Moving between two cameras.
	var wide := Vector3(600, 350, 1.0)
	var close := Vector3(240, 410, 16.0)
	eq(ShotCamera.mix(wide, close, 0.0), wide, "mix 0 is the first camera")
	near(Vector2(ShotCamera.mix(wide, close, 1.0).x, ShotCamera.mix(wide, close, 1.0).y), Vector2(240, 410),
			"mix 1 aims where the second camera aims")
	near(Vector2(ShotCamera.mix(wide, close, 1.0).z, 0), Vector2(16.0, 0), "with its zoom")
	near(Vector2(ShotCamera.mix(wide, close, 0.5).z, 0), Vector2(4.0, 0), "half way the zoom is the geometric middle")
	eq(ShotCamera.mix(wide, close, -1.0), wide, "mix is clamped below")
	near(Vector2(ShotCamera.mix(wide, close, 2.0).z, 0), Vector2(16.0, 0), "and above")
	var last := wide.z
	for i in range(1, 11):
		var m := ShotCamera.mix(wide, close, i / 10.0)
		check(m.z > last, "the zoom grows all the way (%d)" % i)
		last = m.z
		# A push-in keeps its aim: the target never leaves the picture.
		check(ShotCamera.view_rect(m).has_point(Vector2(close.x, close.y)), "the aim stays in view (%d)" % i)
	eq(ShotCamera.mix(wide, Vector3(700, 300, 1.0), 0.5), Vector3(650, 325, 1.0), "same zoom: a straight pan")
	# Marks grow with the picture up to zoom 2, slower beyond.
	eq(ShotCamera.mark_scale(0.5), 1.0, "marks scale with the picture when far")
	eq(ShotCamera.mark_scale(2.0), 1.0, "up to zoom 2")
	check(ShotCamera.mark_scale(8.0) < 1.0, "close-ups shrink them")
	check(ShotCamera.mark_scale(8.0) * 8.0 > ShotCamera.mark_scale(4.0) * 4.0, "but they still grow on screen")


func test_cine_timing_beats() -> void:
	eq(CutsceneIntro.BEATS, CineTiming.INTRO_BEATS, "the intro plays the intro beats")
	eq(CutsceneEscape.BEATS, CineTiming.ESCAPE_BEATS, "the escape plays the escape beats")
	var ids := []
	for b in CineTiming.INTRO_BEATS:
		ids.append(b[0])
		check(float(b[1]) > 0.0, "intro beat %s has a length" % b[0])
	eq(ids, ["attract", "strike", "surge", "swap", "free", "catch"], "intro beats in story order")
	ids = []
	for b in CineTiming.ESCAPE_BEATS:
		ids.append(b[0])
		check(float(b[1]) > 0.0, "escape beat %s has a length" % b[0])
	eq(ids, ["bubble", "dive", "travel", "wake"], "escape beats in story order")
	eq(CineTiming.beat_length(CineTiming.INTRO_BEATS, "swap"), 6.0, "length of a beat")
	eq(CineTiming.beat_length(CineTiming.INTRO_BEATS, "nope"), 0.0, "no length for an unknown beat")
	var escape = Sequencer.new(CineTiming.ESCAPE_BEATS)
	check(escape.total() >= 12.0 and escape.total() <= 16.0, "a transition takes about 14 seconds")
	# Intro: the moments inside the beats lie inside them, in order.
	var surge := CineTiming.beat_length(CineTiming.INTRO_BEATS, "surge")
	check(CineTiming.BOLT_TIME > 0.0 and CineTiming.BOLT_TIME < CineTiming.beat_length(CineTiming.INTRO_BEATS, "strike"),
			"the bolt is over before the strike beat is")
	check(CineTiming.SURGE_RUN_START >= 0.0 and CineTiming.SURGE_RUN_START < CineTiming.SURGE_REVEAL,
			"the energy starts while the wall still fades")
	check(CineTiming.SURGE_REVEAL < CineTiming.SURGE_RUN_END, "we are inside long before it arrives")
	check(CineTiming.SURGE_RUN_END - CineTiming.SURGE_RUN_START >= 3.0, "the run along the cable takes its time")
	check(CineTiming.SURGE_PUSH <= CineTiming.SURGE_RUN_END and CineTiming.SURGE_RUN_END < surge,
			"it arrives while the camera pushes in, before the beat ends")
	var swap := CineTiming.beat_length(CineTiming.INTRO_BEATS, "swap")
	var order := [0.0, CineTiming.SWAP_SHOCK, CineTiming.SWAP_LEAVE, CineTiming.SWAP_CROSS,
			CineTiming.SWAP_ENTER, CineTiming.SWAP_DONE, CineTiming.SWAP_CAPTION, swap]
	for i in range(1, order.size()):
		check(order[i] > order[i - 1], "swap moment %d comes after moment %d" % [i, i - 1])
	check(CineTiming.SWAP_ENTER - CineTiming.SWAP_CROSS >= 1.0, "the crossing can be watched")
	check(CineTiming.FREE_RUN > 2.0 and CineTiming.FREE_RUN < CineTiming.beat_length(CineTiming.INTRO_BEATS, "free"),
			"Pac-Man runs after his lines, before the beat ends")
	# Escape.
	var dive := CineTiming.beat_length(CineTiming.ESCAPE_BEATS, "dive")
	var travel := CineTiming.beat_length(CineTiming.ESCAPE_BEATS, "travel")
	var wake := CineTiming.beat_length(CineTiming.ESCAPE_BEATS, "wake")
	check(CineTiming.DIVE_IN > 0.0 and CineTiming.DIVE_IN < CineTiming.DIVE_PULL and CineTiming.DIVE_PULL < dive,
			"into the board, to the plug, pull back: inside the dive beat")
	eq(CineTiming.FILL_AT, CineTiming.PAC_TIME + CineTiming.NEON_DELAY, "the piece comes back when Neon arrives")
	eq(CutsceneEscape.FILL_AT, CineTiming.FILL_AT, "the cutscene uses that moment")
	check(CineTiming.FILL_AT < travel, "inside the travel beat")
	check(CineTiming.PAC_TIME >= 3.0, "the run along the cable takes its time")
	check(CineTiming.CAPTION_AT < CineTiming.FILL_AT, "the caption is up before the piece is back")
	check(CineTiming.WAKE_HOLD > 0.0 and CineTiming.WAKE_HOLD < CineTiming.WAKE_PUSH and CineTiming.WAKE_PUSH < wake,
			"hold the wide shot, push in, then the name")
	check(wake - CineTiming.WAKE_PUSH >= 1.5, "the name stays long enough to read")


func test_cine_timing_progress() -> void:
	eq(CineTiming.ramp(1.0, 2.0, 4.0), 0.0, "ramp before")
	eq(CineTiming.ramp(3.0, 2.0, 4.0), 0.5, "ramp in the middle")
	eq(CineTiming.ramp(5.0, 2.0, 4.0), 1.0, "ramp after")
	eq(CineTiming.ramp(1.0, 2.0, 2.0), 0.0, "a ramp without length: before")
	eq(CineTiming.ramp(2.0, 2.0, 2.0), 1.0, "a ramp without length: after")
	eq(CineTiming.soft(0.0), 0.0, "soft starts at 0")
	eq(CineTiming.soft(0.5), 0.5, "is half way at the middle")
	eq(CineTiming.soft(1.0), 1.0, "ends at 1")
	eq(CineTiming.soft(-3.0), 0.0, "clamped below")
	eq(CineTiming.soft(3.0), 1.0, "clamped above")
	check(CineTiming.soft(0.25) < 0.25 and CineTiming.soft(0.75) > 0.75, "slow at both ends")
	# The lightning along its way.
	eq(CineTiming.surge_progress(0.0), 0.0, "the energy waits on the rod")
	eq(CineTiming.surge_progress(CineTiming.SURGE_RUN_START), 0.0, "until it starts")
	eq(CineTiming.surge_progress(CineTiming.SURGE_RUN_END), 1.0, "and is in the machine at the end of its run")
	eq(CineTiming.surge_progress(99.0), 1.0, "where it stays")
	var last := 0.0
	for i in range(1, 51):
		var k := CineTiming.surge_progress(CineTiming.SURGE_RUN_START
				+ (CineTiming.SURGE_RUN_END - CineTiming.SURGE_RUN_START) * i / 50.0)
		check(k > last, "the energy only runs forwards (%d)" % i)
		last = k
	# Pac-Man along his journey.
	var dive := CineTiming.beat_length(CineTiming.ESCAPE_BEATS, "dive")
	var k_plug := 0.1
	var k_cable := 0.25
	eq(CineTiming.escape_progress(0.0, k_plug, k_cable), 0.0, "not on his way while he is on the screen")
	eq(CineTiming.escape_progress(CineTiming.DIVE_IN, k_plug, k_cable), 0.0, "he starts in the CPU")
	near(Vector2(CineTiming.escape_progress(CineTiming.DIVE_PULL, k_plug, k_cable), 0), Vector2(k_plug, 0),
			"at the plug when the camera pulls back")
	near(Vector2(CineTiming.escape_progress(dive, k_plug, k_cable), 0), Vector2(k_cable, 0),
			"on top of the cabinet when the travel beat starts")
	eq(CineTiming.escape_progress(dive + CineTiming.PAC_TIME, k_plug, k_cable), 1.0, "in the target after his run")
	eq(CineTiming.escape_progress(99.0, k_plug, k_cable), 1.0, "where he stays")
	eq(CineTiming.escape_progress(-5.0, k_plug, k_cable), 0.0, "nowhere before the dive")
	last = 0.0
	var steps := 80
	for i in range(1, steps + 1):
		var t := CineTiming.DIVE_IN + (dive + CineTiming.PAC_TIME - CineTiming.DIVE_IN) * i / steps
		var k := CineTiming.escape_progress(t, k_plug, k_cable)
		check(k > last, "Pac-Man only runs forwards (%d)" % i)
		# Neon is behind him all the way.
		check(CineTiming.escape_progress(t - CineTiming.NEON_DELAY, k_plug, k_cable) < k, "Neon is behind (%d)" % i)
		last = k
	eq(CineTiming.escape_progress(dive + CineTiming.FILL_AT - CineTiming.NEON_DELAY, k_plug, k_cable), 1.0,
			"Neon arrives exactly when the piece comes back")
	check(CineTiming.escape_progress(dive + CineTiming.FILL_AT - CineTiming.NEON_DELAY - 0.2, k_plug, k_cable) < 1.0,
			"and not before")


func test_cine_timing_swap_copies() -> void:
	var pac := Vector2(430, 385)
	var neon := Vector2(850, 385)
	var bow := 80.0
	var before: Dictionary = CineTiming.swap_copy(CineTiming.SWAP_LEAVE, pac, neon, bow)
	eq(before["pos"], pac, "a copy starts in its own body")
	eq(before["alpha"], 0.0, "unseen")
	eq(before["size"], 1.0, "as large as the body")
	eq(CineTiming.swap_copy(0.0, pac, neon, bow)["alpha"], 0.0, "no copy before it leaves")
	var after: Dictionary = CineTiming.swap_copy(CineTiming.SWAP_DONE, pac, neon, bow)
	eq(after["pos"], neon, "it ends in the other body")
	eq(after["alpha"], 0.0, "gone into it")
	eq(after["size"], 1.0, "as large as that body")
	eq(CineTiming.swap_copy(99.0, pac, neon, bow)["pos"], neon, "and stays there")
	# Leaving: straight up out of its body, appearing.
	var rising: Dictionary = CineTiming.swap_copy((CineTiming.SWAP_LEAVE + CineTiming.SWAP_CROSS) * 0.5, pac, neon, bow)
	eq(rising["pos"].x, pac.x, "it rises straight up")
	check(rising["pos"].y < pac.y and rising["pos"].y > pac.y - CineTiming.SWAP_RISE, "part of the way")
	eq(rising["alpha"], 1.0, "fully there once it is out")
	# Crossing: the two copies pass each other, one above, one below.
	var meet := (CineTiming.SWAP_CROSS + CineTiming.SWAP_ENTER) * 0.5
	var p: Dictionary = CineTiming.swap_copy(meet, pac, neon, bow)
	var n: Dictionary = CineTiming.swap_copy(meet, neon, pac, -bow)
	near(Vector2(p["pos"].x, 0), Vector2((pac.x + neon.x) * 0.5, 0), "Pac-Man's copy is half way across")
	near(Vector2(n["pos"].x, 0), Vector2((pac.x + neon.x) * 0.5, 0), "so is Neon's")
	near(Vector2(n["pos"].y - p["pos"].y, 0), Vector2(2.0 * bow, 0), "they pass one above the other")
	eq(p["alpha"], 1.0, "both in full view")
	eq(p["size"], CineTiming.SWAP_SIZE, "a little smaller than the bodies")
	check(p["pos"].y - BODY_TOP_MARGIN > 0.0, "and on screen")
	# All the way: Pac-Man's copy only moves right, Neon's only left; neither jumps.
	var last_p := pac
	var last_n := neon
	var steps := 120
	for i in range(1, steps + 1):
		var s := CineTiming.SWAP_LEAVE + (CineTiming.SWAP_DONE - CineTiming.SWAP_LEAVE) * i / steps
		var cp: Dictionary = CineTiming.swap_copy(s, pac, neon, bow)
		var cn: Dictionary = CineTiming.swap_copy(s, neon, pac, -bow)
		check(cp["pos"].x >= last_p.x - 0.001, "Pac-Man's copy never turns back (%d)" % i)
		check(cn["pos"].x <= last_n.x + 0.001, "Neon's copy never turns back (%d)" % i)
		check(cp["pos"].distance_to(last_p) < 14.0 and cn["pos"].distance_to(last_n) < 14.0, "no jumps (%d)" % i)
		check(cp["size"] >= CineTiming.SWAP_SIZE - 0.001 and cp["size"] <= 1.001, "size in range (%d)" % i)
		check(cp["alpha"] >= 0.0 and cp["alpha"] <= 1.0, "alpha in range (%d)" % i)
		last_p = cp["pos"]
		last_n = cn["pos"]
	near(last_p, neon, "Pac-Man's copy arrives in Neon's body")
	near(last_n, pac, "Neon's copy arrives in Pac-Man's body")
	# The intro uses these bodies.
	eq(CutsceneIntro.PAC_HOME, pac, "Pac-Man's place in the intro")
	eq(CutsceneIntro.NEON_HOME, neon, "Neon's place in the intro")
	eq(CutsceneIntro.COPY_BOW, bow, "how far the copies swing apart")
	check(2.0 * CutsceneIntro.COPY_BOW >= 2.0 * CutsceneIntro.BODY_R * CineTiming.SWAP_SIZE,
			"far enough that the copies do not cover each other when they pass")


## The highest a crossing copy's top edge may be: the screen's upper edge in
## the intro's zoomed view.
const BODY_TOP_MARGIN := 100.0 * 0.75 + 120.0


func test_app_transition_option() -> void:
	eq(App.transition_arg(PackedStringArray()), -1, "no transition demo by default")
	eq(App.transition_arg(PackedStringArray(["--flow-demo"])), -1, "other flags do not start one")
	eq(App.transition_arg(PackedStringArray(["--transition-demo"])), 0, "without a number: machine 1")
	eq(App.transition_arg(PackedStringArray(["--transition-demo=3"])), 2, "machine 3 -> 4")
	eq(App.transition_arg(PackedStringArray(["--transition-demo=7"])), Registry.STORY_COUNT - 1,
			"past the story: clamped to its last machine")
	eq(App.transition_arg(PackedStringArray(["--transition-demo=0"])), 0, "clamped below")
	eq(App.transition_arg(PackedStringArray(["--transition-demo=99"])), Registry.STORY_COUNT - 1,
			"clamped above")
	eq(App.transition_arg(PackedStringArray(["--transition-demo=x"])), 0, "nonsense is machine 1")
	var o: Dictionary = App.options(PackedStringArray())
	check(not o["transition_demo"], "off by default")
	eq(o["transition_from"], -1, "no machine named")
	o = App.options(PackedStringArray(["--transition-demo=3"]))
	check(o["transition_demo"], "--transition-demo is on")
	eq(o["transition_from"], 2, "from machine 3")
	check(o["demo_save"], "it uses the demo save")
	check(not o["hall_mode"] and not o["maze_only"], "it runs the normal flow")
	check(not o["debug_placeholders"], "without placeholders unless asked")
	o = App.options(PackedStringArray(["--transition-demo=3", "--debug-placeholders"]))
	check(o["transition_demo"] and o["debug_placeholders"], "placeholders can be added")
	o = App.options(PackedStringArray(["--transition-demo=2", "--flow-demo", "--escape-demo", "--intro-demo",
			"--hall-mode"]))
	check(o["transition_demo"] and not o["flow_demo"] and not o["escape_demo"] and not o["intro_demo"],
			"it wins over the other flow demos")
	check(not o["hall_mode"], "and stays out of the hall")
	for flag in ["--demo", "--hall-demo", "--progress-demo"]:
		o = App.options(PackedStringArray([flag, "--transition-demo=2"]))
		check(not o["transition_demo"], "%s wins over the transition demo" % flag)
		eq(o["transition_from"], -1, "%s: no machine named" % flag)


func test_cutscene_intro_route() -> void:
	var c = Node2D.new()
	c.set_script(CutsceneIntro)
	c.setup(ThemeDB.fallback_font)
	eq(c.strike_route, CableRoute.strike(), "the intro follows the lightning's way")
	eq(c.strike_route[0], ArcadePlan.ROD_TIP, "from the rod on the roof")
	eq(c.strike_route[c.strike_route.size() - 1], ArcadePlan.cpu(ArcadePlan.HOME), "into the Pac-Man machine")
	check(c.strike_route.has(ArcadePlan.socket(ArcadePlan.HOME)), "through its own wall socket")
	eq(Registry.entry(ArcadePlan.HOME)["id"], "pacman", "which is machine 1")
	check(c.view != null, "the arcade is there to be drawn")
	eq(c.view.attract_cabinet, ArcadePlan.HOME, "the Pac-Man machine runs its attract mode")
	eq(c.view.power[ArcadePlan.HOME], 1.0, "it is the one machine that is on")
	for i in range(1, Registry.count()):
		check(c.view.power[i] < 0.1, "machine %d is off for the night" % (i + 1))
	# Outside first: the whole building and the rod are in the picture when the bolt comes.
	var street := ShotCamera.view_rect(CutsceneIntro.CAM_STREET)
	check(street.encloses(ArcadePlan.BUILDING), "the street shot shows the whole building")
	check(street.has_point(ArcadePlan.ROD_TIP), "and the tip of the rod")
	check(street.position.y < ArcadePlan.ROD_TIP.y - 100.0, "with sky above it for the bolt")
	check(ShotCamera.view_rect(CutsceneIntro.CAM_SKY).position.y < street.position.y, "the camera comes down from the sky")
	# Inside: the camera keeps the energy in the picture all along its way.
	for i in 41:
		var k := i / 40.0
		var cam: Vector3 = c._follow_cam(k)
		check(ShotCamera.view_rect(cam).grow(-20.0).has_point(CableRoute.point_at(c.strike_route, k)),
				"the camera has the energy in view at %d%%" % int(k * 100.0))
		check(absf(cam.z - CutsceneIntro.FOLLOW_ZOOM) < 0.001, "at its following distance (%d)" % i)
	# At the end it is on the machine's screen.
	check(c.cam_screen.z > 8.0, "the last shot is close on the screen")
	check(ArcadePlan.screen_rect(ArcadePlan.HOME).has_point(Vector2(c.cam_screen.x, c.cam_screen.y)),
			"the Pac-Man machine's screen")
	# The order of the shots.
	var order := []
	var ends := [0]
	c.finished.connect(func() -> void: ends[0] += 1)
	var steps := 0
	while not c.done and steps < 1000:
		c._process(0.05)
		steps += 1
		var beat: String = c.seq.current()
		if beat != "" and (order.is_empty() or order[order.size() - 1] != beat):
			order.append(beat)
	eq(order, ["attract", "strike", "surge", "swap", "free", "catch"], "outside, strike, inside, swap, free, catch")
	eq(ends[0], 1, "finished once")
	c.free()


func test_cutscene_escape_pairs() -> void:
	for pair in _story_pairs():
		var from: int = pair[0]
		var to: int = pair[1]
		var what := "%d -> %d" % [from, to]
		var c = Node2D.new()
		c.set_script(CutsceneEscape)
		c.setup(ThemeDB.fallback_font, from, from, to, true)
		var goal: int = ArcadePlan.destination(to)
		eq(c.target, goal, "%s ends in the right cabinet" % what)
		eq(c.path, CableRoute.journey(from, to), "%s follows the journey of its pair" % what)
		eq(c.cable, CableRoute.between(from, to), "%s: its cable" % what)
		eq(c.path[0], ArcadePlan.cpu(from), "%s starts in the beaten machine" % what)
		eq(c.path[c.path.size() - 1], ArcadePlan.cpu(goal), "%s ends in the target machine" % what)
		eq(c._along(0.0), c.path[0], "%s: the route starts at its first point" % what)
		eq(c._along(1.0), c.path[c.path.size() - 1], "%s: and ends at its last" % what)
		about(c._along(0.37), CableRoute.point_at(c.path, 0.37), "%s: a point on the way" % what)
		eq(c._subpath(0.0).size(), 1, "%s: nothing lit at the start" % what)
		eq(c._subpath(1.0), c.path, "%s: everything lit at the end" % what)
		eq(c.boards.size(), 2, "%s: two circuit boards" % what)
		eq(c.boards[0]["index"], from, "%s: the board he dives into" % what)
		eq(c.boards[1]["index"], goal, "%s: the board he comes out on" % what)
		eq(c.boards[0]["rect"], ArcadePlan.board_rect(from), "%s: where the first board is" % what)
		check(c.k_plug > 0.0 and c.k_plug < c.k_cable and c.k_cable < 0.5, "%s: board, cabinet, cable" % what)
		about(c._along(c.k_plug), ArcadePlan.board_plug(from), "%s: k_plug is the board's plug" % what)
		about(c._along(c.k_cable), ArcadePlan.grommet(from), "%s: k_cable is where the cord leaves the cabinet" % what)
		eq(c.view.xray, [from, goal], "%s: both machines are shown see-through" % what)
		# The wide shot: both machines and the whole cable, clear of meter and caption.
		var seen := ShotCamera.view_rect(c.cam_wide)
		check(seen.encloses(ArcadePlan.cabinet_rect(from)), "%s: the wide shot shows the machine he leaves" % what)
		check(seen.encloses(ArcadePlan.cabinet_rect(goal)), "%s: and the machine he flees to" % what)
		check(seen.encloses(CableRoute.bounds(c.cable)), "%s: and the whole cable between them" % what)
		for rect in [ArcadePlan.cabinet_rect(from), ArcadePlan.cabinet_rect(goal), CableRoute.bounds(c.cable)]:
			var a := ShotCamera.to_screen(rect.position, c.cam_wide)
			var b := ShotCamera.to_screen(rect.end, c.cam_wide)
			check(ShotCamera.SAFE.grow(0.5).encloses(Rect2(a, b - a)), "%s: all of it inside the safe area" % what)
		check(c.cam_wide.z <= CutsceneEscape.WIDE_MAX_ZOOM, "%s: the wide shot is wide" % what)
		check(c.focus.encloses(ArcadePlan.cabinet_rect(from)) and c.focus.encloses(ArcadePlan.cabinet_rect(goal)),
				"%s: both machines are in the lit part of the picture" % what)
		# The close shots at both ends.
		check(ShotCamera.view_rect(c.cam_board).encloses(ArcadePlan.board_rect(from)),
				"%s: the first close shot shows the whole board" % what)
		check(c.cam_board.z > c.cam_wide.z * 4.0, "%s: from close up" % what)
		check(ArcadePlan.screen_rect(goal).has_point(Vector2(c.cam_screen.x, c.cam_screen.y)),
				"%s: the last shot is on the target's screen" % what)
		# Which machines are on, before and after.
		c._set_power(0.0, 0.0)
		check(c.view.power[from] > 0.4, "%s: the beaten machine is still on at first" % what)
		check(c.view.power[goal] < 0.1, "%s: the target is dark" % what)
		var end_time: float = c.seq.total() - c.seq.start_of("dive")
		c._set_power(end_time, 1.0)
		eq(c.view.power[goal], 1.0, "%s: the target is on at the end" % what)
		check(c.view.power[from] < 0.3, "%s: the beaten machine has died down" % what)
		for i in Registry.count():
			if i != from and i != goal:
				check(c.view.power[i] < 0.3, "%s: machine %d is not lit up" % [what, i + 1])
		if to < 0:
			eq(c.view.colors[goal], CutsceneEscape.Art.CYAN, "%s: home wakes in Neon's colour" % what)
		else:
			eq(c.view.colors[goal], Registry.entry(goal)["color"], "%s: the target wakes in its own colour" % what)
		c.free()
	eq(CutsceneEscape.TAG % 3, "MACHINE 3", "the name tag")
	eq(CutsceneEscape.END_TEXT, "THE END", "the last screen")



# ---------------------------------------------------------------- machine 2: Mario

func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.01


func test_platform_level_data() -> void:
	var levels = PlatformLevel.all_levels()
	eq(levels.size(), 2, "the machine has exactly two levels")
	var street = levels[0]
	var castle = levels[1]
	eq(street.level_name, "STREET", "the normal level comes first")
	eq(castle.level_name, "CASTLE", "Bowser's castle is the second level")
	eq([street.width, street.height], [96, 17], "the street level has a fixed size")
	eq([castle.width, castle.height], [80, 17], "the castle has a fixed size")
	# The layouts are data: parsing the same rows gives the same tiles.
	var again = PlatformLevel.all_levels()
	eq(again[0].tiles, street.tiles, "the street level is deterministic")
	eq(again[1].tiles, castle.tiles, "the castle is deterministic")
	# Spawn and goal.
	eq(street.spawn, Vector2i(2, 14), "Neon spawns at the left edge of the street")
	eq(castle.spawn, Vector2i(2, 14), "and at the left edge of the castle")
	check(street.solid_at(street.spawn.x, street.spawn.y + 1), "the street spawn stands on ground")
	check(castle.solid_at(castle.spawn.x, castle.spawn.y + 1), "the castle spawn stands on ground")
	eq(street.goal, Vector2i(92, 14), "the street goal is at the far right")
	eq(castle.goal, Vector2i(76, 14), "the castle goal is at the far right")
	eq(street.goal_rect(), Rect2(92 * PlatformLevel.TILE, 0.0, PlatformLevel.TILE,
			17 * PlatformLevel.TILE), "the goal column spans the level")
	# Enemies: at least one per level, each standing on something solid.
	check(street.enemy_spawns.size() >= 1, "the street has enemies")
	check(castle.enemy_spawns.size() >= 1, "the castle has enemies")
	for l in [street, castle]:
		for t in l.enemy_spawns:
			check(not l.solid_at(t.x, t.y), "enemy tile %s is free" % str(t))
			check(l.solid_at(t.x, t.y + 1), "the enemy on %s stands on ground" % str(t))
	# Tile kinds.
	check(street.one_way_at(44, 13) and not street.solid_at(44, 13),
			"one-way platforms are not solid from the side")
	check(street.solid_at(0, 15), "the floor is solid")
	check(not street.solid_at(24, 15), "there is a pit in the street floor")
	check(street.solid_at(-1, 15) and street.solid_at(street.width, 15),
			"the level edges are walls")
	check(not street.solid_at(0, -1), "above the level is open sky")


func test_machine_2_scene() -> void:
	var m = load(Registry.scene_for(1)).instantiate()
	check(m.has_signal("won") and m.has_signal("lost") and m.has_signal("quit_to_arcade"),
			"machine 2 follows the machine interface")
	check(m.has_method("start"), "machine 2 can be started with a context")
	var got := {"won": 0, "lost": 0, "quit": 0}
	m.won.connect(func() -> void: got["won"] += 1)
	m.lost.connect(func() -> void: got["lost"] += 1)
	m.quit_to_arcade.connect(func() -> void: got["quit"] += 1)
	# Demo mode plays itself through both levels and wins exactly once.
	m.start(Registry.context(1, true))
	check(m.run != null, "starting builds a run")
	eq(m.run.level_index, 0, "the demo starts on the normal level")
	var seen := {}
	for i in 400:
		if got["won"] > 0:
			break
		m._process(0.5)
		seen[m.run.level_index] = true
	eq(got["won"], 1, "the demo wins by itself")
	eq(got["lost"] + got["quit"], 0, "and nothing else")
	check(seen.has(0) and seen.has(1), "the demo passes through both levels")
	for i in 20:
		m._process(0.5)
	eq(got["won"], 1, "still exactly one win after the machine is done")
	# A lost run signals lost; quitting signals quit_to_arcade.
	var q = load(Registry.scene_for(1)).instantiate()
	var qg := {"lost": 0, "quit": 0}
	q.lost.connect(func() -> void: qg["lost"] += 1)
	q.quit_to_arcade.connect(func() -> void: qg["quit"] += 1)
	q.start(Registry.context(1, false))
	eq(q.run.level_index, 0, "a normal start begins the first level too")
	q.run.outcome = PlatformRun.Outcome.LOST
	q._process(0.5)
	eq(qg["lost"], 1, "a lost run signals lost once")
	q._finish(q.quit_to_arcade)
	eq(qg["quit"], 0, "the machine only ever emits one signal")
	m.free()
	q.free()


func test_platform_physics_movement() -> void:
	var run = _quiet_run()
	eq(run.outcome, PlatformRun.Outcome.PLAYING, "a fresh run is being played")
	eq(run.lives, PlatformRun.LIVES, "Neon starts with all his lives")
	eq(run.level_index, 0, "the normal level comes first")
	var spawn = run.level().stand_pos(run.level().spawn.x, run.level().spawn.y,
			PlatformRun.PLAYER_SIZE)
	eq(run.player["pos"], spawn, "Neon starts on his spawn tile")
	check(run.player["on_ground"], "and stands on the ground")
	# Right, left: instant, predictable speed.
	run.step(0.5, {"right": true})
	check(_near(run.player["pos"].x, spawn.x + PlatformRun.MOVE_SPEED * 0.5),
			"holding right moves at a constant speed")
	run.step(0.5, {"left": true})
	check(_near(run.player["pos"].x, spawn.x), "holding left comes back")
	# Standing still: gravity holds him on the floor.
	for i in 10:
		run.step(0.05)
	check(_near(run.player["pos"].y, spawn.y), "gravity keeps a standing Neon on the ground")
	check(run.player["on_ground"], "and he stays grounded")
	eq(run.outcome, PlatformRun.Outcome.PLAYING, "standing about is not a win or a loss")
	# Same inputs, same steps, always.
	var other = _quiet_run()
	for i in 40:
		run.step(1.0 / 60.0, {"right": true, "jump": i % 7 == 0})
		other.step(1.0 / 60.0, {"right": true, "jump": i % 7 == 0})
	eq(run.player["pos"], other.player["pos"], "the same inputs give the same place")


func test_platform_jump_and_gravity() -> void:
	var run = _quiet_run()
	var events = run.step(0.1, {"jump": true})
	check(events.has("jumped"), "a press on the ground jumps")
	eq(run.player["vel"].y, PlatformRun.JUMP_VELOCITY, "a jump leaves at exactly the jump speed")
	check(not run.player["on_ground"], "and lifts Neon off the ground")
	# Holding the button does not jump again without landing.
	var landed := false
	for i in 200:
		events = run.step(1.0 / 60.0, {"jump": true})
		if run.player["on_ground"]:
			landed = true
			break
	check(landed, "Neon comes back down")
	eq(events.has("jumped"), false, "holding jump through the landing does not re-jump")
	run.step(1.0 / 60.0) # release
	events = run.step(1.0 / 60.0, {"jump": true})
	check(events.has("jumped"), "a fresh press jumps again")
	# The jump clears just over four tiles of height and falls no faster than the cap.
	run = _quiet_run()
	var top: float = run.player["pos"].y
	for i in 200:
		run.step(1.0 / 60.0, {"jump": true})
		top = minf(top, run.player["pos"].y)
		if run.player["on_ground"] and i > 5:
			break
	var rise: float = _quiet_run().player["pos"].y - top
	check(rise > 4 * PlatformLevel.TILE, "a jump clears four tiles")
	check(rise < 6 * PlatformLevel.TILE, "but not six")
	# Free fall over a pit: the cap shows up before any floor can stop him.
	run.player["pos"] = Vector2(24 * PlatformLevel.TILE + 5.0, 300.0)
	run.player["vel"].y = 5000.0
	run.step(0.1)
	eq(run.player["vel"].y, PlatformRun.MAX_FALL, "falling is capped at the terminal speed")


func test_platform_collision() -> void:
	var run = _quiet_run()
	# Walking into a pipe stops flush against it.
	for i in 20:
		run.step(0.5, {"right": true})
	var pipe_x := 18 * PlatformLevel.TILE - PlatformRun.PLAYER_SIZE.x
	check(_near(run.player["pos"].x, pipe_x), "a pipe stops Neon flush against it")
	eq(run.player["vel"].x, 0.0, "and his walk stops dead")
	# The level's left edge is a wall too.
	run = _quiet_run()
	for i in 10:
		run.step(0.5, {"left": true})
	check(_near(run.player["pos"].x, 0.0), "the left edge of the level is a wall")
	# Head bump on a brick.
	var brick_y := 13 * PlatformLevel.TILE
	run.player["pos"] = Vector2(29 * PlatformLevel.TILE + 5.0, run.level().stand_pos(0, 14,
			PlatformRun.PLAYER_SIZE).y)
	var events = run.step(0.1, {"jump": true})
	check(events.has("bumped"), "jumping under a brick bumps the head")
	eq(run.player["vel"].y, 0.0, "the bump kills the rise")
	check(_near(run.player["pos"].y, brick_y), "and stops flush under the brick")
	# One-way platform: catches a fall from above, lets a jump through below.
	var plat := Vector2i(44, 13)
	run.player["pos"] = run.level().stand_pos(plat.x + 1, plat.y - 2, PlatformRun.PLAYER_SIZE) \
			+ Vector2(0.0, -8.0)
	run.player["vel"] = Vector2.ZERO
	for i in 30:
		run.step(0.05)
		if run.player["on_ground"]:
			break
	check(run.player["on_ground"], "a one-way platform catches a fall")
	check(_near(run.player["pos"].y + PlatformRun.PLAYER_SIZE.y, plat.y * PlatformLevel.TILE),
			"Neon lands on top of the platform")
	run.player["vel"] = Vector2(0.0, PlatformRun.JUMP_VELOCITY)
	for i in 10:
		run.step(0.05)
	check(run.player["pos"].y + PlatformRun.PLAYER_SIZE.y < plat.y * PlatformLevel.TILE - 8.0,
			"jumping up through it passes straight through")


func test_platform_enemy_interaction() -> void:
	var run = _quiet_run()
	eq(run.enemies.size(), run.level().enemy_spawns.size(), "every enemy spawn is an enemy")
	check(run.enemies.size() >= 1, "the level has at least one basic enemy")
	for e in run.enemies:
		check(e["alive"], "they all start alive")
	# A walker patrols its beat and never walks off the edge into a pit.
	var walker = run.enemies[1] # spawned on the floor, with a pipe and a pit nearby
	var flips := 0
	var last_dir: int = walker["dir"]
	for i in 300:
		run.step(0.05)
		if walker["dir"] != last_dir:
			flips += 1
			last_dir = walker["dir"]
	check(walker["alive"], "the enemy walks about unharmed")
	check(flips >= 2, "it turns at walls and at edges")
	check(_near(walker["pos"].y, run.level().stand_pos(0, 14, PlatformRun.ENEMY_SIZE).y),
			"and never falls off its beat")
	# Stomping from above squashes it and bounces Neon back up.
	var victim = run.enemies[2]
	run.player["pos"] = Vector2(victim["pos"].x + 2.0, victim["pos"].y - PlatformRun.PLAYER_SIZE.y - 4.0)
	run.player["vel"] = Vector2(0.0, 100.0) # falling
	var events = run.step(0.05)
	check(events.has("stomped"), "landing on an enemy squashes it")
	eq(victim["alive"], false, "the enemy is gone")
	eq(run.player["vel"].y, PlatformRun.STOMP_BOUNCE, "and Neon bounces off the body")
	eq(run.lives, PlatformRun.LIVES, "a stomp costs nothing")
	# A side hit costs a life and restarts the level.
	var side = run.enemies[3]
	run.player["pos"] = Vector2(side["pos"].x - 10.0, run.level().stand_pos(0, 14,
			PlatformRun.PLAYER_SIZE).y)
	run.player["vel"] = Vector2.ZERO
	events = run.step(0.05)
	check(events.has("hit"), "touching an enemy from the side hurts")
	check(events.has("respawn"), "Neon respawns")
	eq(run.lives, PlatformRun.LIVES - 1, "a life is gone")
	var spawn = run.level().stand_pos(run.level().spawn.x, run.level().spawn.y,
			PlatformRun.PLAYER_SIZE)
	eq(run.player["pos"], spawn, "back at the spawn")
	check(side["alive"], "the level's enemies are back too")
	# Three hits lose the machine.
	for n in 2:
		side = run.enemies[3]
		run.player["pos"] = Vector2(side["pos"].x - 10.0, spawn.y)
		run.player["vel"] = Vector2.ZERO
		events = run.step(0.05)
	check(events.has("lost"), "the last life loses the machine")
	eq(run.outcome, PlatformRun.Outcome.LOST, "the run is lost")
	# Falling into a pit kills as well.
	run = _quiet_run()
	run.player["pos"] = Vector2(24 * PlatformLevel.TILE + 5.0, 450.0) # over the first pit
	events = []
	for i in 100:
		events.append_array(run.step(0.05))
		if events.has("fell"):
			break
	check(events.has("fell"), "falling out of the level is death")
	eq(run.lives, PlatformRun.LIVES - 1, "and costs a life")


func test_platform_progression() -> void:
	var run = _quiet_run()
	# Reaching the goal of the first level moves to the second without winning.
	run.player["pos"] = Vector2(92 * PlatformLevel.TILE + 5.0, 450.0) # in the goal column
	var events = run.step(0.05)
	eq(events, ["level_up"], "the street goal leads to the castle")
	check(not events.has("won"), "no win between the levels")
	eq(run.level_index, 1, "Neon is in Bowser's castle now")
	eq(run.level().level_name, "CASTLE", "the second level is the castle")
	var spawn = run.level().stand_pos(run.level().spawn.x, run.level().spawn.y,
			PlatformRun.PLAYER_SIZE)
	eq(run.player["pos"], spawn, "the castle starts at its own spawn")
	eq(run.enemies.size(), run.level().enemy_spawns.size(), "with the castle's enemies")
	eq(run.outcome, PlatformRun.Outcome.PLAYING, "and the machine is not won yet")
	# The castle goal does not win while its boss still stands - not even under
	# a star's shield; catching the boss is what wins (see the 4c tests below).
	run.star_time = PlatformRun.STAR_TIME
	run.player["pos"] = Vector2(76 * PlatformLevel.TILE + 5.0, 450.0)
	events = run.step(0.05)
	eq(events, ["boss_fight"], "the live boss bars the goal instead of winning")
	eq(run.outcome, PlatformRun.Outcome.PLAYING, "the machine is not won yet")
	# Catching the boss wins - once, through the run's own collision path.
	while run.boss["alive"]:
		run.boss["phase"] = "vulnerable"
		run.boss["timer"] = 0.0
		run.projectiles.append({"pos": run.boss_rect().get_center(), "vel": Vector2.ZERO,
				"size": PlatformRun.FIRE_SIZE})
		events = run.step(0.05)
	check(events.has("boss_down"), "the boss falls")
	eq(events, ["boss_hit", "boss_down", "won"], "and the machine is won")
	eq(run.outcome, PlatformRun.Outcome.WON, "the run is won")
	eq(run.step(0.05), [], "a finished run does nothing more")
	# The demo shortcut follows the same order: level up first, one win at the end.
	run = _quiet_run()
	eq(run.debug_advance(), ["level_up"], "the demo clears the street without winning")
	eq(run.level_index, 1, "into the castle")
	eq(run.debug_advance(), ["won"], "and wins on the last level")
	eq(run.debug_advance(), [], "nothing after the win")
	eq(run.outcome, PlatformRun.Outcome.WON, "the demo run is won")


# ------------------------------------------------- machine 2: the pixel art (4b)

## The art is drawn over the levels of stage 4a exactly as they were: the rows
## are pinned here, and every tile's picture has to match the tile's kind.
func test_platform_art_layout() -> void:
	eq("\n".join(PlatformLevel.NORMAL_ROWS).md5_text(), "189e4c53bbbb4c8e8ceac77845f75754",
			"the street's rows are the rows of stage 4a")
	eq("\n".join(PlatformLevel.CASTLE_ROWS).md5_text(), "576ecf7ad9bdeee06a9d26b5ef85392e",
			"the castle's rows are the rows of stage 4a")
	var street = PlatformLevel.normal()
	var castle = PlatformLevel.castle()
	eq([street.width, street.height, castle.width, castle.height], [96, 17, 80, 17],
			"both levels keep their size")
	eq(street.enemy_spawns, [Vector2i(58, 9), Vector2i(21, 14), Vector2i(33, 14), Vector2i(49, 14),
			Vector2i(62, 14), Vector2i(74, 14)] as Array[Vector2i], "the street's walkers start where they did")
	eq(castle.enemy_spawns, [Vector2i(15, 14), Vector2i(31, 14), Vector2i(47, 14), Vector2i(60, 14),
			Vector2i(68, 14)] as Array[Vector2i], "the castle's walkers start where they did")
	var kinds := {"#": "_ground_", "B": "_metal", "P": "conduit_", "-": "_plank_"}
	for level in [street, castle]:
		var theme: String = PlatformArt.theme_of(level)
		var lay: Dictionary = PlatformArt.layout(level)
		eq(lay["keys"].size(), level.width * level.height, "%s: one picture slot per tile" % theme)
		var wrong := 0
		for y in level.height:
			for x in level.width:
				var key: String = lay["keys"][y * level.width + x]
				var g: String = PlatformArt.glyph(level, x, y)
				var want: int = PlatformLevel.SOLID if g in ["#", "B", "P"] else (
						PlatformLevel.PLATFORM if g == "-" else PlatformLevel.EMPTY)
				if level.at(x, y) != want or (key == "") != (want == PlatformLevel.EMPTY):
					wrong += 1
				elif key != "" and not key.contains(kinds[g]):
					wrong += 1
				elif g in ["#", "B", "-"] and not key.begins_with(theme):
					wrong += 1
		eq(wrong, 0, "%s: every tile is drawn as its own kind, empty tiles stay empty" % theme)
		# Pits are exactly the floor's gaps.
		var gaps := {}
		for pit in lay["pits"]:
			eq(pit["top"], level.height - 2, "%s: a pit opens at the top of the floor" % theme)
			for x in range(pit["x0"], pit["x1"] + 1):
				gaps[x] = true
		var same := true
		for x in level.width:
			same = same and gaps.has(x) == (not level.solid_at(x, level.height - 1))
		check(same, "%s: the pits are the gaps of the floor" % theme)
	eq(PlatformArt.theme_of(street), "street", "the first level is drawn as the street")
	eq(PlatformArt.theme_of(castle), "castle", "the second as the castle")
	eq(PlatformArt.layout(street)["pits"].size(), 3, "the street has its three pits")
	eq(PlatformArt.layout(castle)["pits"].size(), 4, "the castle its four")
	var lay: Dictionary = PlatformArt.layout(street)
	eq(lay["keys"][15 * 96 + 23], "street_ground_top_r_0", "grass ends in an edge at a pit")
	eq(lay["keys"][16 * 96 + 26], "street_ground_fill_l_0", "and the earth below it too")
	eq([lay["keys"][13 * 96 + 18], lay["keys"][13 * 96 + 19], lay["keys"][14 * 96 + 18]],
			["conduit_top_l", "conduit_top_r", "conduit_l"], "a conduit stack is two tiles wide")
	eq(lay["keys"][8 * 96 + 63], "street_plank_l", "a plank run starts with its left end")
	eq(lay["cables"].size(), 2, "cable ends stand on both conduit stacks")
	eq(PlatformArt.layout(castle)["cables"].size(), 0, "the castle has no conduits")


func _has_colour(img: Image, c: Color) -> bool:
	var code: int = PlatformArt._code(c)
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).to_rgba32() == code:
				return true
	return false


func test_platform_art_pictures() -> void:
	var art = PlatformArt.new()
	eq(art.textures.keys(), art.images.keys(), "every picture has its texture")
	# Every tile of both levels has a picture, one tile large.
	for level in PlatformLevel.all_levels():
		var lay: Dictionary = PlatformArt.layout(level)
		var missing := 0
		for key in lay["keys"]:
			if key != "" and (not art.images.has(key) or art.images[key].get_size() != Vector2i(16, 16)):
				missing += 1
		eq(missing, 0, "%s: a 16x16 picture for every tile" % level.level_name)
		for c in lay["cables"]:
			check(art.images.has(c["key"]), "the cable ends are drawn")
		for part in ["under_", "shaft_"]:
			check(art.images.has(part + lay["theme"]), "%s%s is drawn" % [part, lay["theme"]])
	eq(PlatformArt.PX * 16.0, PlatformLevel.TILE, "a tile picture covers exactly one tile")
	eq(art.size_of("under_street").y, 720.0 - PlatformLevel.normal().bottom_px(),
			"the cross-section fills the 176 pixels under the floor")
	# Neon: every pose, both ways, see-through cyan inside a solid outline.
	for pose in ["idle_0", "idle_1", "run_0", "run_1", "jump", "fall", "hurt"]:
		var right: Image = art.images.get("neon_%s_r" % pose)
		var left: Image = art.images.get("neon_%s_l" % pose)
		check(right != null and left != null, "Neon's %s pose faces both ways" % pose)
		eq(right.get_size(), PlatformArt.NEON_SIZE, "%s: sprite size" % pose)
		var mirror: Image = right.duplicate()
		mirror.flip_x()
		eq(mirror.get_data(), left.get_data(), "%s: left is right mirrored" % pose)
		check(_has_colour(right, PlatformArt.NEON[0]), "%s: Neon is cyan" % pose)
		check(_has_colour(right, PlatformArt.NEON_OUT), "%s: with a dark outline" % pose)
	check(PlatformArt.NEON[0].a < 1.0 and PlatformArt.NEON_OUT.a == 1.0,
			"Neon's body is see-through, his outline is not")
	check(art.images["neon_idle_0_r"].get_data() != art.images["neon_run_0_r"].get_data()
			and art.images["neon_jump_r"].get_data() != art.images["neon_fall_r"].get_data()
			and art.images["neon_hurt_r"].get_data() != art.images["neon_idle_0_r"].get_data(),
			"the poses are different drawings")
	# The walkers and the boss.
	for key in ["plug_walk_0_r", "plug_walk_1_l", "plug_flat_r", "plug_flat_l"]:
		eq(art.images[key].get_size(), PlatformArt.PLUG_SIZE, "%s: sprite size" % key)
	var flat: Rect2i = art.images["plug_flat_r"].get_used_rect()
	var walk: Rect2i = art.images["plug_walk_0_r"].get_used_rect()
	check(flat.size.y < walk.size.y / 2 and flat.end.y == walk.end.y,
			"a stomped walker is squashed flat on the same floor line")
	for i in 3:
		var boss: Image = art.images["boss_%d" % i]
		eq(boss.get_size(), PlatformArt.BOSS_SIZE, "boss frame %d: size" % i)
		check(_has_colour(boss, PlatformArt.PAC[0]), "boss frame %d wears Pac-Man's yellow" % i)
		check(_has_colour(boss, PlatformArt.KEEP[0]), "boss frame %d is built of castle stone" % i)
	check(art.images["boss_0"].get_data() != art.images["boss_2"].get_data(), "the boss's mouth moves")
	# The colour rule: cyan only on Neon, yellow only on Pac-Man and his trail.
	var cyan: Array = []
	var yellow: Array = []
	for key in art.images:
		if _has_colour(art.images[key], PlatformArt.NEON[0]) and not key.begins_with("neon_"):
			cyan.append(key)
		if _has_colour(art.images[key], PlatformArt.PAC[0]) \
				and not (key.begins_with("boss_") or key.begins_with("spark_") or key.begins_with("pac_")):
			yellow.append(key)
	eq(cyan, [], "cyan is Neon's alone")
	eq(yellow, [], "yellow is Pac-Man's alone")


## The full production environment must reach the screen on real frames, not
## just exist as textures: street draws its registered sky strip and sewer
## wall; castle layers torch glow, the colonnade and flames behind its chains
## with no legacy window blits. Runs the real scene in a subprocess (see
## _env_draw_probe) and reads back what one frame of each theme asked for.
func test_machine_2_environment_draw() -> void:
	var exe := OS.get_executable_path()
	var project := ProjectSettings.globalize_path("res://")
	var out := []
	var code := OS.execute(exe, ["--headless", "--path", project,
			"--script", "res://tests/run_tests.gd", "--", "--env-draw-probe"], out, true)
	var text := "\n".join(out)
	# Like the exit probes, distinguish host startup diagnostics from errors
	# during the run. A script error anywhere still invalidates the probe.
	var start := text.find("[env-draw-probe] start")
	var completed := code == 0 and start >= 0 and text.contains("[env-draw-probe] done") \
			and text.find("ERROR:", start) < 0 and not text.contains("SCRIPT ERROR")
	check(completed, "environment probe: the real-frame run completed")
	if not completed:
		printerr(text)
		return
	var street := _env_probe_keys(text, "street")
	var castle := _env_probe_keys(text, "castle")
	check(street.has("s:sky"), "environment probe (street): draws the registered sky strip")
	check(street.has("s:far") and street.has("s:mid") and street.has("s:near"),
			"environment probe (street): its three parallax strips scroll")
	check(street.any(func(k: String) -> bool: return k.begins_with("b:cloud_")),
			"environment probe (street): clouds drift across the sky")
	check(street.has("s:under_street"),
			"environment probe (street): the sewer wall fills below the floor")
	check(street.any(func(k: String) -> bool: return k.contains("_ground_")),
			"environment probe (street): the ground tiles draw")
	check(castle.has("s:wall"), "environment probe (castle): the hall's brick wall scrolls")
	check(not castle.has("b:window"),
			"environment probe (castle): no legacy window blits over the colonnade")
	check(castle.has("s:columns"), "environment probe (castle): the colonnade stands behind the hall")
	check(castle.has("b:glow"), "environment probe (castle): torchlight glows on the wall")
	check(castle.any(func(k: String) -> bool: return k.begins_with("b:flame_")),
			"environment probe (castle): flames flicker on the holders")
	check(castle.has("s:chains"), "environment probe (castle): chains hang in front")
	check(castle.has("s:under_castle"),
			"environment probe (castle): the vaulted rock fills below the floor")
	# The halo enters first, then the flame. At cam 182 the fourth holder
	# is on the edge, and both pictures must move one pixel with it at 183.
	for cam in TORCH_COLUMNS:
		var draws := _env_probe_keys(text, "edge%d" % cam)
		var origin: int = TORCH_COLUMNS[cam]
		var holder := origin + 690 * 2   # fourth iron cup in the column strip
		check(draws.has("columns@%d:0" % origin), "cam %d: column strip position" % cam)
		check(draws.has("glow@%d:124" % (holder - 80 - 2)),
				"cam %d: the visible halo follows the holder, including its flicker" % cam)
		if holder - 11 < Machine2.SCREEN.x:
			check(draws.has("flame_0@%d:172" % (holder - 11)),
					"cam %d: the visible flame sits on the holder" % cam)


## The recorded keys of one theme's frames from the probe's output, as an array.
func _env_probe_keys(text: String, theme: String) -> Array:
	var at := text.find("[env-draw-probe] %s " % theme)
	if at < 0:
		return []
	var line := text.substr(at).split("\n")[0]
	return line.trim_prefix("[env-draw-probe] %s " % theme).split(",")


## Street and castle scenery: every backdrop layer of the shipped look -
## the street's sky, clouds and three skyline strips, the castle's wall,
## windows, columns, glow, flames and chains - exists as its own image with a
## texture, sized for the full backdrop, tiled seamlessly where it scrolls.
func test_platform_art_scenery() -> void:
	var art := PlatformArt.new()
	var layers := {
		"street": ["sky", "cloud_0", "cloud_1", "cloud_2", "far", "mid", "near"],
		"castle": ["wall", "window", "columns", "glow", "flame_0", "flame_1", "flame_2", "chains"],
	}
	for theme in layers:
		for key in layers[theme]:
			var label := "%s scenery '%s'" % [theme, key]
			if not art.images.has(key):
				check(false, "%s is missing" % label)
				continue
			var img: Image = art.images[key]
			check(img.get_width() > 0 and img.get_height() > 0, "%s is empty" % label)
			check(art.textures.has(key), "%s has no texture" % label)
	for key in ["far", "mid", "near"]:
		if not art.images.has(key):
			continue
		var img: Image = art.images[key]
		check(img.get_height() >= 200, "street '%s' fills the backdrop height" % key)
	if art.images.has("wall"):
		var wall: Image = art.images["wall"]
		var solid := true
		for y in range(0, wall.get_height(), 7):
			for x in range(0, wall.get_width(), 13):
				if wall.get_pixel(x, y).a <= 0.5:
					solid = false
		check(solid and wall.get_width() >= 640, "castle 'wall' is a full backdrop")
		check(wall.get_width() % 32 == 0, "castle 'wall' repeats on its brick pattern")
	var source := FileAccess.get_file_as_string("res://scripts/game/platform_art.gd")
	for needle in [".work/", "platform-visuals", "skin_a"]:
		check(not source.contains(needle), "production art does not read %s" % needle)


## The foreground must be the material that actually draws: the
## street's cream pavement cap over its brick foundation with a steel service
## pipe through the footing, and the castle's pale capstone over violet-to-
## maroon masonry above the lava seam - not the former grass/earth/slate. And
## every sideways-repeating production texture keeps its rhythm across the
## wrap edge: the street's pipe joints, the castle wall's mortar courses, the
## hedge top and the lava seam all meet themselves where the strip repeats.
func test_platform_art_foreground_materials() -> void:
	var art := PlatformArt.new()
	# --- material identity, street: cream cap over brick, pipe through footing ---
	for key in ["street_ground_top_0", "street_ground_top_1"]:
		check(_has_colour(art.images[key], Color("fff7e4")) and _has_colour(art.images[key], Color("eddcc0")),
				"%s wears the cream pavement cap" % key)
	for key in ["street_ground_fill_0", "street_ground_fill_1"]:
		check(_has_any_colour(art.images[key], [Color("84494f"), Color("7a434c"), Color("8c5252")])
				and _has_colour(art.images[key], Color("532a3a")),
				"%s is the brick foundation" % key)
	var under: Image = art.images["under_street"]
	check(_has_colour(under, Color("532a3a")) and _has_colour(under, Color("aab7d3"))
			and _has_colour(under, Color("5c3a4e")),
			"the street's underground is brick footing with a steel service pipe")
	var earth: Array = [PlatformArt.GRASS_OUT]
	earth.append_array(PlatformArt.GRASS)
	earth.append_array(PlatformArt.EARTH)
	for key in art.images:
		if not (key.begins_with("street_ground_") or key == "under_street"):
			continue
		var old := []
		for c in earth:
			if _has_colour(art.images[key], c):
				old.append(c.to_html())
		eq(old, [], "%s is no longer the former grass and earth" % key)
	# --- material identity, castle: pale cap over violet/maroon masonry on lava ---
	for key in ["castle_ground_top_0", "castle_ground_top_1"]:
		check(_has_colour(art.images[key], Color("f6f2ff")) and _has_colour(art.images[key], Color("d2caee")),
				"%s wears the pale capstone" % key)
	for key in ["castle_ground_fill_0", "castle_ground_fill_1"]:
		check(_has_any_colour(art.images[key], [Color("7870ac"), Color("6a629c"), Color("5a528c")])
				and _has_colour(art.images[key], Color("241c44")),
				"%s is the violet masonry" % key)
	var rock: Image = art.images["under_castle"]
	check(_has_any_colour(rock, [Color("918bc2"), Color("847cb6")]) and _has_colour(rock, Color("96383c"))
			and _has_colour(rock, PlatformArt.LAVA[0]),
			"the castle's underground is violet/maroon masonry on the lava seam")
	for key in art.images:
		if not (key.begins_with("castle_ground_") or key == "under_castle"):
			continue
		var old := []
		for c in PlatformArt.STONE:
			if _has_colour(art.images[key], c):
				old.append(c.to_html())
		eq(old, [], "%s is no longer the former slate" % key)
	# --- repeat boundaries at the wrap edge ---
	var w := under.get_width()
	var joint := PlatformArt._code(Color("c4d0e8"))
	var joints: Array = []
	for x in w:
		if under.get_pixel(x, 54).to_rgba32() == joint \
				and (x == 0 or under.get_pixel(x - 1, 54).to_rgba32() != joint):
			joints.append(x)
	var gaps: Array = []
	for i in range(1, joints.size()):
		gaps.append(joints[i] - joints[i - 1])
	if not joints.is_empty():
		gaps.append(joints[0] + w - joints[-1])
	check(joints.size() >= 2 and gaps.all(func(g: int) -> bool: return g == gaps[0]),
			"the street's service pipe keeps its joint spacing across the repeat")
	var lava := PlatformArt._code(PlatformArt.LAVA[0])
	var seam_at := func(x: int) -> int:
		for y in range(80, rock.get_height()):
			if rock.get_pixel(x, y).to_rgba32() == lava:
				return y
		return -1
	var ends := [seam_at.call(0), seam_at.call(rock.get_width() - 1)]
	check(ends[0] > 0 and ends[1] > 0 and absi(ends[0] - ends[1]) <= 1,
			"the castle's lava seam meets itself across the repeat (rows %s)" % str(ends))
	var wall: Image = art.images["wall"]
	var mortar := PlatformArt._code(Color("1c1638"))
	var lines: Array = []
	for x in wall.get_width():
		if wall.get_pixel(x, 170).to_rgba32() == mortar:
			lines.append(x)
	var brick_gaps: Array = []
	for i in range(1, lines.size()):
		brick_gaps.append(lines[i] - lines[i - 1])
	if not lines.is_empty():
		brick_gaps.append(lines[0] + wall.get_width() - lines[-1])
	check(not lines.is_empty() and brick_gaps.all(func(g: int) -> bool: return g == 32),
			"the castle wall's mortar courses keep their 32-pixel rhythm across the repeat")
	# These staggered courses split a single brick at the repeat, away from
	# the ceiling/floor dither. Its two interior halves must have one shade.
	for y in [84, 116, 148, 180]:
		eq(wall.get_pixel(767, y), wall.get_pixel(0, y),
				"castle wall: one brick spans x=767/0 at y=%d" % y)
	var near: Image = art.images["near"]
	var hedge_at := func(x: int) -> int:
		for y in range(218, near.get_height()):
			if near.get_pixel(x, y).to_rgba32() == PlatformArt._code(Color("63b874")):
				return y
		return -1
	var hedge := [hedge_at.call(0), hedge_at.call(near.get_width() - 1)]
	check(hedge[0] > 0 and hedge[1] > 0 and absi(hedge[0] - hedge[1]) <= 1,
			"the street hedge's top meets itself across the repeat (rows %s)" % str(hedge))


## Assemble the actual tile pictures in level order, including the different
## variants, the top/fill join and the runs on the far side of every pit.
func test_platform_ground_courses() -> void:
	var art := PlatformArt.new()
	for level in PlatformLevel.all_levels():
		var lay := PlatformArt.layout(level)
		var street: bool = lay["theme"] == "street"
		var floor_img := Image.create_empty(level.width * 16, 32, false, Image.FORMAT_RGBA8)
		var mortar := Color("532a3a") if street else Color("241c44")
		var top: int = level.height - 2
		for tx in level.width:
			for row in 2:
				var key: String = lay["keys"][(top + row) * level.width + tx]
				if key != "":
					floor_img.blit_rect(art.images[key], Rect2i(0, 0, 16, 16), Vector2i(tx * 16, row * 16))
		for pit in lay["pits"]:
			for lip in [pit["x0"] * 16 - 1, (pit["x1"] + 1) * 16]:
				var inward := -1 if lip % 16 == 15 else 1
				for y in [0, 8, 20]:
					eq(floor_img.get_pixel(lip, y), PlatformArt.OUT, "pit outline at %d,%d" % [lip, y])
				eq(floor_img.get_pixel(lip + inward, 8), mortar, "shaded pit edge at %d" % lip)
				if street:
					eq(floor_img.get_pixel(lip + inward, 1), Color("f0763a"), "paint on lip %d" % lip)
		var height := 5 if street else 11
		for y in range(6, 32):
			var course := (y - 6) / height
			var bed := (y - 6) % height == height - 1
			var width: int = 12 if street else [32, 27, 22][course]
			var first := -1
			var wrong := 0
			var split := 0
			for x in floor_img.get_width():
				var pixel := floor_img.get_pixel(x, y)
				if pixel.a == 0.0 or pixel == PlatformArt.OUT:
					continue
				# The inner shadow next to a pit also uses the mortar colour.
				if (x > 0 and floor_img.get_pixel(x - 1, y) == PlatformArt.OUT) or (
						x + 1 < floor_img.get_width() and floor_img.get_pixel(x + 1, y) == PlatformArt.OUT):
					continue
				if first == -1 and pixel == mortar:
					first = x
				if (pixel == mortar) != (bed or (first >= 0 and (x - first) % width == 0)):
					wrong += 1
				# Compare the same dither phase inside a brick crossing a tile
				# boundary, clear of the light and shadow beside each joint.
				if not bed and first >= 0 and x % 16 == 2 and x > 4 and floor_img.get_pixel(x - 4, y).a > 0.0 \
						and (x - first) % width in range(6, width - 1):
					if pixel != floor_img.get_pixel(x - 4, y):
						split += 1
			var label := "%s y=%d (%dpx courses)" % [level.level_name, y, width]
			check(first >= 0 and first < width and wrong == 0, "%s: continuous mortar" % label)
			eq(split, 0, "%s: no shade change inside a brick at tile joins" % label)


## True if any colour of `cols` is painted somewhere in `img`.
func _has_any_colour(img: Image, cols: Array) -> bool:
	for c in cols:
		if _has_colour(img, c):
			return true
	return false


## The rows of a Neon sprite as text, one letter a pixel: "." nothing, "o" the
## outline, "c" body, "w" eye white, "p" pupil, "?" any colour that is not his.
func _neon_cells(img: Image) -> Array:
	var letters := {PlatformArt._code(PlatformArt.NEON_OUT): "o", PlatformArt._code(PlatformArt.WHITE): "w",
			PlatformArt._code(PlatformArt.NEON_PUPIL): "p"}
	for tone in PlatformArt.NEON:
		letters[PlatformArt._code(tone)] = "c"
	var rows: Array = []
	for y in img.get_height():
		var row := ""
		for x in img.get_width():
			var c: Color = img.get_pixel(x, y)
			row += "." if c.a == 0.0 else String(letters.get(c.to_rgba32(), "?"))
		rows.append(row)
	return rows


## The runs of body pixels (anything of Neon's but his outline) in one row,
## as [first, last] columns.
func _neon_runs(row: String) -> Array:
	var runs: Array = []
	for x in row.length():
		if row[x] in "cwp":
			if runs.is_empty() or runs[-1][1] != x - 1:
				runs.append([x, x])
			else:
				runs[-1][1] = x
	return runs


## Machine 2's Neon is machine 1's Neon (Painter.spirit, as game.gd and
## CutsceneArt.neon draw him): the same colours, the same domed body over a
## scalloped skirt, the same two white oval eyes with dark-blue pupils - in
## every pose, standing on the unchanged hitbox.
func test_platform_art_neon_identity() -> void:
	var art = PlatformArt.new()
	var machine: Script = load("res://scripts/game/machine_2.gd")
	# His colours are machine 1's.
	var cyan: int = PlatformArt._code(Color(PlatformArt.NEON[0], 1.0))
	eq(cyan, PlatformArt._code(CutsceneEscape.Art.CYAN), "the body is the cyan of CutsceneArt.neon")
	eq(cyan, PlatformArt._code(load("res://scripts/game/game.gd").CYAN), "and of machine 1's player")
	eq(PlatformArt._code(PlatformArt.NEON_PUPIL), PlatformArt._code(Painter.PUPIL_DARK),
			"the pupils are Painter's dark blue")
	eq(PlatformArt._code(PlatformArt.WHITE), PlatformArt._code(Painter.EYE_WHITE), "the eyes Painter's white")
	check(PlatformArt.NEON[0].a >= 0.85, "the see-through body keeps its cyan on any backdrop")

	# Standing still he is Painter's ghost at a radius of 7 art pixels, sampled
	# once a pixel: the dome, the straight sides and both frames of the skirt.
	for frame in 2:
		var cells: Array = _neon_cells(art.images["neon_idle_%d_r" % frame])
		var foot: int = machine.NEON_FOOT
		var shape: PackedVector2Array = Painter._ghost_shape(
				Vector2(PlatformArt.NEON_SIZE.x * 0.5, foot - 7.0), 7.0, frame / 8.0)
		var off := 0
		for y in cells.size():
			for x in cells[y].length():
				var inside := Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), shape)
				if inside != (cells[y][x] in "cwp"):
					off += 1
		check(off <= 12, "idle frame %d is Painter's ghost shape (%d of 400 pixels differ)" % [frame, off])

	var hitbox: Vector2 = PlatformRun.PLAYER_SIZE / PlatformArt.PX      # in art pixels
	for pose in ["idle_0", "idle_1", "run_0", "run_1", "jump", "fall", "hurt"]:
		var cells: Array = _neon_cells(art.images["neon_%s_r" % pose])
		var what := "Neon's %s pose" % pose
		var rows: Array = []                # [y, runs] of every row with body pixels
		var strange := 0
		for y in cells.size():
			strange += cells[y].count("?")
			var runs := _neon_runs(cells[y])
			if not runs.is_empty():
				rows.append([y, runs])
		eq(strange, 0, "%s: only his cyan, white, dark blue and outline" % what)
		# The body: 14 wide around the hitbox's middle, its feet on the floor line.
		var top: int = rows[0][0]
		var bottom: int = rows[-1][0]
		var left := 99
		var right := -1
		for r in rows:
			left = mini(left, r[1][0][0])
			right = maxi(right, r[1][-1][1])
		eq(right - left + 1, 14, "%s: the body is 14 pixels wide, as Painter's at r = 7" % what)
		eq(left + right + 1, PlatformArt.NEON_SIZE.x, "%s: centred on the hitbox" % what)
		eq(bottom, machine.NEON_FOOT - 1, "%s: the skirt's points reach the floor line" % what)
		check(absf((right - left + 1) - hitbox.x) <= 3.0 and absf((bottom - top + 1) - hitbox.y) <= 1.0,
				"%s: the body fits the %s hitbox" % [what, str(PlatformRun.PLAYER_SIZE)])
		# The dome: one centred piece a row, growing to the full width, round
		# (the first row short, the full width reached within half the body).
		var skirt_from := -1                # the first row that is cut into points
		var widths: Array = []
		for i in rows.size():
			var runs: Array = rows[i][1]
			if runs.size() > 1:
				skirt_from = i
				break
			widths.append(runs[0][1] - runs[0][0] + 1)
			eq(runs[0][0] + runs[0][1] + 1, PlatformArt.NEON_SIZE.x, "%s: row %d is centred" % [what, rows[i][0]])
		var full: int = widths.find(14)
		check(widths[0] <= 6 and full >= 3 and full <= 7, "%s: a round dome on top (%s)" % [what, str(widths)])
		var grows := true
		for i in range(1, widths.size()):
			grows = grows and widths[i] >= widths[i - 1]
		check(grows, "%s: dome and sides never narrow - no neck, no limbs" % what)
		# The skirt: a scalloped lower edge of at least four points, at most
		# three rows deep, the full width above it.
		check(skirt_from > 0 and rows.size() - skirt_from <= 3, "%s: a skirt under the straight sides" % what)
		check(rows[-1][1].size() >= 4, "%s: the lower edge is scalloped (%d points)" % [what, rows[-1][1].size()])
		for i in range(maxi(skirt_from, 0), rows.size()):
			var runs: Array = rows[i][1]
			check(runs[0][0] == left and runs[-1][1] == right, "%s: the skirt keeps the body's width" % what)
		# The face: two white oval eyes (4 x 5, corners off) side by side, four
		# rows under the top of the dome, a dark-blue pupil in each - nothing else.
		var eye_rows: Array = []
		var eye_cols := {}
		var pupils := [0, 0]
		for y in cells.size():
			var row: String = cells[y]
			if not ("w" in row or "p" in row):
				continue
			eye_rows.append(y)
			for x in row.length():
				if row[x] in "wp":
					eye_cols[x] = eye_cols.get(x, 0) + 1
					if row[x] == "p":
						pupils[0 if x < PlatformArt.NEON_SIZE.x / 2 else 1] += 1
		var cols: Array = eye_cols.keys()
		cols.sort()
		eq(eye_rows, range(top + 4, top + 9), "%s: the eyes sit four rows under the dome's top" % what)
		check(cols.size() == 8 and cols[3] - cols[0] == 3 and cols[7] - cols[4] == 3 and cols[4] - cols[3] == 3,
				"%s: two eyes, four wide, two apart (%s)" % [what, str(cols)])
		if cols.size() == 8:
			eq([eye_cols[cols[0]], eye_cols[cols[1]], eye_cols[cols[2]], eye_cols[cols[3]]], [3, 5, 5, 3],
					"%s: the eyes are ovals taller than wide" % what)
			check(cols[0] - left >= 2 and right - cols[7] >= 1, "%s: the eyes lie inside the face" % what)
		check(pupils[0] == pupils[1] and pupils[0] >= 1 and pupils[0] <= 4,
				"%s: one dark-blue pupil in each eye (%s)" % [what, str(pupils)])
		# No mouth: inside the body, above the skirt, there is no dark pixel.
		var inked := 0
		for i in range(0, maxi(skirt_from, 0)):
			var y: int = rows[i][0]
			inked += cells[y].substr(rows[i][1][0][0], widths[i]).count("o")
		eq(inked, 0, "%s: no mouth, nothing drawn on the body but the eyes" % what)
	# He looks where he goes, as Painter's ghost does: ahead when running, up
	# when rising, down when falling.
	var idle: Array = _neon_cells(art.images["neon_idle_0_r"])
	var run_r: Array = _neon_cells(art.images["neon_run_0_r"])
	var jump: Array = _neon_cells(art.images["neon_jump_r"])
	var fall: Array = _neon_cells(art.images["neon_fall_r"])
	check(run_r[10].find("w") == idle[10].find("w") + 1, "running, the eyes lean ahead")
	check("p" in jump[7] and not "p" in jump[10], "rising, he looks up")
	check("p" in fall[11] and not "p" in fall[8], "falling, he looks down")


## What the machine keeps for drawing (facing, squash and hurt poses) follows
## the run and never touches it.
func test_machine_2_poses() -> void:
	var art = PlatformArt.new()
	var m = load(Registry.scene_for(1)).instantiate()
	m.start(Registry.context(1, false))
	eq(m.neon_pose(), "neon_idle_0_r", "Neon starts idle, looking right")
	m.run.player["vel"] = Vector2(-PlatformRun.MOVE_SPEED, 0.0)
	var before := {"level": 0, "pos": m.run.player["pos"], "alive": m.run.enemies.map(
			func(e: Dictionary) -> bool: return e["alive"])}
	var spawn_state: String = var_to_str(m.run.player) + var_to_str(m.run.enemies)
	m._note_poses([], {"left": true, "right": false, "jump": false}, before)
	eq(m.neon_pose(), "neon_run_0_l", "running left turns him left")
	m.run.player["on_ground"] = false
	m.run.player["vel"] = Vector2(0.0, -100.0)
	eq(m.neon_pose(), "neon_jump_l", "rising is the jump pose")
	m.run.player["vel"] = Vector2(0.0, 100.0)
	eq(m.neon_pose(), "neon_fall_l", "falling is the fall pose")
	for pose in ["neon_idle_1_l", "neon_run_1_r", "neon_jump_r", "neon_fall_r", "neon_hurt_l"]:
		check(art.images.has(pose), "%s is drawn" % pose)
	# A stomp leaves a flat walker for a moment; a hit leaves Neon's hurt pose.
	m.run.player["on_ground"] = true
	m.run.player["vel"] = Vector2(-PlatformRun.MOVE_SPEED, 0.0)
	eq(var_to_str(m.run.player) + var_to_str(m.run.enemies), spawn_state, "the poses left the run alone")
	m.run.enemies[1]["alive"] = false
	m._note_poses(["stomped"], {"left": false, "right": true, "jump": false}, before)
	eq(m.squashed.size(), 1, "a stomped walker is shown squashed")
	eq(m.squashed[0]["pos"], m.run.enemies[1]["pos"], "where it was stomped")
	eq(m.facing, 1, "and Neon looks right again")
	m._age_poses(m.SQUASH_TIME + 0.01)
	eq(m.squashed.size(), 0, "the squashed walker is gone a moment later")
	m._note_poses(["hit", "respawn"], {"left": false, "right": false, "jump": false}, before)
	eq(m.hurt.get("pos"), before["pos"], "a hit shows the hurt pose where Neon stood")
	m._age_poses(m.HURT_TIME + 0.01)
	check(m.hurt.is_empty(), "and it fades")
	# A new level starts clean.
	m.squashed.append({"pos": Vector2.ZERO, "dir": 1, "t": 0.0})
	m.run.start_level(1)
	m._note_poses(["level_up"], {"left": false, "right": false, "jump": false}, before)
	check(m.squashed.is_empty() and m.hurt.is_empty(), "poses do not carry into the next level")
	m.free()


# --------------------------------------- machine 2: the power-up art (stage 4)

## The silhouette of a picture: one text row per pixel row, "#" where it is drawn.
func _mask(img: Image) -> Array:
	var rows: Array = []
	for y in img.get_height():
		var row := ""
		for x in img.get_width():
			row += "#" if img.get_pixel(x, y).a > 0.0 else "."
		rows.append(row)
	return rows


func _mask_distance(a: Array, b: Array) -> int:
	var n := 0
	for y in a.size():
		for x in String(a[y]).length():
			if a[y][x] != b[y][x]:
				n += 1
	return n


## How many pixels are neither clear nor solid.
func _soft_pixels(img: Image, region: Rect2i) -> int:
	var n := 0
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var a := img.get_pixel(x, y).a
			if a > 0.0 and a < 1.0:
				n += 1
	return n


## The pickups, the fire projectile and the block cue as pictures: they exist,
## have their fixed sizes, are cut out of clear canvas, and each one is its
## own thing - insulator cap, pilot bloom, weld spark, hot rivet, hatch.
func test_platform_art_powerups() -> void:
	var art = PlatformArt.new()
	eq(art.textures.keys(), art.images.keys(), "every picture still has its texture")
	var fresh: Array = []
	for key in art.images:
		if key.begins_with("pickup_") or key.begins_with("rivet_") or key.begins_with("pop_"):
			fresh.append(key)
			eq(Vector2i(art.textures[key].get_size()), art.images[key].get_size(),
					"%s: the texture is the picture" % key)
	eq(fresh.size(), 20, "three pickups in two frames with their halos, the rivet, the cue")
	eq(PlatformArt.PICKUP_KINDS, ["mushroom", "flower", "star"], "the three pickups of the run")
	eq(PlatformArt.PICKUP_ART, Vector2i(16, 16), "a pickup picture is one tile")
	var hitbox := Rect2i(Vector2i(PlatformArt.PICKUP_ART) / 2 - Vector2i(PlatformRun.PICKUP_SIZE / PlatformArt.PX) / 2,
			Vector2i(PlatformRun.PICKUP_SIZE / PlatformArt.PX))
	eq(hitbox, Rect2i(4, 4, 8, 8), "the pickup's box sits in the middle of its picture")
	var own := {
		"mushroom": [PlatformArt.PLATE[0], PlatformArt.GRASS[0], PlatformArt.PRONG[0]],
		"flower": [PlatformArt.COPPER, PlatformArt.LAVA[1], PlatformArt.LAVA[0], PlatformArt.IRON[0]],
		"star": [PlatformArt.WHITE, PlatformArt.VIOLET[0], PlatformArt.VIOLET[1]],
	}
	var foreign := {
		"mushroom": [PlatformArt.LAVA[1], PlatformArt.VIOLET[0], PlatformArt.COPPER],
		"flower": [PlatformArt.GRASS[0], PlatformArt.VIOLET[0], PlatformArt.PLATE[0]],
		"star": [PlatformArt.GRASS[0], PlatformArt.LAVA[1], PlatformArt.PLATE[0], PlatformArt.COPPER],
	}
	var datas := {}
	for kind in PlatformArt.PICKUP_KINDS:
		for i in 2:
			var key := "pickup_%s_%d" % [kind, i]
			var img: Image = art.images.get(key)
			var glow: Image = art.images.get(key + "_glow")
			check(img != null and glow != null, "%s is drawn, with its halo" % key)
			if img == null or glow == null:
				continue
			datas[key] = img.get_data()
			eq(img.get_size(), PlatformArt.PICKUP_ART, "%s: picture size" % key)
			var used: Rect2i = img.get_used_rect()
			check(used.size.x <= 14 and used.size.y <= 14, "%s: the body fits 14 x 14" % key)
			check(Rect2i(1, 1, 14, 14).encloses(used), "%s: clear canvas all round" % key)
			check(used.encloses(hitbox), "%s: what is drawn covers what Neon can touch" % key)
			check(absi(used.position.x + used.end.x - 16) <= 1 and absi(used.position.y + used.end.y - 16) <= 2,
					"%s: centred on its box" % key)
			check(used.size.x * used.size.y >= 100, "%s: chunky enough to read" % key)
			eq(_soft_pixels(img, Rect2i(Vector2i.ZERO, img.get_size())), 0, "%s: solid pixels on clear" % key)
			check(_has_colour(img, PlatformArt.OUT), "%s: wears the dark outline" % key)
			for c in own[kind]:
				check(_has_colour(img, c), "%s: has its own colour %s" % [key, c.to_html(false)])
			for c in foreign[kind]:
				check(not _has_colour(img, c), "%s: keeps off the others' colour %s" % [key, c.to_html(false)])
			# The halo: a faint ring of light around the sprite, none of it under it.
			eq(glow.get_size(), PlatformArt.PICKUP_ART + Vector2i.ONE * PlatformArt.GLOW_PAD * 2, "%s: halo size" % key)
			var lit := 0
			var under := 0
			var strong := 0
			for y in glow.get_height():
				for x in glow.get_width():
					var a := glow.get_pixel(x, y).a
					if a <= 0.0:
						continue
					lit += 1
					strong += 1 if a > 0.5 else 0
					var at := Vector2i(x, y) - Vector2i.ONE * PlatformArt.GLOW_PAD
					if Rect2i(Vector2i.ZERO, img.get_size()).has_point(at) and img.get_pixelv(at).a > 0.0:
						under += 1
			check(lit > 0 and strong == 0 and under == 0, "%s: the halo is a faint ring around it" % key)
		check(datas.get("pickup_%s_0" % kind) != datas.get("pickup_%s_1" % kind), "the %s moves" % kind)
	eq(datas.size(), 6, "six pickup frames")
	var seen := {}
	for key in datas:
		seen[datas[key]] = true
	eq(seen.size(), 6, "and no two of them are the same drawing")
	# Three shape classes: a wide cap on a narrow post, a tall bloom, a radial spark.
	var cap := _mask(art.images["pickup_mushroom_0"])
	var bloom := _mask(art.images["pickup_flower_0"])
	var spark := _mask(art.images["pickup_star_0"])
	check(String(cap[5]).count("#") == 14 and String(cap[12]).count("#") <= 7,
			"the insulator is a wide cap on a narrow bolt")
	var bloom_used: Rect2i = art.images["pickup_flower_0"].get_used_rect()
	check(bloom_used.size.y > bloom_used.size.x, "the pilot bloom is taller than wide")
	var bloom_head: Image = art.images["pickup_flower_0"].get_region(Rect2i(0, 0, 16, 8))
	var bloom_foot: Image = art.images["pickup_flower_0"].get_region(Rect2i(0, 10, 16, 6))
	check(_has_colour(bloom_head, PlatformArt.LAVA[1]) and not _has_colour(bloom_head, PlatformArt.COPPER)
			and _has_colour(bloom_foot, PlatformArt.COPPER) and not _has_colour(bloom_foot, PlatformArt.LAVA[1]),
			"ember petals above, the copper pipe and leaves below")
	for i in 2:
		var img: Image = art.images["pickup_star_%d" % i]
		var turned: Image = img.duplicate()
		turned.flip_x()
		var upside: Image = img.duplicate()
		upside.flip_y()
		check(_mask(turned) == _mask(img) and _mask(upside) == _mask(img),
				"the weld spark's frame %d is the same from every side" % i)
	check(String(spark[2]).count("#") <= 4 and String(spark[7]).count("#") == 14, "its points are sharp")
	check(_mask_distance(spark, _mask(art.images["pickup_star_1"])) >= 30, "and it turns between its frames")
	for pair in [[cap, bloom, "cap and bloom"], [cap, spark, "cap and spark"], [bloom, spark, "bloom and spark"]]:
		check(_mask_distance(pair[0], pair[1]) >= 24, "%s have different silhouettes" % pair[2])
	for pair in [[cap, "cap"], [bloom, "bloom"]]:
		var upside: Array = pair[0].duplicate()
		upside.reverse()
		check(_mask_distance(pair[0], upside) >= 24, "the %s has a top and a foot, unlike the spark" % pair[1])
	# The hot rivet: an outlined head on the fireball's box, light trailing behind.
	var head: Rect2i = PlatformArt.FIRE_HEAD
	eq(Vector2(head.size - Vector2i(2, 2)) * PlatformArt.PX, PlatformRun.FIRE_SIZE,
			"inside its outline the rivet's head is the fireball's box")
	for i in 2:
		var right: Image = art.images.get("rivet_%d_r" % i)
		var left: Image = art.images.get("rivet_%d_l" % i)
		check(right != null and left != null, "rivet frame %d flies both ways" % i)
		if right == null or left == null:
			continue
		eq(right.get_size(), PlatformArt.FIRE_ART, "rivet frame %d: picture size" % i)
		var mirror: Image = right.duplicate()
		mirror.flip_x()
		eq(mirror.get_data(), left.get_data(), "rivet frame %d: left is right mirrored" % i)
		eq(_soft_pixels(right, head), 0, "rivet frame %d: the head is solid" % i)
		eq(right.get_pixelv(head.get_center()).a, 1.0, "rivet frame %d: and filled" % i)
		check(_has_colour(right.get_region(head), PlatformArt.OUT)
				and _has_colour(right.get_region(head), PlatformArt.LAVA[1]),
				"rivet frame %d: an outlined ember-orange head" % i)
		var trail := Rect2i(0, 0, head.position.x, PlatformArt.FIRE_ART.y)
		var soft := _soft_pixels(right, trail)
		check(soft >= 8 and soft <= 20, "rivet frame %d: a short trail of light behind it" % i)
		eq(right.get_region(trail).get_used_rect().size.x * right.get_region(trail).get_used_rect().size.y >= soft,
				true, "rivet frame %d: the trail is only light" % i)
		eq(right.get_used_rect().end.x, PlatformArt.FIRE_ART.x, "rivet frame %d: nothing runs ahead of it" % i)
	check(art.images["rivet_0_r"].get_data() != art.images["rivet_1_r"].get_data(), "the rivet spins")
	# The block cue: a flash on the panel, and its hatch as a loose lid.
	for theme in ["street", "castle"]:
		var flash: Image = art.images.get("pop_flash_" + theme)
		var hatch: Image = art.images.get("pop_hatch_" + theme)
		check(flash != null and hatch != null, "%s: the cue is drawn" % theme)
		if flash == null or hatch == null:
			continue
		eq(flash.get_size(), Vector2i(16, 16), "%s: the flash is one tile" % theme)
		check(Rect2i(1, 1, 14, 14).encloses(flash.get_used_rect()), "%s: it stays inside the block's outline" % theme)
		check(_has_colour(flash, PlatformArt.WHITE), "%s: the panel flashes white-hot" % theme)
		eq(hatch.get_size(), PlatformArt.HATCH_ART, "%s: hatch size" % theme)
		check(_has_colour(hatch, PlatformArt.OUT), "%s: the hatch is outlined" % theme)
		check(_has_colour(hatch, (PlatformArt.METAL_STREET if theme == "street" else PlatformArt.METAL_CASTLE)[0]),
				"%s: the hatch is the block's own metal" % theme)
	check(art.images["pop_flash_street"].get_data() != art.images["pop_flash_castle"].get_data()
			and art.images["pop_hatch_street"].get_data() != art.images["pop_hatch_castle"].get_data(),
			"street and castle blocks pop in their own colours")
	# The colour rule, by hue: nothing here comes near Neon's cyan or Pac-Man's yellow.
	var off: Array = []
	for key in fresh:
		var img: Image = art.images[key]
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				var deg := c.h * 360.0
				if c.a > 0.0 and c.s > 0.25 and ((deg > 160.0 and deg < 200.0) or (deg > 44.0 and deg < 72.0)):
					if not off.has(key):
						off.append(key)
	eq(off, [], "no power-up picture is cyan or yellow")


func _run_state(run) -> String:
	return var_to_str([run.level_index, run.outcome, run.lives, run.player, run.enemies, run.pickups,
			run.projectiles, run.mushroom, run.flower, run.star_time, run.facing, run.boss])


func _sprite_named(sprites: Array, prefix: String, solid := true) -> Dictionary:
	for s in sprites:
		if String(s["key"]).begins_with(prefix) and not String(s["key"]).ends_with("_glow") \
				and (s["tint"].a == 1.0) == solid:
			return s
	return {}


## The fire flower's contrast treatment: a cream enamel collar behind the
## petals. Inside the dark outline the bloom's head is one pale lens - cream
## fills the gaps between the petals and flanks them, so no outline cuts
## through the head - while the petals, cup, pipe and leaves, the picture
## size, the pickup's box and the ember halo stay what they were.
func test_platform_art_flower_contrast() -> void:
	var art = PlatformArt.new()
	var collar: Color = PlatformArt.BLOOM_COLLAR
	var embers: Array = [PlatformArt.LAVA[1], PlatformArt.LAVA[2], PlatformArt.LAVA[3]]
	eq(collar, PlatformArt.CLOUD[0], "the collar is the cream already in the palette")
	check(collar.b < collar.r and collar.b < collar.g and collar.s < 0.25,
			"a warm cream: neither Neon's cyan nor Pac-Man's yellow")
	for tone in PlatformArt.NEON + PlatformArt.PAC + [PlatformArt.PLATE[0]]:
		check(PlatformArt._code(collar) != PlatformArt._code(tone), "the collar is not %s" % tone.to_html())
	for tone in embers:
		check(collar.get_luminance() - tone.get_luminance() >= 0.25,
				"the petals' %s stands out on the collar" % tone.to_html(false))
	check(collar.get_luminance() - PlatformArt.OUT.get_luminance() >= 0.8, "and the collar on the dark outline")
	eq(PlatformArt.PICKUP_ART, Vector2i(16, 16), "the picture is still one tile")
	eq(PlatformRun.PICKUP_SIZE, Vector2(16, 16), "and the pickup's box is what it was")
	eq(PlatformArt.GLOW_TINT["flower"], PlatformArt.EMBER, "the halo keeps its ember tint")
	eq(PlatformArt.GLOW_ALPHA, [0.42, 0.18], "and stays as faint as it was")
	var collar_code: int = PlatformArt._code(collar)
	var out_code: int = PlatformArt._code(PlatformArt.OUT)
	var ember_codes: Array = embers.map(func(c: Color) -> int: return PlatformArt._code(c))
	var petals := [25, 22]                          # the ember pixels of each frame, as approved
	for i in 2:
		var key := "pickup_flower_%d" % i
		var img: Image = art.images.get(key)
		check(img != null, "%s is drawn" % key)
		if img == null:
			continue
		var cream := 0
		var ember := 0
		var touching := 0                           # collar pixels right beside a petal
		var cut := 0                                # outline pixels inside the head
		var low := 0                                # collar pixels below the head
		var head := Rect2i()
		for y in img.get_height():
			var codes: Array = []
			for x in img.get_width():
				codes.append(img.get_pixel(x, y).to_rgba32() if img.get_pixel(x, y).a > 0.0 else 0)
			var row_ember: int = codes.filter(func(c: int) -> bool: return ember_codes.has(c)).size()
			var row_cream: int = codes.count(collar_code)
			ember += row_ember
			cream += row_cream
			if row_ember == 0:
				low += row_cream
				continue
			var first := -1
			var last := -1
			for x in codes.size():
				if codes[x] != 0 and codes[x] != out_code:
					first = x if first < 0 else first
					last = x
			head = head.merge(Rect2i(first, y, last - first + 1, 1)) if head.has_area() else Rect2i(first, y, last - first + 1, 1)
			for x in range(first, last + 1):
				cut += 1 if codes[x] == out_code or codes[x] == 0 else 0
				if codes[x] == collar_code:
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var n: Vector2i = Vector2i(x, y) + d
						if ember_codes.has(img.get_pixelv(n).to_rgba32()):
							touching += 1
							break
		eq(ember, petals[i], "%s: every ember petal pixel is still there" % key)
		check(cream >= 12, "%s: the collar is there to see (%d pixels)" % [key, cream])
		check(cream < ember, "%s: it is an edge - the petals are still most of the bloom" % key)
		check(touching * 4 >= cream * 3, "%s: the collar lies against the petals" % key)
		eq(low, 0, "%s: only the head wears it - not the cup, the pipe or the leaves" % key)
		eq(cut, 0, "%s: no outline cuts between the petals; the head is one lens" % key)
		eq(head.size.x, 10, "%s: the head is ten wide inside its outline" % key)
		check(head.end.y <= 8, "%s: and sits above the iron cup" % key)
		var used: Rect2i = img.get_used_rect()
		check(used.size.x <= 12 and used.size.y > used.size.x and Rect2i(1, 1, 14, 14).encloses(used),
				"%s: still a tall bloom inside the body's 14 x 14" % key)
		# The collar never meets the background: the dark outline is always between.
		var bare := 0
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).to_rgba32() != collar_code:
					continue
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var side: Vector2i = Vector2i(x, y) + d
					bare += 1 if img.get_pixelv(side).a <= 0.0 else 0
		eq(bare, 0, "%s: the outline closes the collar in" % key)
	for key in art.images:
		if not String(key).begins_with("pickup_flower_") or String(key).ends_with("_glow"):
			check(not _has_colour(art.images[key], collar) or not (String(key).begins_with("pickup_")
					or String(key).begins_with("rivet_") or String(key).begins_with("pop_")),
					"%s: no other power-up picture is recoloured" % key)


## The machine draws the run's pickups and fireballs where the run has them,
## pops the block an item came out of for a moment - and never touches the run.
func test_machine_2_powerups() -> void:
	var Machine: Script = load("res://scripts/game/machine_2.gd")
	var art = PlatformArt.new()
	var px: float = PlatformArt.PX
	var m = load(Registry.scene_for(1)).instantiate()
	m.start(Registry.context(1, false))
	check(not m.preview, "a machine in the game is never the art preview")
	eq(m.powerup_sprites(0.0) + m.projectile_sprites(0.0), [], "a fresh run shows no power-ups")
	# The same script through the machine and through a bare run: Neon bumps the
	# street's mushroom brick, then throws one fireball.
	var bare = _quiet_run()
	for run in [m.run, bare]:
		run.flower = true
		run.player["pos"] = Vector2(29 * PlatformLevel.TILE + 5.0, run.player["pos"].y)
	var cam := 300.0
	var popped_at := -1
	for i in 8:
		var input := {"left": false, "right": false, "jump": i >= 1 and i <= 3, "fire": i == 4}
		m._age_poses(1.0 / 60.0)
		m._play(1.0 / 60.0, input)
		bare.step(1.0 / 60.0, input)
		m.powerup_sprites(cam)
		m.projectile_sprites(cam)
		if popped_at < 0 and not m.pops.is_empty():
			popped_at = i
			eq(m.pops[0]["t"], 0.0, "the cue starts on the step of the release")
	eq(_run_state(m.run), _run_state(bare), "showing the power-ups leaves the run exactly as it was")
	eq(popped_at, 3, "the block pops on the very step its item comes out")
	eq(m.run.pickups.size(), 1, "the mushroom is out")
	eq(m.run.projectiles.size(), 1, "and one fireball flies")
	eq(m.pops.size(), 1, "one block shows its cue")
	if m.pops.size() != 1 or m.run.pickups.size() != 1 or m.run.projectiles.size() != 1:
		m.free()
		return
	eq([m.pops[0]["tile"], m.pops[0]["toward"]], [Vector2i(29, 12), Vector2i.UP],
			"it is the struck brick, popping towards its item")
	var sprites: Array = m.powerup_sprites(cam)
	for s in sprites + m.projectile_sprites(cam):
		check(art.textures.has(s["key"]), "%s is a picture of the art" % s["key"])
	var block := Rect2(Vector2(29, 12) * PlatformLevel.TILE - Vector2(cam, 0.0), Vector2.ONE * PlatformLevel.TILE)
	var flash := _sprite_named(sprites, "pop_flash_street", m.POP_FLASH[1] == 1.0)
	check(not flash.is_empty(), "the street block flashes")
	if not flash.is_empty():
		eq(flash["pos"], block.position, "the flash lies on the struck block")
	check(sprites.all(func(s: Dictionary) -> bool: return not String(s["key"]).begins_with("pop_hatch_")),
			"no metal hatch lid is drawn on an item block")
	var p: Dictionary = m.run.pickups[0]
	var cap := _sprite_named(sprites, "pickup_mushroom_")
	check(not cap.is_empty(), "the mushroom is drawn")
	if not cap.is_empty():
		eq(cap["pos"] + art.size_of(cap["key"]) * 0.5, p["pos"] + p["size"] * 0.5 - Vector2(cam, 0.0),
				"centred on the pickup's own box, from the first frame")
		eq(sprites.back(), cap, "on top of its halo and after-image")
	check(sprites.any(func(s: Dictionary) -> bool: return String(s["key"]).ends_with("_glow")), "in its halo")
	check(not _sprite_named(sprites, "pickup_mushroom_", false).is_empty(), "with a fading after-image out of the block")
	# The fireball: the rivet's head on the fireball's box, whichever way it flies.
	var shot: Dictionary = m.run.projectiles[0]
	var head: Vector2 = Rect2(PlatformArt.FIRE_HEAD).get_center() * px
	var rivet: Dictionary = m.projectile_sprites(cam)[0]
	check(String(rivet["key"]).ends_with("_r"), "a fireball flying right is the right-facing rivet")
	eq(rivet["pos"] + head, shot["pos"] + shot["size"] * 0.5 - Vector2(cam, 0.0), "its head on the fireball's box")
	shot["vel"] = -shot["vel"]
	rivet = m.projectile_sprites(cam)[0]
	check(String(rivet["key"]).ends_with("_l"), "flying left it is mirrored")
	eq(rivet["pos"] + Vector2(art.size_of(rivet["key"]).x - head.x, head.y),
			shot["pos"] + shot["size"] * 0.5 - Vector2(cam, 0.0), "the head still on the box, the trail behind")
	m.run.projectiles.clear()
	# The cue is brief and leaves the block as it was; a used brick never pops again.
	m._age_poses(m.POP_TIME + 0.01)
	eq(m.pops.size(), 0, "the cue is over within a quarter of a second")
	check(m.POP_TIME <= 0.25, "it is that short")
	sprites = m.powerup_sprites(cam)
	eq(sprites.size(), 2, "then only the waiting mushroom and its halo are drawn")
	check(_sprite_named(sprites, "pop_").is_empty(), "nothing is left on the block")
	for i in 60:
		m._play(1.0 / 60.0, {"left": false, "right": false, "jump": i % 30 < 4, "fire": false})
	eq(m.pops.size(), 0, "bumping the used brick again shows no cue")
	eq(m.run.pickups.size(), 1, "as it releases nothing")
	# Each kind is drawn as its own picture; the star's last frame lingers a moment.
	for kind in PlatformArt.PICKUP_KINDS:
		m.run.pickups = [{"kind": kind, "pos": Vector2(700, 300), "size": PlatformRun.PICKUP_SIZE}]
		m.anim_t = 0.05
		sprites = m.powerup_sprites(cam)
		check(String(sprites.back()["key"]).begins_with("pickup_%s_" % kind), "a %s is drawn as a %s" % [kind, kind])
		eq(sprites.size(), 3 if kind == "star" else 2, "%s: halo and sprite%s" % [kind, ", and the star's turn" if kind == "star" else ""])
		m.anim_t = 0.2
		eq(m.powerup_sprites(cam).size(), 2, "%s: at rest, halo and sprite only" % kind)
	m.run.pickups = [{"kind": "mushroom", "pos": Vector2(5000, 300), "size": PlatformRun.PICKUP_SIZE}]
	eq(m.powerup_sprites(cam), [], "a pickup far off screen is not drawn")
	m.run.pickups.clear()
	# Every brick of both levels is found again from the pickup it released.
	for level in PlatformLevel.all_levels():
		for tile in level.pickup_blocks:
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var t: Vector2i = tile + d
				if level.at(t.x, t.y) != PlatformLevel.EMPTY:
					continue
				var q := {"kind": level.pickup_blocks[tile], "size": PlatformRun.PICKUP_SIZE,
						"pos": (Vector2(t) + Vector2(0.5, 0.5)) * PlatformLevel.TILE - PlatformRun.PICKUP_SIZE * 0.5}
				eq(Machine.release_block(level, q), {"tile": tile, "toward": d},
						"%s: the %s at %s came out of %s" % [level.level_name, q["kind"], str(t), str(tile)])
	eq(Machine.release_block(PlatformLevel.normal(), {"kind": "star", "pos": Vector2(700, 300),
			"size": PlatformRun.PICKUP_SIZE}), {}, "a pickup next to no brick of its kind has no block")
	# The castle pops in its own colours; a new level starts without cues.
	m.pops.append({"tile": Vector2i(28, 13), "toward": Vector2i.UP, "kind": "mushroom", "pos": Vector2.ZERO, "t": 0.0})
	m.run.start_level(1)
	var cspr: Array = m.powerup_sprites(cam)
	check(not _sprite_named(cspr, "pop_flash_castle").is_empty(), "a castle block pops with the castle flash")
	check(cspr.all(func(s: Dictionary) -> bool: return not String(s["key"]).begins_with("pop_hatch_")),
			"no metal hatch lid is drawn on a castle item block either")
	check(not _sprite_named(m.block_sprites(cam), "castle_block_item").is_empty(),
			"the popped castle block keeps its question-window face")
	m._note_poses(["level_up"], {"left": false, "right": false, "jump": false}, {"level": 0,
			"pos": Vector2.ZERO, "alive": []})
	eq(m.pops.size(), 0, "cues do not carry into the next level")
	m.free()


## The art preview: only by its own flag, with nobody at the keys, the same
## every time - and all five things on screen at once.
func test_machine_2_powerup_preview() -> void:
	var Machine: Script = load("res://scripts/game/machine_2.gd")
	check(Machine.preview_requested(PackedStringArray(["--powerup-art-preview"])), "the preview has its flag")
	check(not Machine.preview_requested(PackedStringArray([]))
			and not Machine.preview_requested(PackedStringArray(["--demo", "--flow-demo"])),
			"and without it there is no preview")
	eq(App.options(PackedStringArray(["--powerup-art-preview"])), App.options(PackedStringArray([])),
			"the game itself does not know the flag")
	var art = PlatformArt.new()
	var a = load(Registry.scene_for(1)).instantiate()
	var b = load(Registry.scene_for(1)).instantiate()
	var signals := [0]
	for m in [a, b]:
		m.preview = true
		for sig in [m.won, m.lost, m.quit_to_arcade]:
			sig.connect(func() -> void: signals[0] += 1)
		m.start(Registry.context(1, false))
	var same := true
	var all_at_once := 0
	for i in 130:
		a._process(0.031)
		b._process(0.007)
		same = same and _run_state(a.run) == _run_state(b.run) and var_to_str(a.pops) == var_to_str(b.pops)
		var kinds: Array = a.run.pickups.map(func(p: Dictionary) -> String: return p["kind"])
		kinds.sort()
		if kinds == ["flower", "mushroom", "star"] and a.run.projectiles.size() == 1 and a.pops.size() == 1:
			all_at_once += 1
			if i == 8:
				var keys: Array = (a.powerup_sprites(0.0) + a.projectile_sprites(0.0) + a.block_sprites(0.0)).map(
						func(s: Dictionary) -> String: return s["key"])
				for want in ["pickup_mushroom_", "pickup_flower_", "pickup_star_", "rivet_",
						"pop_flash_street", "street_block_item_used"]:
					check(keys.any(func(k: String) -> bool: return k.begins_with(want)), "frame 8 draws %s" % want)
				for key in keys:
					check(art.textures.has(key), "%s is a picture of the art" % key)
		eq(a.run.level_index, 0, "the preview stays on the street") if i % 40 == 0 else null
	check(same, "the preview is the same every time, whatever the frame rate")
	check(all_at_once >= 10, "the three pickups, a fireball and the block cue are on screen together")
	eq(a.preview_frame, 130, "one preview frame a frame")
	eq(a.run.lives, PlatformRun.LIVES, "nothing in it costs Neon a life")
	eq(signals[0], 0, "the preview never wins, loses or quits")
	check(not a.done, "it just loops")
	# The same machine without the flag is the ordinary game: nothing staged.
	var plain = load(Registry.scene_for(1)).instantiate()
	plain.start(Registry.context(1, false))
	var fresh = _quiet_run()
	eq(_run_state(plain.run), _run_state(fresh), "a normal start is the standard run")
	for i in 10:
		plain._process(1.0 / 60.0)
		fresh.step(1.0 / 60.0, plain._read_input())
	eq(_run_state(plain.run), _run_state(fresh), "and plays as the standard run does")
	check(plain.run.pickups.is_empty() and plain.run.projectiles.is_empty() and plain.pops.is_empty()
			and not plain.run.flower, "with no staged power-ups")
	for m in [a, b, plain]:
		m.free()


## The mushroom's one-hit shield: an enemy contact with a shield absorbs the
## hit - Neon respawns at the spawn and no life is lost. Without the shield
## the same contact follows the ordinary death path, and a pit always costs
## a life whatever the shield says.
func test_platform_mushroom_shield() -> void:
	var run = _quiet_run()
	check("mushroom" in run, "the run keeps an explicit mushroom shield flag")
	if not ("mushroom" in run):
		return
	# Grow for real first: the shield is the grown state, not a separate mark.
	for e in run.enemies:
		e["alive"] = false
	run.player["pos"] = Vector2(29 * PlatformLevel.TILE + 5.0,
			run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	var grown := false
	for i in 60:
		if run.step(1.0 / 60.0, {"jump": true}).has("bumped"):
			grown = true
			break
	check(grown, "the mushroom brick gives way")
	run.player["pos"] = run.level().stand_pos(29, 11, PlatformRun.PLAYER_SIZE)
	for i in 10:
		if run.step(1.0 / 60.0).has("mushroom"):
			break
	eq(run.mushroom, true, "the mushroom raises the shield")
	eq(run.player["size"], PlatformRun.BIG_PLAYER_SIZE, "and grows Neon's box with him")
	# A side hit with the shield up is absorbed where it would cost a life.
	var spawn = run.level().stand_pos(run.level().spawn.x, run.level().spawn.y,
			PlatformRun.PLAYER_SIZE)
	var side = run.enemies[3]
	side["alive"] = true
	run.player["pos"] = Vector2(side["pos"].x - 10.0, spawn.y + PlatformRun.PLAYER_SIZE.y
			- PlatformRun.BIG_PLAYER_SIZE.y)
	run.player["vel"] = Vector2.ZERO
	var events = run.step(0.05)
	check(events.has("absorbed"), "the shield absorbs the enemy contact")
	check(not events.has("hit"), "an absorbed contact is not a hit")
	check(not events.has("respawn"), "and an absorbed hit never respawns Neon")
	eq(run.lives, PlatformRun.LIVES, "and no life is lost")
	eq(run.mushroom, false, "the shield is used up")
	eq(run.player["size"], PlatformRun.PLAYER_SIZE, "Neon shrinks back at once")
	check(absf(run.player["pos"].x - side["pos"].x) < 64.0,
			"he keeps playing where the blow landed, not at the spawn")
	eq(roundf(run.player["pos"].y), roundf(spawn.y), "his feet stay planted on the ground")
	# The grace right after lets him walk out of the contact unharmed...
	events = run.step(0.05)
	check(not events.has("hit"), "the grace after an absorbed hit keeps him safe")
	eq(run.lives, PlatformRun.LIVES, "and costs nothing during it")
	# ...but a fresh hit once it is over is the ordinary death.
	run.absorb_time = 0.0
	run.player["pos"] = Vector2(side["pos"].x - 10.0, spawn.y)
	run.player["vel"] = Vector2.ZERO
	events = run.step(0.05)
	check(events.has("hit"), "the next hit after the grace is a normal hit")
	eq(run.lives, PlatformRun.LIVES - 1, "and it costs a life")
	# The shield does not stop a fall into a pit.
	run = _quiet_run()
	run.mushroom = true
	run.player["pos"] = Vector2(24 * PlatformLevel.TILE + 5.0, 450.0) # over the first pit
	events = []
	for i in 100:
		events.append_array(run.step(0.05))
		if events.has("fell"):
			break
	check(events.has("fell"), "the shield does not stop a fall")
	eq(run.lives, PlatformRun.LIVES - 1, "and the pit costs a life as usual")


## Assigned bricks release their one pickup once, when hit; the pickup appears
## in adjacent free space, waits there until Neon actually touches it (contact
## is processed every step), and a used brick never releases a second one.
func test_platform_pickup_blocks() -> void:
	var street = PlatformLevel.normal()
	check(street.has_method("pickup_kind"), "the level knows which brick releases what")
	if not street.has_method("pickup_kind"):
		return
	eq(street.pickup_kind(29, 12), "mushroom", "a street brick releases a mushroom")
	eq(street.pickup_kind(59, 10), "flower", "another one releases a fire flower")
	eq(street.pickup_kind(77, 12), "star", "and another one releases a star")
	eq(street.pickup_kind(36, 9), "", "an unassigned brick releases nothing")

	var run = _quiet_run()
	check("pickups" in run, "the run keeps the pickups it has released")
	if not ("pickups" in run):
		return
	# Jumping under the assigned brick from its open underside releases it.
	run.player["pos"] = Vector2(29 * PlatformLevel.TILE + 5.0,
			run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	var released := false
	for i in 60:
		if run.step(1.0 / 60.0, {"jump": true}).has("bumped"):
			released = run.pickups.size() == 1
			break
	check(released, "hitting the brick from below releases its mushroom")
	eq(run.pickups.size(), 1, "exactly one pickup is out")
	var p = run.pickups[0]
	eq(p["kind"], "mushroom", "it is the assigned kind")
	var tile := Vector2i(int(floor((p["pos"].x + p["size"].x * 0.5) / PlatformLevel.TILE)),
			int(floor((p["pos"].y + p["size"].y * 0.5) / PlatformLevel.TILE)))
	check(tile.distance_squared_to(Vector2(29, 12)) == 1.0, "it appears in a tile next to the brick")
	eq(run.level().at(tile.x, tile.y), PlatformLevel.EMPTY, "and only in free space")
	check(not run.player_rect().intersects(run.pickup_rect(p)),
			"the release does not drop it on top of Neon")
	for i in 30:
		run.step(1.0 / 60.0)
	eq(run.pickups.size(), 1, "it waits where it is until Neon touches it")
	check(not run.mushroom, "standing about does not collect it")
	# Bumping the same brick again adds nothing.
	for i in 60:
		if run.step(1.0 / 60.0, {"jump": true}).has("bumped"):
			break
	eq(run.pickups.size(), 1, "a bump of a used brick does not duplicate it")
	# Touching it collects it - on an ordinary later step, not the bump frame.
	run.player["pos"] = run.level().stand_pos(29, 11, PlatformRun.PLAYER_SIZE)
	var events = run.step(1.0 / 60.0)
	check(events.has("mushroom"), "touching it collects the mushroom")
	eq(run.pickups.size(), 0, "and it leaves the run state")
	eq(run.mushroom, true, "the shield is on now")


## Every level offers one mushroom, one flower and one star from distinct,
## reachable bricks: street bricks are head-bumped from their open underside;
## castle bricks stand on ground or on each other, so a side bump releases.
func test_platform_pickup_reachability() -> void:
	var street = PlatformLevel.normal()
	var castle = PlatformLevel.castle()
	if not street.has_method("pickup_kind"):
		check(false, "the level knows which brick releases what")
		return
	for kind in ["mushroom", "flower", "star"]:
		for l in [street, castle]:
			var found: Array = []
			for y in l.height:
				for x in l.width:
					if l.pickup_kind(x, y) == kind:
						found.append(Vector2i(x, y))
			eq(found.size(), 1, "%s: the %s has exactly one brick" % [l.level_name, kind])
			for t in found:
				check(l.at(t.x, t.y) == PlatformLevel.SOLID, "%s: brick %s is solid" % [l.level_name, str(t)])
			# distinct from the other kinds' bricks in this level
			var all := {}
			for y in l.height:
				for x in l.width:
					if l.pickup_kind(x, y) != "":
						all[Vector2i(x, y)] = true
			eq(all.size(), 3, "%s: three distinct pickup bricks" % l.level_name)

	# Scripted natural releases: each brick gives way to ordinary movement.
	# (Walkers are cleared first - this is about bricks, not about enemies.)
	var run = _quiet_run()
	for e in run.enemies:
		e["alive"] = false
	var ground_y: float = run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y
	for case in [
			["mushroom", Vector2(29 * PlatformLevel.TILE + 5.0, ground_y), {"jump": true}],
			["flower", Vector2(59 * PlatformLevel.TILE + 5.0, ground_y), {"jump": true}],
			["star", Vector2(77 * PlatformLevel.TILE + 5.0, ground_y), {"jump": true}]]:
		run.player["pos"] = case[1]
		run.player["vel"] = Vector2.ZERO
		run.step(1.0 / 60.0) # settle on the ground with no key held
		var bumped := false
		for i in 60:
			if run.step(1.0 / 60.0, case[2]).has("bumped"):
				bumped = true
				break
		check(bumped, "the street's %s brick gives way to a jump" % case[0])
		run.step(1.0 / 60.0) # let go of the key before the next case
	eq(run.pickups.size(), 3, "the street's three bricks all release by jumping")
	var kinds := {}
	for p in run.pickups:
		kinds[p["kind"]] = true
	eq([kinds.has("mushroom"), kinds.has("flower"), kinds.has("star")], [true, true, true],
			"all three pickups are out and waiting")

	run = _quiet_run()
	run.debug_advance() # into the castle: its blocks float too, so jumps work here
	for e in run.enemies:
		e["alive"] = false
	for case in [
			["mushroom", Vector2(27 * PlatformLevel.TILE + 5.0, ground_y), {"jump": true}],
			["flower", Vector2(46 * PlatformLevel.TILE + 5.0, ground_y), {"jump": true}],
			["star", Vector2(57 * PlatformLevel.TILE + 5.0, ground_y), {"jump": true}]]:
		run.player["pos"] = case[1]
		run.player["vel"] = Vector2.ZERO
		run.step(1.0 / 60.0) # settle on the ground with no key held
		var bumped := false
		for i in 60:
			if run.step(1.0 / 60.0, case[2]).has("bumped"):
				bumped = true
				break
		check(bumped, "the castle's %s brick releases on a head bump" % case[0])
		run.step(1.0 / 60.0) # let go of the key before the next case
	for p in run.pickups:
		var tile := Vector2i(int(floor((p["pos"].x + p["size"].x * 0.5) / PlatformLevel.TILE)),
				int(floor((p["pos"].y + p["size"].y * 0.5) / PlatformLevel.TILE)))
		eq(run.level().at(tile.x, tile.y), PlatformLevel.EMPTY,
				"the castle's %s waits in free space" % p["kind"])
	# And each one is collected by touching it on a later step.
	for kind in ["mushroom", "flower", "star"]:
		var p = run.pickups.filter(func(q: Dictionary) -> bool: return q["kind"] == kind)[0]
		run.player["pos"] = p["pos"] + Vector2(0.0, 8.0)
		var events = run.step(1.0 / 60.0)
		check(events.has(kind), "touching the castle's %s collects it" % kind)
	eq(run.pickups.size(), 0, "all three are gone from the run state")


## The star: eight seconds of enemy-contact invulnerability, counted down by
## dt. It does not stop a pit, and it never spends the mushroom's shield -
## while it lasts an enemy hit simply passes. When it runs out, ordinary
## damage resumes.
func test_platform_star() -> void:
	var run = _quiet_run()
	check("star_time" in run, "the run keeps the star's remaining seconds")
	if not ("star_time" in run):
		return
	eq(run.star_time, 0.0, "a fresh run has no star")
	# Collecting the street's released star grants eight seconds of it.
	run.player["pos"] = Vector2(77 * PlatformLevel.TILE + 5.0,
			run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	for i in 60:
		if run.step(1.0 / 60.0, {"jump": true}).has("bumped"):
			break
	eq(run.pickups.size(), 1, "the star brick released its star")
	run.player["pos"] = run.level().stand_pos(77, 11, PlatformRun.PLAYER_SIZE)
	var events = run.step(1.0 / 60.0)
	check(events.has("star"), "touching it collects the star")
	eq(run.star_time, 8.0, "the star protects for eight seconds")
	# The timer counts down with dt and stops at zero.
	run.step(0.5)
	eq(run.star_time, 7.5, "dt spends the star's time")
	for i in 20:
		run.step(0.5)
	eq(run.star_time, 0.0, "and it never goes below zero")
	# While it lasts, an enemy touch is nothing at all - and the mushroom's
	# shield stays ready beside it.
	run.star_time = 5.0
	run.mushroom = true
	var spawn = run.level().stand_pos(run.level().spawn.x, run.level().spawn.y,
			PlatformRun.PLAYER_SIZE)
	var side = run.enemies[3]
	run.player["pos"] = Vector2(side["pos"].x - 10.0, spawn.y)
	run.player["vel"] = Vector2.ZERO
	events = run.step(0.05)
	check(not events.has("hit") and not events.has("absorbed"),
			"a star-protected enemy touch is neither a hit nor an absorb")
	eq(run.lives, PlatformRun.LIVES, "and costs nothing")
	eq(run.mushroom, true, "a star-protected collision does not spend the shield")
	check(side["alive"], "the star itself does not squash anyone")
	# When it is gone, the same touch hurts again - with the shield spent,
	# since a shield would absorb it (tested above and in its own test).
	run.mushroom = false
	run.player["pos"] = spawn # step clear of the walker while the star fades
	run.star_time = 0.1
	run.step(0.2)
	eq(run.star_time, 0.0, "the star has run out")
	side = run.enemies[3]
	run.player["pos"] = Vector2(side["pos"].x - 10.0, spawn.y)
	run.player["vel"] = Vector2.ZERO
	events = run.step(0.05)
	check(events.has("hit"), "after the star ends a side hit is ordinary again")
	eq(run.lives, PlatformRun.LIVES - 1, "and costs a life as usual")
	# The star does not protect from pits either.
	run = _quiet_run()
	run.star_time = 8.0
	run.player["pos"] = Vector2(24 * PlatformLevel.TILE + 5.0, 450.0) # over the first pit
	events = []
	for i in 100:
		events.append_array(run.step(0.05))
		if events.has("fell"):
			break
	check(events.has("fell"), "the star does not stop a fall")
	eq(run.lives, PlatformRun.LIVES - 1, "and the pit costs a life as usual")


## The fire flower: F throws one fireball in Neon's last facing direction (a
## fresh press only - holding never streams), it kills a live walker and dies
## with it, and it expires against solid walls, at the level's edges or when
## too many are already flying. Without the flower F does nothing, and the
## flower itself survives respawns and level changes but not a new run.
func test_platform_fire() -> void:
	var run = _quiet_run()
	check("flower" in run, "the run keeps a fire-flower flag")
	check("projectiles" in run, "the run tracks the fireballs in flight")
	if not ("flower" in run and "projectiles" in run):
		return
	eq(run.flower, false, "a new run starts without the flower")
	eq(run.projectiles.size(), 0, "and with no fireballs in flight")

	# Without the flower, F is nothing at all.
	run.step(1.0 / 60.0, {"fire": true})
	run.step(1.0 / 60.0, {})
	eq(run.projectiles.size(), 0, "F without the flower throws nothing")

	# Touching a released flower enables the fire attack.
	run.pickups.append({"kind": "flower", "pos": run.player["pos"] + Vector2(10.0, 8.0),
			"size": PlatformRun.PICKUP_SIZE})
	var events = run.step(1.0 / 60.0)
	check(events.has("flower"), "touching the flower collects it")
	eq(run.flower, true, "and the flower enables fire")

	# A fresh press throws one fireball; holding never streams; a new press throws again.
	events = run.step(1.0 / 60.0, {"fire": true})
	eq(run.projectiles.size(), 1, "a fresh F press throws one fireball")
	run.step(1.0 / 60.0, {"fire": true})
	run.step(1.0 / 60.0, {"fire": true})
	eq(run.projectiles.size(), 1, "holding F does not throw more")
	run.step(1.0 / 60.0, {})
	run.step(1.0 / 60.0, {"fire": true})
	eq(run.projectiles.size(), 2, "and a new press throws again")

	# It flies the way Neon last faced - right when he has not moved at all.
	var shot: Dictionary = run.projectiles[0]
	check(shot["vel"].x > 0.0, "a fireball thrown with no moves yet flies right")
	run.step(1.0 / 60.0, {"left": true})
	run.step(1.0 / 60.0, {"fire": true})
	shot = run.projectiles[run.projectiles.size() - 1]
	check(shot["vel"].x < 0.0, "after walking left the next fireball flies left")

	# At most three fireballs fly at once; the oldest expires to make room.
	run = _quiet_run()
	run.flower = true
	for e in run.enemies:
		e["alive"] = false
	for i in 5:
		run.step(1.0 / 60.0, {"fire": true})
		run.step(1.0 / 60.0, {})
	check(run.projectiles.size() <= 3, "no more than three fireballs live at once")
	eq(run.projectiles.size(), 3, "the oldest expires when the limit is reached")

	# A fireball removes a live walker - and itself with it.
	run = _quiet_run()
	run.flower = true
	for e in run.enemies:
		e["alive"] = false
	var target: Dictionary = run.enemies[0]
	target["alive"] = true
	target["pos"] = run.level().stand_pos(run.level().spawn.x + 3,
			run.level().spawn.y, PlatformRun.ENEMY_SIZE)
	events = []
	run.step(1.0 / 60.0, {"fire": true})
	for i in 40:
		if events.has("zapped"):
			break
		events.append_array(run.step(1.0 / 60.0))
	check(events.has("zapped"), "a fireball hitting a walker is an event")
	check(not target["alive"], "and the walker is gone")
	eq(run.projectiles.size(), 0, "the fireball is gone with it")

	# A solid wall stops a fireball long before the level's edge does.
	run = _quiet_run()
	run.start_level(1) # Bowser's castle: its floating brick at column 46 blocks the shot
	for e in run.enemies:
		e["alive"] = false
	run.flower = true
	# Chest-high with row 11, where the blocks float; on the floor nothing but
	# air lies between Neon and the goal end now.
	run.player["pos"] = Vector2(40 * PlatformLevel.TILE + 5.0, 340.0)
	run.step(1.0 / 60.0, {"fire": true}) # facing right by default
	var farthest := 0.0
	for i in 30:
		if run.projectiles.is_empty():
			break
		farthest = maxf(farthest, (run.projectiles[0]["pos"] as Vector2).x)
		run.step(1.0 / 60.0)
	check(run.projectiles.is_empty(), "a fireball dies against a solid wall")
	check(farthest < 46 * PlatformLevel.TILE,
			"it stops at the floating brick, not at the level's edge")

	# Leaving the level's bounds expires it too.
	run = _quiet_run()
	for e in run.enemies:
		e["alive"] = false
	run.flower = true
	run.step(1.0 / 60.0, {"left": true}) # face left, towards the edge
	run.step(1.0 / 60.0, {"fire": true})
	for i in 60:
		if run.projectiles.is_empty():
			break
		run.step(1.0 / 60.0)
	check(run.projectiles.is_empty(), "a fireball leaving the level expires")

	# The flower persists through a respawn and the level change...
	run = _quiet_run()
	for e in run.enemies:
		e["alive"] = false
	var foe: Dictionary = run.enemies[0]
	foe["alive"] = true
	run.flower = true
	run.player["pos"] = Vector2(foe["pos"].x, foe["pos"].y) # straight into it
	events = []
	for i in 10:
		if events.has("hit"):
			break
		events.append_array(run.step(1.0 / 60.0))
	check(events.has("hit"), "Neon walks into trouble")
	eq(run.flower, true, "a respawn does not take the flower away")
	run.debug_advance()
	eq(run.flower, true, "nor does reaching the next level")
	# ...but a new run starts clean.
	eq(_quiet_run().flower, false, "a new run starts without the flower")

	# Respawning does not turn a held F into a fresh press.
	run = _quiet_run()
	for e in run.enemies:
		e["alive"] = false
	run.flower = true
	run.step(1.0 / 60.0, {"fire": true})
	eq(run.projectiles.size(), 1, "the held key fired once before respawn")
	run._reset_player()
	run.step(1.0 / 60.0, {"fire": true})
	eq(run.projectiles.size(), 1, "holding F through respawn does not fire again")

	# The cabinet itself wires physical F to the fire input.
	var src := FileAccess.get_file_as_string("res://scripts/game/machine_2.gd")
	var fire_line := ""
	for line in src.split("\n"):
		if line.strip_edges().begins_with("\"fire\""):
			fire_line = line
	check(fire_line.contains("KEY_F"), "the cabinet reads physical F as the fire key")


## The three pickups stay three different things: the mushroom grants its
## one-hit shield and nothing else, the flower unlocks F's fireball without
## protecting Neon, and the star times enemy-contact immunity without a shield
## or fire. Each effect belongs to its own pickup alone.
func test_platform_powerups_distinct() -> void:
	# --- The mushroom: a shield - no fire, no immunity.
	var run = _quiet_run()
	for e in run.enemies:
		e["alive"] = false
	run.pickups.append({"kind": "mushroom", "pos": run.player["pos"] + Vector2(10.0, 8.0),
			"size": PlatformRun.PICKUP_SIZE})
	var events: Array = run.step(1.0 / 60.0)
	check(events.has("mushroom"), "touching the mushroom collects it")
	eq([run.mushroom, run.flower, run.star_time > 0.0], [true, false, false],
			"the mushroom grants its shield only")
	for i in 4:
		run.step(1.0 / 60.0, {"fire": i % 2 == 0})
	eq(run.projectiles.size(), 0, "a shielded Neon throws no fireballs")
	var foe: Dictionary = run.enemies[0]
	foe["alive"] = true
	run.player["pos"] = Vector2(foe["pos"].x - 10.0, foe["pos"].y + PlatformRun.ENEMY_SIZE.y - PlatformRun.PLAYER_SIZE.y)
	events = []
	for i in 10:
		if events.has("absorbed"):
			break
		events.append_array(run.step(1.0 / 60.0))
	check(events.has("absorbed"), "the shield absorbs the first walker")
	eq(run.lives, PlatformRun.LIVES, "and that contact costs no life")
	eq(run.mushroom, false, "but it spends the shield")
	# --- The flower: fire - no protection at all.
	run = _quiet_run()
	for e in run.enemies:
		e["alive"] = false
	run.pickups.append({"kind": "flower", "pos": run.player["pos"] + Vector2(10.0, 8.0),
			"size": PlatformRun.PICKUP_SIZE})
	events = run.step(1.0 / 60.0)
	check(events.has("flower"), "touching the flower collects it")
	eq([run.mushroom, run.flower, run.star_time > 0.0], [false, true, false],
			"the flower grants fire only")
	run.step(1.0 / 60.0, {"fire": true})
	eq(run.projectiles.size(), 1, "and a fresh F press throws one fireball with it")
	foe = run.enemies[0]
	foe["alive"] = true
	run.player["pos"] = Vector2(foe["pos"].x - 10.0, foe["pos"].y + PlatformRun.ENEMY_SIZE.y - PlatformRun.PLAYER_SIZE.y)
	events = []
	for i in 10:
		if events.has("hit"):
			break
		events.append_array(run.step(1.0 / 60.0))
	check(events.has("hit"), "the flower does not protect from a walker")
	eq(run.lives, PlatformRun.LIVES - 1, "and that contact costs a life as usual")
	# --- The star: timed immunity - no shield, no fire.
	run = _quiet_run()
	for e in run.enemies:
		e["alive"] = false
	run.pickups.append({"kind": "star", "pos": run.player["pos"] + Vector2(10.0, 8.0),
			"size": PlatformRun.PICKUP_SIZE})
	events = run.step(1.0 / 60.0)
	check(events.has("star"), "touching the star collects it")
	eq([run.mushroom, run.flower], [false, false], "the star grants neither shield nor fire")
	eq(run.star_time, PlatformRun.STAR_TIME, "and starts its clock instead")
	run.step(1.0 / 60.0, {"fire": true})
	eq(run.projectiles.size(), 0, "a starred Neon throws no fireballs either")
	foe = run.enemies[0]
	foe["alive"] = true
	run.player["pos"] = Vector2(foe["pos"].x - 10.0, foe["pos"].y + PlatformRun.ENEMY_SIZE.y - PlatformRun.PLAYER_SIZE.y)
	events = []
	for i in 10:
		if events.has("hit") or events.has("absorbed"):
			break
		events.append_array(run.step(1.0 / 60.0))
	check(not events.has("hit") and not events.has("absorbed"),
			"while the star lasts a walker passes right through Neon")
	eq(run.lives, PlatformRun.LIVES, "and that contact costs nothing")
	# Park the walker while the clock burns down, then let it find him again.
	foe["alive"] = false
	run.player["pos"] = run.level().stand_pos(run.level().spawn.x, run.level().spawn.y,
			PlatformRun.PLAYER_SIZE)
	for i in int(PlatformRun.STAR_TIME / 0.5) + 2:
		run.step(0.5)
	eq(run.star_time, 0.0, "the star's clock runs out")
	foe["alive"] = true
	foe["pos"] = Vector2(run.player["pos"].x + 14.0, run.player["pos"].y + PlatformRun.PLAYER_SIZE.y - PlatformRun.ENEMY_SIZE.y)
	events = run.step(1.0 / 60.0)
	check(events.has("hit"), "once the star ends a walker hurts again")
	eq(run.lives, PlatformRun.LIVES - 1, "and that contact costs a life as usual")


## The cabinet draws a shielded Neon visibly larger: his picture grows in both
## directions while his feet stay on the ground and he stays centred on his
## box - and the run's collision box is untouched at either size. A walker
## absorbed by the shield spends it, and the drawing shrinks back with it.
func test_machine_2_mushroom_growth() -> void:
	var m = load(Registry.scene_for(1)).instantiate()
	m.start(Registry.context(1, false))
	check(m.has_method("neon_sprites"), "the cabinet can list Neon's pictures")
	if not m.has_method("neon_sprites"):
		m.free()
		return
	m.anim_t = 0.0
	var plain: Array = m.neon_sprites(0.0)
	eq(plain.size(), 1, "at rest Neon is one picture")
	eq(plain[0]["tint"], Color.WHITE, "and no status light on him yet")
	var normal_size: Vector2 = plain[0]["size"]
	eq(m.neon_scale(), 1.0, "a fresh run draws Neon his own size")
	var body0: Rect2 = m.run.player_rect()
	eq(roundf(plain[0]["pos"].y + m.NEON_FOOT * m.PX), roundf(body0.end.y),
			"at rest his feet stand on the ground")
	# Collect the street's mushroom for real: bump its brick, then touch it.
	for e in m.run.enemies:
		e["alive"] = false
	m.run.player["pos"] = Vector2(29 * PlatformLevel.TILE + 5.0,
			m.run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	var bumped := false
	for i in 60:
		if m.run.step(1.0 / 60.0, {"jump": true}).has("bumped"):
			bumped = true
			break
	check(bumped, "the mushroom brick gives way")
	m.run.player["pos"] = m.run.level().stand_pos(29, 11, PlatformRun.PLAYER_SIZE)
	var events: Array = []
	for i in 10:
		events.append_array(m.run.step(1.0 / 60.0))
		if events.has("mushroom"):
			break
	check(events.has("mushroom"), "Neon collects the mushroom")
	# The presentation grows - and the collision box grows with it.
	m.anim_t = 0.0
	var big: Array = m.neon_sprites(0.0)
	eq(big.size(), 1, "still one picture while grown")
	check(m.neon_scale() > 1.0, "the shield makes Neon's drawing larger")
	check(big[0]["size"].x > normal_size.x and big[0]["size"].y > normal_size.y,
			"the mushroom draws Neon bigger in both directions")
	var body1: Rect2 = m.run.player_rect()
	eq(roundf(big[0]["pos"].x + big[0]["size"].x * 0.5), roundf(body1.get_center().x),
			"grown, he stays centred on his box")
	eq(roundf(big[0]["pos"].y + m.NEON_FOOT * m.PX * m.neon_scale()), roundf(body1.end.y),
			"and grown, his feet still stand on the ground")
	eq(m.run.player["size"], PlatformRun.BIG_PLAYER_SIZE,
			"the run's collision box grows together with the picture")
	m.run.step(1.0 / 60.0)
	check(m.run.player["on_ground"], "a grown Neon still stands on the floor")
	# The star adds its own light on top of any size.
	m.run.star_time = 5.0
	eq(m.neon_sprites(0.0)[0]["tint"], m.STAR_TINTS[0], "a starred Neon breathes with starlight")
	m.run.star_time = 0.0
	# An absorbed hit spends the shield - and he shrinks back with it, right
	# where the blow landed: no respawn, no life lost.
	var foe: Dictionary = m.run.enemies[3]
	foe["alive"] = true
	var spawn: Vector2 = m.run.level().stand_pos(m.run.level().spawn.x, m.run.level().spawn.y,
			PlatformRun.PLAYER_SIZE)
	m.run.player["pos"] = Vector2(foe["pos"].x - 10.0, spawn.y + PlatformRun.PLAYER_SIZE.y
			- PlatformRun.BIG_PLAYER_SIZE.y)
	m.run.player["vel"] = Vector2.ZERO
	events = m.run.step(0.05)
	check(events.has("absorbed"), "the shield absorbs a walker")
	eq(m.run.mushroom, false, "and is spent by it")
	eq(m.run.lives, PlatformRun.LIVES, "an absorbed hit costs no life")
	eq(m.run.player["size"], PlatformRun.PLAYER_SIZE, "the collision box shrinks back too")
	check(absf(m.run.player["pos"].x - foe["pos"].x) < 64.0,
			"and he stays where the blow landed")
	m.anim_t = 0.0
	var spent: Array = m.neon_sprites(0.0)
	eq(spent[0]["size"], normal_size, "a consumed shield draws Neon his own size again")
	eq(m.neon_scale(), 1.0, "and the scale drops with it")
	m.free()


## The HUD words follow the run: nothing at first; MUSHROOM while its shield
## stands ready, gone once an absorbed hit spends it; FIRE through levels as
## long as the flower is held; and STAR carrying its seconds until they run
## out. All three together keep their fixed order.
func test_machine_2_powerup_hud() -> void:
	var m = load(Registry.scene_for(1)).instantiate()
	m.start(Registry.context(1, false))
	check(m.has_method("status_indicators"), "the cabinet can name the active power-ups")
	if not m.has_method("status_indicators"):
		m.free()
		return
	eq(m.status_indicators(), [], "a fresh run shows no power-up words")
	for e in m.run.enemies:
		e["alive"] = false
	# MUSHROOM: collect the street's mushroom and watch the word come and go.
	m.run.player["pos"] = Vector2(29 * PlatformLevel.TILE + 5.0,
			m.run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	for i in 60:
		if m.run.step(1.0 / 60.0, {"jump": true}).has("bumped"):
			break
	m.run.player["pos"] = m.run.level().stand_pos(29, 11, PlatformRun.PLAYER_SIZE)
	var events: Array = []
	for i in 10:
		events.append_array(m.run.step(1.0 / 60.0))
		if events.has("mushroom"):
			break
	check(events.has("mushroom"), "the mushroom is collected")
	eq(m.status_indicators(), ["MUSHROOM"], "the shield shows as MUSHROOM on the HUD")
	# An absorbed hit spends it - and the word goes with it.
	var foe: Dictionary = m.run.enemies[3]
	foe["alive"] = true
	var spawn: Vector2 = m.run.level().stand_pos(m.run.level().spawn.x, m.run.level().spawn.y,
			PlatformRun.PLAYER_SIZE)
	m.run.player["pos"] = Vector2(foe["pos"].x - 10.0, spawn.y)
	m.run.player["vel"] = Vector2.ZERO
	check(m.run.step(0.05).has("absorbed"), "the shield absorbs a walker")
	eq(m.status_indicators(), [], "a consumed shield is no longer shown")
	# FIRE: the flower's word stays through levels, as the flower itself does.
	m.run.pickups.append({"kind": "flower", "pos": m.run.player["pos"] + Vector2(10.0, 8.0),
			"size": PlatformRun.PICKUP_SIZE})
	check(m.run.step(1.0 / 60.0).has("flower"), "the flower is collected")
	eq(m.status_indicators(), ["FIRE"], "the flower shows as FIRE on the HUD")
	m.run.debug_advance()
	for e in m.run.enemies:
		e["alive"] = false
	eq(m.status_indicators(), ["FIRE"], "and it stays with him into the castle")
	# STAR: its word carries the whole seconds left and leaves when they end.
	m.run.pickups.append({"kind": "star", "pos": m.run.player["pos"] + Vector2(10.0, 8.0),
			"size": PlatformRun.PICKUP_SIZE})
	check(m.run.step(1.0 / 60.0).has("star"), "the star is collected")
	eq(m.status_indicators(), ["FIRE", "STAR 8"], "the star shows as STAR with its seconds")
	for i in 7:
		m.run.step(1.0)
	eq(m.status_indicators(), ["FIRE", "STAR 1"], "and counts the seconds down")
	m.run.step(1.5)
	eq(m.status_indicators(), ["FIRE"], "an expired star is no longer shown")
	# All three at once keep their fixed order.
	m.run.mushroom = true
	m.run.star_time = 3.0
	eq(m.status_indicators(), ["MUSHROOM", "FIRE", "STAR 3"],
			"shield, fire and star read together in one order")
	# The HUD bar itself draws these very words (the cabinet reads its own list).
	var src := FileAccess.get_file_as_string("res://scripts/game/machine_2.gd")
	var in_hud := false
	var drawn := false
	for line in src.split("\n"):
		if line.begins_with("func _draw_hud"):
			in_hud = true
		elif in_hud and line.begins_with("func "):
			in_hud = false
		elif in_hud and line.contains("status_indicators"):
			drawn = true
	check(drawn, "the HUD bar draws the status words")
	m.free()


## The parser records every `B` tile of both levels as block metadata without
## touching either layout: an assigned tile is an item block, every other one
## a breakable brick; nothing else on the map is a block at all.
func test_platform_block_classification() -> void:
	# The layouts are byte-for-byte what they always were.
	eq("\n".join(PlatformLevel.NORMAL_ROWS).md5_text(), "189e4c53bbbb4c8e8ceac77845f75754",
			"the street rows did not change")
	eq("\n".join(PlatformLevel.CASTLE_ROWS).md5_text(), "576ecf7ad9bdeee06a9d26b5ef85392e",
			"the castle rows did not change")

	var street = PlatformLevel.normal()
	check(street.has_method("block_category"), "the level knows which tiles are blocks")
	if not street.has_method("block_category"):
		return
	eq(street.block_category(29, 12), "item", "the brick with an assigned pickup is an item block")
	eq(street.block_category(30, 12), "brick", "its unassigned neighbour is a breakable brick")
	eq(street.block_category(59, 10), "item", "the flower's brick is an item block too")
	eq(street.block_category(77, 12), "item", "and so is the star's")

	# Every `B` of both levels is a block and only a `B`: exactly the assigned
	# tiles are items, everything else solid (ground, pipes) is no block.
	for l in [street, PlatformLevel.castle()]:
		var rows: Array = PlatformLevel.NORMAL_ROWS if l.level_name == "STREET" \
				else PlatformLevel.CASTLE_ROWS
		var b_count := 0
		var items := {}
		for y in rows.size():
			for x in String(rows[y]).length():
				if String(rows[y])[x] == "B":
					b_count += 1
					if l.pickup_kind(x, y) != "":
						items[Vector2i(x, y)] = true
		var seen := {}
		var kinds := {"item": 0, "brick": 0}
		for y in l.height:
			for x in l.width:
				var kind: String = l.block_category(x, y)
				if kind == "":
					continue
				seen[Vector2i(x, y)] = true
				kinds[kind] += 1
				eq(String(rows[y])[x], "B", "%s %s: a block is drawn from a B tile" % [l.level_name, str([x, y])])
				eq(kind, "item" if items.has(Vector2i(x, y)) else "brick",
						"%s %s: the %s matches its pickup assignment" % [l.level_name, str([x, y]), kind])
		eq(seen.size(), b_count, "%s: every B tile is a block and nothing else is" % l.level_name)
		eq(kinds["item"], 3, "%s: three item blocks" % l.level_name)
		check(kinds["brick"] > 0, "%s: some breakable bricks too" % l.level_name)
		for t in items:
			eq(l.block_category(t.x, t.y), "item", "%s: the pickup block %s is an item block" % [l.level_name, str(t)])
		# Ground and pipes are not blocks.
		eq(l.block_category(l.spawn.x + 1, l.spawn.y + 1), "", "the ground under Neon is no block")
		var ground_seen := false
		var pipe_seen := false
		for y in l.height:
			for x in l.width:
				if String(rows[y])[x] == "#" and not ground_seen:
					eq(l.block_category(x, y), "", "%s: ground at %s is no block" % [l.level_name, str([x, y])])
					ground_seen = true
				elif String(rows[y])[x] == "P" and not pipe_seen:
					eq(l.block_category(x, y), "", "%s: the pipe at %s is no block" % [l.level_name, str([x, y])])
					pipe_seen = true


## The run keeps each block's state explicit - intact, used or broken - so
## rendering can ask it directly instead of guessing from other fields.
func test_platform_block_states() -> void:
	var run = _quiet_run()
	check(run.has_method("block_state"), "the run can be asked how a block stands")
	if not run.has_method("block_state"):
		return
	eq(run.block_state(29, 12), "intact", "a fresh item block is intact and hides its power-up")
	eq(run.block_state(30, 12), "intact", "and so is a fresh breakable brick")
	eq(run.block_state(2, 14), "", "the ground Neon stands on is no block at all")

	# Bumping the item block from below releases its mushroom once and spends it.
	run.player["pos"] = Vector2(29 * PlatformLevel.TILE + 5.0,
			run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	for i in 60:
		if run.step(1.0 / 60.0, {"jump": true}).has("bumped"):
			break
	eq(run.pickups.size(), 1, "the mushroom came out")
	eq(run.block_state(29, 12), "used", "and the block is visibly used now")
	for i in 60:
		if run.step(1.0 / 60.0, {"jump": true}).has("bumped"):
			break
	eq(run.pickups.size(), 1, "hitting it again releases nothing more")
	eq(run.block_state(29, 12), "used", "and the block stays used")
	eq(run.block_state(30, 12), "intact", "the brick next to it is untouched by all this")


## A head-bump from below smashes a plain brick: one event, no item, and the
## tile stops being solid for everything in the run. The level's own rows are
## never rewritten - only the run forgets the block.
func test_platform_bricks_break() -> void:
	var run = _quiet_run()

	# A body pressed against the brick's side - level with its own row - is
	# stopped by it but never breaks it.
	run.player["pos"] = Vector2(32 * PlatformLevel.TILE + 8.0,
			12 * PlatformLevel.TILE + (PlatformLevel.TILE - PlatformRun.PLAYER_SIZE.y) * 0.5)
	run.player["vel"] = Vector2.ZERO
	var events: Array = []
	for i in 60:
		events.append_array(run.step(1.0 / 60.0, {"left": true}))
	check(not events.has("block_broken"), "a brick does not break when hit from the side")
	eq(run.block_state(31, 12), "intact", "a side bump leaves the brick intact")

	# A jump that strikes its underside breaks it - once, with one event.
	run = _quiet_run()
	for e in run.enemies:
		e["alive"] = false
	run.player["pos"] = Vector2(30 * PlatformLevel.TILE + 5.0,
			run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	var broken_at := -1
	for i in 60:
		events = run.step(1.0 / 60.0, {"jump": true})
		if events.has("block_broken"):
			broken_at = i
			break
	check(broken_at >= 0, "a head-bump breaks the brick")
	eq(events.count("block_broken"), 1, "and it is one event")
	check(events.has("bumped"), "the bump itself still reads as a bump")
	eq(run.block_state(30, 12), "broken", "the run knows the brick is gone")
	eq(run.pickups.size(), 0, "a broken brick releases no item")

	# It is out of the collision world: the next jump sails through its tile.
	var rose := false
	for i in 90:
		run.step(1.0 / 60.0, {"jump": i % 20 < 8})
		if run.player["pos"].y < 12 * PlatformLevel.TILE - 8.0:
			rose = true
			break
	check(rose, "Neon now rises past the tile where the brick was")

	# Jumping again at the empty space cannot break it twice.
	for i in 60:
		events = run.step(1.0 / 60.0, {"jump": true})
		if events.has("block_broken"):
			break
	check(not events.has("block_broken"), "a broken brick never breaks again")

	# The level data itself is untouched - the break lives in the run only.
	eq(PlatformLevel.normal().at(30, 12), PlatformLevel.SOLID,
			"the static level still has its B tile")


## Only bricks break: ground and pipes stop Neon's head exactly as before,
## with a bump but never a "block_broken", and fireballs cannot break either.
func test_platform_only_bricks_break() -> void:
	var run = _quiet_run()
	for e in run.enemies:
		e["alive"] = false

	# The street's pipes stand at x=52..53, rows 12..14 (row 13 too).
	run.player["pos"] = Vector2(52 * PlatformLevel.TILE + 5.0,
			run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	var events: Array = []
	var bumped := false
	for i in 60:
		events.append_array(run.step(1.0 / 60.0, {"jump": true}))
		if events.has("bumped"):
			bumped = true
			break
	check(bumped, "Neon's head finds the pipe")
	check(not events.has("block_broken"), "a pipe never breaks")
	eq(run.block_state(52, 12), "", "and it was no block to begin with")

	# Ground: jump under a ledge of solid ground - bump, no break.
	run = _quiet_run()
	for e in run.enemies:
		e["alive"] = false
	run.player["pos"] = Vector2(10 * PlatformLevel.TILE + 5.0,
			run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	events = []
	for i in 60:
		events.append_array(run.step(1.0 / 60.0, {"jump": true}))
	check(not events.has("block_broken"), "no jump into plain ground breaks anything")

	# Fireballs break nothing either: a brick hit by fire stays intact and
	# the fireball simply dies against it.
	run = _quiet_run()
	for e in run.enemies:
		e["alive"] = false
	run.flower = true
	run.player["pos"] = Vector2(34 * PlatformLevel.TILE, 12 * PlatformLevel.TILE + 8.0)
	run.facing = -1
	events = []
	for i in 90:
		events.append_array(run.step(1.0 / 60.0, {"fire": i == 0}))
	check(not events.has("block_broken"), "a fireball never breaks a brick")
	eq(run.block_state(31, 12), "intact", "the brick it flew into is still there")
	eq(run.projectiles.size(), 0, "and the fireball died against it")


## Restarting a level - or starting the machine again - puts every block back:
## smashed bricks stand solid once more and spent item blocks hide their
## power-ups again.
func test_platform_block_reset() -> void:
	var run = _quiet_run()
	for e in run.enemies:
		e["alive"] = false

	# Spend the street's mushroom brick and smash its neighbour.
	run.player["pos"] = Vector2(29 * PlatformLevel.TILE + 5.0,
			run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	for i in 60:
		if run.step(1.0 / 60.0, {"jump": true}).has("bumped"):
			break
	eq(run.block_state(29, 12), "used", "the item block is spent")
	run.player["pos"] = Vector2(30 * PlatformLevel.TILE + 5.0,
			run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	run.step(1.0 / 60.0)   # let go of the jump key before jumping again
	for i in 60:
		if run.step(1.0 / 60.0, {"jump": true}).has("block_broken"):
			break
	eq(run.block_state(30, 12), "broken", "the brick is smashed")

	# Restarting the same level restores both - and the tile is solid again.
	run.pickups.clear()
	run.start_level(0)
	eq(run.block_state(29, 12), "intact", "a restarted item block hides its power-up again")
	eq(run.block_state(30, 12), "intact", "and a restarted brick stands again")
	check(run.solid_at(30, 12), "the restarted brick is solid for the physics too")

	# A brand new machine starts with every block intact.
	var fresh = _quiet_run()
	eq(fresh.block_state(29, 12), "intact", "a new run: item blocks intact")
	eq(fresh.block_state(30, 12), "intact", "and bricks intact")

	# Reaching the castle through its goal resets the street's states too.
	run = _quiet_run()
	for e in run.enemies:
		e["alive"] = false
	run.player["pos"] = Vector2(30 * PlatformLevel.TILE + 5.0,
			run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	for i in 60:
		if run.step(1.0 / 60.0, {"jump": true}).has("block_broken"):
			break
	eq(run.block_state(30, 12), "broken", "the street brick is gone")
	run.debug_advance()
	eq(run.level().level_name, "CASTLE", "Neon is in the castle now")
	for t in run.level().blocks:
		eq(run.block_state(t.x, t.y), "intact", "every castle block starts intact %s" % str([t.x, t.y]))


## The castle's blocks float like the street's now: every `B` hangs in row 11
## with open air under it down to the floor, so Neon head-bumps them from below
## and each item block releases exactly its pickup.
func test_platform_castle_blocks_float() -> void:
	for y in PlatformLevel.CASTLE_ROWS.size():
		eq((PlatformLevel.CASTLE_ROWS[y] as String).length(), 80, "castle row %d is 80 characters" % y)
	var bs: Array[int] = []
	var r11 := String(PlatformLevel.CASTLE_ROWS[11])
	for x in 80:
		if r11[x] == "B":
			bs.append(x)
	eq(bs, [26, 27, 28, 46, 56, 57, 58], "row 11 carries exactly the seven floating blocks")
	var castle = PlatformLevel.castle()
	for t in castle.blocks:
		for y in [12, 13, 14]:
			eq(castle.at(t.x, y), PlatformLevel.EMPTY,
					"the air under block %s stays open at row %d" % [str([t.x, t.y]), y])
		eq(castle.at(t.x, 15), PlatformLevel.SOLID, "and the floor is solid under it")
	for kind in ["mushroom", "flower", "star"]:
		var run = _quiet_run()
		run.debug_advance()
		eq(run.level().level_name, "CASTLE", "Neon is in the castle for his %s" % kind)
		for e in run.enemies:
			e["alive"] = false
		var block := Vector2i.ZERO
		for t in run.level().pickup_blocks:
			if run.level().pickup_kind(t.x, t.y) == kind:
				block = t
		run.player["pos"] = Vector2(block.x * PlatformLevel.TILE + 5.0,
				run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
		run.player["vel"] = Vector2.ZERO
		var events: Array = []
		var seen: Array = []
		for i in 60:
			events = run.step(1.0 / 60.0, {"jump": true})
			seen.append_array(events)
			if events.has("bumped"):
				break
		eq(seen.count("bumped"), 1, "the %s block gives exactly one bump to Neon's head" % kind)
		check(not seen.has("block_broken"), "an item block is never smashed")
		eq(run.pickups.size(), 1, "and exactly one pickup appears under it (%s)" % kind)
		if run.pickups.size() == 1:
			eq(String(run.pickups[0]["kind"]), kind, "and it is the %s" % kind)
		eq(run.block_state(block.x, block.y), "used", "the %s block shows itself spent" % kind)
		eq(PlatformLevel.castle().at(block.x, block.y), PlatformLevel.SOLID,
				"the static castle still has its B tile")


## A run for every test that predates Pac-Man's flames: the machine plays on
## with no fire ever thrown (the thrower still exists and hovers along).
func _quiet_run():
	var r = PlatformRun.standard()
	r.flames_on = false
	return r


## Pac-Man throws flames at Neon from the very start of the machine: in the
## street he hovers high up ahead on his cloud and lobs aimed flames down; in
## the castle the Bowser-Pac-Man breathes them in flying level from the right.
## The thrower itself is scenery - drawn only, never touched.
func test_platform_flames() -> void:
	# --- Street start: a thrower takes up its hover, the air is still clear.
	var run = PlatformRun.standard()
	check(run.thrower != null, "the street starts with a hovering thrower")
	eq(run.flames.size(), 0, "no flame flies at the very start")
	eq(run.flame_timer, PlatformRun.FLAME_FIRST, "and the clock is set to the first throw")
	var seen: Array = []
	for i in 84:                                  # 1.4 s of standing about...
		seen.append_array(run.step(1.0 / 60.0))
	eq(run.flames.size(), 0, "nothing has been thrown at 1.4 s")
	check(seen.count("flame_thrown") == 0, "...and nothing was announced either")
	for i in 12:                                  # ... to 1.6 s
		seen.append_array(run.step(1.0 / 60.0))
	eq(run.flames.size(), 1, "the first flame flies at 1.6 s")
	eq(seen.count("flame_thrown"), 1, "and its throw was announced once")

	# The street flame is aimed: it points from the thrower's centre at Neon's
	# own and travels at FLAME_AIMED_SPEED.
	var f: Dictionary = run.flames[0]
	var aim: Vector2 = run.player_rect().get_center() \
			- (run.thrower["pos"] + PlatformRun.THROWER_SIZE * 0.5)
	check(f["vel"].normalized().distance_to(aim.normalized()) < 0.01,
			"the flame flies at where Neon stands")
	check(absf(f["vel"].length() - PlatformRun.FLAME_AIMED_SPEED) < 0.01,
			"at the aimed speed")

	# --- Standing still in the open street costs a life to a flame; the
	# respawn clears the air and re-sets the clock.
	run = PlatformRun.standard()
	seen = []
	var t := 0.0
	while t < 6.0 and not seen.has("respawn"):
		seen.append_array(run.step(1.0 / 60.0))
		t += 1.0 / 60.0
	check(seen.has("flame_hit"), "a flame finds a Neon who never moves")
	check(seen.has("respawn"), "and it costs him a whole life")
	eq(run.lives, PlatformRun.LIVES - 1, "one life gone")
	eq(run.flames.size(), 0, "the respawn clears the flames away")
	eq(run.flame_timer, PlatformRun.FLAME_FIRST, "and re-sets the throw clock")

	# --- The star lets that very rain of fire pass right through him.
	run = PlatformRun.standard()
	run.star_time = 8.0
	seen = []
	for i in int(6.0 * 60):
		seen.append_array(run.step(1.0 / 60.0))
	check(not seen.has("flame_hit"), "the star keeps the flames off Neon")
	eq(run.lives, PlatformRun.LIVES, "and no flame costs him a life")

	# --- A mushroom shield eats one flame and shrinks him where he stands.
	run = PlatformRun.standard()
	run.mushroom = true
	while run.flames.is_empty():                  # wait for the first throw...
		run.step(1.0 / 60.0)
	run.flame_timer = 999.0                       # ...and keep the air to just it
	seen = []
	t = 0.0
	while t < 8.0 and not seen.has("flame_hit"):
		seen.append_array(run.step(1.0 / 60.0))
		t += 1.0 / 60.0
	check(seen.has("absorbed"), "the shield absorbs the flame")
	eq(run.lives, PlatformRun.LIVES, "an absorbed flame costs no life of its own")
	check(not run.mushroom, "and the mushroom is used up")
	eq(run.flames.size(), 0, "the eaten flame is gone")

	# --- Never more than MAX_FLAMES in the air at once - over a slow rain...
	run = PlatformRun.standard()
	var peak := 0
	for i in int(20.0 * 60):
		run.star_time = maxf(run.star_time, 1.0)  # keep him alive under it
		run.step(1.0 / 60.0)
		peak = maxi(peak, run.flames.size())
	check(peak <= PlatformRun.MAX_FLAMES, "never more than %d flames at once" % PlatformRun.MAX_FLAMES)

	# ...and over a forced one: demand a flame every step and the oldest still
	# gives way to the newest.
	run = PlatformRun.standard()
	peak = 0
	for i in int(20.0 * 60):
		run.star_time = maxf(run.star_time, 1.0)
		run.flame_timer = -1.0                    # the clock begs for a throw now
		run.step(1.0 / 60.0)
		peak = maxi(peak, run.flames.size())
	eq(peak, PlatformRun.MAX_FLAMES, "the cap bites: never more than MAX_FLAMES fly")

	# --- Castle: no thrower - the boss breathes its flames itself, low-low-
	# high on a fixed pattern, flying level left at FLAME_LEVEL_SPEED.
	run = PlatformRun.standard()
	run.start_level(1)
	check(run.thrower == null, "the castle has no hovering thrower")
	var floor_y := float(run.level().goal.y + 1) * PlatformLevel.TILE
	var heights: Array = []
	for i in int(12.0 * 60):
		run.star_time = maxf(run.star_time, 1.0)  # stand under the breath alive
		var before: int = run.flames.size()
		run.step(1.0 / 60.0)
		if run.flames.size() > before:            # a fresh flame just left the boss
			var nf: Dictionary = run.flames[run.flames.size() - 1]
			heights.append(floor_y - (nf["pos"] + PlatformRun.FLAME_SIZE * 0.5).y)
			eq(nf["vel"], Vector2(-PlatformRun.FLAME_LEVEL_SPEED, 0.0),
					"a castle flame flies level left")
			if heights.size() == 3:
				break
	check(heights.size() == 3, "three flames were breathed in twelve seconds")
	check(absf(heights[0] - PlatformRun.CASTLE_FLAME_LOW) < 0.01 \
			and absf(heights[1] - PlatformRun.CASTLE_FLAME_LOW) < 0.01,
			"the first two flames skim the castle floor")
	check(absf(heights[2] - PlatformRun.CASTLE_FLAME_HIGH) < 0.01, "the third flies high")

	# Once Pac-Man is caught out of it, the breath stops with the boss.
	run.boss["alive"] = false
	seen = []
	for i in int(10.0 * 60):
		run.star_time = maxf(run.star_time, 1.0)
		seen.append_array(run.step(1.0 / 60.0))
	check(not seen.has("flame_thrown"), "a fallen boss breathes no more flames")

	# --- A low flame can be jumped: a leap started when it is 120 px away
	# lets it pass under his feet.
	run = PlatformRun.standard()
	run.start_level(1)
	var jumped := false
	var leapt_flame: Dictionary = {}
	seen = []
	for i in int(15.0 * 60):
		var input := {}
		if not jumped:
			for cand in run.flames:
				var c: Vector2 = cand["pos"] + PlatformRun.FLAME_SIZE * 0.5
				var low: bool = absf(c.y - (floor_y - PlatformRun.CASTLE_FLAME_LOW)) < 1.0
				if low and c.x > run.player_rect().get_center().x \
						and c.x <= run.player_rect().get_center().x + 120.0 \
								+ PlatformRun.FLAME_LEVEL_SPEED / 60.0:
					input = {"jump": true}
					jumped = true
					leapt_flame = cand
					break
		seen.append_array(run.step(1.0 / 60.0, input))
		if jumped and not leapt_flame.is_empty() \
				and leapt_flame["pos"].x + PlatformRun.FLAME_SIZE.x < run.player_rect().position.x:
			break                                 # the leapt flame flew on past him
	check(jumped, "a low flame came within jumping reach")
	check(not seen.has("flame_hit"), "the jump clears the low flame")
	eq(run.lives, PlatformRun.LIVES, "and costs nothing")

	# --- Fire ignores masonry: a flame flies straight through solid ground;
	# only its own clock (or leaving the level) ends it.
	run = PlatformRun.standard()
	var buried := Vector2(run.player["pos"].x + 100.0, run.level().bottom_px() - 16.0)
	run.flames.append({"pos": buried, "vel": Vector2(300.0, 0.0),
			"size": PlatformRun.FLAME_SIZE, "age": 0.0})
	check(run.solid_at(int((buried.x + 7.0) / PlatformLevel.TILE), int(buried.y / PlatformLevel.TILE)),
			"the flame starts buried in solid ground")
	run.step(1.0 / 60.0)
	eq(run.flames.size(), 1, "a solid tile does not stop a flame")
	check(absf((run.flames[0]["pos"] - buried).x - 300.0 / 60.0) < 0.01,
			"and it keeps flying through it")

	# --- The drawing: the cabinet can say where it put each flame
	# and the thrower on screen.
	var m = load(Registry.scene_for(1)).instantiate()
	m.start(Registry.context(1, false))
	check(m.has_method("flame_rects") and m.has_method("thrower_sprite_rect"),
			"the cabinet can list where the flames are drawn")
	m.run.flames.append({"pos": Vector2(400.0, 300.0), "vel": Vector2.ZERO,
			"size": PlatformRun.FLAME_SIZE, "age": 0.0})
	var rects: Array = m.flame_rects(100.0)
	eq(rects.size(), 1, "one flame in the air, one screen rect")
	if rects.size() == 1:
		eq(rects[0], Rect2(Vector2(300.0, 300.0), PlatformRun.FLAME_SIZE),
				"at the flame's position less the camera")
	var tr: Rect2 = m.thrower_sprite_rect(100.0)
	eq(tr.size, PlatformRun.THROWER_SIZE, "the thrower has its screen box too")
	if m.run.thrower != null:
		eq(tr.position, m.run.thrower["pos"] - Vector2(100.0, 0.0),
				"and it sits where the run's thrower hovers")
	m.free()


## Pac-Man's fire as the cabinet draws it: the street thrower on his storm
## cloud (idle chomp, throw pose), his flames painted every eighth of a turn,
## and the castle boss's fire-breath frame - all at the run's own positions.
func test_machine_2_pac_fire_art() -> void:
	var art = PlatformArt.new()
	# The thrower: three idle frames and a throw, both ways, plainly Pac-Man.
	var poses: Array = []
	for f in PlatformArt.THROWER_FRAMES:
		poses.append("idle_%d" % f)
	poses.append("throw")
	for pose in poses:
		var right: Image = art.images.get("pac_thrower_%s_r" % pose)
		var left: Image = art.images.get("pac_thrower_%s_l" % pose)
		check(right != null and left != null, "the thrower's %s pose faces both ways" % pose)
		if right == null or left == null:
			continue
		eq(right.get_size(), PlatformArt.THROWER_ART, "thrower %s: picture size" % pose)
		var mirror: Image = right.duplicate()
		mirror.flip_x()
		eq(mirror.get_data(), left.get_data(), "thrower %s: left is right mirrored" % pose)
		for c in [PlatformArt.PAC[0], PlatformArt.PAC[1], PlatformArt.PAC[2], PlatformArt.OUT]:
			check(_has_colour(right, c), "thrower %s: Pac-Man's yellow tones in a dark line" % pose)
		check(_has_colour(right, PlatformArt.STORM[0]) and _has_colour(right, PlatformArt.STORM_RIM),
				"thrower %s: on a violet storm cloud with a neon rim" % pose)
		var anchor := Vector2i(PlatformArt.THROWER_PAC) - Vector2i(3, 0)
		var at: Color = right.get_pixelv(anchor)
		check(at.a == 1.0 and at.r > 0.8 and at.g > 0.5 and at.b < 0.5,
				"thrower %s: Pac-Man's yellow disc sits on THROWER_PAC" % pose)
	check(art.images["pac_thrower_idle_0_r"].get_data() != art.images["pac_thrower_idle_1_r"].get_data(),
			"the thrower's idle is animated")
	check(art.images["pac_thrower_throw_r"].get_data() != art.images["pac_thrower_idle_0_r"].get_data(),
			"and its throw is a pose of its own")
	check(_has_colour(art.images["pac_thrower_throw_r"], PlatformArt.FLAME_RED),
			"the throw shows fire in his mouth")
	# The flames: every frame in every direction, yellow, maroon-lined, and
	# nothing like Neon's orange rivets.
	for f in PlatformArt.FLAME_FRAMES:
		for d in PlatformArt.FLAME_DIRS:
			var key := "pac_flame_%d_%d" % [f, d]
			var img: Image = art.images.get(key)
			check(img != null, "%s is drawn" % key)
			if img == null:
				continue
			eq(img.get_size(), PlatformArt.FLAME_ART, "%s: picture size" % key)
			check(_has_colour(img, PlatformArt.PAC[0]) and _has_colour(img, PlatformArt.FLAME_OUT),
					"%s: Pac-Man's yellow in a maroon line" % key)
			check(not _has_colour(img, PlatformArt.LAVA[1]) and not _has_colour(img, PlatformArt.LAVA[2]),
					"%s: none of the orange of Neon's fireballs" % key)
			var head := Vector2i(PlatformArt.flame_head(d).floor())
			check(img.get_pixelv(head).a > 0.0, "%s: its head is where flame_head says" % key)
	for i in 2:
		check(not _has_colour(art.images["rivet_%d_r" % i], PlatformArt.PAC[0]),
				"Neon's rivet %d has none of Pac-Man's yellow" % i)
	check(art.images["pac_flame_0_0"].get_data() != art.images["pac_flame_1_0"].get_data(),
			"a flame flickers")
	eq(PlatformArt.flame_dir(Vector2(200, 0)), 0, "a flame flying right is painted right")
	eq(PlatformArt.flame_dir(Vector2(0, 200)), 2, "down is a quarter turn")
	eq(PlatformArt.flame_dir(Vector2(-210, 0)), 4, "left is half a turn")
	eq(PlatformArt.flame_dir(Vector2(0, -50)), 6, "up is three quarters")
	eq(PlatformArt.flame_dir(Vector2(-140, 150)), 3, "down-left is three eighths")
	# The boss's fire breath: one more frame of the same keep.
	var breath: Image = art.images.get("boss_breath")
	check(breath != null, "the boss has a fire-breath frame")
	if breath != null:
		eq(breath.get_size(), PlatformArt.BOSS_SIZE, "the breath frame is the boss's size")
		check(_has_colour(breath, PlatformArt.PAC[0]) and _has_colour(breath, PlatformArt.FLAME_RED),
				"Pac-Man's face with fire in its mouth")
		check(breath.get_data() != art.images["boss_2"].get_data(), "and not just the wide mouth")

	# The cabinet: the thrower drawn on the run's thrower box, facing Neon.
	var m = load(Registry.scene_for(1)).instantiate()
	m.start(Registry.context(1, false))
	var idle := {"left": false, "right": false, "jump": false, "fire": false}
	var cam := 100.0
	var ts: Array = m.thrower_sprites(cam)
	eq(ts.size(), 1, "the street thrower is drawn")
	if ts.size() == 1:
		check(ts[0]["key"].begins_with("pac_thrower_idle_"), "idle at the start")
		check(ts[0]["key"].ends_with("_l"), "facing Neon, who is behind him")
		var centre: Vector2 = ts[0]["pos"] + PlatformArt.THROWER_PAC * PlatformArt.PX
		check(centre.distance_to(m.thrower_sprite_rect(cam).get_center()) <= 1.0,
				"Pac-Man's disc is centred on the run's thrower box")
		eq(ts[0]["pos"], ts[0]["pos"].round(), "on whole pixels")
	m.run.thrower["pos"].x = m.run.player["pos"].x - 300.0
	check(m.thrower_sprites(cam)[0]["key"].ends_with("_r"), "once Neon is past him he turns round")
	m.run.thrower["pos"].x = m.run.player["pos"].x + 360.0
	m._age_poses(0.2)
	check(m.thrower_sprites(cam)[0]["key"] != ts[0]["key"], "his idle moves on with the clock")
	# The throw pose follows a "flame_thrown".
	m.run.flame_timer = 0.001
	m._play(1.0 / 60.0, idle)
	eq(m.run.flames.size(), 1, "a flame was thrown")
	check(m.thrower_sprites(cam)[0]["key"].begins_with("pac_thrower_throw_"),
			"and he gapes for the throw")
	m._age_poses(Machine2.THROW_POSE_TIME)
	check(m.thrower_sprites(cam)[0]["key"].begins_with("pac_thrower_idle_"),
			"a moment later he chomps on idle again")
	# The flames: one picture each, head on the run's flame box, facing its flight.
	m.run.flames.clear()
	m.run.flames.append({"pos": Vector2(400.0, 300.0), "vel": Vector2(-140.0, 150.0),
			"size": PlatformRun.FLAME_SIZE, "age": 0.0})
	m.run.flames.append({"pos": Vector2(901.0, 457.5), "vel": Vector2(-210.0, 0.0),
			"size": PlatformRun.FLAME_SIZE, "age": 0.0})
	var fs: Array = m.flame_sprites(cam)
	var rects: Array = m.flame_rects(cam)
	eq(fs.size(), 2, "every flame is drawn")
	for i in mini(fs.size(), rects.size()):
		var dir: int = PlatformArt.flame_dir(m.run.flames[i]["vel"])
		check(fs[i]["key"].begins_with("pac_flame_") and fs[i]["key"].ends_with("_%d" % dir),
				"flame %d is painted flying its way (%s)" % [i, fs[i]["key"]])
		var head: Vector2 = fs[i]["pos"] + PlatformArt.flame_head(dir) * PlatformArt.PX
		check(head.distance_to(rects[i].get_center()) <= 1.0,
				"flame %d: its head on the centre of the run's flame box" % i)
		eq(fs[i]["pos"], fs[i]["pos"].round(), "flame %d on whole pixels" % i)
	# The castle: no thrower; a breathed flame opens the boss's fiery mouth.
	m.run.start_level(1)
	eq(m.thrower_sprites(cam), [], "no thrower is drawn in the castle")
	m._age_poses(1.0)
	check(m.boss_sprite()["key"] != "boss_breath", "the boss is not breathing yet")
	m.run.flame_timer = 0.001
	m._play(1.0 / 60.0, idle)
	eq(m.boss_sprite()["key"], "boss_breath", "a breathed flame shows in the boss's mouth")
	eq(m.throw_pose, 0.0, "and not on a thrower that is not there")
	m._age_poses(Machine2.BREATH_TIME)
	check(m.boss_sprite()["key"] != "boss_breath", "only for a moment")
	m.boss_breath = Machine2.BREATH_TIME
	m.boss_flash = Machine2.BOSS_FLASH_TIME
	eq(m.boss_sprite()["key"], "boss_2", "a fireball's hit flare wins over the breath")
	m.free()


## Pac-Man's flames sound: a whoosh when one is thrown, a sizzle when one
## lands on Neon - alongside his hit or shield cue - each kept apart by the
## cue gap.
func test_machine_2_flame_cues() -> void:
	var whoosh: AudioStreamWAV = Machine2.cue_stream("whoosh")
	var sizzle: AudioStreamWAV = Machine2.cue_stream("sizzle")
	check(whoosh != null and sizzle != null, "both flame cues have a sound")
	if whoosh == null or sizzle == null:
		return
	check(whoosh.data != Machine2.cue_stream("fireball").data, "the whoosh is not Neon's fireball")
	check(_low_share(sizzle) <= 0.25, "the sizzle hisses above the bass (%.2f)" % _low_share(sizzle))
	check(float(whoosh.data.size()) / 2.0 / Sound.RATE <= 0.4
			and float(sizzle.data.size()) / 2.0 / Sound.RATE <= 0.4, "both are short")
	var m = load(Registry.scene_for(1)).instantiate()
	m.start(Registry.context(1, false))
	var idle := {"left": false, "right": false, "jump": false, "fire": false}
	m._sound_events(["flame_thrown"])
	eq(int(m.cue_counts.get("whoosh", 0)), 1, "a thrown flame whooshes")
	m._sound_events(["flame_thrown"])
	eq(int(m.cue_counts.get("whoosh", 0)), 1, "two throws inside the gap whoosh once")
	m._sound_events(["flame_hit", "hit"])
	eq(int(m.cue_counts.get("sizzle", 0)), 1, "a flame on Neon sizzles")
	eq(int(m.cue_counts.get("hurt", 0)), 1, "alongside his hurt cue")
	# A real throw and a real hit through steps of play.
	m._cue_clock += Machine2.CUE_GAP
	m.run.flame_timer = 0.001
	m._play(1.0 / 60.0, idle)
	eq(int(m.cue_counts.get("whoosh", 0)), 2, "a thrown flame in play whooshes")
	m._cue_clock += Machine2.CUE_GAP
	m.run.mushroom = true
	m.run.flames.clear()
	m.run.flames.append({"pos": m.run.player_rect().get_center() - PlatformRun.FLAME_SIZE * 0.5,
			"vel": Vector2.ZERO, "size": PlatformRun.FLAME_SIZE, "age": 0.0})
	m._play(1.0 / 60.0, idle)
	eq(int(m.cue_counts.get("sizzle", 0)), 2, "a flame eaten by the shield sizzles too")
	m._cue_clock += Machine2.CUE_GAP
	m.run.flames.append({"pos": m.run.player_rect().get_center() - PlatformRun.FLAME_SIZE * 0.5,
			"vel": Vector2.ZERO, "size": PlatformRun.FLAME_SIZE, "age": 0.0})
	m.run.absorb_time = 0.0
	var hurts := int(m.cue_counts.get("hurt", 0))
	m._play(1.0 / 60.0, idle)
	eq(int(m.cue_counts.get("sizzle", 0)), 3, "a flame that costs a life sizzles")
	eq(int(m.cue_counts.get("hurt", 0)), hurts + 1, "with the hurt cue alongside")
	m.free()


## A brick that stands on solid ground cannot be head-bumped, so a side-bump
## breaks it - one event, no item, no life lost - while the item block stacked
## on it keeps its power-up and a restart puts the brick back. No shipped level
## has such a brick any more (all blocks float), so this test builds its own.
func test_platform_castle_side_break() -> void:
	var rows := [
		"................",
		"................",
		"................",
		".....B..........",   # the item block, stacked on the brick
		"..S..B..........",   # a plain brick standing on solid ground
		"################",
	]
	var run = _quiet_run()
	run.levels = [PlatformLevel._parse(rows, "TEST", {Vector2i(5, 3): "mushroom"})]
	run.start_level(0)
	eq(run.level().level_name, "TEST", "Neon is in the test hall")
	var brick := Vector2i(5, 4)   # an unassigned B with ground under it
	eq(String(rows[brick.y])[brick.x], "B", "the fixed layout has a B there")
	eq(run.level().block_category(brick.x, brick.y), "brick", "and it is a breakable brick")
	eq(run.level().pickup_kind(brick.x, brick.y), "", "with no pickup assigned")
	eq(run.level().at(brick.x, brick.y + 1), PlatformLevel.SOLID,
			"it stands on solid ground: no head-bump can ever reach it")
	eq(run.block_state(brick.x, brick.y), "intact", "it starts intact")

	# Neon walks along the floor straight into its left side.
	var lives_before: int = run.lives
	run.player["pos"] = Vector2(2 * PlatformLevel.TILE + 5.0,
			run.level().stand_pos(0, 4, PlatformRun.PLAYER_SIZE).y)
	run.player["vel"] = Vector2.ZERO
	var events: Array = []
	var seen: Array = []
	for i in 60:
		events = run.step(1.0 / 60.0, {"right": true})
		seen.append_array(events)
		if events.has("block_broken"):
			break
	eq(events.count("block_broken"), 1, "the side-bump breaks the brick with one event")
	eq(seen.count("block_broken"), 1, "and nothing broke before Neon touched it")
	check(not seen.has("bumped"), "it was a side-bump, not a head-bump")
	eq(run.block_state(brick.x, brick.y), "broken", "the run knows the brick is gone")
	check(not run.solid_at(brick.x, brick.y), "and it is out of the collision world")
	eq(run.pickups.size(), 0, "a side-broken brick releases no item")
	eq(run.lives, lives_before, "and it costs no life")
	check(not seen.has("hit") and not seen.has("fell"), "nothing hurt Neon on the way")
	eq(run.block_state(5, 3), "intact", "the item block stacked on it still hides its mushroom")
	eq(PlatformLevel._parse(rows, "TEST", {}).at(brick.x, brick.y), PlatformLevel.SOLID,
			"the static map still has its B tile")

	# Restarting the level stands the brick up again.
	run.start_level(0)
	eq(run.block_state(brick.x, brick.y), "intact", "a restarted brick stands again")
	check(run.solid_at(brick.x, brick.y), "and is solid for the physics too")


## The cabinet draws every block with the art API's own picture for its kind
## and state - never the generic metal tile - and stops drawing a brick that
## has been smashed.
func test_machine_2_block_sprites() -> void:
	var m = load(Registry.scene_for(1)).instantiate()
	m.start(Registry.context(1, false))
	check(m.has_method("block_sprites"), "the cabinet can list the block pictures")
	if not m.has_method("block_sprites"):
		m.free()
		return
	var art = PlatformArt.new()

	# The street: item blocks and bricks each get their own picture.
	var sprites: Array = m.block_sprites(0.0)
	var at := {}
	for s in sprites:
		at[s["pos"]] = s["key"]
	eq(at.get(Vector2(29, 12) * PlatformLevel.TILE, ""), "street_block_item",
			"the hidden item block is drawn as an item block")
	eq(at.get(Vector2(30, 12) * PlatformLevel.TILE, ""), "street_block_brick",
			"a breakable brick is drawn as a cracked brick")
	for s in sprites:
		check(String(s["key"]).ends_with("_block_item") or String(s["key"]).ends_with("_block_item_used") \
				or String(s["key"]).ends_with("_block_brick"),
				"%s is one of the block pictures" % s["key"])
		check(art.textures.has(s["key"]), "%s is a picture of the art" % s["key"])

	# A spent item block changes its picture; a smashed brick loses it.
	for e in m.run.enemies:
		e["alive"] = false
	m.run.player["pos"] = Vector2(29 * PlatformLevel.TILE + 5.0,
			m.run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	for i in 60:
		if m.run.step(1.0 / 60.0, {"jump": true}).has("bumped"):
			break
	m.run.player["pos"] = Vector2(30 * PlatformLevel.TILE + 5.0,
			m.run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	m.run.step(1.0 / 60.0)   # let go of the jump key before jumping again
	for i in 60:
		if m.run.step(1.0 / 60.0, {"jump": true}).has("block_broken"):
			break
	at = {}
	for s in m.block_sprites(0.0):
		at[s["pos"]] = s["key"]
	eq(at.get(Vector2(29, 12) * PlatformLevel.TILE, ""), "street_block_item_used",
			"the spent item block shows its used picture")
	check(not at.has(Vector2(30, 12) * PlatformLevel.TILE),
			"a smashed brick is not drawn at all")

	# The castle draws its blocks in castle colours.
	m.run.start_level(1)
	var castle_keys := {}
	for s in m.block_sprites(0.0):
		castle_keys[s["key"]] = true
	check(castle_keys.values().size() > 0, "the castle has blocks on screen")
	for key in castle_keys:
		check(String(key).begins_with("castle_block_"), "%s is a castle block picture" % key)
	m.free()


## The cue on an item block that just let its power-up go flashes the panel
## and lifts the pickup - but the generic metal hatch lid does not belong to
## the question-window block: it must never be drawn there.
func test_machine_2_item_pop_no_hatch() -> void:
	var m = load(Registry.scene_for(1)).instantiate()
	m.start(Registry.context(1, false))
	for e in m.run.enemies:
		e["alive"] = false
	m.run.player["pos"] = Vector2(29 * PlatformLevel.TILE + 5.0,
			m.run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	var popped_at := -1
	for i in 8:
		m._age_poses(1.0 / 60.0)
		m._play(1.0 / 60.0, {"left": false, "right": false, "jump": i >= 1 and i <= 3, "fire": false})
		if popped_at < 0 and not m.pops.is_empty():
			popped_at = i
	check(popped_at >= 0, "the item block shows its cue on the release")
	var keys: Array = m.powerup_sprites(0.0).map(func(s: Dictionary) -> String: return s["key"])
	check(keys.any(func(k: String) -> bool: return k.begins_with("pop_flash_street")),
			"the block's panel still flashes")
	check(not keys.any(func(k: String) -> bool: return k.begins_with("pop_hatch_")),
			"no metal hatch lid is drawn on an item block")
	check(keys.any(func(k: String) -> bool: return k.ends_with("_glow")),
			"the rising pickup keeps its halo effect")

	# And the same in the castle.
	m.run.start_level(1)
	m.pops.append({"tile": Vector2i(28, 13), "toward": Vector2i.UP, "kind": "mushroom",
			"pos": Vector2.ZERO, "t": 0.0})
	keys = m.powerup_sprites(0.0).map(func(s: Dictionary) -> String: return s["key"])
	check(keys.any(func(k: String) -> bool: return k == "pop_flash_castle"),
			"the castle block flashes in its own colour")
	check(not keys.any(func(k: String) -> bool: return k.begins_with("pop_hatch_")),
			"and no hatch lid there either")
	m.free()


## The block-feature preview (`--block-feature-preview`): its own flag, inert in the
## game, and a fixed little stage that shows all four block states - an intact item
## block with its power-up still hidden, the same block spent after the bump, an
## intact cracked brick, and nothing where it was after the smash. The same movie at
## any frame rate, in both themes' art.
func test_machine_2_block_feature_preview() -> void:
	var Machine: Script = load("res://scripts/game/machine_2.gd")
	if not (Machine.has_script_method("block_feature_preview_requested")
			and ["BLOCK_PREVIEW_FRAMES", "BLOCK_PREVIEW_ITEM", "BLOCK_PREVIEW_BRICK"]
					.all(func(c: String) -> bool: return Machine.get_script_constant_map().has(c))):
		check(false, "the machine exposes the block-feature preview flag and demo stage")
		return
	check(Machine.block_feature_preview_requested(PackedStringArray(["--block-feature-preview"])),
			"the block preview has its own flag")
	check(not Machine.block_feature_preview_requested(PackedStringArray([]))
			and not Machine.block_feature_preview_requested(
					PackedStringArray(["--powerup-art-preview", "--demo", "--flow-demo"])),
			"and without it there is no block preview")
	eq(App.options(PackedStringArray(["--block-feature-preview"])), App.options(PackedStringArray([])),
			"the game itself does not know the flag")
	var art = PlatformArt.new()
	for theme in ["street", "castle"]:
		var a = load(Registry.scene_for(1)).instantiate()
		var b = load(Registry.scene_for(1)).instantiate()
		var signals := [0]
		for m in [a, b]:
			m.block_preview = true
			m.block_preview_theme = theme
			for sig in [m.won, m.lost, m.quit_to_arcade]:
				sig.connect(func() -> void: signals[0] += 1)
			m.start(Registry.context(1, false))
		var item: Vector2i = Machine.BLOCK_PREVIEW_ITEM
		var brick: Vector2i = Machine.BLOCK_PREVIEW_BRICK
		eq(a.run.level().block_category(item.x, item.y), "item", "%s: the stage has an item block" % theme)
		eq(a.run.level().block_category(brick.x, brick.y), "brick", "%s: and a breakable brick" % theme)
		var intact_item := PlatformArt.block_sprite_key(theme, "item")
		var used_item := PlatformArt.block_sprite_key(theme, "item", true)
		var brick_key := PlatformArt.block_sprite_key(theme, "brick")
		for key in [intact_item, used_item, brick_key]:
			check(art.textures.has(key), "%s: %s is a picture of the art" % [theme, key])
		# Frame 0: both blocks stand intact and the item block's power-up stays hidden.
		var keys0: Array = a.block_sprites(0.0).map(func(s: Dictionary) -> String: return s["key"])
		check(keys0.has(intact_item), "%s: the movie opens on an intact question-window block" % theme)
		check(keys0.has(brick_key), "%s: and an intact cracked brick" % theme)
		check(not keys0.has(used_item), "%s: nothing spent before the first hit" % theme)
		eq(a.run.pickups.size(), 0, "%s: the item block's power-up is hidden at the start" % theme)
		check(a.run.level().pickup_kind(item.x, item.y) != "",
				"%s: yet a pickup is already assigned to it" % theme)
		var saw_used := false
		var saw_flash := false
		var broke_at := -1
		for i in Machine.BLOCK_PREVIEW_FRAMES:
			a._process(0.031)
			b._process(0.007)
			var keys: Array = a.block_sprites(0.0).map(func(s: Dictionary) -> String: return s["key"])
			if not saw_used and keys.has(used_item):
				saw_used = true
			if not saw_flash and a.powerup_sprites(0.0).any(
					func(s: Dictionary) -> bool: return String(s["key"]) == "pop_flash_" + theme):
				saw_flash = true
			if broke_at < 0 and not keys.has(brick_key):
				broke_at = i
		check(saw_used, "%s: the item block shows its spent face after the hit" % theme)
		check(saw_flash, "%s: the bump flashes the block in its own colour" % theme)
		check(broke_at >= 0, "%s: the brick is gone from the drawing after its bump" % theme)
		eq(a.run.block_state(brick.x, brick.y), "broken", "%s: and the run says so too" % theme)
		eq(a.run.block_state(item.x, item.y), "used", "%s: the item block stays used, never broken" % theme)
		eq(a.run.pickups.size(), 1, "%s: exactly one pickup was released, once" % theme)
		check(not a.powerup_sprites(0.0).any(func(s: Dictionary) -> bool:
				return String(s["key"]).begins_with("pop_hatch_")), "%s: no hatch lid in the movie" % theme)
		eq(a.block_preview_frame, Machine.BLOCK_PREVIEW_FRAMES, "%s: one preview frame a frame" % theme)
		check(_run_state(a.run) == _run_state(b.run) and var_to_str(a.pops) == var_to_str(b.pops),
				"%s: the movie is the same every time, whatever the frame rate" % theme)
		eq(signals[0], 0, "%s: the preview never wins, loses or quits" % theme)
		eq(a.run.lives, PlatformRun.LIVES, "%s: nothing in it costs Neon a life" % theme)
		var img_end = a._block_frame_image()
		eq([img_end.get_width(), img_end.get_height()], [1280, 720],
				"%s: movie frames are screen-sized pictures" % theme)
		a._stage_block_preview()
		var img_open = a._block_frame_image()
		check(img_open != null and img_end != null, "%s: the compositor paints" % theme)
		var brick_px := Vector2i(brick.x * 32 + 16, brick.y * 32 + 16)
		check(img_open.get_pixelv(brick_px) != img_end.get_pixelv(brick_px),
				"%s: the smashed brick leaves visibly different air" % theme)
		for m in [a, b]:
			m.free()


# ---- machine 2: the castle boss (stage 4c) ---------------------------------

## Land one fireball squarely on a vulnerable boss, whatever its phase clock.
func _boss_hit(run) -> Array:
	run.boss["phase"] = "vulnerable"
	run.boss["timer"] = 0.0
	var centre: Vector2 = run.boss_rect().get_center()
	run.projectiles.append({"pos": centre - PlatformRun.FIRE_SIZE * 0.5,
			"vel": Vector2.ZERO, "size": PlatformRun.FIRE_SIZE})
	return run.step(1.0 / 60.0)


# ------------------------------------- machine 2: stage 8a power-up and block fixes

## A street run whose walkers are all down but `keep`, standing on the street
## floor with the mushroom collected for real: its brick bumped, then touched.
func _shielded_street_run(keep := -1):
	var run = _quiet_run()
	for i in run.enemies.size():
		run.enemies[i]["alive"] = i == keep
	run.player["pos"] = Vector2(29 * PlatformLevel.TILE + 5.0,
			run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y)
	for i in 60:
		if run.step(1.0 / 60.0, {"jump": true}).has("bumped"):
			break
	run.player["pos"] = run.level().stand_pos(29, 11, PlatformRun.PLAYER_SIZE)
	for i in 10:
		if run.step(1.0 / 60.0).has("mushroom"):
			break
	return run


## The mushroom grows Neon's collision box with his picture: in place, feet
## planted and centred on where he stood. Where the big box has no room (a
## one-tile gap) he keeps the shield small and grows the moment he steps out;
## a shield carried into the next level or through a respawn stands big too.
func test_platform_mushroom_grows_in_place() -> void:
	var run = _quiet_run()
	for e in run.enemies:
		e["alive"] = false
	run.player["pos"] = run.level().stand_pos(10, 14, PlatformRun.PLAYER_SIZE)
	var small: Rect2 = run.player_rect()
	run.pickups.append({"kind": "mushroom", "pos": run.player["pos"] + Vector2(3.0, 8.0),
			"size": PlatformRun.PICKUP_SIZE})
	var events: Array = run.step(1.0 / 60.0)
	check(events.has("mushroom"), "Neon touches the mushroom")
	eq(run.player["size"], PlatformRun.BIG_PLAYER_SIZE, "and grows to the big box at once")
	eq(PlatformRun.BIG_PLAYER_SIZE, PlatformRun.PLAYER_SIZE * 1.5, "one and a half times his size")
	var big: Rect2 = run.player_rect()
	eq(big.end.y, small.end.y, "his feet stay planted where they stood")
	eq(big.get_center().x, small.get_center().x, "and he grows around his own middle")
	run.step(1.0 / 60.0)
	check(run.player["on_ground"], "a grown Neon stands on the floor")
	eq(run.player_rect().end.y, small.end.y, "at the same height")

	# No room: in a one-tile gap between two bricks - no shipped level has such
	# a stack any more, so this hall is built here - the shield goes up but Neon
	# stays small until the big box fits.
	run = _quiet_run()
	var rows := [
		"................",
		"................",
		".....B..........",   # the brick over his head
		"................",   # the one-tile gap he stands in
		"..S..B..........",   # the brick under his feet, and the spawn
		"################",
	]
	run.levels = [PlatformLevel._parse(rows, "TEST", {})]
	run.start_level(0)
	run.player["pos"] = run.level().stand_pos(5, 3, PlatformRun.PLAYER_SIZE)
	run.player["vel"] = Vector2.ZERO
	run.pickups.append({"kind": "mushroom", "pos": run.player["pos"] + Vector2(3.0, 8.0),
			"size": PlatformRun.PICKUP_SIZE})
	check(run.step(1.0 / 60.0).has("mushroom"), "the mushroom is collected in the gap")
	eq(run.mushroom, true, "the shield is up")
	eq(run.player["size"], PlatformRun.PLAYER_SIZE, "but a one-tile gap leaves no room to grow")
	var grew_at := -1
	for i in 60:
		run.step(1.0 / 60.0, {"left": true})
		if run.player["size"] == PlatformRun.BIG_PLAYER_SIZE:
			grew_at = i
			break
	check(grew_at >= 0, "stepping out of the gap, he grows as soon as he fits")
	eq(run._solid_overlap(run.player), PlatformRun.NO_TILE, "and the grown box overlaps no wall")

	# Carried on: the shield stands big at the castle's spawn and after a fall.
	run = _shielded_street_run()
	eq(run.player["size"], PlatformRun.BIG_PLAYER_SIZE, "a shielded Neon is big on the street")
	run.debug_advance()
	eq([run.level().level_name, run.mushroom, run.player["size"]],
			["CASTLE", true, PlatformRun.BIG_PLAYER_SIZE], "and still big at the castle's start")
	eq(run.player_rect().end.y, float(run.level().spawn.y + 1) * PlatformLevel.TILE,
			"standing on the castle floor")
	run = _shielded_street_run()
	run.player["pos"] = Vector2(24 * PlatformLevel.TILE + 5.0, 430.0)   # over the first pit
	events = []
	for i in 100:
		events.append_array(run.step(0.05))
		if events.has("fell"):
			break
	check(events.has("fell"), "the shield does not stop a fall")
	eq([run.mushroom, run.player["size"]], [true, PlatformRun.BIG_PLAYER_SIZE],
			"and after the respawn the kept shield stands big again")


## A shield that absorbs a hit shrinks Neon right where it landed: exactly one
## "absorbed" event - no "respawn", no life lost, the level and its walkers
## untouched - the box small again with his feet planted and his middle where
## it was. A second's grace lets him walk out of the contact; afterwards the
## next touch is an ordinary hit. The castle's boss works the same way.
func test_platform_shield_absorbs_in_place() -> void:
	var run = _shielded_street_run(3)
	eq(run.player["size"], PlatformRun.BIG_PLAYER_SIZE, "Neon starts this big, shielded")
	var foe: Dictionary = run.enemies[3]
	var floor_y: float = run.level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y \
			+ PlatformRun.PLAYER_SIZE.y
	run.player["pos"] = Vector2(foe["pos"].x - PlatformRun.BIG_PLAYER_SIZE.x + 4.0,
			floor_y - PlatformRun.BIG_PLAYER_SIZE.y)
	run.player["vel"] = Vector2.ZERO
	run.player["on_ground"] = true
	var hit_at: Rect2 = run.player_rect()
	var events: Array = run.step(1.0 / 60.0)
	eq(events, ["absorbed"], "the shield takes the walker's hit: one event, no respawn")
	eq(run.lives, PlatformRun.LIVES, "no life is lost")
	eq([run.mushroom, run.player["size"]], [false, PlatformRun.PLAYER_SIZE],
			"the shield is spent and Neon is small again")
	eq(run.player_rect().end.y, hit_at.end.y, "his feet stay on the line where he was hit")
	eq(run.player_rect().get_center().x, hit_at.get_center().x, "and his middle where it was")
	eq(run.level_index, 0, "still in the same level")
	eq(run.enemies.filter(func(e: Dictionary) -> bool: return e["alive"]).size(), 1,
			"the walkers were not reset (the downed ones stay down)")
	check(run.player["pos"].distance_to(run.level().stand_pos(run.level().spawn.x,
			run.level().spawn.y, PlatformRun.PLAYER_SIZE)) > 1000.0, "far from the spawn point")
	check(run.absorb_time > 0.0, "a short grace starts")
	# The grace: still touching the walker, nothing happens for ABSORB_GRACE.
	var seen: Array = []
	var t := 0.0
	while t < PlatformRun.ABSORB_GRACE - 0.1:
		foe["pos"].x = run.player["pos"].x + 4.0       # keep him in contact
		seen.append_array(run.step(0.05))
		t += 0.05
	check(not seen.has("hit") and not seen.has("absorbed"), "the grace keeps the walker off him")
	eq(run.lives, PlatformRun.LIVES, "and costs nothing")
	foe["pos"].x = run.player["pos"].x + 200.0      # he walked clear of it
	for i in 4:
		check(run.step(0.05).is_empty(), "the grace runs out quietly")
	eq(run.absorb_time, 0.0, "the grace runs out")
	foe["pos"].x = run.player["pos"].x + 4.0
	events = run.step(1.0 / 60.0)
	eq(events, ["hit", "respawn"], "the next touch is an ordinary hit")
	eq(run.lives, PlatformRun.LIVES - 1, "and costs a life")

	# The boss: absorbed in place too, the fight going on around him.
	run = _quiet_run()
	run.debug_advance()
	run.mushroom = true
	run.player["pos"] = run.boss_rect().get_center() - PlatformRun.PLAYER_SIZE * 0.5
	var at: Vector2 = run.player_rect().get_center()
	events = run.step(1.0 / 60.0)
	eq(events, ["absorbed"], "the boss's contact is absorbed")
	eq(run.lives, PlatformRun.LIVES, "no life is lost to it")
	check(run.player_rect().get_center().distance_to(at) < 8.0, "Neon stays where it caught him")
	eq(run.boss["hp"], PlatformRun.BOSS_HP, "and the fight carries on as it was")


## The tile a bump strikes is the one at Neon's middle, never the brick his
## shoulder grazes beside it. Before, the overlap scan's leftmost tile won:
## a jump with his middle under the street's mushroom block smashed the plain
## brick to its left and left the mushroom inside.
func test_platform_block_strike_center() -> void:
	var ground_y: float = _quiet_run().level().stand_pos(0, 14, PlatformRun.PLAYER_SIZE).y
	# [item tile, neighbour tile, Neon's left edge: middle on the item, a
	#  shoulder under the neighbour]
	for c in [[Vector2i(29, 12), Vector2i(28, 12), 920.0],
			[Vector2i(29, 12), Vector2i(30, 12), 948.0],
			[Vector2i(59, 10), Vector2i(58, 10), 59 * PlatformLevel.TILE - 10.0],
			[Vector2i(77, 12), Vector2i(78, 12), 77 * PlatformLevel.TILE + 20.0]]:
		var run = _quiet_run()
		for e in run.enemies:
			e["alive"] = false
		run.player["pos"] = Vector2(c[2], ground_y)
		var r: Rect2 = run.player_rect()
		check(int(floor(r.position.x / PlatformLevel.TILE)) != int(floor((r.end.x - 0.001) / PlatformLevel.TILE)),
				"case %s: Neon straddles two blocks" % str(c[0]))
		eq(int(floor(r.get_center().x / PlatformLevel.TILE)), c[0].x,
				"case %s: his middle is under the item block" % str(c[0]))
		var events: Array = []
		for i in 60:
			events.append_array(run.step(1.0 / 60.0, {"jump": true}))
			if events.has("bumped"):
				break
		check(events.has("bumped"), "case %s: his head meets the row" % str(c[0]))
		check(not events.has("block_broken"), "case %s: no neighbouring brick breaks" % str(c[0]))
		eq(run.block_state(c[0].x, c[0].y), "used", "case %s: the item block is struck" % str(c[0]))
		eq(run.block_state(c[1].x, c[1].y), "intact", "case %s: its neighbour stands" % str(c[1]))
		eq(run.pickups.size(), 1, "case %s: its pickup comes out" % str(c[0]))

	# Mirrored: his middle under the plain brick, a shoulder under the item -
	# the brick breaks and the item keeps its mushroom.
	var run = _quiet_run()
	for e in run.enemies:
		e["alive"] = false
	run.player["pos"] = Vector2(955.0, ground_y)
	var events: Array = []
	for i in 60:
		events.append_array(run.step(1.0 / 60.0, {"jump": true}))
		if events.has("bumped"):
			break
	eq(events.count("block_broken"), 1, "the brick under his middle breaks")
	eq([run.block_state(30, 12), run.block_state(29, 12)], ["broken", "intact"],
			"and the item block beside it keeps its power-up")
	eq(run.pickups.size(), 0, "nothing came out")

	# Grown, Neon is wider than a tile and straddles more often: still his middle.
	run = _shielded_street_run()
	run.pickups.clear()
	run.start_level(0)
	for e in run.enemies:
		e["alive"] = false
	eq(run.player["size"], PlatformRun.BIG_PLAYER_SIZE, "a shielded Neon is big")
	run.player["pos"] = Vector2(77 * PlatformLevel.TILE + 16.0 - PlatformRun.BIG_PLAYER_SIZE.x * 0.5 - 6.0,
			run.level().stand_pos(0, 14, PlatformRun.BIG_PLAYER_SIZE).y)
	events = []
	for i in 60:
		events.append_array(run.step(1.0 / 60.0, {"jump": true}))
		if events.has("bumped"):
			break
	check(not events.has("block_broken"), "big: the star's neighbour does not break")
	eq([run.block_state(76, 12), run.block_state(77, 12)], ["intact", "used"],
			"big: the star block is the one struck")


## A brick breaks to a side bump only while something solid stands under it in
## this run. Before, the rule read the static rows, so a brick left hanging
## over a smashed one still crumbled when Neon walked into its side. Hanging
## open, it is like a street brick: a side bump stops him, a head-bump from
## below breaks it. The rows themselves stay as they were. No shipped level has
## a supported stack any more (all blocks float), so this hall is built here.
func test_platform_floating_brick_side() -> void:
	var rows := [
		"................",
		"................",
		".....B..........",   # the top brick
		".....B..........",   # hangs over the gap once its middle is smashed
		".....B..........",   # the supported middle brick
		"..S..B..........",   # the foot: the flower's block, and the spawn
		"################",
	]
	var run = _quiet_run()
	run.levels = [PlatformLevel._parse(rows, "TEST", {Vector2i(5, 5): "flower"})]
	run.start_level(0)
	for y in range(2, 6):
		eq(String(rows[y])[5], "B", "the pillar has its B at row %d" % y)
	eq(run.level().pickup_kind(5, 5), "flower", "its foot is the flower's block")
	# A jump level with row 4 smashes the pillar's middle brick from the side.
	run.player["pos"] = Vector2(5 * PlatformLevel.TILE - PlatformRun.PLAYER_SIZE.x - 1.0,
			4 * PlatformLevel.TILE + 1.0)
	run.player["vel"] = Vector2.ZERO
	var events: Array = run.step(1.0 / 60.0, {"right": true})
	eq(events, ["block_broken"], "the supported brick breaks to a side bump")
	eq(run.block_state(5, 4), "broken", "row 4 of the pillar is gone")
	# Row 3 hangs over the gap now: a side bump only stops Neon.
	run.player["pos"] = Vector2(5 * PlatformLevel.TILE - PlatformRun.PLAYER_SIZE.x - 1.0,
			3 * PlatformLevel.TILE + 1.0)
	run.player["vel"] = Vector2.ZERO
	events = run.step(1.0 / 60.0, {"right": true})
	eq(run.player.get("hit_tile"), Vector2i(5, 3), "Neon walks into the hanging brick's side")
	check(not events.has("block_broken"), "a hanging brick does not break from the side")
	eq(run.block_state(5, 3), "intact", "it stays")
	check(run.player_rect().end.x <= 5 * PlatformLevel.TILE, "and it stops him")
	# From the gap under it, a head-bump breaks it as it would any brick.
	run.player["pos"] = run.level().stand_pos(5, 4, PlatformRun.PLAYER_SIZE)
	run.player["vel"] = Vector2.ZERO
	run.player["on_ground"] = true
	run.step(1.0 / 60.0)
	events = []
	for i in 30:
		events.append_array(run.step(1.0 / 60.0, {"jump": true}))
		if events.has("bumped"):
			break
	eq(events.count("block_broken"), 1, "a head-bump from below breaks the hanging brick")
	eq(run.block_state(5, 3), "broken", "and it is gone")
	eq(run.block_state(5, 2), "intact", "the top brick is untouched")
	eq(run.block_state(5, 5), "intact", "and so is the flower's block")
	eq(PlatformLevel._parse(rows, "TEST", {}).at(5, 4), PlatformLevel.SOLID,
			"the static rows were never rewritten")


## The cabinet shows the shrink: the grown Neon the blow struck stays as a
## fading after-image, shrinking to his own size where he stood, while the
## real, small Neon plays on there and blinks through the grace. No hurt pose
## drifts up - no life was lost - and every picture is a real art key.
func test_machine_2_shrink_feedback() -> void:
	var m = load(Registry.scene_for(1)).instantiate()
	m.start(Registry.context(1, false))
	var none := {"left": false, "right": false, "jump": false, "fire": false}
	for i in m.run.enemies.size():
		m.run.enemies[i]["alive"] = i == 3
	m.run.pickups.append({"kind": "mushroom", "pos": m.run.player["pos"] + Vector2(3.0, 8.0),
			"size": PlatformRun.PICKUP_SIZE})
	m._play(1.0 / 60.0, none)
	eq(m.run.player["size"], PlatformRun.BIG_PLAYER_SIZE, "the mushroom grows Neon in the cabinet")
	eq(m.neon_scale(), 1.5, "and draws him one and a half times his size")
	eq(m.shrink_sprites(0.0), [], "no after-image while nothing was absorbed")
	var foe: Dictionary = m.run.enemies[3]
	m.run.player["pos"] = Vector2(foe["pos"].x - PlatformRun.BIG_PLAYER_SIZE.x + 4.0,
			m.run.player["pos"].y)
	var struck: Rect2 = m.run.player_rect()
	m._play(1.0 / 60.0, none)
	check(not m.shrink.is_empty(), "the absorbed hit is noted for the eye")
	check(m.hurt.is_empty(), "no hurt pose: no life was lost")
	var cam := 100.0
	var ghost: Array = m.shrink_sprites(cam)
	eq(ghost.size(), 1, "one after-image of the grown Neon")
	var art = PlatformArt.new()
	check(art.textures.has(ghost[0]["key"]), "drawn with a real art key")
	eq(ghost[0]["size"], art.size_of(ghost[0]["key"]) * 1.5, "at first at his grown size")
	eq(roundf(ghost[0]["pos"].x + ghost[0]["size"].x * 0.5), roundf(struck.get_center().x - cam),
			"centred where the blow landed")
	eq(roundf(ghost[0]["pos"].y + m.NEON_FOOT * m.PX * 1.5), roundf(struck.end.y),
			"feet on the line he stood on")
	check(ghost[0]["tint"].a > 0.0 and ghost[0]["tint"].a < 1.0, "a translucent after-image, not a body")
	eq(m.neon_sprites(cam).back()["size"], art.size_of(m.neon_pose()),
			"the live Neon is drawn small at once")
	m._age_poses(m.SHRINK_TIME * 0.5)
	var mid_size: Vector2 = m.shrink_sprites(cam)[0]["size"]
	var base: Vector2 = art.size_of(m.shrink_sprites(cam)[0]["key"])
	check(mid_size.y < base.y * 1.5 and mid_size.y > base.y, "halfway, the after-image is shrinking")
	m._age_poses(m.SHRINK_TIME)
	eq(m.shrink_sprites(cam), [], "and then it is gone")
	# The grace blink: alternating strength while it lasts, steady after.
	check(m.run.absorb_time > 0.0, "the grace is still running")
	m.anim_t = 0.0
	check(is_equal_approx(m.neon_sprites(0.0).back()["tint"].a, m.GRACE_BLINK[0]),
			"during the grace he blinks on")
	m.anim_t = 1.5 / 12.0
	check(is_equal_approx(m.neon_sprites(0.0).back()["tint"].a, m.GRACE_BLINK[1]), "and off")
	m.run.absorb_time = 0.0
	eq(m.neon_sprites(0.0).back()["tint"].a, 1.0, "after the grace he is drawn solid")
	m.free()


## Fire is visible in the world: a throw flares at Neon's leading hand for a
## moment, every fireball in flight burns in the flower's own halo, and the
## flower leaves its ember light on Neon. Without the flower F does nothing,
## and no flare lies about it. Every picture is a real art key.
func test_machine_2_fire_feedback() -> void:
	var m = load(Registry.scene_for(1)).instantiate()
	m.start(Registry.context(1, false))
	var art = PlatformArt.new()
	var none := {"left": false, "right": false, "jump": false, "fire": false}
	var fire := {"left": false, "right": false, "jump": false, "fire": true}
	m._play(1.0 / 60.0, fire)
	m._play(1.0 / 60.0, none)
	eq(m.run.projectiles.size(), 0, "without the flower F throws nothing")
	eq(m.fire_flash_sprites(0.0), [], "and nothing flares")
	eq(m.neon_sprites(0.0).back()["tint"], Color.WHITE, "Neon carries no ember light yet")
	m.run.flower = true
	eq(m.neon_sprites(0.0).back()["tint"], m.FIRE_TINT, "the flower's ember light is on him")
	m._play(1.0 / 60.0, fire)
	eq(m.run.projectiles.size(), 1, "with the flower F throws a fireball")
	eq(m.fire_flashes.size(), 1, "and the throw is noted for the eye")
	var flash: Array = m.fire_flash_sprites(0.0)
	eq(flash.size(), 2, "a halo and a spark flare at his hand")
	for s in flash:
		check(art.textures.has(s["key"]), "the flare's %s is a real art key" % s["key"])
		check(s["tint"].a > 0.0, "and it shows")
	var body: Rect2 = m.run.player_rect()
	var flare_mid: Vector2 = flash[0]["pos"] + art.size_of(flash[0]["key"]) * 0.5
	check(flare_mid.x > body.get_center().x, "the flare sits on his leading (right) side")
	var glow: Array = m.fire_glow_sprites(0.0)
	eq(glow.size(), 1, "the fireball in flight burns in a halo")
	check(art.textures.has(glow[0]["key"]), "the halo's %s is a real art key" % glow[0]["key"])
	check(glow[0]["key"].begins_with("pickup_flower_"), "the flower's own halo art")
	var p: Dictionary = m.run.projectiles[0]
	eq(glow[0]["pos"] + art.size_of(glow[0]["key"]) * 0.5, p["pos"] + p["size"] * 0.5,
			"centred on the fireball")
	for s in m.projectile_sprites(0.0):
		check(art.textures.has(s["key"]), "the rivet's %s is a real art key" % s["key"])
	m._age_poses(m.FIRE_FLASH_TIME)
	eq(m.fire_flash_sprites(0.0), [], "the flare is brief")
	eq(m.fire_glow_sprites(0.0).size(), 1, "while the fireball keeps its halo in flight")
	# Holding F does not stream: no second throw, no second flare.
	m._play(1.0 / 60.0, fire)
	eq([m.run.projectiles.size(), m.fire_flashes.size()], [1, 0], "holding F throws nothing more")
	m.free()


## The footer tells the keys - F included, and that it needs the flower - and
## what each held power-up does: the flower names its key; the star says its
## actual effect (enemy contact cannot hurt Neon) with its seconds left, and
## that is exactly what the run does. The lines fit the screen under the
## level's floor; the HUD draws them; demo mode leaves out the keys.
func test_machine_2_star_explained() -> void:
	var m = load(Registry.scene_for(1)).instantiate()
	m.start(Registry.context(1, false))
	eq(m.help_lines(), [m.CONTROLS_LINE], "a fresh run shows only the control line")
	for word in ["MOVE", "JUMP", "F  FIRE (WITH FLOWER)"]:
		check(m.CONTROLS_LINE.contains(word), "the control line names %s" % word)
	m.run.flower = true
	eq(m.help_lines(), ["FIRE FLOWER: PRESS F TO THROW A FIREBALL", m.CONTROLS_LINE],
			"holding the flower, the footer names its key")
	m.run.flower = false
	for i in m.run.enemies.size():
		m.run.enemies[i]["alive"] = i == 3
	m.run.pickups.append({"kind": "star", "pos": m.run.player["pos"] + Vector2(3.0, 8.0),
			"size": PlatformRun.PICKUP_SIZE})
	check(m.run.step(1.0 / 60.0).has("star"), "the star is collected")
	var note := "STAR: ENEMIES CANNOT HURT YOU ON CONTACT - 8 S LEFT"
	eq(m.help_lines(), [note, m.CONTROLS_LINE], "the star explains itself while it burns")
	eq(m.power_notes()[0]["kind"], "star", "with the star's colour chip")
	# The note is the truth: a walker's touch passes harmlessly while it burns.
	var foe: Dictionary = m.run.enemies[3]
	var seen: Array = []
	for i in 21:
		foe["pos"] = m.run.player["pos"] + Vector2(4.0, 4.0)
		seen.append_array(m.run.step(0.05))
	check(not seen.has("hit") and not seen.has("absorbed"), "an enemy's touch does nothing")
	eq(m.run.lives, PlatformRun.LIVES, "and costs no life")
	eq(m.help_lines()[0], "STAR: ENEMIES CANNOT HURT YOU ON CONTACT - 7 S LEFT",
			"the seconds count down")
	m.run.step(7.5)
	eq(m.help_lines(), [m.CONTROLS_LINE], "an expired star's note is gone")
	foe["pos"] = m.run.player["pos"] + Vector2(4.0, 4.0)
	check(m.run.step(1.0 / 60.0).has("hit"), "and enemy contact hurts again")
	# Everything held at once: notes in the status words' order, keys last.
	m.run.mushroom = true
	m.run.flower = true
	m.run.star_time = 3.0
	var kinds: Array = m.power_notes().map(func(n: Dictionary) -> String: return n["kind"])
	eq(kinds, ["mushroom", "flower", "star"], "notes keep the status words' order")
	var lines: Array = m.help_lines()
	eq(lines.size(), 4, "three notes and the control line")
	eq(lines.back(), m.CONTROLS_LINE, "the keys come last")
	# They fit: each line across the screen, the bar below the level's floor.
	var font: Font = UiFont.load_font()
	for i in lines.size():
		var size: int = m.NOTE_SIZE if i < 3 else m.FOOTER_SIZE
		var w: float = font.get_string_size(String(lines[i]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
		check(w + m.STATUS_CHIP + 8.0 <= m.SCREEN.x - 48.0, "footer line %d fits the screen" % i)
	check(m.SCREEN.y - m.FOOTER_LINE * lines.size() - 4.0 >= m.run.level().bottom_px(),
			"the full footer stays under the level's floor")
	# The HUD draws the footer, and the footer reads these very lists.
	var src := FileAccess.get_file_as_string("res://scripts/game/machine_2.gd")
	var body := {}
	var current := ""
	for line in src.split("\n"):
		if line.begins_with("func "):
			current = line.get_slice("(", 0).substr(5)
			body[current] = ""
		elif current != "":
			body[current] += line + "\n"
	check(body.get("_draw_hud", "").contains("_draw_footer()"), "the HUD bar draws the footer")
	check(body.get("_draw_footer", "").contains("help_lines()")
			and body.get("_draw_footer", "").contains("power_notes()"),
			"the footer draws the help lines and notes")
	# Demo mode: nobody at the keys, so no key line.
	m.demo = true
	check(not m.help_lines().has(m.CONTROLS_LINE), "demo mode leaves out the control line")
	m.free()



func test_platform_boss_lifecycle() -> void:
	var run = _quiet_run()
	check(run.boss == null, "the street has no boss")
	run.start_level(1)
	check(run.boss != null and run.boss["alive"], "the castle starts with a live boss")
	eq(run.boss["hp"], PlatformRun.BOSS_HP, "it starts at full health")
	eq(run.boss["phase"], "vulnerable", "and it starts hittable")
	# It stands on the floor right where stage 4b drew it, over the goal column.
	var level = run.level()
	check(run.boss_rect().intersects(level.goal_rect()), "the boss guards the goal")
	eq(run.boss_rect().end.y, (level.goal.y + 1) * level.TILE,
			"and stands on the castle floor line")
	# Its clock is a fixed beat: vulnerable first, then a charge, then back.
	var events: Array = []
	for i in 60:
		events.append_array(run.step(1.0 / 60.0))
	check(not events.has("boss_attack"), "the first seconds are always hittable")
	eq(run.boss["phase"], "vulnerable", "still vulnerable after a second")
	var charged := false
	for i in int(PlatformRun.VULNERABLE_TIME * 60.0):
		events.append_array(run.step(1.0 / 60.0))
		if events.has("boss_attack"):
			charged = true
			break
	check(charged, "the boss charges on its own clock")
	eq(run.boss["phase"], "attack", "charging means immune")
	var during: float = run.boss["pos"].x
	for i in int((PlatformRun.ATTACK_TIME + 0.5) * 60.0):
		events.append_array(run.step(1.0 / 60.0))
	check(events.has("boss_vulnerable"), "and it becomes hittable again")
	check(run.boss["pos"].x < during, "the charge carried it left across the hall")
	# Determinism: two runs stepped alike fight this exact same fight.
	var a = _quiet_run()
	a.start_level(1)
	var b = _quiet_run()
	b.start_level(1)
	for i in 400:
		a.step(1.0 / 60.0, {})
		b.step(1.0 / 60.0, {})
	eq(b.boss["pos"], a.boss["pos"], "the boss walks the same path every time")
	eq(b.boss["phase"], a.boss["phase"], "on the same phase clock too")


func test_platform_boss_damage() -> void:
	var run = _quiet_run()
	run.start_level(1)
	# Collision only: a fireball nowhere near the boss never touches it.
	run.projectiles.append({"pos": Vector2(1200.0, 460.0), "vel": Vector2.ZERO,
			"size": PlatformRun.FIRE_SIZE})
	var events: Array = run.step(1.0 / 60.0)
	eq(events, [], "a fireball far away cannot hit the boss")
	eq(run.boss["hp"], PlatformRun.BOSS_HP, "untouched")
	run.projectiles.clear()
	# One overlap lands exactly one hit and is spent with it.
	events = _boss_hit(run)
	eq(events, ["boss_hit"], "a fireball on the boss lands one hit")
	eq(run.boss["hp"], PlatformRun.BOSS_HP - 1, "exactly one health off")
	check(run.projectiles.is_empty(), "the fireball is gone with the hit")
	eq(run.step(1.0 / 60.0), [], "and it never hits twice from one overlap")
	# Charging, its shell swallows fireballs unharmed.
	run.boss["phase"] = "attack"
	var centre: Vector2 = run.boss_rect().get_center()
	run.projectiles.append({"pos": centre - PlatformRun.FIRE_SIZE * 0.5,
			"vel": Vector2.ZERO, "size": PlatformRun.FIRE_SIZE})
	events = run.step(1.0 / 60.0)
	check(not events.has("boss_hit"), "a charging boss takes no hits")
	eq(run.boss["hp"], PlatformRun.BOSS_HP - 1, "its health stands")
	check(run.projectiles.is_empty(), "the fireball is still swallowed")
	# Touching the boss always costs: no stomping a boss.
	run.boss["phase"] = "vulnerable"
	run.player["pos"] = run.boss_rect().get_center() - PlatformRun.PLAYER_SIZE * 0.5
	events = run.step(1.0 / 60.0)
	check(events.has("hit"), "walking into the boss hurts")
	eq(run.lives, PlatformRun.LIVES - 1, "it costs a whole life")
	# The star protects; a mushroom absorbs one contact.
	run.star_time = 5.0
	run.player["pos"] = run.boss_rect().get_center() - PlatformRun.PLAYER_SIZE * 0.5
	eq(run.step(1.0 / 60.0), [], "the star keeps the boss off Neon")
	run.star_time = 0.0             # its time spent, the next lesson is the shield
	run.mushroom = true
	run.player["pos"] = run.boss_rect().get_center() - PlatformRun.PLAYER_SIZE * 0.5
	events = run.step(1.0 / 60.0)
	eq(events, ["absorbed"], "a mushroom absorbs the boss contact")
	check(not run.mushroom, "the absorbed mushroom is used up")
	eq(run.lives, PlatformRun.LIVES - 1, "and an absorbed hit costs no life of its own")
	check(absf(run.player["pos"].x - (run.boss_rect().get_center().x - 11.0)) < 64.0,
			"Neon keeps playing where the boss touched him")


func test_platform_boss_defeat_won() -> void:
	# The whole fight through real controls only: stand, face right, fire on a
	# steady beat - each shot must be free to fly, since at the three-fireball
	# limit every new throw retires the oldest one.
	var run = _quiet_run()
	run.start_level(1)
	for e in run.enemies:
		e["alive"] = false
	run.flower = true
	run.player["pos"] = run.level().stand_pos(60, run.level().spawn.y, PlatformRun.PLAYER_SIZE)
	var guard := 0
	var seen_won := 0
	var seen_down := 0
	while run.outcome == PlatformRun.Outcome.PLAYING and guard < 4000:
		for ev in run.step(1.0 / 60.0, {"fire": guard % 40 == 0}):
			if ev == "won":
				seen_won += 1
			elif ev == "boss_down":
				seen_down += 1
		guard += 1
	check(guard < 4000, "Neon's fireballs bring the boss down")
	eq(run.boss["hp"], 0, "the boss ends at zero health, never below")
	check(not run.boss["alive"], "and it is dead")
	eq(seen_down, 1, "the killing blow tells of the fall exactly once")
	eq(seen_won, 1, "and wins the machine exactly once")
	var events: Array = run.step(1.0 / 60.0)
	check(not events.has("won"), "nothing after the win says won again")


func test_platform_boss_goal_and_respawn() -> void:
	var run = _quiet_run()
	run.start_level(1)
	# The goal column is barred while the boss lives - and it says so once.
	run.star_time = 5.0
	var level = run.level()
	run.player["pos"] = Vector2(level.goal.x * level.TILE + 5.0,
			level.goal.y * level.TILE)
	var events: Array = run.step(1.0 / 60.0)
	eq(events, ["boss_fight"], "touching the goal with a live boss starts the fight")
	eq(run.outcome, PlatformRun.Outcome.PLAYING, "but does not win the machine")
	run.star_time = 0.0
	run.player["pos"] = Vector2(level.goal.x * level.TILE + 5.0,
			level.goal.y * level.TILE)
	eq(run.step(1.0 / 60.0), ["hit", "respawn"],
			"the boss can still hit Neon at the barred gate without warning twice")
	# Dying to the level does not reset or duplicate the boss.
	run.boss["hp"] = 1
	var was: Dictionary = run.boss
	for e in run.enemies:
		e["alive"] = true
	run.player["pos"] = run.enemies[0]["pos"]
	events = run.step(1.0 / 60.0)
	check(events.has("hit"), "a walker still takes a life")
	eq(run.boss, was, "the respawn keeps this exact boss")
	eq(run.boss["hp"], 1, "wounded where it was wounded")
	eq(run.enemies.size(), run.level().enemy_spawns.size(), "no duplicated enemies")
	# Restarting the level - as a fresh machine start does - builds a new boss.
	run.start_level(1)
	check(run.boss != null and run.boss != was, "a restarted castle has a fresh boss")
	eq(run.boss["hp"], PlatformRun.BOSS_HP, "at full health again")


func test_machine_2_boss_machine3() -> void:
	# Beating the machine means beating the boss; the win hands off to index 2.
	SaveGame.delete(TEST_SAVE)
	var m = load(Registry.scene_for(1)).instantiate()
	var got := {"won": 0, "lost": 0}
	m.won.connect(func() -> void: got["won"] += 1)
	m.lost.connect(func() -> void: got["lost"] += 1)
	m.start(Registry.context(1, false))
	m.run.debug_advance()          # walk the trigger into the castle
	for e in m.run.enemies:
		e["alive"] = false
	m.run.flower = true
	m.run.player["pos"] = m.run.level().stand_pos(60, m.run.level().spawn.y,
			PlatformRun.PLAYER_SIZE)
	var guard := 0
	while m.run.outcome == PlatformRun.Outcome.PLAYING and guard < 4000:
		m._play(1.0 / 60.0, {"left": false, "right": false, "jump": false,
				"fire": guard % 40 == 0})        # a beat the fireballs can fly on
		guard += 1
	check(guard < 4000 and m.run.outcome == PlatformRun.Outcome.WON,
			"the machine is only won by putting the boss down")
	m._process(1.0 / 60.0)
	eq(got["won"], 1, "the machine signals its win once")
	for i in 30:
		m._process(1.0 / 60.0)
	eq(got["won"] + got["lost"], 1, "and never a second time")
	# The app's own win handling sends the player to the escape cutscene aimed
	# at registry index 2 - RACING - machine 3, now built and playable.
	var p = Progress.new()
	p.pieces = 1                   # platform is this run's current target
	var r := Flow.on_won(p, Registry.index_of("platform"), TEST_SAVE)
	eq(r["go"], Flow.GO_ESCAPE, "the win flows into the escape cutscene")
	check(r["cutscene"], "with the cutscene playing")
	eq(r["next_target"], 2, "aimed at registry index 2")
	eq(Registry.entry(2)["id"], "racing", "which is RACING")
	var step := Flow.next_step(p)
	eq(step["go"], Flow.GO_MACHINE, "and behind it machine 3 is ready to play")
	eq(step["index"], 2, "still index 2 - the racing machine")
	SaveGame.delete(TEST_SAVE)
	m.free()


# ------------------------------------------------------- machine 3: the race

const RACE_DT := 1.0 / 60.0         ## the fixed tick every race test steps with
## A script at the keys that steers the way the AI does, but with a human's
## car (full speed) and through the same four keys.
const RACE_SCRIPT := {"look": 150.0}
## The furthest a car at full speed moves in one tick: its top speed, plus the
## little a slide can add on top of it in a bend.
const RACE_MAX_MOVE := RacingRace.MAX_SPEED * RACE_DT * 1.05
## The rank deal the whole-race tests run with (see _race_rng), and two more
## deals for the races Neon sits out.
const RACE_SEED := 5021
const RACE_IDLE_SEEDS := [RACE_SEED, 77, 4242]
## Stage 5a's two-car race, measured before stage 5b-2 brought the field of
## eight: Neon's car must still drive exactly so - the same keys, the same
## ticks once the field may go, the same spot at the flag. The demo driver now
## drives at full pace (DEMO_PLAYER_AI), so it drives this very race too.
const RACE_HUMAN_TICKS := 4344
const RACE_HUMAN_END := Vector2(1282.8672, 441.6716)
## The script at the keys over the hump on the road (see _race_hump_try),
## measured before the hump's gardens were closed: the legal way must still
## take just as long.
const RACE_HUMP_ROAD_TICKS := 389

var _race_runs := {}                ## whole races already run (see _race_run)
var _race_hump := {}                ## the hump's closed grass, measured once (see _race_in_gardens)


func roughly(a: float, b: float, what: String, tol := 0.01) -> void:
	check(absf(a - b) <= tol, "%s (got %s, expected %s)" % [what, str(a), str(b)])


## What the player holds: nothing, or the named keys.
func _race_keys(held: Array = []) -> Dictionary:
	var input := {"throttle": false, "brake": false, "left": false, "right": false}
	for k in held:
		input[k] = true
	return input


## Steps `race` `ticks` fixed ticks with the player holding `held`. These tests
## are about driving, not about waiting at the line: jump Pac-Man's early start
## first so every car may drive from the tick 1 (the head start itself has its
## own test).
func _race_hold(race, held: Array, ticks: int) -> void:
	if race.time < RacingRace.START_DELAY:
		race.time = RacingRace.START_DELAY
	race.set_player_input(_race_keys(held))
	for i in ticks:
		race.step(RACE_DT)


## A car's speed along its own nose (negative: backing up).
func _race_speed(car: Dictionary) -> float:
	return car["vel"].dot(car["heading"])


## Puts the player's car somewhere by hand - at rest, or rolling at `speed`
## along `heading` - so one rule can be looked at without driving there. Past
## Pac-Man's early start too: these tests drive from here (see _race_hold).
func _race_place(race, pos: Vector2, heading: Vector2, speed := 0.0) -> Dictionary:
	if race.time < RacingRace.START_DELAY:
		race.time = RacingRace.START_DELAY
	var car: Dictionary = race.cars[RacingRace.PLAYER]
	car["pos"] = pos
	car["heading"] = heading.normalized()
	car["vel"] = car["heading"] * speed
	car["slow_timer"] = 0.0
	car["on_hazard"] = false
	car["seg_hint"] = int(RacingTrack.nearest(pos)["distance"] / RacingTrack.step()) \
			% RacingTrack.centerline().size()
	return car


## Drives the player's car over `gate` with the real physics: forwards (the
## way the lap runs) or the wrong way.
func _race_drive_over(race, gate: Dictionary, forwards := true) -> void:
	var way: Vector2 = gate["heading"] if forwards else -gate["heading"]
	_race_place(race, gate["pos"] - way * 40.0, way, 240.0)
	_race_hold(race, ["throttle"], 20)


## A rank dealer that deals the same every time: a race built with it is the
## same race, tick for tick.
func _race_rng(seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return rng


## The AI ranks of a race, car by car (-1 for Neon's car).
func _race_ranks(race) -> Array:
	var ranks := []
	for car in race.cars:
		ranks.append(car["rank"])
	return ranks


## Is `pos` on the dirt lane, by the track's own word? (Track.surface_at looks
## at the whole lap, so only points near the lane are put to it.)
func _race_in_lane(pos: Vector2) -> bool:
	var lane := RacingTrack.shortcut()
	var box := Rect2(lane[0], Vector2.ZERO)
	for p in lane:
		box = box.expand(p)
	if not box.grow(RacingTrack.SHORTCUT_WIDTH).has_point(pos):
		return false
	if absf(RacingTrack.nearest_on_shortcut(pos)["offset"]) > RacingTrack.SHORTCUT_WIDTH * 0.5:
		return false
	return RacingTrack.surface_at(pos) == RacingTrack.SURFACE_SHORTCUT


## Is `pos` on the hump's closed grass (its gardens)? Worked out here from
## where things are, not from which side of the road they lie on, so the race
## cannot pass this by sharing a mistaken sign: off the road and its curbs
## (Track.surface_at), and either inside the hump - the box of its four corner
## points, between its two legs, below its top and down to the bottom
## straight's middle line: the grass round the fenced dirt lane, where the
## quick inside line runs - or beyond its mouth, south of that line between
## the dirt lane's two ends (less one sample of the road at either end, where
## the road's own sampling draws that edge).
func _race_in_gardens(pos: Vector2) -> bool:
	if _race_hump.is_empty():
		var ends := RacingTrack.shortcut_ends()
		var low: Vector2 = RacingTrack.CORNERS[4][0] * RacingTrack.TILE      # the hump's foot, east
		var high: Vector2 = RacingTrack.CORNERS[6][0] * RacingTrack.TILE     # its top, west
		_race_hump = {"low": low, "high": high,
				"mouth_from": ends["exit"]["pos"].x + RacingTrack.SAMPLE_STEP,
				"mouth_to": ends["entry"]["pos"].x - RacingTrack.SAMPLE_STEP}
	var low: Vector2 = _race_hump["low"]
	var high: Vector2 = _race_hump["high"]
	var inside := pos.x > high.x and pos.x < low.x and pos.y > high.y and pos.y <= low.y
	var mouth: bool = pos.y > low.y and pos.x > _race_hump["mouth_from"] and pos.x < _race_hump["mouth_to"]
	if not inside and not mouth:
		return false
	var surface := RacingTrack.surface_at(pos)
	return surface == RacingTrack.SURFACE_OFF or surface == RacingTrack.SURFACE_SHORTCUT


## One whole race, run once and remembered. `kind`: "human" (the keys worked
## by RACE_SCRIPT), "idle" (nobody at the keys) or "demo"; `seed` deals the
## AI ranks. Next to the finished `race` it keeps what happened on the way,
## per car: when each lap was counted, the order the gates fell in, the
## surfaces it touched, the ticks it spent on the dirt lane and in the hump's
## gardens, its hazard hits, the longest way it moved in one tick and its top
## speed along its nose.
func _race_run(kind: String, seed := RACE_SEED) -> Dictionary:
	var key := "%s/%d" % [kind, seed]
	if _race_runs.has(key):
		return _race_runs[key]
	var race = RacingRace.new(kind == "demo", _race_rng(seed))
	var run := {"race": race, "ticks": 0, "laps": [], "gates": [], "surfaces": [], "lane": [],
			"gardens": [], "hits": [], "max_move": [], "max_speed": [], "hud_laps": {}, "places": {},
			"max_lap": 0}
	for car in race.cars:
		for list in ["laps", "gates"]:
			run[list].append([])
		run["surfaces"].append({})
		for count in ["lane", "gardens", "hits"]:
			run[count].append(0)
		run["max_move"].append(0.0)
		run["max_speed"].append(0.0)
	while race.outcome == RacingRace.OUTCOME_PLAYING and run["ticks"] < 12000:
		var before := []
		for car in race.cars:
			before.append({"lap": car["lap"], "gate": car["next_gate"], "pos": car["pos"],
					"hazard": car["on_hazard"]})
		if kind == "human":
			race.set_player_input(RacingRace.ai_input(race.cars[RacingRace.PLAYER], RACE_SCRIPT))
		race.step(RACE_DT)
		run["ticks"] += 1
		for i in race.cars.size():
			var car: Dictionary = race.cars[i]
			if car["lap"] != before[i]["lap"]:
				run["laps"][i].append(race.time)
			if car["next_gate"] != before[i]["gate"]:
				run["gates"][i].append(car["next_gate"])
			if car["on_hazard"] and not before[i]["hazard"]:
				run["hits"][i] += 1
			run["surfaces"][i][car["surface"]] = true
			if _race_in_lane(car["pos"]):
				run["lane"][i] += 1
			if not car["on_road"] and _race_in_gardens(car["pos"]):
				run["gardens"][i] += 1
			run["max_move"][i] = maxf(run["max_move"][i], car["pos"].distance_to(before[i]["pos"]))
			run["max_speed"][i] = maxf(run["max_speed"][i], _race_speed(car))
			run["max_lap"] = maxi(run["max_lap"], car["lap"])
		run["hud_laps"][race.hud_info()["lap"]] = true
		run["places"][race.place()] = true
	_race_runs[key] = run
	return run


## Three times round, every gate in turn: 1 2 3 4 5 and 0 again for the line.
func _race_three_laps_of_gates() -> Array:
	var order := []
	for lap in RacingRace.LAPS:
		order.append_array([1, 2, 3, 4, 5, 0])
	return order


func test_registry_machine_3() -> void:
	check(Registry.is_built(2), "machine 3 is built")
	eq(Registry.entry(2)["id"], "racing", "machine 3 is the racing machine")
	eq(Registry.entry(2)["name"], "RACING", "the marquee reads RACING")
	eq(Registry.index_of("racing"), 2, "RACING stands at registry index 2")
	eq(Registry.scene_for(2), "res://scenes/machines/machine_3.tscn", "registry scene of machine 3")
	eq(Registry.scene_for(2, true), "res://scenes/machines/machine_3.tscn",
			"no placeholder for a built machine")
	check(ResourceLoader.exists(Registry.scene_for(2)), "the machine 3 scene exists")
	# FIGHTER took the racing machine's old place and is still not built.
	eq(Registry.index_of("fighter"), 4, "FIGHTER moved to index 4")
	eq(Registry.entry(4)["name"], "FIGHTER", "its marquee went with it")
	check(not Registry.is_built(4), "FIGHTER is not built")
	eq(Registry.scene_for(4), "", "and has nothing to play")
	var names := []
	for i in Registry.count():
		names.append(Registry.entry(i)["name"])
	eq(names, [HuntState.PREY_NAME, "MARIO", "RACING", "SPACE", "FIGHTER", "DUNGEON", "BURNT BOARD"],
			"the seven machines in their new order")
	eq(HuntState.PREY_NAME, "PAC-MAN", "which starts with PAC-MAN")
	eq(Registry.index_of("space"), 3, "SPACE stays where it was")
	eq(Registry.index_of("dungeon"), 5, "DUNGEON stays where it was")
	eq(Registry.index_of("final"), 6, "the last machine stays last")
	var ctx := Registry.context(2)
	eq(ctx["name"], "RACING", "the standard context names the machine")
	check(not ctx["demo"], "and is not a demo unless asked")
	# Stage 4c hands off to it by order alone: MARIO won, RACING is next.
	var p = Progress.new()
	p.pieces = 2
	var step := Flow.next_step(p)
	eq(step["go"], Flow.GO_MACHINE, "after MARIO the flow starts a machine")
	eq(Registry.entry(step["index"])["id"], "racing", "and that machine is RACING")


func test_racing_grid() -> void:
	var race = RacingRace.new()
	var slots := RacingTrack.grid_slots()
	eq(RacingRace.LAPS, 3, "the race is three laps")
	eq(race.cars.size(), RacingRace.RACERS, "Neon and seven AI rivals: eight cars")
	var neon: Dictionary = race.cars[RacingRace.PLAYER]
	var plug: Dictionary = race.cars[RacingRace.RIVAL]
	eq(neon["variant"], "neon", "the player is Neon's car")
	eq(plug["id"], "pacman", "the rival is Pac-Man")
	eq(neon["pos"], slots[0]["pos"], "Neon stands on the first grid slot")
	eq(plug["pos"], slots[1]["pos"], "the rival on the second")
	eq(neon["heading"], slots[0]["heading"], "Neon points down the road")
	eq(plug["heading"], slots[1]["heading"], "so does the rival")
	check(neon["pos"].distance_to(plug["pos"]) > 2.0 * RacingRace.CAR_RADIUS, "they do not overlap")
	var line := RacingTrack.start()
	for car in race.cars:
		eq(car["vel"], Vector2.ZERO, "%s stands still on the grid" % car["variant"])
		eq(car["lap"], 0, "%s has no lap yet" % car["variant"])
		eq(car["next_gate"], 0, "%s is due at the first checkpoint" % car["variant"])
		eq(RacingTrack.surface_at(car["pos"]), RacingTrack.SURFACE_ROAD,
				"%s starts on the asphalt" % car["variant"])
		check((line["pos"] - car["pos"]).dot(line["heading"]) > 0.0,
				"%s starts behind the line" % car["variant"])
		check(not car.has("lives") and not car.has("damage") and not car.has("health"),
				"%s has nothing to lose but time" % car["variant"])
	check(neon["ai"].is_empty(), "a human drives Neon's car")
	check(not plug["ai"].is_empty(), "the AI drives the rival")
	check(plug["cap"] < 1.0, "the rival's top speed is below the player's")
	check(RacingRace.RANKS[RacingRace.RANK_HARD]["cap"] < 1.0, "even the hardest AI rank is")
	eq(race.outcome, RacingRace.OUTCOME_PLAYING, "the race is on from the start")
	eq(race.time, 0.0, "the clock starts at zero")
	# No menu, no countdown: the first tick already moves the rival.
	race.step(RACE_DT)
	roughly(race.time, RACE_DT, "one tick is one tick of the clock", 0.000001)
	check(_race_speed(plug) > 0.0, "the rival pulls away on the first tick")
	eq(neon["pos"], slots[0]["pos"], "Neon waits for a key")


func test_racing_controls() -> void:
	var race = RacingRace.new()
	var car: Dictionary = race.cars[RacingRace.PLAYER]
	var start: Vector2 = car["pos"]
	# Nobody at the keys: the car stands.
	_race_hold(race, [], 30)
	eq(car["pos"], start, "without a key the car does not move")
	# Throttle builds speed over time - not at once.
	_race_hold(race, ["throttle"], 1)
	roughly(_race_speed(car), RacingRace.ACCEL * RACE_DT, "one tick of throttle is a little speed")
	_race_hold(race, ["throttle"], 59)
	roughly(_race_speed(car), RacingRace.ACCEL, "a second of throttle", 0.5)
	check(car["pos"].x > start.x + 100.0, "the car has gone forwards")
	roughly(car["pos"].y, start.y, "straight down the road")
	# ... up to the top speed, never past it.
	var fastest := 0.0
	race.set_player_input(_race_keys(["throttle"]))
	for i in 60:
		race.step(RACE_DT)
		fastest = maxf(fastest, car["vel"].length())
	roughly(_race_speed(car), RacingRace.MAX_SPEED, "top speed on the asphalt")
	check(fastest <= RacingRace.MAX_SPEED + 0.001, "never faster than the top speed")
	# Letting go coasts; the brake bites much harder.
	_race_hold(race, [], 30)
	var coasted := RacingRace.MAX_SPEED - _race_speed(car)
	roughly(coasted, RacingRace.COAST * 0.5, "half a second of coasting", 0.5)
	var before := _race_speed(car)
	_race_hold(race, ["brake"], 30)
	var braked := before - _race_speed(car)
	roughly(braked, RacingRace.BRAKE * 0.5, "half a second of braking", 0.5)
	check(braked > 3.0 * coasted, "the brake slows far more than coasting")
	check(_race_speed(car) > 0.0, "still rolling forwards")
	# Throttle wins when both are held.
	before = _race_speed(car)
	_race_hold(race, ["throttle", "brake"], 6)
	check(_race_speed(car) > before, "throttle and brake together: throttle")
	# The brake held to a stop turns into reverse - slowly, and only so fast.
	_race_hold(race, ["brake"], 60)
	check(_race_speed(car) < 0.0, "the held brake backs the car up")
	var turn_x: float = car["pos"].x
	_race_hold(race, ["brake"], 180)
	roughly(_race_speed(car), -RacingRace.REVERSE_MAX, "reverse has its own top speed")
	check(car["pos"].x < turn_x - 100.0, "the car has gone backwards")
	check(RacingRace.REVERSE_MAX < RacingRace.MAX_SPEED * 0.5, "reverse is slow")
	# And forwards again.
	_race_hold(race, ["throttle"], 90)
	check(_race_speed(car) > 100.0, "throttle drives it forwards again")
	eq(car["surface"], RacingTrack.SURFACE_ROAD, "all of this on the asphalt")
	eq(car["lap"], 0, "and none of it is a lap")


func test_racing_steering() -> void:
	# The same run-up, then right, left, both or neither.
	var turned := {}
	for held in [["right"], ["left"], ["left", "right"], []]:
		var race = RacingRace.new()
		var car: Dictionary = race.cars[RacingRace.PLAYER]
		_race_hold(race, ["throttle"], 60)
		var keys: Array = ["throttle"]
		keys.append_array(held)
		_race_hold(race, keys, 15)
		turned[",".join(PackedStringArray(held))] = car["heading"].angle()
		roughly(car["heading"].length(), 1.0, "the heading stays a unit vector", 0.0001)
	roughly(turned["right"], RacingRace.STEER_RATE * 0.25, "a quarter second of right, at speed", 0.001)
	check(turned["right"] > 0.0, "right turns the nose clockwise on the screen")
	roughly(turned["left"], -turned["right"], "left is the mirror of right", 0.0001)
	roughly(turned["left,right"], 0.0, "both together cancel", 0.0001)
	roughly(turned[""], 0.0, "no steering key, no turn", 0.0001)
	# Steering needs speed: none at a standstill, less when slow.
	var race = RacingRace.new()
	var car: Dictionary = race.cars[RacingRace.PLAYER]
	_race_hold(race, ["right"], 30)
	roughly(car["heading"].angle(), 0.0, "a standing car does not turn on the spot", 0.0001)
	_race_hold(race, ["throttle"], 15)
	check(_race_speed(car) < RacingRace.STEER_FULL * 0.5, "a slow car ...")
	var a0: float = car["heading"].angle()
	_race_hold(race, ["throttle", "right"], 1)
	var slow_turn: float = car["heading"].angle() - a0
	check(slow_turn > 0.0 and slow_turn < RacingRace.STEER_RATE * RACE_DT * 0.5,
			"... turns, but less than a fast one")
	# Backing up, the same key swings the nose the other way, as a car does.
	var back = RacingRace.new()
	var bcar: Dictionary = back.cars[RacingRace.PLAYER]
	_race_hold(back, ["brake"], 90)
	check(_race_speed(bcar) < 0.0, "backing up")
	_race_hold(back, ["brake", "right"], 15)
	check(bcar["heading"].angle() < 0.0, "in reverse the steering works the other way round")


func test_racing_inertia_and_grip() -> void:
	var race = RacingRace.new()
	var car: Dictionary = race.cars[RacingRace.PLAYER]
	_race_hold(race, ["throttle"], 90)
	roughly(car["vel"].angle_to(car["heading"]), 0.0, "driving straight, the car goes where it points",
			0.0001)
	# Into a bend the car keeps some of its old way: it slides a little.
	_race_hold(race, ["throttle", "right"], 10)
	var slide: float = absf(car["vel"].angle_to(car["heading"]))
	check(slide > 0.01, "in a bend the car's way lags behind its nose")
	check(slide < 0.5, "but the tyres hold most of it")
	check(car["vel"].dot(car["heading"]) > 300.0, "it still mostly goes forwards")
	# Straight again, the grip catches the slide.
	_race_hold(race, ["throttle"], 30)
	check(absf(car["vel"].angle_to(car["heading"])) < slide * 0.05, "the slide is gripped away")
	# One tick of a pure sideways slide on each surface: the less grip, the
	# more of it is left.
	var left := {}
	for name in RacingRace.SURFACES:
		var r = RacingRace.new()
		var spot := _race_surface_spot(name)
		var c := _race_place(r, spot["pos"], spot["heading"])
		c["vel"] = RacingTrack.right_of(c["heading"]) * 200.0
		_race_hold(r, [], 1)
		eq(c["surface"], name, "the %s spot is %s" % [name, name])
		left[name] = c["vel"].length()
		roughly(left[name], 200.0 * (1.0 - RacingRace.GRIP_RATE
				* RacingRace.SURFACES[name]["grip"] * RACE_DT), "slide left on %s" % name)
	check(left[RacingTrack.SURFACE_ROAD] < left[RacingTrack.SURFACE_CURB], "curb grips less than asphalt")
	check(left[RacingTrack.SURFACE_CURB] < left[RacingTrack.SURFACE_SHORTCUT], "dirt less than curb")
	check(left[RacingTrack.SURFACE_SHORTCUT] < left[RacingTrack.SURFACE_OFF], "grass least of all")


## A straight bit of each surface, clear of every hazard: {pos, heading}.
func _race_surface_spot(surface: String) -> Dictionary:
	var at := RacingTrack.point_at(200.0)
	var heading := RacingTrack.heading_at(200.0)
	var side := RacingTrack.right_of(heading)
	match surface:
		RacingTrack.SURFACE_CURB:
			return {"pos": at + side * (RacingTrack.ROAD_HALF + RacingTrack.CURB_WIDTH * 0.5),
					"heading": heading}
		RacingTrack.SURFACE_OFF:
			return {"pos": at + side * 220.0, "heading": heading}
		RacingTrack.SURFACE_SHORTCUT:
			var lane := RacingTrack.shortcut()
			var i := int(370.0 / RacingTrack.SAMPLE_STEP)       # on the lane's straight diagonal
			return {"pos": lane[i], "heading": (lane[i + 1] - lane[i]).normalized()}
	return {"pos": at, "heading": heading}


func test_racing_surfaces() -> void:
	eq(RacingRace.SURFACES.size(), 4, "asphalt, curb, dirt lane, grass")
	var top := {}
	for name in RacingRace.SURFACES:
		var spot := _race_surface_spot(name)
		eq(RacingTrack.surface_at(spot["pos"]), name, "the track calls the %s spot %s" % [name, name])
		# Arriving at full speed with the throttle down: each surface has its own top speed.
		var race = RacingRace.new()
		var car := _race_place(race, spot["pos"], spot["heading"], RacingRace.MAX_SPEED)
		var stayed := true
		var first := 0.0
		race.set_player_input(_race_keys(["throttle"]))
		for i in (8 if name == RacingTrack.SURFACE_SHORTCUT else 20):
			race.step(RACE_DT)
			stayed = stayed and car["surface"] == name \
					and RacingTrack.surface_at(car["pos"]) == name
			if i == 0:
				first = _race_speed(car)
		check(stayed, "the car stays on the %s for the whole test" % name)
		top[name] = _race_speed(car)
		roughly(top[name], RacingRace.MAX_SPEED * RacingRace.SURFACES[name]["speed"],
				"top speed on %s" % name)
		eq(car["on_road"], name == RacingTrack.SURFACE_ROAD or name == RacingTrack.SURFACE_CURB,
				"on_road on %s" % name)
		if name != RacingTrack.SURFACE_ROAD:
			check(first < RacingRace.MAX_SPEED and first > top[name],
					"the %s slows the car down quickly, not in one jump" % name)
	roughly(top[RacingTrack.SURFACE_ROAD], RacingRace.MAX_SPEED, "the asphalt is the fast surface")
	check(top[RacingTrack.SURFACE_CURB] < top[RacingTrack.SURFACE_ROAD], "the curb costs a little")
	check(top[RacingTrack.SURFACE_SHORTCUT] < top[RacingTrack.SURFACE_CURB], "the dirt lane more")
	check(top[RacingTrack.SURFACE_OFF] < top[RacingTrack.SURFACE_SHORTCUT], "the grass most")
	check(top[RacingTrack.SURFACE_OFF] < RacingRace.MAX_SPEED * 0.6, "off the road is slow going")
	# From a standing start the grass also gets a car less far.
	var gone := {}
	for name in [RacingTrack.SURFACE_ROAD, RacingTrack.SURFACE_OFF]:
		var spot := _race_surface_spot(name)
		var race = RacingRace.new()
		var car := _race_place(race, spot["pos"], spot["heading"])
		_race_hold(race, ["throttle"], 90)
		gone[name] = car["pos"].distance_to(spot["pos"])
	check(gone[RacingTrack.SURFACE_OFF] < gone[RacingTrack.SURFACE_ROAD] - 30.0,
			"1.5 s of throttle goes further on asphalt than on grass")
	# The lane: wide enough to drive, and a real way round - shorter than the road it skips.
	var ends := RacingTrack.shortcut_ends()
	var skipped: float = ends["exit"]["distance"] - ends["entry"]["distance"]
	check(RacingTrack.shortcut_length() < skipped, "the dirt lane is shorter than the road it skips")


func test_racing_hazards() -> void:
	var hazards := RacingTrack.hazards()
	check(hazards.size() > 0, "the track has hazards")
	# Through the first puddle with the throttle down.
	var h: Dictionary = hazards[0]
	var race = RacingRace.new()
	var reach: float = h["radius"] + RacingRace.CAR_RADIUS
	var car := _race_place(race, h["pos"] - Vector2(reach + 30.0, 0.0), Vector2.RIGHT, 300.0)
	race.set_player_input(_race_keys(["throttle"]))
	var jolts := 0
	var touched := 0
	var slowest_cap := 0.0
	var hit_at := -1
	for i in 130:
		var before := _race_speed(car)
		var was: bool = car["on_hazard"]
		race.step(RACE_DT)
		if car["on_hazard"]:
			touched += 1
		if car["on_hazard"] and not was:
			hit_at = i
			roughly(_race_speed(car), (before + RacingRace.ACCEL * RACE_DT) * RacingRace.HAZARD_HIT_SCALE,
					"the touch takes most of the speed", 0.5)
			roughly(car["slow_timer"], RacingRace.HAZARD_SLOW_TIME, "and starts the slow spell", 0.0001)
		if _race_speed(car) < before * 0.7:
			jolts += 1
		if hit_at >= 0 and i - hit_at < int(RacingRace.HAZARD_SLOW_TIME / RACE_DT):
			slowest_cap = maxf(slowest_cap, _race_speed(car))
	check(hit_at >= 0 and hit_at < 20, "the car reaches the puddle")
	eq(jolts, 1, "one touch, one jolt")
	check(touched > 1, "it drives through the puddle for a few ticks")
	check(not car["on_hazard"], "and out the other side")
	check(slowest_cap <= RacingRace.MAX_SPEED * RacingRace.HAZARD_SLOW_CAP + 0.001,
			"while slowed the throttle cannot push it past the slow cap")
	check(car["slow_timer"] <= 0.0, "the slow spell is brief")
	check(_race_speed(car) > RacingRace.MAX_SPEED * RacingRace.HAZARD_SLOW_CAP + 100.0,
			"afterwards it picks up speed again")
	eq(car["surface"], RacingTrack.SURFACE_ROAD, "still on the asphalt")
	check(RacingRace.HAZARD_SLOW_TIME <= 2.0, "brief means a second or two")
	eq(race.outcome, RacingRace.OUTCOME_PLAYING, "a hazard ends nothing")
	eq(car["lap"], 0, "and costs no lap")
	# Standing in one does not hit again and again; leaving and coming back does.
	var still = RacingRace.new()
	var scar := _race_place(still, h["pos"], Vector2.RIGHT)
	_race_hold(still, [], 1)
	check(scar["on_hazard"] and scar["slow_timer"] > 0.0, "a car in the puddle is slowed")
	_race_hold(still, [], 120)
	check(scar["on_hazard"] and scar["slow_timer"] <= 0.0, "standing in it does not slow it again")
	_race_place(still, h["pos"] + Vector2(reach + 40.0, 0.0), Vector2.RIGHT)
	_race_hold(still, [], 1)
	check(not scar["on_hazard"] and scar["slow_timer"] <= 0.0, "out of it nothing happens")
	_race_place(still, h["pos"], Vector2.RIGHT)
	_race_hold(still, [], 1)
	check(scar["slow_timer"] > 0.0, "coming back is a new touch")
	# Just beside it: no touch.
	var miss = RacingRace.new()
	var mcar := _race_place(miss, h["pos"] + Vector2(0.0, -(reach + 2.0)), Vector2.RIGHT, 100.0)
	_race_hold(miss, [], 3)
	check(not mcar["on_hazard"] and mcar["slow_timer"] <= 0.0, "a car that passes beside it is not slowed")
	# Every hazard of the track counts, whatever its kind.
	var kinds := {}
	for hz in hazards:
		var r = RacingRace.new()
		var c := _race_place(r, hz["pos"] - Vector2(hz["radius"] + RacingRace.CAR_RADIUS + 20.0, 0.0),
				Vector2.RIGHT, 200.0)
		var hit := false
		for i in 40:
			r.step(RACE_DT)
			hit = hit or c["on_hazard"]
		check(hit and c["slow_timer"] > 0.0, "the %s at %s slows a car" % [hz["type"], str(hz["pos"])])
		kinds[hz["type"]] = true
	eq(kinds.size(), 3, "puddles, spools and manholes")


## Moves `car` over `gate` by the rule alone (no driving): a short hop across
## the middle of the gate, forwards or the wrong way.
func _race_hop(race, car: Dictionary, gate: Dictionary, forwards := true) -> void:
	var back: Vector2 = gate["pos"] - gate["heading"] * 12.0
	var front: Vector2 = gate["pos"] + gate["heading"] * 12.0
	if forwards:
		race._gates(car, back, front)
	else:
		race._gates(car, front, back)


func test_racing_gate_rules() -> void:
	var gates: Array = RacingRace.gates()
	var cps := RacingTrack.checkpoints()
	eq(gates.size(), cps.size() + 1, "every checkpoint, then the line")
	for i in cps.size():
		eq(gates[i]["pos"], cps[i]["pos"], "gate %d is checkpoint %d" % [i, i])
		if i > 0:
			check(gates[i]["distance"] > gates[i - 1]["distance"], "checkpoint %d comes after %d" % [i, i - 1])
	var finish: Dictionary = gates[gates.size() - 1]
	eq(finish["pos"], RacingTrack.start()["pos"], "the last gate is the start/finish line")
	# The shortcut skips no gate: it leaves and rejoins between the same two.
	var ends := RacingTrack.shortcut_ends()
	check(ends["entry"]["distance"] > gates[2]["distance"] and ends["exit"]["distance"] < gates[3]["distance"],
			"the dirt lane lies between two checkpoints")
	# What a crossing is.
	var g: Dictionary = gates[0]
	var back: Vector2 = g["pos"] - g["heading"] * 10.0
	var front: Vector2 = g["pos"] + g["heading"] * 10.0
	check(RacingRace.crossed(back, front, g), "over the gate, forwards: crossed")
	check(not RacingRace.crossed(front, back, g), "the wrong way: not crossed")
	check(not RacingRace.crossed(back, back, g), "standing still: not crossed")
	check(not RacingRace.crossed(back, g["pos"] - g["heading"] * 2.0, g), "stopping short: not crossed")
	var wide: Vector2 = (g["b"] - g["a"]).normalized() * (g["a"].distance_to(g["b"]) * 0.5 + 30.0)
	check(not RacingRace.crossed(back + wide, front + wide, g), "past the end of the gate: not crossed")
	check(not RacingRace.crossed(back - wide, front - wide, g), "past its other end: not crossed")
	check(not RacingRace.crossed(g["a"] - g["heading"], g["b"] - g["heading"], g), "along the gate: not crossed")
	check(RacingRace.crossed(g["a"] + (g["b"] - g["a"]) * 0.02 - g["heading"],
			g["a"] + (g["b"] - g["a"]) * 0.02 + g["heading"], g), "over the curb end of the gate: crossed")

	var race = RacingRace.new()
	var car: Dictionary = race.cars[RacingRace.PLAYER]
	# The line first: nothing. A later checkpoint first: nothing.
	_race_hop(race, car, finish)
	eq([car["lap"], car["next_gate"]], [0, 0], "the line without the checkpoints is no lap")
	for i in range(1, cps.size()):
		_race_hop(race, car, gates[i])
	eq([car["lap"], car["next_gate"]], [0, 0], "checkpoints out of turn count for nothing")
	# Checkpoint 0 the wrong way: nothing. Forwards: on to the next. Again: nothing.
	_race_hop(race, car, gates[0], false)
	eq(car["next_gate"], 0, "a gate crossed backwards counts for nothing")
	_race_hop(race, car, gates[0])
	eq(car["next_gate"], 1, "the expected gate, forwards: the next one is due")
	_race_hop(race, car, gates[0])
	_race_hop(race, car, gates[0], false)
	_race_hop(race, car, gates[0])
	eq(car["next_gate"], 1, "crossing the same gate again changes nothing")
	# Skipping one: the car waits at the gate it skipped, whatever else it crosses.
	_race_hop(race, car, gates[2])
	_race_hop(race, car, gates[3])
	_race_hop(race, car, gates[4])
	_race_hop(race, car, finish)
	eq([car["lap"], car["next_gate"]], [0, 1], "a skipped checkpoint: no lap, still due at it")
	# In order now, and the line backwards first.
	for i in range(1, cps.size()):
		_race_hop(race, car, gates[i])
		eq(car["next_gate"], i + 1, "checkpoint %d in turn" % i)
	eq(car["lap"], 0, "all checkpoints are not yet a lap")
	_race_hop(race, car, finish, false)
	eq([car["lap"], car["next_gate"]], [0, cps.size()], "the line crossed backwards is no lap")
	_race_hop(race, car, finish)
	eq([car["lap"], car["next_gate"]], [1, 0], "all checkpoints, then the line forwards: one lap")
	# The line again and again: still one.
	for i in 5:
		_race_hop(race, car, finish)
		_race_hop(race, car, finish, false)
	eq([car["lap"], car["next_gate"]], [1, 0], "crossing the line over and over adds no lap")
	# The rival's laps are its own.
	eq(race.cars[RacingRace.RIVAL]["lap"], 0, "one car's lap is not the other's")


func test_racing_gates_driven() -> void:
	# The same rules with the car really driven over the gates by the physics.
	var gates: Array = RacingRace.gates()
	var finish: Dictionary = gates[gates.size() - 1]
	var race = RacingRace.new()
	var car: Dictionary = race.cars[RacingRace.PLAYER]
	# From the grid: over the line, back behind it in reverse, over it again - four times.
	var forwards := 0
	for i in 4:
		race.set_player_input(_race_keys(["throttle"]))
		var guard := 0
		while car["pos"].x < finish["pos"].x + 30.0 and guard < 300:
			var x0: float = car["pos"].x
			race.step(RACE_DT)
			if x0 < finish["pos"].x and car["pos"].x >= finish["pos"].x:
				forwards += 1
			guard += 1
		race.set_player_input(_race_keys(["brake"]))
		guard = 0
		while car["pos"].x > finish["pos"].x - 30.0 and guard < 600:
			race.step(RACE_DT)
			guard += 1
	eq(forwards, 4, "the car drove over the line four times")
	eq([car["lap"], car["next_gate"]], [0, 0], "driving to and fro over the line awards no lap")
	# The wrong way through checkpoint 0, then the right way.
	_race_drive_over(race, gates[0], false)
	eq(car["next_gate"], 0, "driven through a checkpoint backwards: nothing")
	_race_drive_over(race, gates[0])
	eq(car["next_gate"], 1, "driven through it forwards: counted")
	# Backing over a gate with the nose pointing the right way is still backwards.
	var g1: Dictionary = gates[1]
	_race_place(race, g1["pos"] + g1["heading"] * 40.0, g1["heading"], -120.0)
	_race_hold(race, ["brake"], 60)
	check((car["pos"] - g1["pos"]).dot(g1["heading"]) < 0.0, "the car backed over checkpoint 1")
	eq(car["next_gate"], 1, "backing over a gate does not count")
	# Cutting across the course: straight to the last checkpoints and the line.
	_race_drive_over(race, gates[3])
	_race_drive_over(race, gates[4])
	_race_drive_over(race, finish)
	eq([car["lap"], car["next_gate"]], [0, 1], "a cut across the course is no lap")
	# Driving round a gate on the grass is not crossing it.
	var wide: Vector2 = g1["pos"] + RacingTrack.right_of(g1["heading"]) \
			* (RacingTrack.ROAD_HALF + RacingTrack.CURB_WIDTH + 40.0)
	_race_place(race, wide - g1["heading"] * 40.0, g1["heading"], 200.0)
	_race_hold(race, ["throttle"], 30)
	check((car["pos"] - g1["pos"]).dot(g1["heading"]) > 0.0, "the car passed checkpoint 1 on the grass")
	eq(car["next_gate"], 1, "passing beside a gate does not count")
	# Every gate in turn, driven: a lap. The line once more: no second one.
	for i in range(1, gates.size() - 1):
		_race_drive_over(race, gates[i])
		eq(car["next_gate"], i + 1, "driven through checkpoint %d in turn" % i)
	_race_drive_over(race, finish)
	eq([car["lap"], car["next_gate"]], [1, 0], "then over the line: lap 1")
	_race_drive_over(race, finish)
	eq([car["lap"], car["next_gate"]], [1, 0], "over the line again: still lap 1")
	eq(race.outcome, RacingRace.OUTCOME_PLAYING, "one lap is not the race")


## Puts `car` one hop short of finishing the race: two laps done, every
## checkpoint of the third crossed, rolling at the line.
func _race_at_the_flag(car: Dictionary) -> void:
	var finish := RacingTrack.start()
	car["lap"] = RacingRace.LAPS - 1
	car["next_gate"] = RacingRace.gates().size() - 1
	car["pos"] = finish["pos"] - finish["heading"] * 3.0
	car["heading"] = finish["heading"]
	car["vel"] = finish["heading"] * 300.0
	car["seg_hint"] = 0


func test_racing_finish_once() -> void:
	# The player's third lap ends the race at once; nothing counts after it.
	var race = RacingRace.new()
	var neon: Dictionary = race.cars[RacingRace.PLAYER]
	var plug: Dictionary = race.cars[RacingRace.RIVAL]
	_race_at_the_flag(neon)
	_race_hold(race, ["throttle"], 1)
	eq(neon["lap"], RacingRace.LAPS, "the third lap is counted")
	eq(race.outcome, RacingRace.OUTCOME_PLAYER_WON, "and the player has won")
	var t: float = race.time
	var where: Vector2 = neon["pos"]
	var rival_where: Vector2 = plug["pos"]
	_race_hold(race, ["throttle"], 120)
	eq(race.time, t, "the clock stops with the race")
	eq(neon["pos"], where, "the winner moves no further")
	eq(plug["pos"], rival_where, "nor does the other car")
	for g in RacingRace.gates():
		_race_hop(race, neon, g)
		_race_hop(race, plug, g)
	eq(neon["lap"], RacingRace.LAPS, "no fourth lap for the winner")
	eq(plug["lap"], 0, "and no lap for the other car after the flag")
	eq(race.outcome, RacingRace.OUTCOME_PLAYER_WON, "the result stands")
	# The rival's third lap first: the player has lost, and stays lost.
	var lost = RacingRace.new()
	_race_at_the_flag(lost.cars[RacingRace.RIVAL])
	_race_hold(lost, [], 1)
	eq(lost.outcome, RacingRace.OUTCOME_RIVAL_WON, "the rival's third lap first: the rival wins")
	_race_at_the_flag(lost.cars[RacingRace.PLAYER])
	_race_hold(lost, ["throttle"], 30)
	eq(lost.cars[RacingRace.PLAYER]["lap"], RacingRace.LAPS - 1, "too late: the player's lap no longer counts")
	eq(lost.outcome, RacingRace.OUTCOME_RIVAL_WON, "the result stands")
	# Both over the line in the same tick: one winner, the player.
	var tie = RacingRace.new()
	_race_at_the_flag(tie.cars[RacingRace.PLAYER])
	_race_at_the_flag(tie.cars[RacingRace.RIVAL])
	_race_hold(tie, ["throttle"], 1)
	eq(tie.outcome, RacingRace.OUTCOME_PLAYER_WON, "a dead heat goes to the player - one result, not two")
	# Two laps are not three.
	var two = RacingRace.new()
	_race_at_the_flag(two.cars[RacingRace.PLAYER])
	two.cars[RacingRace.PLAYER]["lap"] = RacingRace.LAPS - 2
	_race_hold(two, ["throttle"], 1)
	eq(two.cars[RacingRace.PLAYER]["lap"], RacingRace.LAPS - 1, "the second lap is counted")
	eq(two.outcome, RacingRace.OUTCOME_PLAYING, "but the race goes on to the third")


func test_racing_three_laps() -> void:
	# A whole race at the keys: every lap is every gate in turn, really driven.
	var run := _race_run("human")
	var race = run["race"]
	var car: Dictionary = race.cars[RacingRace.PLAYER]
	check(run["ticks"] < 12000, "the race comes to an end")
	eq(car["lap"], 3, "the player drove three laps")
	eq(run["laps"][0].size(), 3, "three laps were counted, one at a time")
	eq(run["gates"][0], _race_three_laps_of_gates(), "each of them through every gate in order")
	eq(run["max_lap"], RacingRace.LAPS, "nobody is ever given a fourth lap")
	# No lap can be had faster than the road allows.
	var quickest := 0.85 * RacingTrack.lap_length() / RacingRace.MAX_SPEED
	var last := 0.0
	for t in run["laps"][0]:
		check(t - last > quickest, "a lap takes a lap's time (%.1f s)" % (t - last))
		last = t
	roughly(race.time, run["ticks"] * RACE_DT, "the clock is the ticks", 0.001)
	roughly(run["laps"][0][2], race.time, "the race ends on the tick of the third lap", 0.0001)
	for i in race.cars.size():
		check(run["max_move"][i] <= RACE_MAX_MOVE,
				"car %d is never moved further than it can drive in a tick" % i)
	check(not run["surfaces"][0].has(RacingTrack.SURFACE_SHORTCUT), "this driver stayed on the road")
	check(not run["surfaces"][0].has(RacingTrack.SURFACE_OFF), "and never left it for the grass")
	# After the flag nothing moves any more.
	var t_end: float = race.time
	var where: Vector2 = car["pos"]
	_race_hold(race, ["throttle"], 300)
	eq(race.time, t_end, "the finished race does not go on")
	eq(car["pos"], where, "the car stays where it finished")
	eq(car["lap"], 3, "three laps it is")
	eq(race.outcome, RacingRace.OUTCOME_PLAYER_WON, "and the result stands")
	# The same keys and the same deal again give the same race, tick for tick.
	var again = RacingRace.new(false, _race_rng(RACE_SEED))
	var ticks := 0
	while again.outcome == RacingRace.OUTCOME_PLAYING and ticks < 12000:
		again.set_player_input(RacingRace.ai_input(again.cars[RacingRace.PLAYER], RACE_SCRIPT))
		again.step(RACE_DT)
		ticks += 1
	eq(ticks, run["ticks"], "the same race takes the same number of ticks")
	eq(again.cars[RacingRace.PLAYER]["pos"], where, "and ends on the same spot")
	eq(again.cars[RacingRace.RIVAL]["pos"], race.cars[RacingRace.RIVAL]["pos"], "for the rival too")
	for i in again.cars.size():
		eq(again.cars[i]["pos"], race.cars[i]["pos"], "and for every one of the eight (car %d)" % i)


func test_racing_outcomes() -> void:
	check(RacingRace.OUTCOME_PLAYING != RacingRace.OUTCOME_PLAYER_WON
			and RacingRace.OUTCOME_PLAYER_WON != RacingRace.OUTCOME_RIVAL_WON
			and RacingRace.OUTCOME_PLAYING != RacingRace.OUTCOME_RIVAL_WON, "three different outcomes")
	# Driven well, the player wins: three laps before the rival's third.
	var win := _race_run("human")
	eq(win["race"].outcome, RacingRace.OUTCOME_PLAYER_WON, "a well driven race is won")
	eq(win["race"].cars[RacingRace.PLAYER]["lap"], 3, "with the player's three laps")
	check(win["race"].cars[RacingRace.RIVAL]["lap"] < 3, "before the rival's third")
	for i in range(1, win["race"].cars.size()):
		check(win["race"].cars[i]["lap"] < 3, "before any rival's third (car %d)" % i)
	eq(win["race"].winner, RacingRace.PLAYER, "the first over the line is Neon")
	eq(win["race"].place(), 1, "the winner is first")
	# Nobody at the keys: the rival wins.
	var loss := _race_run("idle")
	eq(loss["race"].outcome, RacingRace.OUTCOME_RIVAL_WON, "a race not driven is lost")
	eq(loss["race"].cars[RacingRace.RIVAL]["lap"], 3, "to the rival's three laps")
	eq(loss["race"].cars[RacingRace.PLAYER]["lap"], 0, "the player has none")
	eq(loss["race"].cars[RacingRace.PLAYER]["pos"], RacingTrack.grid_slots()[0]["pos"],
			"Neon never left the grid")
	eq(loss["race"].place(), RacingRace.RACERS, "the loser is last of the eight")
	eq(loss["race"].place(RacingRace.RIVAL), 1, "the rival first")
	eq(loss["race"].winner, RacingRace.RIVAL, "the first over the line is the rival")


func test_racing_rival() -> void:
	var run := _race_run("idle")
	var race = run["race"]
	var plug: Dictionary = race.cars[RacingRace.RIVAL]
	eq(plug["lap"], 3, "the rival completes three laps")
	eq(run["gates"][1], _race_three_laps_of_gates(), "through every gate in order, every lap")
	eq(run["laps"][1].size(), 3, "counted one at a time")
	roughly(plug["cap"], RacingRace.RANKS[RacingRace.RANK_HARD]["cap"], "the rival drives at the Hard rank's pace",
			0.000001)
	check(run["max_move"][1] <= RACE_MAX_MOVE * plug["cap"],
			"it is never moved further than its own top speed allows")
	# The shortcut is closed: the rival keeps to the regular course all race.
	check(not run["surfaces"][1].has(RacingTrack.SURFACE_SHORTCUT), "it never drives on the dirt lane")
	eq(run["lane"][1], 0, "it is never found in the lane")
	check(not run["surfaces"][1].has(RacingTrack.SURFACE_OFF), "and never strays onto the grass")
	eq(run["hits"][1], 0, "it steers round every hazard on the road")
	# Its pace: beatable. A clean human run is still ahead, head start and all,
	# yet it is no walkover.
	var human := _race_run("human")
	check(race.time > human["race"].time + 2.0, "a well driven race beats the rival")
	check(race.time < human["race"].time * 1.5, "but the rival is not hopeless")
	check(race.time > 75.0 and race.time < 100.0, "its three laps take about a minute and a half")
	# Deterministic: the same race again, to the tick.
	var again = RacingRace.new()
	for i in 1500:
		again.step(RACE_DT)
	var first = RacingRace.new()
	for i in 1500:
		first.step(RACE_DT)
	eq(again.cars[RacingRace.RIVAL]["pos"], first.cars[RacingRace.RIVAL]["pos"],
			"the rival drives the same line every time")
	eq(again.cars[RacingRace.RIVAL]["heading"], first.cars[RacingRace.RIVAL]["heading"],
			"to the last bit")


func test_racing_demo() -> void:
	# Demo: the player's car drives itself, with the same gates and physics.
	var run := _race_run("demo")
	var race = run["race"]
	check(race.demo, "a demo race")
	eq(race.outcome, RacingRace.OUTCOME_PLAYER_WON, "the demo ends by itself, won")
	eq(race.cars[RacingRace.PLAYER]["lap"], 3, "after three laps")
	eq(run["gates"][0], _race_three_laps_of_gates(), "through every gate in order")
	check(not run["surfaces"][0].has(RacingTrack.SURFACE_SHORTCUT), "on the road all the way")
	for i in range(1, race.cars.size()):
		check(not run["surfaces"][i].has(RacingTrack.SURFACE_SHORTCUT),
				"and so is every AI car (car %d): no shortcut" % i)
	check(not run["surfaces"][0].has(RacingTrack.SURFACE_OFF), "the demo driver stays off the grass")
	eq(run["hits"][0], 0, "and clear of the hazards")
	check(run["max_move"][0] <= RACE_MAX_MOVE, "it is driven, not moved")
	check(run["places"].has(1), "Neon is seen in first place")
	# The keys do nothing in a demo.
	var deaf = RacingRace.new(true)
	_race_hold(deaf, ["brake", "left"], 240)
	var plain = RacingRace.new(true)
	plain.time = RacingRace.START_DELAY   ## as _race_hold does for `deaf`
	for i in 240:
		plain.step(RACE_DT)
	eq(deaf.cars[RacingRace.PLAYER]["pos"], plain.cars[RacingRace.PLAYER]["pos"],
			"a demo does not listen to the keys")
	check(plain.cars[RacingRace.PLAYER]["pos"].x > RacingTrack.grid_slots()[0]["pos"].x + 300.0,
			"it drives off by itself")
	# Stage 5a's order to take the shortcut on a lap is obsolete: the shortcut
	# is closed, and a demo driver told to use it on lap 1 drives the regular
	# course exactly as the plain demo does.
	var told = RacingRace.new(true, _race_rng(RACE_SEED))
	var neon: Dictionary = told.cars[RacingRace.PLAYER]
	neon["ai"]["shortcut_lap"] = 1
	var lane_ticks := 0
	var told_ticks := 0
	while neon["lap"] == 0 and told_ticks < 4000:
		told.step(RACE_DT)
		told_ticks += 1
		if neon["surface"] == RacingTrack.SURFACE_SHORTCUT or _race_in_lane(neon["pos"]):
			lane_ticks += 1
	eq(lane_ticks, 0, "the old shortcut order takes nobody into the dirt lane")
	eq(neon["lap"], 1, "the lap is driven on the course and counted")
	roughly(told.time, run["laps"][0][0], "on the very tick of the plain demo's first lap", 0.0001)


func test_racing_hud() -> void:
	var race = RacingRace.new(false, _race_rng(RACE_SEED))
	var info: Dictionary = race.hud_info()
	eq(info, {"title": "TOWN CIRCUIT", "lap": 1, "laps": 3, "place": 1, "racers": 8, "time": 0.0},
			"the strip at the start: first of eight")
	eq(RacingArt.hud_place(info), "POS 1/8", "which the art writes as POS 1/8")
	var cars: Array = race.art_cars()
	eq(cars.size(), RacingRace.RACERS, "all eight cars go on the track map")
	eq(cars[0]["variant"], "neon", "Neon's among them")
	for car in cars:
		check(RacingArt.CAR_VARIANTS.has(car["variant"]), "%s is a car the art can paint" % car["id"])
	# The rival passes the waiting Neon: no longer first, the clock running.
	for i in 120:
		race.step(RACE_DT)
	info = race.hud_info()
	check(info["place"] > 1, "passed by the field: Neon is no longer first")
	eq(info["place"], race.place(), "the strip shows Neon's place")
	check(race.place(RacingRace.RIVAL) < info["place"], "the rival is ahead of him")
	eq(RacingArt.hud_place(info), "POS %d/8" % info["place"], "out of eight")
	roughly(info["time"], 2.0, "the strip shows the race clock", 0.0001)
	eq(cars[1]["pos"], race.cars[RacingRace.RIVAL]["pos"], "the map follows the rival's car")
	eq(cars[0]["pos"], race.cars[RacingRace.PLAYER]["pos"], "and Neon's")
	# Over a whole race the lap goes 1, 2, 3 and stays at 3 after the flag.
	var run := _race_run("human")
	eq(run["hud_laps"].keys(), [1, 2, 3], "the strip counts LAP 1, 2, 3")
	eq(run["race"].hud_info()["lap"], 3, "after the flag it still says 3/3")
	eq(run["race"].hud_info()["place"], 1, "and first place")
	roughly(run["race"].hud_info()["time"], run["race"].time, "with the finishing time", 0.0001)
	# Place follows the road: in the lost race Neon is last once the field has passed.
	var idle := _race_run("idle")
	check(idle["places"].has(1) and idle["places"].has(RacingRace.RACERS),
			"first on the grid, last once the field has passed")
	# Halfway round the first lap the car ahead on the road is ahead on the strip.
	var mid = RacingRace.new(true, _race_rng(RACE_SEED))
	for i in 600:
		mid.step(RACE_DT)
	var ahead: bool = mid.progress(mid.cars[RacingRace.PLAYER]) >= mid.progress(mid.cars[RacingRace.RIVAL])
	eq(mid.place() < mid.place(RacingRace.RIVAL), ahead, "place is who is further round")
	var places := []
	for i in mid.cars.size():
		places.append(mid.place(i))
	places.sort()
	eq(places, [1, 2, 3, 4, 5, 6, 7, 8], "one first, one second ... one eighth")


# ------------------------------------------- machine 3: the field of eight

func test_racing_field() -> void:
	eq(RacingRace.RACERS, 8, "the field is eight cars")
	eq(RacingRace.PLAYER, 0, "Neon's is car 0")
	eq(RacingRace.RIVAL, RacingRace.PACMAN, "the rival is Pac-Man")
	var race = RacingRace.new(false, _race_rng(RACE_SEED))
	race.time = RacingRace.START_DELAY   ## the field waits at the line (see _race_hold)
	eq(race.cars.size(), RacingRace.RACERS, "eight cars on the grid")
	var neon: Dictionary = race.cars[RacingRace.PLAYER]
	var pac: Dictionary = race.cars[RacingRace.PACMAN]
	eq(neon["id"], "neon", "car 0 is Neon")
	check(neon["ai"].is_empty(), "driven by the player")
	eq(neon["rank"], -1, "and with no AI rank")
	eq(pac["id"], "pacman", "car %d is Pac-Man" % RacingRace.PACMAN)
	eq(pac["name"], HuntState.PREY_NAME, "named PAC-MAN")
	var ids := {}
	var names := {}
	var ai := 0
	for i in race.cars.size():
		var car: Dictionary = race.cars[i]
		ids[car["id"]] = true
		names[car["name"]] = true
		check(RacingArt.CAR_VARIANTS.has(car["variant"]), "%s is a car the art can paint" % car["id"])
		if i != RacingRace.PLAYER:
			ai += 1
			check(not car["ai"].is_empty(), "%s is driven by the AI" % car["id"])
			roughly(car["ai"]["cap"], car["cap"], "%s's driver knows its car's pace" % car["id"], 0.000001)
	eq(ids.size(), RacingRace.RACERS, "eight different racers")
	eq(names.size(), RacingRace.RACERS, "with eight different names")
	eq(ai, 7, "Neon against seven AI rivals")
	# The grid: eight slots, two staggered files, the front four where the
	# track paints its boxes.
	var slots: Array = RacingRace.grid_slots()
	var painted := RacingTrack.grid_slots()
	eq(slots.size(), RacingRace.RACERS, "a grid slot for every car")
	for k in painted.size():
		eq(slots[k]["pos"], painted[k]["pos"], "slot %d is the track's painted box %d" % [k, k])
		eq(slots[k]["heading"], painted[k]["heading"], "and points the same way (%d)" % k)
	var line := RacingTrack.start()
	var back := -INF
	for k in slots.size():
		var slot: Dictionary = slots[k]
		var car: Dictionary = race.cars[k]
		eq(car["pos"], slot["pos"], "%s stands on slot %d" % [car["id"], k])
		eq(car["heading"], slot["heading"], "%s points down the road" % car["id"])
		eq(RacingTrack.surface_at(slot["pos"]), RacingTrack.SURFACE_ROAD, "slot %d is on the asphalt" % k)
		var near := RacingTrack.nearest(slot["pos"])
		check(slot["heading"].dot(RacingTrack.heading_at(near["distance"])) > 0.99,
				"slot %d faces the way the road runs" % k)
		check((line["pos"] - slot["pos"]).dot(line["heading"]) > 0.0, "slot %d is behind the line" % k)
		var behind := fposmod(-float(near["distance"]), RacingTrack.lap_length())
		check(behind > back, "slot %d is further back than slot %d" % [k, k - 1])
		back = behind
		for j in k:
			check(slot["pos"].distance_to(slots[j]["pos"]) > 2.0 * RacingRace.CAR_RADIUS,
					"slots %d and %d do not overlap" % [j, k])
		eq(car["vel"], Vector2.ZERO, "%s stands still" % car["id"])
		eq([car["lap"], car["next_gate"]], [0, 0], "%s has no lap yet" % car["id"])
	# No countdown: on the first tick all seven AI cars pull away; Neon waits.
	race.step(RACE_DT)
	for i in range(1, race.cars.size()):
		check(_race_speed(race.cars[i]) > 0.0, "%s pulls away on the first tick" % race.cars[i]["id"])
	eq(neon["pos"], slots[0]["pos"], "Neon waits for a key")
	eq(race.hud_info()["racers"], 8, "the strip counts eight racers")


func test_racing_ranks() -> void:
	# Seven ranks, Medium up to Hard, each a faster driver than the one below.
	eq(RacingRace.RANKS.size(), 7, "seven AI ranks")
	eq(RacingRace.RANK_MEDIUM, 0, "Medium is the bottom rank")
	eq(RacingRace.RANK_HARD, RacingRace.RANKS.size() - 1, "Hard is the top rank")
	eq(RacingRace.RANKS[RacingRace.RANK_MEDIUM]["name"], "MEDIUM", "the band starts at MEDIUM")
	eq(RacingRace.RANKS[RacingRace.RANK_HARD]["name"], "HARD", "and ends at HARD")
	var names := {}
	for r in RacingRace.RANKS.size():
		names[RacingRace.RANKS[r]["name"]] = true
		if r > 0:
			check(RacingRace.RANKS[r]["cap"] > RacingRace.RANKS[r - 1]["cap"] + 0.015,
					"rank %d is clearly faster than rank %d" % [r, r - 1])
	eq(names.size(), 7, "seven different names")
	var hard: float = RacingRace.RANKS[RacingRace.RANK_HARD]["cap"]
	var medium: float = RacingRace.RANKS[RacingRace.RANK_MEDIUM]["cap"]
	check(hard < 1.0, "Hard is still slower than Neon's car at full throttle")
	check(hard < RacingRace.DEMO_PLAYER_AI["cap"], "and than Neon driving himself in the demo")
	check(medium >= 0.5, "Medium is no crawl")
	check(hard - medium >= 0.1, "a real spread from Medium to Hard")
	# The deal: Pac-Man always Hard; the six others one each of the six ranks below.
	var deal: Array = RacingRace.deal_ranks(_race_rng(9))
	eq(deal.size(), 7, "one rank for each of the seven AI cars")
	eq(deal[0], RacingRace.RANK_HARD, "Pac-Man's comes first, and it is Hard")
	var sorted := deal.duplicate()
	sorted.sort()
	eq(sorted, [0, 1, 2, 3, 4, 5, 6], "every rank once")
	eq(RacingRace.deal_ranks(_race_rng(9)), deal, "the same seed deals the same")
	for seed in 40:
		var race = RacingRace.new(false, _race_rng(seed))
		race.time = RacingRace.START_DELAY   ## ranks are about pace, not the wait (see _race_hold)
		var seen := {}
		eq(race.cars[RacingRace.PACMAN]["rank"], RacingRace.RANK_HARD, "seed %d: Pac-Man is Hard" % seed)
		for i in range(1, race.cars.size()):
			var car: Dictionary = race.cars[i]
			var r: int = car["rank"]
			check(r >= RacingRace.RANK_MEDIUM and r <= RacingRace.RANK_HARD,
					"seed %d: %s's rank is from Medium to Hard" % [seed, car["id"]])
			check(not seen.has(r), "seed %d: rank %d is dealt once" % [seed, r])
			seen[r] = true
			if i != RacingRace.PACMAN:
				check(r < RacingRace.RANK_HARD, "seed %d: only Pac-Man is Hard" % seed)
			# The rank is how the car drives, not a label.
			roughly(car["cap"], RacingRace.RANKS[r]["cap"], "seed %d: %s drives at its rank's pace"
					% [seed, car["id"]], 0.000001)
		eq(seen.size(), 7, "seed %d: seven ranks for seven cars" % seed)


func test_racing_rank_shuffle() -> void:
	# Over many deals each of the six plug cars gets every rank below Hard.
	var deals := {}
	var per_car := []
	for k in 6:
		per_car.append({})
	for seed in 60:
		var deal: Array = RacingRace.deal_ranks(_race_rng(seed))
		eq(deal[0], RacingRace.RANK_HARD, "seed %d: Pac-Man Hard" % seed)
		deals[str(deal)] = true
		for k in 6:
			per_car[k][deal[k + 1]] = true
	check(deals.size() > 30, "sixty seeds deal many different orders (%d)" % deals.size())
	for k in 6:
		eq(per_car[k].size(), 6, "plug car %d gets each of the six lower ranks over the seeds" % (k + 1))
	# A seeded race can be recreated exactly; another seed reshuffles.
	var a = RacingRace.new(false, _race_rng(31))
	eq(_race_ranks(RacingRace.new(false, _race_rng(31))), _race_ranks(a), "the same seed, the same race")
	check(_race_ranks(RacingRace.new(false, _race_rng(32))) != _race_ranks(a), "another seed reshuffles")
	# One dealer, races one after the other: each is dealt afresh.
	var rng := _race_rng(31)
	var first = RacingRace.new(false, rng)
	var second = RacingRace.new(false, rng)
	eq(_race_ranks(first), _race_ranks(a), "the first race from the dealer")
	check(_race_ranks(second) != _race_ranks(first), "the next race from the same dealer is reshuffled")
	# Without a dealer of its own every new race gets a fresh random deal.
	var fresh := {}
	for i in 12:
		var race = RacingRace.new()
		var ranks := _race_ranks(race)
		fresh[str(ranks)] = true
		eq(ranks[RacingRace.PACMAN], RacingRace.RANK_HARD, "fresh race %d: Pac-Man Hard" % i)
		var others := ranks.slice(2)
		others.sort()
		eq(others, [0, 1, 2, 3, 4, 5], "fresh race %d: the other six get the six lower ranks" % i)
	check(fresh.size() > 1, "twelve fresh races are not all dealt alike (%d deals)" % fresh.size())
	# The machine: every start is a new race with a new deal.
	var s := _machine_3()
	var starts := {}
	for i in 12:
		s["m"].start(Registry.context(2, false))
		var ranks := _race_ranks(s["m"].race)
		starts[str(ranks)] = true
		eq(ranks[RacingRace.PACMAN], RacingRace.RANK_HARD, "machine start %d: Pac-Man Hard" % i)
		var others := ranks.slice(2)
		others.sort()
		eq(others, [0, 1, 2, 3, 4, 5], "machine start %d: unique lower ranks" % i)
	check(starts.size() > 1, "restarting the machine reshuffles the ranks (%d deals)" % starts.size())
	s["m"].free()


func test_racing_ranks_drive() -> void:
	# The rank decides how a car races: with Neon sitting out, the field
	# strings out in rank order behind Pac-Man, whatever the deal.
	var spots := {}
	for seed in RACE_IDLE_SEEDS:
		var run := _race_run("idle", seed)
		var race = run["race"]
		eq(race.outcome, RacingRace.OUTCOME_RIVAL_WON, "seed %d: a race not driven is lost" % seed)
		eq(race.winner, RacingRace.PACMAN, "seed %d: to Pac-Man, the Hard rank" % seed)
		var order: Array = race.standings()
		eq(order[0], RacingRace.PACMAN, "seed %d: Pac-Man first" % seed)
		eq(order[order.size() - 1], RacingRace.PLAYER, "seed %d: Neon, still on the grid, last" % seed)
		var ranks_in_order := []
		for i in order:
			if i != RacingRace.PLAYER:
				ranks_in_order.append(race.cars[i]["rank"])
		eq(ranks_in_order, [6, 5, 4, 3, 2, 1, 0], "seed %d: the field runs in rank order" % seed)
		spots[seed] = order
		for i in range(1, race.cars.size()):
			var car: Dictionary = race.cars[i]
			var top: float = RacingRace.MAX_SPEED * RacingRace.RANKS[car["rank"]]["cap"]
			check(run["max_speed"][i] <= top + 0.5, "seed %d: %s is never faster than its rank" % [seed, car["id"]])
			check(run["max_speed"][i] >= top * 0.97, "seed %d: %s reaches its rank's pace" % [seed, car["id"]])
			check(run["max_move"][i] <= RACE_MAX_MOVE * car["cap"], "seed %d: %s is driven, not moved"
					% [seed, car["id"]])
			var gates: Array = run["gates"][i]
			eq(gates, _race_three_laps_of_gates().slice(0, gates.size()),
					"seed %d: %s crosses every gate in turn" % [seed, car["id"]])
			eq(run["laps"][i].size(), car["lap"], "seed %d: %s's laps are counted one by one" % [seed, car["id"]])
			check(car["lap"] >= 2, "seed %d: %s has two laps or more at the flag" % [seed, car["id"]])
			check(not run["surfaces"][i].has(RacingTrack.SURFACE_OFF), "seed %d: %s stays off the grass"
					% [seed, car["id"]])
			eq(run["lane"][i], 0, "seed %d: %s keeps out of the closed lane" % [seed, car["id"]])
			eq(run["hits"][i], 0, "seed %d: %s steers round the hazards" % [seed, car["id"]])
	# A new deal is a new race: the same cars line up differently at the end.
	check(spots[RACE_IDLE_SEEDS[0]] != spots[RACE_IDLE_SEEDS[1]] or spots[RACE_IDLE_SEEDS[1]] != spots[RACE_IDLE_SEEDS[2]],
			"reshuffled ranks change who runs where")
	# Pac-Man's race does not depend on the deal: Hard is Hard.
	var t0: float = _race_run("idle", RACE_IDLE_SEEDS[0])["race"].time
	for seed in RACE_IDLE_SEEDS:
		roughly(_race_run("idle", seed)["race"].time, t0, "seed %d: Pac-Man's three laps take the same" % seed,
				0.0001)


func test_racing_shortcut_closed() -> void:
	# Nobody drives the designed shortcut - not the AI, not the demo, not a
	# driver at the keys - and nothing keeps a record of shortcuts.
	for kind in ["human", "idle", "demo"]:
		var run := _race_run(kind)
		for i in run["race"].cars.size():
			var car: Dictionary = run["race"].cars[i]
			check(not run["surfaces"][i].has(RacingTrack.SURFACE_SHORTCUT),
					"%s race: %s never drives the dirt lane" % [kind, car["id"]])
			eq(run["lane"][i], 0, "%s race: %s is never found in it" % [kind, car["id"]])
			check(not car.has("shortcut_laps"), "%s race: no shortcut record for %s" % [kind, car["id"]])
			check(not car["ai"].has("shortcut_lap"), "%s race: no shortcut lap for %s's driver" % [kind, car["id"]])
	# The AI ignores even a Stage 5a shortcut order: placed where the old rival
	# turned off for the lane, on its "shortcut lap", it keeps to the road.
	var ends := RacingTrack.shortcut_ends()
	var gates: Array = RacingRace.gates()
	var race = RacingRace.new(false, _race_rng(RACE_SEED))
	var pac: Dictionary = race.cars[RacingRace.PACMAN]
	var d0: float = ends["entry"]["distance"] - 420.0
	pac["pos"] = RacingTrack.point_at(d0)
	pac["heading"] = RacingTrack.heading_at(d0)
	pac["vel"] = pac["heading"] * 300.0
	pac["next_gate"] = RacingTrack.checkpoints().size() - 2
	pac["ai"]["shortcut_lap"] = 1
	pac["seg_hint"] = int(d0 / RacingTrack.step())
	var lane_ticks := 0
	var off_ticks := 0
	var highest := INF
	var ticks := 0
	while pac["next_gate"] <= RacingTrack.checkpoints().size() - 2 and ticks < 900:
		race.step(RACE_DT)
		ticks += 1
		highest = minf(highest, pac["pos"].y)
		if pac["surface"] == RacingTrack.SURFACE_SHORTCUT or _race_in_lane(pac["pos"]):
			lane_ticks += 1
		if not pac["on_road"]:
			off_ticks += 1
	eq(lane_ticks, 0, "told to take the shortcut, the AI stays out of the lane")
	eq(off_ticks, 0, "and on the asphalt round the hump")
	eq(pac["next_gate"], RacingTrack.checkpoints().size() - 1, "through the next checkpoint in turn")
	check((pac["pos"] - gates[3]["pos"]).dot(gates[3]["heading"]) > 0.0, "it is past it")
	check(highest < RacingTrack.CORNERS[5][0].y * RacingTrack.TILE + RacingTrack.ROAD_HALF,
			"having gone the long way, over the top of the hump")
	# The lane is fenced off: Neon cannot drive in either. Straight on at the
	# hump, where the lane goes on and the road turns, the fence stops him.
	var fence = RacingRace.new(false, _race_rng(RACE_SEED))
	var lane_dir: Vector2 = ends["entry"]["heading"]
	var car := _race_place(fence, ends["entry"]["pos"] - lane_dir * 200.0, lane_dir, 320.0)
	var in_lane := 0
	var stop_at := -1
	var stop_pos := Vector2.ZERO
	var after_stop := 0.0
	fence.set_player_input(_race_keys(["throttle"]))
	for i in 150:
		var was: Vector2 = car["pos"]
		fence.step(RACE_DT)
		if car["surface"] == RacingTrack.SURFACE_SHORTCUT or _race_in_lane(car["pos"]):
			in_lane += 1
		if stop_at < 0 and car["pos"] == was and car["vel"] == Vector2.ZERO:
			stop_at = i
			stop_pos = car["pos"]
		elif stop_at >= 0:
			after_stop = maxf(after_stop, car["vel"].length())
	eq(in_lane, 0, "straight on at the hump: never into the lane")
	check(stop_at > 0 and stop_at < 90, "the fence stops the car dead where the lane begins")
	check(car["pos"].distance_to(stop_pos) < 8.0, "pushing on gets it no further")
	check(after_stop < 90.0, "nor back up to speed")
	check(car["on_road"], "it waits on the road side of the fence")
	check(car["pos"].distance_to(ends["entry"]["pos"]) < 260.0, "at the lane's mouth, not beyond")
	# He can back off and drive on round the hump the proper way.
	_race_hold(fence, ["brake"], 60)
	check(_race_speed(car) < 0.0, "backing away from the fence works")
	check(car["pos"].distance_to(ends["entry"]["pos"]) < 260.0, "still at the mouth of the lane")
	# From the grass beside it, the fence holds too.
	var lane := RacingTrack.shortcut()
	var mid_i := lane.size() / 2
	var across := RacingTrack.right_of((lane[mid_i + 1] - lane[mid_i]).normalized())
	var side = RacingRace.new(false, _race_rng(RACE_SEED))
	var outside: Vector2 = lane[mid_i] + across * (RacingTrack.SHORTCUT_WIDTH * 0.5 + 60.0)
	eq(RacingTrack.surface_at(outside), RacingTrack.SURFACE_OFF, "beside the lane is grass")
	var scar := _race_place(side, outside, -across, 150.0)
	var side_in := 0
	side.set_player_input(_race_keys(["throttle"]))
	for i in 120:
		side.step(RACE_DT)
		if scar["surface"] == RacingTrack.SURFACE_SHORTCUT or _race_in_lane(scar["pos"]):
			side_in += 1
	eq(side_in, 0, "across the grass into the lane: the fence holds")
	check(absf(RacingTrack.nearest_on_shortcut(scar["pos"])["offset"]) > RacingTrack.SHORTCUT_WIDTH * 0.5,
			"the car is still outside it")
	eq(scar["lap"], 0, "and nothing was counted for trying")


## The point `look` pixels further along the path `line` than the point of it
## nearest to `pos` (its last point, once that is closer).
func _race_line_ahead(line: PackedVector2Array, pos: Vector2, look: float) -> Vector2:
	var best := INF
	var at := 0
	var t := 0.0
	for i in line.size() - 1:
		var ab := line[i + 1] - line[i]
		var f := clampf((pos - line[i]).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := pos.distance_squared_to(line[i] + ab * f)
		if d < best:
			best = d
			at = i
			t = f
	var p := line[at].lerp(line[at + 1], t)
	var left := look
	for i in range(at + 1, line.size()):
		var seg := p.distance_to(line[i])
		if seg >= left:
			return p + (line[i] - p).normalized() * left
		left -= seg
		p = line[i]
	return line[line.size() - 1]


## What a driver at the keys presses to follow `line` flat out: steer for a
## point 90 px down it, lift where that point is well off the nose, brake
## where it is far off (the AI's own rule of thumb, for any line).
func _race_line_keys(car: Dictionary, line: PackedVector2Array) -> Dictionary:
	var dir: Vector2 = _race_line_ahead(line, car["pos"], 90.0) - car["pos"]
	var across: float = car["heading"].cross(dir)
	var err := absf(car["heading"].angle_to(dir))
	var forward := _race_speed(car)
	return {"throttle": not (err > 0.45 and forward > 40.0), "brake": err > 0.9 and forward > 60.0,
			"left": across < -4.0, "right": across > 4.0}


## Neon's car sent over the hump: 400 px before the dirt lane's entry,
## rolling at 400 px/s, due at the checkpoint after the hump. Driven by
## RACE_SCRIPT (an empty `line`) or along `line` at the keys, for up to
## `ticks` ticks or until through that checkpoint. With `give_up` the driver
## of a line that is held at a fence for a moment backs off for a second,
## swinging the nose round to the road, and drives on by RACE_SCRIPT - a
## player who tried the cut and has to carry on the long way. What happened:
## `ticks` when it was through (-1: not), ticks `off` the road, ticks on the
## hump's closed grass (`gardens`), ticks `held` dead by a fence, the `top`
## (least y) it reached.
func _race_hump_try(line: PackedVector2Array, ticks: int, give_up := false) -> Dictionary:
	var race = RacingRace.new(false, _race_rng(RACE_SEED))
	race.time = RacingRace.START_DELAY   ## not about the wait at the line (see _race_hold)
	var after: int = RacingTrack.checkpoints().size() - 2
	var d0: float = RacingTrack.shortcut_ends()["entry"]["distance"] - 400.0
	var car := _race_place(race, RacingTrack.point_at(d0), RacingTrack.heading_at(d0), 400.0)
	car["next_gate"] = after
	var out := {"ticks": -1, "off": 0, "gardens": 0, "held": 0, "top": car["pos"].y}
	var backing := -1                   ## ticks left backing off (-1: not yet given up)
	for t in ticks:
		var keys := {}
		if line.is_empty() or backing == 0:
			keys = RacingRace.ai_input(car, RACE_SCRIPT)
		elif backing > 0:               ## reversing: the nose swings the other way round
			var road_way := RacingTrack.heading_at(RacingTrack.nearest(car["pos"])["distance"])
			var turn: float = car["heading"].cross(road_way)
			keys = _race_keys(["brake", "left" if turn > 0.0 else "right"])
			backing -= 1
		else:
			keys = _race_line_keys(car, line)
		race.set_player_input(keys)
		var was: Vector2 = car["pos"]
		race.step(RACE_DT)
		out["top"] = minf(out["top"], car["pos"].y)
		if car["pos"] == was and car["vel"] == Vector2.ZERO:
			out["held"] += 1
			if give_up and backing < 0 and out["held"] >= 6:
				backing = 60
		if not car["on_road"]:
			out["off"] += 1
			if _race_in_gardens(car["pos"]):
				out["gardens"] += 1
		if car["next_gate"] != after:
			out["ticks"] = t + 1
			break
	return out


## The inside line: over the grass inside the hump, `gap` px clear of the
## dirt lane's fence on the hump's side of it (`side` 1; -1: the other side),
## from the road before the hump to the road after it.
func _race_lane_side_line(side: float, gap: float) -> PackedVector2Array:
	var ends := RacingTrack.shortcut_ends()
	var lane := RacingTrack.shortcut()
	var line := PackedVector2Array([RacingTrack.point_at(ends["entry"]["distance"] - 400.0)])
	for i in range(0, lane.size(), 2):
		var dir := (lane[mini(i + 1, lane.size() - 1)] - lane[maxi(i - 1, 0)]).normalized()
		line.append(lane[i] + RacingTrack.right_of(dir) * side * (RacingTrack.SHORTCUT_WIDTH * 0.5 + gap))
	line.append(RacingTrack.point_at(ends["exit"]["distance"] + 400.0))
	return line


## Grass lines past the hump, each from the road before it to the road after
## it: {name: line}. Beside the fenced lane - on the hump's side of it, the
## inside line Stage 5b-2's review found quicker than the road, and on the
## other side - at three gaps from its fence; straight across the mouth of
## the hump at six depths south of the bottom straight's middle, from just
## clear of the lane to well beyond the road's curb; straight for the road
## beyond the hump from the lane's entry; and at four spots of the grass
## inside the hump, from its foot to under its top, and on from there.
func _race_hump_cuts() -> Dictionary:
	var ends := RacingTrack.shortcut_ends()
	var start := RacingTrack.point_at(ends["entry"]["distance"] - 400.0)
	var finish := RacingTrack.point_at(ends["exit"]["distance"] + 400.0)
	var cuts := {}
	for side in [1.0, -1.0]:
		for gap in [10.0, 40.0, 70.0]:
			cuts["%s the lane, %d px off its fence" % ["inside" if side > 0.0 else "outside", gap]] = \
					_race_lane_side_line(side, gap)
	var entry: Vector2 = ends["entry"]["pos"]
	var exit: Vector2 = ends["exit"]["pos"]
	for depth in [52.0, 80.0, 96.0, 128.0, 192.0, 320.0]:
		cuts["across the mouth, %d px south" % depth] = PackedVector2Array([start,
				entry + Vector2(64.0, 0.0), Vector2(entry.x, entry.y + depth),
				Vector2(exit.x, exit.y + depth), exit - Vector2(64.0, 0.0), finish])
	cuts["straight for the road beyond the hump"] = PackedVector2Array([start, entry, finish])
	var low: Vector2 = RacingTrack.CORNERS[4][0] * RacingTrack.TILE
	var high: Vector2 = RacingTrack.CORNERS[6][0] * RacingTrack.TILE
	for f in [Vector2(0.75, 0.75), Vector2(0.25, 0.75), Vector2(0.7, 0.35), Vector2(0.3, 0.35)]:
		var spot: Vector2 = high + (low - high) * f
		cuts["for the grass inside the hump at %s" % (spot / RacingTrack.TILE)] = \
				PackedVector2Array([start, entry, spot, finish])
	return cuts


func test_racing_hump_closed() -> void:
	# The hump's gardens are closed, not only its dirt lane: no car gets onto
	# the grass on the outer side of the hump - not inside the hump beside the
	# fenced lane, not across its mouth - so the only way past the hump is
	# its road. (Its fence is painted along the race's own line: see
	# test_racing_closures.)
	var ends := RacingTrack.shortcut_ends()
	var hump_top: float = RacingTrack.CORNERS[5][0].y * RacingTrack.TILE
	# The legal way still works, just as before: on the asphalt over the top
	# of the hump and through the checkpoint after it.
	var road := _race_hump_try(PackedVector2Array(), 900)
	check(road["ticks"] > 0, "the road over the hump leads through the next checkpoint")
	eq(road["ticks"], RACE_HUMP_ROAD_TICKS, "in the very ticks it took before the gardens were closed")
	eq(road["off"], 0, "on the asphalt and curbs all the way")
	eq(road["held"], 0, "never held by a fence")
	check(road["top"] < hump_top + RacingTrack.ROAD_HALF, "over the top of the hump")
	# So does driving it wide: the gardens begin at the outer curb's edge.
	var wide := PackedVector2Array()
	var edge := RacingTrack.offset_loop(-(RacingTrack.ROAD_HALF - 16.0))
	var from := int((ends["entry"]["distance"] - 400.0) / RacingTrack.step())
	var to := int((ends["exit"]["distance"] + 400.0) / RacingTrack.step())
	for i in range(from, to + 1):
		wide.append(edge[i])
	var outer := _race_hump_try(wide, 2 * road["ticks"])
	check(outer["ticks"] > 0, "along the outer edge of the asphalt the hump is open too")
	eq([outer["gardens"], outer["held"]], [0, 0], "nothing in the way there")
	# The cut itself: the inside line runs over the grass inside the hump,
	# north of the fenced lane - all the way between the curbs of the hump's
	# two legs (it leaves and meets the hump's road at either end).
	var low: Vector2 = RacingTrack.CORNERS[4][0] * RacingTrack.TILE
	var high: Vector2 = RacingTrack.CORNERS[6][0] * RacingTrack.TILE
	var curbs := RacingTrack.ROAD_HALF + RacingTrack.CURB_WIDTH
	var across := 0
	var on_grass := 0
	for p in _race_lane_side_line(1.0, 40.0):
		if p.x > high.x + curbs and p.x < low.x - curbs:
			across += 1
			if _race_in_gardens(p) and p.y < low.y:
				on_grass += 1
	check(across > 10 and on_grass == across,
			"between the hump's legs the inside line is on the grass inside the hump (%d of %d)" % [on_grass, across])
	check(_race_in_gardens(low.lerp(high, 0.5)), "the middle of the hump is closed grass")
	# Every grass line past the hump, driven at the keys, ends at the barrier:
	# never onto the closed grass, never past the hump sooner than the road.
	var cuts := _race_hump_cuts()
	for name in cuts:
		var cut := _race_hump_try(cuts[name], road["ticks"])
		eq(cut["gardens"], 0, "%s: never onto the hump's closed grass" % name)
		eq(cut["ticks"], -1, "%s: not past the hump before the road would be" % name)
		check(cut["held"] > 0, "%s: held at the barrier" % name)
	# A player who tries the cut, is stopped and carries on: he still has to
	# drive the hump's road, and is through well after a player who drove it
	# from the start - the attempt only ever costs time.
	for name in ["inside the lane, 40 px off its fence", "straight for the road beyond the hump"]:
		var tried := _race_hump_try(cuts[name], 4 * road["ticks"], true)
		eq(tried["gardens"], 0, "%s, then the road: never onto the closed grass" % name)
		check(tried["ticks"] > road["ticks"], "%s, then the road: through, later than by the road (%d > %d)"
				% [name, tried["ticks"], road["ticks"]])
		check(tried["top"] < hump_top + RacingTrack.ROAD_HALF, "%s, then the road: over the top of the hump" % name)
	# Nor can an AI car get in. Each car of the field, flung from the hump's
	# outer curb straight at the gardens - faster than steering can turn it
	# away - is stopped dead at the curb's edge, wherever round the hump.
	var hump: float = ends["exit"]["distance"] - ends["entry"]["distance"]
	for i in range(1, RacingRace.RACERS):
		var race = RacingRace.new(false, _race_rng(RACE_SEED))
		var car: Dictionary = race.cars[i]
		var d: float = ends["entry"]["distance"] + hump * (i - 0.5) / (RacingRace.RACERS - 1)
		var out := -RacingTrack.right_of(RacingTrack.heading_at(d))
		car["pos"] = RacingTrack.point_at(d) + out * (RacingTrack.ROAD_HALF + RacingTrack.CURB_WIDTH - 4.0)
		car["heading"] = out
		car["vel"] = out * 330.0
		car["seg_hint"] = int(d / RacingTrack.step())
		var inside := 0
		for t in 40:
			race.step(RACE_DT)
			if _race_in_gardens(car["pos"]):
				inside += 1
		eq(inside, 0, "%s flung at the gardens %d px round the hump: kept out"
				% [car["id"], d - ends["entry"]["distance"]])
		check(RacingTrack.surface_at(car["pos"]) in [RacingTrack.SURFACE_ROAD, RacingTrack.SURFACE_CURB],
				"%s: still on the road side of the barrier" % car["id"])
	# And in every whole race run here no car - the script at the keys, the
	# demo driver, any AI car of any deal - is ever found in the gardens.
	var runs := [_race_run("human"), _race_run("demo")]
	for seed in RACE_IDLE_SEEDS:
		runs.append(_race_run("idle", seed))
	for run in runs:
		for i in run["race"].cars.size():
			eq(run["gardens"][i], 0, "whole race: %s never in the hump's gardens" % run["race"].cars[i]["id"])


## Puts every car of `race` in `indices` one hop short of the flag.
func _race_all_at_the_flag(race, indices: Array) -> void:
	for i in indices:
		_race_at_the_flag(race.cars[i])


func test_racing_first_finisher() -> void:
	eq(RacingRace.new(false, _race_rng(RACE_SEED)).winner, -1, "no winner before anyone finishes")
	# Any one of the seven AI cars over the line first: the race is over, Neon lost.
	for i in range(1, RacingRace.RACERS):
		var race = RacingRace.new(false, _race_rng(RACE_SEED))
		var who: String = race.cars[i]["id"]
		_race_at_the_flag(race.cars[i])
		_race_hold(race, [], 1)
		eq(race.outcome, RacingRace.OUTCOME_RIVAL_WON, "%s's third lap first: Neon has lost" % who)
		eq(race.winner, i, "and %s is the winner" % who)
		eq(race.place(i), 1, "%s is first on the strip" % who)
		var t: float = race.time
		var where := []
		for car in race.cars:
			where.append(car["pos"])
		# After the flag nothing counts: not Neon's third lap, not anyone else's.
		_race_at_the_flag(race.cars[RacingRace.PLAYER])
		_race_hold(race, ["throttle"], 30)
		eq(race.cars[RacingRace.PLAYER]["lap"], RacingRace.LAPS - 1, "too late for Neon after %s" % who)
		for j in range(1, race.cars.size()):
			if j != i:
				for g in RacingRace.gates():
					_race_hop(race, race.cars[j], g)
				eq(race.cars[j]["lap"], 0, "after %s's flag car %d gets no lap" % [who, j])
				eq(race.cars[j]["pos"], where[j], "after %s's flag car %d moves no more" % [who, j])
		eq(race.time, t, "the clock stopped with %s's flag" % who)
		eq([race.outcome, race.winner], [RacingRace.OUTCOME_RIVAL_WON, i], "the result stands (%s)" % who)
	# Neon first: won.
	var won = RacingRace.new(false, _race_rng(RACE_SEED))
	_race_at_the_flag(won.cars[RacingRace.PLAYER])
	_race_hold(won, ["throttle"], 1)
	eq([won.outcome, won.winner], [RacingRace.OUTCOME_PLAYER_WON, RacingRace.PLAYER], "Neon first: won")
	_race_all_at_the_flag(won, range(1, RacingRace.RACERS))
	_race_hold(won, [], 5)
	eq([won.outcome, won.winner], [RacingRace.OUTCOME_PLAYER_WON, RacingRace.PLAYER],
			"the whole field after him changes nothing")
	# Neon and AI cars in the same tick: a dead heat goes to Neon, as before.
	var heat = RacingRace.new(false, _race_rng(RACE_SEED))
	_race_all_at_the_flag(heat, range(RacingRace.RACERS))
	_race_hold(heat, ["throttle"], 1)
	eq([heat.outcome, heat.winner], [RacingRace.OUTCOME_PLAYER_WON, RacingRace.PLAYER],
			"all eight over the line in one tick: one result, Neon's win")
	# Two AI cars in the same tick: one winner, the first in car order.
	var two = RacingRace.new(false, _race_rng(RACE_SEED))
	_race_all_at_the_flag(two, [6, 3])
	_race_hold(two, [], 1)
	eq([two.outcome, two.winner], [RacingRace.OUTCOME_RIVAL_WON, 3], "two AI cars at once: one winner")
	# Two laps are not three, for any car.
	var short = RacingRace.new(false, _race_rng(RACE_SEED))
	_race_all_at_the_flag(short, range(RacingRace.RACERS))
	for car in short.cars:
		car["lap"] = RacingRace.LAPS - 2
	_race_hold(short, ["throttle"], 1)
	eq([short.outcome, short.winner], [RacingRace.OUTCOME_PLAYING, -1], "second laps all round: racing on")


func test_racing_standings() -> void:
	# On the grid the order is the grid's: Neon on pole, then slot by slot.
	var grid = RacingRace.new(false, _race_rng(RACE_SEED))
	eq(grid.standings(), [0, 1, 2, 3, 4, 5, 6, 7], "standing on the grid, the grid order")
	# Racing: every car has its own place, one to eight, by who is further round.
	var race = RacingRace.new(true, _race_rng(RACE_SEED))
	var ticks := 0
	for at in [1, 300, 900, 2400, 4200]:
		while ticks < at:
			race.step(RACE_DT)
			ticks += 1
		var order: Array = race.standings()
		var sorted := order.duplicate()
		sorted.sort()
		eq(sorted, [0, 1, 2, 3, 4, 5, 6, 7], "tick %d: every car stands somewhere, once" % at)
		for k in order.size():
			eq(race.place(order[k]), k + 1, "tick %d: car %d is %d." % [at, order[k], k + 1])
			if k > 0:
				check(race.progress(race.cars[order[k - 1]]) >= race.progress(race.cars[order[k]]),
						"tick %d: place %d is no further round than place %d" % [at, k + 1, k])
		var info: Dictionary = race.hud_info()
		eq([info["place"], info["racers"]], [race.place(), 8], "tick %d: the strip shows Neon's place of 8" % at)
		eq(RacingArt.hud_place(info), "POS %d/8" % race.place(), "tick %d: as the art writes it" % at)
		var cars: Array = race.art_cars()
		eq(cars.size(), 8, "tick %d: eight marks on the track map" % at)
		for i in cars.size():
			check(is_same(cars[i], race.cars[i]), "tick %d: the map's car %d is the race's" % [at, i])


func test_racing_head_start() -> void:
	# Pac-Man jumps the start: he drives at once, the rest of the field - Neon
	# included, keys held or not - waits START_DELAY seconds on its grid slot.
	eq(RacingRace.START_DELAY, 3.0, "a three second head start")
	var slots: Array = RacingRace.grid_slots()
	var race = RacingRace.new(false, _race_rng(RACE_SEED))
	race.set_player_input(_race_keys(["throttle"]))
	for i in roundi(2.9 / RACE_DT):
		race.step(RACE_DT)
	for i in race.cars.size():
		var car: Dictionary = race.cars[i]
		if i == RacingRace.PACMAN:
			check(car["pos"].distance_to(slots[i]["pos"]) > 100.0, "at 2.9 s Pac-Man is well away")
		else:
			eq(car["pos"], slots[i]["pos"], "at 2.9 s %s is still on its grid slot" % car["id"])
			eq(_race_speed(car), 0.0, "at 2.9 s %s stands still" % car["id"])
			eq(car["heading"], slots[i]["heading"], "at 2.9 s %s has not steered" % car["id"])
	while race.time < 3.5:
		race.step(RACE_DT)
	check(race.cars[RacingRace.PLAYER]["pos"] != slots[RacingRace.PLAYER]["pos"],
			"by 3.5 s Neon's car is away, throttle held")
	# The demo driver waits too.
	var demo = RacingRace.new(true, _race_rng(RACE_SEED))
	for i in roundi(2.9 / RACE_DT):
		demo.step(RACE_DT)
	eq(demo.cars[RacingRace.PLAYER]["pos"], slots[RacingRace.PLAYER]["pos"], "the demo's Neon waits as well")
	# What the HUD is told.
	var phase = RacingRace.new(false, _race_rng(RACE_SEED))
	eq(phase.start_phase()["countdown"], 3, "at 0.0 s the countdown shows 3")
	phase.time = 2.5
	eq(phase.start_phase()["countdown"], 1, "at 2.5 s it shows 1")
	phase.time = 3.2
	eq(phase.start_phase(), {"countdown": 0, "go": true, "cheat": true}, "at 3.2 s: GO!, and the cheat called out")
	phase.time = 5.5
	eq([phase.start_phase()["go"], phase.start_phase()["cheat"]], [false, false], "at 5.5 s both are gone")
	# No extra speed for the cheater: Pac-Man drives at the Hard rank's pace.
	eq(RacingRace.RANKS[RacingRace.RANK_HARD]["cap"], 0.92, "Hard's cap is 0.92")
	eq(race.cars[RacingRace.PACMAN]["cap"], RacingRace.RANKS[RacingRace.RANK_HARD]["cap"], "and so is Pac-Man's")
	# Pac-Man's laps count only through the gates in order (see test_racing_gate_rules).
	var gates: Array = RacingRace.gates()
	var finish: Dictionary = gates[gates.size() - 1]
	var hops = RacingRace.new(false, _race_rng(RACE_SEED))
	var pac: Dictionary = hops.cars[RacingRace.PACMAN]
	_race_hop(hops, pac, finish)
	eq([pac["lap"], pac["next_gate"]], [0, 0], "Pac-Man: the line without the checkpoints is no lap")
	for i in range(1, gates.size() - 1):
		_race_hop(hops, pac, gates[i])
	eq([pac["lap"], pac["next_gate"]], [0, 0], "Pac-Man: checkpoints out of turn count for nothing")
	_race_hop(hops, pac, gates[0], false)
	eq(pac["next_gate"], 0, "Pac-Man: a gate crossed backwards counts for nothing")
	_race_hop(hops, pac, gates[0])
	_race_hop(hops, pac, gates[2])
	_race_hop(hops, pac, finish)
	eq([pac["lap"], pac["next_gate"]], [0, 1], "Pac-Man: a skipped checkpoint, no lap")
	for i in range(1, gates.size() - 1):
		_race_hop(hops, pac, gates[i])
	_race_hop(hops, pac, finish)
	eq([pac["lap"], pac["next_gate"]], [1, 0], "Pac-Man: every gate in order, then the line: one lap")
	# Whole races: the demo is still Neon's; nobody at the keys, Pac-Man's.
	eq(_race_run("demo")["race"].outcome, RacingRace.OUTCOME_PLAYER_WON, "the demo still ends won")
	eq(_race_run("idle")["race"].winner, RacingRace.PACMAN, "a race not driven goes to Pac-Man")


func test_racing_player_unchanged() -> void:
	# Stage 5b-2 changed the field, not the driving: the same keys drive Neon's
	# car exactly as in Stage 5a's two-car race, whatever ranks are dealt.
	for seed in [RACE_SEED, 77]:
		var race = RacingRace.new(false, _race_rng(seed))
		var ticks := 0
		var waited := 0                 ## ticks spent behind Pac-Man's head start
		while race.outcome == RacingRace.OUTCOME_PLAYING and ticks < 12000:
			if race.time < RacingRace.START_DELAY:
				waited += 1
			race.set_player_input(RacingRace.ai_input(race.cars[RacingRace.PLAYER], RACE_SCRIPT))
			race.step(RACE_DT)
			ticks += 1
		eq(waited, roundi(RacingRace.START_DELAY / RACE_DT) + 1, "seed %d: Neon waits out the head start" % seed)
		eq(ticks - waited, RACE_HUMAN_TICKS, "seed %d: then the race at the keys takes Stage 5a's ticks" % seed)
		eq(race.outcome, RacingRace.OUTCOME_PLAYER_WON, "seed %d: and is won" % seed)
		check(race.cars[RacingRace.PLAYER]["pos"].distance_to(RACE_HUMAN_END) < 0.001,
				"seed %d: Neon stops on Stage 5a's spot" % seed)
	var demo := _race_run("demo")
	eq(demo["ticks"], roundi(RacingRace.START_DELAY / RACE_DT) + 1 + RACE_HUMAN_TICKS,
			"the demo, at full pace, drives Stage 5a's race after the wait")
	check(demo["race"].cars[RacingRace.PLAYER]["pos"].distance_to(RACE_HUMAN_END) < 0.001,
			"to Stage 5a's spot")
	eq(demo["race"].winner, RacingRace.PLAYER, "and wins it")
	eq(RacingRace.MAX_SPEED, 430.0, "top speed unchanged")
	eq([RacingRace.ACCEL, RacingRace.BRAKE, RacingRace.REVERSE_MAX, RacingRace.COAST],
			[265.0, 540.0, 150.0, 115.0], "throttle, brakes, reverse and coasting unchanged")
	eq([RacingRace.STEER_RATE, RacingRace.STEER_FULL, RacingRace.GRIP_RATE],
			[2.3, 170.0, 9.0], "steering and grip unchanged")


# ------------------------------------------- machine 3: race-day visuals

var _racing_art = null              ## one RacingArt for the art tests, painted once


func _race_art():
	if _racing_art == null:
		_racing_art = RacingArt.new()
	return _racing_art


## The colour of the ground picture under a world point, as one number.
func _race_ground_at(world: Vector2) -> int:
	var g: Image = _race_art().images["ground"]
	var px := Vector2i((world / RacingArt.PX).floor())
	if px.x < 0 or px.y < 0 or px.x >= g.get_width() or px.y >= g.get_height():
		return -1
	return g.get_pixelv(px).to_rgba32()


## The colours as the art stores them: {code: true}.
func _race_codes(colours: Array) -> Dictionary:
	var out := {}
	for c in colours:
		out[RacingArt._code(c)] = true
	return out


## The same, each colour also as it looks in a prop's shadow (the art's
## SHADOW blended over it, as the ground's posts and signs throw it).
func _race_shaded_codes(colours: Array) -> Dictionary:
	var out := _race_codes(colours)
	var shade := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	shade.set_pixel(0, 0, RacingArt.SHADOW)
	for c in colours:
		var probe := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
		probe.set_pixel(0, 0, c)
		probe.blend_rect(shade, Rect2i(0, 0, 1, 1), Vector2i.ZERO)
		out[probe.get_pixel(0, 0).to_rgba32()] = true
	return out


## How far apart two colours are (straight-line RGB distance, 0 to ~1.7).
func _race_colour_gap(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


## The race's own word on whether `pos` is closed ground - the hump's gardens
## or the fenced dirt lane beyond the curbs - from the very lookups its
## barrier uses (racing_race.gd: _in_gardens, _fenced).
func _race_closed(pos: Vector2) -> bool:
	RacingRace.gates()                  # the race's track data, measured
	var hint := int(RacingTrack.nearest(pos)["distance"] / RacingTrack.step())
	var near: Dictionary = RacingRace._nearest_hinted(pos, hint)
	return RacingRace._in_gardens(pos, near) or RacingRace._fenced(pos, near)


func test_racing_car_looks() -> void:
	# One look per car of the field: Neon's, Pac-Man's and one per plug car.
	eq(RacingArt.CAR_VARIANTS.size(), RacingRace.RACERS, "the art paints eight looks, one per car")
	var owner := {}
	for who in RacingRace.ROSTER:
		check(RacingArt.CAR_VARIANTS.has(who["variant"]), "%s's look is one the art paints" % who["id"])
		check(not owner.has(who["variant"]), "%s's look is nobody else's" % who["id"])
		owner[who["variant"]] = who["id"]
	eq(owner.size(), RacingRace.RACERS, "eight cars, eight looks")
	eq(owner["neon"], "neon", "Neon drives the Neon car")
	eq(owner["pacman"], "pacman", "only Pac-Man drives the Pac-Man car")
	eq(RacingRace.ROSTER[RacingRace.PACMAN]["variant"], "pacman", "and that is his")
	for i in range(2, RacingRace.RACERS):
		var v: String = RacingRace.ROSTER[i]["variant"]
		check(v.begins_with("plug_") and RacingArt.CAR_TONES.has(v), "%s is a plug car (%s)"
				% [RacingRace.ROSTER[i]["id"], v])
	# Every race hands each car its roster look; the machine paints it so.
	var race = RacingRace.new(false, _race_rng(RACE_SEED))
	for i in race.cars.size():
		eq(race.cars[i]["variant"], RacingRace.ROSTER[i]["variant"], "car %d wears its roster look" % i)
	var s := _machine_3()
	s["m"].start(Registry.context(2, false))
	var painted := {}
	for car in s["m"].drawn_cars():
		painted[car["variant"]] = true
	eq(painted.size(), RacingRace.RACERS, "the machine paints eight different cars")
	s["m"].free()
	# Each look has a colour of its own, well apart from every other: Neon's
	# cyan, Pac-Man's yellow (machine 2's, unchanged), and no plug in either.
	eq(RacingArt.car_colour("neon"), RacingArt.NEON_SOLID, "Neon's colour is his cyan")
	eq(RacingArt.car_colour("pacman"), PlatformArt.PAC[0], "Pac-Man's colour is his yellow")
	eq(PlatformArt.PAC, [Color("ffd21a"), Color("fff08a"), Color("d9950a")], "Pac-Man's own yellow is untouched")
	for a in RacingArt.CAR_VARIANTS.size():
		for b in a:
			var va: String = RacingArt.CAR_VARIANTS[a]
			var vb: String = RacingArt.CAR_VARIANTS[b]
			check(_race_colour_gap(RacingArt.car_colour(va), RacingArt.car_colour(vb)) > 0.22,
					"%s and %s are told apart by colour" % [va, vb])
	for v in RacingArt.CAR_TONES:
		for tone in RacingArt.CAR_TONES[v]:
			check(_race_colour_gap(tone, RacingArt.NEON_SOLID) > 0.35, "%s wears no cyan" % v)
			check(_race_colour_gap(tone, PlatformArt.PAC[0]) > 0.35, "%s wears no yellow" % v)
	# The pictures, at eight headings and both frames: Pac-Man's car is the only
	# one in his yellow, Neon's the only one in his cyan, each plug in its own.
	var art = _race_art()
	var pac := _race_codes(PlatformArt.PAC)
	var cyan := _race_codes(RacingArt.NEON)
	cyan[RacingArt._code(RacingArt.NEON_SOLID)] = true
	for v in RacingArt.CAR_VARIANTS:
		var yellow_px := 0
		var cyan_px := 0
		var own_px := 0
		var frames := []
		for turn in range(0, RacingArt.CAR_HEADINGS, 4):
			var a := TAU * turn / RacingArt.CAR_HEADINGS
			for frame in 2:
				var img: Image = art.images[art.car_key(v, Vector2(cos(a), sin(a)), frame / RacingArt.CAR_FPS)]
				var mouth := 0
				for y in img.get_height():
					for x in img.get_width():
						var code := img.get_pixel(x, y).to_rgba32()
						yellow_px += 1 if pac.has(code) else 0
						cyan_px += 1 if cyan.has(code) else 0
						if RacingArt.CAR_TONES.has(v) and code == RacingArt._code(RacingArt.CAR_TONES[v][0]):
							own_px += 1
						mouth += 1 if code == RacingArt._code(RacingArt.OUT) else 0
				if turn == 0:
					frames.append(mouth)
		if v == "pacman":
			check(yellow_px > 8 * 2 * 100, "Pac-Man's car is his yellow disc (%d px)" % yellow_px)
			check(frames[0] > frames[1], "his mouth chomps: wide open, then nearly shut")
		else:
			eq(yellow_px, 0, "%s wears none of Pac-Man's yellow" % v)
		if v == "neon":
			check(cyan_px > 8 * 2 * 40, "Neon's car carries his cyan (%d px)" % cyan_px)
		else:
			eq(cyan_px, 0, "%s wears none of Neon's cyan" % v)
		if RacingArt.CAR_TONES.has(v):
			check(own_px > 8 * 2 * 10, "%s is painted in its own colour (%d px)" % [v, own_px])
	# Pac-Man is never upside down: his eye stays on the side facing up the
	# screen whichever way his car points, as machine 1 keeps him.
	for turn in RacingArt.CAR_HEADINGS:
		var a := TAU * turn / RacingArt.CAR_HEADINGS
		var ahead := Vector2(cos(a), sin(a))
		var eye: Vector2 = RacingTrack.right_of(ahead) * RacingArt.pacman_eye_side(ahead)
		check(eye.y <= 0.0001, "heading %d: Pac-Man's eye is on his upper side" % turn)


func test_racing_grid_art() -> void:
	# The grid is painted for all eight cars: a box per slot of the race's
	# grid, each numbered beside it, the number on the asphalt, clear of the car.
	var slots: Array = RacingRace.grid_slots()
	eq(RacingArt.GRID_DIGITS.size(), RacingRace.RACERS, "a number for every grid slot")
	var paint := RacingArt._code(RacingArt.PAINT)
	var glyphs := {}
	for k in slots.size():
		var slot: Dictionary = slots[k]
		var nose: Vector2 = slot["pos"] + slot["heading"] * 15.0 * RacingArt.PX
		var boxed := false
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				boxed = boxed or _race_ground_at(nose + Vector2(dx, dy)) == paint
		check(boxed, "slot %d has its box painted in front of the car" % (k + 1))
		var glyph: Array = RacingArt.GRID_DIGITS[k]
		glyphs[str(glyph)] = true
		var rect: Rect2i = RacingArt.grid_number_rect(k)
		var right := 0
		var cells := 0
		var on_road := true
		for row in 5:
			for col in 3:
				var at := Vector2(rect.position + Vector2i(col, row) * RacingArt.DIGIT_CELL) * RacingArt.PX \
						+ Vector2(RacingArt.PX, RacingArt.PX) * 0.5
				var lit := _race_ground_at(at) == paint
				cells += 1
				right += 1 if lit == (String(glyph[row])[col] == "#") else 0
		for corner in [rect.position, rect.end - Vector2i.ONE, Vector2i(rect.position.x, rect.end.y - 1),
				Vector2i(rect.end.x - 1, rect.position.y)]:
			on_road = on_road and absf(RacingTrack.nearest(Vector2(corner) * RacingArt.PX)["offset"]) \
					< RacingTrack.ROAD_HALF
		eq(right, cells, "box %d is numbered %d, every cell of the figure in place" % [k + 1, k + 1])
		check(on_road, "the number %d is painted on the asphalt" % (k + 1))
		var middle := (Vector2(rect.position) + Vector2(rect.size) * 0.5) * RacingArt.PX
		check(middle.distance_to(slot["pos"]) > 26.0, "the number %d stands clear of its car" % (k + 1))
		var side: float = (middle - slot["pos"]).dot(RacingTrack.right_of(slot["heading"]))
		check(signf(side) == signf((slot["pos"] - RacingTrack.nearest(slot["pos"])["point"]).dot(
				RacingTrack.right_of(slot["heading"]))), "the number %d is beside its box, away from the middle" % (k + 1))
	eq(glyphs.size(), RacingRace.RACERS, "eight different figures")
	# The numbers are the race's: on the grid, box N holds the car the board
	# shows in place N, wearing its own look.
	var race = RacingRace.new(false, _race_rng(RACE_SEED))
	var board: Array = race.board()
	for k in board.size():
		eq(board[k]["index"], k, "box %d holds the board's number %d" % [k + 1, k + 1])
		eq(race.cars[k]["pos"], slots[k]["pos"], "car %d stands in box %d" % [k, k + 1])
		eq(board[k]["variant"], RacingRace.ROSTER[k]["variant"], "box %d's car wears its own look" % (k + 1))


func test_racing_board() -> void:
	# The standings board: every car, its place and an AI car's rank, in the
	# race's own order, Neon's row lit and marked YOU.
	var race = RacingRace.new(true, _race_rng(RACE_SEED))
	var ticks := 0
	var neon_rows := {}
	var panel := RacingArt.board_rect()
	var map := RacingArt.minimap_rect()
	var covered := 0
	while race.outcome == RacingRace.OUTCOME_PLAYING and ticks < 12000:
		race.step(RACE_DT)
		ticks += 1
		# Neon's car is never under the board or the track map.
		var neon: Dictionary = race.cars[RacingRace.PLAYER]
		var cam := RacingArt.camera_for(neon["pos"] + neon["heading"] * Machine3.LOOK_AHEAD)
		var car := Rect2(neon["pos"] - cam - Vector2(26, 26), Vector2(52, 52))
		if car.intersects(panel) or car.intersects(map):
			covered += 1
		if ticks % 400 != 1 and race.outcome == RacingRace.OUTCOME_PLAYING:
			continue
		var board: Array = race.board()
		var order: Array = race.standings()
		eq(board.size(), RacingRace.RACERS, "tick %d: a row for each of the eight cars" % ticks)
		for k in board.size():
			var row: Dictionary = board[k]
			var c: Dictionary = race.cars[row["index"]]
			eq(row["place"], k + 1, "tick %d: row %d is place %d" % [ticks, k + 1, k + 1])
			eq(row["index"], order[k], "tick %d: in the race's order" % ticks)
			eq([row["id"], row["name"], row["variant"]], [c["id"], c["name"], c["variant"]],
					"tick %d: row %d names its car" % [ticks, k + 1])
			eq(row["player"], row["index"] == RacingRace.PLAYER, "tick %d: only Neon's row is the player's" % ticks)
			eq(row["rank"], "" if row["player"] else RacingRace.RANKS[c["rank"]]["name"],
					"tick %d: %s shows its rank" % [ticks, c["id"]])
		eq(board[race.place() - 1]["index"], RacingRace.PLAYER, "tick %d: Neon's row is the strip's place" % ticks)
		neon_rows[race.place()] = true
		# What the art writes of it.
		var lines: Array = RacingArt.board_lines(board)
		eq(lines.size(), RacingRace.RACERS, "tick %d: eight lines on the board" % ticks)
		for k in lines.size():
			var line: Dictionary = lines[k]
			var row: Dictionary = board[k]
			eq([line["place"], line["name"]], [str(k + 1), row["name"]], "tick %d: line %d reads its place and name"
					% [ticks, k + 1])
			eq(line["tag"], RacingArt.BOARD_YOU if row["player"] else row["rank"],
					"tick %d: line %d's tag is its rank (YOU for Neon)" % [ticks, k + 1])
			eq(line["colour"] == RacingArt.NEON_SOLID, row["player"], "tick %d: only Neon's line is cyan" % ticks)
			eq(line["variant"], row["variant"], "tick %d: line %d's chip is its car's colour" % [ticks, k + 1])
			check(panel.encloses(line["rect"]), "tick %d: line %d is on the board" % [ticks, k + 1])
			if k > 0:
				eq(line["rect"].position.y, lines[k - 1]["rect"].end.y, "tick %d: line %d under line %d" % [ticks, k + 1, k])
	eq(race.outcome, RacingRace.OUTCOME_PLAYER_WON, "the demo race is run to its end")
	eq(covered, 0, "Neon's car is never under the board or the track map")
	check(neon_rows.has(1), "Neon's row is seen on top of the board")
	var idle = _race_run("idle")["race"]
	var last: Array = idle.board()
	eq(last[0]["index"], RacingRace.PACMAN, "in a race Neon sits out, Pac-Man heads the board")
	eq(last[RacingRace.RACERS - 1]["index"], RacingRace.PLAYER, "and Neon's row is at the foot")
	eq(last[0]["rank"], "HARD", "showing his rank, HARD")
	# The panel: on the screen under the strip, clear of the track map, no
	# bigger than it, and every name and rank fits its column at the board's size.
	check(Rect2(Vector2.ZERO, RacingArt.SCREEN).encloses(panel), "the board is on the screen")
	check(panel.position.y >= RacingArt.HUD_HEIGHT, "under the strip")
	check(not panel.intersects(map), "clear of the track map")
	check(panel.get_area() <= map.get_area(), "and no bigger than it")
	var font := UiFont.load_font()
	var sample: Dictionary = RacingArt.board_lines(race.board())[0]
	var row_rect: Rect2 = sample["rect"]
	var tag_room: float = row_rect.size.x - 6.0
	var widest_tag := font.get_string_size(RacingArt.BOARD_YOU, HORIZONTAL_ALIGNMENT_LEFT, -1, RacingArt.BOARD_TEXT).x
	for r in RacingRace.RANKS:
		widest_tag = maxf(widest_tag, font.get_string_size(r["name"], HORIZONTAL_ALIGNMENT_LEFT, -1,
				RacingArt.BOARD_TEXT).x)
	for who in RacingRace.ROSTER:
		var name_end: float = sample["name_x"] + font.get_string_size(who["name"], HORIZONTAL_ALIGNMENT_LEFT, -1,
				RacingArt.BOARD_TEXT).x
		check(name_end + 6.0 <= row_rect.position.x + tag_room - widest_tag,
				"%s's name never runs into the rank column" % who["id"])
	check(sample["place_x"] + font.get_string_size("8", HORIZONTAL_ALIGNMENT_LEFT, -1, RacingArt.BOARD_TEXT).x
			< sample["chip"].x - 6.0, "the place never runs into the chip")


func test_racing_closures() -> void:
	# The ground the race closed is fenced where the race stops cars: along
	# the closure line the race's own barrier changes from open to closed,
	# and the fence is painted right behind it - no gap anywhere.
	var line: PackedVector2Array = RacingArt.closure_line()
	var ends := RacingTrack.shortcut_ends()
	RacingRace.gates()
	eq([ends["entry"]["distance"], ends["exit"]["distance"]], [RacingRace._hump_from, RacingRace._hump_to],
			"the closure starts and ends where the race's hump does")
	# The fence's boards and posts, the barricades' stripes and their posts -
	# in the light or in the shadow a post or a sign throws over them.
	var fence := _race_shaded_codes([RacingArt.OUT, RacingArt.FENCE[0], RacingArt.FENCE[1], RacingArt.FENCE[2],
			RacingArt.CURB_RED, RacingArt.CURB_CREAM, Color("ff8a8f")])
	var dense: PackedVector2Array = RacingArt._dense(line, 8.0)
	var along := 0
	var sides := 0
	var fenced := 0
	var bottom := false
	for i in range(1, dense.size()):
		var mid := (dense[i - 1] + dense[i]) * 0.5
		if mid.y >= RacingTrack.WORLD_SIZE.y - 2.0:
			bottom = true
			continue
		along += 1
		var left := -RacingTrack.right_of((dense[i] - dense[i - 1]).normalized())
		if _race_closed(mid + left * 3.0) and not _race_closed(mid - left * 3.0):
			sides += 1
		else:
			printerr("    closure line off the barrier at %s" % mid)
		var hits := 0
		for depth in [1.0, 3.0, 5.0, 7.0, 9.0]:
			hits += 1 if fence.has(_race_ground_at(mid + left * depth)) else 0
		if hits >= 4:
			fenced += 1
		else:
			printerr("    no fence behind the line at %s (%d/5)" % [mid, hits])
	check(along > 300, "the closure line is checked all round (%d points)" % along)
	eq(sides, along, "all along the line the race's ground is closed just inside, open just outside")
	eq(fenced, along, "and the fence stands right behind it everywhere: no gap")
	check(bottom, "the fence runs on to the bottom edge of the world")
	check(dense[0].y >= RacingTrack.WORLD_SIZE.y and dense[dense.size() - 1].y >= RacingTrack.WORLD_SIZE.y,
			"both its runs end beyond the world's edge")
	# And the line is the whole barrier: sweeping the hump and its
	# surroundings, wherever the race turns open ground into closed between two
	# neighbouring spots, the step between them crosses the closure line - so
	# (with the above) it crosses the fence. Nothing closed is left unfenced.
	var closed := {}
	for y in range(1520, int(RacingTrack.WORLD_SIZE.y), 24):
		for x in range(936, 2424, 24):
			closed[Vector2i(x, y)] = _race_closed(Vector2(x, y))
	var unfenced := 0
	var crossings := 0
	for key in closed:
		for step in [Vector2i(24, 0), Vector2i(0, 24)]:
			var other: Vector2i = key + step
			if not closed.has(other) or closed[other] == closed[key]:
				continue
			crossings += 1
			var cut := false
			for i in range(1, line.size()):
				cut = cut or RacingRace._segments_cross(Vector2(key), Vector2(other), line[i - 1], line[i])
			if not cut:
				unfenced += 1
				printerr("    open/closed boundary off the closure line between %s and %s" % [key, other])
	check(crossings > 100, "the barrier is crossed many times in the sweep (%d)" % crossings)
	eq(unfenced, 0, "every step from open ground into closed crosses the closure line")
	# The road and its curbs stay open and look it: over the whole hump, both
	# lane mouths included, the outer curb is unbroken curb and the asphalt
	# asphalt - the fence never reaches onto either.
	var curb := _race_codes([RacingArt.CURB_RED, RacingArt.CURB_CREAM])
	var asphalt := _race_codes(RacingArt.ASPHALT + [RacingArt.ROAD_LINE])
	var on_curb := RacingTrack.offset_loop(-(RacingTrack.ROAD_HALF + RacingTrack.CURB_WIDTH * 0.5))
	var on_road := RacingTrack.offset_loop(-(RacingTrack.ROAD_HALF - 12.0))
	var curb_ok := 0
	var road_ok := 0
	var count := 0
	for i in on_curb.size():
		var d := i * RacingTrack.step()
		if d <= ends["entry"]["distance"] or d >= ends["exit"]["distance"]:
			continue
		count += 1
		curb_ok += 1 if curb.has(_race_ground_at(on_curb[i])) else 0
		road_ok += 1 if asphalt.has(_race_ground_at(on_road[i])) else 0
		check(not _race_closed(on_curb[i]), "the curb at %d is open ground" % d)
	check(count > 100, "the hump's curb is checked all along (%d)" % count)
	eq(curb_ok, count, "the hump's outer curb is painted unbroken, across both lane mouths")
	eq(road_ok, count, "and its asphalt is asphalt")
	# At each mouth of the closed lane: a red and white barricade across it,
	# a no-entry sign behind it, and a car driven straight at it stops right
	# at the barricade's face.
	var mouths: Dictionary = RacingArt.lane_mouths()
	for end in ["entry", "exit"]:
		var mouth: Dictionary = mouths[end]
		roughly(absf(RacingTrack.nearest(mouth["pos"])["offset"]),
				RacingArt.CLOSED_EDGE + RacingArt.GARDEN_FENCE * 0.5, "the %s mouth is on the fence" % end, 0.5)
		check(absf(RacingTrack.nearest_on_shortcut(mouth["pos"])["offset"]) < 1.0, "in the middle of the lane (%s)" % end)
		var red := 0
		var cream := 0
		for k in range(-30, 31, 2):
			var across: Vector2 = RacingTrack.right_of(mouth["into"]) * k
			var at: Vector2 = mouth["pos"] + across + mouth["into"] * (RacingArt.BARRICADE * 0.5 - RacingArt.GARDEN_FENCE * 0.5)
			var code := _race_ground_at(at)
			red += 1 if code == RacingArt._code(RacingArt.CURB_RED) else 0
			cream += 1 if code == RacingArt._code(RacingArt.CURB_CREAM) else 0
		check(red >= 6 and cream >= 6, "a striped barricade across the %s mouth (%d red, %d cream)" % [end, red, cream])
		var sign_seen := false
		for k in range(14, 40, 2):
			sign_seen = sign_seen or _race_ground_at(mouth["pos"] + mouth["into"] * k) == RacingArt._code(RacingArt.WHITE)
		check(sign_seen, "a no-entry sign stands behind the %s barricade" % end)
	var lane_dir: Vector2 = ends["entry"]["heading"]
	var stop_race = RacingRace.new(false, _race_rng(RACE_SEED))
	var car := _race_place(stop_race, ends["entry"]["pos"] - lane_dir * 200.0, lane_dir, 320.0)
	_race_hold(stop_race, ["throttle"], 90)
	var off := absf(RacingTrack.nearest(car["pos"])["offset"])
	check(off <= RacingArt.CLOSED_EDGE and off > RacingArt.CLOSED_EDGE - RACE_MAX_MOVE,
			"the car stops on the curb, right at the closure line (%.1f px out)" % off)
	var ahead_of: Vector2 = car["pos"] + RacingTrack.right_of(RacingTrack.heading_at(RacingTrack.nearest(car["pos"])["distance"])) \
			* -(RacingArt.CLOSED_EDGE - off + 3.0)
	check(fence.has(_race_ground_at(ahead_of)), "what holds it is painted right in front of it")
	# The closed gardens are a lawn of their own - only inside the closure line.
	var lawn := _race_codes([RacingArt.GARDEN[0], RacingArt.GARDEN[1]])
	var g: Image = _race_art().images["ground"]
	var lawn_in := 0
	var lawn_out := 0
	for y in range(0, g.get_height(), 6):
		for x in range(0, g.get_width(), 6):
			if not lawn.has(g.get_pixel(x, y).to_rgba32()):
				continue
			if _race_closed((Vector2(x, y) + Vector2(0.5, 0.5)) * RacingArt.PX):
				lawn_in += 1
			else:
				lawn_out += 1
	check(lawn_in > 3000, "the closed gardens are mown lawn (%d samples)" % lawn_in)
	eq(lawn_out, 0, "and no open ground is")
	# The track map shows the course only: the closed lane is not on it.
	var minimap: Image = _race_art().images["minimap"]
	var lane_dots := 0
	for y in minimap.get_height():
		for x in minimap.get_width():
			lane_dots += 1 if minimap.get_pixel(x, y).to_rgba32() == RacingArt._code(RacingArt.DIRT[1]) else 0
	eq(lane_dots, 0, "the closed lane is off the track map")


func test_racing_art_preview() -> void:
	# The art harness shows the field of eight on the road, leaving the race's
	# grid - never on the closed ground.
	for i in RacingRace.RACERS:
		var car: Dictionary = RacingPreview.sample_car(i, 0.0)
		check(car["pos"].distance_to(RacingRace.grid_slots()[i]["pos"]) < 0.01, "sample car %d starts in its box" % i)
		eq(car["variant"], RacingRace.ROSTER[i]["variant"], "sample car %d wears its look" % i)
	var off_road := 0
	var places := {}
	for step in 360:
		var t := step * 0.75
		for i in RacingRace.RACERS:
			var car: Dictionary = RacingPreview.sample_car(i, t)
			if not RacingTrack.surface_at(car["pos"]) in [RacingTrack.SURFACE_ROAD, RacingTrack.SURFACE_CURB]:
				off_road += 1
		var board: Array = RacingPreview.board(t)
		eq(board.size(), RacingRace.RACERS, "t %.1f: the preview's board has eight rows" % t)
		places[RacingPreview.hud_info(t)["place"]] = true
	eq(off_road, 0, "every sample car keeps to the road, lap after lap")
	check(places.has(1), "Neon leads the preview")


# ------------------------------------------------------ machine 3: the scene

## A machine 3 scene with a key table instead of the keyboard, and counters
## on its three signals: {m, got, held}.
func _machine_3(held: Dictionary = {}) -> Dictionary:
	var m = load(Registry.scene_for(2)).instantiate()
	var got := {"won": 0, "lost": 0, "quit": 0}
	m.won.connect(func() -> void: got["won"] += 1)
	m.lost.connect(func() -> void: got["lost"] += 1)
	m.quit_to_arcade.connect(func() -> void: got["quit"] += 1)
	m.keys_down = func(key: int) -> bool: return held.has(key)
	return {"m": m, "got": got, "held": held}


func test_machine_3_keys() -> void:
	# Each key means one thing; W/Up, S/Down, A/Left, D/Right are pairs.
	var pairs := [[KEY_W, "throttle"], [KEY_UP, "throttle"], [KEY_S, "brake"], [KEY_DOWN, "brake"],
			[KEY_A, "left"], [KEY_LEFT, "left"], [KEY_D, "right"], [KEY_RIGHT, "right"]]
	for pair in pairs:
		var held := {pair[0]: true}
		var input: Dictionary = Machine3.read_keys(func(key: int) -> bool: return held.has(key))
		for name in ["throttle", "brake", "left", "right"]:
			eq(input[name], name == pair[1], "%s: %s" % [OS.get_keycode_string(pair[0]), name])
	var none: Dictionary = Machine3.read_keys(func(_key: int) -> bool: return false)
	eq(none, _race_keys(), "no key, no input")
	var others := {KEY_SPACE: true, KEY_ENTER: true, KEY_ESCAPE: true, KEY_Q: true, KEY_E: true}
	eq(Machine3.read_keys(func(key: int) -> bool: return others.has(key)), _race_keys(),
			"other keys drive nothing")
	# In the scene the held keys drive Neon's car - both keys of a pair alike.
	var ends := {}
	for key in [KEY_W, KEY_UP]:
		var s := _machine_3({key: true})
		s["m"].start(Registry.context(2, false))
		s["m"].race.time = RacingRace.START_DELAY   ## past Pac-Man's head start (see _race_hold)
		var from: Vector2 = s["m"].race.cars[RacingRace.PLAYER]["pos"]
		for i in 60:
			s["m"]._process(RACE_DT)
		ends[key] = s["m"].race.cars[RacingRace.PLAYER]["pos"]
		check(ends[key].x > from.x + 100.0, "%s drives Neon forwards" % OS.get_keycode_string(key))
		s["m"].free()
	eq(ends[KEY_W], ends[KEY_UP], "W and Up are the same key to the car")
	var turns := {}
	for key in [KEY_D, KEY_RIGHT, KEY_A, KEY_LEFT]:
		var s := _machine_3({KEY_W: true})
		s["m"].start(Registry.context(2, false))
		s["m"].race.time = RacingRace.START_DELAY   ## past Pac-Man's head start (see _race_hold)
		for i in 60:
			s["m"]._process(RACE_DT)
		s["held"][key] = true
		for i in 15:
			s["m"]._process(RACE_DT)
		turns[key] = s["m"].race.cars[RacingRace.PLAYER]["heading"].angle()
		s["m"].free()
	check(turns[KEY_D] > 0.3, "D steers right")
	eq(turns[KEY_RIGHT], turns[KEY_D], "Right is D")
	check(turns[KEY_A] < -0.3, "A steers left")
	eq(turns[KEY_LEFT], turns[KEY_A], "Left is A")
	for key in [KEY_S, KEY_DOWN]:
		var s := _machine_3({KEY_W: true})
		s["m"].start(Registry.context(2, false))
		s["m"].race.time = RacingRace.START_DELAY   ## past Pac-Man's head start (see _race_hold)
		for i in 90:
			s["m"]._process(RACE_DT)
		var car: Dictionary = s["m"].race.cars[RacingRace.PLAYER]
		var fast := _race_speed(car)
		s["held"].erase(KEY_W)
		s["held"][key] = true
		for i in 20:
			s["m"]._process(RACE_DT)
		check(_race_speed(car) < fast - 150.0, "%s brakes" % OS.get_keycode_string(key))
		for i in 240:
			s["m"]._process(RACE_DT)
		check(_race_speed(car) < 0.0, "%s held backs the car up" % OS.get_keycode_string(key))
		s["m"].free()
	# The machine needs no input-map actions of its own: nothing named for it.
	for action in InputMap.get_actions():
		check(not String(action).begins_with("racing"), "no input-map entry for the race (%s)" % action)


func test_machine_3_scene() -> void:
	var s := _machine_3()
	var m = s["m"]
	var got: Dictionary = s["got"]
	check(m.get_script() == Machine3, "the registry scene runs the machine 3 script")
	check(m.has_signal("won") and m.has_signal("lost") and m.has_signal("quit_to_arcade"),
			"machine 3 follows the machine interface")
	check(m.has_method("start"), "machine 3 can be started with a context")
	check(m.race == null, "nothing races before start")
	m._process(RACE_DT)
	eq(got["won"] + got["lost"] + got["quit"], 0, "and nothing is signalled")
	# Demo: starts racing at once, drives itself and wins exactly once.
	m.start(Registry.context(2, true))
	eq(m.context["name"], "RACING", "started with its context")
	check(m.race != null and m.race.demo, "starting builds a demo race")
	eq(m.race.outcome, RacingRace.OUTCOME_PLAYING, "which is on at once - no menu, no countdown")
	eq(m.race.cars[RacingRace.PLAYER]["pos"], RacingTrack.grid_slots()[0]["pos"], "Neon on the grid")
	m._process(RACE_DT)
	roughly(m.race.time, RACE_DT, "the first frame is already racing", 0.000001)
	var frames := 1
	while got["won"] == 0 and frames < 12000:
		m._process(RACE_DT)
		frames += 1
	eq(got["won"], 1, "the demo wins by itself")
	eq(got["lost"] + got["quit"], 0, "and nothing else")
	eq(m.race.cars[RacingRace.PLAYER]["lap"], 3, "after Neon's three laps")
	var logic := _race_run("demo")
	eq(frames, logic["ticks"], "one frame at 60 a second is one tick of the race")
	eq(m.race.cars[RacingRace.PLAYER]["pos"], logic["race"].cars[RacingRace.PLAYER]["pos"],
			"the scene runs the very race the logic runs alone")
	check(m.done, "the machine is done")
	var t: float = m.race.time
	for i in 60:
		m._process(RACE_DT)
	eq(got["won"], 1, "still exactly one win after the machine is done")
	eq(m.race.time, t, "and the race does not go on")
	m._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	m._finish(m.lost)
	eq(got["won"] + got["lost"] + got["quit"], 1, "the machine only ever emits one signal")
	m.free()
	# Nobody at the keys of a normal race: the rival's three laps, lost once.
	var q := _machine_3()
	q["m"].start(Registry.context(2, false))
	check(not q["m"].race.demo, "a normal start is a race to be driven")
	var qframes := 0
	while q["got"]["lost"] == 0 and qframes < 12000:
		q["m"]._process(RACE_DT)
		qframes += 1
	eq(q["got"]["lost"], 1, "the rival finishing first signals lost")
	eq(q["m"].race.outcome, RacingRace.OUTCOME_RIVAL_WON, "because the rival won")
	eq(q["m"].race.cars[RacingRace.RIVAL]["lap"], 3, "with its three laps")
	for i in 60:
		q["m"]._process(RACE_DT)
	q["m"]._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	q["m"]._finish(q["m"].won)
	eq(q["got"]["lost"], 1, "lost exactly once")
	eq(q["got"]["won"] + q["got"]["quit"], 0, "and nothing after it")
	q["m"].free()
	# A Stage 5a context asking the demo for the shortcut on a lap is ignored:
	# the shortcut is closed for every car.
	var c := _machine_3()
	var ctx := Registry.context(2, true)
	ctx["shortcut_lap"] = 1
	c["m"].start(ctx)
	var cframes := 0
	var lane_frames := 0
	var neon: Dictionary = c["m"].race.cars[RacingRace.PLAYER]
	while neon["lap"] == 0 and cframes < 4000:
		c["m"]._process(RACE_DT)
		cframes += 1
		for car in c["m"].race.cars:
			if car["surface"] == RacingTrack.SURFACE_SHORTCUT or _race_in_lane(car["pos"]):
				lane_frames += 1
	eq(lane_frames, 0, "asked for the shortcut, no car drives into the closed lane")
	eq(neon["lap"], 1, "and Neon's lap on the course counts")
	roughly(c["m"].race.time, _race_run("demo")["laps"][0][0], "just as in the plain demo", 0.0001)
	c["m"].free()
	# Started again, a machine races again from the grid.
	var r := _machine_3({KEY_W: true})
	r["m"].start(Registry.context(2, false))
	for i in 30:
		r["m"]._process(RACE_DT)
	r["m"].start(Registry.context(2, false))
	eq(r["m"].race.time, 0.0, "a new start is a new race")
	eq(r["m"].race.cars[RacingRace.PLAYER]["pos"], RacingTrack.grid_slots()[0]["pos"], "from the grid")
	r["m"].free()


func test_machine_3_quit() -> void:
	var s := _machine_3({KEY_W: true})
	var m = s["m"]
	var got: Dictionary = s["got"]
	m.start(Registry.context(2, false))
	for i in 30:
		m._process(RACE_DT)
	# Only a fresh press of Escape leaves.
	m._unhandled_input(_key_event(false, false, KEY_ESCAPE))
	m._unhandled_input(_key_event(true, true, KEY_ESCAPE))
	m._unhandled_input(_key_event(true, false, KEY_ENTER))
	m._unhandled_input(_key_event(true, false, KEY_W))
	eq(got["quit"], 0, "a release, a repeat or another key does not quit")
	check(not m.done, "the race is still on")
	m._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	eq(got["quit"], 1, "Escape quits to the arcade")
	check(m.done, "and the machine is done")
	m._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	m._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	eq(got["quit"], 1, "exactly once, however often it is pressed")
	# After quitting nothing races on and nothing else is signalled.
	var t: float = m.race.time
	var where: Vector2 = m.race.cars[RacingRace.PLAYER]["pos"]
	for i in 600:
		m._process(RACE_DT)
	eq(m.race.time, t, "the race stops with the machine")
	eq(m.race.cars[RacingRace.PLAYER]["pos"], where, "the car too")
	m._finish(m.won)
	m._finish(m.lost)
	eq(got["won"] + got["lost"], 0, "no win or loss after quitting")
	m.free()
	# Escape in a demo quits as well.
	var d := _machine_3()
	d["m"].start(Registry.context(2, true))
	d["m"]._process(RACE_DT)
	d["m"]._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	eq(d["got"]["quit"], 1, "a demo can be left with Escape too")
	eq(d["got"]["won"] + d["got"]["lost"], 0, "without a result")
	d["m"].free()
	# Before start there is nothing to quit, but nothing breaks either.
	var e := _machine_3()
	e["m"]._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	eq(e["got"]["quit"], 1, "Escape before the start still leaves, once")
	e["m"].free()


func test_machine_3_clock_and_flags() -> void:
	# The standalone flags. Stage 5a's --racing-demo-shortcut is kept as a plain
	# demo, so old command lines still run - but the shortcut stays closed.
	eq(Machine3.demo_options([]), {"demo": false}, "no flag: a race to drive")
	eq(Machine3.demo_options(["--racing-demo"]), {"demo": true}, "--racing-demo: it drives itself")
	eq(Machine3.demo_options(["--racing-demo-shortcut"]), {"demo": true},
			"--racing-demo-shortcut: the same demo, no shortcut")
	eq(Machine3.demo_options(["--racing-demo", "--racing-demo-shortcut", "--step=4"]),
			{"demo": true}, "both flags together")
	eq(Machine3.demo_options(["--demo", "--flow-demo", "--step=4"]), {"demo": false},
			"other machines' flags mean nothing here")
	# --racing-seed=N: the same deal, so the same race, every run (a preview).
	eq(Machine3.seed_option([]), -1, "no seed: a fresh deal each start")
	eq(Machine3.seed_option(["--racing-demo", "--racing-seed=5021", "--step=4"]), 5021, "--racing-seed=5021")
	eq(Machine3.seed_option(["--racing-seed=0"]), 0, "seed 0 is a seed")
	eq(Machine3.seed_option(["--racing-seed=x"]), -1, "a seed that is no number is none")
	eq(Machine3.seed_option(["--racing-seed=-3"]), -1, "nor is a negative one")
	var seeded := _machine_3()
	check(seeded["m"].rank_seed < 0, "a machine deals afresh unless the standalone flag says otherwise")
	seeded["m"].rank_seed = RACE_SEED
	var deals := {}
	for i in 3:
		seeded["m"].start(Registry.context(2, true))
		deals[str(_race_ranks(seeded["m"].race))] = true
	eq(deals.keys(), [str(_race_ranks(RacingRace.new(true, _race_rng(RACE_SEED))))],
			"seeded, every start deals the very race of that seed")
	for i in 600:
		seeded["m"]._process(RACE_DT)
	var again := _machine_3()
	again["m"].rank_seed = RACE_SEED
	again["m"].start(Registry.context(2, true))
	for i in 600:
		again["m"]._process(RACE_DT)
	var same := true
	for i in RacingRace.RACERS:
		same = same and seeded["m"].race.cars[i]["pos"] == again["m"].race.cars[i]["pos"]
	check(same, "and two seeded runs are the same race, car for car, frame for frame")
	eq(seeded["m"].race.board(), again["m"].race.board(), "with the same standings board")
	seeded["m"].free()
	again["m"].free()
	# The race clock runs in fixed ticks, whatever the frames do.
	var s := _machine_3()
	var m = s["m"]
	m.start(Registry.context(2, true))
	m._process(RACE_DT * 2.0)
	roughly(m.race.time, RACE_DT * 2.0, "a long frame is two ticks", 0.000001)
	m._process(RACE_DT * 0.4)
	roughly(m.race.time, RACE_DT * 2.0, "a short frame is none yet", 0.000001)
	m._process(RACE_DT * 0.4)
	m._process(RACE_DT * 0.4)
	roughly(m.race.time, RACE_DT * 3.0, "short frames add up to a tick", 0.000001)
	m._process(30.0)
	roughly(m.race.time, RACE_DT * 3.0 + Machine3.MAX_FRAME, "a hitch never counts for more than MAX_FRAME",
			RACE_DT + 0.000001)
	check(m.race.time < 1.0, "so a stall does not skip the race ahead")
	m._process(-1.0)
	check(m.race.time < 1.0, "and time never runs backwards")
	m.free()
	# Different frame rates, same race: 30 a second and 120 a second agree with 60.
	var ends := {}
	for fps in [30, 60, 120]:
		var f := _machine_3()
		f["m"].start(Registry.context(2, true))
		for i in fps * 5:
			f["m"]._process(1.0 / fps)
		roughly(f["m"].race.time, 5.0, "%d frames a second: five seconds raced" % fps, RACE_DT + 0.0001)
		ends[fps] = f["m"].race.cars[RacingRace.PLAYER]["pos"]
		f["m"].free()
	check(ends[30].distance_to(ends[60]) < 12.0 and ends[120].distance_to(ends[60]) < 12.0,
			"the car is in the same place whatever the frame rate (within a tick)")
	# In the tree, under a parent as the app holds it: not standalone, art ready, crisp pixels.
	var holder := Node.new()
	root.add_child(holder)
	var t := _machine_3()
	holder.add_child(t["m"])
	check(not t["m"].standalone, "inside the game the machine is not standalone")
	check(t["m"].art != null, "its art is painted when it enters the tree")
	eq(t["m"].texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "nearest-neighbour pixels")
	check(t["m"].race == null, "and it waits for start(context)")
	t["m"].start(Registry.context(2, true))
	var neon: Dictionary = t["m"].race.cars[RacingRace.PLAYER]
	eq(t["m"].camera(), RacingArt.camera_for(neon["pos"] + neon["heading"] * Machine3.LOOK_AHEAD),
			"the view follows Neon's car")
	for i in 600:
		t["m"]._process(RACE_DT)
	var cam: Vector2 = t["m"].camera()
	eq(cam, RacingArt.camera_for(neon["pos"] + neon["heading"] * Machine3.LOOK_AHEAD),
			"and keeps following it round the track")
	eq(cam, cam.round(), "on whole pixels")
	var on_screen: Vector2 = neon["pos"] - cam
	check(on_screen.x > 0.0 and on_screen.x < RacingArt.SCREEN.x
			and on_screen.y > RacingArt.HUD_HEIGHT and on_screen.y < RacingArt.SCREEN.y,
			"Neon's car is on the screen, below the strip")
	eq(t["got"]["won"] + t["got"]["lost"] + t["got"]["quit"], 0, "no signal while it races")
	holder.free()


func test_machine_3_handoff() -> void:
	# The way the app does it (app.gd, _start_machine): MARIO is won, the flow
	# names the next machine by registry order, its scene goes under the
	# machine layer and is started with the registry context plus the app's
	# extras. Nothing in it knows about racing.
	SaveGame.delete(TEST_SAVE)
	var p = Progress.new()
	p.pieces = 1                   # MARIO is this run's current target
	var after_mario := Flow.on_won(p, Registry.index_of("platform"), TEST_SAVE)
	eq(after_mario["next_target"], 2, "after MARIO the target is registry index 2")
	var step := Flow.next_step(p)
	eq(step["go"], Flow.GO_MACHINE, "which is built: the flow starts it")
	eq(step["index"], 2, "machine 3")
	var path := Registry.scene_for(step["index"])
	eq(path, "res://scenes/machines/machine_3.tscn", "the racing scene")
	var session = HallSession.new()
	var ctx := Registry.context(step["index"], true)
	check(session.enter_machine(ctx["id"]), "the session lets Neon into RACING")
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var m = load(path).instantiate()
	var got := {"won": 0, "lost": 0, "quit": 0}
	m.won.connect(func() -> void: got["won"] += 1)
	m.lost.connect(func() -> void: got["lost"] += 1)
	m.quit_to_arcade.connect(func() -> void: got["quit"] += 1)
	layer.add_child(m)
	ctx["session"] = session
	ctx["standalone"] = false
	m.start(ctx)
	check(not m.standalone, "under the app's layer the machine is not standalone")
	eq(m.context["id"], "racing", "it runs as RACING")
	check(m.race != null and m.race.outcome == RacingRace.OUTCOME_PLAYING, "and races at once")
	var frames := 0
	while got["won"] + got["lost"] + got["quit"] == 0 and frames < 12000:
		m._process(RACE_DT)
		frames += 1
	eq(got, {"won": 1, "lost": 0, "quit": 0}, "the demo race ends in exactly one signal: won")
	layer.free()
	session.leave_machine(HallSession.EXIT_CLEAR)
	check(not session.is_in_machine(), "the session is back outside")
	# The win is machine 3's body piece; with it the story ends for now.
	var r := Flow.on_won(p, step["index"], TEST_SAVE)
	eq(p.pieces, 3, "winning RACING is the third piece")
	eq(r["go"], Flow.GO_ESCAPE, "the win flows into the escape cutscene")
	eq(r["next_target"], -1, "with no machine left to flee to")
	var next := Flow.next_step(p)
	eq(next["go"], Flow.GO_END, "behind it comes the end of the story")
	eq(Flow.end_card(next), ["ALL PIECES BACK", "THE END", "PRESS ENTER"], "the end card")
	SaveGame.delete(TEST_SAVE)


func test_machine_3_field() -> void:
	var s := _machine_3()
	var m = s["m"]
	var got: Dictionary = s["got"]
	m.start(Registry.context(2, false))
	eq(m.race.cars.size(), RacingRace.RACERS, "the machine races the field of eight")
	# It paints every car once, the AI field first and Neon's car last, on top.
	var drawn: Array = m.drawn_cars()
	eq(drawn.size(), RacingRace.RACERS, "eight cars are painted")
	check(is_same(drawn[drawn.size() - 1], m.race.cars[RacingRace.PLAYER]), "Neon's car last, on top")
	for car in m.race.cars:
		eq(drawn.filter(func(c) -> bool: return is_same(c, car)).size(), 1, "%s painted once" % car["id"])
	eq(m.race.hud_info()["racers"], 8, "the strip counts eight racers")
	eq(m.race.art_cars().size(), 8, "and the track map shows eight cars")
	# A plug car - not Pac-Man - finishing first: lost, once.
	var plug := 4
	_race_at_the_flag(m.race.cars[plug])
	m._process(RACE_DT)
	eq(got, {"won": 0, "lost": 1, "quit": 0}, "a plug car first over the line: lost")
	eq(m.race.winner, plug, "the race knows who won")
	for i in 60:
		m._process(RACE_DT)
	m._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	m._finish(m.won)
	eq(got, {"won": 0, "lost": 1, "quit": 0}, "and nothing after it")
	m.free()
	# Neon first over the line, with the whole field a tick behind: won, once.
	var w := _machine_3({KEY_W: true})
	w["m"].start(Registry.context(2, false))
	_race_at_the_flag(w["m"].race.cars[RacingRace.PLAYER])
	w["m"]._process(RACE_DT)
	eq(w["got"], {"won": 1, "lost": 0, "quit": 0}, "Neon first over the line: won")
	_race_all_at_the_flag(w["m"].race, range(1, RacingRace.RACERS))
	for i in 60:
		w["m"]._process(RACE_DT)
	eq(w["got"], {"won": 1, "lost": 0, "quit": 0}, "the field crossing after him changes nothing")
	eq(w["m"].race.winner, RacingRace.PLAYER, "Neon is the winner")
	w["m"].free()


# --------------------------------------------------- machine 3: the race's sound

## The engine note starts with the race, rises in pitch and volume as Neon's
## car gets faster, answers the throttle, and falls silent when the machine is
## over - by finish or by Escape.
func test_machine_3_engine_audio() -> void:
	# The engine note must really loop: it plays from the start to the end of
	# the race with one play() call, so its stream has to run round and round -
	# a plain one-shot would fall silent after its first second. The cues that
	# say something once (speech blips, squeal, power-up) must not loop.
	var eng: AudioStreamWAV = Sound.engine_loop()
	eq(eng.loop_mode, AudioStreamWAV.LOOP_FORWARD, "the engine stream loops")
	eq(eng.loop_begin, 0, "its loop starts at the very first sample")
	eq(eng.loop_end, eng.data.size() / 2, "and runs to the last one")
	for cue in [Sound.blip(), Sound.skid(), Sound.power_up(), Sound.activate()]:
		eq(cue.loop_mode, AudioStreamWAV.LOOP_DISABLED, "a one-shot cue does not loop")

	# What speed does to the sound: monotonic, bounded, never clipping.
	var idle: Dictionary = Machine3.engine_audio_for(0.0, false)
	var half: Dictionary = Machine3.engine_audio_for(RacingRace.MAX_SPEED * 0.5, true)
	var top: Dictionary = Machine3.engine_audio_for(RacingRace.MAX_SPEED, true)
	check(half["pitch_scale"] > idle["pitch_scale"], "a faster engine sings higher")
	check(top["pitch_scale"] > half["pitch_scale"], "and highest of all flat out")
	check(half["volume_db"] > idle["volume_db"], "a faster engine sounds louder")
	check(top["volume_db"] < 0.0, "yet the loudest stays under the mix's ceiling")
	var coast: Dictionary = Machine3.engine_audio_for(RacingRace.MAX_SPEED, false)
	check(coast["volume_db"] < top["volume_db"], "lifting off the throttle drops it back")

	# In play: starting the race starts the engine, and speed tunes it up.
	var s := _machine_3({KEY_W: true})
	var m = s["m"]
	check(m.engine_player == null, "no engine sound before a race starts")
	m.start(Registry.context(2, false))
	m.race.time = RacingRace.START_DELAY   ## past Pac-Man's head start (see _race_hold)
	check(m.engine_player != null and m.engine_audible, "the race starts with the engine running")
	var pitch0: float = m.engine_player.pitch_scale
	var vol0: float = m.engine_player.volume_db
	for i in 60:
		m._process(RACE_DT)
	check(m.engine_player.pitch_scale > pitch0 + 0.2, "the note rises with the car's speed")
	check(m.engine_player.volume_db > vol0, "and grows louder with it")
	# Escape leaves - and takes the sound with it.
	m._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	check(not m.engine_audible, "quitting stops the engine")
	eq(s["got"]["quit"], 1, "and quits, as ever")
	s["m"].free()

	# A win stops it too; starting afresh starts the sound afresh.
	var w := _machine_3()
	w["m"].start(Registry.context(2, true))
	for i in 60:
		w["m"]._process(RACE_DT)
	check(w["m"].engine_audible, "a demo races with its engine on")
	_race_at_the_flag(w["m"].race.cars[RacingRace.PLAYER])
	w["m"]._process(RACE_DT)
	eq(w["got"]["won"], 1, "Neon first over the line: won")
	check(not w["m"].engine_audible, "the finish stops the engine")
	for i in 60:
		w["m"]._process(RACE_DT)
	check(not w["m"].engine_audible, "and it stays stopped while the machine winds down")
	w["m"].start(Registry.context(2, false))
	check(w["m"].engine_audible, "a new race starts the engine again")
	w["m"].free()

	# In the tree the engine really plays; the finish stops it and keeps only a
	# weak hold on the voice, which a standalone close waits out before quitting
	# (else the audio server still owns it at exit: leaked stream + playback).
	var holder := Node.new()
	root.add_child(holder)
	var t := _machine_3()
	check(not t["m"].audio_fading(), "nothing fades before any sound was made")
	holder.add_child(t["m"])
	t["m"].start(Registry.context(2, true))
	check(t["m"].engine_player.playing, "inside the tree the engine is heard")
	t["m"]._finish(t["m"].won)
	eq(t["got"]["won"], 1, "the finish still signals once")
	check(not t["m"].engine_player.playing, "and the engine falls silent")
	check(not t["m"].engine_player.has_stream_playback(), "the player lets go of its voice")
	check(t["m"]._fading.size() >= 1, "the stopped engine voice is followed out")
	var weak_only := true
	for voice in t["m"]._fading:
		weak_only = weak_only and voice is WeakRef
	check(weak_only, "only by weak holds, so the machine never keeps a voice alive itself")
	t["m"]._fading = [weakref(RefCounted.new())]
	check(not t["m"].audio_fading(), "a voice the audio server has freed no longer counts")
	holder.free()


## Process close while racing: the children leave the tree before the machine's
## own _exit_tree runs, so the players are already outside when the stop comes.
## The close must still reach them - a voice left playing in the audio server's
## hands at exit is reported there as a leaked stream and playback - and keep
## its weak holds on the stopped voices for the standalone close to wait out.
func test_machine_3_exit_audio() -> void:
	var holder := Node.new()
	root.add_child(holder)
	var t := _machine_3()
	holder.add_child(t["m"])
	t["m"].start(Registry.context(2, true))
	check(t["m"].engine_player.playing, "inside the tree the engine is heard")
	# Leave the tree without being freed: just how a process close finds them.
	var began := Time.get_ticks_msec()
	holder.remove_child(t["m"])
	check(Time.get_ticks_msec() - began < int(t["m"].QUIT_WAIT_MAX * 500.0),
			"the close waits for the mixer to take the stop, not out the whole cap")
	check(not t["m"].engine_player.playing, "the close stops the engine")
	check(not t["m"].engine_player.has_stream_playback(),
			"and it is really stopped, not just silent, though it left the tree first")
	check(t["m"]._fading.size() >= 1, "the voice the close stopped is followed out")
	var weak_only := true
	for voice in t["m"]._fading:
		weak_only = weak_only and voice is WeakRef
	check(weak_only, "only by weak holds, so the machine never keeps a voice alive itself")
	t["m"].free()
	holder.free()


## The real process close, once per playable machine: a fresh Godot runs
## `_exit_probe` below, which quits while that machine's sound is being mixed.
## A voice the close leaves in the audio server's hands shows up only at
## shutdown, as an ObjectDB leak warning, so that is what is read here - with
## the exit code and the probe's word that the machine and its sound were on.
func test_machine_exit_leaks() -> void:
	var exe := OS.get_executable_path()
	var project := ProjectSettings.globalize_path("res://")
	for i in 4:
		var out := []
		var code := OS.execute(exe, ["--headless", "--path", project,
				"--script", "res://tests/run_tests.gd", "--", "--exit-probe=%d" % i], out, true)
		var text := "\n".join(out)
		var name: String = Registry.entry(i)["id"]
		# Errors count from the probe's start on (its run and the shutdown);
		# what Godot says before that (log file, certificates) is the host's.
		var start := text.find("[exit-probe] machine %d: start" % (i + 1))
		var startup := text.substr(0, start) if start >= 0 else text
		var run := text.substr(start) if start >= 0 else ""
		eq(code, 0, "machine %d (%s): the close exits cleanly" % [i + 1, name])
		check(start >= 0, "machine %d (%s): the probe ran" % [i + 1, name])
		check(run.contains("[exit-probe] machine %d %s: audio on" % [i + 1, name]),
				"machine %d (%s): its sound is playing when the process quits" % [i + 1, name])
		check(not text.containsn("leaked"),
				"machine %d (%s): no ObjectDB leak at exit" % [i + 1, name])
		check(not run.contains("ERROR"), "machine %d (%s): no error on the way" % [i + 1, name])
		if code != 0 or start < 0 or text.containsn("leaked") or run.contains("ERROR"):
			printerr(text)
		elif startup.contains("ERROR"):
			print("machine %d (%s): Godot startup diagnostics (not counted):\n%s" % [
					i + 1, name, startup])


## `-- --exit-probe=N`: machine N (0-based) runs in the tree as the app holds
## it - as a demo, but machine 2 as a keys run with no key held, since its
## demo is silent - until one of its players is really being mixed: the same
## voice seen on an earlier frame has moved on from where it was then (a fresh
## voice already shows a few ms, primed at play()); then the whole process
## quits right there. Its start marker goes to stderr, in line with errors.
## Exits 1 if no sound came within PROBE_WAIT - a timer, so a script error
## here cannot leave the process (and the suite waiting on it) hanging.
const PROBE_WAIT := 5.0
func _exit_probe(index: int) -> void:
	printerr("[exit-probe] machine %d: start" % (index + 1))
	create_timer(PROBE_WAIT).timeout.connect(func() -> void:
		printerr("[exit-probe] machine %d: no sound within %.1f s" % [index + 1, PROBE_WAIT])
		quit(1))
	var holder := Node.new()
	root.add_child(holder)
	var m = load(Registry.scene_for(index)).instantiate()
	holder.add_child(m)
	m.start(Registry.context(index, index != 1))
	var seen := {}   ## player -> [its playback, position] on an earlier frame
	while true:
		var players: Array = []
		match index:
			0: players = m.game.sfx.values()
			1: players = [m.music_player]
			2: players = [m.engine_player]
			3: players = [m.drone_player]
		for p in players:
			if not (p.playing and p.has_stream_playback()):
				continue
			var playback: AudioStreamPlayback = p.get_stream_playback()
			var pos := playback.get_playback_position()
			if not (seen.has(p) and is_same(seen[p][0], playback)):
				seen[p] = [playback, pos]   ## a new voice: its first position
			elif pos > seen[p][1]:
				print("[exit-probe] machine %d %s: audio on (%s from %.3f s to %.3f s), quitting" % [
						index + 1, Registry.entry(index)["id"], p.name, seen[p][1], pos])
				quit(0)
				return
		await process_frame


## `-- --env-draw-probe`: not the suite, just machine 2's real scene run through
## actual frames while a spy records texture keys in each theme and the
## torch positions as the next column enters the frame. The start marker goes
## to stderr like errors; a timer so a script error here cannot leave the
## process (and the suite waiting on it) hanging.
const ENV_PROBE_WAIT := 8.0
const TORCH_COLUMNS := {90: -50, 170: -94, 182: -100, 183: -101}   # camera -> strip x
func _env_draw_probe() -> void:
	printerr("[env-draw-probe] start")
	create_timer(ENV_PROBE_WAIT).timeout.connect(func() -> void:
		printerr("[env-draw-probe] timed out")
		quit(1))
	root.add_child(EnvDrawProbe.new())


class EnvDrawProbe extends Node2D:
	## Hosts the machine scene under a recording script and lets real frames
	## run. set_script must come before add_child, or _ready's work (the UI
	## font) is wiped when the spy script replaces it.
	func _ready() -> void:
		var m = load(Registry.scene_for(1)).instantiate()
		m.set_script(EnvDrawSpy)
		add_child(m)
		m.start(Registry.context(1, false))
		m.run.start_level(0)
		for i in 8:
			await get_tree().process_frame
		print("[env-draw-probe] street %s" % ",".join(m.keys))
		m.keys.clear()
		m.run.start_level(1)
		for i in 8:
			await get_tree().process_frame
		print("[env-draw-probe] castle %s" % ",".join(m.keys))
		m.set_process(false)
		m.anim_t = 0.0
		for cam in TORCH_COLUMNS:
			m.run.player["pos"].x = m.SCREEN.x * 0.5 + cam
			m.keys.clear()
			m.queue_redraw()
			await m.draw
			await get_tree().process_frame
			print("[env-draw-probe] edge%d %s" % [cam, ",".join(m.keys)])
		printerr("[env-draw-probe] done")
		get_tree().quit(0)


class EnvDrawSpy extends "res://scripts/game/machine_2.gd":
	var keys := []

	func _blit(key: String, pos: Vector2, tint := Color.WHITE) -> void:
		keys.append("b:" + key)
		if key == "columns" or key == "glow" or key.begins_with("flame_"):
			keys.append("%s@%d:%d" % [key, roundi(pos.x), roundi(pos.y)])
		super(key, pos, tint)

	func _strip(key: String, shift: float, y: float) -> void:
		keys.append("s:" + key)
		super(key, shift, y)


## Tires squeal only when a fast car really slides - once per corner with a
## gap before the next, never restarted every frame - and stay quiet at low
## speed or on the straight.
func test_machine_3_skid_audio() -> void:
	# Full throttle down the first straight: fast, but nothing squeals.
	var s := _machine_3({KEY_W: true})
	var m = s["m"]
	m.start(Registry.context(2, false))
	m.race.time = RacingRace.START_DELAY   ## past Pac-Man's head start (see _race_hold)
	for i in 75:
		m._process(RACE_DT)
	check(_race_speed(m.race.cars[RacingRace.PLAYER]) > Machine3.SKID_SPEED, "Neon is up to speed")
	eq(m.skid_played, 0, "a straight road stays quiet")

	# A hard turn at that speed: the tires answer - and keep their manners.
	s["held"][KEY_D] = true
	var first := -1
	for i in 30:
		m._process(RACE_DT)
		if m.skid_played > 0 and first < 0:
			first = i
	check(first >= 0, "a sharp turn at speed brings a squeal")
	var t_first: float = m.race.time
	for i in 60:                       # one more second of hard cornering
		m._process(RACE_DT)
	var gap: float = (m.race.time - t_first) / Machine3.SKID_GAP
	check(m.skid_played <= int(gap) + 2, "but a held turn never restarts it every frame")

	# The machine's end is the sound's end.
	m._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	check(not m.engine_audible, "quitting stops everything")
	var heard: int = m.skid_played
	for i in 60:
		m._process(RACE_DT)
	eq(m.skid_played, heard, "and nothing squeaks after the machine is done")
	m.free()

	# Slow and nimble stays silent: below SKID_SPEED no slide counts.
	var q := _machine_3({KEY_W: true, KEY_D: true})
	q["m"].start(Registry.context(2, false))
	for i in 40:
		q["m"]._process(RACE_DT)
	check(_race_speed(q["m"].race.cars[RacingRace.PLAYER]) < Machine3.SKID_SPEED,
			"the turn began well below the squealing speed")
	eq(q["m"].skid_played, 0, "a slow turn never squeals")
	q["m"].free()


## A fast hard corner leaves a faint, short-lived trail of tire marks behind
## Neon's rear wheels, on the road he has just slid over - with the squeal,
## never on a straight or at low speed, gone within SKID_MARK_LIFE and never
## more than SKID_MARK_MAX pieces at once.
func test_machine_3_tire_marks() -> void:
	# Full throttle down the first straight: fast, but the road stays clean.
	var s := _machine_3({KEY_W: true})
	var m = s["m"]
	m.rank_seed = 1                    # the same AI field every run
	m.start(Registry.context(2, false))
	m.race.time = RacingRace.START_DELAY   ## past Pac-Man's head start (see _race_hold)
	var car: Dictionary = m.race.cars[RacingRace.PLAYER]
	var been := []                     # every place the car has stood, tick by tick
	for i in 75:
		been.append(car["pos"])
		m._process(RACE_DT)
	check(_race_speed(car) > Machine3.SKID_SPEED, "Neon is up to speed")
	eq(m.skid_marks.size(), 0, "a straight road leaves no tire marks")

	# A hard turn at that speed: the car slides and the trail appears, with the
	# squeal - both answer to the same slide. The live trail is copied the
	# moment it is a dozen pieces long, while the car still slides.
	s["held"][KEY_D] = true
	var first_mark := -1
	var first_squeal := -1
	var most := 0
	var oldest := 0.0
	var behind := true
	var only_sliding := true
	var live := []                     # the trail mid-slide, with its time and view
	var live_time := 0.0
	var live_cam := Vector2.ZERO
	for i in 40:
		been.append(car["pos"])
		var before: int = m.skid_marks.size()
		m._process(RACE_DT)
		if m.skid_marks.size() > before:
			only_sliding = only_sliding and Machine3.sliding(car)
		if not m.skid_marks.is_empty() and first_mark < 0:
			first_mark = i
		if m.skid_played > 0 and first_squeal < 0:
			first_squeal = i
		most = maxi(most, m.skid_marks.size())
		for mark in m.skid_marks:
			oldest = maxf(oldest, m.race.time - mark["time"])
			# Each piece runs between two places the car stood on consecutive
			# ticks - the road behind it, never ahead of it.
			var at: int = been.find(mark["from"])
			behind = behind and at >= 0 and (at + 1 < been.size() and been[at + 1] == mark["to"]
					or at + 1 == been.size() and car["pos"] == mark["to"])
		if live.is_empty() and m.skid_marks.size() >= 12 and Machine3.sliding(car):
			live = m.skid_marks.duplicate(true)
			live_time = m.race.time
			live_cam = m.camera()
	check(first_mark >= 0, "a sharp turn at speed leaves tire marks")
	check(first_squeal >= 0 and absi(first_squeal - first_mark) <= 1,
			"in step with the squeal (marks tick %d, squeal tick %d)" % [first_mark, first_squeal])
	check(only_sliding, "a piece is only ever laid on a tick the car slides")
	check(behind, "every mark lies along the car's own prior positions")
	check(most <= Machine3.SKID_MARK_MAX, "never more than SKID_MARK_MAX pieces (%d)" % most)
	check(oldest < Machine3.SKID_MARK_LIFE, "and none outlives SKID_MARK_LIFE (%.3f s)" % oldest)

	# The live trail, painted where the car's rear wheels were, thin and faint,
	# fading with age - inspected while it is still on the road.
	check(live.size() >= 12, "the slide built a live trail to look at (%d pieces)" % live.size())
	if live.size() >= 2:
		var strokes: Array = RacingArt.skid_strokes(live, live_cam, live_time, Machine3.SKID_MARK_LIFE)
		eq(strokes.size(), live.size() * 2, "two lines per piece: one per rear wheel")
		if strokes.size() == live.size() * 2:
			var last: Dictionary = live[live.size() - 1]
			var newest: Dictionary = strokes[strokes.size() - 1]
			near(newest["b"], (RacingArt.rear_wheel(last["to"], last["heading"], 1.0) - live_cam).round(),
					"the newest line ends behind the right rear wheel")
			near(newest["a"], (RacingArt.rear_wheel(last["from"], last["from_heading"], 1.0) - live_cam).round(),
					"and starts where that wheel was the tick before")
			check(RacingArt.rear_wheel(last["to"], last["heading"], 1.0).distance_to(last["to"]) < 24.0,
					"close under the car, not off on the road")
			var faint := true
			for stroke in strokes:
				faint = faint and stroke["color"].a <= RacingArt.SKID_ALPHA + 0.0001 and stroke["color"].a > 0.0
			check(faint, "every line is faint: never above SKID_ALPHA")
			check(strokes[0]["color"].a < newest["color"].a, "older pieces have faded further")

	# Keep the wheel over until the slide has died down and the trail is gone:
	# no piece stays past SKID_MARK_LIFE after the last one was laid.
	var last_laid := -1.0
	for i in 120:
		m._process(RACE_DT)
		if not m.skid_marks.is_empty():
			last_laid = maxf(last_laid, float(m.skid_marks[m.skid_marks.size() - 1]["time"]))
		if m.skid_marks.is_empty() and not Machine3.sliding(car):
			break
	check(not Machine3.sliding(car), "the slide is over")
	eq(m.skid_marks.size(), 0, "the trail expires once the slide is over")
	check(last_laid >= 0.0 and m.race.time - last_laid >= Machine3.SKID_MARK_LIFE - 0.0001
			and m.race.time - last_laid < Machine3.SKID_MARK_LIFE + 2.0 * RACE_DT,
			"right at SKID_MARK_LIFE after the last piece (%.3f s)" % (m.race.time - last_laid))
	var one := [{"from": Vector2.ZERO, "from_heading": Vector2.RIGHT, "to": Vector2.RIGHT,
			"heading": Vector2.RIGHT, "time": 0.0}]
	eq(RacingArt.skid_strokes(one, Vector2.ZERO, Machine3.SKID_MARK_LIFE * 0.5,
			Machine3.SKID_MARK_LIFE).size(), 2, "a mark half way through its life is still painted")
	eq(RacingArt.skid_strokes(one, Vector2.ZERO, Machine3.SKID_MARK_LIFE,
			Machine3.SKID_MARK_LIFE).size(), 0, "a mark at the end of its life is no longer painted")

	# Bounded however many slides pile up at once: the oldest gives way.
	for i in Machine3.SKID_MARK_MAX * 3:
		m.add_skid_mark(Vector2(i, 0), Vector2.RIGHT, Vector2(i + 1, 0), Vector2.RIGHT)
	eq(m.skid_marks.size(), Machine3.SKID_MARK_MAX, "the trail never grows past SKID_MARK_MAX")
	if m.skid_marks.size() == Machine3.SKID_MARK_MAX:
		eq(m.skid_marks[0]["from"], Vector2(Machine3.SKID_MARK_MAX * 2, 0), "the oldest pieces went first")
	m.start(Registry.context(2, false))
	eq(m.skid_marks.size(), 0, "a new race starts on a clean road")
	m.add_skid_mark(Vector2(400, 400), Vector2.RIGHT, Vector2(404, 400), Vector2.RIGHT)
	eq(RacingArt.skid_strokes(m.skid_marks, m.camera(), m.race.time, Machine3.SKID_MARK_LIFE).size(), 2,
			"and its first fresh mark is painted at once")
	m.free()

	# Slow and nimble leaves nothing: below SKID_SPEED no slide counts.
	var q := _machine_3({KEY_W: true, KEY_D: true})
	q["m"].rank_seed = 1
	q["m"].start(Registry.context(2, false))
	var slow_marks := 0
	for i in 40:
		q["m"]._process(RACE_DT)
		slow_marks += q["m"].skid_marks.size()
	check(_race_speed(q["m"].race.cars[RacingRace.PLAYER]) < Machine3.SKID_SPEED,
			"the turn stayed well below the sliding speed")
	eq(slow_marks, 0, "a slow turn leaves no tire marks")
	q["m"].free()


# ------------------------------------------------ machine 2: its run's sound

## Machine 2 sounds itself: every event of the run has a short one-shot cue,
## cues cannot stack up, and ending or leaving the machine silences all of it.
func test_machine_2_audio_cues() -> void:
	# Every cue is brief, does not loop, and sits audible inside the ceiling.
	for cue in Machine2.CUES:
		var stream: AudioStreamWAV = Machine2.cue_stream(cue)
		check(stream != null, "the %s cue has a sound" % cue)
		if stream == null:
			continue
		eq(stream.loop_mode, AudioStreamWAV.LOOP_DISABLED, "%s is a one-shot" % cue)
		var seconds := float(stream.data.size()) / 2.0 / Sound.RATE
		check(seconds < 1.0, "and brief: the %s cue lasts %.2f s" % [cue, seconds])
		var peak := 0
		for i in stream.data.size() / 2:
			peak = maxi(peak, absi(stream.data.decode_s16(i * 2)))
		check(peak > 1000 and peak <= 30000, "%s audible and inside the ceiling (peak %d)" % [cue, peak])
	# A started machine arms its cues; out of the tree they are counted only.
	var m = load(Registry.scene_for(1)).instantiate()
	m.start(Registry.context(1, false))
	check(m.audio_on and not m.cue_players.is_empty(), "a run starts with its cues armed")
	eq(m.cues_played, 0, "nothing has sounded yet")
	# The events become the right cues - one sound per event.
	m._sound_events(["jumped", "stomped", "hit", "respawn", "bumped", "block_broken", "level_up"])
	for cue in ["jump", "stomp", "hurt", "respawn", "bump", "brick", "pickup"]:
		eq(int(m.cue_counts.get(cue, 0)), 1, "%s answers its event" % cue)
	var quiet = m.cues_played
	m._sound_events(["boss_fight", "boss_hit", "absorbed", "won"])
	eq(m.cues_played, quiet, "other events stay quiet")
	# One cue cannot stack: a second round inside the gap is refused - even
	# two hurt events in one breath sound only once.
	var played = m.cues_played
	m._play_cue("jump")
	eq(m.cues_played, played, "the same cue again at once is refused")
	m._cue_clock += Machine2.CUE_GAP
	m._sound_events(["fell", "lost"])
	eq(int(m.cue_counts["hurt"]), 2, "a fall and a lost life in one breath sound once")
	# A real jump and a real throw cue themselves through one step of play.
	var jumps := int(m.cue_counts.get("jump", 0))
	for i in 4:
		m._play(1.0 / 60.0, {"left": false, "right": false, "jump": true, "fire": false})
	check(int(m.cue_counts.get("jump", 0)) > jumps, "a jump sounds on its own")
	m.run.flower = true
	var balls := int(m.cue_counts.get("fireball", 0))
	m._play(1.0 / 60.0, {"left": false, "right": false, "jump": false, "fire": true})
	eq(int(m.cue_counts.get("fireball", 0)), balls + 1, "a thrown fireball sounds")
	m._play(1.0 / 60.0, {"left": false, "right": false, "jump": false, "fire": true})
	eq(int(m.cue_counts.get("fireball", 0)), balls + 1, "holding F never streams it")
	# Ending silences everything: no cue is armed or counted after the end.
	m._finish(m.lost)
	check(not m.audio_on, "the end takes the cues away")
	played = m.cues_played
	m._sound_events(["jumped", "bumped"])
	eq(m.cues_played, played, "and no cue sounds after it")
	m.free()
	# Inside the tree a jump is really heard - and leaving silences it without
	# signalling anything. (One voice only, stopped by the tree exit.)
	var holder := Node.new()
	root.add_child(holder)
	var t = load(Registry.scene_for(1)).instantiate()
	holder.add_child(t)
	t.start(Registry.context(1, false))
	check(not t.audio_playing(), "a fresh run is quiet until something happens")
	for i in 4:
		t._play(1.0 / 60.0, {"left": false, "right": false, "jump": true, "fire": false})
	check(t.audio_playing(), "inside the tree a jump is heard")
	holder.remove_child(t)
	check(not t.audio_on and not t.audio_playing(), "leaving the tree silences it")
	t.free()
	holder.free()


## A stream's loudness: its RMS level in dB under full scale.
func _rms_db(stream: AudioStreamWAV) -> float:
	var n := stream.data.size() / 2
	var sum := 0.0
	for i in n:
		var x := stream.data.decode_s16(i * 2) / 32768.0
		sum += x * x
	return 20.0 * log(sqrt(sum / n)) / log(10.0)


## The share of a stream's energy a one-pole 200 Hz low-pass lets through:
## near 1 for a bass thud that small speakers barely play, near 0 for a chirp.
func _low_share(stream: AudioStreamWAV) -> float:
	var k := 1.0 - exp(-TAU * 200.0 / Sound.RATE)
	var lo := 0.0
	var all := 0.0
	var low := 0.0
	for i in stream.data.size() / 2:
		var x := stream.data.decode_s16(i * 2) / 32768.0
		lo += (x - lo) * k
		all += x * x
		low += lo * lo
	return low / all


## Machine 2's level music: one original loop per level theme, seamless and
## well under the cues; it starts with the run, follows the level, keeps
## playing through a respawn and stops with the machine or the tree.
func test_machine_2_music() -> void:
	var steps := {"street": Sound.STREET_STEP, "castle": Sound.CASTLE_STEP}
	for theme in steps:
		var music: AudioStreamWAV = Machine2.music_stream(theme)
		check(music != null, "the %s has its music" % theme)
		if music == null:
			continue
		var frames := music.data.size() / 2
		eq(music.loop_mode, AudioStreamWAV.LOOP_FORWARD, "the %s music loops" % theme)
		eq(music.loop_begin, 0, "%s: from its first sample" % theme)
		eq(music.loop_end, frames, "%s: to its last - the whole buffer" % theme)
		eq(frames, steps[theme] * 16 * 8, "%s: eight whole bars of sixteenths" % theme)
		var first := music.data.decode_s16(0)
		var last := music.data.decode_s16((frames - 1) * 2)
		check(absi(first) < 200 and absi(last) < 200, "%s: silent at the seam, no click (%d, %d)"
				% [theme, first, last])
		var peak := 0
		var loud := 0
		for i in frames:
			var v := absi(music.data.decode_s16(i * 2))
			peak = maxi(peak, v)
			if v > 3000:
				loud += 1
		check(peak > 10000 and peak <= 30000, "%s: full and inside the ceiling (peak %d)" % [theme, peak])
		check(loud > frames / 10, "%s: music all the way through, not a lone blip" % theme)
		check(Machine2.music_stream(theme) == music, "%s: built once, then kept" % theme)
		for cue in ["jump", "stomp", "zap"]:
			var gap := _rms_db(Machine2.cue_stream(cue)) - (_rms_db(music) + Machine2.MUSIC_DB)
			check(gap >= 10.0, "%s: the %s cue stands %.1f dB over the music" % [theme, cue, gap])
	check(Machine2.music_stream("street").data != Machine2.music_stream("castle").data,
			"street and castle have loops of their own")
	check(Machine2.MUSIC_DB < 0.0, "the music player sits under the cues' 0 dB")

	# Out of the tree: the stream is chosen and switched, nothing plays.
	var m = load(Registry.scene_for(1)).instantiate()
	m.start(Registry.context(1, false))
	eq(m.music_theme, "street", "a run starts with the street's music")
	check(m.music_player != null and m.music_player.stream == Machine2.music_stream("street"),
			"its player holds the street loop")
	eq(m.music_player.volume_db, Machine2.MUSIC_DB, "at the music's level")
	var idle := {"left": false, "right": false, "jump": false, "fire": false}
	var level = m.run.level()
	m.run.player["pos"] = level.stand_pos(level.goal.x, level.goal.y, m.run.player["size"])
	m._play(1.0 / 60.0, idle)
	eq(m.run.level_index, 1, "the goal took Neon to the castle")
	eq(m.music_theme, "castle", "and the music followed him there")
	check(m.music_player.stream == Machine2.music_stream("castle"), "its player holds the castle loop")
	m.run.player["pos"].y = m.run.level().bottom_px() + 400.0
	m._play(1.0 / 60.0, idle)
	eq(m.run.level_index, 1, "a fall respawns him in the castle")
	eq(m.music_theme, "castle", "and the castle's music plays on through it")
	m._finish(m.lost)
	eq(m.music_theme, "", "the end takes the music away")
	m.free()

	# Demo mode and both previews stay silent.
	var d = load(Registry.scene_for(1)).instantiate()
	d.start(Registry.context(1, true))
	eq(d.music_theme, "", "demo mode plays no music")
	check(d.music_player == null or d.music_player.stream == null, "and loads none")
	d.free()
	for flag in ["preview", "block_preview"]:
		var p = load(Registry.scene_for(1)).instantiate()
		p.set(flag, true)
		p.start(Registry.context(1, false))
		check(p.music_player == null and p.music_theme == "", "the %s plays no music" % flag)
		check(not p.audio_on, "and arms no cue")
		p.free()

	# Inside the tree it is really heard: from the start, across the level
	# change, until the end - and leaving the tree silences it as well.
	var holder := Node.new()
	root.add_child(holder)
	var t = load(Registry.scene_for(1)).instantiate()
	holder.add_child(t)
	t.start(Registry.context(1, false))
	check(t.music_playing(), "inside the tree the music starts with the run")
	check(not t.audio_playing(), "while no cue sounds yet")
	level = t.run.level()
	t.run.player["pos"] = level.stand_pos(level.goal.x, level.goal.y, t.run.player["size"])
	t._play(1.0 / 60.0, idle)
	check(t.music_playing() and t.music_player.stream == Machine2.music_stream("castle"),
			"the castle's loop plays after the level change")
	t._finish(t.won)
	check(not t.music_playing(), "the finish stops the music")
	t.start(Registry.context(1, false))
	check(t.music_playing() and t.music_theme == "street", "a new run starts it again")
	holder.remove_child(t)
	check(not t.music_playing() and t.music_theme == "", "leaving the tree stops it")
	t.free()
	holder.free()


## Process close while a run is going: the children leave the tree before the
## machine's own _exit_tree runs, so the players are already outside when the
## stop comes. The close must still reach them - a voice left playing in the
## audio server's hands at exit is reported there as a leaked stream and
## playback (see test_machine_3_exit_audio) - and keep its weak holds on the
## stopped voices for the closing run to wait out.
func test_machine_2_exit_audio() -> void:
	var holder := Node.new()
	root.add_child(holder)
	var t = load(Registry.scene_for(1)).instantiate()
	holder.add_child(t)
	t.start(Registry.context(1, false))
	check(t.music_player.playing, "inside the tree the music is heard")
	# Leave the tree without being freed: just how a process close finds them.
	var began := Time.get_ticks_msec()
	holder.remove_child(t)
	check(Time.get_ticks_msec() - began < int(t.QUIT_WAIT_MAX * 500.0),
			"the close waits for the mixer to take the stop, not out the whole cap")
	check(not t.music_player.playing, "the close stops the music")
	check(not t.music_player.has_stream_playback(),
			"and it is really stopped, not just silent, though it left the tree first")
	check(t._fading.size() >= 1, "the voice the close stopped is followed out")
	var weak_only := true
	for voice in t._fading:
		weak_only = weak_only and voice is WeakRef
	check(weak_only, "only by weak holds, so the machine never keeps a voice alive itself")
	t.free()
	holder.free()


## The jump, the stomp and the fireball kill are heard and seen: loud,
## mid-range cues on the right events; a dust puff at Neon's feet when he
## jumps and when he lands; a burst and a floating "100" on every kill - all
## short-lived, eye-only and gone at the next level.
func test_machine_2_kill_cues_and_effects() -> void:
	for cue in ["jump", "stomp", "zap"]:
		var stream: AudioStreamWAV = Machine2.cue_stream(cue)
		check(_rms_db(stream) >= -12.0, "the %s cue is loud (%.1f dB RMS)" % [cue, _rms_db(stream)])
		check(_low_share(stream) <= 0.25, "and above the bass small speakers drop (%.2f)"
				% _low_share(stream))
		check(float(stream.data.size()) / 2.0 / Sound.RATE <= 0.25, "and short: %s" % cue)
	var art = PlatformArt.new()
	for f in PlatformArt.EFFECT_FRAMES:
		for key in ["dust_%d" % f, "burst_stomp_%d" % f, "burst_fire_%d" % f]:
			check(art.images.has(key), "%s is drawn" % key)
	check(art.images.has("score_100"), "so is the score pop")

	var m = load(Registry.scene_for(1)).instantiate()
	m.start(Registry.context(1, false))
	var idle := {"left": false, "right": false, "jump": false, "fire": false}
	var jump := {"left": false, "right": false, "jump": true, "fire": false}
	# A jump: its cue and a puff at the feet he left from.
	var feet: Vector2 = m._feet(m.run.player["pos"], m.run.player["size"])
	m._play(1.0 / 60.0, jump)
	eq(int(m.cue_counts.get("jump", 0)), 1, "a jump sounds its boing")
	eq(m.dust.size(), 1, "and kicks up dust")
	eq(m.dust[0]["pos"], feet, "at the feet he jumped from")
	# The landing: a second puff where he comes down.
	for i in 120:
		if m.run.player["on_ground"]:
			break
		m._play(1.0 / 60.0, idle)
	check(m.run.player["on_ground"], "Neon is down again")
	eq(m.dust.size(), 2, "the landing kicks up dust too")
	eq(m.dust[1]["pos"], m._feet(m.run.player["pos"], m.run.player["size"]), "where he landed")
	m._play(1.0 / 60.0, idle)
	eq(m.dust.size(), 2, "standing still raises nothing")
	var sprites: Array = m.dust_sprites(0.0)
	eq(sprites.size(), 2, "every puff is drawn")
	for s in sprites:
		check(s["key"].begins_with("dust_"), "as dust")
		eq(s["pos"], s["pos"].snappedf(PlatformArt.PX), "on the art's pixel grid")
	m._age_poses(Machine2.DUST_TIME * 0.9)
	eq(m.dust_sprites(0.0)[0]["key"], "dust_2", "the puff spreads to its last frame")
	check(m.dust_sprites(0.0)[0]["tint"].a < 0.5, "and fades there")
	m._age_poses(Machine2.DUST_TIME * 0.2)
	eq(m.dust.size(), 0, "a moment later the dust is gone")

	# A stomp: its squash cue, a "stomp" burst where the walker was.
	var victim: Dictionary = m.run.enemies[2]
	m.run.player["pos"] = Vector2(victim["pos"].x + 2.0, victim["pos"].y - m.run.player["size"].y - 4.0)
	m.run.player["vel"] = Vector2(0.0, 100.0)
	m.run.player["on_ground"] = false
	m._cue_clock += Machine2.CUE_GAP
	m._play(0.05, idle)
	check(not victim["alive"], "the walker is stomped")
	eq(int(m.cue_counts.get("stomp", 0)), 1, "the stomp sounds its squash")
	eq(m.bursts.size(), 1, "and bursts")
	if m.bursts.size() == 1:
		eq(m.bursts[0]["kind"], "stomp", "a stomp's burst")
		eq(m.bursts[0]["pos"], m.run.enemy_rect(victim).get_center(), "where the walker was")
	eq(m.dust.size(), 0, "the bounce off it is no landing")
	var shown: Array = m.burst_sprites(0.0).map(func(s: Dictionary) -> String: return s["key"])
	eq(shown, ["burst_stomp_0", "score_100"], "the burst shows with its score")
	for s in m.burst_sprites(0.0):
		eq(s["pos"], s["pos"].snappedf(PlatformArt.PX), "on the art's pixel grid")
	var score_y: float = m.burst_sprites(0.0)[1]["pos"].y
	m._age_poses(Machine2.BURST_RAYS + 0.01)
	shown = m.burst_sprites(0.0).map(func(s: Dictionary) -> String: return s["key"])
	eq(shown, ["score_100"], "the rays are spent, the score still floats")
	check(m.burst_sprites(0.0)[0]["pos"].y < score_y, "upwards")
	m._age_poses(Machine2.BURST_TIME)
	eq(m.bursts.size(), 0, "and the kill is gone within half a second")

	# A fireball kill: the zap cue and a "fire" burst.
	var level = m.run.level()
	for e in m.run.enemies:
		e["alive"] = false
	var target: Dictionary = m.run.enemies[0]
	target["alive"] = true
	target["pos"] = level.stand_pos(level.spawn.x + 3, level.spawn.y, PlatformRun.ENEMY_SIZE)
	m.run.player["pos"] = level.stand_pos(level.spawn.x, level.spawn.y, m.run.player["size"])
	m.run.player["vel"] = Vector2.ZERO
	m.run.player["on_ground"] = true
	m.run.facing = 1
	m.run.flower = true
	m._play(1.0 / 60.0, {"left": false, "right": false, "jump": false, "fire": true})
	for i in 40:
		if not target["alive"]:
			break
		m._play(1.0 / 60.0, idle)
	check(not target["alive"], "the fireball burns the walker")
	eq(int(m.cue_counts.get("zap", 0)), 1, "with a pop of its own")
	eq(m.bursts.size(), 1, "and a burst")
	if m.bursts.size() == 1:
		eq(m.bursts[0]["kind"], "fire", "in embers")
		eq(m.burst_sprites(0.0)[0]["key"], "burst_fire_0", "drawn as the fire burst")

	# Eye only: drawing them leaves the run alone; a new level starts clean.
	var state: String = var_to_str(m.run.player) + var_to_str(m.run.enemies)
	m.dust.append({"pos": Vector2(100, 100), "t": 0.0})
	m.dust_sprites(0.0)
	m.burst_sprites(0.0)
	eq(var_to_str(m.run.player) + var_to_str(m.run.enemies), state, "the effects never touch the run")
	level = m.run.level()
	m.run.player["pos"] = level.stand_pos(level.goal.x, level.goal.y, m.run.player["size"])
	m._play(1.0 / 60.0, idle)
	check(m.dust.is_empty() and m.bursts.is_empty(), "effects do not carry into the next level")
	m._finish(m.lost)
	m.free()


## The tire squeal of machine 3 stays brief and under the engine: fast slides
## repeat it, so a long loud one would drown everything else out.
func test_machine_3_skid_short_and_soft() -> void:
	var stream: AudioStreamWAV = Sound.skid()
	eq(stream.loop_mode, AudioStreamWAV.LOOP_DISABLED, "still a one-shot")
	var seconds := float(stream.data.size()) / 2.0 / Sound.RATE
	check(seconds <= 0.25, "a skid is brief (%.2f s)" % seconds)
	var peak := 0
	for i in stream.data.size() / 2:
		peak = maxi(peak, absi(stream.data.decode_s16(i * 2)))
	check(peak > 3000 and peak <= 14000, "audible but under the engine (peak %d)" % peak)


# ------------------------------------------------------- cutscenes: their sound

## The intro's cues beyond the thunder: a blip for every character of Pac-Man's
## lines, and the power-up note when the lightning reaches his machine - each
## once, and all silent after a skip.
func test_cutscene_intro_audio() -> void:
	var c = Node2D.new()
	c.set_script(CutsceneIntro)
	c.setup(ThemeDB.fallback_font)
	# Nine seconds in: inside the surge, but its end (and the machine) is not
	# reached yet - and nobody has spoken.
	for i in 180:
		c._process(0.05)
	eq(c.seq.current(), "surge", "nine seconds in: the surge")
	check(not c.power_played, "the power-up cue waits for the machine to be reached")
	eq(c.talk_played, 0, "and no speech before Pac-Man's lines")
	for i in 10:
		c._process(0.05)                # past SURGE_RUN_END, once and only once
	check(c.power_played, "the power-up cue sounds when the lightning arrives")
	# The swap itself stays quiet; speech begins with the free beat.
	for i in 130:                       # to t = 16 s: the first line has not begun
		c._process(0.05)
	eq(c.talk_played, 0, "the soul swap says nothing")
	var want := 0
	for text in [CutsceneIntro.SAY_FREE, CutsceneIntro.SAY_LAUGH]:
		for ch in text:
			if ch != " ":
				want += 1
	for i in 90:                        # the whole free beat, line and laugh typed
		c._process(0.05)
	eq(c.talk_played, want, "one blip for every character typed, spaces aside")
	check(not c.done, "the cutscene still runs on after its cues")
	c.free()
	# A fresh run, skipped mid-speech: everything falls silent at once.
	c = Node2D.new()
	c.set_script(CutsceneIntro)
	c.setup(ThemeDB.fallback_font)
	for i in 340:                       # t ~ 17 s: Pac-Man is talking
		c._process(0.05)
	check(c.talk_played > 0, "mid-line the blips are running")
	var heard: int = c.talk_played
	c.skip()
	check(c.done and not c.audio_on, "a skip silences every cue")
	for i in 10:
		c._process(0.05)
	eq(c.talk_played, heard, "and nothing sounds after the skip")
	c.free()


## The escape's cues: Pac-Man's line blips out character by character and the
## machine he reaches wakes with its own note - each once, silent after a skip.
func test_cutscene_escape_audio() -> void:
	var c = Node2D.new()
	c.set_script(CutsceneEscape)
	c.setup(ThemeDB.fallback_font, 0, 0, 1)
	for i in 19:                        # 0.95 s: the bubble has not opened yet
		c._process(0.05)
	eq(c.talk_played, 0, "before the bubble opens nobody talks")
	var want := 0
	for ch in c.line:
		if ch != " ":
			want += 1
	for i in 45:                        # through the whole typed line
		c._process(0.05)
	eq(c.talk_played, want, "one blip for every character of his line")
	check(not c.activation_played, "the far machine is still asleep on the way")
	for i in 120:                       # to t ~ 9.2 s: Pac-Man reaches it
		c._process(0.05)
	check(c.activation_played, "the wake cue sounds as he arrives and it powers on")
	var steps := 0
	while not c.done and steps < 400:   # left alone it ends by itself
		c._process(0.05)
		steps += 1
	check(c.done and c.activation_played, "and the cue has rung exactly once by the end")
	eq(c.talk_played, want, "the line never blips again on the way out")
	c.free()
	# Skipped mid-line: silent at once.
	c = Node2D.new()
	c.set_script(CutsceneEscape)
	c.setup(ThemeDB.fallback_font, 0, 0, 1)
	for i in 50:                        # t = 2.5 s: the line has been sounding
		c._process(0.05)
	check(c.talk_played > 0, "the blips ran with the bubble")
	var heard: int = c.talk_played
	c.skip()
	check(c.done and not c.audio_on, "a skip silences every cue")
	for i in 10:
		c._process(0.05)
	eq(c.talk_played, heard, "and nothing sounds after the skip")
	c.free()


# ------------------------------------------------------------------ machine 4: SPACE

const SPACE_DT := 1.0 / 60.0        ## the fixed tick every space test steps with


## Steps `run` `ticks` times with the same input; every event in order.
func _space_fly(run, input: Dictionary, ticks: int) -> Array:
	var events := []
	for i in ticks:
		events.append_array(run.step(SPACE_DT, input))
	return events


## A whole run flown by the demo pilot: {run, events, ticks}.
func _space_self_play(seed: int, opts := {}) -> Dictionary:
	var run = SpaceRun.standard(seed, opts)
	var pilot = SpacePilot.new(run)
	var events := []
	var ticks := 0
	while run.outcome == SpaceRun.Outcome.PLAYING and ticks < 60 * 180:
		events.append_array(run.step(SPACE_DT, pilot.input()))
		ticks += 1
	return {"run": run, "events": events, "ticks": ticks}


func _space_keys(held: Array = []) -> Dictionary:
	var keys := {"left": false, "right": false, "up": false, "down": false, "fire": false}
	for k in held:
		keys[k] = true
	return keys


func _machine_4(held: Dictionary = {}) -> Dictionary:
	var m = load(Registry.scene_for(3)).instantiate()
	var got := {"won": 0, "lost": 0, "quit": 0}
	m.won.connect(func() -> void: got["won"] += 1)
	m.lost.connect(func() -> void: got["lost"] += 1)
	m.quit_to_arcade.connect(func() -> void: got["quit"] += 1)
	m.keys_down = func(key: int) -> bool: return held.has(key)
	return {"m": m, "got": got, "held": held}


func test_registry_machine_4() -> void:
	check(Registry.is_built(3), "machine 4 is built")
	eq(Registry.entry(3)["id"], "space", "machine 4 is the space machine")
	eq(Registry.entry(3)["name"], "SPACE", "the marquee reads SPACE")
	eq(Registry.index_of("space"), 3, "SPACE stands at registry index 3")
	eq(Registry.scene_for(3), "res://scenes/machines/machine_4.tscn", "registry scene of machine 4")
	eq(Registry.scene_for(3, true), "res://scenes/machines/machine_4.tscn",
			"no placeholder for a built machine")
	check(ResourceLoader.exists(Registry.scene_for(3)), "the machine 4 scene exists")
	for i in range(4, Registry.count()):
		check(not Registry.is_built(i), "machine %d is still not built" % (i + 1))
	eq(Registry.index_of("racing"), 2, "RACING keeps its place")
	eq(Registry.index_of("fighter"), 4, "FIGHTER keeps its place")
	# The registry keeps its order; the story just stops before machine 4 for now.
	var p = Progress.new()
	p.pieces = Registry.STORY_COUNT
	var step := Flow.next_step(p)
	eq(step["go"], Flow.GO_END, "after RACING the story ends for now")
	var ctx := Registry.context(3, true)
	eq(ctx["name"], "SPACE", "its context names it")
	eq(ctx["difficulty"], 4, "fourth in difficulty")


func test_space_course_layout() -> void:
	var r = SpaceRun.standard(1)
	var maze = Maze.standard()
	check(SpaceRun.TILE >= 40, "tiles are at least 40 px")
	eq(r.width_tiles, maze.width, "the course is the maze's width")
	eq(r.height_tiles, maze.height * 2, "and two full maze lengths tall")
	check(SpaceRun.SHIP_SIZE.x < SpaceRun.TILE and SpaceRun.SHIP_SIZE.y < SpaceRun.TILE,
			"Neon's body fits a corridor")
	eq(SpaceRun.CRACK_HP, SpaceArt.CRACK_HP, "cracked rocks take the hits the art paints")
	eq(SpaceRun.HAZARD_KINDS, SpaceArt.HAZARD_KINDS, "hazards are the kinds the art draws")
	# Both sections are machine 1's maze, tile for tile, but for the seam doors,
	# the exits and the cracked rocks (which are maze walls).
	var differ := 0
	for section in 2:
		var base: int = (1 - section) * maze.height
		for ty in maze.height:
			for tx in maze.width:
				var wy: int = base + ty
				if (wy == maze.height - 1 or wy == maze.height) and SpaceRun.SEAM_DOORS.has(tx):
					continue
				if wy == 0 and SpaceRun.EXIT_COLUMNS.has(tx):
					continue
				var maze_open: bool = maze.walkable(ty * maze.width + tx, Maze.WALK_CORRIDOR)
				if maze_open == r.solid(tx, wy):
					differ += 1
	eq(differ, 0, "both sections are the standard maze layout")
	eq(Maze.standard().total_pellets, maze.total_pellets, "machine 1's own maze is untouched")
	for tx in SpaceRun.SEAM_DOORS:
		check(not r.solid(tx, maze.height - 1) and not r.solid(tx, maze.height), "seam door at %d" % tx)
	eq(r.checkpoint_y, float(maze.height * SpaceRun.TILE), "the checkpoint is the seam")
	for tx in SpaceRun.EXIT_COLUMNS:
		check(not r.solid(tx, 0), "exit at column %d" % tx)
	eq(r.finish_y, 0.0, "the course ends at its top edge")
	var tunnels := []
	for ty in r.height_tiles:
		if r.is_tunnel_row(ty):
			tunnels.append(ty)
	eq(tunnels, [12, 12 + maze.height], "each section keeps its wrap tunnel")
	check(not r.box_hits(r.start_pos), "Neon starts in open sky")
	check(r.start_pos.y > r.checkpoint_y, "in the bottom section")
	check(not r.box_hits(r.checkpoint_pos) and r.checkpoint_pos.y < r.checkpoint_y,
			"the checkpoint's respawn spot is open sky just past the seam")
	# The cracked rocks: dealt by the seed, standing between two open lanes.
	eq(r.rocks_left(), SpaceRun.CRACKED_COUNT, "the course holds its cracked rocks")
	for t in r.rock_tiles():
		check(r.solid(t.x, t.y) and r.is_rock(t.x, t.y), "a cracked rock is solid until broken")
		eq(r.rock_hp(t.x, t.y), SpaceRun.CRACK_HP, "and whole at the start")
		check(not r.solid(t.x, t.y - 1) and not r.solid(t.x, t.y + 1), "with open lanes above and below")
	eq(SpaceRun.standard(5).rock_tiles(), SpaceRun.standard(5).rock_tiles(), "the same seed deals the same rocks")
	check(SpaceRun.standard(5).rock_tiles() != SpaceRun.standard(6).rock_tiles(), "another seed deals others")
	# The way up is open from the start without breaking a single rock.
	var pilot = SpacePilot.new(r)
	var s: Vector2i = r.tile_of(r.start_pos)
	var from_start: PackedInt32Array = pilot._bfs(s.y * r.width_tiles + s.x)
	var out := false
	for tx in SpaceRun.EXIT_COLUMNS:
		out = out or from_start[tx] >= 0
	check(out, "open sky leads from the start to an exit")


func test_space_controls_and_bounds() -> void:
	var pairs := [[KEY_A, "left"], [KEY_LEFT, "left"], [KEY_D, "right"], [KEY_RIGHT, "right"],
			[KEY_W, "up"], [KEY_UP, "up"], [KEY_S, "down"], [KEY_DOWN, "down"], [KEY_SPACE, "fire"]]
	for pair in pairs:
		var keys: Dictionary = Machine4.read_keys(func(k: int) -> bool: return k == pair[0])
		var want := _space_keys([pair[1]])
		eq(keys, want, "key %d means %s and nothing else" % [pair[0], pair[1]])
	eq(Machine4.read_keys(func(k: int) -> bool: return k == KEY_ENTER), _space_keys(), "other keys do nothing")
	# Eight ways, all at the same speed (open space, where nothing is in the way).
	var r = SpaceRun.standard(1)
	var from := Vector2(560, -120)
	var ways := {["up"]: Vector2.UP, ["down"]: Vector2.DOWN, ["left"]: Vector2.LEFT, ["right"]: Vector2.RIGHT,
			["up", "left"]: Vector2(-1, -1), ["up", "right"]: Vector2(1, -1),
			["down", "left"]: Vector2(-1, 1), ["down", "right"]: Vector2(1, 1)}
	for held in ways:
		var dir := SpaceRun.input_dir(_space_keys(held))
		about(dir, ways[held].normalized(), "%s flies %s" % [held, ways[held]], 0.0001)
		var moved: Dictionary = r.move_body(from, dir, SPACE_DT)
		roughly(moved["pos"].distance_to(from), SpaceRun.SPEED * SPACE_DT, "%s at full speed" % [held], 0.001)
		check(not moved["blocked"], "%s: nothing in the way" % [held])
	eq(SpaceRun.input_dir(_space_keys(["left", "right"])), Vector2.ZERO, "left and right cancel")
	eq(SpaceRun.input_dir(_space_keys(["up", "down", "fire"])), Vector2.ZERO, "so do up and down")
	# The run flies Neon by just these rules: right along the start corridor.
	var start: Vector2 = r.neon["pos"]
	var ev := _space_fly(r, _space_keys(["right"]), 10)
	about(r.neon["pos"], start + Vector2(SpaceRun.SPEED * SPACE_DT * 10.0, 0.0), "the run flies him right", 0.01)
	check(not ev.has("bump"), "along open sky without a scrape")
	# The bounds: the ceiling over open space, its sides, the course's floor.
	var top: Dictionary = {"pos": Vector2(560, r.ceiling_y + 2.0)}
	for i in 20:
		top["pos"] = r.move_body(top["pos"], Vector2.UP, SPACE_DT)["pos"]
	eq(top["pos"].y, r.ceiling_y, "never above the ceiling")
	var side := Vector2(30, -120)
	for i in 30:
		side = r.move_body(side, Vector2.LEFT, SPACE_DT)["pos"]
	roughly(side.x, SpaceRun.SHIP_SIZE.x * 0.5, "nor past the course's side in open space", 0.001)
	var floor_pos: Vector2 = r.start_pos
	for i in 30:
		floor_pos = r.move_body(floor_pos, Vector2.DOWN, SPACE_DT)["pos"]
		check(not r.box_hits(floor_pos), "the floor holds")
	roughly(floor_pos.y, (r.height_tiles - 1) * SpaceRun.TILE - SpaceRun.SHIP_SIZE.y * 0.5,
			"flush on the course's bottom wall", 0.001)


func test_space_wall_collision() -> void:
	var r = SpaceRun.standard(1)
	var g0: float = r.gap
	var ev := []
	for i in 20:
		ev.append_array(r.step(SPACE_DT, _space_keys(["up"])))
		check(not r.box_hits(r.neon["pos"]), "never inside an asteroid (tick %d)" % i)
	roughly(r.neon["pos"].y, (r.height_tiles - 2) * SpaceRun.TILE + SpaceRun.SHIP_SIZE.y * 0.5,
			"pushed up into the wall over the start he stops flush under it", 0.001)
	eq(ev.count("bump"), 1, "and scrapes it once")
	roughly(r.gap, g0 + SpaceRun.WALL_GAP + SpaceRun.FLEE_RATE * SPACE_DT * 20.0, "which widens the gap", 0.001)
	ev = _space_fly(r, _space_keys(["up"]), 60)
	check(ev.count("bump") <= int(ceil(60.0 * SPACE_DT / SpaceRun.BUMP_COOLDOWN)),
			"held there, it scrapes at most once a cooldown")
	# Into a lane a little off its middle: he slides round the corner, no scrape.
	var c = SpaceRun.standard(1)
	var lane: Vector2 = c.tile_center(10, c.height_tiles - 2)
	c.neon["pos"] = lane + Vector2(10.0, 0.0)
	ev = _space_fly(c, _space_keys(["up"]), 12)
	eq(ev.count("bump"), 0, "a clipped corner is slid round")
	check(absf(c.neon["pos"].x - lane.x) <= (SpaceRun.TILE - SpaceRun.SHIP_SIZE.x) * 0.5,
			"into the lane, as far as it needs")
	check(c.neon["pos"].x < lane.x + 10.0, "nudged toward its middle")
	check(c.neon["pos"].y < (c.height_tiles - 2) * SpaceRun.TILE, "and up it")
	check(not c.box_hits(c.neon["pos"]), "never inside the rock")
	# Whatever the keys do, he is never inside rock.
	var w = SpaceRun.standard(2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var inside := 0
	var held := []
	for i in 1800:
		if i % 15 == 0:
			held = []
			for k in ["left", "right", "up", "down", "fire"]:
				if rng.randf() < 0.4:
					held.append(k)
		w.step(SPACE_DT, _space_keys(held))
		if w.box_hits(w.neon["pos"]):
			inside += 1
		if w.outcome != SpaceRun.Outcome.PLAYING:
			break
	eq(inside, 0, "thirty seconds of wild keys never put him inside an asteroid")


func test_space_tunnel_wrap() -> void:
	var r = SpaceRun.standard(1)
	r.neon["pos"] = r.tile_center(1, 43)
	var wrapped := false
	for i in 30:
		r.step(SPACE_DT, _space_keys(["left"]))
		check(not r.box_hits(r.neon["pos"]), "through the tunnel in open sky")
		wrapped = wrapped or r.neon["pos"].x > r.world_w * 0.5
	check(wrapped, "out of the left edge, in again on the right")
	check(r.neon["pos"].x >= 0.0 and r.neon["pos"].x < r.world_w, "always inside the course's width")
	var s = SpaceRun.standard(1)
	s.neon["pos"] = s.tile_center(1, 60)
	_space_fly(s, _space_keys(["left"]), 30)
	roughly(s.neon["pos"].x, SpaceRun.TILE + SpaceRun.SHIP_SIZE.x * 0.5, "a row without a tunnel is walled", 0.001)


func test_space_cracked_rocks() -> void:
	var r = SpaceRun.standard(1)
	var rock: Vector2i = r.rock_tiles()[0]
	var below: Vector2 = r.tile_center(rock.x, rock.y + 1)
	r.neon["pos"] = below
	_space_fly(r, _space_keys(["up"]), 20)
	roughly(r.neon["pos"].y, (rock.y + 1) * SpaceRun.TILE + SpaceRun.SHIP_SIZE.y * 0.5,
			"a whole cracked rock stops him like any asteroid", 0.001)
	eq(r.rock_hp(rock.x, rock.y), SpaceRun.CRACK_HP, "flying into it does not chip it")
	var hits := 0
	var hp := []
	var ticks := 0
	var broken := false
	while not broken and ticks < 300:
		for e in r.step(SPACE_DT, _space_keys(["fire"])):
			if e == "rock_hit":
				hits += 1
				hp.append(r.rock_hp(rock.x, rock.y))
			broken = broken or e == "rock_broken"
		ticks += 1
	check(broken, "shots break it")
	eq(hits, SpaceRun.CRACK_HP, "in exactly CRACK_HP hits")
	eq(hp, [2, 1, 0], "each hit chips one off")
	check(not r.solid(rock.x, rock.y) and not r.is_rock(rock.x, rock.y), "then the way is open sky")
	eq(r.rocks_broken(), 1, "one broken")
	eq(r.rocks_left(), SpaceRun.CRACKED_COUNT - 1, "the rest still stand")
	_space_fly(r, _space_keys(["up"]), 20)
	check(r.neon["pos"].y < rock.y * SpaceRun.TILE + SpaceRun.TILE * 0.5, "and he flies through the gap")
	# A solid wall takes any number of shots and stays.
	var s = SpaceRun.standard(1)
	var wall: Vector2i = s.tile_of(s.start_pos) + Vector2i(0, -1)
	check(s.solid(wall.x, wall.y) and not s.is_rock(wall.x, wall.y), "a plain wall over the start")
	var walls := 0
	for ty in s.height_tiles:
		for tx in s.width_tiles:
			walls += 1 if s.solid(tx, ty) else 0
	var ev := _space_fly(s, _space_keys(["fire"]), 180)
	check(ev.count("shot") >= 10, "shots fly")
	eq(ev.count("rock_hit") + ev.count("rock_broken"), 0, "but a solid wall is not chipped")
	var after := 0
	for ty in s.height_tiles:
		for tx in s.width_tiles:
			after += 1 if s.solid(tx, ty) else 0
	eq(after, walls, "and not one asteroid is gone")
	check(s.bullets.size() <= SpaceRun.MAX_BULLETS, "shots in the air stay bounded")


func test_space_pellets_gap() -> void:
	var r = SpaceRun.standard(1)
	var g0: float = r.gap
	r.pellets.append({"pos": r.neon["pos"], "big": false})
	var ev: Array = r.step(SPACE_DT, {})
	check(ev.has("pellet"), "a pellet-star is collected")
	roughly(r.gap, g0 + SpaceRun.FLEE_RATE * SPACE_DT - SpaceRun.PELLET_CLOSE, "it closes the gap", 0.001)
	var g1: float = r.gap
	r.pellets.append({"pos": r.neon["pos"], "big": true})
	ev = r.step(SPACE_DT, {})
	check(ev.has("power"), "a large one too")
	roughly(r.gap, g1 + SpaceRun.FLEE_RATE * SPACE_DT - SpaceRun.POWER_CLOSE, "it closes the gap more", 0.001)
	check(SpaceRun.POWER_CLOSE > SpaceRun.PELLET_CLOSE, "large beats small")
	eq(r.pellets.size(), 0, "both are gone")
	r.pellets.append({"pos": r.neon["pos"] + Vector2(-200, 0), "big": false})
	var g2: float = r.gap
	r.step(SPACE_DT, {})
	eq(r.pellets.size(), 1, "one out of reach stays")
	check(r.gap > g2, "and the gap keeps growing as Pac-Man flees")
	eq(r.hud_info()["left"], "GAP %d" % int(ceil(r.gap)), "the HUD shows the gap")
	# Pac-Man drops them into open lanes ahead, never just over Neon's head.
	var d = SpaceRun.standard(3)
	_space_fly(d, {}, 180)
	check(d.pellets.size() >= 2, "Pac-Man drops pellet-stars as he flees")
	for p in d.pellets:
		var t: Vector2i = d.tile_of(p["pos"])
		check(not d.solid(t.x, t.y), "into open sky")
		check(t.y <= d.tile_of(d.neon["pos"]).y - SpaceRun.DROP_CLEAR, "ahead of Neon")
	roughly(d.gap, SpaceRun.GAP_START + SpaceRun.FLEE_RATE * 3.0, "idle, the gap only grows", 0.01)


func test_space_hazards_lives() -> void:
	var r = SpaceRun.standard(1)
	check(not r.invulnerable(), "no shield at the start")
	r.hazards.append({"pos": r.neon["pos"], "kind": "mine", "age": 0.0})
	var ev: Array = r.step(SPACE_DT, {})
	check(ev.has("hit") and ev.has("respawn"), "a hazard hits")
	eq(r.lives, SpaceRun.LIVES - 1, "and costs one life")
	eq(r.neon["pos"], r.start_pos, "back at the start, the last checkpoint")
	check(r.invulnerable(), "with a brief shield")
	for i in 10:
		r.hazards.append({"pos": r.neon["pos"], "kind": "rock", "age": 0.0})
		ev = r.step(SPACE_DT, {})
		check(not ev.has("hit"), "no second hit in the ticks right after (%d)" % i)
	eq(r.lives, SpaceRun.LIVES - 1, "one collision never drains two lives")
	r.hazards.clear()
	_space_fly(r, {}, int(SpaceRun.INVULN_TIME / SPACE_DT) + 1)
	check(not r.invulnerable(), "the shield wears off")
	r.hazards.clear()
	r.hazards.append({"pos": r.neon["pos"], "kind": "comet", "age": 0.0})
	ev = r.step(SPACE_DT, {})
	eq(r.lives, SpaceRun.LIVES - 2, "then a hazard hits again")
	r.hazards.clear()
	_space_fly(r, {}, int(SpaceRun.INVULN_TIME / SPACE_DT) + 1)
	r.hazards.clear()
	r.hazards.append({"pos": r.neon["pos"], "kind": "spark", "age": 0.0})
	ev = r.step(SPACE_DT, {})
	eq(r.lives, 0, "the last life goes")
	eq(r.outcome, SpaceRun.Outcome.LOST, "and the run is lost")
	eq(ev.count("lost"), 1, "lost once")
	check(not ev.has("respawn") and not r.escaped, "no respawn, and not an escape")
	var later := _space_fly(r, _space_keys(["up", "fire"]), 120)
	eq(later, [], "nothing more happens")
	eq(r.lives, 0, "no life below zero")
	# A shot pops a hazard falling down the lane at him.
	var s = SpaceRun.standard(1)
	s.neon["pos"] = s.tile_center(10, s.height_tiles - 3)
	s.hazards.append({"pos": s.tile_center(10, s.height_tiles - 5), "kind": "rock", "age": 0.0})
	ev = _space_fly(s, _space_keys(["fire"]), 20)
	check(ev.has("hazard_shot"), "a shot pops a falling hazard")
	eq(s.lives, SpaceRun.LIVES, "before it can touch him")
	# One falling onto an asteroid bursts there.
	var b = SpaceRun.standard(1)
	b.hazards.append({"pos": b.tile_center(3, b.height_tiles - 2), "kind": "mine", "age": 0.0})
	ev = _space_fly(b, {}, 30)
	check(ev.has("hazard_burst"), "a hazard bursts on the rock below it")
	eq(b.hazards.size(), 0, "and is gone")
	# What Pac-Man drops stays bounded.
	var d = SpaceRun.standard(2)
	var over := 0
	for i in 3600:
		d.step(SPACE_DT, _space_keys(["fire"]))
		if d.hazards.size() > SpaceRun.MAX_HAZARDS or d.pellets.size() > SpaceRun.MAX_PELLETS \
				or d.bullets.size() > SpaceRun.MAX_BULLETS:
			over += 1
		for h in d.hazards:
			if float(h["age"]) >= SpaceRun.HAZARD_LIFE:
				over += 1
		if d.outcome != SpaceRun.Outcome.PLAYING:
			break
	eq(over, 0, "a minute of drops never goes over the bounds")


func test_space_checkpoint_respawn() -> void:
	var r = SpaceRun.standard(1)
	check(not r.checkpoint_reached, "not reached at the start")
	eq(r.sector(), 1, "sector 1")
	check(r.hud_info()["right"].contains("SECTOR 1/2"), "the HUD says so")
	r.neon["pos"] = r.tile_center(SpaceRun.SEAM_DOORS[0], r.height_tiles / 2 + 1)
	var ev := _space_fly(r, _space_keys(["up"]), 20)
	eq(ev.count("checkpoint"), 1, "flying up through the seam door reaches the checkpoint")
	check(r.checkpoint_reached and r.neon["pos"].y < r.checkpoint_y, "once past the seam")
	eq(r.sector(), 2, "sector 2")
	eq(r.respawn_pos(), r.checkpoint_pos, "a lost life now starts at the checkpoint")
	check(r.hud_info()["right"].contains("SECTOR 2/2") and r.hud_info()["right"].contains("CHECKPOINT OK"),
			"the HUD shows the checkpoint reached")
	ev = _space_fly(r, _space_keys(["down"]), 20)
	ev.append_array(_space_fly(r, _space_keys(["up"]), 20))
	eq(ev.count("checkpoint"), 0, "crossing again counts nothing")
	r.hazards.append({"pos": r.neon["pos"], "kind": "mine", "age": 0.0})
	ev = r.step(SPACE_DT, {})
	check(ev.has("respawn"), "hit after the checkpoint")
	eq(r.neon["pos"], r.checkpoint_pos, "he is put back at the checkpoint, not the start")
	check(r.checkpoint_reached, "which stays reached")


func test_space_capture_three_hits() -> void:
	var r = SpaceRun.standard(1)
	r.gap = 20.0
	r.pellets.append({"pos": r.neon["pos"], "big": false})
	var ev: Array = r.step(SPACE_DT, {})
	check(ev.has("capture"), "the gap reaching zero starts the capture")
	check(r.capture and r.gap == 0.0, "caught up")
	eq(r.outcome, SpaceRun.Outcome.PLAYING, "nothing is won yet")
	eq(r.hud_info()["left"], "CAPTURE  HITS 0/3", "the HUD shows the capture")
	eq(r.hud_info()["banner"], "CAPTURE!", "with a banner")
	ev = _space_fly(r, {}, 180)
	eq(r.gap, 0.0, "the gap stays closed")
	eq(r.pellets.size(), 0, "and Pac-Man drops nothing more")
	roughly(r.neon["pos"].y - r.pac["pos"].y, SpaceRun.CAPTURE_LEAD, "he hovers in sight just ahead", 0.001)
	check(not ev.has("capture"), "the capture starts once")
	# Up in open space, the pilot lines up under him and the held gun hits.
	r.neon["pos"] = Vector2(r.world_w * 0.5, -100.0)
	var pilot = SpacePilot.new(r)
	var hit_times := []
	var outcome_at_hits := []
	var wins := 0
	var ticks := 0
	while r.outcome == SpaceRun.Outcome.PLAYING and ticks < 3600:
		for e in r.step(SPACE_DT, pilot.input()):
			if e == "pac_hit":
				hit_times.append(r.time)
				outcome_at_hits.append(r.outcome)
			if e == "won":
				wins += 1
		ticks += 1
		var lead: float = r.neon["pos"].y - r.pac["pos"].y
		if absf(lead - SpaceRun.CAPTURE_LEAD) > 0.01:
			check(false, "Pac-Man stays on screen, just ahead")
	eq(hit_times.size(), 3, "exactly three hits")
	eq(outcome_at_hits, [SpaceRun.Outcome.PLAYING, SpaceRun.Outcome.PLAYING, SpaceRun.Outcome.WON],
			"one and two hits do not catch him; the third does")
	eq(wins, 1, "won once")
	eq(r.pac_hits, SpaceRun.PAC_HITS, "PAC_HITS hits")
	for i in range(1, hit_times.size()):
		check(hit_times[i] - hit_times[i - 1] >= SpaceRun.PAC_INVULN - 0.0001, "hits are spaced out")
	eq(_space_fly(r, _space_keys(["fire"]), 60), [], "nothing after the win")
	eq(r.pac_hits, SpaceRun.PAC_HITS, "no fourth hit")


func test_space_course_end() -> void:
	var a = SpaceRun.standard(1)
	a.gap = SpaceRun.ESCAPE_THRESHOLD + 50.0
	a.neon["pos"] = a.tile_center(SpaceRun.EXIT_COLUMNS[1], 0)
	var ev := _space_fly(a, _space_keys(["up"]), 60)
	eq(a.outcome, SpaceRun.Outcome.LOST, "out of the top with the gap too big: lost")
	check(a.escaped, "because Pac-Man escaped")
	eq(ev.count("lost"), 1, "lost once")
	eq(ev.count("escaped"), 1, "escaped once")
	check(not ev.has("capture") and not ev.has("won"), "no capture, no win")
	eq(_space_fly(a, _space_keys(["up", "fire"]), 60), [], "and nothing after it")
	var b = SpaceRun.standard(1)
	b.gap = SpaceRun.ESCAPE_THRESHOLD - 50.0
	b.neon["pos"] = b.tile_center(SpaceRun.EXIT_COLUMNS[1], 0)
	ev = _space_fly(b, _space_keys(["up"]), 60)
	eq(ev.count("capture"), 1, "close enough at the top: he is cornered there")
	eq(b.outcome, SpaceRun.Outcome.PLAYING, "and the capture goes on")
	var c = SpaceRun.standard(1)
	c.gap = SpaceRun.GAP_LIMIT - 0.05
	ev = _space_fly(c, {}, 10)
	check(c.outcome == SpaceRun.Outcome.LOST and c.escaped, "a gap grown past GAP_LIMIT: he is gone")
	eq(ev.count("lost"), 1, "lost once")


func test_space_replay_and_demo() -> void:
	var logs := []
	var ends := []
	for k in 2:
		var r = SpaceRun.standard(4)
		var pilot = SpacePilot.new(r)
		var log := []
		for i in 900:
			log.append_array(r.step(SPACE_DT, pilot.input()))
		logs.append(log)
		ends.append([r.neon["pos"], r.gap, r.rock_tiles(), r.pellets.size(), r.time])
	eq(logs[0], logs[1], "the same seed flies the same run, event for event")
	eq(ends[0], ends[1], "to the same place")
	var keys := []
	for k in 2:
		var r = SpaceRun.standard(9)
		for i in 600:
			var held := ["fire"]
			held.append(["left", "right", "up", "down"][(i / 40) % 4])
			r.step(SPACE_DT, _space_keys(held))
		keys.append([r.neon["pos"], r.gap, r.bullets.size(), r.rocks_left()])
	eq(keys[0], keys[1], "the same keys replay the same run")
	# The demo pilot catches Pac-Man by itself, run after run.
	for seed in [1, 2, 7]:
		var o := _space_self_play(seed)
		var r = o["run"]
		var ev: Array = o["events"]
		eq(r.outcome, SpaceRun.Outcome.WON, "seed %d: the demo wins" % seed)
		check(r.checkpoint_reached, "seed %d: through both sections" % seed)
		eq(ev.count("capture"), 1, "seed %d: one capture" % seed)
		eq(ev.count("pac_hit"), SpaceRun.PAC_HITS, "seed %d: three hits" % seed)
		check(ev.find("capture") >= 0 and ev.find("capture") < ev.find("pac_hit"),
				"seed %d: hits only after the capture" % seed)
		eq([ev.count("won"), ev.count("lost")], [1, 0], "seed %d: won once, never lost" % seed)
		check(r.lives > 0, "seed %d: with a ship left" % seed)
		check(o["ticks"] < 60 * 90, "seed %d: in good time (%.1f s)" % [seed, r.time])
	# The escape demo: Pac-Man starts too far ahead and gets away at the top.
	var e := _space_self_play(1, {"gap_start": Machine4.ESCAPE_GAP})
	eq(e["run"].outcome, SpaceRun.Outcome.LOST, "the escape demo is lost")
	check(e["run"].escaped and e["run"].lives > 0, "because Pac-Man got away, not for lives")
	check(e["run"].checkpoint_reached and e["run"].neon["pos"].y < e["run"].finish_y,
			"at the course's end")
	eq([e["events"].count("lost"), e["events"].count("won"), e["events"].count("capture")], [1, 0, 0],
			"lost once, no capture")


func test_space_hud() -> void:
	var r = SpaceRun.standard(1)
	var info: Dictionary = r.hud_info()
	for k in ["title", "left", "right", "lives", "progress", "pac_progress", "banner", "banner_sub"]:
		check(info.has(k), "the HUD has %s" % k)
	eq(info["title"], "ASTEROID RUN", "the title")
	eq(info["lives"], SpaceRun.LIVES, "three lives")
	eq(info["progress"], 0.0, "no progress at the start")
	check(info["pac_progress"] > info["progress"], "Pac-Man's mark rides ahead")
	eq(info["banner"], "CATCH PAC-MAN", "the opening banner")
	# Every word the run ever shows is plain English capitals.
	var o = SpaceRun.standard(2)
	var pilot = SpacePilot.new(o)
	var words := {}
	var last := 0.0
	var climbs := true
	while o.outcome == SpaceRun.Outcome.PLAYING:
		o.step(SPACE_DT, pilot.input())
		var i: Dictionary = o.hud_info()
		for k in ["title", "left", "right", "banner", "banner_sub"]:
			if i.has(k):
				words[str(i[k])] = true
		if o.checkpoint_reached and i["progress"] < 0.45:
			climbs = false
		last = i["progress"]
	eq(last, 1.0, "progress is full at the course's end")
	check(climbs, "past the checkpoint the gauge stays above the middle")
	for w in words:
		var plain := true
		for ch in String(w):
			plain = plain and ch.unicode_at(0) < 128 and ch == ch.to_upper()
		check(plain, "plain English capitals: %s" % w)
	check(words.has("CHECKPOINT") and words.has("CAPTURE!") and words.has("CAUGHT!"), "the story's banners")


func test_machine_4_scene() -> void:
	var s := _machine_4()
	var m = s["m"]
	var got: Dictionary = s["got"]
	check(m.get_script() == Machine4, "the registry scene runs the machine 4 script")
	check(m.has_signal("won") and m.has_signal("lost") and m.has_signal("quit_to_arcade"),
			"machine 4 follows the machine interface")
	check(m.run == null, "nothing flies before start")
	m._process(SPACE_DT)
	eq(got["won"] + got["lost"] + got["quit"], 0, "and nothing is signalled")
	# Demo: the pilot flies the seeded course and catches Pac-Man, once.
	m.run_seed = 1
	m.start(Registry.context(3, true))
	eq(m.context["name"], "SPACE", "started with its context")
	check(m.pilot != null, "a demo start has the pilot at the keys")
	var frames := 0
	while got["won"] + got["lost"] + got["quit"] == 0 and frames < 60 * 120:
		m._process(SPACE_DT)
		frames += 1
	eq(got, {"won": 1, "lost": 0, "quit": 0}, "the demo wins by itself, once")
	var logic := _space_self_play(1)
	eq(frames, logic["ticks"], "one frame at 60 a second is one tick")
	eq(m.run.neon["pos"], logic["run"].neon["pos"], "the scene flies the very run the logic flies alone")
	check(m.done, "the machine is done")
	var t: float = m.run.time
	for i in 60:
		m._process(SPACE_DT)
	eq(m.run.time, t, "the run does not go on")
	m._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	m._finish(m.lost)
	eq(got["won"] + got["lost"] + got["quit"], 1, "the machine only ever emits one signal")
	# A new start is a new run.
	m.start(Registry.context(3, false))
	eq(m.run.time, 0.0, "from the start")
	eq(m.run.neon["pos"], m.run.start_pos, "at the start")
	check(m.pilot == null, "with the keys to the player")
	m.free()
	# Nobody at the keys: Pac-Man gets clean away - lost, once.
	var q := _machine_4()
	q["m"].run_seed = 2
	q["m"].start(Registry.context(3, false))
	var qframes := 0
	while q["got"]["lost"] == 0 and qframes < 60 * 400:
		q["m"]._process(SPACE_DT)
		qframes += 1
	eq(q["got"], {"won": 0, "lost": 1, "quit": 0}, "idle, the run is lost once")
	check(q["m"].run.escaped, "because Pac-Man escaped")
	q["m"].free()
	# In the tree, as the app holds it: not standalone, crisp pixels, waiting
	# for its start. (It leaves the tree before flying, so this test makes no
	# sound: see test_machine_4_audio.)
	var holder := Node.new()
	root.add_child(holder)
	var v := _machine_4()
	holder.add_child(v["m"])
	check(not v["m"].standalone, "inside the game the machine is not standalone")
	eq(v["m"].texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "nearest-neighbour pixels")
	check(v["m"].run == null, "and it waits for start(context)")
	holder.remove_child(v["m"])
	holder.free()
	# The view keeps Neon low and Pac-Man ahead on screen.
	v["m"].run_seed = 7
	v["m"].start(Registry.context(3, true))
	var off_screen := 0
	var low := true
	while v["got"]["won"] + v["got"]["lost"] == 0 and v["m"].run.time < 120.0:
		v["m"]._process(SPACE_DT)
		var neon_at: Vector2 = v["m"].to_screen(v["m"].run.neon["pos"])
		var pac_at: Vector2 = v["m"].to_screen(v["m"].run.pac["pos"])
		low = low and absf(neon_at.y - Machine4.NEON_SCREEN_Y) <= 0.5 and neon_at.x > 0.0 \
				and neon_at.x < SpaceArt.SCREEN.x
		if pac_at.y < SpaceArt.HUD_HEIGHT or pac_at.y > neon_at.y or pac_at.x < 0.0 or pac_at.x > SpaceArt.SCREEN.x:
			off_screen += 1
	check(low, "Neon stays in the lower part of the view")
	eq(off_screen, 0, "Pac-Man stays on screen ahead of him")
	eq(v["got"]["won"], 1, "and is caught")
	var rocks: Array = v["m"].visible_rocks()
	check(rocks.size() > 0, "asteroids are in view")
	var tiles_ok := true
	for rock in rocks:
		tiles_ok = tiles_ok and rock["rect"].size == Vector2(SpaceRun.TILE, SpaceRun.TILE)
	check(tiles_ok, "each one tile big")
	v["m"].free()


func test_machine_4_quit() -> void:
	var s := _machine_4({KEY_W: true})
	var m = s["m"]
	var got: Dictionary = s["got"]
	m.start(Registry.context(3, false))
	for i in 30:
		m._process(SPACE_DT)
	m._unhandled_input(_key_event(false, false, KEY_ESCAPE))
	m._unhandled_input(_key_event(true, true, KEY_ESCAPE))
	m._unhandled_input(_key_event(true, false, KEY_ENTER))
	m._unhandled_input(_key_event(true, false, KEY_SPACE))
	eq(got["quit"], 0, "a release, a repeat or another key does not quit")
	check(not m.done, "the run is still on")
	m._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	eq(got["quit"], 1, "Escape quits to the arcade")
	check(m.done, "and the machine is done")
	m._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	eq(got["quit"], 1, "exactly once")
	var t: float = m.run.time
	for i in 120:
		m._process(SPACE_DT)
	eq(m.run.time, t, "the run stops with the machine")
	m._finish(m.won)
	m._finish(m.lost)
	eq(got["won"] + got["lost"], 0, "no win or loss after quitting")
	m.free()
	var d := _machine_4()
	d["m"].start(Registry.context(3, true))
	d["m"]._process(SPACE_DT)
	d["m"]._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	eq(d["got"], {"won": 0, "lost": 0, "quit": 1}, "a demo can be left with Escape too")
	d["m"].free()
	var e := _machine_4()
	e["m"]._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	eq(e["got"]["quit"], 1, "Escape before the start still leaves, once")
	e["m"].free()


func test_machine_4_flags_and_clock() -> void:
	eq(Machine4.demo_options([]), {"demo": false, "escape": false}, "no flag: a run to fly")
	eq(Machine4.demo_options(["--space-demo"]), {"demo": true, "escape": false}, "--space-demo")
	eq(Machine4.demo_options(["--space-escape"]), {"demo": true, "escape": true}, "--space-escape")
	eq(Machine4.demo_options(["--racing-demo", "--demo", "--step=4"]), {"demo": false, "escape": false},
			"other machines' flags mean nothing here")
	eq(Machine4.seed_option([]), -1, "no seed")
	eq(Machine4.seed_option(["--space-demo", "--space-seed=7", "--step=8"]), 7, "--space-seed=7")
	eq(Machine4.seed_option(["--space-seed=0"]), 0, "seed 0 is a seed")
	eq(Machine4.seed_option(["--space-seed=x"]), -1, "a seed that is no number is none")
	eq(Machine4.seed_option(["--space-seed=-3"]), -1, "nor a negative one")
	eq(Machine4.seed_option(["--racing-seed=5"]), -1, "the racing seed is not this one")
	eq(Machine4.step_option([]), 1, "one tick a frame")
	eq(Machine4.step_option(["--space-demo", "--step=8"]), 8, "--step=8")
	eq(Machine4.step_option(["--step=0"]), 1, "never fewer than one")
	eq(Machine4.step_option(["--step=x"]), 1, "nor nonsense")
	# Seeded, two machines fly the very same run.
	var a := _machine_4()
	var b := _machine_4()
	check(a["m"].run_seed < 0 and not a["m"].escape_demo, "flags are off unless standalone sets them")
	for x in [a, b]:
		x["m"].run_seed = 11
		x["m"].start(Registry.context(3, true))
		for i in 600:
			x["m"]._process(SPACE_DT)
	eq(a["m"].run.rock_tiles(), b["m"].run.rock_tiles(), "the same rocks")
	eq(a["m"].run.neon["pos"], b["m"].run.neon["pos"], "the same flight")
	eq(a["m"].run.gap, b["m"].run.gap, "the same gap")
	a["m"].free()
	b["m"].free()
	# The escape demo: Pac-Man starts out of reach; the run is lost, once.
	var e := _machine_4()
	e["m"].run_seed = 1
	e["m"].escape_demo = true
	e["m"].start(Registry.context(3, true))
	eq(e["m"].run.gap, Machine4.ESCAPE_GAP, "he starts ESCAPE_GAP ahead")
	var frames := 0
	while e["got"]["won"] + e["got"]["lost"] + e["got"]["quit"] == 0 and frames < 60 * 120:
		e["m"]._process(SPACE_DT)
		frames += 1
	eq(e["got"], {"won": 0, "lost": 1, "quit": 0}, "the escape demo is lost once")
	check(e["m"].run.escaped, "Pac-Man escaped")
	e["m"].free()
	# The clock runs in fixed ticks.
	var c := _machine_4()
	var m = c["m"]
	m.start(Registry.context(3, true))
	m._process(SPACE_DT * 2.0)
	roughly(m.run.time, SPACE_DT * 2.0, "a long frame is two ticks", 0.000001)
	m._process(SPACE_DT * 0.4)
	roughly(m.run.time, SPACE_DT * 2.0, "a short frame is none yet", 0.000001)
	m._process(SPACE_DT * 0.4)
	m._process(SPACE_DT * 0.4)
	roughly(m.run.time, SPACE_DT * 3.0, "short frames add up to a tick", 0.000001)
	m._process(30.0)
	roughly(m.run.time, SPACE_DT * 3.0 + Machine4.MAX_FRAME, "a hitch never counts for more than MAX_FRAME",
			SPACE_DT + 0.000001)
	m._process(-1.0)
	check(m.run.time < 1.0, "and time never runs backwards")
	m.free()


func test_machine_4_audio() -> void:
	var drone: AudioStreamWAV = Sound.space_drone()
	eq(drone.loop_mode, AudioStreamWAV.LOOP_FORWARD, "the drone loops")
	eq(drone.loop_begin, 0, "from its first sample")
	eq(drone.loop_end, drone.data.size() / 2, "to its last")
	var first := drone.data.decode_s16(0)
	var last := drone.data.decode_s16(drone.data.size() - 2)
	check(absi(first - last) < 2000, "and its seam does not click (%d -> %d)" % [last, first])
	for cue in [Sound.rock_crunch(), Sound.heartbeat()]:
		eq(cue.loop_mode, AudioStreamWAV.LOOP_DISABLED, "a one-shot cue does not loop")
	for stream in [drone, Sound.rock_crunch(), Sound.heartbeat()]:
		var peak := 0
		for i in stream.data.size() / 2:
			peak = maxi(peak, absi(stream.data.decode_s16(i * 2)))
		check(peak > 1000 and peak <= 30000, "audible and inside the ceiling (peak %d)" % peak)
	var far: Dictionary = Machine4.drone_audio_for(600.0, false)
	var mid: Dictionary = Machine4.drone_audio_for(300.0, false)
	var near: Dictionary = Machine4.drone_audio_for(0.0, false)
	check(far["pitch_scale"] < mid["pitch_scale"] and mid["pitch_scale"] < near["pitch_scale"],
			"the drone rises as the gap closes")
	eq(Machine4.drone_audio_for(0.0, true)["pitch_scale"], near["pitch_scale"], "and is highest in the capture")
	check(far["volume_db"] < 0.0, "under the mix's ceiling")
	check(Machine4.heartbeat_interval(0.0) > Machine4.heartbeat_interval(3.0), "the heartbeat speeds up")
	roughly(Machine4.heartbeat_interval(Machine4.HEART_RAMP), Machine4.HEART_FAST, "to its fastest", 0.0001)
	roughly(Machine4.heartbeat_interval(100.0), Machine4.HEART_FAST, "and stays there", 0.0001)
	# A demo: the drone rises, rocks crunch, the capture beats. Out of the tree
	# the cues are counted but not played: every voice played in a test that
	# runs inside one frame would still be held by the audio server at exit.
	var s := _machine_4()
	var m = s["m"]
	check(m.drone_player == null, "no sound before the start")
	m.run_seed = 3
	m.start(Registry.context(3, true))
	check(m.drone_player != null and m.audio_on, "the run starts with the drone")
	var pitch0: float = m.drone_player.pitch_scale
	var pitch_before_capture := pitch0
	var beats := []
	var heard := 0
	while s["got"]["won"] + s["got"]["lost"] == 0 and m.run.time < 120.0:
		m._process(SPACE_DT)
		if not m.run.capture:
			pitch_before_capture = m.drone_player.pitch_scale
		if m.heartbeats_played > heard:
			heard = m.heartbeats_played
			beats.append(m.run.capture_time)
	eq(s["got"]["won"], 1, "the demo wins")
	check(pitch_before_capture > pitch0, "the drone rose as the gap closed")
	check(m.run.rocks_broken() > 0, "rocks were broken on the way")
	eq(m.crunches_played, m.run.rocks_broken(), "one crunch for every rock broken")
	check(beats.size() >= 3, "the capture has a heartbeat")
	var faster := true
	for i in range(2, beats.size()):
		faster = faster and beats[i] - beats[i - 1] <= beats[i - 1] - beats[i - 2] + 0.0001
	check(faster, "beating faster as it goes")
	check(not m.audio_on and not m.audio_playing(), "the win silences everything")
	# Quitting silences it too, and a new run starts it again.
	m.start(Registry.context(3, false))
	check(m.audio_on, "a new run sounds again")
	m._unhandled_input(_key_event(true, false, KEY_ESCAPE))
	check(not m.audio_on and not m.audio_playing(), "quitting silences it")
	m.free()
	# In the tree the drone really plays, and leaving the tree stops it. (One
	# voice only, stopped by the tree exit: the suite runs inside one frame,
	# and a voice stopped any other way would still be held by the audio
	# server when it quits.)
	var holder := Node.new()
	root.add_child(holder)
	var t := _machine_4()
	holder.add_child(t["m"])
	t["m"].start(Registry.context(3, false))
	check(t["m"].drone_player.playing, "inside the tree the drone is heard")
	check(t["m"].audio_playing(), "and counted as playing")
	holder.remove_child(t["m"])
	check(not t["m"].audio_on and not t["m"].audio_playing(), "leaving the tree silences it")
	eq(t["got"]["won"] + t["got"]["lost"] + t["got"]["quit"], 0, "without signalling anything")
	t["m"].free()
	holder.free()


## Process close while a run is going: the children leave the tree before the
## machine's own _exit_tree runs, so the players are already outside when the
## stop comes. The close must still reach them - a voice left playing in the
## audio server's hands at exit is reported there as a leaked stream and
## playback (see test_machine_3_exit_audio) - and keep its weak holds on the
## stopped voices for the closing run to wait out.
func test_machine_4_exit_audio() -> void:
	var holder := Node.new()
	root.add_child(holder)
	var t := _machine_4()
	holder.add_child(t["m"])
	t["m"].start(Registry.context(3, false))
	check(t["m"].drone_player.playing, "inside the tree the drone is heard")
	# Leave the tree without being freed: just how a process close finds them.
	var began := Time.get_ticks_msec()
	holder.remove_child(t["m"])
	check(Time.get_ticks_msec() - began < int(t["m"].QUIT_WAIT_MAX * 500.0),
			"the close waits for the mixer to take the stop, not out the whole cap")
	check(not t["m"].drone_player.playing, "the close stops the drone")
	check(not t["m"].drone_player.has_stream_playback(),
			"and it is really stopped, not just silent, though it left the tree first")
	check(t["m"]._fading.size() >= 1, "the voice the close stopped is followed out")
	var weak_only := true
	for voice in t["m"]._fading:
		weak_only = weak_only and voice is WeakRef
	check(weak_only, "only by weak holds, so the machine never keeps a voice alive itself")
	t["m"].free()
	holder.free()
