extends SceneTree
## Headless checks for the GDScript side of the game. Run after importing:
##   godot --headless --path game --import
##   godot --headless --path game -s res://tests/run_tests.gd
## Prints "GODOT TESTS PASSED" and exits 0 when everything passes.
##
## The expected numbers in the physics tests come from the C++ core
## (libs/olcore/tests/test_main.cpp prints them), so a drift between the two
## implementations fails here.

var _failures := 0
var _current := ""
var _game: GolfRound
var _frames := 0
var _done := false


func _initialize() -> void:
	# Rounds the tests finish go here, not into the player's own profiles.
	PlayerProfiles.path = "user://test_profiles.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PlayerProfiles.path))
	SavedRound.path = "user://test_saved_round.cfg"
	SavedRound.clear()
	# Nor into the device's own stats.
	PlayerStats.file = "user://test_stats.cfg"
	PlayerStats.support_path = "user://test_support_old.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PlayerStats.file))
	PlayerStats.reread()
	# The round's physics runs on the main thread here, so each test sees a
	# shot fly the moment it is played; the threads have tests of their own.
	BackgroundWork.enabled = false
	_run("physics_on_threads", _test_physics_on_threads)
	_run("physics_matches_olcore", _test_physics_matches_olcore)
	_run("club_table_matches_physics", _test_club_table_matches_physics)
	_run("putting", _test_putting)
	_run("player_stats", _test_player_stats)
	_run("hazards", _test_hazards)
	_run("wind_matches_olcore", _test_wind_matches_olcore)
	_run("wind_conditions", _test_wind_conditions)
	_run("links_flight_matches_olcore", _test_links_flight_matches_olcore)
	_run("links_ground_matches_olcore", _test_links_ground_matches_olcore)
	_run("links_cup_matches_olcore", _test_links_cup_matches_olcore)
	_run("links_objects_match_olcore", _test_links_objects_match_olcore)
	_run("links_models_match_olcore", _test_links_models_match_olcore)
	_run("links_launch_matches_olcore", _test_links_launch_matches_olcore)
	_run("club_distance_table", _test_club_distance_table)
	_run("player_power", _test_player_power)
	_run("links_lie_matches_olcore", _test_links_lie_matches_olcore)
	_run("links_swing_matches_olcore", _test_links_swing_matches_olcore)
	_run("obstacles_match_olcore", _test_obstacles_match_olcore)
	_run("swing_accuracy", _test_swing_accuracy)
	_run("shot_shape", _test_shot_shape)
	_run("pin_positions", _test_pin_positions)
	_run("swing_meter", _test_swing_meter)
	_run("analog_swing", _test_analog_swing)
	_run("scorecard", _test_scorecard)
	_run("game_modes_match_olcore", _test_game_modes)
	_run("handicaps_match_olcore", _test_handicaps)
	_run("player_profiles", _test_player_profiles)
	_run("round_setup", _test_round_setup)
	_run("round_scoring", _test_round_scoring)
	_run("career", _test_career)
	_run("career_playoff", _test_career_playoff)
	_run("key_remap", _test_key_remap)
	_run("daily_round", _test_daily_round)
	_run("daily_board", _test_daily_board)
	_run("websocket_rejoin", _test_websocket_rejoin)
	_run("tour_pros", _test_tour_pros)
	_run("tournament_hole_odds", _test_tournament_hole_odds)
	_run("tournament_stroke_play", _test_tournament_stroke_play)
	_run("tournament_match_play", _test_tournament_match_play)
	_run("tournament_skins", _test_tournament_skins)
	_run("tournament_tour_event", _test_tournament_tour_event)
	_run("drop_rules_match_olcore", _test_drop_rules_match_olcore)
	_run("drop_rules_hazards_and_bounds", _test_drop_rules_hazards_and_bounds)
	_run("rest_out_of_bounds", _test_rest_out_of_bounds)
	_run("opponent_skill_matches_olcore", _test_opponent_skill_matches_olcore)
	_run("computer_golfer_plans", _test_computer_golfer_plans)
	_run("caddie", _test_caddie)
	_run("buggy_drive", _test_buggy_drive)
	_run("real_scale", _test_real_scale)
	_run("handicap_scoring", _test_handicap_scoring)
	_run("placeholder_course", _test_placeholder_course)
	_run("graphics_settings", _test_graphics_settings)
	_run("grass", _test_grass)
	_run("wind_gusts", _test_wind_gusts)
	_run("course_marks", _test_course_marks)
	_run("sound_over_distance", _test_sound_over_distance)
	_run("course_life", _test_course_life)
	_run("gallery", _test_gallery)
	_run("load times", _test_load_times)
	_run("crowd people kept", _test_crowd_people_kept)
	_run("performance helpers", _test_perf_helpers)
	_run("trees", _test_trees)
	_run("ground shade", _test_ground_shade)
	_run("broadcast_pieces", _test_broadcast_pieces)
	_run("green_reading", _test_green_reading)
	_run("putting_practice", _test_putting_practice)
	_run("hd_pack", _test_hd_pack)
	_run("object_library_chain", _test_object_library_chain)
	_run("free_assets", _test_free_assets)
	_run("web_game_files", _test_web_game_files)
	_run("golfer_file_readers", _test_golfer_file_readers)
	_run("free_golfer", _test_free_golfer)
	_run("photo_golfer", _test_photo_golfer)
	_run("golfer_cloth", _test_golfer_cloth)
	_run("golfer_flex", _test_golfer_flex)
	_run("golfer_arms", _test_golfer_arms)
	_run("player_looks", _test_player_looks)
	_run("golfer_roster", _test_golfer_roster)
	_run("face_from_photo", _test_face_from_photo)
	_run("free_sounds", _test_free_sounds)
	_run("format_readers", _test_format_readers)
	_run("course_reader", _test_course_reader)
	_run("course_designer", _test_course_designer)
	_run("real_courses", _test_real_courses)
	_run("greens_reachable", _test_greens_reachable)
	_run("course_library", _test_course_library)
	_run("weather", _test_weather)
	# Nodes added here only get _ready() once the main loop runs, so the
	# full round is played from _process().
	# Fixed wind, so the shots (and what the camera sees) are the same every run.
	GolfRound.wind_seed = 20031
	RoundRecord.folder = "user://test_replays"
	var scene: PackedScene = load("res://scenes/main.tscn")
	_game = scene.instantiate() as GolfRound
	root.add_child(_game)


func _process(_delta: float) -> bool:
	_frames += 1
	if _done or (not _game.is_node_ready() and _frames < 30):
		return false
	_done = true
	_run("full_round", _test_full_round)
	_run("round_replay", _test_round_replay)
	_run("online_round", _test_online_round)
	_run("drops_in_round", _test_drops_in_round)
	_run("multiplayer_rounds", _test_multiplayer_rounds)
	_run("putting_practice_round", _test_putting_practice_round)
	_run("practice_range", _test_practice_range)
	_run("gimmes", _test_gimmes)
	_run("launch_monitor_input", _test_launch_monitor_input)
	_run("practice_ground", _test_practice_ground)
	_run("range_game", _test_range_game)
	_run("practice_ground_round", _test_practice_ground_round)
	_run("mulligans", _test_mulligans)
	_run("click_aim", _test_click_aim)
	_run("glass_ui", _test_glass_ui)
	_run("web_text_input", _test_web_text_input)
	_run("pick_up", _test_pick_up)
	_run("round_conditions", _test_round_conditions)
	_run("computer_opponents", _test_computer_opponents)
	_run("team_ball_modes", _test_team_ball_modes)
	_run("team_drops", _test_team_drops)
	_run("pause_stops_play", _test_pause_stops_play)
	_run("strike_on_thread", _test_strike_on_thread)
	_run("touch_and_stick_swings", _test_touch_and_stick_swings)
	_run("tee_view", _test_tee_view)
	_run("rounds_recorded", _test_rounds_recorded)
	_run("saved_round", _test_saved_round)
	_run("viewer_return", _test_viewer_return)
	_run("retee_after_ob", _test_retee_after_ob)
	_run("players_panel", _test_players_panel)
	_run("career_round", _test_career_round)
	SavedRound.clear()
	_run("menu_resume", _test_menu_resume)
	SavedRound.clear()
	_run("broadcast_round", _test_broadcast_round)
	_run("smooth_flyover", _test_smooth_flyover)
	_run("designer_scene", _test_designer_scene)
	_run("designed_round", _test_designed_round)
	_run("caddie_and_buggy_in_round", _test_caddie_and_buggy_in_round)
	_run("target_view", _test_target_view)
	_run("units", _test_units)
	_run("terrain_occlusion", _test_terrain_occlusion)
	_run("swing_guide", _test_swing_guide)
	_run("feet_on_slopes", _test_feet_on_slopes)
	_run("strike_centred", _test_strike_centred)
	_run("new_ball_pose", _test_new_ball_pose)
	_run("one_hole_polish", _test_one_hole_polish)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PlayerProfiles.path))
	if _failures > 0:
		print("%d check(s) failed" % _failures)
		CaddieAdvice.wait_all()
		quit(1)
	else:
		print("GODOT TESTS PASSED")
		CaddieAdvice.wait_all()
		quit(0)
	return true


## OL_TEST_ONLY=name1,name2 runs just those tests (handy when iterating).
func _run(test_name: String, fn: Callable) -> void:
	var only := OS.get_environment("OL_TEST_ONLY")
	if not only.is_empty() and not test_name in only.split(","):
		return
	_current = test_name
	print(test_name)
	fn.call()


func _check(cond: bool, what: String) -> void:
	if not cond:
		_failures += 1
		print("  FAIL %s: %s" % [_current, what])


func _check_near(actual: float, expected: float, tol: float, what: String) -> void:
	_check(absf(actual - expected) <= tol, "%s = %f, expected %f +/- %f" % [what, actual, expected, tol])


func _club(short_name: String) -> Club:
	for c in Club.standard_set():
		if c.short_name == short_name:
			return c
	_check(false, "no club " + short_name)
	return null


func _test_course_reader() -> void:
	var tests: RefCounted = load("res://tests/course_tests.gd").new()
	for failure: String in tests.call("run_all"):
		_check(false, failure)


func _test_real_courses() -> void:
	var tests: RefCounted = load("res://tests/realcourse_tests.gd").new()
	for failure: String in tests.call("run_all"):
		_check(false, failure)


## Every built-in hole's green can be reached from its fairway (reach_tests.gd).
func _test_greens_reachable() -> void:
	var tests: RefCounted = load("res://tests/reach_tests.gd").new()
	for failure: String in tests.call("run_all"):
		_check(false, failure)


func _test_course_library() -> void:
	var tests: RefCounted = load("res://tests/course_library_tests.gd").new()
	for failure: String in tests.call("run_all"):
		_check(false, failure)


func _test_course_designer() -> void:
	var tests: RefCounted = load("res://tests/designer_tests.gd").new()
	for failure: String in tests.call("run_all"):
		_check(false, failure)


## Opens the designer on a fresh starter course, adds a hole and undoes it.
func _test_designer_scene() -> void:
	CourseDesigner.last_path = ""
	var scene: PackedScene = load("res://scenes/course_designer.tscn")
	var d := scene.instantiate() as CourseDesigner
	root.add_child(d)
	_check(d.is_node_ready() and d.course != null and d.course.holes.size() == 1, "the designer opens on a starter course")
	if d.course == null:
		d.queue_free()
		return
	d._process(0.016)
	var built := 0
	for c: Vector2i in d._chunks:
		if (d._chunks[c] as MeshInstance3D).mesh != null:
			built += 1
	_check(built > 0 and built == d._chunks.size(), "every ground chunk has a mesh (%d of %d)" % [built, d._chunks.size()])
	var shapes := d.course.shapes.size()
	d._add_hole()
	d._process(0.016)
	_check(d.course.holes.size() == 2 and d.hole_index == 1, "a hole is added")
	_check(d.course.shapes.size() > shapes, "with its tee box and green")
	d._undo_step(d._undo, d._redo, "undo")
	_check(d.course.holes.size() == 1 and d.course.shapes.size() == shapes, "undo takes it away again")
	d._undo_step(d._redo, d._undo, "redo")
	_check(d.course.holes.size() == 2, "redo puts it back")
	_check(d._pick(Vector2(640, 360)) != null, "the middle of the view is on the ground")
	var objects := d.course.objects.size()
	d._place_or_remove_object(Vector2(0, 0), false)
	_check(d.course.objects.size() == objects + 1 and d._tree_nodes.size() == objects + 1, "an object is placed")
	d._place_or_remove_object(Vector2(0, 0), true)
	_check(d.course.objects.size() == objects, "and removed again")
	d._start_flyover()
	_check(d._preview.current and d._preview.flying(), "the hole flyover starts")
	for i in 3:
		d._process(0.5)
	d._stop_flyover()
	_check(not d._preview.current and d.camera.current, "and hands back to the designer camera")
	# Draw area on a big course: more areas than a mesh has surfaces (West
	# Essex has 263), and the outline being drawn still shows.
	for i in 300:
		d.course.shapes.append(CourseShape.oval(Surface.Type.ROUGH, Vector2(i * 0.5, 0.0), Vector2(5.0, 4.0), 0.0))
	d.panel.select_tool(DesignerPanel.Tool.SHAPE)
	d._draft = PackedVector2Array([Vector2(0, 0), Vector2(20, 0), Vector2(20, 20)])
	d._draw_overlay()
	_check(d._lines.get_surface_count() == 1, "every outline goes in one surface (%d)" % d._lines.get_surface_count())
	var drawn: int = (d._lines.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	d._draft.clear()
	d._draw_overlay()
	_check(drawn > (d._lines.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "the outline being drawn is drawn")
	d._draft = PackedVector2Array([Vector2(0, 0), Vector2(20, 0), Vector2(20, 20)])
	var shapes_before := d.course.shapes.size()
	d._finish_draft()
	_check(d.course.shapes.size() == shapes_before + 1 and d._draft.is_empty(), "finishing the outline adds the area")
	d._undo_step(d._undo, d._redo, "undo")
	_check(d.course.shapes.size() == shapes_before, "undo takes the drawn area away")
	d.panel.select_tool(DesignerPanel.Tool.SELECT)
	# Update from the map shows only for a saved real course, and asks once.
	_check(not d.can_update() and not d.panel.update.visible, "no Update for a designed course")
	d.course.source["kind"] = "openstreetmap"
	d.path = "user://courses/update_test.olc"
	d._show_update()
	_check(d.can_update() and d.panel.update.visible, "a saved real course offers Update in the designer")
	d._on_update_pressed()
	_check(d._update_armed and d.panel.update.text == "Sure? Update", "the first press asks to be sure")
	d._on_file_action("save_none")
	_check(not d._update_armed and d.panel.update.text == "Update from the map", "another action calls it off")
	d.queue_free()


## The caddie reads the player's shots and the buggy drives to the ball
## (skipped here) through a real round, then both go away when turned off.
func _test_caddie_and_buggy_in_round() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	GolfRound.setup = null
	game.course_path = ""
	game.graphics.caddie = true
	game.graphics.buggy = true
	game._apply_graphics()
	game.start_round()
	_check(game.caddie != null and game.buggy != null, "caddie and buggy are on")
	var read := false
	var drove := false
	var steps := 0
	while game.state != GolfRound.State.ROUND_DONE and steps < 600:
		if game.state == GolfRound.State.AIM and game.caddie.advice != null and not read:
			game.caddie.advice.finish()
			read = game.caddie.advice.is_ready() and not game.caddie.advice.text.is_empty()
			print("  caddie: " + game.caddie.advice.text)
		if game.state == GolfRound.State.DRIVE and not drove:
			drove = true
			_check(not game.hud.meter.visible and not game.hud.info.visible, "the swing meter and shot info hide while driving")
			var rider := game.buggy.rider
			if rider != null:  # only with the free golfer model
				var sk := rider.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
				var thigh := sk.find_bone("thigh_l")
				var bent := sk.get_bone_global_pose(thigh).basis.get_rotation_quaternion().angle_to(Quaternion.IDENTITY)
				_check(rider.is_visible_in_tree() and bent > 1.0, "the golfer sits at the wheel, thighs along the seat")
			var from := game.buggy.drive.position
			for i in 60:
				game.buggy.step(1.0 / 30.0, 1.0, 0.0, game.hole.terrain)
			_check(game.buggy.drive.position.distance_to(from) > 1.0 or game.buggy.drive.blocked, "the buggy drives")
			game._process_drive(1.0 / 30.0)
			# By touch: a drag up drives, sideways steers, a tap skips.
			var down := InputEventScreenTouch.new()
			down.index = 0
			down.pressed = true
			down.position = Vector2(400, 500)
			_check(game._drive_touch_input(down), "a finger takes the wheel")
			var drag := InputEventScreenDrag.new()
			drag.index = 0
			drag.position = Vector2(445, 410)
			game._drive_touch_input(drag)
			_check(game._drive_stick.y < -0.9 and game._drive_stick.x > 0.4, "dragging up and right is pedal down and steering right")
			var speed := game.buggy.drive.speed
			for i in 30:
				game._process_drive(1.0 / 30.0)
			_check(game.buggy.drive.speed > speed or game.buggy.drive.blocked, "the touch pedal drives")
			var up := InputEventScreenTouch.new()
			up.index = 0
			game._drive_touch_input(up)
			_check(game._drive_stick == Vector2.ZERO and game.state == GolfRound.State.DRIVE, "letting go after a drag doesn't skip")
			game._drive_touch_input(down)
			game._drive_touch_input(up)
			_check(game.state != GolfRound.State.DRIVE, "a tap skips to the ball")
			_check(game._drive_hidden.is_empty() and (rider == null or not rider.visible), "after the drive the HUD is back and the seat is empty")
		game.auto_play_step()
		steps += 1
	_check(game.state == GolfRound.State.ROUND_DONE, "the round finishes with the caddie and buggy")
	_check(read, "the caddie read a shot")
	_check(drove, "the buggy drove to a ball")
	game.graphics.caddie = false
	game.graphics.buggy = false
	game._apply_graphics()
	_check(game.caddie == null and game.buggy == null, "both off again")


## A whole round on the designer's starter course.
func _test_designed_round() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	var path := "user://designed_round_test.olc"
	var c := DesignedCourse.starter()
	c.course_name = "Designed test"
	_check(c.save_file(path) == OK, "the course saves")
	GolfRound.setup = RoundSetup.single(path)
	game.course_path = ""
	game.start_round()
	_check(game.course.course_name == "Designed test", "the round plays the designed course")
	var steps := 0
	while game.state != GolfRound.State.ROUND_DONE and steps < 400:
		game.auto_play_step()
		steps += 1
	_check(game.state == GolfRound.State.ROUND_DONE, "the designed round finishes")
	print("  designed course: %d strokes on a par %d" % [game.card.total_strokes(), game.holes[0].par])
	GolfRound.setup = null
	DirAccess.remove_absolute(path)

	# Saving never writes over a different course with the same name.
	var a := DesignedCourse.starter()
	a.course_name = "Save path test"
	var own := a.save_path()
	_check(own == a.default_path(), "a new course saves under its name")
	_check(a.save_file(own) == OK, "save path test course saves")
	_check(a.save_path(own) == own, "a course saves over its own file")
	var b := DesignedCourse.starter()
	b.course_name = "Save path test"
	_check(b.save_path().get_file() == "Save path test 2.olc", "a second course with the name gets its own file: %s" % b.save_path())
	DirAccess.remove_absolute(own)


func _test_format_readers() -> void:
	var tests: RefCounted = load("res://tests/format_tests.gd").new()
	for failure: String in tests.call("run_all"):
		_check(false, failure)


func _test_physics_matches_olcore() -> void:
	var fairway := FlatTerrain.new(Surface.Type.FAIRWAY)
	var drive := BallPhysics.simulate_shot(Swing.launch_from_swing(_club("Dr"), 1.0, 0.0, 0.0, Surface.Type.TEE), fairway)
	print("  drive: carry %.2f m, total %.2f m, %d bounces" % [drive.carry_m, drive.total_m, drive.bounces])
	_check_near(drive.carry_m, 223.61, 1.0, "drive carry")
	_check_near(drive.total_m, 264.33, 1.5, "drive total")
	_check(drive.outcome == ShotResult.Outcome.REST, "drive comes to rest")

	var green := FlatTerrain.new(Surface.Type.GREEN)
	var wedge := BallPhysics.simulate_shot(Swing.launch_from_swing(_club("PW"), 1.0, 0.0, 0.0, Surface.Type.FAIRWAY), green)
	print("  wedge: carry %.2f m, total %.2f m" % [wedge.carry_m, wedge.total_m])
	_check_near(wedge.carry_m, 126.30, 1.0, "wedge carry")
	_check_near(wedge.total_m, 126.28, 1.0, "wedge total")

	# test_shots_off_a_bank: a 7 iron from a lie on a bunker face flies (it
	# used to roll from the start at full club speed), and a fast roll takes
	# off over the crest.
	var bank := BankTerrain.new()
	var start := Swing.launch_from_swing(_club("7i"), 0.6, 0.0, 0.0, Surface.Type.SAND)
	start.position = Vector3(0.0, bank.height_at(0.0, 0.75), 0.75)
	var off := BallPhysics.simulate_shot(start, bank)
	print("  7i off the face: carry %.2f m, total %.2f m, %d bounces" % [off.carry_m, off.total_m, off.bounces])
	_check_near(off.carry_m, 51.06, 1.0, "7i off the face carries")
	_check_near(off.total_m, 59.44, 1.5, "7i off the face total")
	var over := BallPhysics.simulate_shot(BallState.new(Vector3(0.0, 0.0, -5.0), Vector3(0.0, 0.0, 12.0)), bank)
	print("  roll over the crest: rest z %.2f m, %d bounces" % [over.rest.z, over.bounces])
	_check(over.bounces >= 1, "a fast roll takes off over the crest")
	_check_near(over.rest.z, 3.50, 0.3, "and stops beyond it")

	# test_ball_never_sticks_in_a_bunker: a ball that met the foot of a
	# steep bunker face over and over without time moving on.
	var stuck := BallPhysics.simulate_shot(BallState.new(Vector3(0.7364647710729153, -0.64522872109385476, 1.6250296890954929),
			Vector3(-1.1399553273896588, -6.2406774597931687, -29.675503655483684)), LippedBunkerTerrain.new())
	print("  out of the bunker: outcome %d after %.2f s, %.2f m" % [stuck.outcome, stuck.time_s, stuck.total_m])
	_check(stuck.outcome == ShotResult.Outcome.REST and stuck.time_s < 30.0, "the ball never sticks in a bunker")


## test_main.cpp's LippedBunkerTerrain: a bunker as PlaceholderTerrain
## draws one.
class LippedBunkerTerrain extends CourseTerrain:
	const RADIUS := 3.0176012188928478
	const SEED := 4.2016863217362372

	func _distance(x: float, z: float) -> float:
		var a := atan2(z, x)
		var rim := 1.0 + 0.16 * sin(2.0 * a + SEED) + 0.08 * sin(3.0 * a + SEED * 1.7) + 0.04 * sin(5.0 * a + SEED * 2.3)
		return Vector2(x, z).length() / rim

	func height_at(x: float, z: float) -> float:
		var h := 0.02 * x + 0.01 * z
		var d := _distance(x, z)
		if d < RADIUS + 3.0:
			h -= 0.75 * (1.0 - smoothstep(RADIUS * 0.45, RADIUS + 0.8, d))
			h += 0.15 * exp(-pow((d - RADIUS - 1.1) / 0.9, 2.0))
		return h

	func surface_at(x: float, z: float) -> int:
		return Surface.Type.SAND if _distance(x, z) < RADIUS else Surface.Type.ROUGH


## test_main.cpp's BankTerrain: flat sand up to z = 0, a 1 in 2 bank to a
## sharp crest 0.75 m up at z = 1.5, and fairway on top.
class BankTerrain extends CourseTerrain:
	func height_at(_x: float, z: float) -> float:
		return minf(maxf(0.5 * z, 0.0), 0.75)

	func surface_at(_x: float, z: float) -> int:
		return Surface.Type.SAND if z < 1.5 else Surface.Type.FAIRWAY


func _test_club_table_matches_physics() -> void:
	var fairway := FlatTerrain.new(Surface.Type.FAIRWAY)
	for c in Club.standard_set():
		if c.is_putter:
			continue
		var r := BallPhysics.simulate_shot(Swing.launch_from_swing(c, 1.0, 0.0, 0.0, Surface.Type.FAIRWAY), fairway)
		_check_near(r.carry_m, c.carry_m, c.carry_m * 0.015, c.short_name + " carry")
		_check_near(r.total_m, c.total_m, c.total_m * 0.015, c.short_name + " total")


func _test_putting() -> void:
	var green := FlatTerrain.new(Surface.Type.GREEN)
	var cup := Vector3(0, 0, 3)
	var made := BallPhysics.simulate_shot(BallPhysics.make_launch(2.0, 0, 0, 0, 0), green, true, cup)
	_check(made.outcome == ShotResult.Outcome.HOLED, "2 m/s putt drops")
	var fast := BallPhysics.simulate_shot(BallPhysics.make_launch(5.0, 0, 0, 0, 0), green, true, cup)
	_check(fast.outcome == ShotResult.Outcome.REST and fast.rest.z > 3.0, "5 m/s putt runs past")
	var roll := BallPhysics.simulate_shot(BallPhysics.make_launch(3.0, 0, 0, 0, 0), green)
	_check_near(roll.total_m, 9.0 / (2.0 * Surface.rolling_resistance(Surface.Type.GREEN) * BallPhysics.GRAVITY), 0.05, "putt length")
	var putter := _club("Pt")
	var full := BallPhysics.simulate_shot(Swing.launch_from_swing(putter, 1.0, 0.0, 0.0, Surface.Type.GREEN), green)
	_check_near(full.total_m, putter.total_m, 0.5, "full putt")


func _test_hazards() -> void:
	var water := BallPhysics.simulate_shot(Swing.launch_from_swing(_club("7i"), 1.0, 0.0, 0.0, Surface.Type.FAIRWAY), FlatTerrain.new(Surface.Type.WATER))
	_check(water.outcome == ShotResult.Outcome.WATER, "lands in water")
	var ob := BallPhysics.simulate_shot(Swing.launch_from_swing(_club("7i"), 1.0, 0.0, 0.0, Surface.Type.FAIRWAY), FlatTerrain.new(Surface.Type.OUT_OF_BOUNDS))
	_check(ob.outcome == ShotResult.Outcome.OUT_OF_BOUNDS, "lands out of bounds")


func _test_obstacles_match_olcore() -> void:
	var f := ObstacleField.new()
	f.add_cylinder(0, 10, 0.5, 0, 5, ObstacleField.Kind.SOLID)
	f.add_box(Vector3(20, 1, 0), Basis.IDENTITY, Vector3(1, 1, 2), ObstacleField.Kind.SOLID)
	f.add_cylinder(-30, 0, 4, 2, 10, ObstacleField.Kind.CANOPY)
	f.finalize()
	_check(f.size() == 3, "three obstacles")
	var h := f.segment_hit(Vector3(0, 1, 0), Vector3(0, 1, 20))
	_check(not h.is_empty(), "hits the trunk")
	if not h.is_empty():
		_check_near(h.fraction, 9.5 / 20.0, 1e-5, "trunk entry")
		_check_near((h.normal as Vector3).z, -1.0, 1e-5, "trunk normal")
	_check(f.segment_hit(Vector3(0, 6, 0), Vector3(0, 6, 20)).is_empty(), "passes over the trunk")
	_check(f.segment_hit(Vector3(0, 1, 10), Vector3(0, 1, 20)).is_empty(), "starting inside misses")
	h = f.segment_hit(Vector3(15, 1, 0), Vector3(25, 1, 0))
	_check(not h.is_empty() and absf(float(h.fraction) - 0.4) < 1e-5 and (h.normal as Vector3).x < -0.99, "box side")
	h = f.segment_hit(Vector3(20, 4, 0.5), Vector3(20, 1, 0.5))
	_check(not h.is_empty() and absf(float(h.fraction) - 2.0 / 3.0) < 1e-5 and (h.normal as Vector3).y > 0.99, "box top")
	h = f.segment_hit(Vector3(-30, 12, 1), Vector3(-30, 8, 1))
	_check(not h.is_empty() and int(h.kind) == ObstacleField.Kind.CANOPY, "canopy top")
	_check(f.segment_hit(Vector3(-40, 1, 0), Vector3(-20, 1, 0)).is_empty(), "under the canopy")

	# The same shots as test_trees_stop_the_ball in test_main.cpp.
	var ground := FlatTerrain.new(Surface.Type.FAIRWAY)
	var trunk := ObstacleField.new()
	trunk.add_cylinder(0, 40, 0.5, -1, 30, ObstacleField.Kind.SOLID)
	trunk.finalize()
	ground.obstacles = trunk
	var r := BallPhysics.simulate_shot(Swing.launch_from_swing(_club("Dr"), 1.0, 0.0, 0.0, Surface.Type.TEE), ground)
	print("  trunk: rest z %.2f m, total %.2f m, %d hits" % [r.rest.z, r.total_m, r.obstacle_hits])
	_check_near(r.rest.z, -27.06, 1.0, "trunk rest z")
	_check(r.obstacle_hits >= 1, "trunk hit")
	var canopy := ObstacleField.new()
	canopy.add_cylinder(0, 150, 6, 3, 40, ObstacleField.Kind.CANOPY)
	canopy.finalize()
	ground.obstacles = canopy
	r = BallPhysics.simulate_shot(Swing.launch_from_swing(_club("Dr"), 1.0, 0.0, 0.0, Surface.Type.TEE), ground)
	print("  canopy: carry %.2f m, total %.2f m, %d hits" % [r.carry_m, r.total_m, r.obstacle_hits])
	_check_near(r.carry_m, 214.09, 1.0, "canopy carry")
	_check_near(r.total_m, 247.73, 1.5, "canopy total")
	# A low crown 4 m in front of a ball in the rough: the shot goes on
	# through the leaves (Links 2003's canopy), not dropping at the feet.
	var low := ObstacleField.new()
	low.add_cylinder(0, 4, 2, 0.8, 5, ObstacleField.Kind.CANOPY)
	low.finalize()
	ground.obstacles = low
	r = BallPhysics.simulate_shot(Swing.launch_from_swing(_club("7i"), 1.0, 0.0, 0.0, Surface.Type.ROUGH), ground)
	print("  low crown: carry %.2f m, total %.2f m, %d hits" % [r.carry_m, r.total_m, r.obstacle_hits])
	_check(r.obstacle_hits >= 1, "low crown hit")
	_check_near(r.carry_m, 139.18, 1.0, "low crown carry")
	_check_near(r.total_m, 166.63, 1.5, "low crown total")
	var wall := ObstacleField.new()
	wall.add_box(Vector3(0, 0.5, 4), Basis.IDENTITY, Vector3(2, 1, 0.1), ObstacleField.Kind.SOLID)
	wall.finalize()
	var green := FlatTerrain.new(Surface.Type.GREEN)
	green.obstacles = wall
	r = BallPhysics.simulate_shot(BallPhysics.make_launch(3.0, 0, 0, 0, 0), green)
	print("  wall: rest z %.3f m, %d hits" % [r.rest.z, r.obstacle_hits])
	_check_near(r.rest.z, 3.348, 0.02, "wall rest z")
	_check(r.obstacle_hits == 1, "wall hit once")
	var deck := ObstacleField.new()
	deck.add_box(Vector3(0, 1, 0), Basis.IDENTITY, Vector3(5, 0.5, 5), ObstacleField.Kind.SOLID)
	deck.finalize()
	ground.obstacles = deck
	r = BallPhysics.simulate_shot(BallState.new(Vector3(0, 3, 0), Vector3(0, 1, 0.5)), ground)
	_check(r.outcome == ShotResult.Outcome.REST, "settles on the deck")
	_check_near(r.rest.y, 1.510, 0.01, "deck rest y")
	_check(r.obstacle_hits == 3, "deck hits")


func _test_swing_accuracy() -> void:
	var fairway := FlatTerrain.new(Surface.Type.FAIRWAY)
	var hook := BallPhysics.simulate_shot(Swing.launch_from_swing(_club("7i"), 1.0, -0.5, 0.0, Surface.Type.FAIRWAY), fairway)
	var slice := BallPhysics.simulate_shot(Swing.launch_from_swing(_club("7i"), 1.0, 0.5, 0.0, Surface.Type.FAIRWAY), fairway)
	_check(hook.rest.x > 5.0, "early swing goes left")
	_check(slice.rest.x < -5.0, "late swing goes right")
	var rough := BallPhysics.simulate_shot(Swing.launch_from_swing(_club("7i"), 1.0, 0.0, 0.0, Surface.Type.ROUGH), fairway)
	var clean := BallPhysics.simulate_shot(Swing.launch_from_swing(_club("7i"), 1.0, 0.0, 0.0, Surface.Type.FAIRWAY), fairway)
	_check(rough.carry_m < clean.carry_m, "rough costs distance")


func _test_pin_positions() -> void:
	var h := HoleData.new()
	h.number = 3
	h.pin = Vector3(1, 0, 1)
	_check(RoundSetup.pick_pin(h, 1, 1234) == h.pin, "a hole with one position keeps it")
	for i in 18:
		h.pins.append(Vector3(i, 0, 100))
	_check(RoundSetup.pick_pin(h, 0, 1234) == h.pins[0], "usual positions play the first")
	var seen := {}
	for round_seed in range(1, 200):
		var p := RoundSetup.pick_pin(h, 1, round_seed)
		_check(p == RoundSetup.pick_pin(h, 1, round_seed), "the same seed, the same position")
		seen[p] = true
	_check(seen.size() >= 12, "random positions use most of the course's (%d of 18)" % seen.size())
	var rec := RoundRecord.new()
	rec.pins = 1
	_check(RoundRecord.from_dict(rec.to_dict()).pins == 1, "the record keeps the pin setting")


func _test_shot_shape() -> void:
	var fairway := FlatTerrain.new(Surface.Type.FAIRWAY)
	var model := StandardShotModel.new()
	var shape := ShotShape.new()
	var results := {}
	for name: String in ["square", "fade", "draw", "high", "low"]:
		shape.reset()
		match name:
			"fade": shape.nudge_curve(5)
			"draw": shape.nudge_curve(-5)
			"high": shape.nudge_height(2)
			"low": shape.nudge_height(-2)
		model.setup = shape.to_setup("7i")
		results[name] = model.simulate(model.launch(_club("7i"), 1.0, 0.0, 0.0, Surface.Type.FAIRWAY, Vector3.ZERO), fairway, Vector3(0, 0, 999))
	var square: ShotResult = results["square"]
	_check(absf(square.rest.x) < 0.5, "a square shot goes straight")
	_check((results["fade"] as ShotResult).rest.x < -5.0, "a fade finishes right")
	_check((results["draw"] as ShotResult).rest.x > 5.0, "a draw finishes left")
	_check((results["high"] as ShotResult).apex_m > square.apex_m + 1.0, "ball forward flies higher")
	_check((results["low"] as ShotResult).apex_m < square.apex_m - 1.0, "ball back flies lower")
	# Through the game's own launch: square is the game's default setup, and
	# a fade spins the other way from a draw.
	shape.reset()
	var setup := shape.to_setup("Dr")
	_check(setup.ball_position == -1 and setup.face == 30 and setup.stance == 30, "square is the game's default setup")
	shape.nudge_curve(2)
	setup = shape.to_setup("Dr")
	_check(setup.stance == 28 and setup.face == 32, "a fade turns the path left and the face back square")
	shape.nudge_height(1)
	_check(shape.to_setup("7i").ball_position == 3, "higher moves the ball one step forward")
	_check(shape.describe() == "Fade 2, high 1", "shape text")
	# The spin ball: low on the ball is more backspin (higher), right fades.
	var c := Vector2(50, 50)
	_check(SpinBall.steps_at(c, c, 40.0) == Vector2i.ZERO, "the middle of the spin ball is square")
	_check(SpinBall.steps_at(c + Vector2(0, 40), c, 40.0) == Vector2i(0, ShotShape.MAX_HEIGHT), "low on the ball is the highest shot")
	_check(SpinBall.steps_at(c + Vector2(-400, 0), c, 40.0) == Vector2i(-ShotShape.MAX_CURVE, 0), "far left on the ball is the biggest draw")
	# A shaped shot's setup survives a result code.
	var rec := ShotRecord.new()
	rec.face = 32
	rec.stance = 28
	rec.ball_position = 3
	var back := ShotRecord.from_dict(rec.to_dict())
	_check(back.face == 32 and back.stance == 28 and back.ball_position == 3, "setup round-trips")
	_check(not ShotRecord.new().to_dict().has("setup"), "square shots add nothing to the record")
	# Extra backspin (not in Classic Links): low on the ball spins it more.
	shape.reset()
	shape.nudge_spin(5)
	_check(shape.spin == ShotShape.MAX_SPIN and not shape.is_square(), "backspin stops at its limit")
	_check(shape.backspin(false) == 3 and shape.backspin(true) == 0, "backspin steps only away from Classic")
	_check(shape.describe() == "Backspin 3", "backspin text")
	_check(SpinBall.bar_steps_at(0.0, 0.0, 60.0) == ShotShape.MAX_SPIN and SpinBall.bar_steps_at(30.0, 0.0, 60.0) == 0
			and SpinBall.bar_steps_at(99.0, 0.0, 60.0) == -ShotShape.MAX_SPIN, "the top of the slider is the most backspin")
	_check(is_equal_approx(ShotShape.backspin_scale(3), 1.75) and is_equal_approx(ShotShape.backspin_scale(-3), 0.55)
			and ShotShape.backspin_scale(0) == 1.0, "backspin scale")
	model.setup = LinksLaunch.Setup.new()
	var plain := model.launch(_club("SW"), 1.0, 0.0, 0.0, Surface.Type.FAIRWAY, Vector3.ZERO)
	model.backspin = 3
	var spun := model.launch(_club("SW"), 1.0, 0.0, 0.0, Surface.Type.FAIRWAY, Vector3.ZERO)
	model.backspin = 0
	var right := Vector3(plain.velocity.x, 0.0, plain.velocity.z).normalized().cross(Vector3.UP)
	_check(is_equal_approx(spun.spin.dot(right), plain.spin.dot(right) * 1.75), "more backspin off the club")
	_check(is_equal_approx(spun.spin.dot(Vector3.UP), plain.spin.dot(Vector3.UP)), "backspin leaves sidespin alone")
	var srec := ShotRecord.new()
	srec.backspin = 2
	_check(ShotRecord.from_dict(srec.to_dict()).backspin == 2, "backspin round-trips")
	_check(not ShotRecord.new().to_dict().has("backspin"), "no backspin adds nothing to the record")


func _test_club_ratings() -> void:
	# The game's full-swing power ratings, from its default club records.
	var want := {"Dr": 112.0, "PW": 80.0}
	var bag := Club.standard_set()
	var last := 999.0
	for c in bag:
		var r := LinksShotModel.club_rating(c)
		if c.is_putter:
			_check(r == 100.0, "the putter keeps its own scale")
			continue
		if want.has(c.short_name):
			_check_near(r, want[c.short_name], 1e-9, "%s power rating" % c.short_name)
		_check(r <= last, "ratings fall through the bag (%s)" % c.short_name)
		last = r
	var plain := StandardShotModel.new()
	_check(plain.reach_scale(bag[0]) == 1.0, "the stand-in model keeps club distances")


func _test_swing_meter() -> void:
	var meter := SwingMeter.new()
	var results := []
	meter.swing_finished.connect(func(p: float, a: float) -> void: results.append([p, a]))
	meter.click()
	_check(meter.phase == SwingMeter.Phase.BACKSWING, "first click starts the backswing")
	_check(meter.run.pos == LinksPowerStroke.SNAP, "a full swing starts at the snap line")
	# Half a frame at a time, so the marker never moves more than a position.
	var t := 0.0
	while meter.run.pos < LinksPowerStroke.FULL_POWER:
		meter._process(0.004)
		t += 0.004
	_check_near(t, 2.183, 0.01, "the game's meter takes about 2.2 s to full power")
	meter.click()
	_check_near(meter.power, 1.0, 1e-6, "second click at position 54 is full power")
	while meter.run.pos > LinksPowerStroke.SNAP:
		meter._process(0.004)
	meter.click()
	_check(results.size() == 1, "third click finishes the swing")
	if results.size() == 1:
		_check_near(results[0][1], 0.0, 1e-6, "on the line is perfect")
	meter.click()
	while meter.run.pos < 40:
		meter._process(0.004)
	meter.click()
	while meter.run.rising or meter.run.pos > 7:
		meter._process(0.004)
	meter.click()
	_check(results.size() == 2 and results[1][1] > 0.4, "late click slices")
	_check_near(LinksPowerStroke.full_power(67), 1.08, 1e-6, "overswing tops out 8 percent over")
	# The reach shown from the rough is the game's own LiePower, as struck.
	var links_model := LinksShotModel.new(null)
	_check_near(links_model.lie_power(Surface.Type.ROUGH), 0.927315, 1e-6, "rough keeps 93 percent, as the game strikes it")
	_check_near(links_model.lie_power(Surface.Type.DEEP_ROUGH), 0.836732, 1e-6, "deep rough keeps 84 percent")
	_check(links_model.lie_power(Surface.Type.FRINGE) == 1.0, "the fringe plays as fairway")
	# A clean strike's speed: the driver and 3-wood meet the game's strike
	# quality limit off the ground (0.6 and 0.8 from the rough at the hardest
	# level), so the reach shown and the auto club allow for it.
	var rough_p := LinksGround.surface_for_class(LinksGround.ROUGH)
	_check_near(LinksLaunch.clean_strike_speed(0, rough_p, 3), 0.6, 1e-12, "driver out of the rough: 60 percent")
	_check_near(LinksLaunch.clean_strike_speed(1, rough_p, 3), 0.8, 1e-12, "3-wood out of the rough: 80 percent")
	_check_near(LinksLaunch.clean_strike_speed(3, rough_p, 3), 0.927315, 1e-6, "5-wood out of the rough keeps LiePower")
	_check_near(LinksLaunch.clean_strike_speed(0, rough_p, 0), 0.8, 1e-12, "easiest level softens it")
	_check_near(LinksLaunch.clean_strike_speed(0, LinksGround.surface_for_class(LinksGround.FAIRWAY), 3), 0.9, 1e-6, "driver off the deck")
	for club in [0, 1, 7, 8, 13]:
		for lvl in LinksLaunch.SKILL_COUNT:
			var cs := LinksLaunch.Strike.new()
			cs.club = club
			var cw := LinksLaunch.SwingInput.new()
			cw.skill = lvl
			LinksLaunch.apply_swing(cs, cw, rough_p, LinksLaunch.Rand.new(1))
			_check_near(cs.speed_scale, LinksLaunch.clean_strike_speed(club, rough_p, lvl), 1e-12, "clean strike matches apply_swing (club %d, level %d)" % [club, lvl])
	_check_near(LinksPowerStroke.chip_power(15), 7.0, 1e-6, "chip power at the snap line")
	_check_near(LinksPowerStroke.chip_power(68), 34.95, 1e-4, "chip power at the top")
	_check_near(LinksPowerStroke.chip_power(32), 14.25, 1e-4, "chip power midway")
	# A chip waits for its earliest power, then turns six positions on.
	var chip := LinksPowerStroke.Run.new(LinksPowerStroke.Mode.CHIP)
	chip.click_power()
	while chip.rising:
		chip.advance(0.004)
	_check(chip.power_pos == 16 and chip.pos == 22, "chip power waits for 16 and turns at 22 (%d, %d)" % [chip.power_pos, chip.pos])
	# The marker glides between positions: never more than one ahead of the
	# game's own, never behind it, and never jumping (60 fps frames).
	var glide := LinksPowerStroke.Run.new(LinksPowerStroke.Mode.FULL)
	var last := glide.smooth_pos()
	var worst := 0.0
	var behind := false
	while not glide.done:
		glide.advance(1.0 / 60.0)
		if glide.pos == 40 and glide.rising and glide.power_pos == 0:
			glide.click_power()
		var at := glide.smooth_pos()
		worst = maxf(worst, absf(at - last))
		var step := 1.0 if glide.rising else -1.0
		if (at - glide.pos) * step < -1e-6 or (at - glide.pos) * step > 1.0 + 1e-6:
			behind = true
		last = at
	_check(worst <= 1.0 + 1e-6, "the meter marker never jumps more than a position a frame (%.2f)" % worst)
	_check(not behind, "the drawn marker stays within a position ahead of the game's")
	# Putts have their own meter: a finer stroke scale and pull/push.
	meter.mode = LinksPowerStroke.Mode.PUTT
	_check(meter.putting() and meter.marks().size() == 20 and meter.title() == "PUTT", "putts get the fine PUTT scale")
	meter.accuracy = 0.2
	_check(meter.miss_text() == "PUSH 20%", "a late putt is a push")
	meter.mode = LinksPowerStroke.Mode.FULL
	_check(meter.marks().size() == 4 and meter.miss_text() == "SLICE 20%", "full swings keep quarters and slices")
	# The Broadcast putting meter's distance scale, by the round's physics.
	var putter: Club = null
	for c in Club.standard_set():
		if c.is_putter:
			putter = c
	var roll := GolfRound.putt_roll_feet(StandardShotModel.new(), putter, Surface.Type.GREEN)
	var rising_roll := roll.size() == 21 and roll[20] > 10.0
	for i in range(1, roll.size()):
		rising_roll = rising_roll and roll[i] >= roll[i - 1]
	_check(rising_roll, "putts roll further the further back the stroke (%s)" % [roll])
	meter.set_putt_scale(PackedFloat32Array([0.0, 10.0, 30.0]), 20.0)
	_check_near(meter.value_for_feet(20.0), 0.75, 1e-6, "the putt scale finds the hole's place on the meter")
	_check_near(meter.feet_for_value(0.25), 5.0, 1e-6, "the putt scale reads feet back")
	_test_quick_pace(meter, roll)
	_test_good_moments()
	meter.free()


## Quick pace: brisk chip and putt meters through the same snap, a putting
## meter sized to the putt, and the full swing's carry scale.
func _test_good_moments() -> void:
	var stats := {"holes": 18, "fairways": 8, "fairway_holes": 14, "gir": 9, "putts": 31}
	var usual := {"stat_holes": 36, "fairways": 14, "fairway_holes": 28, "gir": 18, "putts": 60}
	var vs := PlayerProfiles.round_vs_usual(stats, usual)
	_check(vs == "Fairways 8/14 (usually 50%)   Greens 9/18 (usually 50%)   Putts 31 (usually 30.0)",
			"the round's numbers sit beside the usual ones (%s)" % vs)
	_check(PlayerProfiles.round_vs_usual({"holes": 9, "gir": 3, "putts": 15}, {}) == "Greens 3/9   Putts 15",
			"a first round has nothing to compare with")
	var was := {"longest_drive_yd": 260, "aces": 0, "eagles": 1, "best": {"Kettle Hollow|9": {"gross": 38, "to_par": 2}}}
	var now := {"longest_drive_yd": 281, "aces": 0, "eagles": 1, "best": {"Kettle Hollow|9": {"gross": 36, "to_par": 0}}}
	var news := PlayerProfiles.new_records(was, now, "Kettle Hollow", 9)
	_check(news.size() == 2 and news[0] == "New best at Kettle Hollow: 36 (E)" and news[1] == "New longest drive: 281 yd",
			"a better round and a longer drive are called out (%s)" % [news])
	_check(PlayerProfiles.new_records(now, now, "Kettle Hollow", 9).is_empty(), "nothing beaten, nothing said")
	_check(ScoreBadge.for_score(3, 4)[0] == "Birdie" and ScoreBadge.for_score(3, 5)[0] == "Eagle"
			and ScoreBadge.for_score(1, 3)[0] == "Hole in one" and ScoreBadge.for_score(4, 4).is_empty(),
			"the hole-out badge names birdies, eagles and aces, nothing for par")
	_check(ScoreBadge.look_at_time(-1.0).y == 0.0 and ScoreBadge.look_at_time(0.5).y == 1.0
			and ScoreBadge.look_at_time(ScoreBadge.POP_S + ScoreBadge.HOLD_S + ScoreBadge.FADE_S).y == 0.0,
			"the badge pops in, holds and fades away")
	_check(GolfRound.is_pure_strike(0.95, 0.0, false, false, false), "a full swing on the snap line is pure")
	_check(not GolfRound.is_pure_strike(0.95, 0.2, false, false, false) and not GolfRound.is_pure_strike(0.6, 0.0, false, false, false)
			and not GolfRound.is_pure_strike(1.0, 0.0, true, false, false) and not GolfRound.is_pure_strike(1.0, 0.0, false, false, true),
			"a miss-hit, a half swing, a putt or a computer's shot is not")
	_check(GolfRound.crowd_should_build(1.5, 140.0, false) and not GolfRound.crowd_should_build(12.0, 140.0, false)
			and GolfRound.crowd_should_build(0.8, 9.0, true) and not GolfRound.crowd_should_build(0.8, 3.0, true),
			"the gallery wills in approaches near the pin and long putts, not tap-ins")


func _test_quick_pace(meter: SwingMeter, roll: PackedFloat32Array) -> void:
	var timed := func(quick: bool, power_at: int) -> float:
		var r := LinksPowerStroke.Run.new(LinksPowerStroke.Mode.PUTT, quick)
		var t := 0.0
		while not r.done and t < 20.0:
			r.advance(0.004)
			t += 0.004
			if r.rising and r.pos == power_at and r.power_pos == 0:
				r.click_power()
			if not r.rising and r.pos == LinksPowerStroke.SNAP:
				r.click_snap()
		return t
	var cam := RoundCamera.new()
	cam._fly_length = 400.0
	var slow_fly := cam._fly_seconds()
	cam.quick = true
	_check(cam._fly_seconds() < slow_fly and cam._fly_seconds() >= 2.5,
			"a Quick hole flyover is shorter (%.1f s, was %.1f s)" % [cam._fly_seconds(), slow_fly])
	cam.hole_out_view(Vector3(0, 0, 50), Vector3(0, 0, 1))
	_check(cam.outro_active() and cam._outro_pos.z < 50.0 and cam._outro_pos.y > 3.0, "the hole-out view stands back and up from the hole")
	cam.aim(Vector3.ZERO, Vector3(0, 0, 1), false)
	_check(not cam.outro_active(), "the next aim ends the hole-out view")
	cam.free()
	var quick_run := LinksPowerStroke.Run.new(LinksPowerStroke.Mode.PUTT, true)
	_check(quick_run.pos == LinksPowerStroke.SNAP, "a Quick putt starts on the snap line")
	_check(LinksPowerStroke.Run.new(LinksPowerStroke.Mode.PUTT).pos == 0, "a Classic putt starts at the bottom")
	_check(not LinksPowerStroke.Run.new(LinksPowerStroke.Mode.FULL, true).quick, "full swings keep the game's timing")
	var classic_mid: float = timed.call(false, 41)
	var quick_mid: float = timed.call(true, 41)
	_check(classic_mid > 4.0 and quick_mid < 2.4, "a mid-meter putt: Classic %.2f s, Quick %.2f s" % [classic_mid, quick_mid])
	var quick_short: float = timed.call(true, 24)
	_check(quick_short < 1.5, "a short Quick putt is over in %.2f s" % quick_short)
	# Through the snap, Quick moves no faster than Classic does on a short putt.
	var through := func(quick: bool) -> int:
		var r := LinksPowerStroke.Run.new(LinksPowerStroke.Mode.PUTT, quick)
		while r.rising or r.pos > LinksPowerStroke.SNAP + 1:
			r.advance(0.004)
			if r.rising and r.pos == 22 and r.power_pos == 0:
				r.click_power()
		return r._need
	_check(through.call(true) >= through.call(false) - 1, "the snap is as easy to hit in Quick (%d vs %d frames)" % [through.call(true), through.call(false)])
	# Quick pace's fixed putting meters: 15 ft, 40 ft and the full stroke,
	# each a ruler in feet on the level.
	var full := PackedFloat32Array()
	for i in 21:
		full.append(110.0 * pow(maxf(float(i) / 20.0, 0.02), 2.0))  # 110 ft at the top
	_check_near(PuttMeterScale.top_for(full, 5.0), 15.0, 1e-6, "a 5-footer gets the 15 ft putting meter")
	_check_near(PuttMeterScale.top_for(full, 9.0), 15.0, 1e-6, "a 9-footer still the 15 ft meter")
	_check_near(PuttMeterScale.top_for(full, 14.0), 40.0, 1e-6, "a 14-footer the 40 ft meter")
	_check_near(PuttMeterScale.top_for(full, 80.0), 110.0, 1e-6, "a long putt the full stroke")
	var m15 := PuttMeterScale.for_hole(full, 6.0)
	var m15b := PuttMeterScale.for_hole(full, 3.0)
	_check_near(m15.power_for_value(0.5), m15b.power_for_value(0.5), 1e-9, "the same stroke on the same meter is the same power, whatever the putt")
	_check_near(m15.feet_for_power(m15.power_for_value(0.5)), 7.5, 0.05, "halfway up the 15 ft meter rolls 7.5 ft on the level")
	_check_near(m15.value_for_power(m15.power_for_value(0.3)), 0.3, 1e-4, "the meter's value and power convert both ways")
	_check_near(m15.power_for_value(0.0), 0.0, 1e-9, "the bottom of the meter is no stroke")
	var spacing := m15.feet_scale()
	_check(spacing.size() == 21 and is_equal_approx(spacing[10], 7.5) and is_equal_approx(spacing[20], 15.0), "the fixed meter's ticks are evenly spaced feet")
	var mlong := PuttMeterScale.for_hole(full, 60.0)
	_check_near(mlong.power_for_value(1.0), 1.0, 1e-6, "the long meter's top is the full stroke")
	_check_near(PuttMeterScale.bare().power_for_value(0.42), 0.42, 1e-9, "the bare meter is the full meter's power")
	_check_near(CaddieAdvice.meter_value(m15.power_for_value(0.6), true, false, m15), 0.6, 1e-4, "the caddie reads a putt on the fixed meter")
	var putter: Club = null
	var seven: Club = null
	for c in Club.standard_set():
		if c.is_putter:
			putter = c
		elif c.short_name == "7i":
			seven = c
	var short_roll := GolfRound.putt_roll_feet(StandardShotModel.new(), putter, Surface.Type.GREEN, 0.3)
	_check(short_roll[20] < roll[20] * 0.6 and short_roll[20] > 0.0, "the short putting meter's top rolls less (%.1f of %.1f ft)" % [short_roll[20], roll[20]])
	# The fixed meter's reading of feet, read off the full scale, against
	# simulating the stroke it gives.
	var real15 := PuttMeterScale.for_hole(roll, 5.0)
	var worst := 0.0
	for v in [0.2, 0.4, 0.6, 0.8, 1.0]:
		var p := real15.power_for_value(v)
		var sim := GolfRound.putt_roll_feet(StandardShotModel.new(), putter, Surface.Type.GREEN, p)
		worst = maxf(worst, absf(sim[20] - v * real15.top_ft))
	_check(worst < 0.25, "the 15 ft meter's marks are within %.2f ft of the real roll" % worst)
	# The full swing reads in carry yards.
	meter.mode = LinksPowerStroke.Mode.FULL
	meter.set_yard_scale(PackedFloat32Array([0.25, 0.5, 0.75, 1.0]), PackedFloat32Array([40.0, 80.0, 120.0, 160.0]))
	_check_near(meter.yards_for_value(0.6), 96.0, 1e-4, "the swing meter reads carry yards between its marks")
	_check_near(meter.yards_for_value(0.1), 16.0, 1e-4, "and from the snap line")
	_check_near(meter.yards_for_value(-0.2), 0.0, 1e-6, "nothing below the snap line")
	if seven != null:
		var model := StandardShotModel.new()
		var half := GolfRound.carry_yards(model, seven, Surface.Type.FAIRWAY, false, 0.5)
		var whole := GolfRound.carry_yards(model, seven, Surface.Type.FAIRWAY, false, 1.0)
		_check(whole > half and half > 10.0, "carry grows with the swing (%.0f, %.0f yd)" % [half, whole])
	meter.set_yard_scale(PackedFloat32Array(), PackedFloat32Array())


func _test_scorecard() -> void:
	_check(Scorecard.score_name(1, 3) == "Hole in one", "ace")
	_check(Scorecard.score_name(3, 4) == "Birdie", "birdie")
	_check(Scorecard.score_name(2, 5) == "Albatross", "albatross")
	_check(Scorecard.score_name(9, 4) == "+5", "+5")
	var pars: Array[int] = [4, 3, 5]
	var card := Scorecard.new(pars)
	card.record(0, 5)
	card.record(1, 2)
	_check(card.total_strokes() == 7, "total")
	_check(Scorecard.format_to_par(card.to_par()) == "E", "even")
	card.record(2, 7)
	_check(Scorecard.format_to_par(card.to_par()) == "+2", "+2")
	var board := GolfRound.leaderboard_lines([["Ann", "70 (-2)"], ["Bob", "72 (E)"], ["Cy", "72 (E)"], ["Di", "75 (+3)"]])
	_check(board == _strs(["1. ANN  70 (-2)", "T2. BOB  72 (E)", "T2. CY  72 (E)", "4. DI  75 (+3)"]), "leaderboard ties: %s" % [board])
	# An 18-hole card gets an Out column after the ninth.
	var s18 := RoundSetup.new()
	s18.mode = GameModes.Mode.STABLEFORD
	var pars18: Array[int] = []
	var numbers: Array[int] = []
	for i in 18:
		pars18.append(4)
		numbers.append(i + 1)
	var scoring := RoundScoring.new(s18, pars18, numbers)
	for i in 10:
		scoring.cards[0].record(i, 5)
	var panel := ScorecardPanel.new()
	panel._ready()  # not in the tree yet: nodes added now only get _ready() once the main loop runs
	panel.show_round(scoring, "Test")
	var grid: GridContainer = panel._grid
	_check(grid.columns == 21, "scorecard: 18 holes, Out and Tot")
	# Rows: hole, par, score, points.
	_check(grid.get_child_count() == 21 * 4, "scorecard: every row has the Out column (%d cells)" % grid.get_child_count())
	_check((grid.get_child(21 + 10) as Label).text == "36", "scorecard: par out")
	_check((grid.get_child(42 + 10) as Label).text == "45", "scorecard: strokes out")
	_check((grid.get_child(63 + 10) as Label).text == "9", "scorecard: points out")
	_check(not panel._support.visible, "scorecard: no Support line mid-round")
	panel.show_support()
	_check(panel._support.visible, "scorecard: Support line on the final card")
	panel.show_round(scoring, "Test")
	_check(not panel._support.visible, "scorecard: Support line goes when the card is redrawn")
	# The TV card rings a birdie and boxes a bogey; the paper card colours them.
	var tvcard := Scorecard.new([4, 4, 3] as Array[int])
	tvcard.record(0, 3)
	tvcard.record(1, 5)
	tvcard.record(2, 3)
	panel.show_card(tvcard, "Test")
	var birdie := panel._grid.get_child(11) as Label
	var bogey := panel._grid.get_child(12) as Label
	var par_cell := panel._grid.get_child(13) as Label
	var ring := birdie.get_theme_stylebox("normal") as StyleBoxFlat
	var box := bogey.get_theme_stylebox("normal") as StyleBoxFlat
	_check(birdie.text == "3" and ring != null and ring.corner_radius_top_left > 10 and ring.border_width_top > 0, "scorecard: TV card rings a birdie")
	_check(bogey.text == "5" and box != null and box.corner_radius_top_left < 6, "scorecard: TV card boxes a bogey")
	_check(not par_cell.has_theme_stylebox_override("normal"), "scorecard: a par is unmarked")
	_check(panel._title.text == "TEST", "scorecard: TV title in capitals")
	panel.paper = true
	panel.show_card(tvcard, "Test")
	_check(not (panel._grid.get_child(11) as Label).has_theme_stylebox_override("normal"), "scorecard: paper card has no rings")
	_check(panel._title.text == "Test", "scorecard: paper title as written")
	# The putt's card leaves out carry and height.
	var rows := BroadcastOverlay.shot_card_rows({"putt": "12 ft", "carry": "-", "roll": "-", "total": "12 ft", "height": "-", "lie": "In the hole", "to_pin": "-"})
	_check(rows.size() == 2 and rows[0] == ["PUTT", "12 ft"] and rows[1] == ["LIE", "In the hole"], "shot card: putt rows, no total the same as the putt %s" % [rows])
	rows = BroadcastOverlay.shot_card_rows({"putt": "17 ft", "total": "14 ft", "lie": "Green", "to_pin": "3 ft"})
	_check(rows.size() == 4 and rows[1] == ["TOTAL", "14 ft"], "shot card: a putt that came up short keeps its total %s" % [rows])
	_check(BroadcastOverlay.shot_card_rows({"carry": "201 yd", "roll": "12 yd", "total": "213 yd", "height": "90 ft", "lie": "Fairway", "to_pin": "150 yd"}).size() == 6, "shot card: full shot rows")
	# Menu tile names step down to fit.
	_check(MenuHome.fit_size("PLAY", 200.0) == 30, "menu tile: short name keeps its size")
	_check(MenuHome.fit_size("COURSE DESIGNER", 170.0) < 30, "menu tile: long name steps down")
	_check(Support.URL.begins_with("https://ko-fi.com/"), "support: Ko-fi page")
	var seen := "user://test_support.cfg"
	DirAccess.remove_absolute(seen)
	_check(not Support.thank_once(seen, 0.0), "support: no after-round line before five hours of play")
	_check(not Support.thank_once(seen, 4.6 * 3600.0), "support: still none at 4.6 hours")
	_check(Support.thank_once(seen, 5.1 * 3600.0), "support: the line shows after about five hours")
	_check(not Support.thank_once(seen), "support: and never again")
	DirAccess.remove_absolute(seen)
	panel.free()


func _test_player_stats() -> void:
	var path := "user://test_stats_only.cfg"
	var old := "user://test_support_carry.cfg"
	var was_path := PlayerStats.file
	var was_support := PlayerStats.support_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var carry := ConfigFile.new()
	carry.set_value("support", "played_s", 7200.0)
	carry.save(old)
	PlayerStats.file = path
	PlayerStats.support_path = old
	PlayerStats.reread()
	_check(is_equal_approx(PlayerStats.play_seconds(), 7200.0), "stats: Support's play time is carried over")
	PlayerStats.add_play_time(30.0, "2026-11-24")
	PlayerStats.add_play_time(90.0, "2026-11-25")
	_check(is_equal_approx(PlayerStats.play_seconds(), 7320.0) and PlayerStats.get_int("time", "days") == 2, "stats: play time and days played")
	var days := PlayerStats.recent_days(3, "2026-11-25")
	_check(days.size() == 3 and is_equal_approx(days[1], 30.0) and is_equal_approx(days[2], 90.0), "stats: the last days, oldest first")
	_check(PlayerStats.score_key(3, 4) == "birdie" and PlayerStats.score_key(2, 5) == "albatross" and PlayerStats.score_key(7, 4) == "worse"
		and PlayerStats.score_key(6, 4) == "double", "stats: score names")
	PlayerStats.note_round_start("Kettle Hollow")
	PlayerStats.note_shot("Dr", 250.0, false, false, 380.0, true, 1, "")
	PlayerStats.note_shot("7i", 140.0, false, false, 130.0, false, -1, "")
	PlayerStats.note_shot("7i", 120.0, false, false, 130.0, false, -1, "water")
	_check(PlayerStats.note_shot("Pt", 6.0, true, true, 6.0, false, -1, "") == "putt", "stats: longest putt holed")
	PlayerStats.note_hole("Kettle Hollow", 4, 3, false)
	PlayerStats.note_hole("Kettle Hollow", 4, 0, true)
	PlayerStats.note_green(true)
	PlayerStats.note_round_done("Kettle Hollow", 9, 40, 4)
	PlayerStats.note_round_done("Kettle Hollow", 9, 38, 2)
	_check(PlayerStats.get_int("shots", "total") == 4 and PlayerStats.get_int("putts", "holed") == 1, "stats: shots and putts")
	_check(PlayerStats.favourite_club() == "7i", "stats: favourite club leaves the putter out")
	_check(is_equal_approx(PlayerStats.get_float("drives", "longest_m"), 250.0) and PlayerStats.get_int("drives", "fairways") == 1, "stats: drives and fairways")
	_check(PlayerStats.get_int("scores", "birdie") == 1 and PlayerStats.get_int("holes", "picked_up") == 1, "stats: a birdie, and a hole picked up")
	_check(PlayerStats.get_int("shots", "water") == 1, "stats: balls in the water")
	var best := PlayerStats.best_rounds()
	_check(best.size() == 1 and best[0][2] == 38, "stats: the best round per course")
	var labels: Array = PlayerStats.headline().map(func(r: Array) -> String: return r[0])
	_check(labels.has("Time played") and labels.has("Longest drive") and labels.has("Favourite club"), "stats: the headline rows")
	_check(PlayerStats.index_trend([100, 120, 90, 80]).size() == 2, "stats: an index from the third round on")
	PlayerStats.write_summary()
	PlayerStats.reread()
	var c := ConfigFile.new()
	c.load(path)
	_check((c.get_value("summary", "rows", []) as Array).size() > 5, "stats: the launcher's summary is written")
	_check(PlayerStats.format_time(7320.0) == "2 h 2 min" and PlayerStats.format_time(1800.0) == "30 min", "stats: time worded")
	PlayerStats.reset()
	_check(PlayerStats.play_seconds() == 0.0 and PlayerStats.get_int("shots", "total") == 0, "stats: reset")
	PlayerStats.reread()
	_check(PlayerStats.play_seconds() == 0.0, "stats: a reset doesn't bring Support's old time back")
	# The anonymous count: the run's total every 5 minutes of play and when
	# play stops, kept so the next start sends the last one again.
	_check(not PlayCount.active() or PlayCount.log_only, "count: never from a headless test run")
	_check(PlayCount.is_build("f191d18") and not PlayCount.is_build("dev"), "count: only released builds count")
	_check(PlayCount.platform("Windows", "x86_64") == "windows" and PlayCount.platform("macOS", "arm64") == "macos-arm64"
		and PlayCount.platform("Web", "wasm32") == "web", "count: platform names")
	_check(PlayCount.url_for("play/web", "abcdef12", 3, 300, "f191d18").begins_with(PlayCount.URL + "?e=play%2Fweb&v=f191d18&s=abcdef12&n=3&t=300&rnd="), "count: the address")
	PlayCount.log_only = true
	PlayCount.sent_log.clear()
	PlayCount._run_play_s = 0.0
	PlayCount._reported_s = 0
	PlayCount._reports = 0
	PlayCount.add_play(PlayCount.EVERY_S * 2.0 + 10.0)
	_check(PlayCount.sent_log.size() == 1 and PlayCount.sent_log[0].contains("&t=610&"), "count: the run's total, once it's 5 minutes on")
	PlayCount.add_play(PlayCount.EVERY_S - 1.0)
	_check(PlayCount.sent_log.size() == 1, "count: not before another 5 minutes")
	PlayCount.add_play(2.0)
	PlayCount.flush()
	_check(PlayCount.sent_log.size() == 2 and PlayCount.sent_log[1].contains("&t=911&") and PlayCount.sent_log[1].contains("&n=2&"), "count: total and number go up")
	PlayCount.add_play(3.0)
	PlayCount.flush()
	_check(PlayCount.sent_log.size() == 2, "count: no report for a few seconds")
	var kept: Array = PlayerStats._data().get_value("count", "runs", [])
	_check(kept.size() == 1 and int(kept[0].t) == 911 and kept[0].s == PlayCount.run_id(), "count: the run's last total is kept for the next start")
	# The next start: a new run id, and the old run's total sent again.
	PlayerStats._data().set_value("count", "runs", [{"s": "0011223344556677", "t": 1234, "n": 4, "v": "ff3633c", "p": "linux"}])
	PlayCount._started = false
	PlayCount.sent_log.clear()
	PlayCount.start()
	_check(PlayCount.sent_log.size() == 2 and PlayCount.sent_log[0].contains("e=start%2F") and PlayCount.sent_log[1].contains("e=play%2Flinux&v=ff3633c&s=0011223344556677&n=5&t=1234&"),
		"count: an earlier run's last total goes again at start")
	_check((PlayerStats._data().get_value("count", "runs", []) as Array).is_empty(), "count: and is forgotten once it's through")
	PlayCount.set_enabled(false)
	PlayCount.add_play(PlayCount.EVERY_S * 3.0)
	PlayCount.flush()
	_check(PlayCount.sent_log.size() == 2, "count: nothing when turned off")
	PlayCount.set_enabled(true)
	PlayCount.log_only = false
	PlayCount.sent_log.clear()
	PlayerStats.file = was_path
	PlayerStats.support_path = was_support
	PlayerStats.reread()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(old))


## The same cases as test_game_modes in libs/olcore/tests/test_main.cpp.
func _test_game_modes() -> void:
	_check(GameModes.stableford_points(4, 4) == 2, "stableford par")
	_check(GameModes.stableford_points(3, 4) == 3, "stableford birdie")
	_check(GameModes.stableford_points(2, 5) == 5, "stableford albatross")
	_check(GameModes.stableford_points(6, 4) == 0, "stableford double bogey")
	_check(GameModes.stableford_points(9, 4) == 0, "stableford never negative")
	_check(GameModes.stableford_points(0, 4) == 0, "stableford unplayed")
	var pars: Array[int] = [4, 3, 5]
	var card := Scorecard.new(pars)
	card.record(0, 5)
	card.record(1, 2)
	_check(GameModes.stableford_total(card) == 4, "stableford total")

	var bb := GameModes.best_ball([_ints([5, 3, 0]), _ints([4, 4, 0])])
	_check(bb == _ints([4, 3, 0]), "best ball %s" % [bb])

	var sk := GameModes.skins([_ints([4, 3, 4, 5, 0]), _ints([5, 3, 5, 5, 0]), _ints([5, 4, 6, 5, 0])])
	_check(sk.skins == _ints([3, 0, 0]), "skins %s" % [sk.skins])
	_check(sk.hole_winner == _ints([0, -1, 0, -1, -2]), "skin winners %s" % [sk.hole_winner])
	_check(sk.carried == 1, "skin carried")
	var part := GameModes.skins([_ints([4, 3]), _ints([3, 0])])
	_check(part.skins[1] == 1 and part.hole_winner[1] == -2, "incomplete hole doesn't count")

	var a := _ints([4, 3, 5, 4, 0, 0, 0, 0, 0])
	var b := _ints([5, 4, 5, 5, 0, 0, 0, 0, 0])
	var m := GameModes.match_status(a, b)
	_check(m.up == 3 and m.played == 4 and m.remaining == 5 and not m.finished and not m.dormie, "match after 4: %s" % m)
	_check(GameModes.match_text(m) == "3 up", "3 up")
	a[4] = 4
	b[4] = 5
	m = GameModes.match_status(a, b)
	_check(m.up == 4 and m.remaining == 4 and m.dormie and GameModes.match_text(m) == "4 up (dormie)", "dormie: %s" % m)
	a[5] = 3
	b[5] = 4
	m = GameModes.match_status(a, b)
	_check(m.finished and m.played == 6 and m.remaining == 3 and GameModes.match_text(m) == "5 & 3", "won early: %s" % m)
	m = GameModes.match_status(_ints([4, 4, 4]), _ints([4, 3, 5]))
	_check(m.up == 0 and m.finished and GameModes.match_text(m) == "Halved", "halved")
	m = GameModes.match_status(_ints([4, 4, 3]), _ints([4, 4, 4]))
	_check(m.up == 1 and m.finished and m.remaining == 0 and GameModes.match_text(m) == "1 up", "won on the last")
	m = GameModes.match_status(_ints([5, 0]), _ints([4, 0]))
	_check(m.up == -1 and m.played == 1 and m.dormie and GameModes.match_text(m) == "1 up (dormie)", "B dormie")
	_check(GameModes.match_text(GameModes.match_status(_ints([0, 0]), _ints([0, 0]))) == "All square", "all square")


## The same cases as test_handicaps in libs/olcore/tests/test_main.cpp.
func _test_handicaps() -> void:
	_check(Handicap.div_round(95, 10) == 10 and Handicap.div_round(94, 10) == 9, "div_round")
	_check(Handicap.div_round(-95, 10) == -10 and Handicap.div_round(-94, 10) == -9, "div_round negative")
	var r := Handicap.stroke_ranks(_ints([8, 2, 16, 4, 12, 18, 6, 14, 10]))
	_check(r == _ints([4, 1, 8, 2, 6, 9, 3, 7, 5]), "back nine ranks: %s" % [r])
	r = Handicap.stroke_ranks(_ints([0, 3, 0, 1]))
	_check(r == _ints([3, 2, 4, 1]), "missing index ranks last: %s" % [r])
	var ranks := _ints([3, 1, 2])
	_check(Handicap.strokes(4, ranks) == _ints([1, 2, 1]), "4 over 3 holes")
	_check(Handicap.strokes(6, ranks) == _ints([2, 2, 2]), "6 over 3 holes")
	_check(Handicap.strokes(0, ranks) == _ints([0, 0, 0]), "scratch")
	_check(Handicap.strokes(-1, ranks) == _ints([-1, 0, 0]), "plus 1 gives back on the easiest")
	_check(Handicap.strokes(-4, ranks) == _ints([-2, -1, -1]), "plus 4")
	_check(Handicap.net_scores(_ints([5, 3, 0, 2]), _ints([1, 2, 1, 3])) == _ints([4, 1, 0, 1]), "net scores")
	_check(Handicap.net_scores(_ints([4, 4]), _ints([-1, 0])) == _ints([5, 4]), "net with a plus handicap")
	_check(Handicap.playing_handicap(100, 18, 95) == 10, "9.5 rounds up")
	_check(Handicap.playing_handicap(184, 18, 100) == 18, "18.4")
	_check(Handicap.playing_handicap(184, 9, 100) == 9, "9.2 over nine")
	_check(Handicap.playing_handicap(-14, 18, 100) == -1, "plus 1.4")
	_check(Handicap.playing_handicap(Handicap.NONE, 18, 100) == 0, "no index plays scratch")
	var card := Scorecard.new(_ints([4, 3, 5]))
	card.record(0, 9)
	card.record(1, 4)
	card.record(2, 5)
	_check(Handicap.adjusted_gross(card, _ints([1, 0, 0]), true) == 16, "net double bogey cap")
	_check(Handicap.adjusted_gross(card, _ints([0, 0, 0]), false) == 18, "par + 5 cap")
	_check(Handicap.score_differential(85, 72, 18) == 130, "differential")
	_check(Handicap.score_differential(42, 36, 9) == 120, "nine-hole differential")
	_check(Handicap.score_differential(70, 72, 18) == -20, "under par")
	_check(Handicap.score_differential(41, 35, 7) == 154, "seven holes")
	_check(Handicap.rounds_used(2) == 0 and Handicap.rounds_used(6) == 2 and Handicap.rounds_used(19) == 7, "rounds used")
	_check(Handicap.rounds_used(20) == 8 and Handicap.rounds_used(40) == 8, "rounds used tops out at 8")
	_check(Handicap.index(_ints([130, 120])) == Handicap.NONE, "two rounds: no index")
	_check(Handicap.index(_ints([130, 120, 150])) == 100, "three rounds")
	_check(Handicap.index(_ints([130, 120, 150, 140])) == 110, "four rounds")
	_check(Handicap.index(_ints([130, 125, 150, 140, 160, 170])) == 118, "six rounds")
	var many: Array[int] = []
	for i in 25:
		many.append(100 + i * 10)
	_check(Handicap.index(many) == 185, "most recent 20: %d" % Handicap.index(many))
	_check(Handicap.index(_ints([700, 650, 800])) == Handicap.MAX_TENTHS, "capped at 54")
	_check(Handicap.index(_ints([-300, -250, -200])) == Handicap.MIN_TENTHS, "capped at +10")
	_check(Handicap.format(123) == "12.3" and Handicap.format(-14) == "+1.4", "format")
	_check(Handicap.format(0) == "0.0" and Handicap.format(Handicap.NONE) == "-", "format scratch and none")
	_check(Handicap.parse("12.3") == 123 and Handicap.parse("+1.4") == -14 and Handicap.parse("8") == 80, "parse")
	_check(Handicap.parse("") == Handicap.NONE and Handicap.parse("abc") == Handicap.NONE, "parse rejects")


func _test_player_profiles() -> void:
	var p := PlayerProfiles.load_saved()
	_check(not p.has_player("Ann"), "no profile yet")
	_check(p.index_of("Ann") == Handicap.NONE, "no index yet")
	p.set_start_index("Ann", 200)
	_check(p.index_of("ann ") == 200, "names match without case or spaces")
	var pars := _ints([4, 4, 3, 5, 4, 4, 3, 5, 4])
	var ranks := Handicap.stroke_ranks(_ints([1, 3, 5, 7, 9, 11, 13, 15, 17]))
	var short := Scorecard.new(_ints([4, 4, 3]))
	for h in 3:
		short.record(h, 5)
	_check(not p.record_round("Ann", short, _ints([1, 2, 3]), "Test", "2026-10-31"), "three holes don't count")
	var card := Scorecard.new(pars)
	_check(not p.record_round("Ann", card, ranks, "Test", "2026-10-31"), "an unfinished round doesn't count")
	# 45 on a par 36: 9 over, so 18.0 scaled to 18 holes.
	for h in 9:
		card.record(h, pars[h] + 1)
	for _n in 3:
		_check(p.record_round("Ann", card, ranks, "Test", "2026-10-31"), "a full nine counts")
	_check(p.rounds("Ann").size() == 3 and p.rounds("Ann")[0].differential == 180, "rounds kept: %s" % [p.rounds("Ann")])
	_check(p.has_record("Ann") and p.index_of("Ann") == 160, "index from three rounds: %d" % p.index_of("Ann"))
	var c := p.career("Ann")
	_check(c.rounds == 3 and c.holes == 27 and c.strokes == 135 and c.par == 108 and c.stat_holes == 0, "career totals: %s" % c)
	var stats := {"holes": 9, "fairways": 4, "fairway_holes": 7, "gir": 3, "putts": 16}
	_check(p.record_round("Ann", card, ranks, "Test", "2026-10-31", stats), "a round with stats")
	_check(p.rounds("Ann").back().putts == 16 and p.rounds("Ann").back().gir == 3, "stats on the round")
	c = p.career("Ann")
	_check(c.rounds == 4 and c.stat_holes == 9 and c.fairways == 4 and c.fairway_holes == 7 and c.putts == 16, "career stats: %s" % c)
	var text := PlayerProfiles.career_text(c)
	_check(text == "Average 90.0 per 18   Fairways 57%   Greens 33%   Putts 32.0 per 18", "career text: %s" % text)
	_check(PlayerProfiles.career_text(p.career("Nobody")).is_empty(), "no career yet")
	# Personal records: a birdie and an eagle on a better round, and a drive.
	var good := Scorecard.new(pars)
	for h in 9:
		good.record(h, pars[h])
	good.record(0, 3)
	good.record(3, 3)
	var drive := {"holes": 9, "fairways": 4, "fairway_holes": 7, "gir": 3, "putts": 16, "longest_drive_yd": 281}
	_check(p.record_round("Bea", good, ranks, "Test", "2026-11-01", drive), "a good round")
	var rec := p.records("Bea")
	_check(rec.birdies == 1 and rec.eagles == 1 and rec.aces == 0 and rec.longest_drive_yd == 281, "records: %s" % rec)
	var rtext := PlayerProfiles.records_text(rec)
	_check(rtext == "Best 33 (-3) at Test   Longest drive 281 yd   1 birdie, 1 eagle", "records text: %s" % rtext)
	_check(PlayerProfiles.records_text(p.records("Nobody")).is_empty(), "no records yet")
	p.remove("Bea")
	# A profile saved before career stats starts from its rounds.
	p._cfg.set_value(PlayerProfiles._section("Old"), "rounds", [{"holes": 18, "gross": 90, "par": 72, "differential": 180}])
	_check(p.career("Old").rounds == 1 and p.career("Old").strokes == 90, "career from old rounds")
	p.remove("Old")
	p.save()
	var again := PlayerProfiles.load_saved()
	_check(again.names() == _strs(["Ann"]) and again.index_of("Ann") == 170, "profiles saved: %d" % again.index_of("Ann"))
	_check(again.career("Ann").putts == 16, "career saved")
	again.remove("Ann")
	_check(not again.has_player("Ann"), "profile removed")
	again.save()


func _test_handicap_scoring() -> void:
	var s := RoundSetup.new()
	s.names = _strs(["Ann", "Bob"])
	s.teams = _ints([0, 1])
	s.mode = GameModes.Mode.MATCH
	s.handicaps = true
	s.indexes = _ints([20, 80])  # 2.0 and 8.0: 1 and 4 strokes over nine at 100%
	var pars := _ints([4, 3, 5, 4, 4, 3, 5, 4, 4])
	var numbers := _ints([1, 2, 3, 4, 5, 6, 7, 8, 9])
	var si := _ints([5, 15, 3, 7, 1, 17, 11, 9, 13])
	var r := RoundScoring.new(s, pars, numbers, si)
	_check(r.playing == _ints([0, 3]), "match plays off the low: %s" % [r.playing])
	# Bob gets his strokes on the three hardest holes: 5, 3 and 1.
	_check(r.received[1] == _ints([1, 0, 1, 0, 1, 0, 0, 0, 0]), "strokes on the hardest: %s" % [r.received[1]])
	_check(r.label(1) == "Bob (3)", "label: %s" % r.label(1))
	r.cards[0].record(0, 4)
	r.cards[1].record(0, 5)
	_check(r.hole_result(0) == "Hole halved.", "a stroke halves the hole: %s" % r.hole_result(0))
	r.cards[0].record(1, 3)
	r.cards[1].record(1, 4)
	_check(r.hole_result(1) == "Ann wins the hole.", "no stroke on hole 2")
	_check(r.status_text() == "Match: Ann 1 up", "net match: %s" % r.status_text())

	s.mode = GameModes.Mode.STROKE
	r = RoundScoring.new(s, pars, numbers, si)
	_check(r.playing == _ints([1, 4]), "stroke play at 95%%: %s" % [r.playing])
	for h in 9:
		r.cards[0].record(h, pars[h] + 1)
		r.cards[1].record(h, pars[h] + 1)
	_check(r.scored_card(1).total_strokes() == 41 and r.scored_card(0).total_strokes() == 44, "net totals")
	_check(r.standings()[0] == ["Bob", "net 41 (+5)"], "net standings: %s" % [r.standings()])

	s.mode = GameModes.Mode.STABLEFORD
	r = RoundScoring.new(s, pars, numbers, si)
	r.cards[1].record(4, 5)  # bogey with a stroke on the hardest hole: net par
	_check(GameModes.stableford_total(r.scored_card(1)) == 2, "net Stableford")
	s.handicaps = false
	r = RoundScoring.new(s, pars, numbers, si)
	_check(r.playing == _ints([0, 0]) and r.label(0) == "Ann", "handicaps off")

	# Computer golfers play off their level's index.
	_check(RoundSetup.computer_index(OpponentSkill.Level.BEGINNER) == 240 and RoundSetup.computer_index(OpponentSkill.Level.TOUR) == -40, "computer indexes")
	s.handicaps = true
	s.mode = GameModes.Mode.STABLEFORD
	s.computer = _ints([RoundSetup.HUMAN, OpponentSkill.Level.BEGINNER])
	_check(s.index_of(1) == 240 and s.index_of(0) == 20, "the computer seat's index")
	r = RoundScoring.new(s, pars, numbers, si)
	_check(r.playing == _ints([1, 11]), "a weekend golfer gets strokes: %s" % [r.playing])


func _ints(values: Array) -> Array[int]:
	var out: Array[int] = []
	for v: int in values:
		out.append(v)
	return out


func _strs(values: Array) -> Array[String]:
	var out: Array[String] = []
	for v: String in values:
		out.append(v)
	return out


func _test_round_setup() -> void:
	var claim := RoundSetup.new()
	_check(claim.claim_first_player("Michael", ""), "creator: a new player takes over the standard Player 1")
	_check(claim.names[0] == "Michael", "creator: first player is the new one")
	_check(not claim.claim_first_player("Bob", ""), "creator: a second new player doesn't replace a named first player")
	_check(claim.claim_first_player("Mike", "michael"), "creator: renaming the first player follows them")
	_check(claim.names[0] == "Mike", "creator: renamed first player")
	_check(GolferSelectPanel.with_person(PlayerLook.default_look(), "Female_Adult_13").sex >= 0.5, "select golfer: a woman's look takes her sex")
	_check(GolferSelectPanel.with_person(PlayerLook.default_look(), "").person == "", "select golfer: Custom is the creator's body")
	_check(RoundSetupPanel.golfer_name(PlayerLook.default_look()) == "Man 2", "setup: the standard golfer is Man 2")
	var s := RoundSetup.new()
	_check(s.problem().is_empty(), "one player stroke play is fine")
	s.mode = GameModes.Mode.MATCH
	_check(not s.problem().is_empty(), "match play needs two")
	s.names = _strs(["A", "B"])
	s.teams = _ints([0, 1])
	_check(s.problem().is_empty(), "two-player match")
	s.mode = GameModes.Mode.BEST_BALL
	_check(not s.problem().is_empty(), "best ball needs three or four")
	s.names = _strs(["A", "B", "C"])
	s.teams = _ints([0, 0, 0])
	_check(not s.problem().is_empty(), "best ball needs both teams")
	s.teams = _ints([0, 1, 0])
	_check(s.problem().is_empty(), "best ball, three players")
	s.mode = GameModes.Mode.SCRAMBLE
	_check(s.problem().is_empty(), "scramble, three players")
	s.names = _strs(["A", "B", "a "])
	_check(not s.problem().is_empty(), "two players can't share a name")
	s.names = _strs(["A", "B", "C"])
	s.teams = _ints([1, 1, 1])
	_check(not s.problem().is_empty(), "scramble needs both teams")
	s.teams = _ints([0, 1, 0])
	s.mode = GameModes.Mode.BEST_BALL
	_check(s.hole_indices(18).size() == 18, "all 18")
	s.holes = RoundSetup.Holes.BACK_NINE
	_check(s.hole_indices(18) == _ints([9, 10, 11, 12, 13, 14, 15, 16, 17]), "back nine")
	_check(s.hole_indices(9).size() == 9, "a nine-hole course has no back nine")
	s.holes = RoundSetup.Holes.FRONT_NINE
	_check(s.hole_indices(18).back() == 8, "front nine")
	_check(s.tee_index(5) == 0, "back tees")
	s.tees = RoundSetup.Tees.FORWARD
	_check(s.tee_index(5) == 4 and s.tee_index(1) == 0, "forward tees")
	s.tees = RoundSetup.Tees.MIDDLE
	_check(s.tee_index(3) == 1, "middle tees")

	var path := "user://test_round.cfg"
	s.save(path)
	var loaded := RoundSetup.load_saved(path)
	_check(loaded.mode == GameModes.Mode.BEST_BALL and loaded.holes == RoundSetup.Holes.FRONT_NINE and loaded.tees == RoundSetup.Tees.MIDDLE, "setup saved")
	_check(loaded.names == s.names and loaded.teams == s.teams, "players saved")
	_check(loaded.computer == _ints([RoundSetup.HUMAN, RoundSetup.HUMAN, RoundSetup.HUMAN]), "everyone human by default")
	s.computer = _ints([RoundSetup.HUMAN, OpponentSkill.Level.TOUR, OpponentSkill.Level.BEGINNER])
	s.save(path)
	loaded = RoundSetup.load_saved(path)
	_check(loaded.computer == s.computer, "computer players saved: %s" % [loaded.computer])
	_check(not loaded.is_computer(0) and loaded.computer_level(1) == OpponentSkill.Level.TOUR and not loaded.all_computer(), "who is a computer")
	_check(not loaded.handicaps, "handicaps off by default")
	s.handicaps = true
	s.save(path)
	_check(RoundSetup.load_saved(path).handicaps, "handicaps saved")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_round_scoring() -> void:
	var s := RoundSetup.new()
	s.names = _strs(["Ann", "Bob"])
	s.teams = _ints([0, 1])
	s.mode = GameModes.Mode.MATCH
	var pars := _ints([4, 3, 5])
	var numbers := _ints([10, 11, 12])
	var r := RoundScoring.new(s, pars, numbers)
	_check(r.status_text() == "Match: All square", "match starts square: %s" % r.status_text())
	r.cards[0].record(0, 4)
	r.cards[1].record(0, 5)
	_check(r.hole_result(0) == "Ann wins the hole.", "hole result: %s" % r.hole_result(0))
	r.cards[0].record(1, 3)
	r.cards[1].record(1, 4)
	_check(r.decided(), "2 up with 1 to play is decided")
	_check(r.winner_text() == "Ann wins 2 & 1", "winner: %s" % r.winner_text())

	s.mode = GameModes.Mode.SKINS
	r = RoundScoring.new(s, pars, numbers)
	r.cards[0].record(0, 4)
	r.cards[1].record(0, 4)
	_check(r.hole_result(0) == "Tied: the skin carries over.", "skin tie: %s" % r.hole_result(0))
	r.cards[0].record(1, 4)
	r.cards[1].record(1, 3)
	_check(r.hole_result(1) == "Bob wins 2 skins.", "carried skins: %s" % r.hole_result(1))
	_check(r.status_text() == "Skins: Ann 0, Bob 2", "skins status: %s" % r.status_text())

	s.mode = GameModes.Mode.BEST_BALL
	s.names = _strs(["Ann", "Bob", "Cy"])
	s.teams = _ints([0, 1, 0])
	r = RoundScoring.new(s, pars, numbers)
	r.cards[0].record(0, 5)
	r.cards[1].record(0, 4)
	r.cards[2].record(0, 3)
	_check(r.team_name(0) == "Ann & Cy", "team name")
	_check(r.team_scores(0)[0] == 3, "team best ball")
	_check(r.hole_result(0) == "Ann & Cy win the hole, 3 to 4.", "best ball hole: %s" % r.hole_result(0))
	_check(r.winner_text() == "Ann & Cy win: 3 (-1)", "best ball winner: %s" % r.winner_text())

	# Shared-ball teams get one handicap from their players' indexes.
	var team_setup := RoundSetup.new()
	team_setup.names = _strs(["Ann", "Bob", "Cy", "Di"])
	team_setup.teams = _ints([0, 1, 0, 1])
	team_setup.computer = _ints([RoundSetup.HUMAN, RoundSetup.HUMAN, RoundSetup.HUMAN, RoundSetup.HUMAN])
	team_setup.indexes = _ints([300, 0, 100, 0])
	team_setup.handicaps = true
	var pars18: Array[int] = []
	for i in 18:
		pars18.append(4)
	team_setup.mode = GameModes.Mode.SCRAMBLE
	var ts := RoundScoring.new(team_setup, pars18, pars18)
	_check(ts.playing == _ints([8, 0, 8, 0]), "scramble team handicap 35/15%%: %s" % [ts.playing])
	team_setup.mode = GameModes.Mode.ALTERNATE_SHOT
	ts = RoundScoring.new(team_setup, pars18, pars18)
	_check(ts.playing == _ints([20, 0, 20, 0]), "alternate shot team handicap 50%%: %s" % [ts.playing])

	s.mode = GameModes.Mode.STABLEFORD
	r = RoundScoring.new(s, pars, numbers)
	r.cards[0].record(0, 3)
	r.cards[1].record(0, 4)
	r.cards[2].record(0, 6)
	_check(r.standings()[0] == ["Ann", "3 points"], "stableford leader: %s" % [r.standings()])
	_check(r.winner_text() == "Ann wins: 3 points", "stableford winner: %s" % r.winner_text())
	r.cards[1].record(0, 3)
	r.cards[2].record(0, 3)
	var tie := r.winner_text()
	_check(tie.begins_with("Tied at the top: ") and tie.ends_with(", 3 points") and "Ann" in tie and "Bob" in tie and "Cy" in tie and " and " in tie, "three-way tie: %s" % tie)


## The hole of test_drop_rules in libs/olcore/tests/test_main.cpp: a stream
## from z = 40 to 60, out of bounds beyond x = 30, a bunker round (10, 80),
## a cart path from x = -12 to -10 and the green within 5 m of the pin.
## A green tilted by `grad` (rise per metre along x and z), green within
## `radius` of the origin and fringe beyond.
class TiltTerrain extends CourseTerrain:
	var grad := Vector2.ZERO
	var radius := 15.0

	func _init(g: Vector2, r := 15.0) -> void:
		grad = g
		radius = r

	func height_at(x: float, z: float) -> float:
		return grad.x * x + grad.y * z

	func surface_at(x: float, z: float) -> int:
		return Surface.Type.GREEN if Vector2(x, z).length() <= radius else Surface.Type.FRINGE

	func normal_at(_x: float, _z: float) -> Vector3:
		return Vector3(-grad.x, 1.0, -grad.y).normalized()


func _test_green_reading() -> void:
	# A stimpmeter on the game's greens: the roll at 6 ft/s, frame by frame.
	var stimp := GreenRead.stimp(1, 1, true)
	_check_near(stimp, 5.263, 0.01, "stimp of medium, normal-speed greens")
	_check_near(GreenRead.stimp(2, 2, true), 7.453, 0.01, "stimp of firm, fast greens")
	_check(GreenRead.stimp(1, 2, true) > stimp and GreenRead.stimp(1, 0, true) < stimp, "faster greens roll further")
	_check(GreenRead.stimp(0, 1, true) < stimp, "soft greens roll less")
	_check(GreenRead.stimp(1, 1, false) > 1.0, "the standard model's greens have a stimp")
	_check(GreenRead.speed_text(1, 1, true) == "Medium, normal speed (stimp 5.3)", "speed text: %s" % GreenRead.speed_text(1, 1, true))

	# Rises to the golfer's left (+x) facing +z, so it falls right.
	var side_hill := TiltTerrain.new(Vector2(0.02, 0.0))
	var r := GreenRead.line(side_hill, Vector3.ZERO, Vector3(0, 0, 5))
	_check_near(r.side_percent, -2.0, 0.01, "falls right across the line")
	_check_near(r.rise_m, 0.0, 1e-6, "level along the line")
	_check(GreenRead.break_text(r.side_percent) == "Breaks left to right (moderate)", "break: %s" % GreenRead.break_text(r.side_percent))
	_check(GreenRead.break_text(0.1) == "Straight", "a flat line is straight")
	_check(GreenRead.break_text(0.6) == "Breaks right to left (gentle)", "gentle right to left")
	var up := GreenRead.line(TiltTerrain.new(Vector2(0, 0.01)), Vector3.ZERO, Vector3(0, 0.05, 5))
	_check_near(up.rise_m, 0.05, 1e-5, "uphill putt rises 5 cm")
	_check(GreenRead.lie_text(side_hill, Vector3.ZERO, Vector2(0, 1)) == "2.0%, falls right", "lie: %s" % GreenRead.lie_text(side_hill, Vector3.ZERO, Vector2(0, 1)))
	_check(GreenRead.length_text(0.7112) == "2' 4\"", "feet and inches")
	_check(GreenRead.length_text(0.1) == "4\"", "inches")
	_check(GreenRead.putt_text({"rise_m": 0.1524, "side_percent": 1.5}, true) == "6\" uphill, breaks right to left (moderate)", "putt read: %s" % GreenRead.putt_text({"rise_m": 0.1524, "side_percent": 1.5}, true))
	_check(GreenRead.putt_text({"rise_m": -0.005, "side_percent": 1.5}, false) == "Level", "level putt without the break")
	var orbit := GreenRead.orbit_from(Vector3(0, 3, 4), Vector3.ZERO)
	_check_near(orbit.z, 5.0, 1e-4, "orbit distance")
	var back: Array = GreenRead.orbit_pose(null, Vector3.ZERO, orbit)
	_check((back[0] as Vector3).distance_to(Vector3(0, 3, 4)) < 1e-3, "orbit pose round trip")
	var moved := GreenRead.orbit_moved(orbit, Vector2(0, 200), 0.01)
	_check(moved.y == GreenRead.ORBIT_MAX_PITCH and moved.z == GreenRead.ORBIT_MIN_DIST, "orbit limits")
	_check(GreenGrid.flow_speed(4.0) > GreenGrid.flow_speed(1.0), "dots run faster on steeper slopes")

	# Links 2003's aids by skill: Amateur, Professional, Championship, Elite.
	_check(GreenRead.assistant_level(0) == 2 and GreenRead.assistant_level(1) == 1, "assistant at Amateur and Professional")
	_check(GreenRead.assistant_level(2) == 0 and GreenRead.assistant_level(3) == 0, "no assistant at Championship and Elite")
	_check(GreenRead.grid_allowed(2) and not GreenRead.grid_allowed(3), "no grid at Elite")
	_check(GreenRead.views_for(0).size() == 5 and not GreenRead.views_for(3).has(GreenRead.View.OVERHEAD), "no Green Analyzer at Elite")
	var flat := FlatTerrain.new(Surface.Type.GREEN)
	var crouch: Array = GreenRead.view_pose(GreenRead.View.CROUCH, flat, Vector3.ZERO, Vector3(0, 0, 6))
	_check((crouch[0] as Vector3).z < 0.0 and (crouch[0] as Vector3).y < 1.0, "crouched low behind the ball")
	var behind: Array = GreenRead.view_pose(GreenRead.View.BEHIND_HOLE, flat, Vector3.ZERO, Vector3(0, 0, 6))
	_check((behind[0] as Vector3).z > 6.0, "behind the hole")
	var low: Array = GreenRead.view_pose(GreenRead.View.LOW_SIDE, side_hill, Vector3.ZERO, Vector3(0, 0, 6))
	_check((low[0] as Vector3).x < 0.0, "the low side is the side it falls to")

	# The breakline indicator stands taller on steeper ground.
	_check(BreaklineIndicator.height_for(3.0) > BreaklineIndicator.height_for(1.0), "steeper, taller breakline")
	var bl := BreaklineIndicator.new()
	bl.show_at(side_hill, Vector3(0, 0, 3))
	_check(bl.visible and bl.mesh.get_surface_count() == 1, "breakline builds")
	bl.free()
	# The grid's three looks build.
	var grid := GreenGrid.new()
	for style in [GreenGrid.Style.YELLOW, GreenGrid.Style.HEIGHT, GreenGrid.Style.SLOPE]:
		grid.style = style
		grid.build(side_hill, Vector3.ZERO, Vector3(0, 0, 6))
		_check(grid.mesh.get_surface_count() == 1, "grid style %d builds" % style)
	_check(GreenGrid.height_color(0.0).b > GreenGrid.height_color(0.0).r and GreenGrid.height_color(1.0).r > GreenGrid.height_color(1.0).b, "low blue, high red")
	# Off the main thread: the same grid as a build now; asking again for
	# the grid on show starts nothing.
	var now_verts := (grid.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	grid.build_async(side_hill, Vector3.ZERO, Vector3(0, 0, 6))
	_check(grid._job.is_empty(), "the grid on show is not built again")
	grid.now_ms = 0.0
	grid.build_async(side_hill, Vector3(16, 0, -10), Vector3(0, 0, 6))
	_check(not grid._job.is_empty(), "a new spot builds over frames")
	var frames := 0
	while not grid._job.is_empty() and frames < 1000:
		grid._process(0.0)
		frames += 1
	_check(grid._job.is_empty() and grid.mesh.get_surface_count() == 1
			and (grid.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > now_verts / 2,
			"the grid built over frames goes up")
	# Built ahead round the hole, a read on the green is up at once, the
	# same grid as one built in one go.
	var ahead := GreenGrid.new()
	ahead.now_ms = 0.0
	ahead.prewarm(side_hill, Vector3(0, 0, 6))
	frames = 0
	while not ahead._warm.is_empty() and frames < 5000:
		ahead._process(0.0)
		frames += 1
	ahead.build_async(side_hill, Vector3(3, 0, -2), Vector3(0, 0, 6))
	grid.build(side_hill, Vector3(3, 0, -2), Vector3(0, 0, 6))
	_check(ahead._job.is_empty() and ahead.mesh.get_surface_count() == 1
			and ahead.mesh.surface_get_array_len(0) == grid.mesh.surface_get_array_len(0),
			"a grid built ahead is up the moment the player is on the green")
	ahead.free()
	grid.free()


func _test_putting_practice() -> void:
	# Rises toward +z: putts from -z are uphill.
	var green := TiltTerrain.new(Vector2(0.0, 0.015))
	var hole := HoleData.new()
	hole.terrain = green
	hole.pin = Vector3.ZERO
	var pr := PuttingPractice.new(7)
	var spot := pr.setup(hole)
	_check(pr.cups.size() == PuttingPractice.MAX_CUPS, "six cups on a big green (%d)" % pr.cups.size())
	_check(pr.cups[0].is_equal_approx(Vector3.ZERO), "the hole's own pin is the first cup")
	for i in pr.cups.size():
		_check(green.surface_at(pr.cups[i].x, pr.cups[i].z) == Surface.Type.GREEN, "cup %d on the green" % i)
		for j in i:
			_check(Vector2(pr.cups[i].x - pr.cups[j].x, pr.cups[i].z - pr.cups[j].z).length() >= PuttingPractice.CUP_SPACING - 1e-4, "cups %d and %d apart" % [j, i])
	_check_near(Vector2(spot.x, spot.z).length(), 10.0 * 0.3048, 1e-3, "first ball 10 ft from the cup")
	var same := PuttingPractice.new(7)
	same.setup(hole)
	_check(same.cups == pr.cups and same.spot.is_equal_approx(pr.spot), "a seed gives the same green")

	pr.slope = PuttingPractice.Slope.UPHILL
	pr.new_spot()
	_check(pr.slope_found and float(GreenRead.line(green, pr.spot, pr.cup_position()).rise_m) > 0.03, "uphill putt")
	pr.slope = PuttingPractice.Slope.DOWNHILL
	pr.new_spot()
	_check(pr.slope_found and float(GreenRead.line(green, pr.spot, pr.cup_position()).rise_m) < -0.03, "downhill putt")
	pr.slope = PuttingPractice.Slope.LEFT_TO_RIGHT
	pr.new_spot()
	_check(pr.slope_found and float(GreenRead.line(green, pr.spot, pr.cup_position()).side_percent) < -0.5, "left-to-right putt")
	pr.slope = PuttingPractice.Slope.RIGHT_TO_LEFT
	pr.new_spot()
	_check(pr.slope_found and float(GreenRead.line(green, pr.spot, pr.cup_position()).side_percent) > 0.5, "right-to-left putt")
	pr.change_distance(3)
	_check_near(Vector2(pr.spot.x - pr.cup_position().x, pr.spot.z - pr.cup_position().z).length(), 20.0 * 0.3048, 1e-3, "20 ft putt")

	# Free putting keeps the spot and the tally.
	var at := pr.spot
	pr.record(pr.cup_position(), true)
	var miss := pr.record(pr.cup_position() + Vector3(0.3, 0, 0), false)
	_check(pr.spot.is_equal_approx(at), "free putting comes back to the same spot")
	_check(pr.putts == 2 and pr.holed == 1 and miss.contains("Holed 1 of 2 (50%)"), "tally: %s" % miss)
	_check(PuttingPractice.miss_text(Vector3(0, 0, -3), Vector3.ZERO, Vector3(0.1, 0, 0.3)) == "1' 0\" long, 4\" left", "miss text: %s" % PuttingPractice.miss_text(Vector3(0, 0, -3), Vector3.ZERO, Vector3(0.1, 0, 0.3)))

	# Around the clock: six in a row from 3 ft; a miss starts again.
	pr.next_drill()
	_check(pr.drill == PuttingPractice.Drill.CLOCK, "clock drill")
	_check_near(Vector2(pr.spot.x - pr.cup_position().x, pr.spot.z - pr.cup_position().z).length(), 3.0 * 0.3048, 1e-3, "clock ball 3 ft out")
	pr.record(pr.cup_position(), true)
	pr.record(pr.cup_position() + Vector3(0.2, 0, 0), false)
	_check(pr.status_text().contains("Ball 1 of 6"), "a miss starts the clock again")
	var last := ""
	for i in PuttingPractice.CLOCK_BALLS:
		last = pr.record(pr.cup_position(), true)
	_check(last.contains("all 6 in a row") and pr.clock_best == 6, "round the clock: %s" % last)

	# The lag ladder scores the putts that finish within 3 ft.
	pr.next_drill()
	_check(pr.drill == PuttingPractice.Drill.LADDER, "ladder drill")
	_check_near(Vector2(pr.spot.x - pr.cup_position().x, pr.spot.z - pr.cup_position().z).length(), 20.0 * 0.3048, 1e-3, "first rung 20 ft")
	pr.record(pr.cup_position() + Vector3(0.5, 0, 0), false)
	pr.record(pr.cup_position() + Vector3(2.0, 0, 0), false)
	pr.record(pr.cup_position(), true)
	var ladder := pr.record(pr.cup_position() + Vector3(0, 0, 0.8), false)
	_check(ladder.contains("Ladder: 3 of 4") and pr.ladder_best == 3, "ladder: %s" % ladder)

	pr.next_cup()
	_check(pr.cup == 1, "next cup")
	_check(PuttingPractice.find_cups(FlatTerrain.new(Surface.Type.FAIRWAY), Vector3.ZERO, RandomNumberGenerator.new()).size() == 1, "no green, just the pin")


func _test_putting_practice_round() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	var s := RoundSetup.new()
	s.names = _strs(["Ann", "Bob"])
	s.teams = _ints([0, 1])
	s.computer = _ints([RoundSetup.HUMAN, 1])
	s.putting = true
	GolfRound.setup = s
	game.start_round()
	_check(game.practice != null and game.players.size() == 1, "practice is for one player")
	_check(game.practice.cups.size() >= 3, "a practice green with several cups (%d)" % game.practice.cups.size())
	_check(game.lie == Surface.Type.GREEN and game.clubs[game.club_index].is_putter, "practice ball on the green, putter out")
	_check(game.hole.pin.is_equal_approx(game.practice.cup_position()), "the chosen cup is the hole")
	_check(game.putting_panel.visible and game.putting_panel.label.text.contains("Free putting"), "the practice panel shows")
	var from := game.ball_at
	game.auto_play_step()
	game.auto_play_step()
	_check(game.state == GolfRound.State.SHOT_RESULT and game.practice.putts == 1, "a practice putt is counted")
	game.auto_play_step()
	_check(game.state == GolfRound.State.AIM and game.ball_at.is_equal_approx(from), "the ball comes back to its spot")
	_check(game.strokes == 0 and game.card.holes_played() == 0, "practice keeps no score")
	game._on_putting_action(&"further")
	_check(game.practice.distance_index == PuttingPractice.DEFAULT_DISTANCE + 1, "] moves the ball further")
	game._on_putting_action(&"next_cup")
	_check(game.practice.cup == 1 and game.hole.pin.is_equal_approx(game.practice.cups[1]), "next cup is the hole")
	game._on_putting_action(&"read")
	_check(game.read_view == GreenRead.View.CROUCH, "read: crouched behind the ball")
	_check(game.camera.position.y - game.ball_at.y < 1.0, "the camera crouches")
	game._on_putting_action(&"drill")
	_check(game.practice.drill == PuttingPractice.Drill.CLOCK and game.read_view == GreenRead.View.PLAY, "clock drill, back behind the ball")
	_check_near(game._flat_distance(game.ball_at, game.hole.pin), 3.0 * 0.3048, 0.01, "clock ball 3 ft out")
	for i in 3:
		game.auto_play_step()
		game.auto_play_step()
		game.auto_play_step()
	_check(game.practice.putts == 4 and game.state == GolfRound.State.AIM, "clock putts counted")
	var before := game.hole_index
	game._on_putting_action(&"next_green")
	_check(game.hole_index == (before + 1) % game.holes.size() and game.lie == Surface.Type.GREEN, "next green")
	# The original's aids, on at Amateur skill.
	var keep := [game.graphics.skill, game.graphics.putting_assistant, game.graphics.breakline, game.graphics.putting_grid]
	game.graphics.skill = 0
	game.graphics.putting_assistant = true
	game.graphics.breakline = true
	game.graphics.putting_grid = 2
	game._apply_graphics()
	_check(game.green_grid.visible and game.green_grid.style == GreenGrid.Style.HEIGHT, "grid coloured by height")
	_check(game.assistant.visible and game.hud.meter.target > 0.0, "assistant line and power dot")
	_check(game.breakline.visible, "breakline at the aiming marker")
	game.graphics.skill = 3
	game._apply_graphics()
	_check(not game.green_grid.visible or game.broadcast, "no grid at Elite outside Broadcast")
	_check(not game.assistant.visible and game.hud.meter.target < 0.0, "no assistant at Elite")
	game.graphics.skill = keep[0]
	game.graphics.putting_assistant = keep[1]
	game.graphics.breakline = keep[2]
	game.graphics.putting_grid = keep[3]
	game._apply_graphics()
	GolfRound.setup = null


class RulesTerrain extends CourseTerrain:
	func height_at(x: float, z: float) -> float:
		return 0.01 * x + 0.02 * z

	func surface_at(x: float, z: float) -> int:
		if x > 30:
			return Surface.Type.OUT_OF_BOUNDS
		if Vector2(x, z - 100).length() < 5:
			return Surface.Type.GREEN
		if z >= 40 and z <= 60:
			return Surface.Type.WATER
		if Vector2(x - 10, z - 80).length() < 4:
			return Surface.Type.SAND
		return Surface.Type.FAIRWAY

	func free_drop_at(x: float, _z: float) -> bool:
		return x > -12 and x < -10


## RulesTerrain with a course hazard round (-5, 70) and the hole's bounds at
## x = 20, as in test_drop_rules_hazards_and_bounds (libs/olcore).
class BoundedRulesTerrain extends RulesTerrain:
	func hazard_at(x: float, z: float) -> bool:
		return Vector2(x + 5, z - 70).length() < 3

	func in_bounds(x: float, _z: float) -> bool:
		return x < 20


func _test_drop_rules_hazards_and_bounds() -> void:
	var t := BoundedRulesTerrain.new()
	var pin := Vector3(0, 2, 100)
	var side := DropRules.zone(DropRules.Option.LATERAL, Vector3(-5, 0, 75), Vector3.ZERO, pin, false, t)
	_check(DropRules.check(side, Vector3(-5, 0, 71), pin, t) == DropRules.Check.HAZARD, "no drop in a course hazard")
	_check(DropRules.check(side, Vector3(25, 0, 80), pin, t) == DropRules.Check.OUT_OF_BOUNDS, "no drop outside the hole")
	var free := DropRules.zone(DropRules.Option.FREE_DROP, Vector3(-11, 0, 70), Vector3.ZERO, pin, false, t)
	_check(free.found, "free relief beside the hazard")
	_check_spot(free.spot, -12.0840, 69.3776, "free relief beside the hazard")
	# The ball is dropped and rolls, ending somewhere legal (or placed after
	# two drops that roll out), the same way for the same seed.
	var model := StandardShotModel.new()
	for s in 6:
		var d := GolfRound.drop_and_roll(model, side, side.spot, pin, t, s)
		var at: Vector3 = d["spot"]
		var legal := DropRules.check(side, at, pin, t)
		_check(legal == DropRules.Check.OK or (legal == DropRules.Check.OUTSIDE_ZONE
				and Vector2(at.x - side.spot.x, at.z - side.spot.z).length() <= 2.0 * DropRules.CLUB_LENGTH + 0.01)
				or str(d["note"]).contains("placed"), "drop %d ends legal (%s, %s)" % [s, at, d["note"]])
		_check(absf(at.y - t.height_at(at.x, at.z)) < 0.05, "drop %d rests on the ground" % s)
	var d1 := GolfRound.drop_and_roll(model, side, side.spot, pin, t, 7)
	var d2 := GolfRound.drop_and_roll(model, side, side.spot, pin, t, 7)
	_check((d1["spot"] as Vector3).is_equal_approx(d2["spot"]), "a drop is the same for the same seed")
	# Chipping practice: spots round the green, off it, on playable ground.
	for s in 8:
		var cs := GolfRound.chip_spot(t, Vector3(0, 2, 100), Vector3.ZERO, s)
		var dist := Vector2(cs.x, cs.z - 100.0).length()
		var surf := t.surface_at(cs.x, cs.z)
		_check(dist >= GolfRound.CHIP_MIN - 0.01 and dist <= GolfRound.CHIP_MAX + 0.01 and surf != Surface.Type.GREEN
				and surf != Surface.Type.WATER and not t.hazard_at(cs.x, cs.z) and t.in_bounds(cs.x, cs.z),
				"chip spot %d is off the green, %.1f m out" % [s, dist])


## A hole whose ground ends at z = limit: judged where the ball stops.
class BoundedTerrain extends FlatTerrain:
	var limit := 0.0

	func in_bounds(_x: float, z: float) -> bool:
		return z < limit


func _test_rest_out_of_bounds() -> void:
	var start := Swing.launch_from_swing(_club("7i"), 1.0, 0.0, 0.0, Surface.Type.FAIRWAY)
	var t := BoundedTerrain.new(Surface.Type.FAIRWAY)
	t.limit = 1e9
	var free := BallPhysics.simulate_shot(start, t)
	_check(free.outcome == ShotResult.Outcome.REST, "rests in bounds")
	t.limit = free.rest.z - 1.0
	_check(BallPhysics.simulate_shot(start, t).outcome == ShotResult.Outcome.OUT_OF_BOUNDS, "rests out of bounds")
	t.limit = free.rest.z + 1.0
	_check(BallPhysics.simulate_shot(start, t).outcome == ShotResult.Outcome.REST, "rests just in bounds")


func _check_spot(actual: Vector3, x: float, z: float, what: String) -> void:
	_check_near(actual.x, x, 2e-3, what + " x")
	_check_near(actual.z, z, 2e-3, what + " z")


## Expected spots printed by test_drop_rules.
func _test_drop_rules_match_olcore() -> void:
	var t := RulesTerrain.new()
	var pin := Vector3(0, 2, 100)
	var tee := Vector3.ZERO
	_check(DropRules.penalty(DropRules.Reason.WATER) == 1 and DropRules.penalty(DropRules.Reason.FREE_RELIEF) == 0, "penalties")
	_check(DropRules.options(DropRules.Reason.WATER, false).size() == 2, "water options")
	_check(DropRules.options(DropRules.Reason.WATER, true).size() == 3, "lateral water options")
	var path := PackedVector3Array()
	for i in 14:
		path.append(Vector3(6.0 * i / 13, 3.0, 52.0 * i / 13))
	var entry := DropRules.water_entry(path, t)
	_check_spot(entry, 4.6154, 40.0, "entry")
	_check_near(entry.y, 0.8462, 2e-3, "entry height")
	var back := DropRules.zone(DropRules.Option.BACK_ON_LINE, entry, tee, pin, false, t)
	var side := DropRules.zone(DropRules.Option.LATERAL, entry, tee, pin, false, t)
	var again := DropRules.zone(DropRules.Option.STROKE_AND_DISTANCE, entry, tee, pin, false, t)
	_check(back.found and side.found and again.found, "water drops found")
	_check_spot(back.spot, 4.7113, 38.7537, "back on the line")
	_check_near(back.spot.y, 0.8222, 2e-3, "back on the line height")
	_check_spot(side.spot, 4.6346, 39.7507, "lateral")
	var zones: Array[DropRules.Zone] = [back, side, again]
	_check(DropRules.best(zones, pin) == 1, "lateral is nearer the pin")
	_check(DropRules.check(back, Vector3(entry.x, 0, 45), pin, t) == DropRules.Check.HAZARD, "in the water")
	_check(DropRules.check(side, Vector3(entry.x - 0.5, 0, entry.z - 0.01), pin, t) == DropRules.Check.NEARER_PIN, "nearer the pin")
	var sand := Vector3(10, 0, 80)
	var sand_back := DropRules.zone(DropRules.Option.BACK_ON_LINE, sand, tee, pin, true, t)
	var sand_side := DropRules.zone(DropRules.Option.LATERAL, sand, tee, pin, true, t)
	_check_spot(sand_back.spot, 10.4472, 79.1056, "sand back on the line")
	_check_spot(sand_side.spot, 10.1118, 79.7764, "sand lateral")
	_check(DropRules.check(sand_back, Vector3(10, 0, 75.5), pin, t) == DropRules.Check.NOT_SAND, "stays in the bunker")
	var free := DropRules.zone(DropRules.Option.FREE_DROP, Vector3(-11, 0, 20), tee, pin, false, t)
	_check(free.found, "free relief found")
	_check_spot(free.reference, -12.0581, 19.3344, "nearest point of relief")
	_check(DropRules.check(free, Vector3(-11, 0, 20), pin, t) == DropRules.Check.STILL_ON_PATH, "still on the path")


## Same seeds and inputs as test_opponent_rng_and_swings and
## test_expected_strokes in libs/olcore/tests/test_main.cpp.
func _test_opponent_skill_matches_olcore() -> void:
	var r := OpponentSkill.Rng.new(2003)
	_check(r.next() == 532058734 and r.next() == 1922934515, "xorshift32 sequence")
	var q := OpponentSkill.Rng.new(7)
	_check_near(q.uniform(), 0.000440598, 1e-9, "uniform")
	_check_near(q.normal(), 0.396480682, 1e-8, "normal")
	# strength, links strength, mishit, drive/approach/chip errors, putt
	# pace and line, then the Links ratings: tee, irons, chips, putts, power.
	var profiles := [
		[0.677574, 0.687500, 0.060000, 0.082238, 0.483752, 1.693133, 0.125143, 0.625714, 3.754286, 0.149692, 0.534615, 4.704615, 0.066379, 2.655172, 68, 0, 28, 0, 68],
		[0.777876, 0.765625, 0.025000, 0.063434, 0.373144, 1.306004, 0.095348, 0.476739, 2.860435, 0.106615, 0.380769, 3.350769, 0.054762, 2.190476, 70, 0, 45, 0, 78],
		[0.894444, 0.843750, 0.008000, 0.047762, 0.280955, 0.983343, 0.073532, 0.367660, 2.205957, 0.082923, 0.296154, 2.606154, 0.049020, 1.960784, 72, 27, 63, 8, 89],
		[1.000000, 0.937500, 0.002000, 0.039027, 0.229570, 0.803495, 0.060750, 0.303750, 1.822500, 0.068923, 0.246154, 2.166154, 0.044237, 1.769492, 73, 39, 70, 15, 100],
	]
	var swings := [
		[[0.896404, 0.221450, 7.786821], [0.873212, -0.146992, 8.072734], [0.896988, 0.396496, 2.723202], [0.810088, 0.050000, 5.798891]],
		[[0.821298, 0.266047, 11.291252], [0.809778, 0.233342, 5.946137], [0.650314, 0.309248, 11.873928], [0.859648, 0.050000, 9.958976]],
		[[0.896325, 0.333600, 10.618287], [0.964201, 0.525815, 11.520573], [1.000000, -0.009076, 13.528700], [0.889837, 0.050000, 10.657724]],
		[[0.867148, -0.290413, 8.616788], [1.000000, 0.172952, 6.588064], [0.910087, 0.136453, 6.190413], [0.936964, 0.050000, 9.099603]],
	]
	var s := OpponentSkill.Rng.new(42)
	for level in OpponentSkill.LEVEL_NAMES.size():
		var skill := OpponentSkill.new(level)
		var p: Array = profiles[level]
		var got := [skill.strength, skill.links_strength, skill.mishit_chance,
			skill.shots[0][0], skill.shots[0][1], skill.shots[0][2], skill.shots[1][0], skill.shots[1][1], skill.shots[1][2],
			skill.shots[2][0], skill.shots[2][1], skill.shots[2][2], skill.shots[3][0], skill.shots[3][2]]
		for k in got.size():
			_check_near(got[k], p[k], 2e-6, "%s profile value %d" % [skill.level_name(), k])
		_check([skill.links_tee, skill.links_irons, skill.links_chips, skill.links_putts, skill.links_max_power] == p.slice(14),
			"%s Links ratings" % skill.level_name())
		for kind in 4:
			var made := skill.execute(0.9, 0.05, 10.0, kind, 1.25, s)
			var e: Array = swings[level][kind]
			for k in 3:
				_check_near(made[k], e[k], 2e-6, "%s kind %d value %d" % [skill.level_name(), kind, k])
	_check(OpponentSkill.kind_of(true, false, false, 300.0) == OpponentSkill.Kind.PUTT, "putt kind")
	_check(OpponentSkill.kind_of(false, true, true, 300.0) == OpponentSkill.Kind.DRIVE, "drive kind")
	_check(OpponentSkill.kind_of(false, true, false, 150.0) == OpponentSkill.Kind.APPROACH, "par 3 tee shot kind")
	_check(OpponentSkill.kind_of(false, false, false, 30.0) == OpponentSkill.Kind.CHIP, "chip kind")
	_check_near(OpponentSkill.expected_strokes(0.5, Surface.Type.GREEN), 1.008202, 2e-6, "0.5 m putt")
	_check_near(OpponentSkill.expected_strokes(6.0, Surface.Type.FRINGE), 1.964331, 2e-6, "6 m from the fringe")
	_check_near(OpponentSkill.expected_strokes(30.0, Surface.Type.SAND), 2.878084, 2e-6, "30 m bunker shot")
	_check_near(OpponentSkill.expected_strokes(140.0, Surface.Type.GREEN), 3.877270, 2e-6, "140 m on a green")
	_check_near(OpponentSkill.expected_strokes(600.0, Surface.Type.SAND), 5.552756, 2e-6, "600 m from sand")


## The planner on flat ground: it holes a straight putt and puts an approach
## close, without any of its level's mistakes.
func _test_computer_golfer_plans() -> void:
	var model := StandardShotModel.new()
	var clubs := Club.standard_set()
	var hole := HoleData.new()
	hole.terrain = FlatTerrain.new(Surface.Type.GREEN)
	hole.pin = Vector3(0.0, 0.0, 4.0)
	var cpu := ComputerGolfer.new(OpponentSkill.Level.TOUR, 5, TourPro.find("Callum Reid"))
	cpu.plan(model, clubs, hole, Vector3.ZERO, Surface.Type.GREEN, Vector3.ZERO)
	cpu.finish()
	_check(cpu.is_putt(), "putts on the green")
	_check(cpu.expected == 0.0, "plans to hole a flat 4 m putt (expects %f)" % cpu.expected)

	hole.terrain = FlatTerrain.new(Surface.Type.FAIRWAY)
	hole.pin = Vector3(10.0, 0.0, 140.0)
	cpu.plan(model, clubs, hole, Vector3.ZERO, Surface.Type.FAIRWAY, Vector3(3.0, 0.0, 0.0))
	cpu.finish()
	_check(cpu.accuracy > 0.0, "a fader plans a fade (%f)" % cpu.accuracy)
	var start := model.launch(clubs[cpu.club_index], cpu.power, cpu.accuracy, cpu.aim_deg, Surface.Type.FAIRWAY, Vector3.ZERO)
	var r := model.simulate(start, hole.terrain, hole.pin, Vector3(3.0, 0.0, 0.0))
	var miss := Vector2(r.rest.x - hole.pin.x, r.rest.z - hole.pin.z).length()
	print("  approach: %s at %.2f power, aim %.2f deg, %.1f m from the pin" % [clubs[cpu.club_index].short_name, cpu.power, cpu.aim_deg, miss])
	_check(not clubs[cpu.club_index].is_putter, "a full club from the fairway")
	_check(miss < 6.0, "approach plan ends within 6 m in a crosswind (%.1f m)" % miss)

	# Planned a little at a time (a zero budget pauses before every flight),
	# the plan comes out the same as at once.
	var sliced := ComputerGolfer.new(OpponentSkill.Level.TOUR, 5, TourPro.find("Callum Reid"))
	sliced.plan(model, clubs, hole, Vector3.ZERO, Surface.Type.FAIRWAY, Vector3(3.0, 0.0, 0.0))
	var steps := 0
	while not sliced.step(0.0) and steps < 10000:
		steps += 1
	_check(steps > 10, "a zero budget plans one flight a step (%d steps)" % steps)
	_check(sliced.club_index == cpu.club_index and sliced.power == cpu.power and sliced.aim_deg == cpu.aim_deg, "and plans the same shot")
	# A new plan while a flight is waiting finishes the old job first.
	sliced.plan(model, clubs, hole, Vector3.ZERO, Surface.Type.FAIRWAY, Vector3(3.0, 0.0, 0.0))
	sliced.step(0.0)
	sliced.plan(model, clubs, hole, Vector3.ZERO, Surface.Type.FAIRWAY, Vector3(3.0, 0.0, 0.0))
	sliced.finish()
	_check(sliced.club_index == cpu.club_index and sliced.aim_deg == cpu.aim_deg, "re-planned mid-job, still the same shot")
	# On a worker thread, on a model of its own, the same plan again.
	BackgroundWork.enabled = true
	var threaded := ComputerGolfer.new(OpponentSkill.Level.TOUR, 5, TourPro.find("Callum Reid"))
	threaded.plan(model, clubs, hole, Vector3.ZERO, Surface.Type.FAIRWAY, Vector3(3.0, 0.0, 0.0))
	var polls := 0
	while not threaded.step_background() and polls < 100000:
		polls += 1
		OS.delay_usec(100)
	BackgroundWork.enabled = false
	_check(threaded.club_index == cpu.club_index and threaded.power == cpu.power and threaded.aim_deg == cpu.aim_deg,
		"planned on a worker thread, the same shot (%s, %d polls)" % ["threaded" if BackgroundWork.available() or polls > 0 else "no threads here", polls])
	_check(BackgroundWork.running() == 0, "and its thread is collected")

	# After stroke and distance it doesn't play the same club out of bounds
	# again: the plan can't see a real swing catch a bunker lip.
	var first := cpu.club_index
	var ob := ShotResult.new()
	ob.outcome = ShotResult.Outcome.OUT_OF_BOUNDS
	ob.rest = Vector3(60.0, 0.0, 120.0)
	cpu.learn(Vector3(30.0, 0.0, 0.0), first, ob)  # from somewhere else: ignored
	cpu.plan(model, clubs, hole, Vector3.ZERO, Surface.Type.FAIRWAY, Vector3(3.0, 0.0, 0.0))
	cpu.finish()
	_check(cpu.club_index == first, "a result from another spot changes nothing")
	cpu.learn(Vector3.ZERO, first, ob)
	cpu.plan(model, clubs, hole, Vector3.ZERO, Surface.Type.FAIRWAY, Vector3(3.0, 0.0, 0.0))
	cpu.finish()
	print("  after %s went out of bounds: %s" % [clubs[first].short_name, clubs[cpu.club_index].short_name])
	_check(cpu.club_index != first, "doesn't repeat a club that just went out of bounds from here")
	cpu.end_hole(0)
	cpu.plan(model, clubs, hole, Vector3.ZERO, Surface.Type.FAIRWAY, Vector3(3.0, 0.0, 0.0))
	cpu.finish()
	_check(cpu.club_index == first, "forgets it on the next hole")

	var weak := ComputerGolfer.new(OpponentSkill.Level.BEGINNER, 5)
	weak.plan(model, clubs, hole, Vector3.ZERO, Surface.Type.FAIRWAY, Vector3.ZERO)
	weak.finish()
	_check(weak.power <= weak.skill.strength + 1e-6, "never swings harder than its strength")

	# Form and pressure: a clutch golfer tightens up less than a nervy one.
	var clutch := ComputerGolfer.new(OpponentSkill.Level.TOUR, 7, TourPro.find("Henrik Lindqvist"))
	var nervy := ComputerGolfer.new(OpponentSkill.Level.TOUR, 7, TourPro.find("Mateo Ibarra"))
	clutch.form = 1.0
	nervy.form = 1.0
	clutch.pressure = 1.0
	nervy.pressure = 1.0
	_check(clutch.error_scale() < 1.0 and nervy.error_scale() > 1.0, "pressure: clutch %.2f, nervy %.2f" % [clutch.error_scale(), nervy.error_scale()])
	var hot := ComputerGolfer.new(OpponentSkill.Level.TOUR, 7, TourPro.find("Ryan Cole"))
	hot.form = 1.0
	hot.end_hole(-1)
	hot.end_hole(-1)
	_check(hot.error_scale() < 1.0, "a streaky golfer on a run of birdies gets hot (%.3f)" % hot.error_scale())
	_check(TourPro.find("Ryan Cole").routine_s < TourPro.find("Kenji Morita").routine_s, "a fast and a slow player")
	var quick := ComputerGolfer.new(OpponentSkill.Level.TOUR, 7, TourPro.find("Ryan Cole"))
	var slow := ComputerGolfer.new(OpponentSkill.Level.TOUR, 7, TourPro.find("Kenji Morita"))
	_check(quick.address_time() + quick.think_time() < slow.address_time() + slow.think_time(), "routine pace")


func _test_caddie() -> void:
	# Rules of thumb: a yard per yard of rise, 1% per mph into the wind, half that helping.
	_check_near(CaddieAdvice.plays_like_m(100.0, 0.0, 0.0), 100.0, 1e-6, "flat and calm plays its length")
	_check_near(CaddieAdvice.plays_like_m(100.0, 10.0, 0.0), 110.0, 1e-6, "10 m uphill")
	_check_near(CaddieAdvice.plays_like_m(100.0, 0.0, -10.0 * CaddieAdvice.MPS_PER_MPH), 110.0, 1e-4, "10 mph into the wind")
	_check_near(CaddieAdvice.plays_like_m(100.0, 0.0, 10.0 * CaddieAdvice.MPS_PER_MPH), 95.0, 1e-4, "10 mph helping")
	_check(CaddieAdvice.detail_for_skill(0) == CaddieAdvice.Detail.FULL, "easiest skill hears everything")
	_check(CaddieAdvice.detail_for_skill(3) == CaddieAdvice.Detail.SPARSE, "hardest skill hears the numbers only")

	var info := {"to_pin_m": 140.0, "rise_m": 6.0, "wind_along_mps": 0.0, "wind_cross_mps": 3.0,
		"club": "7 Iron", "power": 1.0, "aim_off_m": 5.0, "in_range": true, "lie": Surface.Type.FAIRWAY}
	var full := CaddieAdvice.shot_text(CaddieAdvice.Detail.FULL, info)
	var sparse := CaddieAdvice.shot_text(CaddieAdvice.Detail.SPARSE, info)
	print("  full: " + full)
	print("  sparse: " + sparse)
	_check(full.begins_with("153 to the pin, playing 160 uphill."), "yardage and plays-like (%s)" % full)
	_check(full.contains("Start it 5 yards left for the wind"), "full read gives the line (%s)" % full)
	_check(sparse.contains("7 Iron") and not sparse.contains("left"), "sparse read gives the club, not the line (%s)" % sparse)
	_check(CaddieAdvice.shot_text(CaddieAdvice.Detail.STANDARD, info).contains("Favour the left side"), "standard read names the side")
	var putt := CaddieAdvice.putt_text(CaddieAdvice.Detail.FULL, 4.0, 0.1, 0.15)
	print("  putt: " + putt)
	_check(putt.contains("13 feet") and putt.contains("left to right") and putt.contains("6\" left"), "full putt read (%s)" % putt)
	var hard_putt := CaddieAdvice.putt_text(CaddieAdvice.Detail.SPARSE, 4.0, 0.1, 0.15)
	_check(hard_putt.contains("left to right") and not hard_putt.contains("\""), "sparse putt read has no inches (%s)" % hard_putt)
	_check(CaddieAdvice.putt_text(CaddieAdvice.Detail.FULL, 0.5, 0.0, 0.0).contains("tap-in"), "tap-in")
	# Every level hears the power to swing at, as the meter reads it.
	var soft := info.duplicate()
	soft.power = 0.62
	_check(CaddieAdvice.shot_text(CaddieAdvice.Detail.SPARSE, soft).contains("7 Iron, about 62% power"), "the read gives the power (%s)" % CaddieAdvice.shot_text(CaddieAdvice.Detail.SPARSE, soft))
	_check(sparse.contains("7 Iron, full swing"), "a full swing says so (%s)" % sparse)
	var rough := info.duplicate()
	rough.lie = Surface.Type.ROUGH
	rough.lie_power = 0.927
	rough.reach_m = 130.0
	var rough_read := CaddieAdvice.shot_text(CaddieAdvice.Detail.SPARSE, rough)
	_check(rough_read.contains("From the rough you lose about 7%, so a full 7 iron goes 142."), "the lie's cost (%s)" % rough_read)
	_check(CaddieAdvice.lie_text(info).is_empty(), "nothing to say from the fairway")
	_check(CaddieAdvice.putt_text(CaddieAdvice.Detail.SPARSE, 4.0, 0.1, 0.15, 0.35).ends_with("Hit it about 35% power."), "a putt's power")

	# A real read, planned through the physics.
	var model := StandardShotModel.new()
	var clubs := Club.standard_set()
	var hole := HoleData.new()
	hole.terrain = FlatTerrain.new(Surface.Type.FAIRWAY)
	hole.pin = Vector3(10.0, 0.0, 140.0)
	var advice := CaddieAdvice.new()
	advice.start(model, clubs, hole, Vector3.ZERO, Surface.Type.FAIRWAY, Vector3(3.0, 0.0, 0.0), 0)
	advice.finish()
	print("  approach: " + advice.text)
	_check(advice.is_ready() and not clubs[advice.club_index].is_putter, "a full club for an approach")
	_check(advice.text.to_lower().contains(clubs[advice.club_index].full_name.to_lower()), "names the club it planned")
	_check(clubs[advice.club_index].short_name in ["8i", "9i"], "a full 8 or 9 iron for 140 m, as a caddie would (%s)" % clubs[advice.club_index].short_name)
	_check(CaddieAdvice.club_for(clubs, 150.0, Surface.Type.FAIRWAY) == 8, "8 iron reaches 150 m")
	hole.terrain = FlatTerrain.new(Surface.Type.GREEN)
	hole.pin = Vector3(0.0, 0.0, 6.0)
	advice.start(model, clubs, hole, Vector3.ZERO, Surface.Type.GREEN, Vector3.ZERO, 3)
	advice.finish()
	print("  green: " + advice.text)
	_check(advice.text.begins_with("20 feet"), "putt read gives the length (%s)" % advice.text)
	# Quick pace's fixed putting meters: the caddie's number is the meter's,
	# not the full putt meter's (it sent putts well short).
	var feet := PackedFloat32Array()
	for i in 21:
		feet.append(110.0 * pow(maxf(float(i) / 20.0, 0.02), 2.0))
	var fixed := PuttMeterScale.for_hole(feet, 20.0)
	advice.start(model, clubs, hole, Vector3.ZERO, Surface.Type.GREEN, Vector3.ZERO, 0, fixed)
	advice.finish()
	_check_near(advice.meter, fixed.value_for_power(advice.power), 1e-6, "putt read on the putting meter's scale")
	_check(advice.text.contains("about %d%% power" % roundi(advice.meter * 100.0)), "putt read says the meter's power (%s)" % advice.text)
	# A chip: the caddie's number is the chip meter's, whose power comes from
	# its own table (to about 35% of a full swing at the top), and swinging it
	# gets there.
	_check(ComputerGolfer.is_chip(Vector3.ZERO, Vector3(0, 0, 25.0), Surface.Type.FAIRWAY), "a chip inside 100 ft")
	_check(not ComputerGolfer.is_chip(Vector3.ZERO, Vector3(0, 0, 25.0), Surface.Type.SAND), "no chip from sand")
	_check(not ComputerGolfer.is_chip(Vector3.ZERO, Vector3(0, 0, 35.0), Surface.Type.FAIRWAY), "no chip past 100 ft")
	_check_near(CaddieAdvice.meter_value(CaddieAdvice.chip_top(), false, true), 1.0, 1e-6, "chip meter top")
	_check_near(CaddieAdvice.meter_value(0.07, false, true), 0.0, 1e-6, "chip meter snap line")
	_check_near(CaddieAdvice.meter_value(0.62, false, false), 0.62, 1e-6, "full swing meter reads its power")
	hole.terrain = FlatTerrain.new(Surface.Type.FAIRWAY)
	for to_pin: float in [12.0, 22.0, 29.0]:
		hole.pin = Vector3(0.0, 0.0, to_pin)
		advice.start(model, clubs, hole, Vector3.ZERO, Surface.Type.FAIRWAY, Vector3.ZERO, 0)
		advice.finish()
		print("  chip %d m: %s" % [roundi(to_pin), advice.text])
		var chip_club := clubs[advice.club_index]
		_check(not chip_club.is_putter and advice.power <= CaddieAdvice.chip_top() + 1e-6, "a chip within the chip meter (%.3f)" % advice.power)
		var said := roundi(advice.meter * 100.0)
		_check(advice.text.contains("about %d%% power" % said) or (said >= 97 and advice.text.contains("full swing")), "chip read says the chip meter's power (%s)" % advice.text)
		# The player's chip at that meter reading (main.gd's _on_swing_finished)
		# goes as far as the plan's power (no cup in the way to stop either),
		# and gets there.
		var at := LinksPowerStroke.SNAP + roundi(advice.meter * (LinksPowerStroke.LAST - LinksPowerStroke.SNAP))
		var chip_power := LinksPowerStroke.chip_power(at) / 100.0
		var away := Vector3(0.0, 0.0, 1000.0)
		var played := model.simulate(model.launch(chip_club, chip_power, 0.0, advice.aim_deg, Surface.Type.FAIRWAY, Vector3.ZERO), hole.terrain, away, Vector3.ZERO).rest
		var planned := model.simulate(model.launch(chip_club, advice.power, 0.0, advice.aim_deg, Surface.Type.FAIRWAY, Vector3.ZERO), hole.terrain, away, Vector3.ZERO).rest
		# Within half a step of the meter (about 0.65 chip units at the top).
		_check(played.distance_to(planned) < 0.6, "the chip meter reading the caddie calls plays its plan (%.2f m apart)" % played.distance_to(planned))
		# Never short (the planner may pace one to hold the cup: no cup here).
		_check(played.z > 0.9 * to_pin and played.z < 1.4 * to_pin, "the chip the caddie calls gets to the pin (%.1f m for %d m)" % [played.z, roundi(to_pin)])

	_check(GolfBag.shared_mesh().get_surface_count() == 5, "bag is one mesh of five materials")
	_check(GolfBag.simple_mesh().get_surface_count() == 3, "simple bag is one mesh of three materials")
	var figure := Caddie.make_figure()
	_check(figure != null, "caddie figure from the free golfer")
	if figure != null:
		_check(not figure.find_children("*", "Skeleton3D", true, false).is_empty(), "caddie figure has a skeleton")
		figure.free()
	var path := "user://test_caddie_settings.cfg"
	var gs := GraphicsSettings.new()
	_check(not gs.caddie, "caddie is off by default")
	gs.caddie = true
	gs.save(path)
	_check(GraphicsSettings.load_saved(path).caddie, "caddie setting is saved")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_buggy_drive() -> void:
	# The handling, against what an electric cart does: speeds and grip by
	# ground, hills, braking, reverse, the park brake and the course rules.
	var dt := 1.0 / 30.0
	var fairway := FlatTerrain.new(Surface.Type.FAIRWAY)
	var d := BuggyDrive.new()
	d.place(Vector3.ZERO, 0.0, fairway)
	for i in 300:
		d.step(dt, 1.0, 0.0, fairway)
	print("  fairway top speed %.2f m/s" % d.speed)
	_check(d.speed > 6.0 and d.speed <= BuggyDrive.GOVERNED, "governed at about 18 mph on grass (%.2f)" % d.speed)
	_check(d.position.z > 40.0 and absf(d.position.x) < 1e-3, "drives straight down +z (%s)" % d.position)
	var rough := FlatTerrain.new(Surface.Type.ROUGH)
	var r := BuggyDrive.new()
	r.place(Vector3.ZERO, 0.0, rough)
	var brisk := BuggyDrive.new()
	brisk.place(Vector3.ZERO, 0.0, fairway)
	for i in 60:
		brisk.step(dt, 1.0, 0.0, fairway)
	for i in 90:
		r.step(dt, 1.0, 0.0, rough)
	print("  after 2 s on grass %.2f m/s, after 3 s in the rough %.2f m/s" % [brisk.speed, r.speed])
	_check(brisk.speed > 5.4, "brisk pickup: 12 mph in 2 s on grass (%.2f)" % brisk.speed)
	_check(r.speed < 7.0, "slower to pick up in the rough (%.2f)" % r.speed)
	for i in 60:
		d.step(dt, 1.0, 1.0, fairway)
	print("  full lock at speed: %.0f deg, sliding %.2f m/s, %.2f g" % [d.heading_deg, d.lateral, d.accel_lat / BuggyDrive.GRAVITY])
	_check(d.heading_deg > 30.0, "steering left turns towards +x (%.1f deg)" % d.heading_deg)
	_check(absf(d.accel_lat) <= 0.7 * BuggyDrive.GRAVITY, "cornering limited by the tyres (%.2f g)" % (d.accel_lat / BuggyDrive.GRAVITY))
	d.place(Vector3.ZERO, 0.0, fairway)
	for i in 300:
		d.step(dt, 1.0, 0.0, fairway)
	var from := d.position.z
	var t := 0
	while d.speed > 0.0 and t < 300:
		d.step(dt, -1.0, 0.0, fairway)
		t += 1
	print("  stops from top speed in %.1f s, %.1f m" % [t * dt, d.position.z - from])
	# Rear drum brakes only, as on real fleet carts: about 0.3 g on grass,
	# held back by the grip of the rear tyres.
	_check(t * dt < 3.2 and d.position.z - from < 13.0 and d.position.z - from > 5.0, "rear brakes stop it in a few metres")
	for i in 150:
		d.step(dt, -1.0, 0.0, fairway)
	_check(d.speed < 0.0 and d.speed >= -BuggyDrive.GOVERNED_REVERSE - 0.1, "backs up slowly (%.2f)" % d.speed)
	for i in 150:
		d.step(dt, 0.0, 0.0, fairway)
	_check(d.speed == 0.0, "the park brake holds once stopped")
	var hill := TiltedTerrain.new()
	var up := BuggyDrive.new()
	up.place(Vector3.ZERO, 0.0, hill)
	for i in 450:
		up.step(dt, 1.0, 0.0, hill)
	_check(up.speed < BuggyDrive.TOP_GRASS - 0.5 and up.speed > 6.0, "climbs a 15%% hill at about 15 mph (%.2f)" % up.speed)
	var down := BuggyDrive.new()
	down.place(Vector3.ZERO, 180.0, hill)
	for i in 450:
		down.step(dt, 1.0, 0.0, hill)
	_check(absf(down.speed - BuggyDrive.GOVERNED) < 0.6, "the governor holds it downhill (%.2f)" % down.speed)
	var parked := BuggyDrive.new()
	parked.place(Vector3.ZERO, 0.0, hill)
	for i in 90:
		parked.step(dt, 0.0, 0.0, hill)
	_check(parked.position.distance_to(Vector3.ZERO) < 1e-3, "parked on a hill, it stays put")
	var green := FlatTerrain.new(Surface.Type.GREEN)
	d.place(Vector3.ZERO, 0.0, green)
	for i in 30:
		d.step(dt, 1.0, 0.0, green)
	_check(d.blocked and d.position == Vector3.ZERO, "stays off the green")
	_check(BuggyDrive.keeps_off(Surface.Type.SAND) and BuggyDrive.keeps_off(Surface.Type.WATER), "and bunkers and water")
	var spot := BuggyDrive.parking_spot(fairway, Vector3.ZERO, Vector3(0.0, 0.0, 100.0))
	_check(spot.z < 0.0 and spot.length() > 5.0, "parks back from the ball, off the line (%s)" % spot)
	var b := GolfBuggy.new()
	_check(b.get_child_count() == 5, "body (with the bag) and four wheels")
	var noise := BuggySound.whine_clip()
	_check(noise.loop_mode == AudioStreamWAV.LOOP_FORWARD and noise.data.size() == BuggySound.RATE * 2, "a second of motor whine, looping")
	b.sound.update(BuggyDrive.GOVERNED, 1.0, 1.0)
	var loud: float = (b.sound.get_child(0) as AudioStreamPlayer3D).volume_db
	b.sound.update(0.0, 0.0, 0.0)
	_check(loud > -20.0 and (b.sound.get_child(0) as AudioStreamPlayer3D).volume_db < -60.0, "the motor whines at speed and is silent stopped")
	b.park(Vector3(5.0, 0.0, 5.0), 90.0, fairway)
	for i in 30:
		b.step(dt, 1.0, 0.0, fairway)
	_check(b.position.x > 5.0, "the model moves with the drive (%s)" % b.position)
	var view: Array = b.chase(0.1, fairway)
	_check((view[0] as Vector3).x < b.position.x, "the chase camera sits behind")
	b.free()


## Everything at its real size: the cart against the published dimensions
## of a current two-seat fleet cart, the golfer and caddie against an average man, the
## bag, the ball and the hole against the Rules of Golf.
func _test_real_scale() -> void:
	var cart := (load(GolfBuggy.MODEL_PATH) as PackedScene).instantiate() as Node3D
	var body := cart.find_child("Body", true, false) as MeshInstance3D
	var box := body.get_aabb()
	var wheel := cart.find_child("Wheel_RR", true, false) as MeshInstance3D
	var outer := wheel.position.x + wheel.get_aabb().end.x
	print("  cart: %.2f m long, %.2f m wide, %.2f m high, wheels %.3f m radius" % [box.size.z, maxf(box.size.x, 2.0 * outer), box.end.y, wheel.get_aabb().end.y])
	_check_near(box.size.z, 2.38, 0.02, "cart length (2.38 m)")
	_check_near(maxf(box.size.x, 2.0 * outer), 1.20, 0.02, "cart width (1.20 m)")
	_check_near(box.end.y, 1.765, 0.02, "cart height to the sun top (1.765 m)")
	_check_near(wheel.get_aabb().end.y, 0.2286, 0.003, "18 in tyres")
	_check_near(absf((cart.find_child("Wheel_FR", true, false) as Node3D).position.z - wheel.position.z), BuggyDrive.WHEELBASE, 0.01, "wheelbase matches the physics")
	cart.free()
	var golfer := FreeGolfer.create()
	var top := -INF
	var bottom := INF
	for n in golfer.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.name.begins_with("Driver") or m.name.begins_with("Putter"):
			continue
		# A mesh with blend shapes carries its true box as custom_aabb
		# (GolferTwist.correct).
		var part_box := m.get_aabb()
		if m.mesh is ArrayMesh and (m.mesh as ArrayMesh).custom_aabb.has_volume():
			part_box = (m.mesh as ArrayMesh).custom_aabb
		top = maxf(top, part_box.end.y)
		bottom = minf(bottom, part_box.position.y)
	print("  golfer and caddie: %.2f m tall" % (top - bottom))
	_check(top - bottom > 1.7 and top - bottom < 1.85, "golfer about 1.75 m tall (%.2f)" % (top - bottom))
	golfer.free()
	var bag := GolfBag.shared_mesh().get_aabb()
	_check(bag.size.y > 1.2 and bag.size.y < 1.4, "staff bag with the driver's cover about 1.3 m up (%.2f)" % bag.size.y)
	# The player's stand bag: 88 cm, leaning back on its legs, the driver's
	# cover about 1.09 m up, its foot and both legs on the ground.
	for lite: bool in [false, true]:
		var stand := StandBag.shared_mesh(lite)
		_check(stand != null and stand.get_surface_count() == 10, "stand bag (lite %s) is one mesh of ten materials" % lite)
		if stand == null:
			continue
		var sbox := stand.get_aabb()
		print("  stand bag (lite %s): %.2f m high, %.2f m wide, %.2f m deep, from %.3f m" % [lite, sbox.size.y, sbox.size.x, sbox.size.z, sbox.position.y])
		_check_near(sbox.position.y, 0.0, 0.01, "stand bag stands on the ground")
		_check(sbox.size.y > 1.0 and sbox.size.y < 1.15, "stand bag with the driver's cover about 1.09 m up (%.2f)" % sbox.size.y)
		_check(sbox.size.z > 0.75 and sbox.size.z < 0.9, "stand bag's legs splay out behind it (%.2f)" % sbox.size.z)
	_check(StandBag.use_lite(GraphicsSettings.Quality.LOW), "light stand bag at Low quality")
	# A bunker's edge just past the usual spot: the bag goes down clear of
	# the sand, not on its lip with a leg in it.
	var by_sand := StandBag.new(true)
	by_sand.place(_SandBesideTerrain.new(), Vector3.ZERO, Vector3(0, 0, 1))
	_check(by_sand.visible, "a bag is set down beside a bunker")
	var sand_gap := INF
	for k in 16:
		var a := k * TAU / 16.0
		for r: float in [0.0, 0.5, 0.9]:
			var q := by_sand.position + Vector3(cos(a), 0.0, sin(a)) * r
			if _SandBesideTerrain.new().surface_at(q.x, q.z) == Surface.Type.SAND:
				sand_gap = minf(sand_gap, r)
	_check(sand_gap == INF, "the bag stands a metre clear of the sand (%s)" % by_sand.position)
	by_sand.free()
	_test_props_real_size()
	_check_near(BallPhysics.RADIUS * 2.0, 0.04267, 0.0001, "ball 42.67 mm across")
	_check_near(BallPhysics.CUP_RADIUS * 2.0, 0.108, 0.001, "hole 108 mm across")


## The course props are their real size (docs/props.md), and the tee
## furniture and rakes go where they should.
func _test_props_real_size() -> void:
	var sizes := {
		"tee_marker": [Vector3(0.127, 0.115, 0.127), 0.01],
		"ball_washer": [Vector3(0.5, 1.28, 0.5), 0.03],
		"tee_sign": [Vector3(0.71, 1.74, 0.08), 0.03],
		"tee_bench": [Vector3(2.37, 1.06, 0.74), 0.04],  # the Sketchfab teak bench
		"cart_bag": [Vector3(0.4, 1.25, 0.44), 0.03],
		"bunker_rake": [Vector3(0.64, 0.06, 1.42), 0.02],
		"yardage_plate": [Vector3(0.304, 0.034, 0.204), 0.01],
		"yardage_pole": [Vector3(0.09, 2.04, 0.09), 0.02],
		"sponsor_sign": [Vector3(0.61, 0.985, 0.075), 0.02],
		"water_station": [Vector3(0.76, 1.38, 0.745), 0.03],
		"practice_flag": [Vector3(0.228, 0.718, 0.043), 0.01],
		"course_sign": [Vector3(0.3, 0.195, 0.012), 0.01],
		"tee_peg": [Vector3(0.011, 0.0705, 0.011), 0.002],
		"flagstick": [Vector3(0.0196, 2.2375, 0.0196), 0.005],
	}
	for prop: String in sizes:
		var m := CourseProps.mesh(prop)
		_check(m != null, "%s model loads" % prop)
		if m == null:
			continue
		var want: Vector3 = sizes[prop][0]
		var got := m.get_aabb().size
		var tol: float = sizes[prop][1]
		_check(absf(got.x - want.x) < tol and absf(got.y - want.y) < tol and absf(got.z - want.z) < tol,
				"%s is %.2f x %.2f x %.2f m (want %.2f x %.2f x %.2f)" % [prop, got.x, got.y, got.z, want.x, want.y, want.z])
	# A bunker 20 m right of the line, 100 m out: one rake, at its edge, the
	# handle pointing out of the sand.
	var t := _BunkerTerrain.new()
	var route := PackedVector2Array([Vector2(0, 150)])
	var rakes := CourseProps.rake_spots(t, Vector3.ZERO, Vector3(0, 0, 150), route, 8)
	_check(rakes.size() == 1, "one rake for one bunker (%d)" % rakes.size())
	if rakes.size() == 1:
		var head: Vector3 = rakes[0][0]
		var out: Vector3 = rakes[0][1]
		_check(t.surface_at(head.x, head.z) == Surface.Type.SAND, "rake head in the sand")
		var tip := head + out * CourseProps.RAKE_LENGTH
		_check(t.surface_at(tip.x, tip.z) != Surface.Type.SAND, "rake handle out over the grass")
		_check(head.x < -12.0, "rake on the side of the bunker facing the line (%.1f)" % head.x)
	# 150 yards back from the pin along a dogleg, and the fairway's edge.
	var dog := PackedVector2Array([Vector2(0, 200), Vector2(100, 200)])
	var at := CourseProps.point_back_from_pin(Vector3.ZERO, Vector3(200, 0, 200), dog, 150.0)
	_check((at[0] as Vector3).distance_to(Vector3(50, 0, 200)) < 0.01, "150 m back along the route (%s)" % at[0])
	_check((at[1] as Vector3).distance_to(Vector3(1, 0, 0)) < 0.01, "line runs towards the pin there")
	at = CourseProps.point_back_from_pin(Vector3.ZERO, Vector3(200, 0, 200), dog, 250.0)
	_check((at[0] as Vector3).distance_to(Vector3(0, 0, 150)) < 0.01, "250 m back is round the dogleg (%s)" % at[0])
	_check((at[1] as Vector3).distance_to(Vector3(0, 0, 1)) < 0.01, "and the line there runs up the first leg")
	var edge := CourseProps.fairway_edge(_FairwayTerrain.new(), Vector3(0, 0, 100), Vector3(0, 0, 1))
	_check(absf(edge.x + 16.0) < 0.01, "pole a metre into the rough on the right (%s)" % edge)
	# Tee furniture keeps out of water: the right is a pond, so it goes left.
	var spot := CourseProps.tee_spot(t, Vector3(0, 0, 0), Vector3(0, 0, 100), CourseProps.WASHER_SPOT)
	_check(spot != Vector3.INF and spot.x > 0.0, "tee furniture on the dry side (%s)" % spot)


## A 30 m fairway down the z axis, rough either side.
class _FairwayTerrain extends CourseTerrain:
	func surface_at(x: float, _z: float) -> int:
		return Surface.Type.FAIRWAY if absf(x) < 15.0 else Surface.Type.ROUGH


## Fairway, with a bunker from 2.9 m to the left (+x) of the line.
class _SandBesideTerrain extends FlatTerrain:
	func surface_at(x: float, _z: float) -> int:
		return Surface.Type.SAND if x > 2.9 else Surface.Type.FAIRWAY


## Flat fairway with a pond right of the tee and a 10 m bunker 100 m out.
class _BunkerTerrain extends CourseTerrain:
	func surface_at(x: float, z: float) -> int:
		if x < -2.0 and x > -12.0 and z > -8.0 and z < 4.0:
			return Surface.Type.WATER
		if x < -15.0 and x > -25.0 and z > 95.0 and z < 105.0:
			return Surface.Type.SAND
		return Surface.Type.FAIRWAY


func _test_placeholder_course() -> void:
	var course := AssetProviders.load_course("")
	_check(course.holes.size() == 9, "nine holes")
	var par := 0
	for h in course.holes:
		par += h.par
		_check(h.terrain.surface_at(h.tee.x, h.tee.z) == Surface.Type.TEE, "hole %d tee is on the tee box" % h.number)
		_check(h.terrain.surface_at(h.pin.x, h.pin.z) == Surface.Type.GREEN, "hole %d pin is on the green" % h.number)
		var tee_ground := h.terrain.height_at(h.tee.x, h.tee.z)
		_check_near(h.tee.y, tee_ground, 1e-3, "hole %d tee height" % h.number)
		_check(h.length_m() > 100.0 and h.length_m() < 560.0, "hole %d length" % h.number)
	_check(par == 36, "par 36")


func _test_hd_pack() -> void:
	_check(HdPack.key("terrain/cabo", "Sand 1A.tga") == "terrain/cabo__sand 1a", "course texture key")
	_check(HdPack.key("billboards", "Tall Trees100A.btc") == "billboards/tall trees100a", "billboard key")
	_check(HdPack.key("models/cabo", "Cabo 3D005_20") == "models/cabo__cabo 3d005_20", "model key")
	_check(HdPack.key_for_file("Links 2003 HD/terrain/cabo__Sand 1A_upscayl_4x_remacri.png") == "terrain/cabo__sand 1a", "upscayl file name")
	_check(HdPack.key_for_file("pack/golfers/eric/L_M03_FACE_01.png") == "golfers/eric__l_m03_face_01", "nested folders")
	_check(HdPack.key_for_file("pack/hdpack.json").is_empty(), "not a texture")
	# A 32 x 32 ground texture exported with its 16-pixel border, upscaled 4x.
	var up := Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	_check(HdPack.trim_border(up, Vector2i(32, 32), 16, true).get_size() == Vector2i(128, 128), "border trimmed")
	var plain := Image.create_empty(1024, 1024, false, Image.FORMAT_RGB8)
	_check(HdPack.trim_border(plain, Vector2i(256, 256), 16, true).get_size() == Vector2i(1024, 1024), "no border kept")
	var sky := Image.create_empty(2 * (4800 + 128) / 8, 2 * 320 / 8, false, Image.FORMAT_RGB8)
	_check(HdPack.trim_border(sky, Vector2i(600, 40), 8, false).get_size() == Vector2i(1200, 80), "sky border trimmed")
	# A pack folder: the upscaled file is used, other textures stay as they were.
	var dir := "user://test_hd_pack/terrain"
	DirAccess.make_dir_recursive_absolute(dir)
	var big := Image.create_empty(80, 80, false, Image.FORMAT_RGB8)
	big.fill(Color.RED)
	big.save_png(dir.path_join("standard__Rough01_upscayl_2x_remacri.png"))
	HdPack.override_path = ProjectSettings.globalize_path("user://test_hd_pack")
	var original := Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
	var got := HdPack.replace("terrain/standard", "Rough01.tga", original)
	_check(got.get_size() == Vector2i(16, 16), "upscaled texture loaded and trimmed: %s" % got.get_size())
	_check(HdPack.replace("terrain/standard", "Fairway01.tga", original) == original, "missing texture keeps the original")
	_check(HdPack.is_active(), "pack is active")
	HdPack.override_path = ""
	_check(not HdPack.is_active() or not HdPack.saved_enabled(), "pack off again")


func _test_graphics_settings() -> void:
	_check(SettingsPanel.scroll_height(1100.0, 120.0, 720.0) == 584.0, "settings: the rows scroll in a 720p window")
	_check(SettingsPanel.scroll_height(400.0, 120.0, 720.0) == 400.0, "settings: no scrolling when they fit")
	# Built-in graphics' pixel budget: a 1080p window fits High's, a Retina
	# 3200x1800 window draws 1080p's worth of pixels and is upscaled.
	_check(GraphicsSettings.budget_scale(1920.0 * 1080.0, GraphicsSettings.IGPU_PIXEL_BUDGET[2]) == 1.0, "pixel budget: 1080p fits High")
	var retina := GraphicsSettings.budget_scale(3200.0 * 1800.0, GraphicsSettings.IGPU_PIXEL_BUDGET[2])
	_check(retina > 0.55 and retina < 0.65 and absf(3200.0 * 1800.0 * retina * retina - 2.1e6) < 1.0e3, "pixel budget: Retina window scaled to High's pixels (%.3f)" % retina)
	# Heat shimmer: a level camera has the horizon mid-screen, one tipped
	# down sees it higher up, and the top edge is half the lens away.
	_check(is_equal_approx(PostProcess.horizon_screen_y(0.0, 0.7), 0.5), "shimmer: level camera, horizon mid-screen")
	_check(PostProcess.horizon_screen_y(-0.1, 0.7) < 0.5, "shimmer: camera tipped down, horizon higher")
	_check(is_equal_approx(PostProcess.horizon_screen_y(-0.35, 0.7), 0.0), "shimmer: horizon at the top edge")
	# The sun found in a sky photo: a bright spot a quarter of the way
	# across, a quarter of the way down (45 degrees up).
	var sky_img := Image.create(64, 32, false, Image.FORMAT_RGBF)
	sky_img.fill(Color(0.3, 0.4, 0.6))
	sky_img.set_pixel(16, 8, Color(500.0, 500.0, 480.0))
	var found := FreeAssets.sun_in_image(sky_img)
	_check(absf(found.x - 16.5 / 64.0) < 0.01 and absf(found.y - PI * (0.5 - 8.5 / 32.0)) < 0.01, "sky sun: found in the photo (%s)" % found)
	sky_img.set_pixel(16, 8, Color(0.5, 0.5, 0.6))
	_check(FreeAssets.sun_in_image(sky_img).x < 0.0, "sky sun: none in a grey sky")
	var mapped := Scenery.sky_sun_mapping(Vector3(0.0, 0.5, 0.866), deg_to_rad(48.0))
	_check(absf(mapped.y - deg_to_rad(30.0)) < 0.001, "sky sun: the photo's sun is moved down to a 30 degree sun")
	_check(absf(Scenery.sky_sun_mapping(Vector3(0.0, 0.156, 0.988), deg_to_rad(48.0)).y - deg_to_rad(28.8)) < 0.001, "sky sun: a low sun stretches the sky at most 40%")
	# The sun's first shadow split stays about 10 m deep on the long High and
	# Ultra shadow distances (a club shaft's shadow zigzagged over 24 m),
	# and keeps its old share on the short ones (Low, Medium, the web).
	_check(is_equal_approx(Scenery.first_split(150.0), Scenery.SUN_SPLITS.x), "shadow split: Low keeps its share")
	_check(is_equal_approx(Scenery.first_split(600.0) * 600.0, Scenery.NEAR_SPLIT), "shadow split: Ultra's first split is NEAR_SPLIT deep")
	# Shadow splits and atlas: four splits at High and Ultra, two at Low
	# and Medium; the 8192 atlas (256 MB) only at Ultra on Forward+, and
	# Compatibility caps the atlas at 4096 (64 MB).
	_check(GraphicsSettings.shadow_splits_for(GraphicsSettings.Quality.ULTRA, true) == 4, "shadow splits: four at Ultra on Forward+")
	_check(GraphicsSettings.shadow_splits_for(GraphicsSettings.Quality.ULTRA, false) == 4, "shadow splits: four at Ultra on Compatibility")
	_check(GraphicsSettings.shadow_splits_for(GraphicsSettings.Quality.HIGH, true) == 4, "shadow splits: four at High")
	_check(GraphicsSettings.shadow_splits_for(GraphicsSettings.Quality.MEDIUM, true) == 2, "shadow splits: two at Medium")
	_check(GraphicsSettings.shadow_splits_for(GraphicsSettings.Quality.HIGH, false, true) == 2, "shadow splits: two at High in the browser")
	_check(GraphicsSettings.shadow_splits_for(GraphicsSettings.Quality.ULTRA, false, true) == 4, "shadow splits: four at Ultra in the browser")
	_check(GraphicsSettings.shadow_atlas_size_for(GraphicsSettings.Quality.ULTRA, true) == 8192, "shadow atlas: 8192 at Ultra on Forward+")
	_check(GraphicsSettings.shadow_atlas_size_for(GraphicsSettings.Quality.ULTRA, false) == 4096, "shadow atlas: 4096 at Ultra on Compatibility")
	_check(GraphicsSettings.shadow_atlas_size_for(GraphicsSettings.Quality.MEDIUM, true) == 2048, "shadow atlas: 2048 at Medium")
	_check(GraphicsSettings.shadow_atlas_size_for(GraphicsSettings.Quality.HIGH, false) == 4096, "shadow atlas: 4096 at High on Compatibility")
	# Desert plants cast sun shadows only near the line of play: a palm's
	# shadow reaches about 20 m, so one far off the hole casts none, and
	# the shadow pass skips most of a desert course's plants.
	_check(is_equal_approx(DesertPlants.height_of("cactus_saguaro", 0), 6.0), "desert plants: saguaro height")
	_check(is_equal_approx(DesertPlants.height_of("palm_coconut", 0), 8.5), "desert plants: palm height")
	_check(is_equal_approx(DesertPlants.height_of("cactus_barrel", 0), 0.85), "desert plants: barrel height")
	_check(is_equal_approx(DesertPlants.height_of("cactus_pear", 0), 1.2), "desert plants: pear height")
	var plant_root := Node3D.new()
	var plants_node := Node3D.new()
	plants_node.name = "DesertPlants"
	plant_root.add_child(plants_node)
	var near_plants := _plant_area(Vector3.ZERO, 8.5)
	var far_plants := _plant_area(Vector3(300.0, 0.0, 0.0), 8.5)
	var plain_plants := _plant_area(Vector3(300.0, 0.0, 0.0), 8.5)
	plain_plants.remove_meta("shadow_height")
	plants_node.add_child(near_plants)
	plants_node.add_child(far_plants)
	plants_node.add_child(plain_plants)
	# An afternoon sun (tan about 0.78) and the Ultra shadow distance.
	DesignedTerrain.refresh_plant_shadows(plant_root, PackedVector2Array([Vector2.ZERO, Vector2(0.0, 400.0)]), 0.78, 600.0)
	_check(near_plants.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "desert plants: the area on the line of play casts")
	_check(far_plants.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "desert plants: the area 300 m off it casts none")
	_check(plain_plants.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "desert plants: an area without a shadow height keeps casting")
	plant_root.free()
	# The learned grade: a 32-cubed lookup per time of day and renderer.
	for t in [GraphicsSettings.TimeOfDay.AFTERNOON, GraphicsSettings.TimeOfDay.MORNING, GraphicsSettings.TimeOfDay.MIDDAY, GraphicsSettings.TimeOfDay.GOLDEN]:
		for fwd in [false, true]:
			var lut := PostProcess.lut_for(t, fwd)
			_check(lut != null and lut.get_width() == 1024 and lut.get_height() == 32, "grade: lookup for time %d (forward %s)" % [t, fwd])
	var lut_img := PostProcess.lut_for(GraphicsSettings.TimeOfDay.AFTERNOON, false).get_image()
	_check(lut_img.get_pixel(0, 0).get_luminance() < 0.1 and lut_img.get_pixel(1023, 31).get_luminance() > 0.9, "grade: black stays dark and white stays bright")
	# The TV cameraman's drift stays tiny, and grows while panning.
	var most := 0.0
	var most_pan := 0.0
	for i in 600:
		most = maxf(most, RoundCamera.operator_offset(i * 0.1, 0.0).length())
		most_pan = maxf(most_pan, RoundCamera.operator_offset(i * 0.1, 1.0).length())
	_check(most > 0.0 and most < deg_to_rad(0.1), "camera operator: resting drift under 0.1 degree")
	_check(most_pan > most and most_pan < deg_to_rad(0.3), "camera operator: more drift while panning, under 0.3 degree")
	# The TV long lens: wide near the player, zoomed on a ball far away,
	# never past its limits.
	_check(RoundCamera.zoom_fov(50.0, 10.0) == 50.0, "long lens: the player's lens on a ball close by")
	_check_near(RoundCamera.zoom_fov(50.0, 60.0), rad_to_deg(2.0 * atan(13.0 / 60.0)), 1e-3, "long lens: 26 m of picture at 60 m")
	_check(RoundCamera.zoom_fov(50.0, 1000.0) == 15.0 and RoundCamera.zoom_fov(25.0, 1000.0) == 9.0, "long lens: no narrower than its limits")
	var capped := RoundCamera.cap_look_up(Vector3.ZERO, Vector3(0, 30, 10), deg_to_rad(20.0))
	_check_near(capped.y, tan(deg_to_rad(20.0)) * 10.0, 1e-4, "ball cam: tilts up no further than its cap")
	_check(RoundCamera.cap_look_up(Vector3.ZERO, Vector3(0, 1, 10), deg_to_rad(20.0)) == Vector3(0, 1, 10), "ball cam: a low ball is looked at as it is")
	var path := "user://test_settings.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("game", "folder", "/somewhere")
	cfg.save(path)
	var s := GraphicsSettings.new()
	s.quality = GraphicsSettings.Quality.ULTRA
	s.msaa = 4
	s.render_scale = 0.75
	s.fov = 70.0
	s.wind = Wind.Level.STRONG
	s.presentation = GraphicsSettings.Presentation.CLASSIC
	s.skill = 1
	s.green_firmness = 2
	s.green_speed = 0
	s.swing_method = 0
	s.ui_scale = 3
	s.gimme = 2
	s.mulligans = 1
	s.pickup = 2
	s.captions = true
	s.launch_monitor = true
	s.save(path)
	var loaded := GraphicsSettings.load_saved(path)
	_check(loaded.ui_scale == 3 and GraphicsSettings.new().ui_scale == 1, "interface size saved, normal by default")
	_check(loaded.gimme == 2 and loaded.mulligans == 1 and loaded.launch_monitor, "house rules and launch monitor saved")
	_check(loaded.pickup == 2 and GraphicsSettings.new().pickup == 0, "pick up saved, off by default")
	_check(loaded.captions and not GraphicsSettings.new().captions, "captions saved, off by default")
	_check(SoundCaptions.voice("Great Shot!") == "[Golfer: Great Shot]" and SoundCaptions.voice("Birdie", "Ann") == "[Ann: Birdie]"
			and SoundCaptions.voice("") == "", "voice captions")
	_check(SoundCaptions.crowd(&"crowd_roar") == "[The crowd roars]" and SoundCaptions.crowd(&"club") == "", "crowd captions")
	_check(GolfRound.pickup_limit(0, 4) == GolfRound.MAX_STROKES and GolfRound.pickup_limit(1, 3) == 6
			and GolfRound.pickup_limit(1, 5) == GolfRound.MAX_STROKES and GolfRound.pickup_limit(2, 4) == 7,
			"pick-up scores: off, double par, triple bogey, never past the limit")
	_check(loaded.quality == GraphicsSettings.Quality.ULTRA, "quality saved")
	_check(loaded.msaa == 4, "msaa saved")
	_check_near(loaded.render_scale, 0.75, 1e-6, "render scale saved")
	_check_near(loaded.fov, 70.0, 1e-6, "fov saved")
	_check(loaded.wind == Wind.Level.STRONG, "wind saved")
	_check(loaded.presentation == GraphicsSettings.Presentation.CLASSIC, "presentation saved")
	_check(loaded.skill == 1, "swing skill saved")
	_check(loaded.green_firmness == 2 and loaded.green_speed == 0, "green options saved")
	_check(loaded.swing_method == 0 and GraphicsSettings.new().swing_method == 1, "swing method saved, mouse by default")
	_check(GraphicsSettings.new().broadcast(), "broadcast presentation by default")
	cfg = ConfigFile.new()
	cfg.load(path)
	_check(cfg.get_value("game", "folder", "") == "/somewhere", "other sections kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(Materials.terrain().shader != null, "terrain shader loads")
	_check(Materials.water().shader != null, "water shader loads")
	_check(Materials.water_surface().get_shader_parameter("disc") == false, "course water isn't cut to a disc")

	# Looks: a preset sets everything, a saved look comes back, and settings
	# saved before looks existed get one picked for the device.
	s = GraphicsSettings.new()
	s.apply_look(GraphicsSettings.Look.PHOTOREAL)
	_check(s.lighting == GraphicsSettings.Lighting.PHOTOREAL and s.grass > 0 and s.foliage_wind and s.cloud_shadows, "photoreal look")
	s.apply_look(GraphicsSettings.Look.CLASSIC)
	_check(s.lighting == GraphicsSettings.Lighting.CLASSIC and s.grass == 0 and s.sharpen == 0 and not s.dof, "classic look is plain")
	_check(s.trees == 0, "classic look keeps the course's own trees")
	s.apply_look(GraphicsSettings.Look.PERFORMANCE)
	_check(s.quality == GraphicsSettings.Quality.LOW and s.render_scale < 1.0 and s.target_fps() > 0, "performance look")
	s.apply_look(GraphicsSettings.Look.CINEMATIC)
	s.grain = 1
	s.trees = 1
	s.look = GraphicsSettings.Look.CUSTOM
	s.save(path)
	loaded = GraphicsSettings.load_saved(path)
	_check(loaded.look == GraphicsSettings.Look.CUSTOM and loaded.grain == 1 and loaded.grade == GraphicsSettings.Grade.FILM, "custom look saved")
	_check(loaded.dof and loaded.ssao and loaded.bloom == 3, "effects saved")
	_check(loaded.trees == 1, "tree setting saved")
	cfg = ConfigFile.new()
	cfg.set_value("graphics", "quality", 1)
	cfg.save(path)
	loaded = GraphicsSettings.load_saved(path)
	_check(loaded.look == GraphicsSettings.detect_look(), "old settings get a look for the device")
	cfg = ConfigFile.new()
	cfg.set_value("graphics", "look", GraphicsSettings.Look.NATURAL)
	cfg.set_value("graphics", "grass", 0)
	cfg.set_value("graphics", "fov", 50.0)
	cfg.save(path)
	loaded = GraphicsSettings.load_saved(path)
	var natural := GraphicsSettings.new()
	natural.apply_look(GraphicsSettings.Look.NATURAL)
	_check(loaded.look == GraphicsSettings.Look.NATURAL and loaded.grass == natural.grass, "presets saved by an older version are redone")
	_check_near(loaded.fov, 40.0, 1e-6, "the old default lens moves to the long lens")
	_check(RoundCamera.lens_factor(50.0) == 1.0 and RoundCamera.lens_factor(40.0) > 1.2, "a longer lens stands the aim view further back")
	loaded.save(path)
	cfg.load(path)
	_check(int(cfg.get_value("graphics", "look_version", 0)) == GraphicsSettings.LOOK_VERSION, "look version saved")
	_check(not GraphicsSettings.web_capable(), "the higher web tier is for the browser only")
	# The browser's tier from the page's own report of the device
	# (WebDevice): Godot only sees "WebKit WebGL" in Chrome.
	var tier_of := func(info: Dictionary, mobile := false, ios := false) -> int:
		WebDevice.override_info = info
		var t := WebDevice.tier(mobile, ios)
		WebDevice.override_info = {}
		return t
	_check(tier_of.call({"renderer": "ANGLE (Google, Vulkan 1.3.0 (SwiftShader Device (Subzero)), SwiftShader driver)", "cores": 8}) == WebDevice.Tier.LEAN, "web tier: software rendering is lean")
	_check(tier_of.call({"renderer": "ANGLE (NVIDIA, NVIDIA GeForce RTX 3060 Direct3D11 vs_5_0 ps_5_0, D3D11)", "caveat": true, "cores": 8}) == WebDevice.Tier.LEAN, "web tier: the browser calling WebGL slow is lean")
	_check(tier_of.call({"renderer": "ANGLE (Intel, Intel(R) HD Graphics 620 Direct3D11 vs_5_0 ps_5_0, D3D11)", "cores": 4}) == WebDevice.Tier.LEAN, "web tier: Intel HD Graphics is lean")
	_check(tier_of.call({"renderer": "ANGLE (Intel, Intel(R) UHD Graphics 620 Direct3D11 vs_5_0 ps_5_0, D3D11)", "cores": 8}) == WebDevice.Tier.STANDARD, "web tier: Intel UHD Graphics is standard")
	_check(tier_of.call({"renderer": "ANGLE (Intel, Intel(R) Iris(R) Xe Graphics Direct3D11 vs_5_0 ps_5_0, D3D11)", "cores": 8, "memory": 8}) == WebDevice.Tier.STANDARD, "web tier: Iris Xe laptop graphics is standard")
	_check(tier_of.call({"renderer": "ANGLE (AMD, AMD Radeon(TM) Graphics Direct3D11 vs_5_0 ps_5_0, D3D11)", "cores": 12, "memory": 16}) == WebDevice.Tier.STANDARD, "web tier: Ryzen built-in graphics is standard")
	_check(tier_of.call({"renderer": "ANGLE (NVIDIA, NVIDIA GeForce RTX 3060 Direct3D11 vs_5_0 ps_5_0, D3D11)", "cores": 12, "memory": 16}) == WebDevice.Tier.HIGH, "web tier: a gaming card is high")
	_check(tier_of.call({"renderer": "ANGLE (NVIDIA, NVIDIA GeForce RTX 3060 Direct3D11 vs_5_0 ps_5_0, D3D11)", "cores": 2}) == WebDevice.Tier.LEAN, "web tier: two cores are lean")
	_check(tier_of.call({"renderer": "ANGLE (NVIDIA, NVIDIA GeForce RTX 3060 Direct3D11 vs_5_0 ps_5_0, D3D11)", "cores": 12, "memory": 4}) == WebDevice.Tier.STANDARD, "web tier: 4 GB is standard")
	_check(tier_of.call({"renderer": "Apple GPU", "cores": 6}, true, true) == WebDevice.Tier.HIGH, "web tier: an iPad is high")
	_check(tier_of.call({"renderer": "Apple GPU", "cores": 6, "w": 820, "h": 1180}, true, true) == WebDevice.Tier.HIGH, "web tier: an iPad that gives its screen is high")
	_check(tier_of.call({"renderer": "Apple GPU", "cores": 6, "w": 430, "h": 932}, true, true) == WebDevice.Tier.STANDARD, "web tier: an iPhone is standard, never high")
	_check(tier_of.call({"renderer": "Adreno (TM) 740", "cores": 8, "w": 412, "h": 915}, true) == WebDevice.Tier.STANDARD, "web tier: a good Android phone is standard")
	_check(tier_of.call({"renderer": "Mali-G52 MC2", "cores": 8, "w": 412, "h": 915}, true) == WebDevice.Tier.LEAN, "web tier: an old phone chip stays lean")
	_check(tier_of.call({"renderer": "Mali-G52 MC2", "cores": 8}, true) == WebDevice.Tier.LEAN, "web tier: an old phone chip is lean")
	_check(tier_of.call({"renderer": "Adreno (TM) 740", "cores": 8}, true) == WebDevice.Tier.HIGH, "web tier: a good phone chip is high")
	_check(tier_of.call({"renderer": "WebKit WebGL", "cores": 4}) == WebDevice.Tier.STANDARD, "web tier: a hidden chip on four cores is standard")
	# The browser's pixel budget: a 1080p window keeps High whole, a Retina
	# laptop draws about 2M pixels but never under half, and a 1x screen
	# never under 0.7.
	_check(GraphicsSettings.web_render_scale(1.0, 1920.0 * 1080.0, GraphicsSettings.Quality.HIGH, 1.0) == 1.0, "web pixel budget: 1080p keeps High whole")
	var web_retina := GraphicsSettings.web_render_scale(1.0, 2880.0 * 1800.0, GraphicsSettings.Quality.HIGH, 2.0)
	_check(web_retina > 0.6 and web_retina < 0.65, "web pixel budget: Retina laptop at High (%.3f)" % web_retina)
	_check(GraphicsSettings.web_render_scale(1.0, 5120.0 * 2880.0, GraphicsSettings.Quality.LOW, 2.0) == 0.5, "web pixel budget: floor on a 2x screen")
	_check(GraphicsSettings.web_render_scale(0.75, 1920.0 * 1080.0, GraphicsSettings.Quality.LOW, 1.0) == 0.7, "web pixel budget: floor on a 1x screen")
	_check(GraphicsSettings.web_render_scale(0.6, 1920.0 * 1080.0, GraphicsSettings.Quality.LOW, 1.0) == 0.6, "web pixel budget: a lower chosen scale stays")
	var phone_scale := GraphicsSettings.web_render_scale(1.0, 860.0 * 1864.0, GraphicsSettings.Quality.MEDIUM, 2.0, true)
	_check(absf(860.0 * 1864.0 * phone_scale * phone_scale - GraphicsSettings.WEB_PHONE_PIXEL_BUDGET) < 2000.0, "web pixel budget: a phone draws its own budget (%.2f)" % phone_scale)
	# FrameWatch: slow when the median frame is under 50 fps (30 for the
	# lean step); it steps a
	# look the game picked down to Performance, then its lean form, and
	# leaves a look the player chose alone.
	var fast := PackedFloat32Array()
	var slow := PackedFloat32Array()
	for i in 60:
		fast.append(16.7 if i % 10 else 200.0)
		slow.append(50.0 if i % 10 else 16.0)
	_check(not FrameWatch.is_slow(fast) and FrameWatch.is_slow(slow), "frame watch: median frame, hitches aside")
	var mid := PackedFloat32Array()
	for i in 60:
		mid.append(25.0)
	_check(FrameWatch.is_slow(mid) and not FrameWatch.is_slow(mid, FrameWatch.LEAN_MS), "frame watch: 40 fps leaves Natural but not Performance")
	var auto := GraphicsSettings.new()
	auto.apply_look(GraphicsSettings.Look.NATURAL)
	FrameWatch.step_down(auto)
	_check(auto.look == GraphicsSettings.Look.PERFORMANCE and not auto.lean, "frame watch: Natural steps to Performance")
	FrameWatch.step_down(auto)
	_check(auto.look == GraphicsSettings.Look.PERFORMANCE and auto.lean and auto.grass == 0 and auto.trees == 1, "frame watch: then Performance's lean form, with the near 3D trees")
	_check(FrameWatch.next_look(auto) < 0, "frame watch: nothing below lean")
	var chosen := GraphicsSettings.new()
	chosen.apply_look(GraphicsSettings.Look.NATURAL)
	chosen.auto_look = false
	_check(FrameWatch.next_look(chosen) < 0, "frame watch: a look the player chose stays")
	# A step that ran no faster is undone and the watch stops: a phone held
	# at 30 frames a second (iOS Low Power Mode) was taken to the lean form
	# and kept there, looking broken and no quicker.
	_check(not FrameWatch.helped(33.3, 33.3) and not FrameWatch.helped(33.3, 30.0) and FrameWatch.helped(33.3, 16.7), "frame watch: only a real speed-up counts")
	var held := GraphicsSettings.new()
	held.apply_look(GraphicsSettings.Look.NATURAL)
	var watch := FrameWatch.new()
	watch._settings = held
	watch._before_look = held.look
	watch._before_lean = held.lean
	watch._before_ms = 33.3
	FrameWatch.step_down(held)
	var put_back := []
	watch.restored.connect(func(l: int) -> void: put_back.append(l))
	var capped_path := "user://test_frame_held.cfg"
	watch.save_path = capped_path
	watch._check_step(33.4)
	_check(held.look == GraphicsSettings.Look.NATURAL and not held.lean and held.frame_capped and put_back == [GraphicsSettings.Look.NATURAL], "frame watch: a step that didn't help is put back, and the watch stops")
	watch.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(capped_path))
	# An iPhone's chip is a good one (it never goes lean), though the phone
	# is held to the middle tier.
	WebDevice.override_info = {"renderer": "Apple GPU", "cores": 6, "w": 430, "h": 932}
	_check(WebDevice.good_chip(true, true) and WebDevice.tier(true, true) == WebDevice.Tier.STANDARD, "web: an iPhone has a good chip on the middle tier")
	WebDevice.override_info = {"renderer": "Mali-G52 MC2", "cores": 8, "w": 412, "h": 915}
	_check(not WebDevice.good_chip(true, false), "web: an old phone chip is not a good one")
	WebDevice.override_info = {}
	# The filmed (2D) golfer only when the player turns it on, and the
	# device report names whichever golfer is drawn.
	_check(not GraphicsSettings.new().photo_golfer, "the 3D golfer by default")
	_check(DeviceReport.golfer_kind(null) == "none" and DeviceReport.look_name(GraphicsSettings.Look.NATURAL) == "Natural", "device report names")
	# Still-frame sharpening: half the frame rate buys the square root of
	# two along each side, never past native (or a scale asked above it).
	var dyn := DynamicResolution.new()
	dyn.max_scale = 0.7
	_check(absf(dyn.rest_scale(0.7) - 0.7 * sqrt(2.0)) < 0.001, "still frame: sqrt(2) the moving scale")
	_check(is_equal_approx(dyn.rest_scale(0.9), 1.0), "still frame: no sharper than native")
	dyn.max_scale = 1.2
	_check(is_equal_approx(dyn.rest_scale(1.0), 1.2), "still frame: up to a scale the player asked above native")
	_check(not dyn.still_frame(), "still frame: moving frames count for the frame watch")
	dyn.resting = true
	_check(dyn.still_frame(), "still frame: the frame watch leaves resting frames out")
	dyn.free()
	auto.save(path)
	var auto_loaded := GraphicsSettings.load_saved(path)
	_check(auto_loaded.lean and auto_loaded.auto_look and auto_loaded.grass == 0, "lean look saved")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	loaded = GraphicsSettings.load_saved(path)
	_check(loaded.look == GraphicsSettings.detect_look(), "first run gets a look for the device")
	GraphicsSettings.force_look = GraphicsSettings.Look.CLASSIC
	loaded = GraphicsSettings.load_saved(path)
	GraphicsSettings.force_look = -1
	_check(loaded.look == GraphicsSettings.Look.CLASSIC, "forced look")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# The desktop launcher's requests: a look, then a quality, applied once.
	cfg = ConfigFile.new()
	cfg.set_value("graphics", "look", GraphicsSettings.Look.CLASSIC)
	cfg.set_value("graphics", "look_version", GraphicsSettings.LOOK_VERSION)
	cfg.set_value("graphics", "display_mode", GraphicsSettings.DisplayMode.EXCLUSIVE)
	cfg.set_value("graphics", "window_width", 1920)
	cfg.set_value("graphics", "window_height", 1080)
	cfg.set_value("launcher", "look", GraphicsSettings.Look.NATURAL)
	cfg.save(path)
	loaded = GraphicsSettings.load_saved(path)
	_check(loaded.look == GraphicsSettings.Look.NATURAL and loaded.grass == natural.grass, "the launcher's look is applied")
	_check(loaded.display_mode == GraphicsSettings.DisplayMode.EXCLUSIVE and loaded.window_size == Vector2i(1920, 1080), "display mode and window size load")
	cfg = ConfigFile.new()
	cfg.load(path)
	_check(not cfg.has_section("launcher") and int(cfg.get_value("graphics", "look", -1)) == GraphicsSettings.Look.NATURAL, "launcher requests are used up and saved")
	cfg.set_value("launcher", "quality", GraphicsSettings.Quality.LOW)
	cfg.save(path)
	loaded = GraphicsSettings.load_saved(path)
	_check(loaded.quality == GraphicsSettings.Quality.LOW and loaded.look == GraphicsSettings.Look.CUSTOM, "the launcher's quality makes the look custom")
	cfg = ConfigFile.new()
	cfg.set_value("audio", "master", 50)
	cfg.set_value("audio", "music", 0)
	cfg.save(path)
	_check_near(AudioSettings.level("master", path), 0.5, 1e-6, "master volume")
	_check(AudioSettings.music_db(path) <= -79.0 and AudioSettings.level("effects", path) == 1.0, "music off, unset volumes full")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for g in GraphicsSettings.Grade.values():
		_check(g < PostProcess.GRADES.size(), "grade %d has values" % g)
	_check(GraphicsSettings.TIME_NAMES.size() == GraphicsSettings.TimeOfDay.size(), "a name per time of day")
	var noon := Scenery.time_light(GraphicsSettings.TimeOfDay.MIDDAY, 0.0)
	var dawn := Scenery.time_light(GraphicsSettings.TimeOfDay.ROUND, 0.0)
	var half := Scenery.time_light(GraphicsSettings.TimeOfDay.ROUND, 0.5)
	var dusk := Scenery.time_light(GraphicsSettings.TimeOfDay.ROUND, 1.0)
	_check(noon.elevation > dawn.elevation and dawn.elevation > dusk.elevation, "the sun is highest at midday, lowest at golden hour")
	_check(half.elevation < noon.elevation and half.elevation > Scenery.TIMES["afternoon"].elevation, "through the round blends the light (%.1f)" % half.elevation)
	_check((dusk.sun as Color).b < (noon.sun as Color).b, "golden hour sun is warm")
	_check(Scenery.time_light(GraphicsSettings.TimeOfDay.AFTERNOON, 0.7).elevation == Scenery.TIMES["afternoon"].elevation, "afternoon is the afternoon sun at any point of the round")
	var sunset := Scenery.time_light(GraphicsSettings.TimeOfDay.SUNSET, 0.0)
	var early := Scenery.time_light(GraphicsSettings.TimeOfDay.DAWN, 0.0)
	_check(sunset.elevation < dusk.elevation and early.elevation < dawn.elevation, "dawn and sunset sit lowest")
	_check(absf(float(early.bearing) - float(sunset.bearing)) > 120.0, "dawn and sunset light from opposite sides")
	_check((sunset.sun as Color).b < (dusk.sun as Color).b, "sunset is the warmest sun")
	# Shade adaptation: open ground, a lone tree's shadow, a closed wood.
	var wood := ObstacleField.new()
	wood.add_cylinder(0.0, 0.0, 0.3, 0.0, 4.0, ObstacleField.Kind.SOLID)
	wood.add_cylinder(0.0, 0.0, 4.0, 3.0, 12.0, ObstacleField.Kind.CANOPY)
	wood.finalize()
	var sun_up := Vector3(0.3, 0.9, 0.3).normalized()
	var open_cover := Scenery.shade_cover(wood, Vector3(40.0, 1.2, 0.0), sun_up)
	var lone := Scenery.shade_cover(wood, Vector3(1.5, 1.2, 0.0), sun_up)
	_check(open_cover == Vector2.ZERO and Scenery.shade_adapt_for(open_cover) == 1.0, "open ground: no shade adaptation")
	_check(lone.y == 1.0 and lone.x > 0.3 and lone.x < 0.65, "under a lone crown: sun blocked, part of the sky (%.2f)" % lone.x)
	var forest := ObstacleField.new()
	for i in range(-4, 5):
		for j in range(-4, 5):
			forest.add_cylinder(i * 7.0, j * 7.0, 5.0, 3.0, 14.0, ObstacleField.Kind.CANOPY)
	forest.finalize()
	var deep := Scenery.shade_cover(forest, Vector3(3.5, 1.2, 3.5), sun_up)
	_check(deep.y == 1.0 and deep.x > 0.75, "in a wood most of the sky is shut out (%.2f)" % deep.x)
	_check(Scenery.shade_adapt_for(deep) > 1.4 and Scenery.shade_adapt_for(deep) <= Scenery.SHADE_ADAPT_MAX, "deep shade opens the exposure up")
	_check(Scenery.shade_adapt_for(lone) < Scenery.shade_adapt_for(deep), "a lone tree's shade less than a wood's")
	_check(Scenery.shade_cover(null, Vector3.ZERO, sun_up) == Vector2.ZERO, "no obstacles: open")
	var grey := Scenery.time_light(GraphicsSettings.TimeOfDay.OVERCAST, 0.0)
	var aft: Dictionary = Scenery.TIMES["afternoon"]
	_check(float(grey.energy) < 0.5 * float(aft.energy) and float(grey.fill_fwd) > float(aft.fill_fwd), "overcast: a weak sun and a strong sky fill")
	_check(float(grey.fog) > float(aft.fog) and (grey.haze as Color).b > (grey.haze as Color).r, "overcast: thicker, blue-grey distance haze")
	_check(float(grey.get("shadow", 1.0)) < 0.5 and float(grey.get("soft", 0.0)) > 1.0, "overcast: faint, soft shadows")
	_check(PhotoMode.step_time(GraphicsSettings.TimeOfDay.OVERCAST, 1) == GraphicsSettings.TimeOfDay.AFTERNOON, "photo mode steps from overcast to afternoon")
	for t in GraphicsSettings.TimeOfDay.values():
		_check(PostProcess.lut_for(t, false) != null, "time %d has a grade" % t)
	_check(PhotoMode.step_time(GraphicsSettings.TimeOfDay.SUNSET, 1) == GraphicsSettings.TimeOfDay.DAWN, "photo mode time wraps sunset to dawn")
	_check(PhotoMode.step_time(GraphicsSettings.TimeOfDay.DAWN, -1) == GraphicsSettings.TimeOfDay.SUNSET, "and back")
	_check(PhotoMode.step_time(GraphicsSettings.TimeOfDay.ROUND, 1) == GraphicsSettings.TimeOfDay.AFTERNOON, "through the round steps to afternoon")
	var flat := func(_x: float, _z: float) -> float: return 0.0
	_check_near(PhotoMode.focus_distance(Vector3(0, 10, 0), Vector3(0, -1, 1).normalized(), flat), 14.14, 0.6, "focus finds the ground")
	_check(PhotoMode.focus_distance(Vector3(0, 10, 0), Vector3(0, 0.2, 1).normalized(), flat) == PhotoMode.FOCUS_RAY, "focus on the sky is far")


## One desert-plant area for the shadow test: a single plant of
## `height` metres at `at`, as one MultiMesh instance.
func _plant_area(at: Vector3, height: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = 1
	mm.buffer = PackedFloat32Array([1, 0, 0, at.x, 0, 1, 0, at.y, 0, 0, 1, at.z])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.set_meta("shadow_height", height)
	return node


func _test_trees() -> void:
	for v in TreeFactory.VARIANTS.size():
		var spec: Array = TreeFactory.VARIANTS[v]
		var m := TreeFactory.build_mesh(spec[0], spec[1])
		_check(m.get_surface_count() == 2, "tree %d has bark and leaves" % v)
		var tris := 0
		for i in m.get_surface_count():
			tris += (m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		_check(tris > 200 and tris < 6000, "tree %d stays light (%d triangles)" % [v, tris])
		var box := m.get_aabb()
		var low := 1.2 if spec[0] == TreeFactory.Species.BUSH else 8.0
		var high := 3.5 if spec[0] == TreeFactory.Species.BUSH else 19.0
		_check(box.end.y > low and box.end.y < high and box.position.y > -0.5, "tree %d is its species' size (%.1f m)" % [v, box.end.y])
		var again := TreeFactory.build_mesh(spec[0], spec[1])
		_check(again.surface_get_array_len(1) == m.surface_get_array_len(1), "tree %d grows the same each time" % v)
	# The photoscanned trees (when fetched) and the variants in use.
	for spec: Array in TreeFactory.SCANNED:
		if not ScannedTree.available(spec[1]):
			continue
		var m := ScannedTree.build(spec[1], spec[2])
		_check(m != null and m.get_surface_count() == 2, "scanned %s has bark and leaves" % spec[1])
		var tris := 0
		for i in m.get_surface_count():
			tris += m.surface_get_array_index_len(i) / 3
		_check(tris > 2000 and tris < 60000, "scanned %s stays light (%d triangles)" % [spec[1], tris])
		var box := m.get_aabb()
		_check(box.end.y > 2.5 and box.end.y < 20.0 and box.position.y > -0.5, "scanned %s stands on the ground (%.1f m)" % [spec[1], box.end.y])
	for v in TreeFactory.SCANNED.size() if TreeFactory.scans_available() else TreeFactory.VARIANTS.size():
		_check(TreeFactory.frame_size(v) >= TreeFactory.mesh(v).get_aabb().end.y, "tree %d fits its impostor frame" % v)
	# Ultra's full-size oak leaf atlas, and the usual one otherwise.
	if ScannedTree.leaf_textures("red_oak").size() == 2:
		var usual := ScannedTree.leaf_textures("red_oak")[0].get_width()
		ScannedTree.hd = true
		var sharp := ScannedTree.leaf_textures("red_oak")[0].get_width()
		ScannedTree.hd = false
		_check(sharp == usual * 2 and ScannedTree.leaf_textures("red_oak")[0].get_width() == usual,
				"Ultra oak leaves at twice the size (%d, %d)" % [usual, sharp])
	var lib := PlaceholderObjectLibrary.new()
	TreeFactory.level = 0
	var classic := lib.instantiate("tree_pine")
	_check(classic != null and not classic.has_meta("tree_variant"), "classic trees when 3D trees are off")
	TreeFactory.level = 2
	var tree := lib.instantiate("tree_broadleaf")
	_check(tree != null and tree.has_meta("tree_variant") and tree.get_node_or_null("Full") != null, "3D tree when on")
	_check(lib.instantiate("rock") == null, "other ids still unknown")
	# A hole's trees share one MultiMesh of impostor cards.
	var hole := Node3D.new()
	for k in 3:
		var t := lib.instantiate("tree_pine")
		t.position = Vector3(k * 10.0, 0, 5.0)
		hole.add_child(t)
	var cards := TreeFactory.batch_impostors(hole)
	_check(cards != null and (cards as MultiMeshInstance3D).multimesh.instance_count == 3, "a hole's tree cards are one batch")
	var single := 0
	for t in hole.get_children():
		if t.has_meta("tree_variant") and (t.get_node_or_null("Impostor") != null or not t.has_meta("impostor_batched")):
			single += 1
	_check(single == 0, "and no tree keeps a card of its own")
	_check(TreeFactory.batch_impostors(hole) == null, "batched only once")
	hole.free()
	TreeFactory.level = 0
	classic.free()
	tree.free()
	for which in ["bark", "leaves", "needles", "bake_leaves"]:
		_check(TreeFactory.material(which).shader != null, "%s shader loads" % which)


func _test_ground_shade() -> void:
	# A 10 m tree at the origin with its crown from 4 to 10 m, radius 3 m,
	# and a sun 45 degrees up shining towards +z.
	var casters := PackedFloat32Array([0, 0, 0, 4, 10, 3, 5])
	var sun := Vector3(0, -1, 1).normalized()
	var st := GroundShade.stamps(casters, sun)
	_check(st.size() == 16, "a shadow and an occlusion stamp per caster")
	_check(is_equal_approx(st[0], 0.0) and is_equal_approx(st[1], 7.0), "shadow falls away from the sun, under the crown's middle")
	_check(is_equal_approx(st[2], 6.0) and is_equal_approx(st[3], 3.0), "shadow stretched along the sun")
	_check(st[5] > 0.0 and is_zero_approx(st[6]), "shadow stamp darkens R only")
	_check(is_equal_approx(st[7], 5.0) and is_equal_approx(st[15], -1.0), "the crown's shadow takes the tree type's shape, the occlusion an ellipse")
	_check(is_zero_approx(st[8]) and is_zero_approx(st[9]) and is_zero_approx(st[13]) and st[14] > 0.0, "occlusion at the foot, in G")
	var shape := Image.create(128, 128, false, Image.FORMAT_L8)
	shape.fill(Color.WHITE)
	var atlas := GroundShade.shape_atlas([null, shape])
	_check(atlas != null and atlas.get_width() == GroundShade.SHAPE_COLUMNS * GroundShade.SHAPE_CELL, "shadow shapes packed into an atlas")
	if atlas != null:
		var img := atlas.get_image()
		_check(img.get_pixel(GroundShade.SHAPE_CELL + 5, 5).r > 0.9 and img.get_pixel(5, 5).r < 0.1, "a type's shape sits in its own cell")
	_check(GroundShade.shape_atlas([]) == null, "no atlas without shapes")
	# The hill shade's height grid: 2.5 m apart, at most 320 along a side.
	_check(GroundShade.terrain_grid(Rect2(0, 0, 100, 50)) == Vector2i(40, 20), "hill shade: 2.5 m grid")
	_check(GroundShade.terrain_grid(Rect2(0, 0, 1600, 800)) == Vector2i(320, 160), "hill shade: grid capped on a big hole")
	_check(GroundShade.terrain_bake_size(Vector2i(320, 160), 1536) == Vector2i(1280, 640), "hill shade: drawn 4 pixels a sample")
	_check(GroundShade.terrain_bake_size(Vector2i(320, 160), 1024) == Vector2i(1024, 512), "hill shade: bake capped at the map size")
	_check(GroundShade.terrain_bake_size(Vector2i(2000, 10), 1024) == Vector2i(2000, 10), "hill shade: never coarser than its samples")
	# A 3D object's footprint: its top rows (least y) are set; in the atlas,
	# after the billboard shapes, it is flipped so v runs along Godot +z.
	var footprint := Image.create(16, 16, false, Image.FORMAT_L8)
	footprint.fill_rect(Rect2i(0, 0, 16, 4), Color.WHITE)
	var both := GroundShade.shape_atlas([null, shape], [footprint])
	if both != null:
		var img := both.get_image()
		var cell := 2 * GroundShade.SHAPE_CELL
		_check(img.get_pixel(cell + 5, GroundShade.SHAPE_CELL - 3).r > 0.9 and img.get_pixel(cell + 5, 3).r < 0.1, "footprints go in flipped after the shapes")
	# A 10 m tall object 4 x 6 m, turned a quarter, under the same sun.
	var fs := GroundShade.footprint_stamps(PackedFloat32Array([1, 2, 2, 3, 0.5, 10, 7]), sun)
	_check(fs.size() == 16, "a shadow and an occlusion stamp per footprint")
	_check(is_equal_approx(fs[0], 1.0) and is_equal_approx(fs[1], 7.0), "footprint shadow moved along the sun by half the height")
	_check(is_equal_approx(fs[2], 3.0) and is_equal_approx(fs[3], 2.0) and is_equal_approx(fs[4], 0.5), "footprint keeps its size and turn")
	_check(is_equal_approx(fs[7], 7.0) and is_equal_approx(fs[15], 7.0), "both stamps take the footprint's shape")
	_check(is_equal_approx(fs[8], 1.0) and is_equal_approx(fs[9], 2.0) and fs[14] > 0.0, "footprint occlusion at the object")
	var low := GroundShade.stamps(casters, Vector3(0, -0.01, 1).normalized())
	_check(Vector2(low[0], low[1]).length() <= GroundShade.MAX_SLANT * 7.0 + 1e-3, "low sun shadows stay bounded")
	var course := AssetProviders.load_course("")
	var hole: HoleData = course.holes[0]
	var rect := GroundShade.hole_rect(hole)
	_check(rect.has_point(Vector2(hole.tee.x, hole.tee.z)) and rect.has_point(Vector2(hole.pin.x, hole.pin.z)), "bake covers the hole")
	var placed := GroundShade.placed_casters(hole)
	_check(placed.size() % GroundShade.CASTER_SIZE == 0, "placed objects give whole casters")
	GroundShade.bake(hole, null, sun)  # headless: nothing to draw, no error
	# The bake key: the same hole, sun and casters bake once, and any of
	# them moving bakes again; below High the bake is smaller (soft blobs
	# at a 0.9 m texel instead of 0.6 m).
	var footprints := PackedFloat32Array()
	var key := GroundShade._key_for(hole.number, 0, rect, sun, GroundShade.MAX_PIXELS, casters, footprints)
	_check(key == GroundShade._key_for(hole.number, 0, rect, sun, GroundShade.MAX_PIXELS, casters, footprints), "the same shade has the same key")
	_check(key != GroundShade._key_for(hole.number, 0, rect, Vector3(1, -1, 0).normalized(), GroundShade.MAX_PIXELS, casters, footprints), "a moved sun changes the key")
	_check(key != GroundShade._key_for(hole.number, 0, rect, sun, GroundShade.MAX_PIXELS, PackedFloat32Array([1, 0, 0, 4, 10, 3, 5]), footprints), "a moved caster changes the key")
	_check(GroundShade.max_pixels_for(GraphicsSettings.Quality.ULTRA) == GroundShade.MAX_PIXELS and GroundShade.max_pixels_for(GraphicsSettings.Quality.HIGH) == GroundShade.MAX_PIXELS, "full bake at High and Ultra")
	_check(GroundShade.max_pixels_for(GraphicsSettings.Quality.MEDIUM) == 1024 and GroundShade.max_pixels_for(GraphicsSettings.Quality.LOW) == 1024, "smaller bake below High")
	# Photo ground: the pale 2003 colours become deeper, darker turf.
	var pale := Color(0.62, 0.78, 0.55)
	var turf := CrzTerrain.realistic(pale, Surface.Type.FAIRWAY)
	_check(turf.v < pale.v and turf.s >= pale.s and absf(turf.h - CrzTerrain.MOWN_HUE) < absf(pale.h - CrzTerrain.MOWN_HUE) + 0.001, "photo ground turns deeper, darker and greener")
	var rough := CrzTerrain.realistic(Color(0.78, 0.76, 0.66), Surface.Type.ROUGH)
	_check(rough.s >= 0.3 and rough.v < 0.6, "pale rough becomes straw")
	var sand := Color(0.85, 0.8, 0.65)
	_check(absf(CrzTerrain.realistic(sand, Surface.Type.SAND).h - sand.h) < 0.01, "sand keeps its hue")


func _test_wind_gusts() -> void:
	var low := 9.0
	var high := 0.0
	for i in 2000:
		var f := WindGust.factor(i * 0.1, 3.0)
		low = minf(low, f)
		high = maxf(high, f)
	_check(low >= WindGust.LULL - 1e-4 and high <= WindGust.PEAK + 1e-4, "gusts stay between lull and peak")
	_check(high - low > 0.4, "gusts really vary (%.2f to %.2f)" % [low, high])
	_check(WindGust.visual_wind(Vector2.ZERO, 5.0) == Vector2.ZERO, "no gusts in a calm")
	var seen := WindGust.visual_wind(Vector2(4, 0), 7.0)
	_check(absf(rad_to_deg(seen.angle())) <= 8.01, "gusts swing the direction only a few degrees")
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/flag.gdshader")
	_check(mat.shader != null and mat.shader.get_code().contains("flag_wind") and mat.shader.get_code().contains("flag_phase"), "flag shader reads the eased flag wind and phase")
	_check(not mat.shader.get_code().contains("TIME"), "flag ripple phase is integrated, not TIME * a gusting frequency")
	# The ripple quickens with the wind but stays a ripple, not a thrash.
	_check(FlagMotion.ripple_hz(2.0) < 1.0 and FlagMotion.ripple_hz(9.0) < 3.0, "flag ripple is lazy in light air, brisk at 20 mph")
	_check(FlagMotion.ripple_hz(40.0) <= FlagMotion.RIPPLE_MAX_HZ, "flag ripple capped")
	# The phase never jumps, however hard the gusts swing.
	var fm := FlagMotion.new()
	fm.snap(Vector2(9, 0))
	var worst := 0.0
	for i in 600:
		var before := fm.phase
		fm.step(WindGust.visual_wind(Vector2(9, 0), 1000.0 + i / 60.0), 1.0 / 60.0)
		var moved := fposmod(fm.phase - before, 1.0)
		worst = maxf(worst, moved)
	_check(worst <= FlagMotion.RIPPLE_MAX_HZ / 60.0 + 1e-5, "flag ripple advances smoothly through gusts (%.4f cycles/frame)" % worst)
	# The cloth eases into a gust instead of snapping.
	var ease := FlagMotion.new()
	ease.snap(Vector2(5, 0))
	ease.step(Vector2(10, 0), 1.0 / 60.0)
	_check(ease.wind.x > 5.0 and ease.wind.x < 5.5, "flag eases into a gust (%.2f m/s)" % ease.wind.x)
	var calm := FlagMotion.new()
	calm.snap(Vector2.ZERO)
	_check(calm.wind == Vector2.ZERO, "flag hangs in a calm")


func _test_course_marks() -> void:
	var clubs := Club.standard_set()
	var by_name := {}
	for c in clubs:
		by_name[c.short_name] = c
	_check(CourseMarks.divot_size(by_name["Dr"], Surface.Type.TEE) == Vector2.ZERO, "no divot off the tee with a driver")
	_check(CourseMarks.divot_size(by_name["3W"], Surface.Type.FAIRWAY) == Vector2.ZERO, "fairway woods sweep the ball")
	_check(CourseMarks.divot_size(by_name["Pt"], Surface.Type.GREEN) == Vector2.ZERO, "putts take no turf")
	var seven := CourseMarks.divot_size(by_name["7i"], Surface.Type.FAIRWAY)
	var wedge := CourseMarks.divot_size(by_name["SW"], Surface.Type.FAIRWAY)
	_check(seven.x > 0.09 and seven.x < 0.18, "a 7 iron takes a hand-sized divot (%.2f m)" % seven.x)
	_check(wedge.x > seven.x, "wedges take longer divots than irons")
	_check(CourseMarks.divot_size(by_name["7i"], Surface.Type.TEE).x < seven.x, "an iron off a peg only nicks the tee")
	_check(CourseMarks.divot_size(by_name["SW"], Surface.Type.FAIRWAY, true).x < wedge.x, "chips take small divots")
	var centre := CourseMarks.divot_centre(Vector3.ZERO, Vector3(0, 0, 1), seven)
	_check(centre.z > 0.0 and absf(centre.x) < 1e-6, "divots start ahead of the ball")
	_check(CourseMarks.landing_mark(Surface.Type.GREEN, 25.0)[0] == CourseMarks.Kind.PITCH_MARK, "approach shots mark the green")
	_check(CourseMarks.landing_mark(Surface.Type.GREEN, 3.0).is_empty(), "a rolling ball leaves no pitch mark")
	_check(CourseMarks.landing_mark(Surface.Type.SAND, 20.0)[0] == CourseMarks.Kind.SAND_CRATER, "balls plug craters in sand")
	_check(CourseMarks.landing_mark(Surface.Type.FAIRWAY, 30.0).is_empty(), "fairway landings leave no mark")
	var course := AssetProviders.load_course("")
	var t := course.holes[0].terrain
	var marks := CourseMarks.new()
	for i in CourseMarks.MAX_MARKS + 5:
		marks.add_divot(t, course.holes[0].tee + Vector3(0, 0, 60 + i), Vector3(0, 0, 1), by_name["8i"], Surface.Type.FAIRWAY)
	_check(marks.mark_count() == CourseMarks.MAX_MARKS, "marks are capped per hole")
	marks.free()
	# Footprints: find a bunker on the first hole and stand in it.
	var sand := Vector3.INF
	var h0 := course.holes[0]
	# Along the hole from the tee towards the pin, and out to either side.
	var down := Vector3(h0.pin.x - h0.tee.x, 0.0, h0.pin.z - h0.tee.z).normalized()
	var across := down.cross(Vector3.UP)
	for d in range(0, 420, 2):
		for x in range(-60, 61, 2):
			var at := h0.tee + down * d + across * x
			var back := at - down * 3.0
			if t.surface_at(at.x, at.z) == Surface.Type.SAND and t.surface_at(back.x, back.z) == Surface.Type.SAND:
				sand = Vector3(at.x, 0.0, at.z)
				break
		if sand != Vector3.INF:
			break
	_check(sand != Vector3.INF, "the built-in course has a bunker")
	if sand != Vector3.INF:
		var spots := CourseMarks.footprint_spots(t, sand, Vector3(0, 0, 1), Vector3(1, 0, 0))
		_check(spots.size() >= 2, "footprints in the bunker (%d)" % spots.size())
		var on_sand := true
		for spot in spots:
			var at: Vector3 = spot[0]
			on_sand = on_sand and t.surface_at(at.x, at.z) == Surface.Type.SAND
		_check(on_sand, "footprints only on sand")
		_check(spots.size() <= 2 + CourseMarks.MAX_STEPS, "the walk in is bounded")
	# The TV tracer stops at the first landing, not after the bounces.
	var sr := ShotResult.new()
	sr.points = PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 20, 50), Vector3(0, 0.1, 99), Vector3(0, 2, 105), Vector3(0, 0, 110)])
	sr.first_landing = Vector3(0, 0, 100)
	sr.carry_m = 100.0
	_check(GolfRound.tracer_end(sr) == 2, "the tracer ends at the first landing")
	sr.carry_m = 0.0
	_check(GolfRound.tracer_end(sr) == 4, "a putt's trace runs to the end")
	# The green-side inset tilts up at most 12 degrees after a high ball.
	var pt := GolfRound.pip_target(Vector3(0, 2, 0), Vector3(0, 40, 100))
	_check_near(rad_to_deg(atan2(pt.y - 2.0, 100.0)), GolfRound.PIP_MAX_TILT, 1e-3, "the inset camera stays on the green")
	_check_near(GolfRound.pip_target(Vector3(0, 2, 0), Vector3(0, 1, 30)).y, 1.0, 1e-6, "the inset follows a low ball")
	# Tee markers stand square to the line of the hole, 5.5 m apart.
	var tm := GolfRound.tee_marker_spots(Vector3.ZERO, Vector3(100, 0, 0))
	_check_near(tm[0].distance_to(tm[1]), GolfRound.TEE_MARKER_GAP, 1e-4, "tee markers 5.5 m apart")
	_check_near(absf(tm[0].z - tm[1].z), GolfRound.TEE_MARKER_GAP, 1e-4, "tee markers square to an east-bound hole")
	_check(tm[0].x > 0.0 and tm[1].x > 0.0, "tee markers just in front of the ball")
	var all_clubs := Club.standard_set()
	_check_near(CourseMarks.stance_for(all_clubs[0]), CourseMarks.STANCE_WOOD, 1e-6, "the driver stands 0.93 m off the ball")
	_check_near(CourseMarks.stance_for(all_clubs[11]), CourseMarks.STANCE_IRON, 1e-6, "the sand wedge stands closer, 0.62 m")


func _test_perf_helpers() -> void:
	_check(GolferCloth._close([1.0, Vector3(0.1, 0, 0), Vector4.ONE], [1.0 + 5e-5, Vector3(0.1, 5e-5, 0), Vector4.ONE]), "cloth: a change under a tenth of a millimetre isn't pushed")
	_check(not GolferCloth._close([Vector3(0.1, 0, 0)], [Vector3(0.1, 0.001, 0)]), "cloth: a millimetre's move is pushed")


func _test_crowd_people_kept() -> void:
	# The crowd cards' baked people are kept between rounds and visits, per
	# renderer, and a file of the wrong size is baked again.
	var before := CrowdImpostors.cache_dir
	CrowdImpostors.cache_dir = "user://test_crowd_cache"
	var fwd := CrowdImpostors.cache_path(true)
	var compat := CrowdImpostors.cache_path(false)
	_check(fwd != compat, "each renderer keeps its own crowd atlas")
	_check(fwd.begins_with("user://test_crowd_cache/"), "the atlas is kept in the cache folder")
	var size := Vector2i(CrowdImpostors.PEOPLE * CrowdImpostors.CELL.x, CrowdImpostors.FRAMES * CrowdImpostors.CELL.y)
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.set_pixel(3, 5, Color(0.2, 0.4, 0.6, 0.5))
	CrowdImpostors.keep(Image.create_empty(8, 8, false, Image.FORMAT_RGBA8), compat)
	CrowdImpostors.keep(img, fwd)
	_check(not FileAccess.file_exists(compat), "keeping a new atlas drops the older one")
	var back := CrowdImpostors.load_kept(fwd)
	_check(back != null and back.get_size() == size, "the kept atlas loads back")
	if back != null:
		_check(back.get_pixel(3, 5).is_equal_approx(img.get_pixel(3, 5)), "the kept atlas is exact")
		_check(back.get_pixel(0, 0).a == 0.0, "clear pixels stay clear")
	CrowdImpostors.keep(Image.create_empty(8, 8, false, Image.FORMAT_RGBA8), fwd)
	_check(CrowdImpostors.load_kept(fwd) == null, "an atlas of the wrong size is baked again")
	_check(CrowdImpostors.load_kept("user://test_crowd_cache/none.png") == null, "no kept atlas, no image")
	DirAccess.remove_absolute(fwd)
	CrowdImpostors.cache_dir = before


func _test_load_times() -> void:
	# A timed load: one part per loading-card line, repeats added up, and a
	# summary once it is done; nothing is timed outside a load.
	LoadTimes.phase("Not timed")
	_check(LoadTimes.finish().is_empty(), "no load, no summary")
	LoadTimes.begin("main")
	LoadTimes.phase("Reading the course...")
	LoadTimes.phase("Shaping the ground...")
	LoadTimes.phase("Reading the course...")
	var s := LoadTimes.finish()
	_check(s.begins_with("main ready in "), "the summary names the load: %s" % s)
	_check(LoadTimes.summary == s, "the summary is kept")
	_check(LoadTimes.finish().is_empty(), "a load finishes once")
	_check(LoadTimes._parts.size() == 3 and LoadTimes._parts[1][0] == "Reading the course", "repeated parts add up, without the dots")


func _test_gallery() -> void:
	_check_near(Gallery.rope_drop(0.0), 0.0, 1e-6, "the rope is at full height at a stake")
	_check_near(Gallery.rope_drop(0.5), Gallery.ROPE_SAG, 1e-6, "the rope sags most mid-span")
	var course := PlaceholderCourseLoader.new().load_course("")
	var hole: HoleData = course.holes[0]
	var t := hole.terrain
	var lines := Gallery.tee_lines(t, hole.tee, hole.pin)
	_check(lines.size() >= 2, "gallery ropes down both sides of the tee (%d)" % lines.size())
	var ok := true
	for line in lines:
		for k in line.size() - 1:
			ok = ok and absf(Vector2(line[k].x, line[k].z).distance_to(Vector2(line[k + 1].x, line[k + 1].z)) - Gallery.STAKE_GAP) < 0.01
	_check(ok, "gallery stakes 4 m apart")
	lines.append_array(Gallery.green_lines(t, hole.pin, hole.tee))
	var spots := Gallery.crowd_spots(hole, lines, 20, 7)
	_check(spots.size() > 0 and spots.size() <= 20, "a crowd behind the ropes (%d)" % spots.size())
	var placed := true
	for i in spots.size():
		var p: Vector3 = spots[i][0]
		var s := t.surface_at(p.x, p.z)
		placed = placed and s != Surface.Type.GREEN and s != Surface.Type.SAND and s != Surface.Type.WATER
		for j in i:
			placed = placed and p.distance_to(spots[j][0]) >= Gallery.CROWD_SPACING - 1e-3
	_check(placed, "spectators off the greens and bunkers, not on top of each other")
	var lo := 1.0
	var hi := 0.0
	for k in 120:
		var c := Gallery.clump(hole.pin + Vector3(sin(k * 0.05), 0, cos(k * 0.05)) * 20.0, 7)
		lo = minf(lo, c)
		hi = maxf(hi, c)
	_check(lo >= 0.0 and hi <= 1.0 and lo < 0.3 and hi > 0.7, "the gallery bunches in knots with gaps, not an even ring (%.2f to %.2f)" % [lo, hi])
	var g := Gallery.build(hole, hole.pin, 3, 7, true)
	root.add_child(g)
	_check(g.crowd_count() <= 3, "the crowd keeps to its count")
	var shares := 0.0
	for share: float in Gallery.ARM_SHARES.values():
		shares += share
	_check_near(shares, 1.0, 1e-6, "the crowd's arm poses share out the whole gallery")
	# Nobody stands in the line of play: anyone in the lane from behind the
	# ball to the target steps out to its side; anyone outside stays put.
	var fwd := Vector3(0, 0, 1)
	var ball := Vector3(10, 0, 20)
	var in_lane := ball + Vector3(1.0, 0, 15.0)
	var step := Gallery.clear_offset(in_lane, ball, fwd, 60.0)
	var moved := in_lane + step
	var half := Gallery.CLEAR_HALF + 15.0 * Gallery.CLEAR_SPREAD
	_check(step.x > 0.0 and absf(step.z) < 1e-6 and moved.x - ball.x > half, "a spectator in the line of play steps out sideways, on their own side")
	_check(Gallery.clear_offset(ball + Vector3(0.5, 0, -6.0), ball, fwd, 60.0).length() > 0.0, "nobody stands between the camera behind the golfer and the ball")
	_check(Gallery.clear_offset(ball + Vector3(9.0, 0, 15.0), ball, fwd, 60.0) == Vector3.ZERO, "spectators beside the lane stay where they are")
	_check(Gallery.clear_offset(ball + Vector3(0.0, 0, 70.0), ball, fwd, 60.0) == Vector3.ZERO, "the gallery past the target (behind a green) stays")
	var cleared := true
	for k in 40:
		var p := ball + Vector3(randf_range(-20.0, 20.0), 0, randf_range(-20.0, 60.0))
		var q := p + Gallery.clear_offset(p, ball, fwd, 60.0)
		var along := q.z - ball.z
		if along >= -Gallery.CLEAR_BEHIND and along <= 60.0:
			cleared = cleared and absf(q.x - ball.x) >= Gallery.CLEAR_HALF + maxf(along, 0.0) * Gallery.CLEAR_SPREAD
	_check(cleared, "after stepping aside, nobody is left in the lane")
	g.clear_line(hole.tee, (hole.pin - hole.tee).normalized(), 80.0)
	g.clear_line(hole.tee, Vector3(1, 0, 0), 80.0)
	_check(Gallery.arm_pose(0.0) == CrowdArms.Pose.FOLDED and Gallery.arm_pose(0.9999) == CrowdArms.Pose.POCKETS, "arms folded is the commonest pose, pockets the rarest")
	var arm_mods := 0
	for m in g.find_children("*", "SkeletonModifier3D", true, false):
		if m is CrowdArms:
			arm_mods += 1
	var arms_ok := arm_mods == g.crowd_count()
	_check(arms_ok, "each spectator holds their arms like a spectator, not round a club")
	# Distant spectators are drawn as crowd cards, and pause off screen.
	if g.crowd_count() > 0:
		var person := g._people[0]
		var at := person.position
		var seen: Array[Plane] = []
		g.update_lod_from(at + Vector3(0, 2, -Gallery.PERSON_CARD_M - 30.0), seen)
		var cards := (g.get_node("PeopleCards") as MultiMeshInstance3D).multimesh
		_check(not person.visible and g._person_far[0] == 1 and cards.instance_count == g._people.size(), "a far spectator is drawn as their card")
		_check(g._skeletons[0] == null or g._skeletons[0].modifier_callback_mode_process == Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL, "a far spectator's bone modifiers pause")
		g.update_lod_from(at + Vector3(0, 2, -(Gallery.PERSON_CARD_M + Gallery.PERSON_NEAR_M) * 0.5), seen)
		_check(not person.visible, "between the two distances a card stays a card (no flicker)")
		g.update_lod_from(at + Vector3(0, 2, -10.0), seen)
		_check(person.visible and g._person_far[0] == 0, "a near spectator is the full person again, card folded away")
		var behind: Array[Plane] = [Plane(Vector3(0, 0, 1), at.z - 5.0)]
		g.update_lod_from(at + Vector3(0, 2, -10.0), behind)
		_check(person.visible and g._person_idle[0] == 1, "a spectator out of view keeps their place but pauses")
		g.update_lod_from(at + Vector3(0, 2, -10.0), seen)
		_check(g._person_idle[0] == 0 and (g._skeletons[0] == null or g._skeletons[0].modifier_callback_mode_process == Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE), "back in view, they move again")
	# Grandstands behind par 3 and last greens, and about half the rest.
	var h := HoleData.new()
	var with_stand := 0
	for n in range(1, 19):
		h.number = n
		h.par = 4
		with_stand += 1 if Gallery.green_stand(h, false) else 0
	h.par = 3
	_check(Gallery.green_stand(h, false) and with_stand >= 5 and with_stand <= 13, "grandstands on par 3s and about half the greens (%d of 18)" % with_stand)
	var spot := Gallery.grandstand_spot(hole)
	if not spot.is_empty():
		var capacity := Gallery.STAND_ROWS * (int(Gallery.STAND_WIDTH / Gallery.STAND_SEAT) - 1)
		_check(g.seated_count() > capacity / 2 and g.seated_count() <= capacity, "a grandstand full of people (%d)" % g.seated_count())
		var front: Vector3 = spot[0]
		_check(front.distance_to(hole.pin) > Gallery.GREEN_MARGIN + Gallery.STAND_BACK, "the grandstand stands back from the green")
	_check(g.card_count() > 0 and g.card_count() <= Gallery.CARDS_BY_QUALITY[3], "crowd cards fill in behind the 3D people (%d)" % g.card_count())
	var card_shadows := g.get_node_or_null("CardShadows") as MultiMeshInstance3D
	_check(card_shadows != null and card_shadows.multimesh.instance_count == g.card_count(), "every crowd card stands on a contact shadow")
	var sun_shadows := g.get_node_or_null("CardShadowsSun") as MultiMeshInstance3D
	_check(sun_shadows != null and sun_shadows.multimesh.instance_count == g.card_count(), "every crowd card casts a sun shadow")
	var person_shadows := g.get_node_or_null("ContactShadowsSun") as MultiMeshInstance3D
	_check(g.crowd_count() == 0 or (person_shadows != null and person_shadows.multimesh.instance_count == g.crowd_count()), "every 3D spectator casts a sun shadow")
	if not spot.is_empty():
		# A ball come to rest in the stand gets free relief, clear of it and
		# no nearer the hole; the stand is solid to the ball.
		var in_stand: Vector3 = spot[0] - (spot[1] as Vector3) * 2.0
		var drop := g.stand_relief(in_stand, hole.pin)
		_check(drop != Vector3.INF and g.stand_relief(drop, hole.pin) == Vector3.INF, "a ball in the grandstand is dropped clear of it")
		_check(drop == Vector3.INF or Vector2(drop.x - hole.pin.x, drop.z - hole.pin.z).length() >= Vector2(in_stand.x - hole.pin.x, in_stand.z - hole.pin.z).length() - 1e-3, "and no nearer the hole")
		# Behind the stand, with it between the ball and the flag: relief
		# round the hole at the same distance, to a clear view of the flag.
		var behind: Vector3 = spot[0] - (spot[1] as Vector3) * (Gallery.stand_depth() + 6.0)
		behind.y = hole.terrain.height_at(behind.x, behind.z)
		if not g.stand_sight_clear(behind, hole.pin):
			var sight_drop := g.stand_relief(behind, hole.pin)
			_check(sight_drop != Vector3.INF and g.stand_sight_clear(sight_drop, hole.pin), "a stand in the line of sight gives relief to a clear view")
			_check(sight_drop == Vector3.INF or absf(Vector2(sight_drop.x - hole.pin.x, sight_drop.z - hole.pin.z).length() - Vector2(behind.x - hole.pin.x, behind.z - hole.pin.z).length()) < 0.05, "at the same distance from the hole")
		var through := g.camera_blockers.segment_hit(in_stand + Vector3(0, 3, 0) + (spot[1] as Vector3) * 8.0, in_stand + Vector3(0, 3, 0))
		_check(not through.is_empty(), "the grandstand is solid")
	var tee_stand := Gallery.tee_stand_spot(hole, hole.pin)
	if not tee_stand.is_empty():
		var tee_front: Vector3 = tee_stand[0]
		var to_line := Vector3(hole.pin.x - hole.tee.x, 0.0, hole.pin.z - hole.tee.z).normalized()
		var off := tee_front - hole.tee
		var across := (off - to_line * off.dot(to_line))
		across.y = 0.0
		_check(across.length() > Gallery.TEE_SIDE + Gallery.CARD_FAR, "the tee grandstand stands back past the crowd by the tee rope")
	var cards := Gallery.card_spots(hole, lines, spots, 120, 7)
	var spaced := cards.size() > 0
	for i in cards.size():
		var c := cards[i]
		var cs := t.surface_at(c.x, c.z)
		spaced = spaced and cs != Surface.Type.GREEN and cs != Surface.Type.SAND and cs != Surface.Type.WATER
		for spot_i: Array in spots:
			var q: Vector3 = spot_i[0]
			spaced = spaced and Vector2(q.x - c.x, q.z - c.z).length() >= Gallery.CARD_SPACING - 1e-3
		for j in i:
			spaced = spaced and Vector2(cards[j].x - c.x, cards[j].z - c.z).length() >= Gallery.CARD_SPACING - 1e-3
	_check(spaced, "crowd cards off greens, bunkers and water, clear of people and each other")
	var low := Gallery.build(hole, hole.pin, 0, 7, false, 0)
	root.add_child(low)
	_check(low.crowd_count() == 0 and low.card_count() <= Gallery.CARDS_BY_QUALITY[0], "Low quality: cards only, no 3D people")
	low.free()
	var yaw := Gallery.facing_yaw(Vector3.ZERO, Vector3(3, 0, 4))
	var facing := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	_check(facing.distance_to(Vector3(0.6, 0, 0.8)) < 1e-4, "spectators face what they watch")
	g.watch_point(hole.tee + Vector3.UP)
	_check(g.murmur_db() == Gallery.MURMUR_DB, "the gallery murmurs")
	var murmur_at := Gallery.murmur_spots(hole, hole.pin)
	var green_m := Vector2(murmur_at[1].x - hole.pin.x, murmur_at[1].z - hole.pin.z).length()
	var tee_m := Vector2(murmur_at[0].x - hole.tee.x, murmur_at[0].z - hole.tee.z).length()
	_check(green_m >= Gallery.GREEN_MARGIN + Gallery.CROWD_FAR and tee_m >= Gallery.TEE_SIDE,
		"the murmur comes from the crowd, not the flag or the tee box")
	_check(Gallery.MURMUR_DB <= -18.0 and Gallery.MURMUR_HUSH_DB < Gallery.MURMUR_DB, "the murmur sits low in the mix")
	g.react(Commentary.Crowd.ROAR)
	g.free()
	_check_near(Gallery.stand_depth(), 6.8, 1e-4, "eight bleacher rows of 0.85 m")


func _test_course_life() -> void:
	var life := CourseLife.new()
	root.add_child(life)
	life.set("_wait", 1e9)  # no flocks but the one this test starts
	life.spawn(Vector3.ZERO)
	_check(life.flock_count() == 1, "a flock of birds sets off")
	var node := life.get_child(0) as MultiMeshInstance3D
	var start := node.position
	_check(start.y >= CourseLife.MIN_HEIGHT and start.y <= CourseLife.MAX_HEIGHT, "birds fly high over the course")
	life.step(1.0, Vector3.ZERO)
	_check_near(node.position.distance_to(start), CourseLife.SPEED, 1e-3, "birds fly at their speed")
	var n := node.multimesh.instance_count
	_check(n >= 3 and n <= 9, "a small flock (%d)" % n)
	for i in ceili(CourseLife.CROSS_DIST / CourseLife.SPEED) + 1:
		life.step(1.0, Vector3.ZERO)
	_check(life.flock_count() == 0, "flocks leave once they've crossed")
	life.free()


func _test_sound_over_distance() -> void:
	var near := SoundBank.heard_from(5.0)
	_check(near.gain_db == 0.0 and near.delay_s < 0.02, "close sounds play at once, at full level")
	var drive := SoundBank.heard_from(250.0)
	_check_near(drive.delay_s, 250.0 / 343.0, 1e-6, "sound takes 0.73 s to cover 250 m")
	_check_near(SoundBank.heard_from(40.0).gain_db, -6.0206, 1e-3, "6 dB quieter each time the distance doubles")
	_check(SoundBank.heard_from(5000.0).gain_db == SoundBank.FAINTEST_DB, "far sounds stay faintly audible")


func _test_grass() -> void:
	var course := AssetProviders.load_course("")
	var t := course.holes[0].terrain
	var tufts := 0
	var outside := 0
	# A strip across the first hole, which crosses rough on both sides.
	var tee := course.holes[0].tee
	for i in range(-6, 7):
		var key := Vector2i(floori(tee.x / GrassField.CHUNK) + i, floori((tee.z + 60.0) / GrassField.CHUNK))
		var mm := GrassField.build_chunk(t, key, 4.0)
		if mm == null:
			continue
		tufts += mm.instance_count
		var buffer: PackedFloat32Array = mm.get_meta("buffer")
		for k in mini(mm.instance_count, 50):
			var at := Vector3(buffer[16 * k + 3], buffer[16 * k + 7], buffer[16 * k + 11])
			if not GrassField.HEIGHTS.has(t.surface_at(at.x, at.z)):
				outside += 1
		var again := GrassField.build_chunk(t, key, 4.0)
		_check(again.instance_count == mm.instance_count, "chunk grows the same grass each time")
		# A far chunk is the near one's tufts with keys under the share, in
		# the same places, so the shader's thinning meets it with no seam.
		var far := GrassField.build_chunk(t, key, 4.0, GrassField.FAR_SHARE)
		var want := 0
		for k in mm.instance_count:
			if buffer[16 * k + 15] < GrassField.FAR_SHARE:
				want += 1
		var same := far != null and far.instance_count == want
		if same:
			var fb: PackedFloat32Array = far.get_meta("buffer")
			var j := 0
			for k in mm.instance_count:
				if buffer[16 * k + 15] < GrassField.FAR_SHARE:
					same = same and is_equal_approx(fb[16 * j + 3], buffer[16 * k + 3]) and is_equal_approx(fb[16 * j + 11], buffer[16 * k + 11])
					j += 1
		_check(want == 0 or same, "far grass is the near grass thinned by key, tuft for tuft")
	_check(tufts > 100, "grass grows in the rough (%d tufts)" % tufts)
	_check(outside == 0, "no grass on fairways, greens or sand")
	_check(GrassField.tuft_mesh().get_surface_count() == 1, "tuft mesh")
	# Rough grows up out of shorter grass beside it rather than standing at
	# its edge like a wall.
	_check(GrassField.edge_ramp(FlatTerrain.new(Surface.Type.ROUGH), 3.0, 4.0, Surface.Type.ROUGH, 0.7) == 1.0, "rough in rough grows to its full height")
	_check(GrassField.edge_ramp(FlatTerrain.new(Surface.Type.FAIRWAY), 3.0, 4.0, Surface.Type.ROUGH, 0.7) < 0.6, "rough beside the fairway grows short")
	_check(GrassField.edge_ramp(FlatTerrain.new(Surface.Type.ROUGH), 3.0, 4.0, Surface.Type.DEEP_ROUGH, 0.7) < 0.6, "deep rough beside the rough grows short")
	_check(not GrassField._is_far(10.0, 55.0) and GrassField._is_far(50.0, 55.0), "dense grass near the camera, sparser further out")
	var field := GrassField.new()
	field.setup(t, 1)
	# Chunks are built over frames at a budget a frame (GrassField), so
	# the field is pumped until a couple land, GreenGrid-style.
	var eye := tee + Vector3(0, 2, 60)
	for _p in 200:
		field.update_around(eye)
		if field.chunk_count() >= 2:
			break
	_check(field.chunk_count() >= 2, "builds chunks over frames")
	_check(field.mown_chunk_count() == 0, "no mown fur at the Low grass level")
	# The chunk the over-frames build lands is the one build_chunk makes
	# for the same cell: same draws, in the same order (keep them in step).
	var landed_key: Vector2i = field._chunks.keys()[0]
	var landed_node: MultiMeshInstance3D = field._chunks[landed_key]
	var landed_far := GrassField._is_far(GrassField._chunk_centre(landed_key).distance_to(Vector2(eye.x, eye.z)), GrassField.RADIUS[1])
	var sync := GrassField.build_chunk(t, landed_key, GrassField.DENSITY[1], GrassField.FAR_SHARE if landed_far else 1.0)
	var same := (sync == null and landed_node == null) or (sync != null and landed_node != null and sync.instance_count == landed_node.multimesh.instance_count and (sync.get_meta("buffer") as PackedFloat32Array) == (landed_node.multimesh.get_meta("buffer") as PackedFloat32Array))
	_check(same, "over-frames build lands the same chunk as build_chunk")
	field.free()
	# The mown fur: only on the tee, fairway and fringe, the same each time.
	var mown := GrassField.build_mown_chunk(t, Vector2i(floori(tee.x / GrassField.MOWN_CHUNK), floori(tee.z / GrassField.MOWN_CHUNK)), 100.0)
	_check(mown != null and mown.instance_count > 100, "mown fur grows on the tee")
	if mown != null:
		var mb: PackedFloat32Array = mown.get_meta("buffer")
		var off_mown := 0
		for k in mown.instance_count:
			if not GrassField.MOWN_HEIGHTS.has(t.surface_at(mb[16 * k + 3], mb[16 * k + 11])):
				off_mown += 1
		_check(off_mown == 0, "mown fur only on tees, fairways and fringes")
		_check(mb[16 * 0 + 5] < 0.03, "mown blades are cut short")
	var near := GrassField.new()
	near.setup(t, 3)
	var near_eye := Vector3(tee.x, t.height_at(tee.x, tee.z) + 1.6, tee.z)
	for _p in 400:
		near.update_around(near_eye)
		if near.mown_chunk_count() >= 2:
			break
	_check(near.mown_chunk_count() >= 2, "builds mown chunks over frames")
	# The mown chunk the over-frames build lands is the one
	# build_mown_chunk makes for the same cell.
	var mown_key: Vector2i = near._mown.keys()[0]
	var mown_node: MultiMeshInstance3D = near._mown[mown_key]
	var mown_sync := GrassField.build_mown_chunk(t, mown_key, GrassField.MOWN_DENSITY[3])
	var mown_same := (mown_sync == null and mown_node == null) or (mown_sync != null and mown_node != null and mown_sync.instance_count == mown_node.multimesh.instance_count and (mown_sync.get_meta("buffer") as PackedFloat32Array) == (mown_node.multimesh.get_meta("buffer") as PackedFloat32Array))
	_check(mown_same, "over-frames build lands the same mown chunk as build_mown_chunk")
	near.update_around(Vector3(tee.x, t.height_at(tee.x, tee.z) + 60.0, tee.z))
	_check(near.mown_chunk_count() == 0, "no mown fur seen from high up")
	near.free()


## Numbers from the C++ wind_moves_the_ball test.
func _test_wind_matches_olcore() -> void:
	var fairway := FlatTerrain.new(Surface.Type.FAIRWAY)
	var launch := Swing.launch_from_swing(_club("7i"), 1.0, 0.0, 0.0, Surface.Type.FAIRWAY)
	var head := BallPhysics.simulate_shot(launch, fairway, false, Vector3.ZERO, Vector3(0, 0, -8))
	var tail := BallPhysics.simulate_shot(launch, fairway, false, Vector3.ZERO, Vector3(0, 0, 8))
	var cross := BallPhysics.simulate_shot(launch, fairway, false, Vector3.ZERO, Vector3(8, 0, 0))
	print("  7i wind: head carry %.2f, tail carry %.2f, cross carry %.2f drift %.2f m" % [head.carry_m, tail.carry_m, cross.carry_m, cross.first_landing.x])
	_check_near(head.carry_m, 133.17, 1.0, "headwind carry")
	_check_near(tail.carry_m, 179.50, 1.0, "tailwind carry")
	_check_near(cross.carry_m, 164.77, 1.0, "crosswind carry")
	_check_near(cross.first_landing.x, 22.69, 0.5, "crosswind drift")


## Same made-up tables as synthetic_aero_exe() in the C++ tests.
static func _synthetic_aero_exe() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(64)
	out.fill(0xCD)
	for table in 2:
		var b := PackedByteArray()
		b.resize(LinksAero.TABLE_BYTES)
		b.encode_u32(0, 11)
		b.encode_u32(4, 14)
		var q := 8
		for i in 11:
			b.encode_float(q, 30.0 * i)
			q += 4
		for i in 14:
			b.encode_float(q, 10.0 * i)
			q += 4
		b.encode_u32(q, 0x00401000)
		b.encode_u32(q + 4, 0x0040102c)
		b.encode_u32(q + 8, 0)
		q += 12
		for row in 11:
			for col in 14:
				b.encode_float(q, 0.2 + 0.01 * row + 0.001 * col if table == 0 else 0.01 * col)
				q += 4
		out.append_array(b)
		var pad := PackedByteArray()
		pad.resize(40)
		pad.fill(0xCD)
		out.append_array(pad)
	return out


## The game's frame for the Links ground tests: a plane, or a flat shelf
## ending in a 3 ft drop at y = 5. Mirrors TestGround in the C++ tests.
class TestLinksGround extends LinksGround.Ground:
	var cls: int
	var gx: float
	var gy: float
	var cliff: bool

	func _init(p_cls: int, p_gx := 0.0, p_gy := 0.0, p_cliff := false) -> void:
		cls = p_cls
		gx = p_gx
		gy = p_gy
		cliff = p_cliff

	func height(x: float, y: float) -> float:
		if cliff:
			return 0.0 if y < 5.0 else -3.0
		return gx * x + gy * y

	func normal(_x: float, _y: float) -> Vector3:
		return Vector3(-gx, -gy, 1.0).normalized()

	func surface(_x: float, _y: float) -> LinksGround.Params:
		return LinksGround.surface_for_class(cls)


static func _still_air() -> LinksAero:
	var a := LinksAero.new()
	var t := {"speeds": PackedFloat64Array([0, 1]), "spins": PackedFloat64Array([0, 1]), "values": PackedFloat64Array([0, 0, 0, 0])}
	a.drag = t
	a.lift = t
	return a


static func _links_ball(pos: Vector3, vel: Vector3, spin: Vector3, mode: int) -> LinksGround.Ball:
	var b := LinksGround.Ball.new()
	b.position = pos
	b.velocity = vel
	b.spin = spin
	b.mode = mode
	if mode != LinksGround.Mode.FLIGHT:
		b.on_ground_started = true
		b.checkpoint_x = pos.x
		b.checkpoint_y = pos.y
	return b


## Steps until the ball stops; returns the step it stopped on, or -1.
static func _run_links_ball(b: LinksGround.Ball, g: LinksGround.Ground, rng: LinksGround.Rng) -> int:
	var air := _still_air()
	for k in 2000:
		LinksGround.step(b, g, air, Vector3.ZERO, rng)
		if b.mode == LinksGround.Mode.REST:
			return k
	return -1


## Steps a ball near a hole at the origin until it is holed or stops;
## returns the step, or -1. `seen` gets the state after step `at`.
static func _run_cup_ball(b: LinksGround.Ball, seen: LinksGround.Ball = null, at := -1) -> int:
	var green := TestLinksGround.new(LinksGround.GREEN)
	var air := _still_air()
	var rng := LinksGround.Rng.new()
	var cup := LinksGround.Cup.new()
	for k in 600:
		LinksGround.step(b, green, air, Vector3.ZERO, rng, LinksGround.FRAME_DT, cup)
		if k == at and seen != null:
			seen.assign(b)
		if b.mode == LinksGround.Mode.REST or b.mode == LinksGround.Mode.HOLED:
			return k
	return -1


## A 20 x 20 billboard type; `opaque` takes (x, y from the bottom).
static func _object_type(collision: int, shape: Array, opaque: Callable) -> LinksObjects.ObjType:
	var t := LinksObjects.ObjType.new()
	t.collision = collision
	t.shape = PackedFloat32Array(shape)
	var img := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	for y in 20:
		for x in 20:
			img.set_pixel(x, 19 - y, Color(1, 1, 1, 1) if opaque.call(x, y) else Color(0, 0, 0, 0))
	t.mask = img
	return t


## Flies a ball at a 10 ft billboard 20 ft away until it hits something.
static func _fly_at_billboard(type: LinksObjects.ObjType) -> LinksGround.Ball:
	var objects := LinksObjects.new()
	objects.types.append(type)
	objects.add(Vector3(0, 20, 0), 10.0, 0)
	var ball := _links_ball(Vector3(0, 0, 3), Vector3(0, 60, 0), Vector3.ZERO, LinksGround.Mode.FLIGHT)
	var ground := TestLinksGround.new(LinksGround.FAIRWAY)
	var air := _still_air()
	var rng := LinksGround.Rng.new()
	for k in 30:
		if ball.last_object >= 0 or ball.mode != LinksGround.Mode.FLIGHT:
			break
		LinksGround.step(ball, ground, air, Vector3.ZERO, rng, LinksGround.FRAME_DT, null, objects, Vector3(0, -1, 0))
	return ball


## As test_links_objects in the C++ core.
func _test_links_objects_match_olcore() -> void:
	_check_near(LinksObjects.anchor_x(-1), 0.5, 1e-12, "default anchor")
	_check_near(LinksObjects.anchor_x(0xf6), 0.5 - 10 / 128.0, 1e-12, "anchor from the extra byte")
	_check_near(LinksObjects.anchor_z(58), 58 / 256.0, 1e-12, "anchor from the extra word")
	var all := func(_x: int, _y: int) -> bool: return true
	var none := func(_x: int, _y: int) -> bool: return false
	var b := _fly_at_billboard(_object_type(1, [0.8, 1, 0, 0, 1, 1], all))
	_check(b.last_object == 0, "rock hit")
	_check_near(b.velocity.y, -0.8 * 60, 1e-4, "rock restitution")
	_check(b.position.y < 20 - 0.09 and b.position.y > 20 - 0.11, "put back 0.1 ft")
	b = _fly_at_billboard(_object_type(2, [0.5, 1, 0, 0, 1, 1], all))
	_check(b.last_object == 0, "canopy met")
	_check_near(b.velocity.y, 0.9 * 60, 1e-4, "canopy keeps 0.9")
	b = _fly_at_billboard(_object_type(1, [0.8, 1, 0, 0, 1, 1], none))
	_check(b.last_object < 0, "transparent parts let the ball by")
	var trunk := func(x: int, y: int) -> bool: return y >= 12 or (x >= 8 and x <= 11)
	b = _fly_at_billboard(_object_type(0, [0.7, 1, 0.35, 0, 0.65, 0.6], trunk))
	_check(b.last_object == 0, "trunk hit")
	var turn := (3.0 / 5.0 - 0.5) * 2.09440565
	_check_near(b.velocity.x, 0.5 * 60 * sin(2 * turn), 1e-3, "trunk turns the ball")
	_check_near(b.velocity.y, -0.5 * 60 * cos(2 * turn), 1e-3, "trunk sends it back")


## 3D objects for the tests: each quad is four corners, fanned from the
## first; a face is met from the side its corners turn anticlockwise to.
static func _test_models(quads: Array, holes := false) -> LinksObjects:
	var objects := LinksObjects.new()
	var mesh := LinksObjects.Mesh3D.new()
	for q: Array in quads:
		mesh.faces.append_array(PackedInt32Array([mesh.corners.size(), 4, 0]))
		for v: Vector3 in q:
			mesh.corners.append(mesh.positions.size())
			mesh.positions.append(v)
			mesh.uvs.append(Vector2(0.5, 0.5))
	var picture: Image = null
	if holes:
		picture = Image.create(4, 4, false, Image.FORMAT_RGBA8)
		picture.fill(Color(0, 0, 0, 0))
	mesh.holes.append(picture)
	objects.meshes.append(mesh)
	objects.add_model(0, mesh.positions)
	return objects


## Runs a ball for up to `steps` frames; `each` sees it after every step.
static func _run_with_objects(b: LinksGround.Ball, objects: LinksObjects, steps: int, each: Callable) -> LinksGround.Ball:
	var ground := TestLinksGround.new(LinksGround.FAIRWAY)
	var air := _still_air()
	var rng := LinksGround.Rng.new()
	for k in steps:
		if b.mode == LinksGround.Mode.REST:
			break
		LinksGround.step(b, ground, air, Vector3.ZERO, rng, LinksGround.FRAME_DT, null, objects, Vector3(0, -1, 0))
		each.call(b)
	return b


## As test_links_models in the C++ core.
func _test_links_models_match_olcore() -> void:
	var wall := [Vector3(-5, 20, 0), Vector3(-5, 20, 10), Vector3(5, 20, 10), Vector3(5, 20, 0)]
	var seen := {"hit": false}
	var fly := _links_ball(Vector3(0, 0, 3), Vector3(0, 60, 0), Vector3.ZERO, LinksGround.Mode.FLIGHT)
	var on_wall := func(b: LinksGround.Ball) -> void:
		if not seen.hit and b.velocity.y < 0.0:
			seen.hit = true
			seen.vy = b.velocity.y
			seen.y = b.position.y
			seen.last = b.last_object
	_run_with_objects(fly, _test_models([wall]), 30, on_wall)
	_check(seen.hit, "wall hit")
	_check_near(seen.get("vy", 0.0), -0.7 * 60, 1e-3, "wall keeps 70%")
	_check_near(seen.get("y", 0.0), 20, 1e-4, "met at the wall")
	_check(seen.get("last", 0) < 0, "a 3D object is not skipped")
	var noop := func(_b: LinksGround.Ball) -> void:
		pass
	var back := [wall[3], wall[2], wall[1], wall[0]]
	fly = _links_ball(Vector3(0, 0, 3), Vector3(0, 60, 0), Vector3.ZERO, LinksGround.Mode.FLIGHT)
	_check(_run_with_objects(fly, _test_models([back]), 30, noop).position.y > 25, "a face's back lets it through")
	fly = _links_ball(Vector3(0, 0, 3), Vector3(0, 60, 0), Vector3.ZERO, LinksGround.Mode.FLIGHT)
	_check(_run_with_objects(fly, _test_models([wall], true), 30, noop).position.y > 25, "clear texels let it through")

	var deck := [Vector3(-5, 10, 2), Vector3(-5, 30, 2), Vector3(5, 30, 2), Vector3(5, 10, 2)]
	var roll := {"rolled": false, "off": false, "z": 0.0}
	var b := _links_ball(Vector3(0, 15, 2.05), Vector3(0, 30, 0), Vector3.ZERO, LinksGround.Mode.FLIGHT)
	var on_deck := func(x: LinksGround.Ball) -> void:
		if x.mode == LinksGround.Mode.ON_OBJECT and x.position.y > 20 and not roll.rolled:
			roll.rolled = true
			roll.z = x.position.z
		if roll.rolled and x.mode == LinksGround.Mode.FLIGHT:
			roll.off = true
	b = _run_with_objects(b, _test_models([deck]), 400, on_deck)
	_check(roll.rolled, "rolls on the deck")
	_check_near(roll.z, 2.07, 1e-4, "on the deck by its radius")
	_check(roll.off, "rolls off the deck's end")
	_check(b.mode == LinksGround.Mode.REST, "comes to rest")
	_check_near(b.position.z, 0.07, 1e-4, "on the ground")
	_check_near(b.position.y, 36.943, 2e-2, "where the C++ core stops it")

	var low := [Vector3(-5, 10, 2), Vector3(-5, 20, 2), Vector3(5, 20, 2), Vector3(5, 10, 2)]
	var high := [Vector3(-5, 20, 3), Vector3(-5, 30, 3), Vector3(5, 30, 3), Vector3(5, 20, 3)]
	b = _links_ball(Vector3(0, 15, 2.07), Vector3(0, 10, 0), Vector3.ZERO, LinksGround.Mode.ON_OBJECT)
	b.on_object = 0
	b = _run_with_objects(b, _test_models([low, high]), 400, noop)
	_check(b.mode == LinksGround.Mode.REST, "a step up stops it")
	_check(b.position.y > 19 and b.position.y < 20, "stopped before the step")
	_check_near(LinksGround.object_surface().roll_resistance, 0.2, 1e-9, "object ground")


## As test_links_cup in the C++ core; every case matches the game's own code.
func _test_links_cup_matches_olcore() -> void:
	_check_near(LinksGround.cup_radius(1), 0.17708, 1e-9, "regulation hole")
	_check_near(LinksGround.cup_radius(2), 0.29167, 1e-9, "big hole")
	var seen := LinksGround.Ball.new()
	var b := _links_ball(Vector3(0.02, -1.5, 0.07), Vector3(0, 6, 0), Vector3.ZERO, LinksGround.Mode.SKID)
	_check(_run_cup_ball(b, seen, 18) == 35, "putt off the flagstick is holed on step 35")
	_check(b.mode == LinksGround.Mode.HOLED, "putt holed")
	_check(seen.mode == LinksGround.Mode.CUP_RIM, "on the rim at step 18")
	b = _links_ball(Vector3(0.02, -1.5, 0.07), Vector3(0, 6, 0), Vector3.ZERO, LinksGround.Mode.SKID)
	_run_cup_ball(b, seen, 21)
	_check(seen.mode == LinksGround.Mode.CUP_AIR and seen.flagstick_out, "off the flagstick at step 21")
	_check_near(seen.velocity.x, 0.9429, 2e-4, "flagstick vx")
	_check_near(seen.velocity.y, -0.6037, 2e-4, "flagstick vy")
	_check_near(seen.velocity.z, -0.7611, 2e-4, "flagstick vz")
	b = _links_ball(Vector3(0.02, -1.5, 0.07), Vector3(0, 6, 0), Vector3.ZERO, LinksGround.Mode.SKID)
	b.flagstick_out = true
	_check(_run_cup_ball(b) == 34 and b.mode == LinksGround.Mode.HOLED, "flagstick out: holed on step 34")
	b = _links_ball(Vector3(0.12, -1, 0.07), Vector3(0, 5, 0), Vector3.ZERO, LinksGround.Mode.SKID)
	_check(_run_cup_ball(b) == 31 and b.mode == LinksGround.Mode.HOLED, "firm putt holed on step 31")
	b = _links_ball(Vector3(0.16, -1, 0.07), Vector3(0, 4, 0), Vector3.ZERO, LinksGround.Mode.SKID)
	var lip := _run_cup_ball(b)
	_check(lip == 63 and b.mode == LinksGround.Mode.REST, "lip-out stops on step 63, got %d" % lip)
	_check_near(b.position.x, -0.08464, 2e-3, "lip-out x")
	_check_near(b.position.y, 0.64145, 2e-3, "lip-out y")
	b = _links_ball(Vector3(0.19, -1, 0.07), Vector3(0, 3.5, 0), Vector3.ZERO, LinksGround.Mode.SKID)
	_check(_run_cup_ball(b) == 47 and b.mode == LinksGround.Mode.REST, "misses the hole")
	b = _links_ball(Vector3(0.05, -0.05, 0.06), Vector3(0, 1, -3), Vector3.ZERO, LinksGround.Mode.CUP_AIR)
	_check(_run_cup_ball(b) == 10 and b.mode == LinksGround.Mode.HOLED, "dropped in on step 10")


## Same cases and numbers as the links_* tests in the C++ core, which come
## from the game's own code.
func _test_links_lie_matches_olcore() -> void:
	var s := LinksLaunch.Strike.new()
	s.face_error = 0.05
	LinksLaunch.apply_lie(s, LinksGround.surface_for_class(LinksGround.ROUGH))
	_check_near(s.spin_scale, 0.406505, 1e-6, "rough spin")
	_check_near(s.speed_scale, 0.927315, 1e-6, "rough speed")
	_check_near(s.face_error, 0.05, 1e-9, "rough keeps the face")
	# contact, speed, spin, loft: as test_links_lie in libs/olcore/tests.
	for c in [[0, 0.4, 1.5, 1.0], [3, 0.38, 1.25, 1.0], [10, 0.333333, 0.666667, 1.0], [-3, 0.7, 1.2, 1.0], [-5, 0.9, 1.0, 1.0], [-8, 0.705, 0.7, 0.73]]:
		var t := LinksLaunch.Strike.new()
		t.face_error = 0.05
		LinksLaunch.apply_lie(t, LinksGround.surface_for_class(LinksGround.SAND), c[0])
		_check_near(t.face_error, 0.0, 1e-9, "sand drops the face error")
		_check_near(t.speed_scale, c[1], 1e-5, "sand speed %d" % c[0])
		_check_near(t.spin_scale, c[2], 1e-5, "sand spin %d" % c[0])
		_check_near(t.loft_scale, c[3], 1e-6, "sand loft %d" % c[0])


func _test_links_swing_matches_olcore() -> void:
	var r := LinksLaunch.Rand.new(1)
	_check(r.next() == 41 and r.next() == 18467 and r.next() == 6334, "C runtime rand")
	# snap units, skill, contact: as test_links_swing in libs/olcore/tests.
	for c in [[16.0, 0, 0], [16.0, 1, 1], [16.0, 3, 0], [17.0, 3, 1], [-30.0, 3, -1], [10.0, 2, 0]]:
		_check(LinksLaunch.meter_contact(c[0], c[1]) == c[2], "meter contact %s" % [c])
	# class, club, skill, mouse, contact, power, seed, left-handed, teed up,
	# then aim, power, face, path, spin, speed, loft.
	var cases := [
		[LinksGround.ROUGH, 13, 3, false, -1, 100.0, 12345, false, false, 0.073820061, 98.9875, 0.011343904, 0.006179939, 0.306505, 0.897315, 1.0],
		[LinksGround.FAIRWAY, 0, 2, false, 1, 100.0, 777, false, false, 0.117637011, 98.105, 0.010139626, -0.037637011, 0.9, 0.902034979, 1.0],
		[LinksGround.DIRT, 7, 1, false, 2, 90.0, 99, false, false, 0.148869219, 90.0, 0.01, -0.068869219, 0.92, 0.9728, 1.0],
		[LinksGround.ROUGH, 11, 3, true, -2, 100.0, 5, false, false, 0.1, 100.0, 0.043633231, -0.06981317, 0.25, 0.927315, 0.95],
		[LinksGround.SAND, 17, 3, false, -1, 100.0, 42, true, false, 0.1, 94.8025, 0.0, 0.0, 1.416666667, 0.393333333, 1.0],
		[LinksGround.FAIRWAY, 0, 3, false, 1, 100.0, 2003, false, true, 0.116496095, 97.3625, 0.011466077, -0.036406095, 1.0, 1.0, 1.0],
	]
	for c in cases:
		var s := LinksLaunch.Strike.new()
		s.club = c[1]
		s.power = c[5]
		s.aim = 0.1
		s.face_error = 0.01
		s.path_error = -0.02
		var w := LinksLaunch.SwingInput.new()
		w.method = LinksLaunch.Method.MOUSE if c[3] else LinksLaunch.Method.POWERSTROKE
		w.skill = c[2]
		w.contact = c[4]
		w.mouse_face_deg = 2.5
		w.mouse_path_deg = -4.0
		w.mouse_loft = 0.95
		w.left_handed = c[7]
		w.teed_up = c[8]
		LinksLaunch.apply_swing(s, w, LinksGround.surface_for_class(c[0]), LinksLaunch.Rand.new(c[6]))
		var got := [s.aim, s.power, s.face_error, s.path_error, s.spin_scale, s.speed_scale, s.loft_scale]
		for i in got.size():
			_check_near(got[i], c[9 + i], 1e-6, "swing case %d value %d" % [cases.find(c), i])
	# Computer misses, as test_links_computer_miss: rating, max power, steady,
	# teed up, club, chip, class, power, feet, seed, then power, face, path.
	var cpu := [
		[80, 100, false, false, 12, false, LinksGround.FAIRWAY, 100.0, 300.0, 12345, 101.21875, 0.3125, 0.0],
		[70, 100, false, true, 0, false, LinksGround.FAIRWAY, 100.0, 1200.0, 777, 98.5175018, 0.0, 0.375],
		[60, 100, false, false, 3, false, LinksGround.ROUGH, 100.0, 600.0, 99, 103.9375, 0.0, 1.875],
		[95, 90, false, false, 8, false, LinksGround.SAND, 100.0, 450.0, 2003, 100.474998, 0.474999994, 0.0],
		[40, 100, true, false, 17, false, LinksGround.DEEP_GRASS, 60.0, 120.0, 5, 56.360939, 0.0, 3.9312501],
		[65, 100, false, false, 14, true, LinksGround.PATH, 30.0, 90.0, 42, 23.4375, 0.0, -1.125],
	]
	for c in cpu:
		var g := LinksLaunch.GolferRatings.even(c[0])
		g.max_power = c[1]
		g.steady = c[2]
		if c[3]:
			g.tee = 85
		var w := LinksLaunch.ComputerSwing.new()
		w.power = c[7]
		LinksLaunch.computer_miss(w, g, c[4], c[3], c[5], c[6], c[8], LinksLaunch.Rand.new(c[9]))
		var got := [w.power, w.face_deg, w.path_deg]
		for i in got.size():
			_check_near(got[i], c[10 + i], 1e-4, "computer miss case %d value %d" % [cpu.find(c), i])
	# Computer putts, as test_links_computer_putt: long, short, steady, feet,
	# lie, seed, power, then power and path (radians).
	var cputts := [
		[80, 90, false, 20.0, LinksGround.GREEN, 12345, 8.0, 7.75, 0.266666681],
		[95, 95, false, 40.0, LinksGround.FAIRWAY, 777, 15.0, 15.0375004, 0.0],
		[60, 85, false, 5.0, LinksGround.GREEN, 99, 3.0, 3.03686643, -0.0166666675],
		[40, 70, true, 10.0, LinksGround.ROUGH, 2003, 6.0, 5.66666651, 0.76666671],
		[85, 100, false, 4.5, LinksGround.GREEN, 42, 2.5, 2.5, 0.0],
		[70, 60, false, 2.6, LinksGround.GREEN, 5, 1.5, 1.5625, -0.0250000022],
	]
	for c in cputts:
		var cg := LinksLaunch.GolferRatings.new()
		cg.long_putts = c[0]
		cg.short_putts = c[1]
		cg.steady = c[2]
		var cw := LinksLaunch.ComputerSwing.new()
		cw.power = c[6]
		LinksLaunch.computer_putt_miss(cw, cg, c[4], c[3], LinksLaunch.Rand.new(c[5]))
		_check_near(cw.power, c[7], 1e-4, "computer putt %d power" % cputts.find(c))
		_check_near(deg_to_rad(cw.path_deg), c[8], 1e-5, "computer putt %d path" % cputts.find(c))
	# The mouse swing, as test_links_mouse_swing: skill, shot, club, screen
	# width, seed, frames back, pixels back and up and across a frame, then
	# speed, drift, drift two frames before, down, backswing, power, face,
	# path, loft, quality.
	var strokes := [
		[3, LinksMouse.Shot.FULL, 0, 1920, 11, 20, 12, 90, 0, -4.772966, 0.0, 0.0, 90, 0.297828, 31.626182, 0.0, 0.0, 0.157841, 0],
		[1, LinksMouse.Shot.FULL, 9, 1100, 5, 15, 10, 70, 3, -3.412456, -0.45, -0.27, 70, 0.152596, 11.886348, 0.004837,
				-0.117355, 0.071311, 0],
		[2, LinksMouse.Shot.PUTT, 19, 1920, 7, 12, 6, 40, -2, -0.592555, 0.24, 0.0, 40, 0.034813, 1.0, -0.360105,
				0.398950, 0.033288, 0],
		[0, LinksMouse.Shot.CHIP, 16, 800, 3, 10, 8, 50, 1, -0.884124, -0.04, 0.0, 50, 0.064996, 1.522239, 0.000077,
				-0.021463, 0.064996, 0],
		[3, LinksMouse.Shot.FULL, 4, 1920, 9, 30, 15, 110, -6, -8.128368, 1.8, 1.2, 127, 0.626433, 77.270356, -1.1742,
				-0.825252, 0.517093, 1],
		[2, LinksMouse.Shot.FULL, 12, 1920, 21, 25, 14, 100, 12, -7.405264, -2.16, -1.44, 127, 0.428111, 46.535126,
				0.244594, -0.477122, 0.355657, 0],
	]
	for c in strokes:
		var i := strokes.find(c)
		var mc := LinksMouse.MouseClub.new(c[0], c[1], c[2], LinksMouse.meter_for(c[3]))
		var mr := LinksLaunch.Rand.new(c[4])
		for k in c[5]:
			mc.step(0, c[6], mr)
		for k in 40:
			if mc.done():
				break
			mc.step(c[8], -c[7], mr)
		_check(mc.phase == LinksMouse.Phase.IMPACT, "mouse swing %d strikes" % i)
		var st := mc.stroke
		_check_near(st.speed, c[9], 1e-5, "mouse swing %d speed" % i)
		_check_near(st.drift, c[10], 1e-5, "mouse swing %d drift" % i)
		_check_near(st.drift_before, c[11], 1e-5, "mouse swing %d drift before" % i)
		_check(st.down == c[12], "mouse swing %d down" % i)
		_check_near(st.backswing, c[13], 1e-5, "mouse swing %d backswing" % i)
		var mw := LinksMouse.swing(st, mr)
		_check_near(mw.power, c[14], 1e-5, "mouse swing %d power" % i)
		_check_near(mw.face_deg, c[15], 1e-5, "mouse swing %d face" % i)
		_check_near(mw.path_deg, c[16], 1e-5, "mouse swing %d path" % i)
		_check_near(mw.loft, c[17], 1e-5, "mouse swing %d loft" % i)
		_check(not mw.whiff and mw.quality == c[18], "mouse swing %d quality" % i)
	var wild := LinksMouse.Stroke.new()
	wild.drift = -19.0
	wild.down = 80
	wild.speed = 8.0
	var miss := LinksMouse.swing(wild, LinksLaunch.Rand.new(1))
	_check(miss.whiff and miss.power == 0.0, "mouse swing misses past 18")
	_check(LinksMouse.meter_for(800).height == 278 and LinksMouse.meter_for(1024).ball_line == 96, "mouse meter sizes")
	var iron := LinksMouse.Stroke.new()
	iron.club = 13
	iron.speed = -6.0
	iron.down = 90
	iron.backswing = 0.8
	iron.drift = -12.0
	iron.drift_before = -12.0
	var hooked := LinksMouse.swing(iron, LinksLaunch.Rand.new(5))
	_check_near(hooked.power, 44.295517, 1e-5, "iron drift power")
	_check_near(hooked.face_deg, 35.1, 1e-5, "iron drift turns the face")
	var still := LinksMouse.Stroke.new()
	still.speed = -6.0
	still.down = 90
	still.backswing = 0.8
	var help := LinksMouse.Help.new()
	help.enabled = true
	help.strokes = 3
	help.still_strokes = 3
	var nudged := LinksMouse.swing(still, LinksLaunch.Rand.new(42), help)
	_check_near(nudged.help_deg, 3.9, 1e-6, "swing help nudge")
	_check_near(nudged.path_deg, 2.600013, 1e-5, "swing help path")
	_check_near(nudged.power, 65.042229, 1e-5, "swing help power")
	_check(help.strokes == 4 and help.still_strokes == 4, "swing help counts")
	# The control: frames of movement shared out; pushing first does nothing.
	var ctl := MouseSwingControl.new()
	var got: Array = []
	ctl.stroke_finished.connect(func(m: LinksMouse.Stroke) -> void: got.append(m))
	ctl.begin(0, 3)
	ctl.motion(Vector2(0, -300))
	ctl.advance(0.1)
	_check(ctl.is_swinging() and ctl.club.club_height() == 119.0, "mouse swing waits for the backswing")
	for k in 40:
		ctl.motion(Vector2(0, 14))
		ctl.advance(1.0 / 60.0)
	for k in 30:
		if not ctl.is_swinging():
			break
		ctl.motion(Vector2(0, -100))
		ctl.advance(1.0 / 60.0)
	_check(got.size() == 1, "mouse stroke finished")
	if got.size() == 1:
		var fin: LinksMouse.Stroke = got[0]
		_check(fin.backswing > 0.3 and absf(fin.speed) > 4.0, "mouse stroke backswing and speed")
	ctl.free()
	# Putts, as test_links_putt: skill, contact, then the face error.
	var putts := [[0, 1, 0.0], [1, 1, -0.0111701], [2, 1, -0.017637], [2, -2, 0.0440925],
			[2, 3, -0.070548], [3, 1, -0.0251327], [3, -2, 0.0502655], [3, 3, -0.0753982]]
	for c in putts:
		var ps := LinksLaunch.Strike.new()
		ps.club = LinksLaunch.PUTTER
		ps.power = 10.0
		var pw := LinksLaunch.SwingInput.new()
		pw.skill = c[0]
		pw.contact = c[1]
		LinksLaunch.apply_swing(ps, pw, LinksGround.surface_for_class(LinksGround.GREEN), LinksLaunch.Rand.new(777))
		_check_near(ps.face_error, c[2], 1e-6, "putt miss skill %d contact %d" % [c[0], c[1]])
		_check_near(ps.power, 10.0, 1e-9, "putt keeps its power")
	var pt := LinksLaunch.Strike.new()
	pt.club = LinksLaunch.PUTTER
	pt.face_error = 0.02
	pt.path_error = -0.01
	pt.power = 6.0
	pt.aim = 0.3
	var pl := LinksLaunch.putt(pt)
	var pn := Vector3(0.1, -0.2, 0.97).normalized()
	var pv := LinksLaunch.putt_slope(pl[0], pn)
	var pspin := LinksLaunch.putt_slope(pl[1], pn)
	for i in 3:
		_check_near(pv[i], [-3.584047, 13.229612, -3.111701][i], 1e-5, "putt velocity %d" % i)
		_check_near(pspin[i], [30.563985, 9.249282, 1.233750][i], 1e-5, "putt spin %d" % i)


func _test_links_launch_matches_olcore() -> void:
	# The made-up club table of test_links_launch in libs/olcore/tests.
	var exe := PackedByteArray()
	exe.resize(36)
	exe.fill(0x11)
	var rows: Array[Callable] = [
		func(i: int) -> float: return 1.5 + 0.2 * i,
		func(i: int) -> float: return 2.0 + 0.01 * i,
		func(i: int) -> float: return 10.0 + 2.0 * i if i < 7 else 14.0 + 4.0 * (i - 7),
		func(i: int) -> float: return 0.05 + 0.01 * i,
		func(i: int) -> float: return 10.0 + 0.5 * i,
	]
	for row in rows:
		for i in 20:
			var at := exe.size()
			exe.resize(at + 4)
			exe.encode_float(at, row.call(i) if i < 19 else 0.0)
	var t := LinksLaunch.from_exe(exe)
	_check(t != null, "club table found")
	var empty := PackedByteArray()
	empty.resize(600)
	_check(LinksLaunch.from_exe(empty) == null, "no club table in zeros")
	if t == null:
		return
	var s := LinksLaunch.Strike.new()
	_check_launch(t, s, [0, 195.679363, 24.503551, 73.860581, 0, 0], "square driver")
	s = LinksLaunch.Strike.new()
	s.club = 12
	s.aim = 0.4
	s.power = 85
	s.face_error = 0.03
	s.path_error = -0.02
	s.setup.ball_position = 6
	s.setup.face = 33
	s.setup.stance = 27
	_check_launch(t, s, [-60.178063, 130.934603, 58.414966, 135.705451, 62.62540, -0.570758], "set-up iron")
	s = LinksLaunch.Strike.new()
	s.club = 5
	s.aim = -1.2
	s.power = 70
	s.face_error = -0.05
	s.path_error = 0.04
	s.spin_scale = 0.9
	s.speed_scale = 1.05
	s.loft_scale = 1.1
	s.setup.face = 26
	s.setup.stance = 32
	s.ground_normal = Vector3(0.2, -0.1, sqrt(1 - 0.05))
	_check_launch(t, s, [130.663751, 47.660517, 18.457195, 27.686730, -73.138883, -7.141661], "on a slope")
	s = LinksLaunch.Strike.new()
	s.club = 18
	s.aim = 2.5
	s.power = 60
	s.setup.ball_position = 1
	s.ground_normal = Vector3(-0.3, 0.25, sqrt(1 - 0.09 - 0.0625))
	_check_launch(t, s, [-24.752554, -31.449690, 48.410392, -62.535463, 46.668793, -1.656532], "steep slope")
	var b := t.launch_state(LinksLaunch.Strike.new())
	_check_near(b.velocity.z, 195.679363 * 0.3048, 1e-3, "SI speed")
	_check_near(b.spin.x, -73.860581 * TAU, 1e-2, "SI backspin")


func _check_launch(t: LinksLaunch, s: LinksLaunch.Strike, want: Array, what: String) -> void:
	var l := t.launch(s)
	var got := [l[0].x, l[0].y, l[0].z, l[1].x, l[1].y, l[1].z]
	for i in 6:
		_check_near(got[i], want[i], 2e-3, "%s [%d]" % [what, i])


func _test_links_ground_matches_olcore() -> void:
	# The game's green options, as test_links_green.
	var greens := [
		[1, 1, 0.10538], [1, 2, 0.09], [1, 0, 0.12076], [2, 2, 0.07462], [0, 0, 0.13614], [2, 0, 0.10538],
	]
	for c in greens:
		_check_near(LinksGround.green_for(c[0], c[1]).roll_resistance, c[2], 1e-6, "green %s" % [c])
	_check_near(LinksGround.green_for(2, 1).spin_grip, 1.3, 1e-6, "firm greens grip")
	_check_near(LinksGround.green_for(0, 1).restitution, 0.21, 1e-6, "soft greens bounce less")
	var rng := LinksGround.Rng.new()
	_check(rng.next_u32() == 0x79a8b120, "first random number")
	_check(rng.state == 0x65b8545c, "random state")
	_check(rng.next_u32() == 0xe8a8769a, "second random number")
	_check(LinksGround.Rng.seed_for(12.7, -3.2) == 0xffffffdc, "seed")
	_check(LinksGround.Rng.seed_for(0.5, 100) == 0x12345678, "zero seed")

	var b := _links_ball(Vector3(0, 0, 0.07), Vector3(0, 40, -40), Vector3(100, 0, 0), LinksGround.Mode.FLIGHT)
	LinksGround.impact(b, Vector3(0, 0, 1), LinksGround.surface_for_class(LinksGround.FAIRWAY))
	_check_near(b.velocity.y, 16.3559, 2e-3, "fairway bounce along")
	_check_near(b.velocity.z, 10.6632, 2e-3, "fairway bounce up")
	_check_near(b.spin.x, 62.2534, 2e-3, "fairway bounce spin")
	b = _links_ball(Vector3(0, 0, 0.07), Vector3(0, 30, -45), Vector3(150, 0, 0), LinksGround.Mode.FLIGHT)
	LinksGround.impact(b, Vector3(0, 0, 1), LinksGround.surface_for_class(LinksGround.GREEN))
	_check_near(b.velocity.y, 9.5844, 2e-3, "green bounce along")
	_check_near(b.spin.x, 119.3187, 2e-3, "green bounce spin")
	b = _links_ball(Vector3(12.3, 40.7, 0.07), Vector3(5, 40, -30), Vector3(60, 0, 0), LinksGround.Mode.FLIGHT)
	LinksGround.impact(b, Vector3(0, 0, 1), LinksGround.surface_for_class(LinksGround.ROUGH))
	_check_near(b.velocity.x, 1.3239, 2e-3, "rough bounce turns")
	_check_near(b.spin.y, -2.7779, 2e-3, "rough bounce spin")
	_check_near(LinksGround.contact_time(Vector3(0, 2, -3), Vector3(0, 1.5, -3.5), 0.7), 0.72827, 1e-4, "contact time")

	# Float vectors here, so allow a step either way.
	b = _links_ball(Vector3(0, 0, 0.07), Vector3(0, 45, 0), Vector3(-102.3, 0, 0), LinksGround.Mode.ROLL)
	_check(absi(_run_links_ball(b, TestLinksGround.new(LinksGround.FAIRWAY), rng) - 382) <= 1, "fast roll stops")
	_check_near(b.position.y, 119.867, 0.02, "fast roll distance")
	b = _links_ball(Vector3(0, 0, 0.07), Vector3(2, 25, 0), Vector3(30, 0, 10), LinksGround.Mode.SKID)
	_check(absi(_run_links_ball(b, TestLinksGround.new(LinksGround.GREEN, 0.03, -0.02), rng) - 334) <= 1, "sloping green stops")
	_check_near(b.position.y, 47.457, 0.02, "sloping green distance")
	b = _links_ball(Vector3(0, 0, 0.07), Vector3(0, 15, 0), Vector3(-34.1, 0, 0), LinksGround.Mode.ROLL)
	_check(absi(_run_links_ball(b, TestLinksGround.new(LinksGround.FAIRWAY, 0.0, 0.0, true), rng) - 155) <= 1, "off the drop")
	_check_near(b.position.y, 19.705, 0.02, "off the drop distance")
	b = _links_ball(Vector3(0, 0, 0.3), Vector3(0, 40, -40), Vector3(100, 0, 0), LinksGround.Mode.FLIGHT)
	_check(absi(_run_links_ball(b, TestLinksGround.new(LinksGround.FAIRWAY), rng) - 114) <= 1, "landing stops")
	_check_near(b.position.y, 18.366, 0.02, "landing distance")
	b = _links_ball(Vector3(0, 0, 0.07), Vector3(0, 20, 0), Vector3(-45.47, 0, 0), LinksGround.Mode.ROLL)
	_check(absi(_run_links_ball(b, TestLinksGround.new(LinksGround.ROUGH), rng) - 138) <= 1, "rough hops stop")
	# Each hop flies on from a slightly different float, so the spread grows.
	_check_near(b.position.x, -2.594, 0.3, "rough hops across")
	_check_near(b.position.y, 19.371, 0.5, "rough hops distance")
	var rocks := LinksGround.Rng.new(0x65b8545c)
	b = _links_ball(Vector3(0, 0, 0.07), Vector3(0, 14, 0), Vector3(-31.8, 0, 0), LinksGround.Mode.ROLL)
	_check(absi(_run_links_ball(b, TestLinksGround.new(LinksGround.ROCKS), rocks) - 74) <= 1, "rocks stop")
	_check_near(b.position.y, 2.761, 0.02, "rocks distance")

	var aero := LinksAero.from_exe(_synthetic_aero_exe())
	var putt := BallPhysics.simulate_shot(BallState.new(Vector3.ZERO, Vector3(0, 0, 3.55)), FlatTerrain.new(Surface.Type.GREEN), true, Vector3(0, 0, 3), Vector3.ZERO, aero)
	_check(putt.outcome == ShotResult.Outcome.HOLED, "links putt drops")
	# Links 2003's own putt (power 10) starts on the ground with backspin as
	# fast as rolling: it skids, then rolls about 28 ft on a flat green.
	var v_fps := 10.0 * LinksLaunch.PUTT_SPEED
	var lp := BallState.new(Vector3.ZERO, Vector3(0, 0, v_fps / LinksLaunch.FEET_PER_METRE), Vector3(-v_fps * 2.273642507507853 * TAU, 0, 0))
	lp.on_ground = true
	var lr := BallPhysics.simulate_shot(lp, FlatTerrain.new(Surface.Type.GREEN), false, Vector3.ZERO, Vector3.ZERO, aero)
	_check(lr.outcome == ShotResult.Outcome.REST and lr.bounces == 0, "links putt rolls without bouncing")
	_check_near(lr.total_m, 27.84 / LinksLaunch.FEET_PER_METRE, 0.03, "links putt length")
	var pw := BallPhysics.simulate_shot(BallPhysics.make_launch(40.0, 25.0, 0.0, 8000.0, 0.0), FlatTerrain.new(Surface.Type.FAIRWAY), false, Vector3.ZERO, Vector3.ZERO, aero)
	_check(pw.outcome == ShotResult.Outcome.REST and pw.bounces >= 1 and pw.total_m > pw.carry_m, "links wedge lands and rolls")


func _test_links_flight_matches_olcore() -> void:
	var aero := LinksAero.from_exe(_synthetic_aero_exe())
	_check(aero != null, "finds the coefficient tables")
	if aero == null:
		return
	_check_near(LinksAero.coefficient(aero.drag, 45, 15), 0.2165, 1e-6, "drag lookup")
	_check_near(LinksAero.coefficient(aero.lift, 45, 15), 0.015, 1e-6, "lift lookup")
	_check_near(LinksAero.coefficient(aero.drag, -5, 500), 0.213, 1e-6, "clamped lookup")
	var zeros := PackedByteArray()
	zeros.resize(400)
	_check(LinksAero.from_exe(zeros) == null, "no tables in zeros")
	var still := aero.step_flight(BallState.new(Vector3(0, 10, 0), Vector3.ZERO, Vector3.ZERO), 0.5, Vector3.ZERO)
	_check_near(still.velocity.y, -32.152 * 0.3048 * 0.5, 1e-6, "gravity")
	var fairway := FlatTerrain.new(Surface.Type.FAIRWAY)
	var launch := Swing.launch_from_swing(_club("7i"), 1.0, 0.0, 0.0, Surface.Type.FAIRWAY)
	var calm := BallPhysics.simulate_shot(launch, fairway, false, Vector3.ZERO, Vector3.ZERO, aero)
	var head := BallPhysics.simulate_shot(launch, fairway, false, Vector3.ZERO, Vector3(0, 0, -8), aero)
	print("  links 7i: carry %.2f m, apex %.2f m, headwind carry %.2f m" % [calm.carry_m, calm.apex_m, head.carry_m])
	_check_near(calm.carry_m, 151.23, 1.0, "links carry")
	_check_near(calm.apex_m, 15.57, 0.3, "links apex")
	_check_near(head.carry_m, 146.87, 1.0, "links headwind carry")


func _test_wind_conditions() -> void:
	var off := Wind.new(Wind.Level.OFF, 7)
	_check(off.velocity() == Vector3.ZERO and off.describe(0.0) == "calm", "no wind when off")
	var a := Wind.new(Wind.Level.STRONG, 7)
	var b := Wind.new(Wind.Level.STRONG, 7)
	_check(a.velocity() == b.velocity(), "same seed, same wind")
	for i in 20:
		a.start_hole()
		a.next_shot()
		var mph := a.speed_mph()
		_check(mph >= 25.0 * Wind.MIN_FRACTION * 0.85 - 1e-6 and mph <= 25.0 * 1.15 + 1e-6, "strong wind in range: %.1f mph" % mph)
		_check_near(a.velocity().length(), a.speed_mps, 1e-5, "velocity matches speed")
	var light := a.speed_mph()
	a.set_level(Wind.Level.LIGHT)
	_check_near(a.speed_mph(), light * 8.0 / 25.0, 1e-4, "level change rescales the wind")
	a.towards_deg = 0.0
	_check(a.describe(0.0).ends_with("helping"), "tailwind described as helping")
	_check(a.describe(180.0).ends_with("against"), "headwind described as against")
	_check(a.describe(-90.0).ends_with("right to left"), "blowing to the left of the aim")
	_check(a.describe(90.0).ends_with("left to right"), "blowing to the right of the aim")


func _test_object_library_chain() -> void:
	var chain := ObjectLibraryChain.new(PlaceholderObjectLibrary.new(), PlaceholderObjectLibrary.new(), {"alias": "tree_pine"})
	var aliased := chain.instantiate("alias")
	_check(aliased != null and aliased.name == "tree_pine", "alias reaches the primary")
	var direct := chain.instantiate("tree_broadleaf")
	_check(direct != null, "plain id")
	_check(chain.instantiate("no_such_object") == null, "unknown id gives null")
	for n in [aliased, direct]:
		if n:
			n.free()


func _test_free_assets() -> void:
	_check(Materials.terrain_weights(Surface.Type.SAND) == Vector2(0, 1), "sand uses the sand texture")
	_check(Materials.terrain_weights(Surface.Type.DEEP_ROUGH) == Vector2(1, 0), "deep rough uses the rough texture")
	_check(Materials.terrain_weights(Surface.Type.GREEN) == Vector2.ZERO, "greens use the grass texture")
	var textured: bool = Materials.terrain().get_shader_parameter("textured") == true
	_check(textured == FreeAssets.has_grounds(), "terrain textured exactly when the free textures are there")
	print("free assets: ground textures %s, sky %s" % [FreeAssets.has_grounds(), FreeAssets.sky() != null])


func _test_web_game_files() -> void:
	var files := {
		"OBJECT.LIB": 143877, "PREDEF_1.SSF": 741000, "LinksMMIII.exe": 5000000, "StdTerrain.lib": 26651491,
		"TOURNA_1.SSF": 83703038, "Courses/Cabo.crz": 103656595, "Sounds/Ambient/Birds.wav": 10000,
		"POLYANI/CLUBS.L3": 583012, "POLYANI/ERIC.L3": 10959576, "POLYANI/ANNIKA_1.L3": 8994096,
		"Object/Tall Trees/Tall Trees100.btx": 50000,
	}
	var startup := WebGameFiles.startup_files(files, "")
	startup.sort()
	_check(", ".join(startup) == "LinksMMIII.exe, OBJECT.LIB, POLYANI/ANNIKA_1.L3, POLYANI/CLUBS.L3, PREDEF_1.SSF, StdTerrain.lib",
		"startup set: catalog, sounds, course key, ground textures, first golfer and clubs; got %s" % [startup])
	_check(WebGameFiles.startup_files(files, "eric.l3").has("POLYANI/ERIC.L3"), "the chosen golfer is copied")
	_check(not startup.has("TOURNA_1.SSF"), "no disc sounds by default")
	files["SOUNDS.LS"] = 9000000
	files["POLYANI/MALE1_1.SSF"] = 4000000
	files["POLYANI/ERIC_1.SSF"] = 4000000
	var full := WebGameFiles.startup_files(files, "eric.l3", true)
	_check(full.has("TOURNA_1.SSF") and full.has("SOUNDS.LS"), "disc sounds: crowd and menu sounds copied")
	_check(full.has("POLYANI/ERIC_1.SSF") and full.has("POLYANI/MALE1_1.SSF"), "disc sounds: the golfer's and the default voice; got %s" % [full])
	_check(GraphicsSettings.disc_sounds(), "desktop always uses the disc sounds")
	_check(not WebGameFiles.is_supported(), "not the web build")
	_check(FileAccess.file_exists(WebGameFiles.SCRIPT_PATH), "browser bridge script is in the project")


func _test_full_round() -> void:
	var game := _game
	_check(game.is_node_ready(), "game scene is ready")
	if not game.is_node_ready():
		return
	var steps := 0
	while game.state != GolfRound.State.ROUND_DONE and steps < 600:
		game.auto_play_step()
		steps += 1
	_check(game.state == GolfRound.State.ROUND_DONE, "round finishes")
	var line := "  card:"
	for i in game.card.strokes.size():
		var s := game.card.strokes[i]
		line += " %d" % s
		_check(s >= 1 and s <= GolfRound.MAX_STROKES, "hole %d strokes %d" % [i + 1, s])
	print(line + "  total %d (%s)" % [game.card.total_strokes(), Scorecard.format_to_par(game.card.to_par())])
	# Without game files the round plays the free recordings.
	_check(game.sounds is FreeSoundBank, "free sound bank without game files")
	_check(game.free_ambience != null and game.free_ambience.get_child_count() == 7, "free ambience beds, road, mower, insects and birdcalls")
	var before := game.sounds.get_child_count()
	game.sounds.play_detail(&"hit", {"club": _club("Dr"), "lie": Surface.Type.ROUGH, "power": 1.0})
	game.sounds.play_detail(&"land", {"surface": Surface.Type.SAND, "speed": 15.0})
	_check(game.sounds.get_child_count() == before + 3, "driver from the rough plays strike and grass, sand landing plays")
	# Off the fairway the strike plays alone (no rough swish), and each
	# landing surface plays its own recording: the fairway's firm thump is
	# not the rough's grass.
	before = game.sounds.get_child_count()
	game.sounds.play_detail(&"hit", {"club": _club("7i"), "lie": Surface.Type.FAIRWAY, "power": 1.0})
	_check(game.sounds.get_child_count() == before + 1, "an iron off the fairway plays only the strike")
	var landed := {}
	for s: int in [Surface.Type.FAIRWAY, Surface.Type.TEE, Surface.Type.ROUGH, Surface.Type.DEEP_ROUGH, Surface.Type.GREEN]:
		game.sounds.play_detail(&"land", {"surface": s, "speed": 25.0})
		var p := game.sounds.get_child(game.sounds.get_child_count() - 1) as AudioStreamPlayer
		landed[s] = p.stream.resource_path.get_file().rsplit("_", true, 1)[0] if p != null and p.stream != null else ""
	_check(landed[Surface.Type.FAIRWAY] == "land_fairway" and landed[Surface.Type.TEE] == "land_fairway", "fairway and tee land with a thump: %s" % landed)
	_check(landed[Surface.Type.ROUGH] == "land_grass" and landed[Surface.Type.DEEP_ROUGH] == "land_grass", "rough lands in the grass: %s" % landed)
	_check(landed[Surface.Type.GREEN] == "land_green", "the green has its own landing: %s" % landed)
	var fairway_takes: Array = (game.sounds as FreeSoundBank).takes("land_fairway")
	_check(fairway_takes.size() >= 3, "three fairway landing takes")


## The full round was recorded and plays again to the same card; a changed
## shot, card or seed is caught.
func _test_round_replay() -> void:
	var game := _game
	if not game.is_node_ready() or game.record == null:
		_check(false, "the full round has a record")
		return
	var rec := game.record
	_check(rec.finished and rec.round_seed == 20031 and rec.shots.size() >= 9, "record of the full round: %d shots" % rec.shots.size())
	_check(rec.cards.size() == 1 and str(rec.cards[0]) == str(game.card.strokes), "record keeps the card")
	var ok := RoundReplay.verify(rec, game.shot_model, game.clubs, game.holes)
	_check(ok.ok and ok.cards_checked and ok.checked == rec.shots.size(), "the round replays: %s" % [ok.errors])
	var files := DirAccess.get_files_at(ProjectSettings.globalize_path(RoundRecord.folder))
	_check(files.size() >= 1, "the round is saved in the replays folder")
	var path := RoundRecord.folder + "/" + files[files.size() - 1]
	var loaded := RoundRecord.load_file(path)
	_check(loaded != null and loaded.shots.size() == rec.shots.size(), "the saved round loads")
	if loaded != null:
		var again := RoundReplay.verify(loaded, game.shot_model, game.clubs, game.holes)
		_check(again.ok, "the saved round replays: %s" % [again.errors])
	print("  %d shots, %d bytes as JSON" % [rec.shots.size(), rec.to_json().length()])
	# A longer drive than the swing gave.
	var tampered := RoundRecord.from_json(rec.to_json())
	tampered.shots[0].power = minf(tampered.shots[0].power + 0.15, 1.0) if tampered.shots[0].power < 0.9 else tampered.shots[0].power - 0.15
	_check(not RoundReplay.verify(tampered, game.shot_model, game.clubs, game.holes).ok, "a changed swing is caught")
	# A better score than the shots make.
	tampered = RoundRecord.from_json(rec.to_json())
	tampered.cards[0][0] = int(tampered.cards[0][0]) - 1
	_check(not RoundReplay.verify(tampered, game.shot_model, game.clubs, game.holes).ok, "a changed card is caught")
	# Kinder wind from another seed.
	if rec.wind_level != Wind.Level.OFF:
		tampered = RoundRecord.from_json(rec.to_json())
		tampered.round_seed = 777
		_check(not RoundReplay.verify(tampered, game.shot_model, game.clubs, game.holes).ok, "a different wind seed is caught")
	# Faster greens than the round was played on.
	tampered = RoundRecord.from_json(rec.to_json())
	_check(tampered.green_firmness == rec.green_firmness and tampered.green_speed == rec.green_speed, "the record keeps the greens")
	tampered.green_speed = LinksGround.GreenSpeed.SLOW if rec.green_speed == LinksGround.GreenSpeed.FAST else LinksGround.GreenSpeed.FAST
	# Only Links 2003's own ground (LinksGround) has the green options.
	if rec.model == "links":
		_check(not RoundReplay.verify(tampered, game.shot_model, game.clubs, game.holes).ok, "other greens are caught")
	tampered = RoundRecord.from_json(rec.to_json())
	tampered.resumed = true
	_check(not RoundReplay.verify(tampered, game.shot_model, game.clubs, game.holes).ok, "a resumed round can't be checked")
	_check(RoundRecord.shot_seed(5, 3, 1) == RoundRecord.shot_seed(5, 3, 1), "shot seeds repeat")
	_check(RoundRecord.shot_seed(5, 3, 1) != RoundRecord.shot_seed(5, 3, 2) and RoundRecord.shot_seed(5, 3, 1) != RoundRecord.shot_seed(5, 4, 1), "shot seeds differ by shot and source")
	for f in files:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RoundRecord.folder + "/" + f))
	_test_result_codes(game, rec)


## A result code carries the round to a friend, whose game checks it and plays
## the same course and wind.
func _test_result_codes(game: GolfRound, rec: RoundRecord) -> void:
	var code := rec.to_code()
	print("  result code: %d characters" % code.length())
	_check(code.begins_with(RoundRecord.CODE_PREFIX) and code.length() < 12000, "a result code is short enough to paste")
	var back := RoundRecord.from_code(" " + code.substr(0, 40) + "\n" + code.substr(40) + " ")
	_check(back != null and back.shots.size() == rec.shots.size() and back.round_seed == rec.round_seed, "the code survives spaces and line breaks")
	_check(RoundRecord.from_code("hello") == null and RoundRecord.from_code(RoundRecord.CODE_PREFIX + "!!!") == null, "junk isn't a code")
	_check(rec.summary().begins_with("Player 1 "), "summary names the player: %s" % rec.summary())
	if back != null:
		var answer := RoundReplay.check(back, game.course_path)
		_check(answer.ok and answer.course_ok, "a friend's game checks the code: %s" % [answer.errors])
	# The setup page reads the code and plays against it.
	var panel := RoundSetupPanel.new()
	root.add_child(panel)
	panel.open(PackedStringArray([PlaceholderCourseLoader.NAME + " (built in)"]), 0, RoundSetup.new())
	var tees: OptionButton = panel._tees
	var was := tees.selected
	RoundSetupPanel.step_picker(tees, 1)
	_check(tees.selected == wrapi(was + 1, 0, tees.item_count), "the tee picker steps on")
	RoundSetupPanel.step_picker(tees, -1)
	_check(tees.selected == was, "and back")
	panel._code.text = code
	panel._open_code()
	_check(panel.current_setup().challenge != null, "the setup page takes the code")
	_check(panel._challenge_info.text.contains("Checked"), "the setup page checks it: %s" % panel._challenge_info.text)
	panel._code.text = "not a code"
	panel._open_code()
	_check(panel.current_setup().challenge == null and panel._challenge_info.visible, "the setup page refuses junk")
	panel.queue_free()
	# Playing against it: their seed and wind level, whatever the settings say.
	var versus := RoundRecord.from_json(rec.to_json())
	versus.round_seed = 4243
	versus.wind_level = Wind.Level.STRONG
	var setup := RoundSetup.single("")
	setup.challenge = versus
	GolfRound.setup = setup
	game.start_round()
	_check(game.round_seed == 4243 and game.wind.level == Wind.Level.STRONG and game.record.wind_level == Wind.Level.STRONG,
		"a challenge round plays the friend's seed and wind")
	GolfRound.setup = null


## Two games in one online room play the same round in step: each plays its
## own player's shots and replays the other's, and they agree on every shot,
## drop and card. A computer golfer belongs to the host.
func _test_online_round() -> void:
	var setup := RoundSetup.single("")
	setup.names.assign(["Ann", "Bo", "Club pro"])
	setup.computer.assign([RoundSetup.HUMAN, RoundSetup.HUMAN, 1])
	setup.teams.assign([0, 1, 0])
	setup.holes = RoundSetup.Holes.FRONT_NINE
	setup.round_seed = 4321
	setup.wind_level = Wind.Level.STRONG
	var owners: Array[int] = [0, 1, 0]
	var msg := OnlineRound.setup_message(setup, 4321, Wind.Level.STRONG, owners, "")
	var copy := OnlineRound.setup_from(JSON.parse_string(JSON.stringify(msg)))
	_check(copy != null and copy.names == setup.names and copy.computer == setup.computer and copy.round_seed == 4321 and copy.wind_level == Wind.Level.STRONG,
		"the setup message carries the round")
	_check(OnlineRound.owners_from(msg) == owners, "and who plays each seat")
	setup.pins = 1
	var pins_copy := OnlineRound.setup_from(JSON.parse_string(JSON.stringify(OnlineRound.setup_message(setup, 4321, Wind.Level.STRONG, owners, ""))))
	_check(pins_copy != null and pins_copy.pins == 1, "the setup message carries the hole positions")
	setup.pins = 0
	var links := LoopbackLink.room(2)
	var scene: PackedScene = load("res://scenes/main.tscn")
	var games: Array[GolfRound] = []
	for seat in 2:
		GolfRound.setup = OnlineRound.setup_from(JSON.parse_string(JSON.stringify(msg)))
		var g := scene.instantiate() as GolfRound
		g.online = OnlineRound.new(links[seat], seat, owners)
		root.add_child(g)
		games.append(g)
	GolfRound.setup = null
	var a := games[0]
	var b := games[1]
	_check(a.round_seed == 4321 and b.round_seed == 4321 and b.wind.level == Wind.Level.STRONG, "both games play the host's seed and wind")
	var own_pickup := a.graphics.pickup
	a.graphics.pickup = 1
	_check(not a._house_rules() and a._pickup_at() == GolfRound.MAX_STROKES, "online: no own pick-up, gimmes or mulligans")
	a.graphics.pickup = own_pickup
	var dropped := false
	var steps := 0
	while not (a.state == GolfRound.State.ROUND_DONE and b.state == GolfRound.State.ROUND_DONE) and steps < 6000:
		# Bo takes an unplayable lie once, on his own machine.
		if not dropped and b.state == GolfRound.State.AIM and b.shooter == 1 and b.lie != Surface.Type.TEE and b.lie != Surface.Type.GREEN:
			b._start_drop(DropRules.Reason.UNPLAYABLE)
			b._move_drop(1.0, 0.0)
			dropped = true
		a.auto_play_step()
		b.auto_play_step()
		steps += 1
	_check(a.state == GolfRound.State.ROUND_DONE and b.state == GolfRound.State.ROUND_DONE, "both games finish the round (%d steps, states %d %d)" % [steps, a.state, b.state])
	_check(dropped and a.record.drops.size() == b.record.drops.size() and b.record.drops.size() >= 1, "Bo's drop reached the host: %d %d" % [a.record.drops.size(), b.record.drops.size()])
	_check(a.record.shots.size() == b.record.shots.size() and a.record.shots.size() > 20, "the same shots: %d and %d" % [a.record.shots.size(), b.record.shots.size()])
	var same := true
	for i in mini(a.record.shots.size(), b.record.shots.size()):
		var x := a.record.shots[i]
		var y := b.record.shots[i]
		same = same and x.player == y.player and x.rest.distance_to(y.rest) < 1e-3 and x.wind.distance_to(y.wind) < 1e-4
	_check(same, "every shot stops in the same place on both machines")
	_check(a.online.mismatches == 0 and b.online.mismatches == 0, "no shot disagreed")
	for i in 3:
		_check(str(a.scoring.cards[i].strokes) == str(b.scoring.cards[i].strokes), "%s's card agrees: %s" % [setup.names[i], a.scoring.cards[i].strokes])
	var computer_shots := 0
	for r in b.record.shots:
		computer_shots += 1 if r.player == 2 else 0
	_check(computer_shots > 0, "the host's computer golfer played on the guest's machine too")
	print("  online: %d shots, %d events, cards %s / %s / %s" % [a.record.shots.size(), a.online.seq,
		a.scoring.cards[0].strokes, a.scoring.cards[1].strokes, a.scoring.cards[2].strokes])
	for g in games:
		g.queue_free()
	_test_online_lobby()


## The lobby: the host picks the course and starts; the guest's game gets the
## same setup, seed and seats, and refuses a course it doesn't have.
func _test_online_lobby() -> void:
	var links := LoopbackLink.room(2)
	var panels: Array[OnlinePanel] = []
	var started: Array = []
	for seat in 2:
		var p := OnlinePanel.new()
		root.add_child(p)
		p.open(PackedStringArray([PlaceholderCourseLoader.NAME + " (built in)"]), ["Ann", "Bo"][seat])
		p.use_link(links[seat])
		p.handle({"type": "welcome", "you": seat + 1, "seat": seat, "host": 1, "code": "ABCD"})
		p.handle({"type": "members", "host": 1, "members": [{"id": 1, "name": "Ann", "seat": 0}, {"id": 2, "name": "Bo", "seat": 1}]})
		p.start_pressed.connect(func(s: RoundSetup, i: int, r: OnlineRound) -> void: started.append([s, i, r]))
		panels.append(p)
	_check(panels[0]._host_box.visible and not panels[1]._host_box.visible, "only the host picks the course")
	panels[0]._computers.select(1)
	panels[0]._on_start()
	panels[1]._process(0.0)
	_check(started.size() == 2, "both games start")
	if started.size() == 2:
		var host_setup: RoundSetup = started[0][0]
		var guest_setup: RoundSetup = started[1][0]
		var guest: OnlineRound = started[1][2]
		_check(guest_setup.names == host_setup.names and host_setup.names.size() == 3 and guest_setup.computer == host_setup.computer,
			"the guest plays the host's players: %s" % [guest_setup.names])
		_check(guest_setup.round_seed == host_setup.round_seed and guest_setup.round_seed != 0, "and the host's seed")
		_check(guest.my_seat == 1 and str(guest.owners) == "[0, 1, 0]" and started[1][1] == 0, "Bo plays seat 1; the host plays the computer golfer")
	panels[1].use_link(links[1])
	panels[1].handle({"type": "setup", "course_file": "Nowhere.crz", "course_name": "Nowhere", "names": ["Ann", "Bo"],
		"computer": [-1, -1], "teams": [0, 1], "owners": [0, 1], "seed": 5})
	_check(panels[1]._status.text.contains("isn't among your courses"), "a course the guest doesn't have: %s" % panels[1]._status.text)
	for p in panels:
		p.queue_free()


## The free recordings: every event has takes, the ambience loops, and clubs
## and course names map as intended.
func _test_free_sounds() -> void:
	var bank := FreeSoundBank.new()
	for event: StringName in FreeSoundBank.STEMS:
		var takes := bank.takes(FreeSoundBank.STEMS[event])
		_check(not takes.is_empty(), "takes for %s" % event)
		for t: AudioStream in takes:
			_check(t is AudioStreamOggVorbis and t.get_length() > 0.1 and t.get_length() < 12.0,
				"%s take is a short OGG" % event)
	for kind in ["driver", "wood", "iron", "wedge"]:
		_check(not bank.takes("hit_" + kind).is_empty(), "strike for " + kind)
	bank.free()
	var kinds := {"Dr": &"driver", "3W": &"wood", "5W": &"wood", "3H": &"wood", "4i": &"iron", "9i": &"iron",
		"PW": &"wedge", "SW": &"wedge", "LW": &"wedge", "Pt": &"putter"}
	for c in Club.standard_set():
		_check(SoundBank.club_kind(c) == kinds.get(c.short_name, &"iron"), "%s strikes as %s" % [c.short_name, kinds.get(c.short_name, &"iron")])
	for stem: String in FreeAmbience.BEDS.values() + ["amb_breeze", "amb_water"]:
		var s := load("res://assets/sounds/%s.ogg" % stem) as AudioStreamOggVorbis
		_check(s != null and s.get_length() > 20.0, "%s is a long loop" % stem)
	_check(load(MenuSounds.FREE_CLICK) is AudioStream, "free menu click")
	var tick := MenuSounds.tick_stream()
	_check(tick.data.size() == int(44100 * 0.03) * 2, "menu focus tick is 30 ms of 16-bit mono")
	_check(FreeAmbience.setting_for(PlaceholderCourseLoader.NAME) == FreeAmbience.Setting.PARKLAND, "parkland by default")
	_check(FreeAmbience.setting_for("Kiawah Island Ocean Course") == FreeAmbience.Setting.SEASIDE, "seaside")
	_check(FreeAmbience.setting_for("Desert Mountain") == FreeAmbience.Setting.DESERT, "desert before mountain")
	_check(FreeAmbience.setting_for("Pine Valley") == FreeAmbience.Setting.WOODLAND, "woodland")
	for stem: String in ["amb_traffic", "amb_murmur", "amb_mower"]:
		var layer := load("res://assets/sounds/%s.ogg" % stem) as AudioStreamOggVorbis
		_check(layer != null and layer.get_length() > 15.0, "%s is there" % stem)
	var park := FreeAmbience.Setting.PARKLAND
	_check(FreeAmbience.bed_db(park, "morning") > FreeAmbience.bed_db(park, "afternoon") + 6.0, "the dawn chorus is louder than the afternoon")
	_check(FreeAmbience.bed_db(park, "midday") <= FreeAmbience.bed_db(park, "afternoon"), "birds are quietest at midday")
	_check(FreeAmbience.bed_db(park, "afternoon") <= -28.0, "birdsong stays in the background")
	_check(FreeAmbience.bed_db(FreeAmbience.Setting.DESERT, "midday") > FreeAmbience.bed_db(FreeAmbience.Setting.DESERT, "morning"), "cicadas loudest in the heat")
	_check(FreeAmbience.has_calls(park) and not FreeAmbience.has_calls(FreeAmbience.Setting.SEASIDE), "birdcalls in parkland, not over the waves")
	_check(FreeAmbience.breeze_db(0.0) == FreeAmbience.BREEZE_FLOOR_DB, "leaves stir on a still day")
	_check(FreeAmbience.breeze_db(12.0) > FreeAmbience.breeze_db(3.0), "louder trees in a stronger wind")
	_check(Scenery.time_name(GraphicsSettings.TimeOfDay.ROUND, 0.0) == "morning" and Scenery.time_name(GraphicsSettings.TimeOfDay.ROUND, 1.0) == "golden", "the round runs from morning to evening")
	_check(Scenery.time_name(GraphicsSettings.TimeOfDay.AFTERNOON, 0.0) == "afternoon", "afternoon by default")
	var open := FreeAmbience.spot_levels(park, "afternoon", 3.0, 0.0, 0.0)
	var wooded := FreeAmbience.spot_levels(park, "afternoon", 3.0, 1.0, 0.0)
	_check(wooded.bed > open.bed + 6.0 and wooded.breeze > open.breeze, "birds and leaves louder under the trees than on an open fairway")
	var links := FreeAmbience.Setting.SEASIDE
	_check(FreeAmbience.spot_levels(links, "afternoon", 8.0, 0.0, 0.0).breeze > FreeAmbience.spot_levels(links, "afternoon", 8.0, 1.0, 0.0).breeze, "more wind out on an open links")
	_check(open.water == FreeAmbience.SILENT_DB and FreeAmbience.spot_levels(park, "afternoon", 3.0, 0.5, 1.0).water == FreeAmbience.WATER_DB, "water heard only near it")
	_check(FreeAmbience.water_for(5.0) == 1.0 and FreeAmbience.water_for(200.0) == 0.0 and FreeAmbience.water_for(46.0) > 0.0, "water fades with distance")
	_check(FreeAmbience.woods_for(0) == 0.0 and FreeAmbience.woods_for(100) == 1.0, "woods from the trees around")
	_check(FreeAmbience.water_distance(null, Vector3.ZERO) == INF, "no terrain, no water")
	var nowhere := Vector2(NAN, NAN)
	_check(FreeAmbience.setting_for_place("Placeholder Nine", nowhere) == FreeAmbience.Setting.PARKLAND, "unknown place: from the name")
	_check(FreeAmbience.setting_for_place("TPC Scottsdale", Vector2(33.64, -111.91)) == FreeAmbience.Setting.DESERT, "Scottsdale is desert")
	_check(FreeAmbience.setting_for_place("Emirates Golf Club", Vector2(25.09, 55.16)) == FreeAmbience.Setting.DESERT, "Dubai is desert")
	_check(FreeAmbience.setting_for_place("Augusta National", Vector2(33.50, -82.02)) == FreeAmbience.Setting.PARKLAND, "Augusta is parkland")
	_check(FreeAmbience.setting_for_place("St Andrews Links", Vector2(56.34, -2.80)) == FreeAmbience.Setting.SEASIDE, "a links by name wins")
	_check(FreeAmbience.setting_for_place("Gleneagles", Vector2(56.28, -3.75)) == FreeAmbience.Setting.WOODLAND, "Scottish highlands are woodland")
	var sea := FreeAmbience.Setting.SEASIDE
	_check(FreeAmbience.calls_for(Vector2(51.43, -0.6), park) == "calls_uk", "Wentworth: robins and blackbirds")
	_check(FreeAmbience.calls_for(Vector2(56.34, -2.80), sea) == "calls_links", "St Andrews links: skylarks, oystercatchers, gulls")
	_check(FreeAmbience.calls_for(Vector2(33.50, -82.02), park) == "calls_us_se", "Augusta: cardinals and mockingbirds")
	_check(FreeAmbience.calls_for(Vector2(47.6, -122.3), park) == "calls_pnw", "Seattle: American robins and sparrows")
	_check(FreeAmbience.calls_for(Vector2(-37.97, 145.03), park) == "calls_aus", "Royal Melbourne: magpies and kookaburras")
	_check(FreeAmbience.calls_for(nowhere, park) == "" and FreeAmbience.calls_for(Vector2(35.7, 139.7), park) == "", "unknown or other places: snatches of the bed")
	_check(FreeAmbience.has_calls(sea, "calls_links") and not FreeAmbience.has_calls(sea, ""), "birds by the sea only with a set of their own")
	_check(FreeAmbience.calls_for(Vector2(51.63, 0.02), park) == "calls_uk", "West Essex: robins, blackbirds, wood pigeons and rooks")
	_check(FreeAmbience.calls_for(Vector2(33.70, -116.40), FreeAmbience.Setting.DESERT) == "calls_us_desert", "Bighorn: cactus wrens and quail")
	_check(FreeAmbience.calls_for(Vector2(21.0, -156.65), sea) == "calls_hawaii", "Kapalua: mynas and zebra doves")
	_check(FreeAmbience.calls_for(Vector2(-34.99, 173.93), sea) == "calls_nz", "Kauri Cliffs: tui and bellbirds")
	_check(FreeAmbience.calls_for(Vector2(36.29, -5.31), park) == "calls_med", "Valderrama: blackcaps and hoopoes")
	_check(FreeAmbience.calls_for(Vector2(43.42, -88.30), park) == "calls_us_north", "Wisconsin: American robins and blue jays")
	_check(FreeAmbience.calls_for(Vector2(33.09, -96.88), park) == "calls_us_se", "Texas: cardinals and mockingbirds")
	_check(FreeAmbience.place_key("Pebble_B") == "pebbleb" and FreeAmbience.known_place("Pebble Beach Golf Links")[1] == 36.57, "classic file names and full names both find the place")
	_check(FreeAmbience.known_place("Skeleton Bay").is_empty() and FreeAmbience.known_place("").is_empty(), "made-up courses have no place")
	var disc := CourseData.new()
	disc.course_name = "Torrey Pines"
	var disc_amb := FreeAmbience.create(disc)
	_check(disc_amb.setting == sea and disc_amb.calls == "calls_pnw", "Torrey Pines: a Pacific coast course, not the desert")
	disc_amb.free()
	_check(FreeAmbience.season_gap(5, 51.6) < FreeAmbience.season_gap(12, 51.6), "more song in spring than in winter")
	_check(FreeAmbience.season_gap(12, -35.0) < FreeAmbience.season_gap(6, -35.0) and FreeAmbience.season_gap(1, 20.0) == 1.0, "southern seasons flipped, the tropics all year")
	for stem: String in ["calls_uk", "calls_links", "calls_us_se", "calls_pnw", "calls_aus", "calls_us_north",
			"calls_us_desert", "calls_hawaii", "calls_nz", "calls_med"]:
		var calls_stream := load("res://assets/sounds/%s.ogg" % stem) as AudioStream
		_check(calls_stream != null and calls_stream.get_length() >= 5.0 * FreeAmbience.CALL_SLOT - 0.1, "%s holds a run of whole calls" % stem)
	_check(FreeAmbience.is_warm(Vector2(33.5, -82.0)) and not FreeAmbience.is_warm(Vector2(51.4, -0.6)) and not FreeAmbience.is_warm(nowhere), "cicadas in Georgia, not Surrey")
	_check(FreeAmbience.insects_db(park, true, "midday", 1.0) > FreeAmbience.insects_db(park, true, "morning", 1.0), "cicadas loudest at midday")
	_check(FreeAmbience.insects_db(park, false, "midday", 1.0) == FreeAmbience.SILENT_DB, "no cicadas somewhere cool")
	var trees: Array[PlacedObject] = [PlacedObject.new("oak", Vector3(50, 0, 0))]
	var spot := FreeAmbience.call_spot(trees, Vector3.ZERO)
	_check(Vector2(spot.x, spot.z).distance_to(Vector2(50, 0)) < 0.01 and spot.y >= FreeAmbience.CALL_HEIGHT.x, "birds call from up in the trees")


## An unplayable lie and a water drop through the real round.
func _test_drops_in_round() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	GolfRound.setup = null
	game.start_round()
	var steps := 0
	while not (game.state == GolfRound.State.AIM and game.lie != Surface.Type.TEE and game.lie != Surface.Type.GREEN) and steps < 50:
		game.auto_play_step()
		steps += 1
	_check(game.state == GolfRound.State.AIM, "off the tee and aiming")
	var before := game.strokes
	game._start_drop(DropRules.Reason.UNPLAYABLE)
	_check(game.state == GolfRound.State.DROP, "unplayable opens the drop menu")
	_check(game._drop_zones.size() == 3, "three unplayable options")
	game._move_drop(1.0, 0.0)
	game.auto_play_step()
	_check(game.state == GolfRound.State.AIM, "back to aiming after the drop")
	_check(game.strokes == before + 1, "an unplayable lie costs a stroke")
	game._water_entry = game.ball_at
	game._begin_drop(DropRules.Reason.WATER)
	_check(game.state == GolfRound.State.DROP, "water opens the drop menu")
	game._cancel_drop()
	_check(game.state == GolfRound.State.DROP, "a water drop can't be cancelled")
	game._finish_drop()
	_check(game.state == GolfRound.State.AIM, "playing on after the water drop")
	_check(game.strokes == before + 1, "the water penalty is counted at the splash, not the drop")
	var drops := game.record.drops
	_check(drops.size() == 2 and int(drops[0].penalty) == 1 and int(drops[1].penalty) == 0, "drops recorded with their penalties: %s" % [drops])
	var replay := RoundReplay.verify(game.record, game.shot_model, game.clubs, game.holes)
	_check(replay.ok and replay.checked == game.record.shots.size(), "the shots before the drops replay: %s" % [replay.errors])


## The MakeHuman golfer used without the original files.
## The photo golfer: its take loads, every clip's frames are in it with
## rising times, it plays the filmed clips and hands the rest (putts) to the
## 3D golfer it wraps.
func _test_photo_golfer() -> void:
	var take := PhotoGolfer.read_take(PhotoGolfer.DEFAULT_TAKE)
	_check(not take.is_empty(), "the photo golfer's take.json loads")
	if take.is_empty():
		return
	var src: Dictionary = take.get("source", {})
	_check(String(src.get("license", "")).begins_with("CC"), "the take is freely licensed (%s)" % src.get("license", ""))
	var frames: Dictionary = take["frames"]
	for clip_name in [&"address", &"backswing", &"swing"]:
		var clip: Dictionary = take["clips"].get(String(clip_name), {})
		_check(not clip.is_empty(), "the take has a %s clip" % clip_name)
		var times: Array = clip.get("times", [])
		var ok: bool = times.size() == (clip.get("frames", []) as Array).size()
		for i in times.size():
			ok = ok and frames.has(str(int(clip["frames"][i]))) and (i == 0 or float(times[i]) > float(times[i - 1]))
		_check(ok, "%s: every frame is in a sheet, in time order" % clip_name)
	var fallback := PlaceholderGolfer.new()
	var g := PhotoGolfer.wrap(fallback)
	_check(g is PhotoGolfer, "the photo golfer wraps the 3D golfer")
	if not g is PhotoGolfer:
		fallback.free()
		return
	var photo := g as PhotoGolfer
	photo.play(&"swing")
	photo.seek(0.3)
	_check(photo._photo_on and not fallback.visible, "the filmed swing shows instead of the 3D golfer")
	_check(photo._card.scale.y > 1.0 and photo._card.scale.y < 3.0, "the picture is golfer-sized (%.2f m tall)" % photo._card.scale.y)
	photo.play(&"putt")
	_check(not photo._photo_on and fallback.visible, "a putt is played by the 3D golfer")
	photo.free()


## On a slope GolferFeet keeps each ankle as high above the ground under it
## as the clip has it on flat ground: standing about or over the ball, on
## uphill, downhill and both sidehill lies, the realistic person and the
## Custom body alike. (A slip once moved only the hips, leaving the uphill
## foot 10 cm in the turf.) Run in the tree: the modifiers need the skeleton.
func _test_feet_on_slopes() -> void:
	var custom := PlayerLook.default_look()
	custom.person = ""
	for look: PlayerLook in [PlayerLook.default_look(), custom]:
		var golfer := FreeGolfer.create(look)
		if golfer == null:
			_check(false, "the golfer loads for the slope test")
			return
		golfer.walk_in = false
		root.add_child(golfer)
		var sk: Skeleton3D = golfer._skeleton
		var feet := {}
		var read := func() -> void:
			for bone: String in ["foot_l", "foot_r"]:
				feet[bone] = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin
		sk.skeleton_updated.connect(read)
		for clip: StringName in [&"idle", &"address", &"address_putt"]:
			var flat := {}
			for slope: Vector2 in [Vector2.ZERO, Vector2(0.25, 0), Vector2(-0.25, 0), Vector2(0, 0.25), Vector2(0, -0.25), Vector2(0.2, 0.2)]:
				var at := FreeGolfer.BALL
				var ground := func(x: float, z: float) -> float: return slope.x * (x - at.x) + slope.y * (z - at.z)
				golfer.set_ground(ground)
				golfer.play(clip)
				golfer._player.seek(0.5, true)
				sk.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
				for bone: String in ["foot_l", "foot_r"]:
					var w: Vector3 = feet[bone]
					var h: float = w.y - ground.call(w.x, w.z)
					if slope == Vector2.ZERO:
						flat[bone] = h
					else:
						_check(absf(h - flat[bone]) < 0.01, "%s %s on a %s slope: ankle %.3f m off the ground's height for it (person %s)"
								% [clip, bone, slope, h - flat[bone], look.person])
		golfer.free()


func _test_free_golfer() -> void:
	var golfer := FreeGolfer.create()
	_check(golfer != null, "free_golfer.glb loads with an AnimationPlayer")
	# Every body (the realistic people, and the sculpted Custom one, short
	# and tall) meets the ball with the middle of each club's face, the head
	# on the ground, not in it: the putter at address with the face just
	# behind the ball, the driver and irons through impact.
	var people: Array = [""]
	for p: Array in PlayerLook.PEOPLE:
		people.append(p[0])
	for person: String in people:
		for height: float in [155.0, 195.0]:
			var look := PlayerLook.default_look()
			look.person = person
			look.height_cm = height
			var fitted := FreeGolfer.create(look)
			for club: String in FreeGolfer.CLUB_FIT:
				var at: Array = fitted.club_at_ball(club)
				var box: AABB = at[0]
				var face := box.position.x - FreeGolfer.BALL.x - FreeGolfer.BALL_RADIUS
				var off: float = (at[1] as Vector3).z - FreeGolfer.BALL.z
				var sole: float = FreeGolfer.CLUB_FIT[club][3]
				_check((club != "putter" or absf(face - FreeGolfer.PUTT_GAP) < 0.003) and absf(off) < 0.005
					and box.position.y > minf(sole, 0.0) - 0.002,
					"%s (%d cm) meets the ball with the middle of the %s (face %.3f m, %.3f m off the middle, sole %.3f m)"
					% [person if person != "" else "Custom", height, club, face, off, box.position.y])
			# The driver and irons sit at address and meet the ball as on
			# the Mixamo person the swings were baked on.
			for club: String in FreeGolfer.SWING_FIT:
				var ref: Dictionary = FreeGolfer._swing_ref[club]
				var fit: Array = fitted._fits[club]
				var m := fitted.swing_metrics(club, fit[0])
				var dz: float = ((m.basis as Basis) * (fit[1] as Vector3)).z
				var addr: float = (m.address as Vector3).z + dz - (ref.address as Vector3).z
				var imp: float = (m.impact as Vector3).z + dz - (ref.impact as Vector3).z
				# (A sole still low has the grip choked as far as it goes.)
				var choked := (fit[0] as Vector3).length() * float(m.unit) > FreeGolfer.CLUB_CHOKE.y - 1e-4
				_check(absf(addr) < 0.03 and absf(imp) < 0.03 and (absf(float(m.low) - float(ref.low)) < 0.01 or choked),
					"%s (%d cm) holds the %s as the swings were baked (address %.3f m, impact %.3f m out, sole %.3f m)"
					% [person if person != "" else "Custom", height, club, addr, imp, float(m.low) - float(ref.low)])
			fitted.free()
	_check(is_equal_approx(FreeGolfer.backswing_top(&"backswing", 0.9), FreeGolfer.BACKSWING_TOP)
		and is_equal_approx(FreeGolfer.backswing_top(&"backswing_iron", 0.9), FreeGolfer.BACKSWING_TOP_IRON)
		and is_equal_approx(FreeGolfer.backswing_top(&"backswing", 0.5), 0.5),
		"a full backswing stops at a tour top, short of the take's overswing")
	# A trail knee bowed 14 cm out (7 cm toward the ball) is turned about
	# its hip-ankle line back to 3 cm plus a fifth of the rest, its bend kept.
	var turn := GolferKnees.swivel(0.14, 0.07)
	var r := Vector2(0.14, 0.07).length()
	var turned := Vector2(0.14, 0.07).rotated(turn)
	_check(GolferKnees.swivel(0.02, 0.1) == 0.0 and absf(turned.x - (GolferKnees.MAX_OUT + 0.11 * GolferKnees.KEEP)) < 1e-4
		and absf(turned.length() - r) < 1e-6 and turned.y > 0.0,
		"a bowed knee is braced back over its foot (%.3f m out)" % turned.x)
	_check(absf(GolferKnees.bow(Vector3(0, 1, 0), Vector3(-0.1, 0.5, -0.1), Vector3(0, 0, 0), Vector3(-1, 0, 0)) - 0.1) < 1e-5,
		"knee bow is measured off the hip-ankle line")
	if golfer == null:
		return
	for anim_name in [&"address", &"address_putt", &"backswing", &"swing", &"putt", &"celebrate", &"fist_pump", &"slump", &"upset", &"walk", &"idle", &"read", &"survey", &"fore_left", &"fore_right", &"address_iron", &"backswing_iron", &"swing_iron", &"pull_club"]:
		_check(golfer.has_animation(anim_name), "free golfer has %s" % anim_name)
	# Taking the club from the stand bag: he stands so the bag's foot is
	# where it was in the bake, facing the way the bag leans, wherever the
	# bag was set down; a bag across the course is left alone.
	var ball_at := Vector3(0.0, 0.0, -0.75)
	var bag_at := ball_at + Vector3(0, 0, 1) * StandBag.BEHIND_M + Vector3(-1, 0, 0) * StandBag.AHEAD_M
	var bag_xf := Transform3D(Basis.looking_at((bag_at - ball_at).normalized(), Vector3.UP), bag_at)
	var at_bag := FreeGolfer.pull_spot(bag_xf, 1.0)
	var lean := -bag_xf.basis.z
	lean.y = 0.0
	_check((at_bag * FreeGolfer.PULL_BAG_FOOT).distance_to(bag_at) < 1e-4
			and (at_bag.basis * Vector3.FORWARD).dot(lean.normalized()) > 0.9999,
			"at the bag he stands with it at his right front, facing the way it leans")
	_check(at_bag.origin.distance_to(Vector3.ZERO) < FreeGolfer.PULL_MAX and at_bag.origin.z > 0.5,
			"the bag spot is a few steps behind his address (%.2f m)" % at_bag.origin.length())
	_check(not golfer.busy(), "a golfer not walking in is not busy")
	# A putt is read from his side of the line (+z), never past the hole.
	for d: float in [0.5, 2.0, 12.0]:
		var rs := FreeGolfer.read_spot(d)
		_check(rs.z > 1.0 and rs.x <= 0.0 and -rs.x < d * 0.5, "a %.1f m putt is read beside the line short of the hole (%s)" % [d, rs])
	# Asked to address the same ball again (every frame while the aim turns,
	# on a club change), the address clip runs on rather than restarting at
	# a random frame, even as the rig circles the ball to aim.
	golfer.play(&"address")
	golfer._player.seek(0.5, true)
	golfer.rotate_y(0.3)
	golfer.position += golfer.basis.rotated(Vector3.UP, -0.3) * FreeGolfer.BALL - golfer.basis * FreeGolfer.BALL
	golfer.play(&"address")
	_check(golfer._player.current_animation == &"address" and is_equal_approx(golfer._player.current_animation_position, 0.5),
			"aiming again doesn't restart the address clip")
	golfer.transform = Transform3D.IDENTITY
	# Tempo: each look its own, the same every time, within the tour range;
	# the ball waits for the club (the swing starts at the top).
	var quick := PlayerLook.new()
	var smooth := PlayerLook.new()
	smooth.height_cm = 190.0
	var t1 := FreeGolfer.tempo_of(quick)
	_check(t1 == FreeGolfer.tempo_of(PlayerLook.new()), "a look's tempo is the same every time")
	_check(t1 >= FreeGolfer.TEMPO_MIN and t1 <= FreeGolfer.TEMPO_MAX and FreeGolfer.tempo_of(smooth) != t1,
			"tempos are in range and differ by golfer (%.3f, %.3f)" % [t1, FreeGolfer.tempo_of(smooth)])
	_check(is_equal_approx(golfer.impact_delay(), golfer.impact_time(&"swing") / golfer.tempo)
			and golfer.impact_delay() > 0.2 and golfer.putt_impact_delay() > golfer.impact_delay(),
			"the ball waits for the club: swing %.2f s, putt %.2f s" % [golfer.impact_delay(), golfer.putt_impact_delay()])
	# "Fore": a full shot (aim +z, so the golfer's right is -x) ending well
	# right, well left, out of bounds, or fine; never on a putt.
	var fore := ShotResult.new()
	fore.rest = Vector3(-40.0, 0.0, 200.0)
	_check(GolfRound.fore_reaction(fore, Vector3.ZERO, Vector3(0, 0, 1), false) == &"fore_right", "a shot 40 m right points right")
	fore.rest = Vector3(45.0, 0.0, 180.0)
	_check(GolfRound.fore_reaction(fore, Vector3.ZERO, Vector3(0, 0, 1), false) == &"fore_left", "a shot 45 m left points left")
	_check(GolfRound.fore_reaction(fore, Vector3.ZERO, Vector3(0, 0, 1), true) == &"", "no fore on a putt")
	fore.rest = Vector3(-10.0, 0.0, 220.0)
	_check(GolfRound.fore_reaction(fore, Vector3.ZERO, Vector3(0, 0, 1), false) == &"", "no fore 10 m off line")
	fore.outcome = ShotResult.Outcome.OUT_OF_BOUNDS
	_check(GolfRound.fore_reaction(fore, Vector3.ZERO, Vector3(0, 0, 1), false) == &"fore_right", "out of bounds points after it")
	var made := PlaceholderGolferAssets.new().create_golfer()
	_check(made is FreeGolfer, "the placeholder assets use the free golfer")
	made.free()
	golfer.play(&"putt")
	golfer.play(&"address")
	# A putt the player strokes: the putter goes back with the stroke, comes
	# through to the ball, and the ball leaves at once when it gets there.
	var putter_club := _club("Pt")
	golfer.set_shot(putter_club, 4.0)
	golfer.follow_backswing(0.5)
	_check(golfer._player.current_animation == &"putt" and absf(golfer._player.current_animation_position - FreeGolfer.PUTT_TOP * 0.5) < 0.02
			and not golfer.at_impact(), "the putter goes halfway back with half the backstroke")
	golfer.follow_downswing(0.5)
	_check(not golfer.at_impact(), "halfway through the putter is not at the ball yet")
	golfer.follow_downswing(1.0)
	_check(golfer.at_impact(), "the stroke brings the putter to the ball")
	golfer.play(&"putt")
	_check(golfer.putt_impact_delay() < 0.05, "a stroked putt leaves at once (%.2f s)" % golfer.putt_impact_delay())
	golfer.play(&"address")
	golfer.play(&"putt")
	_check(is_equal_approx(golfer.putt_impact_delay(), golfer.impact_time(&"putt") / golfer.tempo), "a putt from address waits for the putter")
	golfer.play(&"address")
	# GolferHands: a grip for the driver, iron and putter, the right hand a
	# hand's width or so from the left; on for swings, off for the walk.
	var hands: GolferHands = golfer._hands
	var fresh := GolferHands.new()
	_check(fresh.influence == 0.0 and not fresh.holding, "the hands start free (a walk before any swing keeps them apart)")
	fresh.free()
	for ref: StringName in [&"ref_address", &"ref_address_iron", &"ref_address_putt"]:
		var gap := hands.grips.get(ref, Transform3D.IDENTITY).origin.length() as float
		_check(gap > 0.03 and gap < 0.2, "the %s grip has the right hand %.3f m from the left" % [ref, gap])
	hands.follow(&"swing_iron", 0.0)
	_check(hands.holding and hands.influence == 1.0, "both hands hold the club in a swing")
	hands.follow(&"walk", 0.0)
	_check(not hands.holding and hands.influence == 0.0, "the hands swing free on the walk")
	_test_club_heads(golfer)
	_test_golfer_twist(golfer)
	golfer.free()


## GolferTwist: the forearm's roll splits into swing and twist, the twist
## bones sit on their segments, and the sleeves' weights move onto them.
func _test_golfer_twist(golfer: FreeGolfer) -> void:
	var axis := Vector3(-1, 0, 0)
	var q := Quaternion(Vector3(0, 0, 1), 0.4) * Quaternion(axis, 1.2)
	var parts := GolferTwist.swing_twist(q, axis)
	_check_near((parts[1] as Quaternion).get_angle(), 1.2, 1e-4, "the twist about the forearm is its roll")
	_check(((parts[0] as Quaternion) * (parts[1] as Quaternion)).is_equal_approx(q), "swing * twist gives the turn back")
	var sk := golfer._skeleton
	for chain: Array in GolferTwist.CHAINS:
		for twist_name in GolferTwist.twist_names(chain[0]):
			var b := sk.find_bone(twist_name)
			var src := sk.find_bone(chain[0])
			_check(b >= 0 and sk.get_bone_parent(b) == sk.get_bone_parent(src) and sk.get_bone_rest(b).is_equal_approx(sk.get_bone_rest(src)),
				"%s sits on %s" % [twist_name, chain[0]])
	var moved := 0
	for node in sk.get_children():
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null or mi.skin == null:
			continue
		var a := mi.mesh.surface_get_arrays(0)
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		for i in bones.size():
			if weights[i] > 0.0 and bones[i] < mi.skin.get_bind_count() and String(mi.skin.get_bind_name(bones[i])).contains("_twist_"):
				moved += 1
	_check(moved > 1000, "the sleeves and skin follow the twist bones (%d weights)" % moved)
	# The armpit corrective shapes: on the meshes round the shoulders, one
	# per raised pose, and the meshes keep their own boxes.
	var shapes := 0
	var boxed := true
	for node in sk.get_children():
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null or mi.mesh.get_blend_shape_count() == 0:
			continue
		shapes = maxi(shapes, mi.mesh.get_blend_shape_count())
		boxed = boxed and (mi.mesh as ArrayMesh).custom_aabb.has_volume()
	var poses := 0
	for bone: String in GolferTwist.FIX_POSES:
		poses += (GolferTwist.FIX_POSES[bone] as Array).size()
	_check(shapes == poses, "the body round the shoulders carries %d armpit shapes (%d poses)" % [shapes, poses])
	_check(boxed, "the meshes with armpit shapes keep their own bounding boxes")


## GolferCloth: the clothes' mask (loose at a sleeve's hem and down the
## shin, held at the collar, waist and thigh), the swing-lag spring, and the
## look's clothes wearing the moving cloth material with the mask baked in.
func _test_golfer_cloth() -> void:
	var joints := {"pelvis": Vector3(0, 0.95, 0), "neck_01": Vector3(0, 1.45, 0),
		"upperarm_l": Vector3(-0.2, 1.4, 0), "lowerarm_l": Vector3(-0.37, 1.21, 0),
		"upperarm_r": Vector3(0.2, 1.4, 0), "lowerarm_r": Vector3(0.37, 1.21, 0),
		"thigh_l": Vector3(-0.11, 0.94, 0), "foot_l": Vector3(-0.19, 0.07, 0),
		"thigh_r": Vector3(0.11, 0.94, 0), "foot_r": Vector3(0.19, 0.07, 0)}
	var collar := GolferCloth.looseness(Vector3(0, 1.43, -0.1), 0.0, 0.0, joints)
	var waist := GolferCloth.looseness(Vector3(0, 0.96, -0.1), 0.0, 0.0, joints)
	var chest := GolferCloth.looseness(Vector3(0, 1.2, -0.1), 0.0, 0.0, joints)
	_check(chest > collar + 0.2 and chest > waist + 0.2, "the shirt blouses mid-torso (%.2f) and is held at collar %.2f and waist %.2f" % [chest, collar, waist])
	var seam := GolferCloth.looseness(Vector3(-0.2, 1.4, 0), 1.0, 0.0, joints)
	var hem := GolferCloth.looseness(Vector3(-0.27, 1.32, 0), 1.0, 0.0, joints)
	_check(hem > 0.7 and seam < 0.25, "a short sleeve flaps at its hem (%.2f), not the shoulder (%.2f)" % [hem, seam])
	var thigh := GolferCloth.looseness(Vector3(0.12, 0.8, 0), 0.0, 1.0, joints)
	var shin := GolferCloth.looseness(Vector3(0.16, 0.35, 0), 0.0, 1.0, joints)
	var cuff := GolferCloth.looseness(Vector3(0.19, 0.08, 0), 0.0, 1.0, joints)
	_check(shin > thigh + 0.4 and cuff < shin, "trousers swing at the shin (%.2f), held at the thigh (%.2f) and settled on the shoe (%.2f)" % [shin, thigh, cuff])
	# The spring trails an acceleration, stays within its limit and settles.
	var r := GolferCloth.step_spring(Vector3.ZERO, Vector3.ZERO, Vector3(0, -400, 0), 1.0 / 60.0, GolferCloth.MAX_LAG)
	var off: Vector3 = r[0]
	_check(off.y > 0.0 and off.length() <= GolferCloth.MAX_LAG + 1e-6, "a sleeve trails an arm speeding down (%.4f m up)" % off.y)
	for i in 120:
		r = GolferCloth.step_spring(r[0], r[1], Vector3.ZERO, 1.0 / 60.0, GolferCloth.MAX_LAG)
	_check((r[0] as Vector3).length() < 0.002, "and settles back once the arm moves steadily")
	var golfer := FreeGolfer.create()
	if golfer == null:
		return
	var moving := 0
	for node in golfer.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var n := String(mi.name)
		if n.begins_with("Top_") or n.begins_with("Bottom_") or n.begins_with("Collar_"):
			moving += 1
			_check(mi.material_override is ShaderMaterial and (mi.material_override as ShaderMaterial).shader == GolferCloth.SHADER, "%s wears the moving cloth" % n)
			var arrays := mi.mesh.surface_get_arrays(0)
			_check(arrays[Mesh.ARRAY_COLOR] != null and arrays[Mesh.ARRAY_TEX_UV2] != null, "%s has its cloth mask" % n)
		if n == "Cap":
			_check(not (mi.material_override is ShaderMaterial and (mi.material_override as ShaderMaterial).shader == GolferCloth.SHADER), "the cap stays put")
	_check(moving >= 3 and golfer._cloth.materials.size() >= moving, "shirt, trousers and collar move (%d)" % moving)
	# The body shades itself (golfer_occlusion.gdshaderinc): the clothes and
	# the skin take the capsules, as many as the shader has.
	_check(golfer._cloth.occluded.size() > golfer._cloth.materials.size(), "the clothes and the skin take the body's own shade (%d)" % golfer._cloth.occluded.size())
	_check(GolferCloth.OCCLUDERS.size() == 11, "the body is 11 capsules, as golfer_occlusion.gdshaderinc expects")
	golfer.free()
	# Real white cloth, not a burnt-out glowing white; colours keep their hue.
	var white := GolferSurface.real_albedo(Color.WHITE)
	_check(is_equal_approx(white.r, GolferSurface.WHITEST) and is_equal_approx(white.b, GolferSurface.WHITEST), "white cloth is real white (%.2f)" % white.r)
	var pink := GolferSurface.real_albedo(Color(1.0, 0.55, 0.7))
	_check(is_equal_approx(pink.g / pink.r, 0.55), "a bright colour dims but keeps its hue")
	var navy := Color(0.08, 0.12, 0.25)
	_check(GolferSurface.real_albedo(navy) == navy, "dark cloth is left alone")
	_check(GolferSurface.cloth_rim(Color.WHITE) < GolferSurface.cloth_rim(navy), "pale cloth gets less rim glow than dark")


## GolferFlex: the grip tightens fast into the strike and eases off
## slowly; the forearm and neck frames face the right way; a realistic
## person's forearms and neck get their place on the limb baked in.
func _test_golfer_flex() -> void:
	var g := GolferFlex.GRIP_REST
	for i in 12:  # 0.2 s of the hands at 8 m/s
		g = GolferFlex.step_grip(g, 8.0, 0.0, 1.0 / 60.0)
	_check(g > 0.9, "the grip is near full just before the strike (%.2f)" % g)
	var eased := g
	for i in 12:  # 0.2 s of the hands slowing in the finish
		eased = GolferFlex.step_grip(eased, 0.0, 0.0, 1.0 / 60.0)
	_check(eased > 0.5 and eased < g, "and eases off slowly after it (%.2f)" % eased)
	var golfer := FreeGolfer.create(PlayerLook.default_look())
	if golfer == null:
		return
	var sk: Skeleton3D = golfer._skeleton
	var l := GolferFlex.frame_of(sk, "l")
	var r := GolferFlex.frame_of(sk, "r")
	# The rig faces -z with its left at -x; at address the palms face each
	# other, the left one towards +x.
	_check((l.front as Vector3).x > 0.3 and (r.front as Vector3).x < -0.3, "the palms face each other (%s, %s)" % [l.front, r.front])
	_check(float(l.sign) == -float(r.sign), "the forearms' angles are mirrored")
	var n := GolferFlex.frame_of(sk, "n")
	_check((n.axis as Vector3).y > 0.9 and float(n.length) > 0.12, "the neck runs up (%.2f m)" % float(n.length))
	var baked := 0
	for node in golfer.find_children("RB_*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var arrays := mi.mesh.surface_get_arrays(0)
		if arrays[Mesh.ARRAY_TEX_UV2] == null:
			continue
		baked += 1
		var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var left := 0
		var right := 0
		var neck := 0
		for i in uv2.size():
			left += 1 if uv2[i].y > 0.5 else 0
			right += 1 if uv2[i].y < -0.5 else 0
			neck += 1 if cols[i].b > 0.5 else 0
		_check(left > 10 and right > 10 or neck > 10, "%s has forearms (%d, %d) or a neck (%d) mapped" % [mi.name, left, right, neck])
	_check(baked >= 2 and golfer._flex.materials.size() >= 2, "the body and the head flex (%d)" % baked)
	golfer.free()


## GolferArms: an arm point inside the chest is moved out to its surface,
## one outside (or above or below the chest) is left alone, and the free
## golfer runs it before GolferHands with the chest sized from the shirt.
func _test_golfer_arms() -> void:
	var band := GolferArms.BAND
	var out := GolferArms.depth_out(Vector3(0.05, 0.1, -0.1), 0.2, 0.15, 0.0, band)
	var moved := Vector3(0.05, 0.1, -0.1) + out
	var q := sqrt(pow(moved.x / 0.2, 2) + pow(moved.z / 0.15, 2))
	_check(out.z < 0.0 and absf(q - 1.0) < 0.01, "a point inside the chest comes out to its surface (q %.3f)" % q)
	_check(GolferArms.depth_out(Vector3(0.0, 0.1, -0.3), 0.2, 0.15, 0.0, band) == Vector3.ZERO, "a point in front of the chest is left alone")
	_check(GolferArms.depth_out(Vector3(0.0, 0.6, 0.0), 0.2, 0.15, 0.0, band) == Vector3.ZERO, "and so is one above it")
	var golfer := FreeGolfer.create()
	if golfer == null:
		return
	var arms: GolferArms = golfer._arms
	_check(arms.get_index() < golfer._hands.get_index(), "the arms are cleared before the right hand takes the grip")
	_check(arms.half_width > 0.1 and arms.half_width < 0.25 and arms.half_depth > 0.08 and arms.half_depth < 0.2,
		"the chest is sized from the shirt (%.3f by %.3f)" % [arms.half_width, arms.half_depth])
	golfer.free()


## The clubs are modelled to real sizes (tools/golfer/clubs.py): each head's
## widest span, hosel and ferrule included, and the driver's crown, face and
## sole as separate surfaces so only the crown takes the player's colour.
func _test_club_heads(golfer: Node) -> void:
	var spans := {"Driver_head": [0.15, 0.19], "Iron_head": [0.12, 0.16], "Putter_head": [0.13, 0.17]}
	for node in golfer.find_children("*_head", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if not spans.has(String(mi.name)):
			continue
		var pts := PackedVector3Array()
		var names: Array[String] = []
		for i in mi.mesh.get_surface_count():
			pts.append_array(mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
			names.append(mi.mesh.surface_get_material(i).resource_name)
		var span := 0.0
		for i in range(0, pts.size(), 3):
			for j in range(i + 3, pts.size(), 3):
				span = maxf(span, pts[i].distance_to(pts[j]))
		var want: Array = spans[String(mi.name)]
		_check(span > want[0] and span < want[1], "%s spans %.3f m" % [mi.name, span])
		_check(names.has("Ferrule"), "%s has a ferrule" % mi.name)
		if mi.name == "Driver_head":
			_check(names.has("DriverHead") and names.has("DriverFace") and names.has("DriverSole"), "driver crown, face and sole: %s" % [names])
		spans.erase(String(mi.name))
	_check(spans.is_empty(), "every club head found: %s left" % [spans.keys()])


## The player creator's looks: saved and read back, mapped to blend shapes,
## kept with the player's profile, and dressing the free golfer.
## PlayerFaceFit: measurements ignore a photo's size, position and tilt; the
## fit finds known sliders again from the golfer's own landmarks; colours are
## read from the right patches.
func _test_web_text_input() -> void:
	var box := Control.new()
	box.position = Vector2(100, 200)
	root.add_child(box)
	var le := LineEdit.new()
	le.position = Vector2(10, 20)
	le.size = Vector2(300, 40)
	le.max_length = 6
	le.placeholder_text = "Course"
	box.add_child(le)
	var spin := SpinBox.new()
	box.add_child(spin)
	var spin_edit := spin.get_line_edit()
	var fields: Array[LineEdit] = [le, spin_edit]
	var listed := WebTextInput.describe_all(fields, null)
	_check(listed.size() == 2, "both boxes are listed")
	var d: Dictionary = listed[0] if listed.size() > 0 else {}
	var scale := root.get_screen_transform().get_scale()
	_check(is_equal_approx(float(d.get("x", -1)), roundf(110 * scale.x)) and is_equal_approx(float(d.get("w", -1)), roundf(300 * scale.x)), "box rectangle in window pixels (%s)" % str(d))
	_check(d.get("id") == le.get_instance_id() and d.get("max") == 6 and d.get("hint") == "Course", "box details")
	_check(listed.size() == 2 and listed[1].numeric, "a SpinBox gets the number keyboard")
	# Typing goes into the box with the signals panels listen for.
	var seen: Array[String] = []
	le.text_changed.connect(func(t: String) -> void: seen.append("changed " + t))
	le.text_submitted.connect(func(t: String) -> void: seen.append("submitted " + t))
	WebTextInput.apply({"id": le.get_instance_id(), "kind": "change", "text": "Pebble Beach"})
	_check(le.text == "Pebble", "the length limit holds")
	WebTextInput.apply({"id": le.get_instance_id(), "kind": "submit", "text": "Pebble"})
	_check(seen == ["changed Pebble", "submitted Pebble"], "change and submit signals (%s)" % str(seen))
	le.editable = false
	_check(WebTextInput.describe_all(fields, null).size() == 1, "read-only boxes are left out")
	le.editable = true
	# An open dialog takes the touches: boxes behind it are left out.
	var dialog := AcceptDialog.new()
	var inside := LineEdit.new()
	dialog.add_child(inside)
	root.add_child(dialog)
	dialog.popup_centered(Vector2i(300, 120))
	var windows: Array[Window] = [dialog]
	var top := WebTextInput.top_window(windows, {})
	_check(top == dialog, "an open dialog is on top")
	var all_fields: Array[LineEdit] = [le, spin_edit, inside]
	var on_top := WebTextInput.describe_all(all_fields, top)
	_check(on_top.size() == 1 and on_top[0].id == inside.get_instance_id(), "only the dialog's box is listed")
	dialog.hide()
	_check(WebTextInput.top_window(windows, {}) == null, "a closed dialog isn't")
	dialog.free()
	box.free()


func _test_face_from_photo() -> void:
	var parts := GolferParts.shared()
	_check(parts != null and parts.info.has("face_fit"), "the look pack has face points")
	if parts == null or not parts.info.has("face_fit"):
		return
	var face_fit: Dictionary = parts.info.face_fit
	_check(face_fit.points == PlayerFaceFit.POINTS, "face points match the pack's")
	_check(PlayerFaceFit.MEDIAPIPE.size() == PlayerFaceFit.POINTS.size() and PlayerFaceFit.POINT_LABELS.size() == PlayerFaceFit.POINTS.size(), "every point has a MediaPipe index and a label")
	var n := PlayerFaceFit.FEATURE_NAMES.size()
	_check(PlayerFaceFit.OFFSET.size() == n and PlayerFaceFit.GAIN.size() == n and PlayerFaceFit.WEIGHT.size() == n, "calibration for every measurement")
	var base := PlayerFaceFit.model_points(face_fit, PlayerLook.new().shape_weights())
	var f0 := PlayerFaceFit.features(base)
	_check(f0.size() == n, "measurements")
	# The same face scaled, moved and tilted measures the same.
	var moved := PackedVector2Array()
	for p in base:
		moved.append(p.rotated(0.2) * 37.0 + Vector2(120, -40))
	var f1 := PlayerFaceFit.features(moved)
	var worst := 0.0
	for i in n:
		worst = maxf(worst, absf(f1[i] - f0[i]))
	_check(worst < 1e-4, "measurements don't depend on size or tilt (%.6f)" % worst)
	# Image pixels (y down) flip to the face frame.
	_check(PlayerFaceFit.from_image(PackedVector2Array([Vector2(3, 4)]))[0] == Vector2(3, -4), "pixels to the face frame")
	var marks := PackedVector2Array()
	for i in 478:
		marks.append(Vector2(i, 0))
	var picked := PlayerFaceFit.from_mediapipe(marks)
	_check(picked.size() == PlayerFaceFit.POINTS.size() and picked[0] == Vector2(33, 0) and picked[4] == Vector2((105 + 52) / 2.0, 0), "MediaPipe indices picked and averaged")
	_check(PlayerFaceFit.from_mediapipe(PackedVector2Array([Vector2.ZERO])).is_empty(), "too few MediaPipe landmarks is no face")
	# A known face, measured straight from the golfer (no photo error), fits
	# back close to its sliders; its body is kept.
	var truth := PlayerLook.new()
	truth.sex = 1.0
	var want := {"face_width": 0.5, "face_full": -0.4, "nose_width": 0.6, "nose_length": -0.5, "eye_size": 0.3, "eye_spacing": -0.6, "brows": 0.7, "mouth_width": -0.5}
	for key: String in want:
		truth.face[key] = want[key]
	var exact := {"offset": [], "gain": [], "weight": [], "regularise": 1e-6}
	for i in n:
		exact.offset.append(0.0)
		exact.gain.append(1.0)
		exact.weight.append(1.0)
	var start := PlayerLook.new()
	start.sex = 1.0
	start.face["chin"] = 0.4
	var got := PlayerFaceFit.fit(face_fit, start, PlayerFaceFit.model_points(face_fit, truth.shape_weights()), exact)
	var err := 0.0
	for key: String in want:
		err = maxf(err, absf(float(got.get(key, 9.0)) - float(want[key])))
	_check(err < 0.1, "fit finds a known face again (worst slider off by %.2f)" % err)
	_check(not got.has("chin") and start.face_value("chin") == 0.4, "sliders a photo can't show are left alone")
	_check(PlayerFaceFit.fit(face_fit, start, PackedVector2Array()).is_empty(), "no points, no fit")
	# Colours: a photo with skin-coloured cheeks and forehead and dark hair above.
	var img := Image.create(200, 200, false, Image.FORMAT_RGB8)
	img.fill(Color(0.1, 0.08, 0.06))
	img.fill_rect(Rect2i(40, 60, 120, 140), Color(0.8, 0.6, 0.5))
	var pts := PackedVector2Array([
		Vector2(70, 110), Vector2(90, 110), Vector2(110, 110), Vector2(130, 110),
		Vector2(80, 98), Vector2(120, 98),
		Vector2(100, 135), Vector2(90, 138), Vector2(110, 138),
		Vector2(85, 155), Vector2(115, 155), Vector2(100, 150), Vector2(100, 160),
		Vector2(100, 185), Vector2(60, 155), Vector2(140, 155), Vector2(50, 125), Vector2(150, 125),
		Vector2(65, 170), Vector2(135, 170),
	])
	var skin := PlayerFaceFit.skin_colour(img, pts)
	_check(skin.is_equal_approx(Color(0.8, 0.6, 0.5)) or skin.r > 0.78, "skin colour from the cheeks and forehead")
	var hair := PlayerFaceFit.hair_colour(img, pts)
	_check(hair.r < 0.15, "hair colour from above the forehead")


func _test_golfer_roster() -> void:
	var pros := GolferRoster.golfers()
	_check(pros.size() == 16, "sixteen tour pros on the roster")
	var seen := {}
	var women := 0
	var tones := {}
	for g in pros:
		var look: PlayerLook = g["look"]
		seen[str(g["name"]).to_lower()] = true
		women += 1 if look.sex >= 0.5 else 0
		tones[look.skin.to_html()] = true
		_check(look.outfit == "polo", "%s wears a polo" % g["name"])
		_check(look.height_cm >= 150.0 and look.height_cm <= 200.0, "%s is a real height" % g["name"])
		_check(look.sex < 0.5 or look.stubble == 0.0, "%s has no stubble" % g["name"])
	_check(seen.size() == pros.size(), "every pro has their own name")
	_check(women >= 5 and women <= 8, "men and women on the roster (%d women)" % women)
	_check(tones.size() >= 6, "skin tones vary across the roster (%d)" % tones.size())
	var callum := GolferRoster.find(" callum REID ")
	_check(not callum.is_empty() and callum["country"] == "SCO", "pros are found by name in any case")
	_check(GolferRoster.look_for("Callum Reid").key() == (callum["look"] as PlayerLook).key(), "a pro's own look")
	var a := GolferRoster.look_for("Somebody Else")
	_check(a.key() == GolferRoster.look_for("somebody else").key(), "an unknown name always gets the same look")
	_check(a.key() != GolferRoster.look_for("Another Golfer").key(), "unknown names look different")
	_check(is_equal_approx(GolferRoster.age_slider(25.0), 0.0) and GolferRoster.age_slider(54.0) > 0.4,
		"ages in years map to the age slider")
	# Random golfers follow real odds: red hair is rare, women don't wear
	# the short shorts, men have some stubble.
	var red := 0
	var shorts_women := 0
	var stubbled := 0
	for k in 400:
		var l := PlayerLook.random(k)
		if l.hair_colour == PlayerLook.HAIR_COLOURS[4][1]:
			red += 1
		if l.sex >= 0.5 and l.outfit == "shorts":
			shorts_women += 1
		if l.sex < 0.5 and l.stubble > 0.1:
			stubbled += 1
	_check(red < 20, "red hair is rare (%d of 400)" % red)
	_check(shorts_women == 0, "women golfers wear trousers")
	_check(stubbled > 60, "some men have stubble (%d)" % stubbled)
	var l2 := PlayerLook.new()
	l2.stubble = 0.6
	_check(is_equal_approx(PlayerLook.from_dict(l2.to_dict()).stubble, 0.6), "stubble is saved with the look")
	var parts := GolferParts.shared()
	if parts == null:
		return
	var shown := FreeGolfer.parts_for(PlayerLook.new(), parts.info)
	_check(shown.has("Collar_polo") and shown.has("Placket_polo") and shown.has("Buttons_polo"),
		"a polo has its collar, placket and buttons")
	var sleeves := PlayerLook.new()
	sleeves.outfit = "sleeves"
	_check(not FreeGolfer.parts_for(sleeves, parts.info).has("Collar_polo"), "collars only on polos")
	_check(int(parts.info.materials.Cap.texture) >= 0 and parts.texture(int(parts.info.materials.Cap.texture)) != null,
		"the cap has its stitched texture")
	_check(int(parts.info.materials.Skin.get("regions", -1)) >= 0, "the skin has its region map")
	var golfer := FreeGolfer.create(_custom(GolferRoster.look_for("Luis Navarro")))
	if golfer == null:
		return
	var body := golfer.find_child("Body", true, false) as MeshInstance3D
	var mat: Material = body.get_surface_override_material(0) if body.mesh.get_surface_count() > 1 else body.material_override
	_check(mat is ShaderMaterial and is_equal_approx(float((mat as ShaderMaterial).get_shader_parameter("stubble")), 0.7),
		"the skin shader shows the pro's stubble")
	var fd: Variant = parts.info.materials.Skin.get("face_detail")
	_check(fd is Dictionary and parts.texture(int(fd.normal)) != null and parts.texture(int(fd.albedo), 512).get_width() == 512,
		"the skin has the scanned face detail, and a half-size copy for the web")
	_check(mat is ShaderMaterial and (mat as ShaderMaterial).get_shader_parameter("face_normal") is Texture2D
		and float((mat as ShaderMaterial).get_shader_parameter("face_relief")) > 0.5,
		"the face shows the scan's pores and lines")
	var tier := GolferSurface.face_detail
	GolferSurface.face_detail = 0
	_check(FreeGolfer._face_detail(parts, "Skin").is_empty(), "Low quality leaves the face detail out")
	GolferSurface.face_detail = tier
	var hair := golfer.find_child("Hair_side_part", true, false) as MeshInstance3D
	_check(hair != null and hair.material_override is ShaderMaterial, "hair uses the hair shader")
	var lashes := golfer.find_child("Eyelashes", true, false) as MeshInstance3D
	_check(lashes != null and lashes.material_override is ShaderMaterial, "lashes are soft fine hair, not a cut-out")
	var eyes := golfer.find_child("Eyes", true, false) as MeshInstance3D
	_check(eyes != null and eyes.material_override is ShaderMaterial, "eyes are wet, with the lid's shade")
	# Upright when waiting: the idle clip's knees nearly straight (PR #172
	# had them bent 22-28 degrees, a squat).
	var skel := golfer.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var player := golfer.find_child("AnimationPlayer", true, false) as AnimationPlayer
	root.add_child(golfer)
	player.play(&"idle")
	player.seek(0.5, true)
	_check(player.current_animation == &"idle", "the idle clip plays")
	for side in ["l", "r"]:
		var hip := skel.get_bone_global_pose(skel.find_bone("thigh_" + side)).origin
		var knee := skel.get_bone_global_pose(skel.find_bone("calf_" + side)).origin
		var ankle := skel.get_bone_global_pose(skel.find_bone("foot_" + side)).origin
		var bend := 180.0 - rad_to_deg((hip - knee).angle_to(ankle - knee))
		_check(bend < 18.0, "standing %s knee nearly straight (%.0f deg)" % [side, bend])
		print("  standing %s knee %.1f deg" % [side, bend])
	golfer.free()
	# The cap fits the skull (as a real one presses the hair flat), and the
	# hair it covers is cut away rather than poking through.
	var capped := FreeGolfer.create(_custom(GolferRoster.look_for("Callum Reid")))
	var cut := capped.find_child("Hair_short", true, false) as MeshInstance3D
	var full := parts.bake("Hair_short", GolferRoster.look_for("Callum Reid").shape_weights())
	_check(cut != null and cut.mesh.get_surface_count() == 1, "the hair under the cap is kept below the band")
	if cut != null and cut.mesh.get_surface_count() == 1:
		var kept: int = (cut.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
		var all: int = (full.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
		_check(kept < all * 0.8 and kept > 0, "the cap hides the hair above its band (%d of %d)" % [kept, all])
	capped.free()
	var luis: PlayerLook = GolferRoster.look_for("Luis Navarro")
	var grace: PlayerLook = GolferRoster.look_for("Grace Mensah")
	_check(is_equal_approx(luis.face_value("jaw"), 0.35 * GolferRoster.FACE_SCALE), "roster face sliders scaled up")
	_check(grace.face_value("jaw") < -0.4, "women's faces get a softer jaw (%.2f)" % grace.face_value("jaw"))
	_test_people(parts)


## `look` as the sculpted Custom golfer.
func _custom(look: PlayerLook) -> PlayerLook:
	look.person = ""
	return look


## The realistic people (tools/golfer/rocketbox.py): every pro wears one of
## their sex, the field mixes them, a person's body takes the person shader
## dyed in the look's colours, the cap replaces their hair, their own joint
## offsets fit the skeleton, and old saved looks stay Custom.
func _test_people(parts: GolferParts) -> void:
	var people: Dictionary = parts.info.get("people", {})
	for p: Array in PlayerLook.PEOPLE:
		_check(people.has(p[0]), "the look pack has %s" % p[0])
		if people.has(p[0]):
			_check(is_equal_approx(float(people[p[0]].sex), float(p[2])), "%s's sex matches" % p[0])
	var used := {}
	for g in GolferRoster.golfers():
		var look: PlayerLook = g["look"]
		_check(PlayerLook.person_sex(look.person) == look.sex, "%s is a realistic person of their sex" % g["name"])
		used[look.person] = true
	_check(used.size() == PlayerLook.PEOPLE.size(), "the field uses every person (%d)" % used.size())
	_check(PlayerLook.random_person(7).person != "", "random spectators and opponents are people")
	var capped := 0
	var white := 0
	for i in 400:
		var fan := PlayerLook.spectator(i * 7919 + 1)
		if fan.cap:
			capped += 1
			if fan.cap_colour == Color(1, 1, 1):
				white += 1
	_check(capped > 140 and capped < 220, "about half the gallery wears a cap (%d of 400)" % capped)
	_check(white * 5 < capped, "few of the gallery's caps are white (%d of %d)" % [white, capped])
	_check(Scenery.people_light(true, false).x < 1.0 and Scenery.people_light(true, true) == Vector3(1, 1, 0), "people take back the web build's turf lift only")
	_check(Scenery.people_sky(false, false, 4.0, 0.5) == Vector4(0, 0, 0, 1), "Classic lighting leaves people's shade as it is")
	for fwd: bool in [false, true]:
		var ps := Scenery.people_sky(true, fwd, 4.0, 0.5)
		var amb := 0.5 * Scenery.people_light(true, fwd).y
		var sky := Vector3(ps.x, ps.y, ps.z).dot(Vector3(0.2126, 0.7152, 0.0722))
		var shade := amb + sky
		var lit := 4.0 * ps.w + shade
		var ratio := Scenery.PEOPLE_SHADE_RATIO_FORWARD if fwd else Scenery.PEOPLE_SHADE_RATIO
		_check(sky > 0.0 and absf(shade / lit - ratio) < 0.02, "people's shade gets the sky's light, as the turf's does (%s)" % ("Forward+" if fwd else "web"))
	_check(Scenery.people_sky(true, false, 4.0, 0.5).w < 1.0 / Scenery.COMPAT_SUN_LIFT, "the web's extra sun is taken back on people")
	_check(PlayerLook.from_dict({"sex": 0.0}).person == "", "a look saved before the people stays Custom")
	var saved := PlayerLook.default_look()
	saved.person = "Female_Adult_17"
	_check(PlayerLook.from_dict(saved.to_dict()).person == "Female_Adult_17", "the person is saved with the look")
	var look := PlayerLook.default_look()
	look.top = Color(0.8, 0.1, 0.1)
	look.cap = true
	var golfer := FreeGolfer.create(look)
	if golfer == null:
		return
	var body := golfer.find_child("RB_%s_body" % look.person, true, false) as MeshInstance3D
	_check(body != null, "the default golfer is the realistic person")
	if body != null:
		var mat := body.material_override if body.material_override != null else body.get_surface_override_material(0)
		_check(mat is ShaderMaterial and (mat as ShaderMaterial).shader == GolferSurface.PERSON_SHADER,
			"a person wears the dyeing person shader")
		if mat is ShaderMaterial:
			var top: Color = (mat as ShaderMaterial).get_shader_parameter("top")
			_check(top.r > top.g * 3.0, "the person's shirt is dyed the look's colour")
	_check(golfer.find_child("RB_%s_cap" % look.person, true, false) != null, "the cap is fitted to the person's head")
	# Every person's cap band sits on their head (tools/golfer/person_cap.py):
	# the old stretched cap stood 25 to 35 mm off it in places.
	for p: Array in PlayerLook.PEOPLE:
		for style: String in ["cap", "dadcap"]:
			_check_cap_band(parts, p[0], style)
	var dad := PlayerLook.default_look()
	dad.cap_style = "dad"
	_check(PlayerLook.from_dict(dad.to_dict()).cap_style == "dad", "the cap style is saved with the look")
	var dad_golfer := FreeGolfer.create(dad)
	_check(dad_golfer.find_child("RB_%s_dadcap" % dad.person, true, false) != null, "a dad cap look wears the dad cap")
	_check(dad_golfer.find_child("RB_%s_cap" % dad.person, true, false) == null, "and not the tour cap")
	dad_golfer.free()
	_check(golfer.find_child("Body", true, false) == null, "no sculpted body under the person")
	var skel := golfer.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var joints: Dictionary = people[look.person].joints
	var h := skel.find_bone("head")
	var moved := skel.get_bone_rest(h).origin - (golfer as FreeGolfer)._base_rests[h].origin
	var want := Vector3(joints.head[0], joints.head[1], joints.head[2]) - Vector3(joints.neck_01[0], joints.neck_01[1], joints.neck_01[2])
	_check(moved.distance_to(want) < 0.001, "the person's own joints fit the skeleton")
	golfer.free()


## The crown's lower edge of a person's cap sits on their head (the old
## stretched cap stood 25 to 35 mm off it in places).
func _check_cap_band(parts: GolferParts, person: String, style: String) -> void:
	var cap_mesh := parts.bake("RB_%s_%s" % [person, style], {})
	var head_mesh := parts.bake("RB_%s_head" % person, {"cap_press": 1.0})
	if cap_mesh == null or head_mesh == null:
		_check(false, "%s has a %s and a head" % [person, style])
		return
	var cap_v: PackedVector3Array = cap_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var head_v: PackedVector3Array = head_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var worst := 0.0
	for k in 60:  # the crown's lower edge (cap.py SEGMENTS)
		var near := INF
		for v in head_v:
			near = minf(near, cap_v[k].distance_to(v))
		worst = maxf(worst, near)
	_check(worst < 0.02, "%s's %s band sits on the head (%.1f mm at most)" % [person, style, worst * 1000.0])


func _test_player_looks() -> void:
	var look := PlayerLook.new()
	look.sex = 1.0
	look.height_cm = 168.0
	look.weight = -0.5
	look.age = 0.25
	look.face["nose_width"] = 0.4
	look.face["jaw"] = -0.3
	look.hair = "ponytail"
	look.outfit = "shorts"
	look.cap = true
	look.ball = Color(1.0, 0.55, 0.15)
	var back := PlayerLook.from_dict(look.to_dict())
	_check(back.key() == look.key(), "a look reads back as saved")
	_check(back.wears_cap(), "a cap goes with a ponytail")
	_check(back.glove and not PlayerLook.from_dict({"glove": false}).glove, "the glove is on unless taken off")
	var pack := GolferParts.shared()
	if pack != null:
		var names := pack.bone_names()
		var left_hand := PackedInt32Array()
		for i in names.size():
			if names[i] == "hand_l" or (names[i].ends_with("_l") and names[i].split("_")[0] in FreeGolfer.GLOVE_FINGERS):
				left_hand.append(i)
		var gloved := 0
		for part_name: String in pack.info.parts:
			if not part_name.begins_with("Body"):
				continue
			var whole := pack.bake(part_name, {})
			var split := pack.bake(part_name, {}, left_hand)
			var tris := 0
			for s in split.get_surface_count():
				tris += split.surface_get_array_index_len(s)
			_check(tris == whole.surface_get_array_index_len(0), "%s keeps every triangle when the glove is split off" % part_name)
			if split.get_surface_count() > 1:
				gloved += split.surface_get_array_index_len(1) / 3
		_check(gloved > 200, "the glove covers the left hand (%d triangles)" % gloved)
	var w := look.shape_weights()
	_check(w.get("female") == 1.0 and w.get("thin") == 0.5 and w.get("old") == 0.25, "body shape weights: %s" % w)
	_check(w.get("nose_width_plus") == 0.4 and w.get("jaw_minus") == 0.3 and not w.has("jaw_plus"), "face shape weights: %s" % w)
	var odd := PlayerLook.from_dict({"hair": "mohawk", "height_cm": 400, "skin": "not a colour", "weight": -9})
	_check(odd.hair == "short" and odd.height_cm == PlayerLook.HEIGHT_MAX and odd.weight == -1.0, "bad values fall back")
	_check(PlayerLook.random(42).key() == PlayerLook.random(42).key(), "a computer golfer's look is the same every time")
	_check(PlayerLook.random(42).key() != PlayerLook.random(43).key(), "computer golfers look different")
	var hat := PlayerLook.new()
	hat.cap = true
	hat.hair = "afro"
	_check(not hat.wears_cap(), "no cap over an afro")

	var profiles := PlayerProfiles.new()
	_check(profiles.look_of("Zoe") == null, "no look before the creator")
	profiles.set_look("Zoe", look)
	_check(profiles.has_player("Zoe") and profiles.look_of("zoe ").key() == look.key(), "look kept with the profile")
	_check(profiles.rename("Zoe", "Zoë") and profiles.look_of("Zoë").key() == look.key() and not profiles.has_player("Zoe"),
		"renaming keeps the look")
	profiles.set_look("Ann", PlayerLook.new())
	_check(not profiles.rename("Zoë", "ann"), "can't rename onto another player")

	var parts := GolferParts.shared()
	_check(parts != null, "the look pack loads")
	if parts == null:
		return
	for style: String in PlayerLook.HAIR_STYLES:
		_check(style == "bald" or parts.has_part("Hair_" + style), "hair style %s in the pack" % style)
	for o: String in PlayerLook.OUTFITS:
		_check(parts.has_part("Top_" + o) and parts.has_part("Bottom_" + o), "outfit %s in the pack" % o)
	for entry: Array in PlayerLook.FACE:
		_check((parts.info.shapes as Dictionary).has(entry[0] + "_plus"), "face shape %s in the pack" % entry[0])
	var plain := parts.bake("Body", {})
	var shaped := parts.bake("Body", w)
	_check(plain != null and shaped != null and plain != shaped, "body baked plain and shaped")
	_check(parts.bake("Body", w) == shaped, "baked meshes are reused")
	var a: PackedVector3Array = plain.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var b: PackedVector3Array = shaped.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var moved := 0
	for i in a.size():
		if a[i].distance_to(b[i]) > 0.001:
			moved += 1
	_check(a.size() == b.size() and moved > a.size() / 2, "the shape moves the body (%d of %d)" % [moved, a.size()])
	_check(parts.standing_height(w) < parts.standing_height({}) - 0.05, "a woman's body is shorter before scaling")
	var shown := FreeGolfer.parts_for(look, parts.info)
	_check(shown.has("Top_shorts") and shown.has("Hair_ponytail") and shown.has("Cap") and not shown.has("Top_polo"),
		"the look's parts: %s" % shown)
	var legs := ""
	for part_name in shown:
		if part_name.begins_with("Body_") and not FreeGolfer.parts_for(PlayerLook.new(), parts.info).has(part_name):
			legs = part_name
	_check(not legs.is_empty(), "shorts show skin that trousers cover: %s" % parts.info.body_chunks)

	var golfer := FreeGolfer.create(look)
	_check(golfer != null, "the free golfer dresses for a look")
	if golfer == null:
		return
	root.add_child(golfer)
	var skeleton := golfer.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var head := skeleton.find_bone("head")
	var head_y := skeleton.get_bone_global_rest(head).origin.y
	_check(golfer.find_child("Hair_ponytail", true, false) != null, "the golfer has the look's hair")
	var model := golfer.get_child(0) as Node3D
	_check_near(model.scale.x * parts.standing_height(w), 1.68, 0.005, "scaled to the look's height")
	_check_near(model.position.z, FreeGolfer.BALL.z * (1.0 - model.scale.x), 1e-5, "scaled about the ball")
	golfer.apply_look(PlayerLook.new())
	_check(skeleton.get_bone_global_rest(head).origin.y > head_y + 0.05, "the skeleton fits the new shape")
	golfer.free()


## Hot-seat rounds through the real round: skins over the front nine for three
## players, and a match that can end early.
## The practice range: the ball comes back to the tee, nothing is scored,
## and the launch monitor reads every shot.
func _test_practice_range() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	var s := RoundSetup.new()
	s.practice = true
	_check(s.problem().is_empty(), "one person can practise")
	s.names = _strs(["Ann", "Bob"])
	s.teams = _ints([0, 1])
	s.computer = _ints([RoundSetup.HUMAN, RoundSetup.HUMAN])
	_check(not s.problem().is_empty(), "the range is for one person")
	s = RoundSetup.new()
	s.practice = true
	GolfRound.setup = s
	game.start_round()
	_check(game.monitor_panel != null, "the launch monitor is up")
	var tee: Vector3 = game.hole.tee
	for i in 6:
		var steps := 0
		while game.state != GolfRound.State.AIM or steps == 0:
			game.auto_play_step()
			steps += 1
			if steps > 10:
				break
		_check(game.state == GolfRound.State.AIM and game.ball_at.distance_to(tee) < 0.01, "shot %d: the ball is back on the tee" % i)
	_check(game.practice_session.readings.size() == 6, "six readings (%d)" % game.practice_session.readings.size())
	_check(game.card.holes_played() == 0, "nothing is scored")
	var r: LaunchMonitor.Reading = game.practice_session.readings[0]
	_check(r.ball_mph > 60.0 and r.ball_mph < 200.0, "ball speed %.0f mph" % r.ball_mph)
	_check(r.launch_deg > 2.0 and r.launch_deg < 40.0, "launch %.1f deg" % r.launch_deg)
	_check(r.back_rpm > 500.0, "back spin %.0f rpm" % r.back_rpm)
	_check(r.carry_yd > 50.0 and r.total_yd >= r.carry_yd - 1.0, "carry %.0f, total %.0f yd" % [r.carry_yd, r.total_yd])
	_check(r.descent_deg > 5.0 and r.descent_deg < 80.0, "descent %.0f deg" % r.descent_deg)
	_check(not game.practice_session.summary(r.club).is_empty(), "session summary")
	print("  range: %s" % game.practice_session.summary(r.club))
	GolfRound.setup = null


## The built-in practice ground: the range's targets are greens at their
## yardages, the tee line is wide and flat, and the putting green is big.
func _test_practice_ground() -> void:
	var course := PracticeGround.new().load_course(PracticeGround.PATH)
	_check(course.holes.size() == 2, "a range and a putting green")
	var range_hole := course.holes[PracticeGround.RANGE]
	var t := range_hole.terrain
	var last := 0.0
	for i in PracticeGround.TARGETS.size():
		var p := PracticeGround.target_position(t, i)
		var yards := Vector2(p.x, p.z).distance_to(Vector2.ZERO) / PracticeGround.YARD
		_check(t.surface_at(p.x, p.z) == Surface.Type.GREEN, "target %d is a green" % i)
		_check(absf(Vector2(0, p.z).length() / PracticeGround.YARD - PracticeGround.TARGETS[i][0]) < 0.5 and yards > last, "target %d at %d yd down the range" % [i, PracticeGround.TARGETS[i][0]])
		var edge := p + Vector3(PracticeGround.target_radius(i) + 0.7, 0, 0)
		# The furthest is the terrain's own green, a blob shape: no exact edge.
		if i < PracticeGround.TARGETS.size() - 1:
			_check(t.surface_at(edge.x, edge.z) == Surface.Type.FRINGE, "target %d has a collar" % i)
		last = yards
	for x in [-30.0, -3.0, 0.0, 3.0, 30.0]:
		_check(t.surface_at(x, 0.0) == Surface.Type.TEE, "tee line at x %.0f" % x)
		_check(absf(t.height_at(x, 0.0) - t.height_at(0.0, 0.0)) < 0.25, "tee line level at x %.0f" % x)
	_check(t.surface_at(40.0, 120.0) == Surface.Type.FAIRWAY, "the field is mown")
	_check(range_hole.aim_point(range_hole.tee, 125.0).distance_to(PracticeGround.target_position(t, 3)) < 0.1, "a 125 m club aims at the 125 yd target")
	var green := course.holes[PracticeGround.PUTTING_GREEN]
	var pr := PuttingPractice.new(3)
	pr.setup(green)
	_check(pr.cups.size() == PuttingPractice.MAX_CUPS, "six cups on the practice green (%d)" % pr.cups.size())
	var dressing := RangeDressing.build(range_hole, GraphicsSettings.Quality.MEDIUM, range_hole.tee)
	var balls := dressing.find_child("RangeBalls", true, false) as MultiMeshInstance3D
	_check(balls != null and balls.multimesh.instance_count > 400, "ball pyramids and range balls in one draw")
	_check(dressing.find_child("Yardage150", true, false) != null, "a 150 yard board")
	dressing.free()


## The target game: points by target and bullseye, the last balls double,
## and a bucket ends after its balls.
func _test_range_game() -> void:
	var targets: Array[Vector3] = [Vector3(0, 50, 5), Vector3(10, 100, 8)]
	var g := RangeGame.new(targets)
	_check(g.points_at(Vector2(0, 50))[0] == RangeGame.POINTS[0] * 2, "bullseye doubles")
	_check(g.points_at(Vector2(4, 50))[0] == RangeGame.POINTS[0], "on the green")
	_check(g.points_at(Vector2(30, 30))[0] == 0, "a miss")
	_check(g.add_shot(Vector3(20, 0, 20), Vector3(10, 0, 96)) == RangeGame.POINTS[1], "rolled onto a target")
	_check(g.add_shot(Vector3(4, 0, 50), Vector3(30, 0, 70)) == RangeGame.POINTS[0], "pitched on and ran off")
	for _i in RangeGame.BALLS - 3:
		g.add_shot(Vector3(40, 0, 10), Vector3(40, 0, 10))
	_check(not g.finished(), "one ball left")
	_check(g.add_shot(Vector3(0, 0, 50), Vector3(0, 0, 50)) == RangeGame.POINTS[0] * 4, "a bullseye with the last ball")
	_check(g.finished() and g.best == g.score and g.status().contains("Bucket done"), "bucket done")
	g.add_shot(Vector3(40, 0, 10), Vector3(40, 0, 10))
	_check(g.ball == 1 and g.score == 0 and g.best > 0, "the next ball starts a new bucket")


func _test_practice_ground_round() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	var s := RoundSetup.new()
	s.practice = true
	s.facility = true
	s.target_game = true
	GolfRound.setup = s
	game.start_round()
	_check(game.course.course_name == "Practice Ground" and game.holes.size() == 1, "the range")
	_check(game.range_game != null and game.monitor_panel != null, "target game and launch monitor")
	_check(game.hole_root.find_child("RangeDressing", true, false) != null, "the range is dressed")
	_check(game.gallery == null, "no gallery on the range")
	var tee: Vector3 = game.hole.tee
	for i in 3:
		var steps := 0
		while game.state != GolfRound.State.AIM or steps == 0:
			game.auto_play_step()
			steps += 1
			if steps > 10:
				break
		_check(game.state == GolfRound.State.AIM and game.ball_at.distance_to(tee) < 0.01, "range ball %d back on the tee" % i)
	_check(game.range_game.ball == 3, "three balls of the bucket (%d)" % game.range_game.ball)
	print("  target game: %s" % game.range_game.status())
	s = RoundSetup.new()
	s.putting = true
	s.facility = true
	GolfRound.setup = s
	game.start_round()
	_check(game.holes.size() == 1 and game.hole.number == 2 and game.practice != null, "the practice putting green")
	_check(game.lie == Surface.Type.GREEN, "ball on the practice green")
	GolfRound.setup = null


## Gimmes: short putts are conceded for a stroke, and the round still
## replays to the same card.
func _test_gimmes() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	game.graphics.gimme = 3
	GolfRound.setup = RoundSetup.new()
	game.start_round()
	var steps := 0
	while game.state != GolfRound.State.ROUND_DONE and steps < 600:
		game.auto_play_step()
		steps += 1
	game.graphics.gimme = 0
	_check(game.state == GolfRound.State.ROUND_DONE, "round with gimmes finishes")
	var gimmes := 0
	for d in game.record.drops:
		if d.get("gimme", false):
			gimmes += 1
	_check(gimmes >= 1, "some putts were conceded (%d)" % gimmes)
	var ok := RoundReplay.verify(game.record, game.shot_model, game.clubs, game.holes)
	_check(ok.ok and ok.cards_checked, "a round with gimmes replays: %s" % [ok.errors])
	print("  gimmes: %d, card %s" % [gimmes, str(game.card.strokes)])
	GolfRound.setup = null


## OpenConnect: messages split from a stream, read into a launch, flown the
## right way, sent over a real socket, and played and replayed in a round.
func _test_launch_monitor_input() -> void:
	var shot_msg := {"DeviceID": "Test LM", "Units": "Yards", "ShotNumber": 1, "APIversion": "1",
		"BallData": {"Speed": 120.0, "SpinAxis": 4.0, "TotalSpin": 6500.0, "HLA": 2.0, "VLA": 17.0},
		"ShotDataOptions": {"ContainsBallData": true, "IsHeartBeat": false}}
	var beat := {"DeviceID": "Test LM", "ShotDataOptions": {"ContainsBallData": false, "IsHeartBeat": true}}
	var text := JSON.stringify(beat) + JSON.stringify(shot_msg)
	var split := OpenConnect.split_messages(text.substr(0, text.length() - 5))
	_check((split[0] as Array).size() == 1 and (split[1] as String).length() > 0, "a part message waits for the rest")
	split = OpenConnect.split_messages(split[1] + text.substr(text.length() - 5))
	_check((split[0] as Array).size() == 1 and (split[1] as String).is_empty(), "then it completes")
	_check(OpenConnect.launch_of(beat) == null, "heartbeats are not shots")
	var l := OpenConnect.launch_of(split[0][0])
	_check(l != null and l.speed_mph == 120.0 and l.vla_deg == 17.0 and l.total_rpm == 6500.0, "ball data read")
	var bs := {"BallData": {"Speed": 100.0, "BackSpin": 3000.0, "SideSpin": -400.0, "HLA": 0.0, "VLA": 20.0}}
	var l2 := OpenConnect.launch_of(bs)
	_check(l2 != null and absf(l2.total_rpm - Vector2(3000, 400).length()) < 0.01 and l2.axis_deg < 0.0, "back and side spin read")
	# HLA right starts it right (-x); a positive spin axis curves it further right.
	var fairway := FlatTerrain.new(Surface.Type.FAIRWAY)
	var right := BallPhysics.simulate_shot(OpenConnect.ball_state(l, 0.0), fairway)
	var start := OpenConnect.ball_state(l, 0.0)
	_check(start.velocity.x < 0.0, "HLA right starts right")
	_check(right.rest.x < start.velocity.x / start.velocity.z * right.rest.z, "a positive spin axis curves right")
	_check_near(start.velocity.length(), 120.0 * OpenConnect.MPS_PER_MPH, 1e-4, "ball speed")
	var straight := OpenConnect.Launch.from_array([120.0, 17.0, 0.0, 6500.0, 0.0])
	var carry := BallPhysics.simulate_shot(OpenConnect.ball_state(straight, 0.0), fairway).carry_m * 1.0936
	_check(carry > 140.0 and carry < 185.0, "a 120 mph 7-iron-like launch carries %.0f yd" % carry)
	# Over a socket.
	var server := OpenConnectServer.new()
	root.add_child(server)
	_check(server.start(19210), "server listens")
	var got: Array = []
	server.shot_received.connect(func(x: OpenConnect.Launch) -> void: got.append(x))
	var client := StreamPeerTCP.new()
	client.connect_to_host("127.0.0.1", 19210)
	var reply := ""
	for _i in 200:
		client.poll()
		server._process(0.0)
		if client.get_status() == StreamPeerTCP.STATUS_CONNECTED and got.is_empty() and reply.is_empty():
			client.put_data(JSON.stringify(shot_msg).to_utf8_buffer())
		if client.get_available_bytes() > 0:
			reply += (client.get_partial_data(client.get_available_bytes())[1] as PackedByteArray).get_string_from_utf8()
		if not got.is_empty() and reply.contains("200"):
			break
		OS.delay_msec(5)
	_check(got.size() == 1, "the shot came over the socket")
	_check(reply.contains("\"Code\":200"), "and was answered: %s" % reply)
	client.disconnect_from_host()
	server.stop()
	server.queue_free()
	# In a round: played as measured, recorded, and replayed.
	var game := _game
	if not game.is_node_ready():
		return
	GolfRound.setup = RoundSetup.new()
	game.start_round()
	game.camera.end_flyover()
	game._on_monitor_shot(OpenConnect.Launch.from_array([150.0, 11.0, 0.0, 2800.0, 0.0]))
	_check(game.state == GolfRound.State.FLIGHT, "the monitor's shot is in the air")
	var rec: ShotRecord = game.record.shots.back()
	_check(rec.monitor.size() == 5 and ShotRecord.from_dict(rec.to_dict()).monitor == rec.monitor, "recorded as measured")
	var ok := RoundReplay.verify(game.record, game.shot_model, game.clubs, game.holes)
	_check(ok.ok and ok.checked == 1, "the monitor's shot replays: %s" % [ok.errors])
	GolfRound.setup = null


## Mulligans: the shot is taken again from the same spot, the card doesn't
## count it, and the round still replays to the same card.
func _test_glass_ui() -> void:
	_check(Glass.spring(0.0) == 0.0 and Glass.spring(1.0) == 1.0, "the spring starts at 0 and settles at 1")
	var peak := 0.0
	for i in 101:
		peak = maxf(peak, Glass.spring(i / 100.0))
	_check(peak > 1.0 and peak < 1.15, "and overshoots a touch (%.3f)" % peak)
	GlassTheme.install()
	var d := ThemeDB.get_default_theme()
	var pill := d.get_stylebox("normal", "Button") as StyleBoxFlat
	_check(pill != null and pill.corner_radius_top_left >= 20, "buttons are pills")
	_check(d.default_font is FontVariation, "the theme's type is Inter")
	var p := PanelContainer.new()
	MenuStyle.panel(p)
	var style := p.get_theme_stylebox("panel") as StyleBoxFlat
	_check(style != null and style.corner_radius_top_left == Glass.RADIUS and style.bg_color.a < 0.8, "menu panels are rounded glass")
	p.free()
	Glass.allow_blur = false
	_check(not Glass.blurs(), "Low quality: no live blur")
	Glass.allow_blur = true
	# The HUD's meter and wind dial: glass in Broadcast, nothing behind the
	# classic ones.
	var wind := WindIndicator.new()
	wind.size = Vector2(90, 112)
	root.add_child(wind)
	var shapes := wind._modern_shapes()
	_check(shapes.size() == 2 and is_equal_approx(shapes[0].size.x, shapes[0].size.y)
			and shapes[1].position.y > shapes[0].end.y, "the wind dial is a disc with the speed pill under it")
	wind.modern = true
	wind.update_glass()
	_check(wind._glass.panel_count() == 2, "both on glass")
	wind.free()
	var meter := SwingMeter.new()
	meter.size = SwingMeter.MODERN_SIZE
	root.add_child(meter)
	meter.modern = true
	meter.update_glass()
	_check(meter._glass.panel_count() == 1, "the modern meter sits on glass")
	meter.modern = false
	meter.update_glass()
	_check(meter._glass.panel_count() == 0 and not meter._glass.visible, "the classic arc doesn't")
	meter.free()


func _test_click_aim() -> void:
	var flat := FlatTerrain.new(Surface.Type.FAIRWAY, 2.0)
	var hit: Variant = ClickAim.ray_ground(flat, Vector3(0, 12, 0), Vector3(0, -1, 1))
	_check(hit is Vector3 and (hit as Vector3).distance_to(Vector3(0, 2, 10)) < 0.05, "the click lands on the ground: %s" % [hit])
	_check(ClickAim.ray_ground(flat, Vector3(0, 12, 0), Vector3(0, 0.2, 1)) == null, "a click on the sky aims nowhere")
	_check(ClickAim.ray_ground(flat, Vector3(0, 1, 0), Vector3(0, -1, 1)) == null, "a camera under the ground aims nowhere")
	var reaches: Array[float] = [230.0, 200.0, 150.0, 100.0, -1.0]
	_check(ClickAim.club_for(reaches, 140.0) == 2 and ClickAim.club_for(reaches, 300.0) == 0
			and ClickAim.club_for(reaches, 10.0) == 3, "the shortest club that gets there, never the putter")
	_check(absf(RoundCamera.glide_step(1.0 / 30.0) - (1.0 - pow(1.0 - RoundCamera.glide_step(1.0 / 60.0), 2.0))) < 1e-5 and RoundCamera.glide_step(0.0) == 0.0,
		"the aim view's glide is the same at 30 and 60 frames a second")
	_check(RotateHint.upright(Vector2(860, 1864)) and not RotateHint.upright(Vector2(1864, 860)) and not RotateHint.upright(Vector2(1024, 1100)),
		"a phone held upright asks to be turned; landscape and square windows don't")
	_check(GolfRound.touch_aim_is_tap(3.0, 120) and not GolfRound.touch_aim_is_tap(60.0, 120) and not GolfRound.touch_aim_is_tap(3.0, 900),
		"a finger aims only with a quick tap that stays put, not a held press or a swipe")
	_check(ClickAim.drag_turn_deg(100.0, false, false) < 0.0 and absf(ClickAim.drag_turn_deg(100.0, false, false) + 4.0) < 0.001,
			"dragging right 100 px turns the aim 4 degrees right")
	_check(absf(ClickAim.drag_turn_deg(-100.0, true, false) - 1.5) < 0.001
			and absf(ClickAim.drag_turn_deg(-100.0, true, true) - 0.375) < 0.001, "putts turn finer, and Shift finer still")
	var game := _game
	if not game.is_node_ready():
		return
	GolfRound.setup = RoundSetup.new()
	game.start_round()
	_check(game.state == GolfRound.State.AIM, "aiming on the first tee")
	var spot: Vector3 = game.ball_at + Vector3(-60, 0, 120)
	game.aim_at(spot)
	_check(absf(game.aim_deg - rad_to_deg(atan2(-60.0, 120.0))) < 0.01, "aimed at the clicked spot (%.1f)" % game.aim_deg)
	var reach: float = game._club_reach()
	var club: Club = game.clubs[game.club_index]
	_check(reach >= 134.0 and not club.is_putter, "a club that reaches it: %s, %.0f m" % [club.full_name, reach])
	if game.club_index + 1 < game.clubs.size() and not game.clubs[game.club_index + 1].is_putter:
		game.club_index += 1
		_check(game._club_reach() < 134.0, "and the shortest one")
	# The Tour hole map: a click on it is a spot on the course.
	var map := HoleMap.build(game.hole)
	var pin := Vector2(game.hole.pin.x, game.hole.pin.z)
	_check(map.from_px(map.to_px_2d(pin)).distance_to(pin) < 0.01, "map pixels turn back into the same course spot")
	var tg := TourGraphics.new()
	tg.size = Vector2(1280, 720)
	tg.set_map(map, [], game.ball_at, true)
	var r := tg.map_rect()
	var at_pin: Variant = tg.map_spot(r.position + map.to_px_2d(pin) * TourGraphics.MAP_SCALE)
	_check(at_pin is Vector2 and (at_pin as Vector2).distance_to(pin) < 0.5, "a click on the map's pin aims at the pin: %s" % [at_pin])
	_check(tg.map_spot(r.position - Vector2(10, 10)) == null, "a click beside the map isn't on it")
	tg.set_map(map, [], game.ball_at, false)
	_check(tg.map_spot(r.get_center()) == null, "nor is one while the map is hidden")
	tg.free()
	GolfRound.setup = null


## Round setup's conditions: the wind and greens hold for the round, are
## recorded, and the round replays on them whatever the player's settings.
func _test_round_conditions() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("round", "green_firmness", 2)
	cfg.set_value("round", "green_speed", 0)
	cfg.set_value("round", "wind_level", 3)
	var path := "user://conditions_test.cfg"
	cfg.save(path)
	var saved := RoundSetup.load_saved(path)
	_check(saved.green_firmness == 2 and saved.green_speed == 0 and saved.wind_level == 3, "the setup's conditions are saved")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var msg := OnlineRound.setup_message(saved, 5, 3, [0], "")
	var back := OnlineRound.setup_from(msg)
	_check(back != null and back.green_firmness == 2 and back.green_speed == 0, "an online round sends its greens")
	var game := _game
	if not game.is_node_ready():
		return
	var setup := RoundSetup.new()
	setup.green_firmness = LinksGround.GreenFirmness.FIRM
	setup.green_speed = LinksGround.GreenSpeed.FAST
	setup.wind_level = Wind.Level.OFF
	GolfRound.setup = setup
	game.start_round()
	_check(game.record.green_firmness == LinksGround.GreenFirmness.FIRM and game.record.green_speed == LinksGround.GreenSpeed.FAST
			and game.wind.level == Wind.Level.OFF, "the round plays the setup's conditions")
	var firm_fast := LinksGround.green_for(LinksGround.GreenFirmness.FIRM, LinksGround.GreenSpeed.FAST)
	_check(LinksGround.greens != null and is_equal_approx(LinksGround.greens.restitution, firm_fast.restitution)
			and is_equal_approx(LinksGround.greens.roll_resistance, firm_fast.roll_resistance), "on firm, fast greens")
	# Changing the settings mid-round doesn't change the round's greens.
	game._apply_graphics()
	_check(is_equal_approx(LinksGround.greens.roll_resistance, firm_fast.roll_resistance), "and they hold for the round")
	var steps := 0
	while game.state != GolfRound.State.ROUND_DONE and steps < 800:
		game.auto_play_step()
		steps += 1
	LinksGround.set_greens(LinksGround.GreenFirmness.SOFT, LinksGround.GreenSpeed.SLOW)
	var ok := RoundReplay.verify(game.record, game.shot_model, game.clubs, game.holes)
	_check(ok.ok, "the round replays on its own greens: %s" % [ok.errors])
	_check(is_equal_approx(LinksGround.greens.roll_resistance, LinksGround.green_for(0, 0).roll_resistance), "and the game's greens come back after")
	LinksGround.set_greens(game.graphics.green_firmness, game.graphics.green_speed)
	GolfRound.setup = null


func _test_pick_up() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	game.graphics.pickup = 1
	GolfRound.setup = RoundSetup.new()
	game.start_round()
	var steps := 0
	while game.state != GolfRound.State.ROUND_DONE and steps < 800:
		_check(game.strokes <= GolfRound.MAX_STROKES, "never past the limit")
		game.auto_play_step()
		steps += 1
	game.graphics.pickup = 0
	_check(game.state == GolfRound.State.ROUND_DONE, "round with pick-ups finishes")
	var ok := RoundReplay.verify(game.record, game.shot_model, game.clubs, game.holes)
	_check(ok.ok and ok.cards_checked, "a round with pick-ups replays: %s" % [ok.errors])
	GolfRound.setup = null


func _test_mulligans() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	game.graphics.mulligans = 2
	GolfRound.setup = RoundSetup.new()
	game.start_round()
	var taken := 0
	var steps := 0
	while game.state != GolfRound.State.ROUND_DONE and steps < 800:
		if game.state == GolfRound.State.SHOT_RESULT and game._can_mulligan() and game.hole_index % 2 == 0:
			var from: Vector3 = game._undo.from
			var before: int = game._undo.strokes
			game._take_mulligan()
			taken += 1
			_check(game.state == GolfRound.State.AIM and game.ball_at == from and game.strokes == before, "mulligan %d back where it was" % taken)
			_check(not game._can_mulligan(), "one per hole")
		game.auto_play_step()
		steps += 1
	game.graphics.mulligans = 0
	_check(game.state == GolfRound.State.ROUND_DONE, "round with mulligans finishes")
	_check(taken >= 3, "mulligans taken (%d)" % taken)
	var marked := 0
	for r in game.record.shots:
		marked += 1 if r.mulligan else 0
	_check(marked == taken, "mulligans marked in the record")
	var ok := RoundReplay.verify(game.record, game.shot_model, game.clubs, game.holes)
	_check(ok.ok and ok.cards_checked, "a round with mulligans replays: %s" % [ok.errors])
	print("  mulligans: %d, card %s" % [taken, str(game.card.strokes)])
	GolfRound.setup = null


func _test_multiplayer_rounds() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	var s := RoundSetup.new()
	s.names = _strs(["Ann", "Bob", "Cy"])
	s.teams = _ints([0, 1, 0])
	s.mode = GameModes.Mode.SKINS
	GolfRound.setup = s
	game.start_round()
	_check(game.players.size() == 3, "three players")
	_check(game.honour == _ints([0, 1, 2]), "first hole in player order")
	_check(not game.hud.hand_over.visible, "no hand-over before the first shot")
	var steps := 0
	var hand_overs := 0
	while game.state != GolfRound.State.ROUND_DONE and steps < 2000:
		game.auto_play_step()
		steps += 1
		if game.hud.hand_over.visible:
			hand_overs += 1
			_check(game.state == GolfRound.State.AIM, "the hand-over waits on a person's shot")
	_check(game.state == GolfRound.State.ROUND_DONE, "skins round finishes")
	_check(hand_overs >= game.holes.size() * 2, "the controls are handed over between people (%d)" % hand_overs)
	var won := 0
	var sk := GameModes.skins(game.scoring.strokes_table())
	for i in 3:
		_check(game.scoring.cards[i].holes_played() == game.holes.size(), "player %d played every hole" % i)
		won += sk.skins[i]
	_check(won + sk.carried == game.holes.size(), "every skin is won or carried")
	print("  skins: %s" % game.scoring.status_text())

	s = RoundSetup.new()
	s.names = _strs(["Ann", "Bob"])
	s.teams = _ints([0, 1])
	s.mode = GameModes.Mode.MATCH
	s.holes = RoundSetup.Holes.FRONT_NINE
	GolfRound.setup = s
	game.start_round()
	steps = 0
	while game.state != GolfRound.State.ROUND_DONE and steps < 2000:
		game.auto_play_step()
		steps += 1
	_check(game.state == GolfRound.State.ROUND_DONE, "match finishes")
	var m := game.scoring.match_status()
	_check(m.finished, "match is decided at the end: %s" % m)
	print("  match: %s after %d holes" % [game.scoring.winner_text(), m.played])
	GolfRound.setup = null


## Computer golfers through the real round: a tour pro and a weekend golfer
## play nine holes on their own, then a person (the test's auto-play) plays a
## match against a club golfer.
func _test_computer_opponents() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	var s := RoundSetup.new()
	s.names = _strs(["Pro", "Hacker"])
	s.teams = _ints([0, 1])
	s.computer = _ints([OpponentSkill.Level.TOUR, OpponentSkill.Level.BEGINNER])
	GolfRound.setup = s
	game.start_round()
	_check(game.state == GolfRound.State.COMPUTER, "a computer golfer is on the tee")
	var started := Time.get_ticks_msec()
	var steps := 0
	var pro_log := PackedStringArray()
	var was_done := false
	while game.state != GolfRound.State.ROUND_DONE and steps < 2000:
		game.auto_play_step()
		steps += 1
		var done := game.state == GolfRound.State.HOLE_DONE or game.state == GolfRound.State.ROUND_DONE
		if done and not was_done:
			# Every shot the tour pro played, hole by hole.
			pro_log.append("hole %d (par %d): %d" % [game.hole.number, game.hole.par, game.players[0].strokes])
			for line in game.shot_log:
				if line.begins_with("Pro"):
					pro_log.append("  " + line)
		was_done = done
	_check(game.state == GolfRound.State.ROUND_DONE, "computer round finishes")
	print("  the tour pro's round:\n    " + "\n    ".join(pro_log))
	var pro := game.scoring.cards[0]
	var hacker := game.scoring.cards[1]
	_check(pro.holes_played() == game.holes.size() and hacker.holes_played() == game.holes.size(), "both played every hole")
	print("  tour pro %s: %d (%s)   weekend golfer %s: %d (%s)   %.1f s" % [
		pro.strokes, pro.total_strokes(), Scorecard.format_to_par(pro.to_par()),
		hacker.strokes, hacker.total_strokes(), Scorecard.format_to_par(hacker.to_par()),
		(Time.get_ticks_msec() - started) / 1000.0])
	_check(pro.total_strokes() < hacker.total_strokes(), "the tour pro beats the weekend golfer")
	_check(pro.to_par() <= 6, "the tour pro plays near par (%s)" % Scorecard.format_to_par(pro.to_par()))

	s = RoundSetup.new()
	s.names = _strs(["Ann", "Club"])
	s.teams = _ints([0, 1])
	s.computer = _ints([RoundSetup.HUMAN, OpponentSkill.Level.CLUB])
	s.mode = GameModes.Mode.MATCH
	GolfRound.setup = s
	game.start_round()
	_check(game.state == GolfRound.State.AIM, "the person tees off first")
	steps = 0
	var computer_turns := 0
	while game.state != GolfRound.State.ROUND_DONE and steps < 2000:
		if game.state == GolfRound.State.COMPUTER:
			computer_turns += 1
			_check(game.current == 1, "only the computer seat plays itself")
		_check(not game.hud.hand_over.visible, "one person against the computer needs no hand-over")
		game.auto_play_step()
		steps += 1
	_check(game.state == GolfRound.State.ROUND_DONE and computer_turns > 0, "match against the computer finishes")
	print("  match: %s" % game.scoring.winner_text())
	GolfRound.setup = null


## Scramble and alternate shot through the real round, with people (the
## test's auto-play) and computer golfers on both teams.
func _test_team_ball_modes() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	for mode: int in [GameModes.Mode.SCRAMBLE, GameModes.Mode.ALTERNATE_SHOT]:
		var mode_name: String = GameModes.MODE_NAMES[mode]
		var s := RoundSetup.new()
		s.names = _strs(["Ann", "Bob", "Cy", "Di"])
		s.teams = _ints([0, 1, 0, 1])
		s.computer = _ints([RoundSetup.HUMAN, RoundSetup.HUMAN, OpponentSkill.Level.TOUR, OpponentSkill.Level.CLUB])
		s.holes = RoundSetup.Holes.FRONT_NINE
		s.mode = mode as GameModes.Mode
		GolfRound.setup = s
		game.start_round()
		_check(game.ball_of == _ints([0, 1, 0, 1]), "%s: one ball per team" % mode_name)
		_check(game.honour == _ints([0, 1]), "%s: teams tee off in order" % mode_name)
		var hitters := {}
		var steps := 0
		while game.state != GolfRound.State.ROUND_DONE and steps < 3000:
			if game.state == GolfRound.State.AIM or game.state == GolfRound.State.COMPUTER:
				_check(game.current == 0 or game.current == 1, "%s: only the team balls are played" % mode_name)
				_check(game.ball_of[game.shooter] == game.current, "%s: the shooter is on the ball's team" % mode_name)
				hitters[game.shooter] = true
			game.auto_play_step()
			steps += 1
		_check(game.state == GolfRound.State.ROUND_DONE, "%s round finishes" % mode_name)
		_check(hitters.size() == 4, "%s: everyone hit: %s" % [mode_name, hitters.keys()])
		for t in 2:
			var members := game.scoring.team_members(t)
			_check(game.scoring.cards[members[0]].strokes == game.scoring.cards[members[1]].strokes, "%s: partners share the team score" % mode_name)
			_check(game.scoring.cards[members[0]].holes_played() == game.holes.size(), "%s: team %d played every hole" % [mode_name, t])
		print("  %s: %s" % [mode_name.to_lower(), game.scoring.winner_text()])
	GolfRound.setup = null


## Drops in the team modes: a partner's water ball in a scramble doesn't move
## the team's ball, and a person choosing the drop is asked even when the
## team's ball belongs to a computer partner.
func _test_team_drops() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	var s := RoundSetup.new()
	s.names = _strs(["Ann", "Bob", "Cy", "Di"])
	s.teams = _ints([0, 1, 0, 1])
	s.computer = _ints([RoundSetup.HUMAN, RoundSetup.HUMAN, OpponentSkill.Level.TOUR, OpponentSkill.Level.CLUB])
	s.mode = GameModes.Mode.SCRAMBLE
	GolfRound.setup = s
	game.start_round()
	var tee := game.ball_at
	_check(game.state == GolfRound.State.AIM and game.current == 0 and game.shooter == 0, "scramble: Ann tees off first")
	var wet := ShotResult.new()
	wet.outcome = ShotResult.Outcome.WATER
	wet.rest = tee + Vector3(0.0, -1.0, 150.0)
	wet.first_landing = wet.rest
	wet.time_s = 5.0
	wet.add_sample(0.0, tee)
	wet.add_sample(5.0, wet.rest)
	game.shot = wet
	game.shot_from = tee
	game.players[0].shots += 1
	game._complete_flight()
	_check(not game._drop_pending, "scramble: no drop left pending for a partner's water ball")
	_check(game.ball_at.distance_to(tee) < 0.01, "scramble: the partner plays from the tee")
	var best: Dictionary = game.players[0].round_best
	_check(int(best.get("add", 0)) == 2, "scramble: the water ball counts its penalty")
	_check((best.get("at", wet.rest) as Vector3).distance_to(wet.rest) > 1.0, "scramble: the water ball is kept where it was dropped")
	game._after_result()
	_check(game.state == GolfRound.State.COMPUTER and game.shooter == 2 and game.ball_at.distance_to(tee) < 0.01, "scramble: Cy hits from the tee next")

	# A computer owns the team ball; its human partner chooses their own drop.
	s.computer = _ints([OpponentSkill.Level.TOUR, RoundSetup.HUMAN, RoundSetup.HUMAN, OpponentSkill.Level.CLUB])
	GolfRound.setup = s
	game.start_round()
	var steps := 0
	while not (game.state == GolfRound.State.AIM and game.shooter == 2) and steps < 20:
		game.auto_play_step()
		steps += 1
	_check(game.state == GolfRound.State.AIM and game.current == 0 and game.shooter == 2, "scramble: Cy aims the computer-owned team ball")
	game._water_entry = game.ball_at
	game._begin_drop(DropRules.Reason.WATER)
	_check(game.state == GolfRound.State.DROP, "a person picks their drop on a computer partner's ball")
	game._process(0.0)
	_check(not game.hud.meter.visible, "drop: the meter is hidden under the drop options")
	_check(BroadcastOverlay.caption_height(4) > BroadcastOverlay.caption_height(1) + 60.0, "drop: broadcast caption stacks the options")
	var card_overlay := BroadcastOverlay.new()
	card_overlay.hole_card({"number": 1, "par": 4, "yards": 400, "name": "Test"}, null)
	card_overlay._process(1.0)
	_check(card_overlay.hole_card_showing(), "hole card: shows before the tee shot")
	card_overlay.end_hole_card()
	card_overlay._process(BroadcastOverlay.HOLE_CARD_FADE + 0.05)
	_check(not card_overlay.hole_card_showing(), "hole card: fades out once the player swings")
	card_overlay.free()
	game._finish_drop()
	game._process(0.0)
	_check(game.hud.meter.visible or game.hud.mouse_meter, "drop: the swing's meter is back after the drop")
	GolfRound.setup = null


## The first tee of the placeholder course: the driver comes out, and the
## camera can see where the shot is aimed.
func _test_tee_view() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	GolfRound.setup = null
	game.start_round()
	if game.camera.flying():
		game.camera.end_flyover()
	_check(game.lie == Surface.Type.TEE and game.hole.par >= 4, "tee view: a par 4 or 5 tee")
	_check(game.club_index == 0, "tee view: the driver off the tee, not %s" % game.clubs[game.club_index].full_name)
	var reach := game._flat_distance(game.ball_at, game._aim_target())
	var far := game.ball_at + game._aim_dir() * reach
	var target := Vector3(far.x, game.hole.terrain.height_at(far.x, far.z) + 1.0, far.z)
	var cam: RoundCamera = game.camera
	# Links always shows the golfer and ball at address: the camera stays
	# close, and the real camera (not just its planned pose) has them in view.
	var rise := cam._aim_pos.y - game.ball_at.y
	var back := Vector2(cam._aim_pos.x - game.ball_at.x, cam._aim_pos.z - game.ball_at.z).length()
	_check(rise < 8.0 and back < 10.0, "tee view: the camera stays near the golfer (%.1f m up, %.1f m back)" % [rise, back])
	var forward := (cam._aim_look - cam._aim_pos).normalized()
	var half := deg_to_rad(minf(cam.fov, RoundCamera.AIM_FRAME_FOV)) * 0.5
	_check(forward.angle_to((game.ball_at - cam._aim_pos).normalized()) < half * 0.9, "tee view: the ball is in frame")
	_check(forward.angle_to((game.golfer.global_position + Vector3.UP * 1.6 - cam._aim_pos).normalized()) < half, "tee view: the golfer's head is in frame")
	_check(cam.global_position.distance_to(cam._aim_pos) < 0.01, "tee view: the camera is at its aim pose (%s, not %s)" % [cam._aim_pos, cam.global_position])
	_check(cam.is_position_in_frustum(game.ball_at + Vector3.UP * 0.1), "tee view: the ball is inside the camera's frustum")
	var seen := RoundCamera.sight_clear(game.hole.terrain, cam._aim_pos, target)
	print("  tee view: %.1f m up, %.1f m back, target %.0f m %s" % [rise, back, reach, "in sight" if seen else "behind the rise"])


## Links 2003's CLUBDIST table (made up here: the real one is the
## player's): feet at every second point of power from 2, read the way the
## game reads it, and the reach a Links club shows comes from it.
func _test_club_distance_table() -> void:
	var bytes := PackedByteArray()
	bytes.resize(ClubDistances.HEADER_BYTES + ClubDistances.CLUBS * ClubDistances.STEPS * 2)
	for c in ClubDistances.CLUBS:
		for k in ClubDistances.STEPS:
			bytes.encode_u16(ClubDistances.HEADER_BYTES + 2 * (c * ClubDistances.STEPS + k), (k + 1) * (20 - c))
	var t := ClubDistances.parse(bytes)
	_check(t != null, "the table parses")
	if t == null:
		return
	_check_near(t.total_m(0, 112.0), 56 * 20 * 0.3048, 1e-6, "the driver at 112 points is its 56th value, in feet")
	_check_near(t.total_m(0, 113.0), 56.5 * 20 * 0.3048, 1e-6, "between steps in a straight line")
	_check_near(t.total_m(0, 1.0), 10 * 0.3048, 1e-6, "below the first step from nothing")
	_check(t.rating_for(0, 56 * 20 * 0.3048) == 112 and t.rating_for(0, 56 * 20 * 0.3048 + 0.01) == 114, "the rating for a distance is the first step that reaches it")
	var falling := bytes.duplicate()
	falling.encode_u16(ClubDistances.HEADER_BYTES + 2 * 5, 0)
	_check(ClubDistances.parse(falling) == null and ClubDistances.parse(PackedByteArray([1, 2])) == null, "a short or falling table is refused")
	var dip := bytes.duplicate()
	# The disc's own lob wedge row dips a little (275 then 272 ft): kept.
	dip.encode_u16(ClubDistances.HEADER_BYTES + 2 * (18 * ClubDistances.STEPS + 45), 44 * 2 - 1)
	_check(ClubDistances.parse(dip) != null, "a small dip is the game's own and kept")
	var model := LinksShotModel.new(null, LinksLaunch.new())
	var driver: Club = Club.standard_set()[0]
	_check_near(model.reach_scale(driver), 1.12, 1e-6, "without the table the reach scales by the rating")
	model.distances = t
	_check_near(driver.total_m * model.reach_scale(driver), t.total_m(0, 112.0), 1e-4, "with it the driver reaches the table's total")
	_check((model.fresh() as LinksShotModel).distances == t, "a fresh model keeps the table")


## Settings > Hitting distance (PlayerPower): with the stand-in physics
## each profile's full swings go its totals and the reach shown matches;
## with Links 2003's it sets the club's rating the way the game's own club
## distance setting does; Classic changes nothing; computer golfers and
## records keep their own.
func _test_player_power() -> void:
	var fairway := FlatTerrain.new(Surface.Type.FAIRWAY)
	var model := StandardShotModel.new()
	for profile: int in PlayerPower.TOTAL_YD:
		model.power_profile = profile
		for c in Club.standard_set():
			if c.is_putter:
				continue
			var want := PlayerPower.total_m(profile, c)
			var r := model.simulate(model.launch(c, 1.0, 0.0, 0.0, Surface.Type.FAIRWAY, Vector3.ZERO), fairway, Vector3(0, 0, -100))
			_check_near(r.total_m, want, want * 0.01, "%s %s total" % [PlayerPower.NAMES[profile], c.short_name])
			_check_near(c.total_m * model.reach_scale(c), want, 1e-3, "%s %s reach" % [PlayerPower.NAMES[profile], c.short_name])
	var driver: Club = Club.standard_set()[0]
	var putter: Club = Club.standard_set()[-1]
	model.power_profile = PlayerPower.Profile.TOUR
	print("  tour pro driver: %d yd total" % roundi(driver.total_m * model.reach_scale(driver) / PlayerPower.METRES_PER_YARD))
	_check(model.reach_scale(putter) == 1.0 and PlayerPower.standard_speed(PlayerPower.Profile.TOUR, putter) == 1.0, "the putter is never changed")
	_check(model.fresh().power_profile == PlayerPower.Profile.TOUR, "a fresh model keeps the profile")
	var classic := StandardShotModel.new()
	var a := classic.launch(driver, 1.0, 0.0, 0.0, Surface.Type.TEE, Vector3.ZERO)
	model.power_profile = PlayerPower.Profile.CLASSIC
	var b := model.launch(driver, 1.0, 0.0, 0.0, Surface.Type.TEE, Vector3.ZERO)
	_check(a.velocity == b.velocity and classic.reach_scale(driver) == 1.0, "Classic is the shot as before")

	# Links 2003: the rating is the first step of the game's table that
	# reaches the profile's total (a made-up table, as in club_distance_table).
	var bytes := PackedByteArray()
	bytes.resize(ClubDistances.HEADER_BYTES + ClubDistances.CLUBS * ClubDistances.STEPS * 2)
	for c in ClubDistances.CLUBS:
		for k in ClubDistances.STEPS:
			bytes.encode_u16(ClubDistances.HEADER_BYTES + 2 * (c * ClubDistances.STEPS + k), (k + 1) * (20 - c))
	var t := ClubDistances.parse(bytes)
	var links := LinksShotModel.new(null, LinksLaunch.new())
	links.distances = t
	_check(links.player_rating(driver) == 112.0, "Classic keeps the default rating")
	links.power_profile = PlayerPower.Profile.TOUR
	var want := PlayerPower.total_m(PlayerPower.Profile.TOUR, driver)
	_check(links.player_rating(driver) == float(t.rating_for(0, want)), "the tour rating is the game's own pick for 300 yd")
	_check(driver.total_m * links.reach_scale(driver) >= want, "and reaches it")
	links.computer = true
	_check(links.player_rating(driver) == float(t.rating_for(0, want)), "the reach shown doesn't depend on who last swung")
	links.distances = null
	_check_near(driver.total_m * links.reach_scale(driver), want, 1e-3, "without the table the rating scales with the distance")
	_check((links.fresh() as LinksShotModel).power_profile == PlayerPower.Profile.TOUR, "a fresh Links model keeps the profile")

	# Records: the shot's own profile, Classic when missing.
	var rec := ShotRecord.new()
	rec.power_profile = PlayerPower.Profile.TOUR
	_check(ShotRecord.from_dict(rec.to_dict()).power_profile == PlayerPower.Profile.TOUR, "a record keeps its profile")
	_check(ShotRecord.from_dict(ShotRecord.new().to_dict()).power_profile == PlayerPower.Profile.CLASSIC, "old records are Classic")
	# A replayed shot uses the record's profile and leaves the model's alone;
	# a computer golfer's shot is Classic whatever the people play.
	var shared := StandardShotModel.new()
	shared.power_profile = PlayerPower.Profile.AMATEUR
	rec.club = 0
	rec.power = 1.0
	rec.lie = Surface.Type.FAIRWAY
	var tour := RoundReplay.run_shot(shared, rec, driver, fairway, Vector3(0, 0, -100), Vector3.ZERO, 1)
	_check(shared.power_profile == PlayerPower.Profile.AMATEUR, "the replay puts the model's profile back")
	_check_near(tour.total_m, PlayerPower.total_m(PlayerPower.Profile.TOUR, driver), 3.0, "the replay plays the record's profile")
	rec.computer = true
	var cpu := RoundReplay.run_shot(shared, rec, driver, fairway, Vector3(0, 0, -100), Vector3.ZERO, 1)
	_check_near(cpu.total_m, driver.total_m, 3.0, "a computer golfer's shot is Classic")


## The same shots on worker threads (each with its own model) and on the
## main thread at the same time end exactly where they do one by one:
## Godot 4.4 shares a scratch value when threads index a const array, which
## once crashed planning on threads (BackgroundWork).
func _test_physics_on_threads() -> void:
	var course := AssetProviders.load_course("")
	var clubs := Club.standard_set()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var shots := []
	for h in mini(3, course.holes.size()):
		var hole: HoleData = course.holes[h]
		for k in 8:
			var from := hole.tee.lerp(hole.pin, rng.randf() * 0.8)
			from.y = hole.terrain.height_at(from.x, from.z)
			var heading := rad_to_deg(atan2(hole.pin.x - from.x, hole.pin.z - from.z))
			shots.append([hole, rng.randi() % (clubs.size() - 1), rng.randf_range(0.3, 1.0), rng.randf_range(-0.3, 0.3), heading + rng.randf_range(-15.0, 15.0), from])
	var play := func(model: ShotModel, out: Array) -> void:
		for s: Array in shots:
			var hole: HoleData = s[0]
			var st := model.launch(clubs[s[1]], s[2], s[3], s[4], Surface.Type.FAIRWAY, s[5])
			out.append(model.simulate(st, hole.terrain, hole.pin, Vector3(2.0, 0.0, 1.0)).rest)
	var base: ShotModel = StandardShotModel.new()
	var ref := []
	play.call(base.fresh(), ref)
	var outs := [[], [], []]
	var tasks := []
	for o: Array in outs:
		tasks.append(WorkerThreadPool.add_task(play.bind(base.fresh(), o)))
	var here := []
	play.call(base.fresh(), here)
	for t: int in tasks:
		WorkerThreadPool.wait_for_task_completion(t)
	var bad := 0
	for o: Array in outs + [here]:
		for j in ref.size():
			if j >= o.size() or not (o[j] as Vector3).is_equal_approx(ref[j]):
				bad += 1
	_check(ref.size() >= 8 and bad == 0, "%d shots on 3 threads and here match one by one (%d differ)" % [ref.size(), bad])
	var links := LinksShotModel.new(null, null)
	links.skill = 1
	var copy := links.fresh()
	_check(copy is LinksShotModel and (copy as LinksShotModel).skill == 1 and copy != links, "a Links model's fresh copy keeps its skill")


## Where the game has threads the strike's flight and roll are worked out
## on a worker thread while the club comes down (State.STRIKE), and the
## shot is the one the replay plays.
func _test_strike_on_thread() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	GolfRound.setup = null
	game.start_round()
	if game.camera.flying():
		game.camera.end_flyover()
	BackgroundWork.enabled = true
	game.hud.meter.reset()
	game.state = GolfRound.State.AIM
	game.play_shot(0.85, 0.0)
	var threaded := game.state == GolfRound.State.STRIKE
	_check(threaded == BackgroundWork.available(), "the strike is worked out on a thread where there are threads")
	var frames := 0
	while game.state == GolfRound.State.STRIKE and frames < 2000:
		game._process(0.0)
		OS.delay_usec(500)
		frames += 1
	BackgroundWork.enabled = false
	_check(game.state == GolfRound.State.FLIGHT, "then the ball flies (%d frames)" % frames)
	var rec: ShotRecord = game.record.shots[game.record.shots.size() - 1]
	var again := RoundReplay.run_shot(game.shot_model.fresh(), rec, game.clubs[rec.club], game.hole.terrain, game.hole.pin, rec.wind, game.round_seed)
	_check(again.rest.is_equal_approx(game.shot.rest) and again.outcome == game.shot.outcome, "and stops where the replay's does")
	game._complete_flight()
	while game.state != GolfRound.State.AIM and frames < 4000:
		game.auto_play_step()
		frames += 1
	BackgroundWork.enabled = true
	game.play_shot(0.5, 0.0)
	game.auto_play_step()
	BackgroundWork.enabled = false
	_check(game.state == GolfRound.State.FLIGHT, "a skip waits for the strike")


## The pause menu holds the round: the meter, the ball in flight and the
## pause after a shot all wait until it closes.
func _test_pause_stops_play() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	GolfRound.setup = null
	game.start_round()
	if game.camera.flying():
		game.camera.end_flyover()  # the broadcast hole flyover takes the first click
	game._on_swing_pressed()
	_check(game.state == GolfRound.State.SWING and game.hud.meter.is_swinging(), "pause: swinging")
	var method := game.graphics.swing_method
	game.graphics.swing_method = 1
	_check("Mouse swing:" in game._aim_hint(), "aim hint names the mouse swing: %s" % game._aim_hint())
	game.graphics.swing_method = 0
	_check("3-click swing: Space or click" in game._aim_hint(), "aim hint names the meter")
	var desktop := not OS.has_feature("web")
	_check(("O: objects" in game._aim_hint()) == desktop, "aim hint offers the object viewer only off the web")
	game.graphics.swing_method = method
	game.open_pause_menu()
	game._process(0.1)
	_check(not game.hud.meter.is_processing(), "pause: the swing meter stops")
	game.pause_menu.close()
	game._process(0.01)
	_check(game.hud.meter.is_processing(), "pause: the swing meter runs again")
	game.hud.meter.reset()
	game.state = GolfRound.State.AIM
	game.play_shot(0.8, 0.0)
	_check(game.state == GolfRound.State.FLIGHT, "pause: ball in the air")
	game.open_pause_menu()
	game._process(60.0)
	_check(game.state == GolfRound.State.FLIGHT and game.shot_time == 0.0, "pause: the ball waits in the air")
	game.pause_menu.close()
	game._process(60.0)
	_check(game.state == GolfRound.State.SHOT_RESULT, "pause: the shot finishes after closing")
	game.open_pause_menu()
	game._process(60.0)
	_check(game.state == GolfRound.State.SHOT_RESULT, "pause: the turn doesn't pass while paused")
	_check(not game.hud.meter.visible, "the swing meter is put away over the shot result")
	_check(not game.hud.aim_reticle.visible, "no aim reticle over the shot result")
	_check(AimReticle.label_for(224.0, false) == "245 YD" and AimReticle.label_for(164.6, true) == "BLIND  180 YD", "aim reticle labels")
	game.pause_menu.close()


## The main menu resumes a saved round on a real course before the setup
## page has ever been opened.
func _test_menu_resume() -> void:
	var boot: Control = (load("res://scripts/boot.gd") as GDScript).new()
	var key := "Courses/TEST.crz"
	boot._course_paths = PackedStringArray(["Courses/OTHER.crz", key])
	var s := RoundSetup.new()
	s.course_key = key
	SavedRound.save(s, {"hole": 0})
	_check(boot._resume_slot() == 2, "menu: the saved course's slot")
	var boot_script := load("res://scripts/boot.gd") as GDScript
	var shell: Control = boot_script.new()
	shell._build_ui()
	_check(shell.get_node_or_null("MenuScroll") is ScrollContainer, "menu: the menus scroll when taller than the window")
	shell.free()
	_check(boot_script.primary_button(["Play now", "Career", "Players"]) == 0, "menu: Enter plays, not Players")
	_check(boot_script.primary_button(["Load disc images...", "Players", "Play a round"]) == 2, "menu: focus skips Players")
	_check(boot_script.primary_button(["Players", "Settings"]) == -1, "menu: no play button, no focus")
	var acts := {}
	for label: String in ["Play now", "Daily round", "Play a round", "Tour event", "Career", "Tournament", "Real course", "Course designer", "Courses", "Select golfer", "Players", "Stats", "Settings"]:
		acts[label] = func() -> void: pass
	var reconnect_menu: Array = boot_script.home_menu([["Use my game files", acts["Courses"]]], [["Play online", acts["Courses"]]], acts)
	var menu_labels: Array = reconnect_menu.map(func(item: Array) -> String: return item[0])
	for label: String in ["Play now", "Play a round", "Career", "Real course", "Course designer", "Courses", "Use my game files", "Play online"]:
		_check(menu_labels.has(label), "menu: the browser's file-permission screen still offers %s" % label)
	_check(menu_labels.find("Play online") == menu_labels.find("Play a round") + 1, "menu: Play online after Play a round")
	_check(boot_script.primary_button(menu_labels) == 0, "menu: Enter plays now on the browser menu")
	# Built-in courses play in the browser without the player's game files.
	for epic: String in PlaceholderCourseLoader.EPIC:
		_check(not boot_script.from_picked_files(epic, {}), "web: built-in %s needs no game files" % epic)
		_check(not boot_script.from_picked_files(epic, {"Courses/Cabo.crz": "h"}), "web: built-in %s isn't copied" % epic)
		_check(FileAccess.file_exists(epic), "web: built-in %s is packed" % epic)
	_check(boot_script.from_picked_files("Courses/Cabo.crz", {"Courses/Cabo.crz": "h"}), "web: picked course is copied")
	_check(not boot_script.from_picked_files("user://courses/mine.olc", {}), "web: designs need no copy")
	_check(boot._setup_paths.size() >= 2 and boot._setup_paths[1] == key, "menu: the setup list is filled for resuming")
	s.course_key = "Courses/GONE.crz"
	SavedRound.save(s, {"hole": 0})
	_check(not boot._can_resume(), "menu: no resume when the course is gone")
	s.course_key = ""
	SavedRound.save(s, {"hole": 0})
	_check(boot._resume_slot() == 0, "menu: the placeholder course resumes")
	boot.free()


## Leaving for the object or course viewer and coming back carries on with
## the round; one saved on the end-of-hole screen counts the hole once.
func _test_viewer_return() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	GolfRound.setup = null
	game.start_round()
	var steps := 0
	while game.state != GolfRound.State.HOLE_DONE and steps < 200:
		game.auto_play_step()
		steps += 1
	_check(game.state == GolfRound.State.HOLE_DONE and game.hole_index == 0, "viewer: hole 1 finished")
	var stats: Dictionary = game.round_stats[0].duplicate()
	var strokes: Array = Array(game.scoring.cards[0].strokes)
	game.prepare_return()
	_check(not GolfRound.resume.is_empty(), "viewer: the round is kept to come back to")
	game.start_round()
	_check(GolfRound.resume.is_empty(), "viewer: used once")
	_check(game.state == GolfRound.State.HOLE_DONE and game.hole_index == 0, "viewer: back on the end-of-hole screen")
	_check(Array(game.scoring.cards[0].strokes) == strokes, "viewer: the card is the same")
	for key: String in stats:
		_check(int(game.round_stats[0][key]) == int(stats[key]), "viewer: %s counted once" % key)
	game.auto_play_step()
	_check(game.hole_index == 1 and game.state == GolfRound.State.AIM, "viewer: on to hole 2")
	SavedRound.clear()


## A tee shot out of bounds is played again from the tee, teed up.
func _test_retee_after_ob() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	GolfRound.setup = null
	game.start_round()
	var tee := game.ball_at
	_check(game.lie == Surface.Type.TEE, "re-tee: first shot teed up")
	var ob := ShotResult.new()
	ob.outcome = ShotResult.Outcome.OUT_OF_BOUNDS
	ob.rest = tee + Vector3(80.0, 0.0, 200.0)
	ob.first_landing = ob.rest
	ob.time_s = 5.0
	ob.add_sample(0.0, tee)
	ob.add_sample(5.0, ob.rest)
	game.shot = ob
	game.shot_from = tee
	game._complete_flight()
	game._after_result()
	_check(game.state == GolfRound.State.AIM and game.strokes == 2, "re-tee: stroke and distance")
	_check(game.lie == Surface.Type.TEE, "re-tee: the third shot is teed up too")
	SavedRound.clear()


## The full and multiplayer rounds above went into the test profiles.
func _test_rounds_recorded() -> void:
	var p := PlayerProfiles.load_saved()
	_check(p.rounds("Player 1").size() >= 1, "the full round is on Player 1's record")
	_check(p.rounds("Ann").size() >= 1, "the skins round is on Ann's record")
	for r: Dictionary in p.rounds("Player 1"):
		_check(r.holes == 9 and r.par == 36 and r.adjusted <= r.gross, "round record: %s" % r)
		# The placeholder nine has seven par 4s and 5s.
		_check(r.fairway_holes == 7 and r.fairways <= 7 and r.gir <= 9 and r.putts >= 1 and r.putts <= r.gross, "round stats: %s" % r)
	_check(not PlayerProfiles.career_text(p.career("Player 1")).is_empty(), "Player 1 has a career line")
	print("  Player 1: %s" % PlayerProfiles.career_text(p.career("Player 1")))


## A round saved part way through carries on where it stopped.
func _test_saved_round() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	var s := RoundSetup.new()
	s.names = _strs(["Ann", "Bob"])
	s.teams = _ints([0, 1])
	s.handicaps = true
	s.indexes = _ints([50, 120])
	GolfRound.setup = s
	game.start_round()
	var steps := 0
	while steps < 2000 and not (game.hole_index == 1 and game.state == GolfRound.State.AIM and game.players[game.current].strokes > 0):
		game.auto_play_step()
		steps += 1
	_check(game.hole_index == 1 and game.state == GolfRound.State.AIM, "part way through hole 2")
	_check(SavedRound.exists(), "the round is saved as it goes")
	var cards: Array = []
	for c in game.scoring.cards:
		cards.append(c.strokes.duplicate())
	var balls: Array = []
	for p in game.players:
		balls.append([p.at, p.strokes, p.done()])
	var current := game.current

	var saved := SavedRound.load_setup()
	_check(saved != null and saved.names == s.names and saved.handicaps and saved.indexes == s.indexes and saved.computer == _ints([RoundSetup.HUMAN, RoundSetup.HUMAN]), "setup saved")
	_check(SavedRound.describe().contains("hole 2"), "describe: %s" % SavedRound.describe())
	GolfRound.setup = saved
	GolfRound.resume = SavedRound.load_state()
	game.start_round()
	_check(GolfRound.resume.is_empty(), "the saved state is used once")
	_check(game.hole_index == 1, "resumed on hole 2")
	_check(game.current == current, "same player to play")
	for i in 2:
		_check(game.scoring.cards[i].strokes == cards[i], "card %d restored: %s" % [i, game.scoring.cards[i].strokes])
		var p := game.players[i]
		_check(p.strokes == balls[i][1] and p.done() == balls[i][2], "ball %d strokes restored" % i)
		_check(p.at.distance_to(balls[i][0]) < 0.01, "ball %d lies where it did" % i)
	_check(game.scoring.playing == _ints([2, 6]), "handicaps restored: %s" % [game.scoring.playing])
	steps = 0
	while game.state != GolfRound.State.ROUND_DONE and steps < 2000:
		game.auto_play_step()
		steps += 1
	_check(game.state == GolfRound.State.ROUND_DONE, "resumed round finishes")
	_check(not SavedRound.exists(), "a finished round is no longer saved")
	GolfRound.setup = null


## Career mode's tour logic, without playing: the field, the schedule, the
## purse shares, the cut, a win, a withdrawal, saving and the season's end.
## The daily round: the same course, seed and wind for a date; the best
## score and the streak kept.
func _test_daily_round() -> void:
	var a := DailyRound.setup("2026-11-19", "Ann")
	var b := DailyRound.setup("2026-11-19", "Bo")
	_check(a.course_key == b.course_key and a.round_seed == b.round_seed and a.wind_level == b.wind_level and a.round_seed != 0,
			"the same round for everyone on a day")
	_check(a.problem().is_empty() and a.daily == "2026-11-19" and a.pins == 1, "a daily round is a valid random-pin round")
	var keys := {}
	for d in 30:
		keys[DailyRound.course_for(Time.get_date_string_from_unix_time(1700000000 + d * 86400))] = true
	_check(keys.size() >= 3, "the course changes from day to day (%d courses in 30 days)" % keys.size())
	var path := "user://test_daily.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(DailyRound.record("2026-11-18", 3, path) == 3 and DailyRound.record("2026-11-19", 1, path) == 1
			and DailyRound.record("2026-11-19", 4, path) == 1, "the best score of the day is kept")
	_check(DailyRound.streak("2026-11-19", path) == 2 and DailyRound.describe("2026-11-19", path).ends_with("best +1"),
			"two days in a row: %s" % DailyRound.describe("2026-11-19", path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## The daily leaderboard: the server works out the same seed for a day
## (server/test/board.test.js), the token is kept, and the board's answers
## read well.
func _test_daily_board() -> void:
	_check(DailyRound.seed_for("2026-11-25") == 615564749 and DailyRound.seed_for("2026-11-19") == 615564719,
			"the server's daily seed matches: %d" % DailyRound.seed_for("2026-11-25"))
	var path := "user://test_online_token.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var t := OnlineSettings.token(path)
	_check(t.length() >= 40 and OnlineSettings.token(path) == t and not t.contains("+") and not t.contains("="),
			"a URL-safe token, kept: %s" % t)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(DailyBoard.ordinal(1) == "1st" and DailyBoard.ordinal(2) == "2nd" and DailyBoard.ordinal(3) == "3rd"
			and DailyBoard.ordinal(11) == "11th" and DailyBoard.ordinal(12) == "12th" and DailyBoard.ordinal(22) == "22nd"
			and DailyBoard.ordinal(104) == "104th", "ordinals")
	_check(DailyBoard.reply_text({"rank": 3, "count": 41, "improved": true}) == "Daily leaderboard: 3rd of 41.",
			"the place: %s" % DailyBoard.reply_text({"rank": 3, "count": 41}))
	_check(DailyBoard.reply_text({"error": "the round isn't finished"}).ends_with("isn't finished."), "the server's no")
	var rows := DailyBoard.rows({"par": 36, "entries": [{"rank": 1, "name": "Ann", "strokes": 34}, {"rank": 2, "name": "Bo", "strokes": 36}]})
	_check(rows.size() == 2 and rows[0].begins_with("1st") and rows[0].contains("Ann") and rows[0].ends_with("(-2)")
			and rows[1].ends_with("(E)"), "board rows: %s" % [rows])
	_check(DailyBoard.url("https://x.workers.dev", "2026-11-25") == "https://x.workers.dev/boards/daily-2026-11-25", "the board's address")


## A dropped room connection: once back in, only my events the server never
## got are sent again, after the hello.
func _test_websocket_rejoin() -> void:
	var link := WebSocketLink.new("ws://127.0.0.1:9/rooms/ABCD", {"type": "hello", "v": 1, "name": "Ann"})
	link._note({"type": "welcome", "you": 2, "key": "k".repeat(24), "seq": 0})
	link.send({"type": "event", "seq": 0, "player": 1, "kind": "shot"})
	link.send({"type": "event", "seq": 1, "player": 1, "kind": "shot"})
	link._note({"type": "event", "seq": 2, "player": 0, "kind": "shot"})
	_check(link._since == 3, "events seen so far: %d" % link._since)
	link._outbox.clear()
	link._down_since = 1.0
	link._open()
	var hello: Variant = JSON.parse_string(link._outbox[0])
	_check(hello is Dictionary and hello.rejoin.id == 2 and int(hello.since) == 3, "the hello asks to rejoin from event 3: %s" % link._outbox[0])
	var back := {"type": "welcome", "you": 2, "key": "k".repeat(24), "seq": 1, "rejoined": true}
	link._note(back)
	_check(link._outbox.size() == 2 and link._outbox[1].contains("\"seq\":1") and back.get("_back", false),
			"event 1 never got there, so it goes again: %s" % [link._outbox])
	_check(link.is_open() and not link.is_reconnecting(), "still in the room")
	link.close()
	_check(not link.is_open(), "closed for good")


## Settings > Keys: a chosen key plays the control; what it did moves to
## the old key (a swap); saved and loaded; reset.
func _test_key_remap() -> void:
	var path := "user://test_keys.cfg"
	KeyRemap.reset()
	KeyRemap.assign(KEY_SPACE, KEY_J)
	_check(KeyRemap.translate(KEY_J) == KEY_SPACE and KeyRemap.key_for(KEY_SPACE) == KEY_J, "J swings")
	KeyRemap.assign(KEY_UP, KEY_Q)
	_check(KeyRemap.translate(KEY_Q) == KEY_UP and KeyRemap.translate(KEY_UP) == KEY_Q and KeyRemap.key_for(KEY_Q) == KEY_UP,
			"Q for the longer club swaps draw spin on to Up")
	KeyRemap.assign(KEY_UP, KEY_UP)
	_check(KeyRemap.translate(KEY_UP) == KEY_UP and KeyRemap.translate(KEY_Q) == KEY_Q, "putting Up back swaps Q back")
	KeyRemap.save_keys(path)
	KeyRemap.reset()
	KeyRemap.load_keys(path)
	_check(KeyRemap.translate(KEY_J) == KEY_SPACE and KeyRemap.swaps.size() == 2, "keys saved and loaded: %s" % [KeyRemap.swaps])
	var ev := InputEventKey.new()
	ev.keycode = KEY_J
	ev.pressed = true
	var node := KeyRemap.new()
	root.add_child(node)
	node._input(ev)
	_check(ev.keycode == KEY_SPACE, "a pressed J reaches the game as Space")
	node.queue_free()
	# The hints name the chosen keys, not the pad's buttons or Page Down.
	KeyRemap.assign(KEY_D, KEY_G)
	var hint := KeyRemap.relabel("Space or click: continue    D: drop    Q/E/W/S: spin    Page Down: back    Pad: A meter")
	_check(hint == "J or click: continue    G: drop    Q/E/W/S: spin    Page Down: back    Pad: A meter", "hints name the chosen keys: %s" % hint)
	# The putting assistant's backswing mark: a putt a third of the mouse's
	# full putt is marked where the backswing reads a third.
	var ms := MouseSwingControl.new()
	ms.begin(LinksMouse.PUTTER, 0, false, false)
	ms.target = MouseSwingControl.PUTT_FULL_SHARE / 3.0
	var mc := ms.club
	var b := (ms.target_height() - mc.meter.ball_line) / (mc._top - mc.meter.ball_line)
	_check_near((2.0 + b) * b / 3.0, 1.0 / 3.0, 1e-4, "backswing mark at the putt's power")
	ms.target = -1.0
	_check(ms.target_height() < 0.0, "no mark without the assistant")
	ms.free()
	KeyRemap.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## A tie for the lead with the person in it is played off for real on the
## last hole, hole by hole, until someone wins it outright.
func _test_career_playoff() -> void:
	Career.path = "user://test_career_playoff.cfg"
	Career.remove()
	var keys: Array[String] = ["Courses/A.crz"]
	var titles: Array[String] = ["Alpha Golf Club"]
	var c := Career.create("Ann", 0, 2, 1, false, 2, keys, titles, 5)
	var me := c.player_index()
	for i in c.names.size():
		c.scores[i] = [10]
	c.scores[0] = [-8]
	c.scores[me] = [-8]
	c.round_holes.assign([18])
	c.round_pars.assign([72])
	_check(c.tied_leaders() == _ints([0, me]) or c.tied_leaders() == _ints([me, 0]), "playoff: Ann and %s tie for the lead" % c.names[0])
	c.playoff_with = c.tied_leaders()
	var s := c.next_setup()
	_check(s != null and s.only_hole == 17 and s.names.size() == 2 and s.names[1] == c.names[0] and s.hole_indices(18) == _ints([17]),
			"playoff: sudden death on the 18th against the other leader")
	_check(c.next_text().contains("Playoff hole 1"), "playoff: the career page says so: %s" % c.next_text())
	var text := c.record_playoff(s.career, {"Ann": 4, c.names[0]: 4})
	_check(c.in_playoff() and c.playoff_holes == 1 and text.contains("Still tied"), "playoff: a halved hole plays on: %s" % text)
	_check(c.record_playoff(s.career, {"Ann": 3, c.names[0]: 4}).is_empty(), "playoff: the last hole's card isn't counted twice")
	s = c.next_setup()
	text = c.record_playoff(s.career, {"Ann": 3, c.names[0]: 4})
	_check(not c.in_playoff() and c.event == 1 and int(c.results[0].pos) == 1 and c.results[0].playoff == true,
			"playoff: Ann wins it on the second hole: %s" % text)
	c.save()
	var d := Career.load_saved()
	_check(d != null and not d.in_playoff(), "playoff: saved and loaded")
	Career.remove()


func _test_career() -> void:
	Career.path = "user://test_career.cfg"
	Career.remove()
	var keys: Array[String] = ["Courses/A.crz", "Courses/B.crz"]
	var titles: Array[String] = ["Alpha Golf Club", "Bravo Links"]
	var c := Career.create("Ann", 2, 4, 4, false, 2, keys, titles, 77)
	_check(c.names.size() == 132 and c.names[-1] == "Ann" and c.skills.size() == 131, "career: World Tour field of 131 plus Ann")
	var seen := {}
	for n in c.names:
		seen[n.to_lower()] = true
	_check(seen.size() == c.names.size(), "career: every golfer has their own name")
	_check(c.skills[0] < c.skills[130], "career: the field is listed best first")
	_check(c.schedule.size() == 4 and str(c.schedule[3].name) == "World Championship" and int(c.schedule[3].purse) == 16000000, "career: schedule %s" % [c.schedule])
	for ev: Dictionary in c.schedule:
		_check(keys.has(str(ev.course_key)), "career: events are on the player's courses")
	_check(Career.format_money(1234567) == "$1,234,567" and Career.format_money(0) == "$0" and Career.format_money(950) == "$950", "career: money text")

	# The purse: shares add up to it; ties split their places; a playoff
	# winner takes first alone.
	var totals: Array[int] = []
	for i in 65:
		totals.append(i - 20)
	var pay := Career.payouts(totals, 1000000, 65, 65, false)
	var sum := 0
	for p in pay:
		sum += p
	_check(absi(sum - 1000000) <= 65 and pay[0] > pay[1] and pay[1] > pay[2], "career: the purse is paid out (%d)" % sum)
	var tied := Career.payouts(_ints([-10, -8, -8, -5]), 1000000, 65, 65, false)
	_check(tied[1] == tied[2] and tied[1] == roundi(1000000.0 * (Career.PAYOUT[1] + Career.PAYOUT[2]) / 2.0 / 100.0), "career: ties split their places: %s" % [tied])
	var po := Career.payouts(_ints([-10, -10, -9]), 1000000, 65, 65, true)
	_check(po[0] > po[1] and po[1] > po[2], "career: a playoff winner takes first: %s" % [po])
	var unpaid := Career.payouts(_ints([1, 2, 3, 3, 5]), 1000, 3, 3, false)
	_check(unpaid[2] == unpaid[3] and unpaid[2] > 0 and unpaid[4] == 0, "career: ties on the last paid place are paid: %s" % [unpaid])

	# Event 1: two bad rounds miss the cut.
	var s := c.next_setup()
	_check(s != null and s.names.size() == 3 and s.names[0] == "Ann" and s.computer[0] == RoundSetup.HUMAN and s.computer[1] != RoundSetup.HUMAN, "career: Ann plays with two computer golfers")
	_check(s.problem().is_empty() and s.mode == GameModes.Mode.STROKE and s.career == c.round_id(), "career: a stroke play round of this career")
	_check(c.record_round("not this round", {"Ann": 0}, 18, 72, 72).is_empty(), "career: another round's card is ignored")
	var partner := c.names.find(s.names[1])
	var text := c.record_round(s.career, {"Ann": 20, s.names[1]: -3}, 18, 72, 92)
	_check(not text.is_empty() and c.rounds_played() == 1, "career: round 1 counts: %s" % text)
	_check(int(c.scores[partner][0]) == -3, "career: a partner's real round counts")
	s = c.next_setup()
	text = c.record_round(s.career, {"Ann": 20}, 18, 72, 92)
	_check(text.contains("Missed the cut"), "career: missed the cut: %s" % text)
	_check(c.event == 1 and str(c.results[0].status) == "MC" and int(c.stats.cuts_missed) == 1, "career: on to event 2")
	var paid := 0
	for m in c.money:
		paid += m
	_check(paid >= 8000000 * 0.95 and paid <= 8000000 * 1.15, "career: event 1 paid out its purse (%d)" % paid)
	print("  " + text)

	# Event 2: a record low wins.
	for r in 4:
		s = c.next_setup()
		_check(s != null, "career: round %d to play" % (r + 1))
		if s != null:
			text = c.record_round(s.career, {"Ann": -12}, 18, 72, 60)
	_check(c.event == 2 and int(c.results[1].pos) == 1 and int(c.stats.wins) == 1, "career: Ann wins: %s" % text)
	_check(int(c.results[1].money) == roundi(8000000.0 * Career.PAYOUT[0] / _payout_sum(65)), "career: the winner's share: %d" % int(c.results[1].money))
	print("  " + text)
	print("  " + c.career_text())

	# Saved and loaded, then a withdrawal.
	c.save()
	var d := Career.load_saved()
	_check(d != null and d.names == c.names and d.money == c.money and d.round_id() == c.round_id() and d.stats == c.stats, "career: saved and loaded")
	d.withdraw()
	_check(d.event == 3 and str(d.results[2].status) == "WD", "career: a withdrawal plays the event out")
	for r in 4:
		s = d.next_setup()
		if s != null:
			d.record_round(s.career, {"Ann": -10}, 18, 72, 62)
	_check(d.season_over() and d.next_setup() == null, "career: the season is over")
	_check(d.money_rank() <= 3 and d.season_move() == 0, "career: Ann keeps her card")
	print("  " + d.season_text())
	for line in d.money_lines(3):
		print("    " + line)
	d.start_next_season()
	_check(d.season == 2 and d.history.size() == 1 and d.tour == 2 and d.event == 0 and d.results.is_empty(), "career: season 2")

	# The Regional Tour: one-round nine-hole events, no partners, moving up.
	# One course for a whole season: every event still has its own name.
	var solo := Career.create("Cy", 0, 8, 4, false, 2, [] as Array[String], [] as Array[String], 9)
	var event_names := {}
	for ev: Dictionary in solo.schedule:
		event_names[str(ev.name)] = true
	_check(event_names.size() == solo.schedule.size(), "career: no two events share a name (%s)" % str(event_names.keys()))
	var e := Career.create("Bo", 0, 1, 1, true, 0, [] as Array[String], [] as Array[String], 5)
	_check(e.names.size() == 60 and e.course_keys == _strs([""]), "career: the placeholder course stands in")
	s = e.next_setup()
	_check(s.names == _strs(["Bo"]) and s.holes == RoundSetup.Holes.FRONT_NINE and s.tees == RoundSetup.Tees.MIDDLE, "career: a quick nine on your own")
	e.record_round(s.career, {"Bo": -9}, 9, 36, 27)
	_check(e.season_over() and e.money_rank() == 1 and e.season_move() == 1, "career: top of the money list moves up")
	e.start_next_season()
	_check(e.tour == 1 and e.names.size() == 96, "career: on to the Challenge Tour")

	SavedRound.save(c.next_setup(), {"hole": 0})
	_check(SavedRound.load_setup().career == c.round_id(), "career: a saved round keeps its career round")
	SavedRound.clear()
	Career.remove()


static func _payout_sum(n: int) -> float:
	var t := 0.0
	for i in n:
		t += Career.PAYOUT[i]
	return t


## A Career round played through the real round: the event takes the cards.
func _test_career_round() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	Career.path = "user://test_career.cfg"
	var c := Career.create("Cara", 1, 2, 1, false, 1, [] as Array[String], [] as Array[String], 9)
	c.save()
	Career.open_on_menu = false
	var s := c.next_setup()
	GolfRound.setup = s
	game.start_round()
	_check(game._career_title.begins_with(str(c.schedule[0].name)), "career round: titled %s" % game._career_title)
	var steps := 0
	while game.state != GolfRound.State.ROUND_DONE and steps < 3000:
		game.auto_play_step()
		steps += 1
	_check(game.state == GolfRound.State.ROUND_DONE, "career round finishes")
	var after := Career.load_saved()
	_check(after != null and after.event == 1 and after.results.size() == 1, "career round: the event is played")
	if after != null and after.results.size() == 1:
		_check(int(after.results[0].to_par) == game.scoring.cards[0].to_par(), "career round: Cara's score counts")
		print("  " + after.result_text(0))
	_check(Career.open_on_menu, "career round: the menu opens the Career page")
	_check(PlayerProfiles.load_saved().rounds("Cara").size() == 1, "career round: on Cara's profile too")
	Career.open_on_menu = false

	# The Career page: the season so far, then a new career from scratch.
	var panel := CareerPanel.new()
	root.add_child(panel)
	panel.open(PackedStringArray(), PackedStringArray())
	_check(panel.visible and panel._view_box.visible and panel._play.text == "Play round 1", "career page: next round (%s)" % panel._play.text)
	_check(panel._summary.text.begins_with("Cara: Challenge Tour, season 1"), "career page: %s" % panel._summary.text)
	var asked: Array[RoundSetup] = []
	panel.play_pressed.connect(func(rs: RoundSetup) -> void: asked.append(rs))
	panel._on_play()
	_check(asked.size() == 1 and asked[0].career == Career.load_saved().round_id(), "career page: plays the next round")
	panel._on_end()
	_check(Career.exists(), "career page: the first press only asks")
	panel._on_end()
	_check(not Career.exists() and panel._new_box.visible, "career page: ended")
	panel._player.text = "Dee"
	panel._tour.select(0)
	panel._on_play()
	var fresh := Career.load_saved()
	_check(fresh != null and fresh.player == "Dee" and fresh.tour == 0 and fresh.events_per_season == 8, "career page: a new career")
	panel.queue_free()
	Career.remove()
	GolfRound.setup = null


func _test_players_panel() -> void:
	var p := PlayerProfiles.load_saved()
	var panel := PlayersPanel.new()
	root.add_child(panel)
	panel.open()
	_check(panel.visible, "players page opens")
	var played := p.rounds("Ann")
	_check(played.size() >= 2, "Ann has rounds by now")
	var used := panel._used_rounds(played)
	_check(used.size() == Handicap.rounds_used(mini(played.size(), Handicap.ROUNDS)), "rounds used: %s" % [used])
	if played.size() >= 3:
		var diffs: Array[int] = []
		for i in used:
			diffs.append(int(played[i].differential))
		var lowest := p.differentials("Ann").slice(maxi(0, played.size() - Handicap.ROUNDS))
		lowest.sort()
		_check(diffs.max() <= lowest[used.size() - 1], "the starred rounds are the lowest")
	panel._on_delete("Ann")
	_check(PlayerProfiles.load_saved().has_player("Ann"), "the first press only asks")
	panel._on_delete("Ann")
	_check(not PlayerProfiles.load_saved().has_player("Ann"), "the second press deletes")
	panel.queue_free()


## The readers behind LinksGolfer, on synthetic data (no original files).
func _test_golfer_file_readers() -> void:
	_check(GolferAnimData.name_hash("123456789") == 0xcbf43926, "name_hash is CRC-32")
	_check(GolferAnimData.name_hash("Root") == 0xb6c65665, "name_hash of Root")
	# Same strip as the C++ skinned_mesh test: the degenerate (3, 2, 2) goes
	# and the second triangle is flipped to keep the winding.
	var tris := GolferAnimData.strip_to_triangles(PackedInt32Array([0, 1, 3, 2, 2]), 10)
	_check(tris == PackedInt32Array([10, 11, 13, 13, 11, 12]), "strip_to_triangles: %s" % tris)
	_check(GolferAnimData.influence_joint(18) == 18 and GolferAnimData.influence_joint(21) == 20,
			"influence numbers skip 19")
	_check(LinksGolfer.shot_section("Dr", false, 250.0) == "Driver", "driver uses [Driver]")
	_check(LinksGolfer.shot_section("3W", false, 200.0) == "Driver", "fairway wood uses [Driver]")
	_check(LinksGolfer.shot_section("7i", false, 150.0) == "Iron", "iron uses [Iron]")
	_check(LinksGolfer.shot_section("SW", false, 90.0) == "Iron", "full wedge uses [Iron]")
	_check(LinksGolfer.shot_section("PW", false, 25.0) == "Chip", "short shot uses [Chip]")
	_check(LinksGolfer.shot_section("Pt", true, 3.0) == "Putter", "putter uses [Putter]")
	var putts := LinksGolfer.parse_clip_list("PutterLong( 2@35),PutterMedium( 2@41),PutterShort( 2@36)")
	_check(LinksGolfer.pick_swing(putts, "Putter", 15.0, 1.0)["clip"] == "PutterLong", "long putt clip")
	_check(LinksGolfer.pick_swing(putts, "Putter", 6.0, 1.0)["clip"] == "PutterMedium", "medium putt clip")
	_check(LinksGolfer.pick_swing(putts, "Putter", 1.0, 1.0)["clip"] == "PutterShort", "short putt clip")
	var irons := LinksGolfer.parse_clip_list("IronSwing( 2@47),IronHalfSwing( 2@43)")
	_check(LinksGolfer.pick_swing(irons, "Iron", 150.0, 1.0)["clip"] == "IronSwing", "full iron swing")
	_check(LinksGolfer.pick_swing(irons, "Iron", 150.0, 0.4)["clip"] == "IronHalfSwing", "half swing when weak")
	var outfit := LinksGolfer.parse_script("[customizable part 1]\nTitle=Shirts\nVarieties=3\nTextures=2\n"
			+ "Texture1=L_A01_Shirt01_%%.TGA\nTexture2=L_A01_Shirt01_CLR_%%.TGA\n")
	var swaps := LinksGolfer.outfit_swaps(outfit, func(key: String) -> String: return "2" if key == "shirts" else "")
	_check(swaps.get("L_A01_SHIRT01_01.TGA", "") == "L_A01_SHIRT01_02.TGA", "shirt variety swap: %s" % swaps)
	_check(swaps.get("L_A01_SHIRT01_CLR_01.TGA", "") == "L_A01_SHIRT01_CLR_02.TGA", "shirt colour swap")
	_check(LinksGolfer.outfit_swaps(outfit, func(_key: String) -> String: return "").is_empty(), "default outfit")
	var m := GolferAnimData.read_matrix(PackedFloat32Array([1, 0, 0, 0, 0, 0, 1, 0, 0, -1, 0, 0, 2, 3, 4, 1]).to_byte_array(), 0)
	# Row-vector matrix: the x axis stays, y maps onto +z, and it translates by (2, 3, 4).
	_check(m * Vector3(0, 1, 0) == Vector3(2, 3, 5), "read_matrix: %s" % (m * Vector3(0, 1, 0)))
	# Clear, 'R', 'I', code 258 ("RI"), end: 9-bit codes, LSB first.
	var acc := 0
	var bits := 0
	for code in [256, 82, 73, 258, 257]:
		acc |= code << bits
		bits += 9
	var packed := PackedByteArray()
	for i in (bits + 7) / 8:
		packed.append((acc >> (8 * i)) & 0xff)
	_check(LsArchiveFile.lzw_decompress(packed, 100).get_string_from_ascii() == "RIRI", "LZW known stream")
	var clips := LinksGolfer.parse_clip_list("DriverSwing( 0@29 1@32 2@46),IronHalfSwing")
	_check(clips.size() == 2, "clip list length")
	_check(clips[0]["clip"] == "DriverSwing" and clips[0]["events"].get(2, -1) == 46, "clip events")
	_check(clips[1]["clip"] == "IronHalfSwing" and clips[1]["events"].is_empty(), "clip without events")
	var parsed := LinksGolfer.parse_script("[Driver]\nAddress=DriverAddress ; comment\n[file_locations]\ngolfer.skl=a_bound.skl")
	_check(parsed.get("Driver", {}).get("Address", "") == "DriverAddress", "script value")
	_check(parsed.get("file_locations", {}).get("golfer.skl", "") == "a_bound.skl", "script file location")


## The broadcast cameras, green grid, hole map and commentary on their own.
func _test_broadcast_pieces() -> void:
	# A straight 200 m drive down +z on flat ground, landing 40 m from the pin.
	var shot := ShotResult.new()
	for i in 121:
		var t := i * 0.05
		var u := t / 6.0
		shot.add_sample(t, Vector3(0.0, 30.0 * 4.0 * u * (1.0 - u), 200.0 * u))
	shot.first_landing = Vector3(0, 0, 200)
	shot.rest = Vector3(0, 0, 215)
	shot.carry_m = 200.0
	shot.total_m = 215.0
	shot.time_s = 6.0
	shot.bounces = 2
	var terrain := FlatTerrain.new()
	var behind := Vector3(0, 1.75, -4.2)
	var pin := Vector3(0, 0, 240)
	var d := ShotDirector.plan(shot, pin, terrain, behind, false, 0)
	_check(d.cut_cams.size() == 3, "drive gets three cameras (got %d)" % d.cut_cams.size())
	_check(d.cut_cams[0] == ShotDirector.Cam.BEHIND, "starts behind the ball")
	_check(d.cut_cams[1] == ShotDirector.Cam.CHASE, "variant 0 chases the ball")
	_check(d.cut_cams[2] == ShotDirector.Cam.PIN, "landing near the pin cuts to the pin camera")
	# A dogleg whose corner is past the club's reach: aim at the corner, not
	# straight at the pin over the trees.
	var dogleg := HoleData.new()
	dogleg.terrain = terrain
	dogleg.tee = Vector3.ZERO
	dogleg.pin = Vector3(200, 0, 300)
	dogleg.route = PackedVector2Array([Vector2(0, 280)])
	_check(dogleg.aim_point(dogleg.tee, 250.0).distance_to(Vector3(0, 0, 280)) < 0.1, "out of reach of the corner: aim at the corner")
	_check(dogleg.aim_point(Vector3(0, 0, 200), 250.0).distance_to(dogleg.pin) < 0.1, "past the corner: aim at the pin")
	# A route point that only bends the line a little (Kettle Hollow's 1st):
	# carry on along the next leg as far as the club reaches, not lay up at it.
	var gentle := HoleData.new()
	gentle.terrain = terrain
	gentle.tee = Vector3.ZERO
	gentle.pin = Vector3(-30, 0, 360)
	gentle.route = PackedVector2Array([Vector2(0, 130)])
	var gentle_aim := gentle.aim_point(gentle.tee, 240.0)
	_check(absf(Vector2(gentle_aim.x, gentle_aim.z).length() - 240.0) < 0.5 and gentle_aim.x < -1.0,
		"a gentle bend: aim 240 m out along the line (got %s)" % gentle_aim)
	gentle.route_targets = true
	_check(gentle.aim_point(gentle.tee, 240.0).distance_to(Vector3(0, 0, 130)) < 0.1, "range targets: aim at a target")
	var first: Array = d.step(0.0, shot.points[0], behind, 0.016)
	_check((first[0] as Vector3).is_equal_approx(behind), "behind camera stays put")
	_check(not first[2], "the first camera carries on from the aim view, no cut as the swing starts")
	var late: Array = d.step(5.5, shot.position_at(5.5), behind, 0.016)
	_check(late[2], "the pin camera starts with a cut")
	# The follow-the-ball camera: one camera from the address to the rest,
	# trailing the ball smoothly (no jumps, no sudden starts) and coming
	# down low behind it for the roll.
	var roll_shot := ShotResult.new()
	for i in 121:
		var t := i * 0.05
		var u := t / 6.0
		roll_shot.add_sample(t, Vector3(0.0, 30.0 * 4.0 * u * (1.0 - u), 200.0 * u))
	for i in range(1, 61):
		var t := 6.0 + i * 0.05
		var r := 1.0 - pow(1.0 - i / 60.0, 2.0)
		roll_shot.add_sample(t, Vector3(0.0, 0.4 * absf(sin(r * 9.0)) * (1.0 - r), 200.0 + 15.0 * r))
	roll_shot.first_landing = Vector3(0, 0, 200)
	roll_shot.rest = Vector3(0, 0, 215)
	roll_shot.carry_m = 200.0
	roll_shot.total_m = 215.0
	roll_shot.time_s = 9.0
	roll_shot.bounces = 3
	var fd := ShotDirector.plan(roll_shot, Vector3(0, 0, 240), terrain, behind, false, 0, null, true)
	_check(fd.cut_cams.size() == 1 and fd.cut_cams[0] == ShotDirector.Cam.FOLLOW, "follow the ball: one camera")
	var cam := behind
	var last_move := 0.0
	var worst_jerk := 0.0
	var far_air := 0.0
	for f in 9 * 60 + 120:
		var ft := f / 60.0
		var cam_was := cam
		cam = fd.step(ft, roll_shot.position_at(ft), cam, 1.0 / 60.0)[0]
		var move := cam.distance_to(cam_was)
		worst_jerk = maxf(worst_jerk, absf(move - last_move))
		last_move = move
		# (While it holds at the tee it is a standing camera that zooms; it
		# must have closed in once its swoop is under way.)
		if ft < 6.0 and ft >= fd._t_swoop + ShotDirector.FOLLOW_SWOOP_S:
			far_air = maxf(far_air, cam.distance_to(roll_shot.position_at(ft)))
	var rest_gap := Vector2(cam.x - 0.0, cam.z - 215.0).length()
	print("  follow cam: farthest in the air %.1f m, rest gap %.1f m, height %.1f m, worst change per frame %.3f m" % [far_air, rest_gap, cam.y, worst_jerk])
	_check(worst_jerk < 0.08, "the follow camera never jerks (worst %.3f m per frame)" % worst_jerk)
	# At 7 frames a second it ends where it does at 60: long frames used to
	# be cut to 0.05 s, so on a slow device it fell behind and the ball
	# rolled out of the picture.
	var slow_fd := ShotDirector.plan(roll_shot, Vector3(0, 0, 240), terrain, behind, false, 0, null, true)
	var slow_cam := behind
	for f in int((9.0 + 2.0) * 7.0):
		var st := f / 7.0
		slow_cam = slow_fd.step(st, roll_shot.position_at(st), slow_cam, 1.0 / 7.0)[0]
	_check(slow_cam.distance_to(cam) < 1.5, "the follow camera keeps up at 7 fps (%.1f m from the 60 fps place)" % slow_cam.distance_to(cam))
	# It holds where the player stood while the ball climbs, then swoops in
	# behind it and out to one side (a straight shot: the right, -x), and on
	# the way down the view turns towards a flag off the line.
	var hold_fd := ShotDirector.plan(roll_shot, Vector3(12, 0, 230), terrain, behind, false, 0, null, true)
	var hold_cam := behind
	var fcam_held := true
	var side_at_land := 0.0
	var look_at_land := Vector3.ZERO
	for f in int(6.0 * 60):
		var ht := f / 60.0
		var pose: Array = hold_fd.step(ht, roll_shot.position_at(ht), hold_cam, 1.0 / 60.0)
		hold_cam = pose[0]
		if ht < 2.9 and not hold_cam.is_equal_approx(behind):
			fcam_held = false
		side_at_land = hold_cam.x
		look_at_land = pose[1]
	_check(fcam_held and hold_fd.standing(1.0), "the ball camera holds and watches the ball climb")
	_check(side_at_land < -1.5, "the ball camera rides out to the side (%.1f m)" % side_at_land)
	_check(look_at_land.x > 0.5, "on the way down the view turns towards the flag (%.1f m)" % look_at_land.x)
	# Once the ball stops, the ball camera zooms in on the lie (the ball was
	# a speck 7 m off in plain grass), or holds ball and flag together when
	# it stopped near the hole; a putt keeps its own framing.
	var lie: Array = ShotDirector.plan(roll_shot, Vector3(0, 0, 300), terrain, behind, false, 0, null, true).rest_framing(cam, roll_shot.rest, 50.0, 9.0)
	var lie_px := 0.0427 / (2.0 * cam.distance_to(roll_shot.rest) * tan(deg_to_rad(float(lie[1]) * 0.5))) * 1080.0 if not lie.is_empty() else 0.0
	_check(not lie.is_empty() and (lie[0] as Vector3).is_equal_approx(roll_shot.rest) and lie_px >= 15.0, "the ball at rest fills the lens (%.0f px tall at 1080p)" % lie_px)
	var flag_at := Vector3(3, 0, 228)
	var near_fd := ShotDirector.plan(roll_shot, flag_at, terrain, behind, false, 0, null, true)
	var both: Array = near_fd.rest_framing(cam, roll_shot.rest, 50.0, 9.0)
	var both_ok := false
	if not both.is_empty():
		var view := Basis.looking_at((both[0] as Vector3) - cam)
		var half := deg_to_rad(float(both[1]) * 0.5)
		both_ok = true
		for target: Vector3 in [roll_shot.rest, flag_at + Vector3.UP * ShotDirector.REST_FLAG_UP]:
			var local := view.inverse() * (target - cam)
			both_ok = both_ok and local.z < 0.0 and absf(local.y / -local.z) < tan(half) and absf(local.x / -local.z) < tan(half) * 16.0 / 9.0
	_check(both_ok, "a ball that stops near the hole is framed with the flag (%s)" % [both])
	_check(ShotDirector.plan(roll_shot, Vector3(0, 0, 240), terrain, behind, true, 0).rest_framing(cam, roll_shot.rest, 50.0, 9.0).is_empty(), "a putt keeps its own framing at rest")
	# The auto-dresser's plant cards: roles from the pack's tags, weak cards
	# left out, and one plant per stand.
	var pack := MegascansCards.parse('{"cards": [{"uid": "a", "title": "Wild Grass", "kind": "grass", "height_m": 0.7, "roles": ["links_fescue"], "file": "a.png"},'
		+ '{"uid": "b", "title": "Reed Grass", "kind": "reed", "height_m": 1.8, "roles": ["water_edge"], "file": "b.png"},'
		+ '{"uid": "c", "title": "Field Poppy", "kind": "flower", "height_m": 0.6, "roles": ["meadow"], "file": "c.png"},'
		+ '{"uid": "d", "title": "Boston Fern", "kind": "fern", "height_m": 0.8, "roles": ["woodland_edge"], "file": "d.png"}]}')
	var dressed := FescueField.dress_cards(pack)
	_check(dressed.has("links_fescue") and dressed.has("water_edge") and dressed.has("flower"), "dresser roles from the tags (%s)" % [dressed.keys()])
	_check(not dressed.has("woodland_edge"), "weak cards are left out of the dresser")
	_check(FescueField.card_for(dressed, "water_edge", 10.0, 10.0)["uid"] == "b", "reeds by the water")
	_check(FescueField.card_for(dressed, "heath", 1.0, 1.0).is_empty(), "no card for a role the pack lacks")
	_check(FescueField.dress_cards([] as Array[Dictionary]).is_empty(), "no pack, no cards: the drawn fescue stays")
	# The woodland floor (DebrisField): needles under conifers, leaves under
	# the rest, never on the fairway, and less of it on a desert course.
	var debris := MegascansDebris.parse('{"litter": {"leaves": {"albedo": "debris/l.png", "size_m": 2.5}, "needles": {"albedo": "debris/n.png"}},'
		+ '"props": [{"uid": "a", "title": "Fallen Log", "kind": "log", "under": "any", "mesh": "debris/a.olmesh", "albedo": "debris/a.jpg"},'
		+ '{"uid": "b", "title": "Mossy Log", "kind": "log", "under": "broadleaf", "mesh": "debris/b.olmesh", "albedo": "debris/b.jpg"},'
		+ '{"uid": "c", "title": "Small Pine Cones", "kind": "cones", "under": "conifer", "mesh": "debris/c.olmesh", "albedo": "debris/c.jpg"},'
		+ '{"uid": "d", "kind": "rock", "mesh": "x", "albedo": "y"}]}')
	_check((debris["props"] as Array).size() == 3 and (debris["litter"] as Dictionary).size() == 2, "debris pack read, bad entries skipped")
	_check(MegascansDebris.props_for("log", true, debris["props"]).size() == 1 and MegascansDebris.props_for("log", false, debris["props"]).size() == 2, "logs by the trees they lie under")
	_check(MegascansDebris.parse("")["props"].is_empty(), "no pack, no debris")
	var wood := ObstacleField.new()
	wood.add_cylinder(0.0, 0.0, 0.3, -1.0, 9.0, ObstacleField.Kind.SOLID)
	wood.add_cylinder(0.0, 0.0, 4.0, 8.0, 17.0, ObstacleField.Kind.CANOPY)
	wood.mark_conifer()
	wood.add_cylinder(40.0, 0.0, 4.0, 3.0, 10.0, ObstacleField.Kind.CANOPY)
	_check(wood.canopy_conifers() == PackedByteArray([1, 0]), "crowns tagged conifer or broadleaf")
	var floor_crowns := DebrisField.crowns_by_chunk(wood)
	var under_pine: Vector4 = floor_crowns[Vector2i(0, 0)][0]
	var under_oak: Vector4 = floor_crowns[Vector2i(1, 0)][0]
	var lib := DebrisField.library(debris["props"], floor_crowns)
	var deep := FlatTerrain.new(Surface.Type.DEEP_ROUGH)
	var pine_floor := DebrisField.plan_chunk(deep, [under_pine], lib, 3, debris["litter"])
	var oak_floor := DebrisField.plan_chunk(deep, [under_oak], lib, 3, debris["litter"])
	var needles := (pine_floor["litter"] as Dictionary).get("needles", []).size() as int
	var leaves := (oak_floor["litter"] as Dictionary).get("leaves", []).size() as int
	_check(needles > 0 and needles >= (pine_floor["litter"] as Dictionary).get("leaves", []).size(), "needles carpet the ground under a conifer")
	_check(leaves > 0 and leaves >= (oak_floor["litter"] as Dictionary).get("needles", []).size(), "leaves under a broadleaf tree")
	_check(DebrisField.plan_chunk(deep, [under_pine], lib, 3, debris["litter"]) == pine_floor, "the woodland floor is the same every time")
	var mown := DebrisField.plan_chunk(FlatTerrain.new(Surface.Type.FAIRWAY), [under_pine, under_oak], lib, 3, debris["litter"])
	_check((mown["litter"] as Dictionary).is_empty() and (mown["props"] as Dictionary).is_empty(), "no debris on the fairway")
	var dunes := CourseData.new()
	dunes.course_name = "Desert Canyon"
	_check(not DebrisField.climate_for(dunes)["moss"] and float(DebrisField.climate_for(dunes)["litter"]) < 0.5, "a desert course: little litter, no moss")
	var dry_lib := DebrisField.library(debris["props"], floor_crowns, false)
	_check((dry_lib["log:false"] as Array).all(func(p: Dictionary) -> bool: return not (p["title"] as String).contains("Moss")), "no mossy logs where moss doesn't grow")
	# The pack's 3D plants (ScannedPlants): groups from their titles, the
	# meshes from an .olplant, and the place picking what grows.
	var plants3d := MegascansPlants.parse('{"plants": [{"uid": "f", "title": "Lady Fern", "kind": "fern", "height_m": 0.6, "variants": 4, "file": "plants/f"},'
		+ '{"uid": "m", "title": "Marram Grass", "kind": "grass", "height_m": 0.9, "variants": 2, "file": "plants/m"},'
		+ '{"uid": "x", "title": "Broken", "variants": 0, "file": "plants/x"}]}')
	_check(plants3d.size() == 2 and plants3d[0]["group"] == "fern" and plants3d[1]["group"] == "dune", "3D plants grouped by title (%s)" % [plants3d.map(func(p: Dictionary) -> String: return p["group"])])
	_check(MegascansPlants.group_of("Toad Rush") == "wet" and MegascansPlants.group_of("Field Poppy") == "flower" and MegascansPlants.group_of("Wild Grass") == "grass", "reeds, flowers and grasses")
	var olp := PackedByteArray()
	olp.resize(4 * 4 + 3 * 32 + 3 * 4)
	olp.encode_u32(0, 1)
	olp.encode_u32(4, 1)
	olp.encode_u32(8, 3)
	olp.encode_u32(12, 3)
	var tri := [Vector3(0, 0, 0), Vector3(0.5, 0, 0), Vector3(0, 0.6, 0)]
	for i in 3:
		var b := 16 + i * 32
		olp.encode_float(b, tri[i].x)
		olp.encode_float(b + 4, tri[i].y)
		olp.encode_float(b + 8, tri[i].z)
		olp.encode_float(b + 20, 1.0)
		olp.encode_float(b + 24, tri[i].x)
		olp.encode_float(b + 28, tri[i].y)
		olp.encode_u32(16 + 96 + i * 4, i)
	var olv := MegascansPlants.decode(olp)
	_check(olv.size() == 1 and (olv[0][0] as ArrayMesh).get_aabb().size.y > 0.59, "an .olplant's mesh is read")
	_check(MegascansPlants.decode(olp.slice(0, 40)).is_empty(), "a cut-short .olplant reads as nothing")
	var bare := ScannedPlants.new()
	bare.setup(null, 3)
	_check(bare.instances == 0 and bare.get_child_count() == 0, "no hole or no pack, no 3D plants")
	bare.free()
	_check(ScannedPlants.setting_for_biome(Biome.DESERT, FreeAmbience.Setting.PARKLAND) == FreeAmbience.Setting.DESERT
		and ScannedPlants.setting_for_biome(Biome.PARKLAND, FreeAmbience.Setting.SEASIDE) == FreeAmbience.Setting.SEASIDE
		and float(ScannedPlants.BIOME_DENSITY.get(Biome.SNOW, 1.0)) == 0.0, "3D plants follow a designed course's biome")
	# Scanned surfaces (private pack): known slots with a colour map only, and
	# without a pack every material is the flat fallback.
	var surf := ScannedSurfaces.parse('{"slots": {"path": {"albedo": "p.jpg", "normal": "pn.jpg", "size_m": 2.0},'
		+ '"deck": {"normal": "d.jpg"}, "wall": {"albedo": "w.jpg"}, "bench": {"albedo": "b.jpg", "size_m": 99}}}')
	_check(surf.has("path") and not surf.has("deck") and not surf.has("wall"), "surface slots need a colour map and a known name (%s)" % [surf.keys()])
	_check(is_equal_approx(float(surf["bench"]["size_m"]), 20.0), "a surface's size is clamped")
	ScannedSurfaces.region = "us"
	_check(ScannedSurfaces.entry("path", ScannedSurfaces.parse('{"slots": {"path": {"albedo": "a.jpg"}, "path@us": {"albedo": "c.jpg"}, "path@mars": {"albedo": "m.jpg"}}}'))["albedo"] == "c.jpg", "a regional surface wins in its region")
	ScannedSurfaces.region = "uk"
	_check(ScannedSurfaces.entry("path", ScannedSurfaces.parse('{"slots": {"path": {"albedo": "a.jpg"}, "path@us": {"albedo": "c.jpg"}}}'))["albedo"] == "a.jpg", "elsewhere the plain surface")
	ScannedSurfaces.region = ""
	_check(ScannedSurfaces.region_for(Vector2(56.28, -3.75), FreeAmbience.Setting.PARKLAND) == "uk" and ScannedSurfaces.region_for(Vector2(35.19, -79.47), FreeAmbience.Setting.PARKLAND) == "us", "Gleneagles is British, Pinehurst American")
	_check(ScannedSurfaces.region_for(Vector2(20.0, -155.8), FreeAmbience.Setting.SEASIDE) == "tropical" and ScannedSurfaces.region_for(Vector2(22.9, -109.8), FreeAmbience.Setting.DESERT) == "desert", "Hawaii tropical, Cabo desert")
	_check(ScannedSurfaces.region_for(Vector2(NAN, NAN), FreeAmbience.Setting.PARKLAND) == "", "an unknown place has no region")
	var flat := StandardMaterial3D.new()
	var had_free := FreeAssets.free_pack
	FreeAssets.free_pack = false
	ScannedSurfaces._loaded = false
	ScannedSurfaces._slots = {}
	ScannedSurfaces._mats = {}
	_check(ScannedSurfaces.uv_material("path", 2.5, flat) == flat and ScannedSurfaces.triplanar_material("bench", null) == null, "no pack, no scans: flat materials stay")
	FreeAssets.free_pack = had_free
	ScannedSurfaces._loaded = false
	ScannedSurfaces._slots = {}
	ScannedSurfaces._mats = {}
	# The free pack (docs/free-pack.md), when fetched, fills every part the
	# private pack would.
	if had_free and FileAccess.file_exists(FreeAssets.FREE_PACK_DIR + "surfaces/surfaces.json"):
		_check(FreeAssets.pack_dir("surfaces/surfaces.json") != "" and ScannedSurfaces.uv_material("path", 2.5, flat) != flat, "the free pack scans the cart paths")
		_check(not RockField.rocks().is_empty() and RockField.mesh(str(RockField.rocks()[0]["id"])) != null and RockField.material(str(RockField.rocks()[0]["id"])).albedo_texture != null, "the free pack has rocks with their scans")
		_check(not MegascansPlants.plants().is_empty() and not MegascansPlants.meshes(MegascansPlants.plants()[0]).is_empty(), "the free pack has 3D plants")
		_check(not (MegascansDebris.pack()["props"] as Array).is_empty() and MegascansDebris.mesh(MegascansDebris.pack()["props"][0]) != null, "the free pack has woodland debris")
	_check(far_air < 70.0, "the follow camera keeps the ball in sight in the air (%.1f m)" % far_air)
	_check(rest_gap > 4.0 and rest_gap < 11.0 and cam.y < 3.0 and cam.z < 215.0, "the follow camera settles low behind the ball at rest (%s)" % cam)
	_check((late[0] as Vector3).z > 240.0, "pin camera stands beyond the pin")
	var side := ShotDirector.plan(shot, Vector3(0, 0, 400), terrain, behind, false, 2)
	_check(side.cut_cams[1] == ShotDirector.Cam.SIDE, "variant 2 cuts side-on")
	_check(side.cut_cams[2] == ShotDirector.Cam.LANDING, "far from the pin: landing camera")
	# A tree where the landing camera would stand: it moves out of the canopy.
	var usual: Vector3 = side.fixed[ShotDirector.Cam.LANDING]
	var wooded := FlatTerrain.new()
	wooded.obstacles = ObstacleField.new()
	wooded.obstacles.add_cylinder(usual.x, usual.z, 5.0, 2.0, 14.0, ObstacleField.Kind.CANOPY)
	wooded.obstacles.finalize()
	_check(ShotDirector.near_obstacle(wooded, usual), "the usual landing spot is inside the tree")
	var moved := ShotDirector.plan(shot, Vector3(0, 0, 400), wooded, behind, false, 2)
	var spot: Vector3 = moved.fixed[ShotDirector.Cam.LANDING]
	_check(not ShotDirector.near_obstacle(wooded, spot), "landing camera stands clear of the tree (%s)" % spot)
	_check(ShotDirector.view_clear(wooded, spot, shot.first_landing + Vector3.UP), "landing camera sees the landing")
	# A grandstand where the pin camera would stand (the gallery's blockers).
	var pin_spot: Vector3 = d.fixed[ShotDirector.Cam.PIN]
	var stand := ObstacleField.new()
	stand.add_box(pin_spot + Vector3(0, 1.0, 2.0), Basis.IDENTITY, Vector3(12.0, 3.0, 4.0), ObstacleField.Kind.SOLID)
	stand.finalize()
	var dodged := ShotDirector.plan(shot, pin, terrain, behind, false, 0, stand)
	var pin_now: Vector3 = dodged.fixed[ShotDirector.Cam.PIN]
	_check(not ShotDirector.near_obstacle(terrain, pin_now, stand), "pin camera keeps out of the grandstand (%s)" % pin_now)
	var putt := ShotDirector.plan(shot, pin, terrain, behind, true, 0)
	_check(putt.cut_cams.size() == 1 and putt.cut_cams[0] == ShotDirector.Cam.PUTT, "putts track the ball")
	# The putting camera holds where the player's view stood for the first
	# PUTT_HOLD_M, then trails the ball at that distance down the line: it
	# never runs past the golfer or ends up over the ball looking down.
	var putt_shot := ShotResult.new()
	for i in 81:
		var pt := i * 0.05
		putt_shot.add_sample(pt, Vector3(0.0, 0.0, 8.0 * (1.0 - pow(1.0 - pt / 4.0, 2.0))))
	putt_shot.rest = Vector3(0, 0, 8)
	putt_shot.time_s = 4.0
	var pd := ShotDirector.plan(putt_shot, Vector3(0, 0, 8.2), terrain, Vector3(0, 1.2, -2.6), true, 0)
	var pcam := Vector3(0, 1.2, -2.6)
	var held := true
	var worst_tilt := 0.0
	for f in 5 * 60:
		var ft := f / 60.0
		var b := putt_shot.position_at(ft)
		var pose: Array = pd.step(ft, b, pcam, 1.0 / 60.0)
		pcam = pose[0]
		if b.z < ShotDirector.PUTT_HOLD_M - 0.05 and pcam.distance_to(Vector3(0, 1.2, -2.6)) > 0.01:
			held = false
		var lk: Vector3 = pose[1]
		worst_tilt = maxf(worst_tilt, atan2(pcam.y - lk.y, Vector2(lk.x - pcam.x, lk.z - pcam.z).length()))
	_check(held, "the putting camera holds still for the first metres of the putt")
	_check(pcam.z < 8.0 - 3.0 and pcam.z > 0.0, "then trails the ball down the line, well short of it (%.1f m)" % pcam.z)
	_check(worst_tilt < deg_to_rad(25.0), "and never looks steeply down at the turf (%.0f degrees)" % rad_to_deg(worst_tilt))

	_check_near(GreenGrid.slope_percent(Vector3.UP), 0.0, 1e-6, "flat green has no slope")
	_check_near(GreenGrid.slope_percent(Vector3(0.03, 1.0, 0.04).normalized()), 5.0, 1e-3, "slope in percent")
	var grid := GreenGrid.new()
	grid.build(terrain, Vector3(0, 0, 0), Vector3(0, 0, 8))
	_check(grid.mesh.get_surface_count() == 1, "green grid builds")
	grid.free()
	# The sim look (Broadcast, Tour): faint white grid on flat ground, a thin
	# white aim ring, and a putt ring that rims the cup instead of a hoop.
	_check(GreenGrid.slope_color(0.0).s < 0.05 and GreenGrid.slope_color(0.0).a >= 0.35 and GreenGrid.slope_color(0.0).a <= 0.5,
		"TV grid is a clear but see-through white on flat ground")
	_check(GreenGrid.slope_color(GreenGrid.STEEP_PERCENT).a > GreenGrid.slope_color(0.0).a, "steep lines stand out more than flat ones")
	var sim_aim := GolfRound.aim_style(true)
	var links_aim := GolfRound.aim_style(false)
	var putt_r: float = sim_aim.putt
	var putt_in: float = sim_aim.putt_inner
	_check(putt_r * putt_in > 0.054 + 0.01 and putt_r < 0.5 * float(links_aim.putt), "sim putt ring rims the 108 mm cup, far smaller than Links' (%.3f m)" % putt_r)
	_check(float(sim_aim.inner) > float(links_aim.inner) and (sim_aim.colour as Color).a < (links_aim.colour as Color).a and (sim_aim.colour as Color).s < 0.05,
		"sim aim ring is a thinner, fainter white line")
	_check(BallTracer.CORE.r <= 1.0 and BallTracer.HEAD_FLARE < 2.0, "tracer has no hot core or fireball")

	var course := PlaceholderCourseLoader.new().load_course("")
	var map := HoleMap.make(course.holes[0])
	_check(map.get_width() == HoleMap.WIDTH * HoleMap.RES and map.get_height() == HoleMap.HEIGHT * HoleMap.RES, "hole map size")
	var h0 := course.holes[0]
	var built := HoleMap.build(h0)
	var tee_px := built.to_px(h0.tee)
	var pin_px := built.to_px(h0.pin)
	_check(pin_px.y < tee_px.y and Rect2(Vector2.ZERO, Vector2(HoleMap.WIDTH, HoleMap.HEIGHT)).has_point(pin_px), "map: pin above the tee, on the map")

	# Tour graphics: the driving zone splits the lines three ways.
	if h0.par > 3:
		var aim := rad_to_deg(atan2(h0.pin.x - h0.tee.x, h0.pin.z - h0.tee.z))
		var zone := DrivingZone.compute(h0, h0.tee, aim, 230.0, 0, 4.0)
		if not zone.is_empty():
			_check_near(zone.left + zone.hit + zone.right, 1.0, 1e-4, "driving zone chances add up")
			_check(zone.lo < zone.hi and zone.anchors.size() == 3, "driving zone has a fairway window and three labels")
			_check(zone.score_hit <= zone.score_left + 0.5 and zone.score_hit > 1.0, "fairway scores no worse than a miss")
	_check_near(DrivingZone._cdf(0.0), 0.5, 1e-6, "normal cdf at 0")
	_check_near(DrivingZone._cdf(1.0), 0.8413447, 1e-5, "normal cdf at 1")
	_check(PuttRead.aim_text(0.0) == "Straight", "putt read: straight")
	_check(PuttRead.aim_text(1.45) == "4' 9\" left", "putt read: feet and inches left; got %s" % PuttRead.aim_text(1.45))
	_check(PuttRead.aim_text(-0.1) == "4\" right", "putt read: inches right")
	_check(PuttRead.slope_text(0.2, 10.0) == "2.0% uphill", "putt read: slope")
	_check(TourGraphics._short("JORDAN SMITH") == "J. SMITH", "rail names")

	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var holed := ShotResult.new()
	holed.outcome = ShotResult.Outcome.HOLED
	var line: Array = Commentary.pick(holed, Surface.Type.GREEN, false, 0.0, 140.0, rng)
	_check(line[1] == Commentary.Crowd.ROAR and Commentary.HOLED_LONG.has(line[0]), "holed approach roars")
	var wet := ShotResult.new()
	wet.outcome = ShotResult.Outcome.WATER
	_check(Commentary.pick(wet, Surface.Type.WATER, false, 50.0, 150.0, rng)[1] == Commentary.Crowd.GROAN, "water groans")
	var rolled_putt := ShotResult.new()
	_check(Commentary.PUTT.has(Commentary.pick(rolled_putt, Surface.Type.GREEN, true, 0.6, 12.0, rng)[0]), "lag putt: good pace")
	_check(Commentary.PUTT_LONG.has(Commentary.pick(rolled_putt, Surface.Type.GREEN, true, 4.0, 10.0, rng, true)[0]), "putt well past: too firm")
	_check(Commentary.PUTT_SHORT.has(Commentary.pick(rolled_putt, Surface.Type.GREEN, true, 4.0, 10.0, rng, false)[0]), "putt well short: left short")
	var by_cup := ShotResult.new()
	by_cup.points = PackedVector3Array([Vector3(0, 0, -1), Vector3(0.02, 0, 1)])
	_check(Commentary.lipped(by_cup, Vector3.ZERO) and not Commentary.lipped(by_cup, Vector3(0.3, 0, 0)), "lip-out: the line crossed the cup")
	_check(Commentary.NEAR_SHORT.has(Commentary.pick(rolled_putt, Surface.Type.GREEN, true, 0.25, 6.0, rng)[0]), "a foot short is no lip-out")
	_check(Commentary.PUTT_OFF.has(Commentary.pick(rolled_putt, Surface.Type.FAIRWAY, true, 10.0, 19.0, rng, true)[0]), "putt off the green")
	# Bare ground off the grass is named for what it is, and still plays as deep rough.
	var off_grass := ShotResult.new()
	_check(Commentary.BARE[Biome.DESERT].has(Commentary.pick(off_grass, Surface.Type.DEEP_ROUGH, false, 60.0, 150.0, rng, false, false, Biome.DESERT)[0]), "desert commentary off the grass")
	_check(Commentary.ROUGH.has(Commentary.pick(off_grass, Surface.Type.DEEP_ROUGH, false, 60.0, 150.0, rng)[0]), "parkland deep rough stays rough")
	# An approach on the fringe isn't "on the putting surface" (the shot card says Fringe).
	_check(Commentary.FRINGE.has(Commentary.pick(off_grass, Surface.Type.FRINGE, false, 10.0, 170.0, rng)[0]), "fringe approach: fringe line")
	_check(Commentary.GREEN.has(Commentary.pick(off_grass, Surface.Type.GREEN, false, 10.0, 170.0, rng)[0]), "green approach: green line")
	_check(Biome.lie_name(Biome.TROPICAL, Surface.Type.DEEP_ROUGH) == "Lava" and Biome.lie_name(Biome.SNOW, Surface.Type.DEEP_ROUGH) == "Snow"
		and Biome.lie_name(Biome.DESERT, Surface.Type.ROUGH) == "Rough" and Biome.lie_name(Biome.PARKLAND, Surface.Type.DEEP_ROUGH) == "Deep rough", "lie names by biome")

	# Golfer voice lines, by what the shot did.
	_check(GolferVoice.event_for(wet, Surface.Type.WATER, false, false, 4, 2, 50.0, 150.0, false) == "In Water", "voice: water")
	var rolled := ShotResult.new()
	_check(GolferVoice.event_for(rolled, Surface.Type.GREEN, true, false, 4, 3, 3.0, 8.0, true) == "Putt Too Hard", "voice: putt past")
	_check(GolferVoice.event_for(rolled, Surface.Type.GREEN, true, false, 4, 3, 3.0, 8.0, false) == "Putt Too Soft", "voice: putt short")
	_check(GolferVoice.event_for(holed, Surface.Type.GREEN, true, false, 4, 3, 0.0, 12.0, false) == "Birdie", "voice: birdie")
	_check(GolferVoice.event_for(holed, Surface.Type.GREEN, false, true, 3, 1, 0.0, 150.0, false) == "Hole In One!", "voice: ace")
	var drive := ShotResult.new()
	drive.total_m = 250.0
	_check(GolferVoice.event_for(drive, Surface.Type.FAIRWAY, false, true, 4, 1, 150.0, 400.0, false) == "Great Tee Shot", "voice: big drive")

	# Timed lines: at impact, in flight and on landing.
	_check(GolferVoice.swing_event(1.0, 0.0, false) == "Perfect Swing", "voice: perfect swing")
	_check(GolferVoice.swing_event(0.8, 0.7, false) == "Bad Swing", "voice: bad swing")
	_check(GolferVoice.swing_event(1.0, 0.0, true) == "", "voice: no swing line on putts")
	var flown := ShotResult.new()
	flown.carry_m = 250.0
	flown.total_m = 290.0
	_check(GolferVoice.flight_event(flown, false, true, 150.0, false, 0.0) == "Crush Tee Shot", "voice: crushed drive")
	_check(GolferVoice.flight_event(flown, false, true, 150.0, false, 30.0) == "Hook", "voice: hook")
	_check(GolferVoice.flight_event(flown, false, true, 150.0, false, -30.0) == "Slice", "voice: slice")
	_check(GolferVoice.flight_event(flown, false, false, 4.0, false, 0.0) == "Straight at  pin", "voice: at the pin")
	_check(GolferVoice.flight_event(wet, false, false, 50.0, false, 0.0) == "Water", "voice: heading for water")
	_check(GolferVoice.flight_event(rolled, true, false, 3.0, true, 0.0) == "Putt Too Hard", "voice: putt racing past")
	_check(GolferVoice.flight_event(rolled, true, false, 1.0, false, -0.3) == "Putt Push (right hand)", "voice: pushed putt")
	_check(GolferVoice.landing_event(flown, true, 150.0, false) == "Tee Shot Roll", "voice: drive rolls out")
	_check(GolferVoice.landing_event(flown, false, 5.0, false) == "Approach Near-Pin", "voice: lands near the pin")
	_check(GolferVoice.landing_event(flown, false, 20.0, true) == "Approach Long", "voice: lands long")
	_check(GolferVoice.bank_for(PackedStringArray(["P/NONE.SSF", "P/MALE1_1.SSF", "P/ERIC_1.SSF"]), "ERIC.L3") == "P/ERIC_1.SSF", "voice bank by golfer")
	_check(GolferVoice.bank_for(PackedStringArray(["P/NONE.SSF", "P/MALE1_1.SSF"]), "ERIC.L3") == "P/MALE1_1.SSF", "default voice bank")

	# SOUNDS.LS entries keep their block header before the RIFF data.
	var wav := PackedByteArray()
	wav.resize(LsArchiveFile.BLOCK_HEADER_SIZE)
	wav.append_array("RIFF".to_ascii_buffer())
	wav.append_array(PackedByteArray([36, 0, 0, 0]))
	wav.append_array("WAVEfmt ".to_ascii_buffer())
	wav.append_array(PackedByteArray([16, 0, 0, 0, 1, 0, 1, 0, 0x22, 0x56, 0, 0, 0x44, 0xac, 0, 0, 2, 0, 16, 0]))
	wav.append_array("data".to_ascii_buffer())
	wav.append_array(PackedByteArray([4, 0, 0, 0, 0, 0, 0, 0]))
	_check(MenuSounds._stream(wav) != null, "menu sound past the block header")


## The hole flyover glides: even speed with no spikes, no sudden turns or
## bobbing, and it stays clear of the ground, also on a route as ragged as
## a mapped real course gives (points bunched up, zig-zagging, one on the
## tee and one by the pin).
func _test_smooth_flyover() -> void:
	var course := PlaceholderCourseLoader.new().load_course("")
	for ragged in [false, true]:
		for h in [0, 3, 6]:
			var hole: HoleData = course.holes[h]
			var real := hole
			if ragged:
				real = HoleData.new()
				real.number = hole.number
				real.tee = hole.tee
				real.pin = hole.pin
				real.terrain = hole.terrain
				var tee := Vector2(hole.tee.x, hole.tee.z)
				var pin := Vector2(hole.pin.x, hole.pin.z)
				var side := (pin - tee).normalized().orthogonal()
				real.route.append(tee)
				for k in range(1, 24):
					real.route.append(tee.lerp(pin, k / 24.0) + side * (6.0 if k % 2 == 0 else -6.0))
				real.route.append(pin + side * 2.0)
			var cam := RoundCamera.new()
			root.add_child(cam)
			cam.terrain = real.terrain if real.terrain != null else course.terrain
			cam.start_flyover(real)
			var dt := 1.0 / 60.0
			var prev := cam.position
			var prev_v := Vector3.ZERO
			var prev_fwd := -cam.global_transform.basis.z
			var prev_w := 0.0
			var worst_acc := 0.0
			var worst_turn := 0.0
			var lowest := INF
			var frames := 0
			while frames < 2000:
				cam.update(dt, 0.0, real.tee)
				if not cam.flying():
					break
				var v := (cam.position - prev) / dt
				var fwd := -cam.global_transform.basis.z
				var w := rad_to_deg(prev_fwd.angle_to(fwd)) / dt
				if frames > 1:
					worst_acc = maxf(worst_acc, (v - prev_v).length() / dt)
					worst_turn = maxf(worst_turn, absf(w - prev_w) / dt)
				lowest = minf(lowest, cam.position.y - cam.terrain.height_at(cam.position.x, cam.position.z))
				prev = cam.position
				prev_v = v
				prev_fwd = fwd
				prev_w = w
				frames += 1
			cam.free()
			var what := "hole %d%s" % [hole.number, " (ragged route)" if ragged else ""]
			_check(frames > 60 and frames < 2000, "the flyover of %s ends by itself (%d frames)" % [what, frames])
			_check(worst_acc < 90.0, "the flyover of %s changes speed and line smoothly (%.0f m/s2)" % [what, worst_acc])
			_check(worst_turn < 90.0, "the flyover of %s turns smoothly (%.0f deg/s2)" % [what, worst_turn])
			_check(lowest > 5.0, "the flyover of %s stays well clear of the ground (%.1f m)" % [what, lowest])
	# A slow frame (the course streaming in) slows the glide, never jumps it.
	var hole1: HoleData = course.holes[0]
	var cam := RoundCamera.new()
	root.add_child(cam)
	cam.terrain = hole1.terrain if hole1.terrain != null else course.terrain
	cam.start_flyover(hole1)
	cam.update(1.0 / 60.0, 0.0, hole1.tee)
	var before := cam.position
	cam.update(0.5, 0.0, hole1.tee)
	_check(cam.position.distance_to(before) < 2.0, "a half-second hitch moves the flyover on by about one frame (%.1f m)" % cam.position.distance_to(before))
	# Paused frames (delta 0) don't stall it once play resumes.
	for i in 30:
		cam.update(0.0, 0.0, hole1.tee)
	var t0 := cam.flyover_progress()
	for i in 30:
		cam.update(1.0 / 30.0, 0.0, hole1.tee)
	_check(cam.flyover_progress() > t0 + 0.05, "the flyover carries on after a pause")
	cam.free()


## A round in each presentation, with a replay, a flyover and the green grid.
func _test_broadcast_round() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	var panel := Control.new()
	root.add_child(panel)
	SceneFade.pop_in(panel)
	_check(panel.modulate.a == 0.0, "panels fade in from transparent")
	panel.free()
	game.graphics.presentation = GraphicsSettings.Presentation.BROADCAST
	game._apply_graphics()
	game.start_round()
	_check(game.camera.flying(), "broadcast holes open with a flyover")
	for i in 60:
		game._process(0.2)
	_check(not game.camera.flying(), "the flyover ends by itself")
	game.auto_play_step()
	_check(game.state == GolfRound.State.FLIGHT, "shot in flight")
	_check(game.camera.director != null, "broadcast cameras direct the shot")
	for i in 3:
		game._process(0.5)
	game.auto_play_step()
	_check(game.state == GolfRound.State.SHOT_RESULT, "shot result")
	_check(game.start_replay(), "replay starts")
	var frames := 0
	while game._replaying and frames < 400:
		game._process(0.1)
		frames += 1
	_check(not game._replaying, "replay ends")
	_check(game.state == GolfRound.State.SHOT_RESULT, "replay leaves the result up")
	game.hud.overlay.notification(CanvasItem.NOTIFICATION_DRAW)
	_check(game.hud.overlay.glass.panel_count() > 0, "broadcast panels are frosted glass")
	_check(game.hud.hint.visible and not game.hud.hint_tab.visible, "key hints up on the first hole")
	game.start_hole(1)
	_check(not game.hud.hint.visible and game.hud.hint_tab.visible, "key hints folded from the second hole")
	var f1 := InputEventKey.new()
	f1.keycode = KEY_F1
	f1.pressed = true
	game._unhandled_input(f1)
	_check(game.hud.hint.visible, "F1 brings the key hints back")
	game._unhandled_input(f1)
	_check(not game.hud.hint.visible, "and folds them again")
	game.start_hole(0)
	var steps := 0
	while not (game.state == GolfRound.State.AIM and game.clubs[game.club_index].is_putter) and steps < 40 \
			and game.state != GolfRound.State.ROUND_DONE:
		game.auto_play_step()
		steps += 1
	if game.state == GolfRound.State.AIM and game.lie == Surface.Type.GREEN:
		_check(game.green_grid.visible, "green grid on the green")
	game.graphics.presentation = GraphicsSettings.Presentation.CLASSIC
	game._apply_graphics()
	_check(not game.hud.overlay.visible and not game.green_grid.visible, "classic hides the broadcast pieces")
	game.start_hole(1)
	_check(game.hud.hint.visible, "classic keeps the key hints")
	game.start_round()
	_check(not game.camera.flying(), "classic has no flyover")
	steps = 0
	while game.state != GolfRound.State.ROUND_DONE and steps < 600:
		game.auto_play_step()
		steps += 1
	_check(game.state == GolfRound.State.ROUND_DONE, "classic round finishes")
	game.graphics.presentation = GraphicsSettings.Presentation.BROADCAST
	game._apply_graphics()
	# Tour: the tour graphics on top of Broadcast.
	game.graphics.presentation = GraphicsSettings.Presentation.TOUR
	game._apply_graphics()
	_check(game.tour and game.hud.tour.visible and game.hud.overlay.tour, "tour graphics on")
	game.start_round()
	game.camera.end_flyover()
	game._update_hud()
	_check(not game.hud.tour.state.is_empty() and game.hud.tour.state.rows.size() == game.scoring.names.size(), "tour rail has every player")
	if game.hole.par > 3:
		_check(game.driving_zone.visible == not game.hud.tour.zone.is_empty(), "driving zone drawn when there is one")
	steps = 0
	while not (game.state == GolfRound.State.AIM and game.clubs[game.club_index].is_putter) and steps < 40 \
			and game.state != GolfRound.State.ROUND_DONE:
		game.auto_play_step()
		steps += 1
	if game.state == GolfRound.State.AIM and game.lie == Surface.Type.GREEN:
		_check(not game.hud.tour.putt.is_empty() and game.putt_read.visible, "putt read on the green")
		_check(not game.driving_zone.visible, "no driving zone on the green")
	_check(game._tour_dots.size() > 0, "shots marked on the tour map")
	game.graphics.presentation = GraphicsSettings.Presentation.BROADCAST
	game._apply_graphics()
	_check(not game.hud.tour.visible and not game.putt_read.visible, "broadcast hides the tour graphics")


## A stick (or finger) swing through AnalogSwing into Links 2003's mouse
## swing: pulled `back` of the way over 40 frames, held 10 (with a little
## jitter if asked), then pushed all the way forward over `flick` frames.
func _analog_club(shot: int, club: int, back: float, flick: int, jitter := false) -> LinksMouse.MouseClub:
	var mc := LinksMouse.MouseClub.new(3, shot, club, LinksMouse.meter_for(1920))
	var rng := LinksLaunch.Rand.new(7)
	var tracker := AnalogSwing.Tracker.new(AnalogSwing.reach_px(shot, club))
	var pending := 0.0
	for f in 300:
		if mc.done():
			break
		var s := 0.0
		if f < 40:
			s = back * (f + 1) / 40.0
		elif f < 50:
			s = back - (0.02 if jitter and f % 2 == 0 else 0.0)
		else:
			var u := minf(1.0, (f - 49) / float(flick))
			s = back - (back + 1.0) * u * u * (3.0 - 2.0 * u)
		pending += tracker.feed(Vector2(0.0, s)).y
		var dy := int(pending)
		pending -= dy
		mc.step(0, dy, rng)
		if f == 49 and jitter:
			_check(mc.phase == LinksMouse.Phase.BACKSWING, "stick jitter at the top doesn't start the downswing")
	return mc


func _analog_power(mc: LinksMouse.MouseClub) -> float:
	if mc.phase != LinksMouse.Phase.IMPACT:
		return -1.0
	return LinksMouse.swing(mc.stroke, LinksLaunch.Rand.new(3)).power


func _test_analog_swing() -> void:
	# The ball at true size: 42.67 mm close up, never under 0.3% of the view
	# far away, and far smaller than Links 2003's bigger-far-away ball.
	_check_near(GolfRound.ball_radius(4.0, 50.0, true), BallPhysics.RADIUS, 1e-9, "true-size ball close up")
	var far := GolfRound.ball_radius(100.0, 50.0, true)
	_check_near(far * 2.0 / (2.0 * 100.0 * tan(deg_to_rad(25.0))), GolfRound.BALL_MIN_SCREEN, 1e-6, "true-size ball far away keeps a few pixels")
	_check(far < GolfRound.ball_radius(100.0, 50.0, false) * 0.5, "true-size ball is smaller than Links' far away")
	_check(AnalogSwing.dead_zone(0.1) == 0.0 and AnalogSwing.dead_zone(1.0) == 1.0, "stick dead zone")
	_check_near(AnalogSwing.dead_zone(-0.56), -0.5, 1e-6, "stick dead zone rescales")
	_check(AnalogSwing.touch(Vector2(0, 100), Vector2(0, 500), 1000.0) == Vector2(0, 1), "a finger 40% of the screen back is a full deflection")
	var t := AnalogSwing.Tracker.new(100.0)
	_check(t.feed(Vector2(0, 0.5)) == Vector2(0, 50), "tracker moves the mouse back")
	_check(t.feed(Vector2(0.1, 0.48)).is_equal_approx(Vector2(10, 0)), "tracker waits at the top")
	var down := t.feed(Vector2(0.1, 0.4))
	_check(t.coming_down() and down.y < 0.0, "tracker comes down")
	_check_near(AnalogSwing.reach_px(LinksMouse.Shot.PUTT, LinksMouse.PUTTER), 1000.0 / 0.75, 1e-6, "putt reach")
	# A full swing: all the way back gives about the mouse's usual backswing,
	# and a brisk flick hits the driver near its best; a slow push less.
	var full := _analog_club(LinksMouse.Shot.FULL, 0, 1.0, 10, true)
	_check(full.phase == LinksMouse.Phase.IMPACT, "stick driver strikes")
	_check(full.stroke.backswing > 0.75 and full.stroke.backswing < 0.95, "stick driver backswing %f" % full.stroke.backswing)
	var flick := _analog_power(full)
	_check(flick > 75.0, "stick driver flick power %f" % flick)
	var slow := _analog_power(_analog_club(LinksMouse.Shot.FULL, 0, 1.0, 40))
	_check(slow > 0.0 and slow < flick, "a slow push hits softer: %f" % slow)
	var half := _analog_club(LinksMouse.Shot.FULL, 0, 0.5, 10)
	_check(half.phase == LinksMouse.Phase.IMPACT and half.stroke.backswing > 0.35 and half.stroke.backswing < 0.6,
			"half the stick is about half a backswing")
	# Putts follow the stick: all the way back fills the meter, half is half.
	var putt := _analog_club(LinksMouse.Shot.PUTT, LinksMouse.PUTTER, 1.0, 10)
	var short := _analog_club(LinksMouse.Shot.PUTT, LinksMouse.PUTTER, 0.5, 10)
	_check(putt.phase == LinksMouse.Phase.IMPACT and putt.stroke.backswing > 0.95, "stick putt fills the meter")
	_check(short.phase == LinksMouse.Phase.IMPACT and short.stroke.backswing > 0.3 and short.stroke.backswing < 0.6,
			"half a stick putt")
	_check(_analog_power(short) < _analog_power(putt), "a shorter putt stroke is softer")
	var chip := _analog_club(LinksMouse.Shot.CHIP, 16, 1.0, 10)
	_check(chip.phase == LinksMouse.Phase.IMPACT and chip.stroke.backswing > 0.7, "stick chip")


func _touch(game: GolfRound, pressed: bool, at: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.pressed = pressed
	e.position = at
	game._input(e)


func _drag(game: GolfRound, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = at
	game._input(e)
	game.hud.mouse_swing.advance(1.0 / 60.0)


func _stick(game: GolfRound, y: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = JOY_AXIS_RIGHT_Y
	e.axis_value = y
	game._unhandled_input(e)
	game.hud.mouse_swing.advance(1.0 / 60.0)


func _ready_to_aim(game: GolfRound) -> void:
	GolfRound.setup = null
	game.graphics.presentation = GraphicsSettings.Presentation.CLASSIC
	game._apply_graphics()
	game.start_round()
	if game.camera.flying():
		game.camera.end_flyover()
	if game.hud.hand_over.visible:
		game.hud.hand_over.close()


## Shows the Swing button as on a touch screen, past its pause, and
## returns where to tap it.
func _swing_spot(game: GolfRound) -> Vector2:
	game.hud.touch_pad.visible = true
	game.hud.swing_button.visible = true
	game._aim_ready_ms = 0
	return game.hud.swing_button.get_global_rect().get_center()


func _test_touch_and_stick_swings() -> void:
	var game := _game
	if not game.is_node_ready():
		return
	var presentation := game.graphics.presentation
	_ready_to_aim(game)
	_check(game.state == GolfRound.State.AIM, "touch: aiming")
	var h := game.get_viewport().get_visible_rect().size.y
	# On a touch screen the swing starts only from the Swing button, and
	# not straight after the shot is set up.
	game.hud.touch_pad.visible = true
	game._prepare_shot(true)
	game.hud.swing_button.visible = true
	var from := game.hud.swing_button.get_global_rect().get_center()
	var course_spot := Vector2(from.x * 0.5, h * 0.6)
	_touch(game, true, course_spot)
	_touch(game, false, course_spot)
	_check(game.state == GolfRound.State.AIM and not game.hud.meter.is_swinging(), "touch: a tap on the course doesn't start the swing")
	_touch(game, true, from)
	_touch(game, false, from)
	_check(game.state == GolfRound.State.AIM, "touch: the Swing button waits a moment after the shot is set up")
	from = _swing_spot(game)
	# The mouse events a touch screen makes up don't start the mouse swing.
	var fake := InputEventMouseButton.new()
	fake.device = InputEvent.DEVICE_ID_EMULATION
	fake.button_index = MOUSE_BUTTON_LEFT
	fake.pressed = true
	game._unhandled_input(fake)
	_check(game.state == GolfRound.State.AIM and not game.hud.mouse_swing.is_swinging(), "touch: made-up mouse ignored")
	# A tap starts the PowerStroke meter.
	_touch(game, true, from)
	_touch(game, false, from)
	_check(game.state == GolfRound.State.SWING and game.hud.meter.is_swinging(), "touch: a tap starts the meter")
	# The mouse click the browser makes up from that tap doesn't click the
	# meter a second time.
	var compat := InputEventMouseButton.new()
	compat.button_index = MOUSE_BUTTON_LEFT
	compat.pressed = true
	game._unhandled_input(compat)
	_check(game.hud.meter.phase == SwingMeter.Phase.BACKSWING and game.hud.meter.power_position == 0,
			"touch: the made-up click after a tap is ignored")
	# Taps two and three set the power and the accuracy the moment they land,
	# even over the HUD's panels. Run the meter past its earliest power
	# position, or the power would wait for it.
	for f in 300:
		if game.hud.meter.run.pos >= LinksPowerStroke.MIN_POWER[LinksPowerStroke.Mode.FULL] + 5:
			break
		game.hud.meter._process(1.0 / 60.0)
	_touch(game, true, from)
	_touch(game, false, from)
	_check(game.hud.meter.power_position > 0, "touch: the second tap sets the power")
	for f in 300:
		if game.hud.meter.phase != SwingMeter.Phase.DOWNSWING:
			break
		if game.hud.meter.value <= 0.02:
			break
		game.hud.meter._process(1.0 / 60.0)
	_touch(game, true, from)
	_check(game.state == GolfRound.State.FLIGHT, "touch: the third tap strikes the ball")
	# Neither that tap's release, its made-up clicks nor a quick second tap
	# skips the flight: the ball is seen in the air.
	_touch(game, false, from)
	game._unhandled_input(fake)
	game._unhandled_input(compat)
	_touch(game, true, from)
	_touch(game, false, from)
	_check(game.state == GolfRound.State.FLIGHT, "touch: the strike doesn't skip the flight")
	game.shot_time = GolfRound.FLIGHT_SKIP_GRACE_S + 0.1
	_touch(game, true, from)
	_touch(game, false, from)
	_check(game.state != GolfRound.State.FLIGHT, "touch: a later tap skips the flight")
	# One tap after the shot moves on, and only that: its made-up click
	# doesn't also move on, and the touch doesn't start the next swing.
	if game.state == GolfRound.State.SHOT_RESULT:
		game._unhandled_input(fake)
		_check(game.state == GolfRound.State.SHOT_RESULT, "touch: the made-up click doesn't end the shot result")
		_touch(game, true, from)
		_touch(game, false, from)
		_check(game.state != GolfRound.State.SHOT_RESULT and game.state != GolfRound.State.SWING and not game.hud.meter.is_swinging(),
				"touch: a tap after the shot moves on without starting the next swing")
	game._touch_ms = -100000
	# A swipe: drag back 40% of the screen, then flick up.
	_ready_to_aim(game)
	from = _swing_spot(game)
	_touch(game, true, from)
	for f in 40:
		_drag(game, from + Vector2(0, h * 0.4 * (f + 1) / 40.0))
	_check(game.state == GolfRound.State.SWING and game.hud.mouse_swing.is_swinging(), "touch: swiping back swings")
	_check(game.hud.mouse_swing.club.backswing_percent() > 60.0, "touch: backswing %f" % game.hud.mouse_swing.club.backswing_percent())
	for f in 30:
		if game.state != GolfRound.State.SWING:
			break
		_drag(game, from + Vector2(0, h * 0.4 - h * 0.8 * minf(1.0, (f + 1) / 8.0)))
	_check(game.state == GolfRound.State.FLIGHT, "touch: the flick hits the ball")
	_touch(game, false, from)
	# A swipe called off: lifting the finger before the downswing.
	_ready_to_aim(game)
	from = _swing_spot(game)
	_touch(game, true, from)
	for f in 10:
		_drag(game, from + Vector2(0, h * 0.02 * (f + 1)))
	_touch(game, false, from + Vector2(0, h * 0.2))
	_check(game.state == GolfRound.State.AIM and not game.hud.mouse_swing.is_swinging(), "touch: lifting early calls it off")
	# The right stick: back over 40 frames, then a flick forward.
	_ready_to_aim(game)
	_stick(game, 0.0)
	for f in 40:
		_stick(game, (f + 1) / 40.0)
	_check(game.state == GolfRound.State.SWING and game._swing_input == GolfRound.SwingInput.STICK, "stick: pulling back swings")
	for f in 30:
		if game.state != GolfRound.State.SWING:
			break
		_stick(game, 1.0 - 2.0 * minf(1.0, (f + 1) / 6.0))
	_check(game.state == GolfRound.State.FLIGHT, "stick: the flick hits the ball")
	_stick(game, 0.0)
	# B calls a stick swing off, and the stick must rest before the next.
	_ready_to_aim(game)
	for f in 20:
		_stick(game, (f + 1) / 40.0)
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	b.pressed = true
	game._unhandled_input(b)
	_check(game.state == GolfRound.State.AIM, "stick: B calls it off")
	_stick(game, 0.6)
	_check(game.state == GolfRound.State.AIM, "stick: waits for the stick to rest")
	_stick(game, 0.0)
	_stick(game, 0.5)
	_check(game.state == GolfRound.State.SWING, "stick: swings again from rest")
	game.hud.mouse_swing.reset()
	game._on_mouse_stroke_cancelled()
	_stick(game, 0.0)
	game._touch_ms = -100000
	game.hud.touch_pad.visible = DisplayServer.is_touchscreen_available()
	game.graphics.presentation = presentation
	game._apply_graphics()


## A 15% slope rising towards +z, for the buggy tests.
class TiltedTerrain:
	extends FlatTerrain

	func height_at(_x: float, z: float) -> float:
		return 0.15 * z

	func normal_at(_x: float, _z: float) -> Vector3:
		return Vector3(0.0, 1.0, -0.15).normalized()


## The named pros and made-up field golfers: their numbers, styles and
## scoring averages.
func _test_tour_pros() -> void:
	var roster := TourPro.roster()
	_check(roster.size() == 16, "16 named pros")
	var seen := {}
	for p in roster:
		seen[p.name] = true
		var avg := p.scoring_average()
		_check(avg > -4.0 and avg < 4.0, "%s averages %.2f" % [p.name, avg])
		_check(not p.profile_text().is_empty() and not p.about.is_empty(), "%s has a profile" % p.name)
	_check(seen.size() == 16, "names are unique")
	_check(TourPro.find("callum reid") != null and TourPro.find("Nobody Here") == null, "find by name")
	var avg_pro := TourPro.new()
	_check_near(avg_pro.scoring_average(), TourPro.TOUR_TO_PAR, 1e-9, "the tour average scores the tour average")
	_check(TourPro.find("Kenji Morita").stats[OpponentSkill.STAT_PUTT8] > TourPro.find("Mateo Ibarra").stats[OpponentSkill.STAT_PUTT8], "the best putter putts better")
	var back := TourPro.from_dict(TourPro.find("Marcus Bell").to_dict())
	_check(back.name == "Marcus Bell" and back.stats.size() == 6 and absf(back.aggression - 0.85) < 1e-9, "to_dict round trip")
	# Levels and generated golfers.
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var weekend := TourPro.new()
	weekend.stats = TourPro.level_stats(0.0)
	_check(weekend.scoring_average() > 12.0, "a weekend golfer is well over par (%.1f)" % weekend.scoring_average())
	_check_near(TourPro.level_stats(3.0)[OpponentSkill.STAT_DRIVE_YD], 300.0, 1e-9, "level 3 is the tour average")
	var lv := TourPro.level_for_average(2.0)
	var check := TourPro.new()
	check.stats = TourPro.level_stats(lv)
	_check_near(check.scoring_average(), 2.0, 0.3, "level_for_average")
	var man := TourPro.generate("Test Man", 3.0, false, r)
	var woman := TourPro.generate("Test Woman", 3.0, true, r)
	_check(woman.stats[OpponentSkill.STAT_DRIVE_YD] < man.stats[OpponentSkill.STAT_DRIVE_YD], "the women's tour drives shorter")
	var sk := man.skill()
	_check(sk.strength > 0.5 and sk.strength <= 1.0, "a generated pro's strength")
	# Seats: a Tour pro seat named after a roster pro plays as them.
	var s := RoundSetup.new()
	s.names.assign(["Me", "Seo-yeon Han", "Ann Other"])
	s.computer = _ints([RoundSetup.HUMAN, OpponentSkill.Level.TOUR, OpponentSkill.Level.CLUB])
	_check(s.pro_for(0) == null and s.pro_for(1) != null and s.pro_for(1).name == "Seo-yeon Han" and s.pro_for(2) == null, "pro_for")
	s.pros["Ann Other"] = man.to_dict()
	_check(s.pro_for(2) != null and s.pro_for(2).name == "Test Man", "pro_for from the setup's pros")


## Simulated holes: each golfer's odds keep a real shape and average out to
## their scoring average.
func _test_tournament_hole_odds() -> void:
	for par in [3, 4, 5]:
		for mean in [-0.5, -0.2, 0.0, 0.3, 1.0]:
			var odds := Tournament.hole_odds(par, mean)
			var m := 0.0
			var total := 0.0
			for k in odds.size():
				m += odds[k] * (k + Tournament.FIRST_SCORE)
				total += odds[k]
			_check_near(total, 1.0, 1e-9, "par %d odds add up" % par)
			_check_near(m, mean, 0.01, "par %d odds average %.2f" % [par, mean])
	var round_mean := 4.0 * Tournament.base_mean(3) + 10.0 * Tournament.base_mean(4) + 4.0 * Tournament.base_mean(5)
	_check_near(round_mean, TourPro.TOUR_TO_PAR, 0.05, "the odds add up to the tour average on a par 72")
	# 400 rounds of the average tour pro on a par 72.
	var pars: Array[int] = []
	for p in [4, 4, 3, 4, 5, 4, 3, 4, 5, 4, 4, 3, 4, 5, 4, 3, 4, 5]:
		pars.append(p)
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var sum := 0.0
	var sq := 0.0
	var birdies := 0
	var par4s := 0
	var n := 400
	for _k in n:
		var card := Tournament.simulate_round(pars, TourPro.TOUR_TO_PAR, r.randfn(0.0, 1.0), r)
		var to_par := 0
		for h in pars.size():
			to_par += card[h] - pars[h]
			if pars[h] == 4:
				par4s += 1
				birdies += 1 if card[h] < 4 else 0
		sum += to_par
		sq += to_par * to_par
	var mean := sum / n
	var sd := sqrt(sq / n - mean * mean)
	var birdie_rate := 100.0 * birdies / par4s
	print("  tour average: %.2f to par, sd %.2f, %.1f%% birdies on par 4s" % [mean, sd, birdie_rate])
	_check(absf(mean - TourPro.TOUR_TO_PAR) < 0.4, "average round")
	_check(sd > 2.3 and sd < 3.6, "round-to-round spread like tour players' (%.2f)" % sd)
	_check(birdie_rate > 11.0 and birdie_rate < 20.0, "birdie rate on par 4s")
	_check(Tournament.match_result(PackedInt32Array([3, 4, 4]), PackedInt32Array([4, 5, 4])).text == "2&1", "match result 2&1")
	_check(Tournament.match_result(PackedInt32Array([4, 4, 3]), PackedInt32Array([4, 4, 4])).text == "1 up", "match result 1 up")
	_check(int(Tournament.match_result(PackedInt32Array([4, 4]), PackedInt32Array([4, 4])).winner) == -1, "all square")
	var dormie := Tournament.match_result(PackedInt32Array([3, 3, 3, 4, 4]), PackedInt32Array([4, 4, 4, 4, 4]))
	_check(dormie.text == "3&2" and int(dormie.winner) == 0, "3&2 (%s)" % dormie.text)


func _tournament_pars(n: int) -> Array[int]:
	var pars: Array[int] = []
	var layout := [4, 4, 3, 4, 5, 4, 3, 4, 5, 4, 4, 3, 4, 5, 4, 3, 4, 5]
	for h in n:
		pars.append(layout[h % layout.size()])
	return pars


## Plays the person's group's round: everyone makes par except the person,
## who makes `mine` on every hole.
func _play_tournament_round(t: Tournament, pars: Array[int], mine: int) -> String:
	var s := t.next_setup()
	_check(s != null and s.tournament == t.round_id(), "a setup for the next round")
	_check(t.begin_round(s.tournament, pars), "begin_round")
	var played := {}
	for i in s.names.size():
		var card: Array[int] = []
		for h in pars.size():
			card.append(pars[h] + (mine if i == 0 else 0))
		played[s.names[i]] = card
	return t.record_round(s.tournament, played, pars)


func _test_tournament_stroke_play() -> void:
	Tournament.path = "user://test_tournament.cfg"
	Tournament.remove()
	CourseDifficulty.path = "user://test_course_difficulty.cfg"
	CourseDifficulty.remove()
	var keys: Array[String] = ["", ""]
	var titles: Array[String] = ["Kauri Cliffs Golf Club", "Kauri Cliffs Golf Club"]
	var t := Tournament.create({"player": "Tester", "format": Tournament.Format.STROKE, "rounds": 4, "strength": 3,
		"field_kind": Tournament.Field.MIXED, "field_size": 72, "cut": 2, "purse": 1000000, "weather": Tournament.Weather.CHANGEABLE,
		"tee_times": Tournament.TeeTimes.DRAW, "partners": 2, "seed": 12345}, keys, titles)
	_check(t.names.size() == 72 and t.names[-1] == "Tester", "a field of 72 with the person last")
	_check(t.title == "Kauri Cliffs Open", "named after the course (%s)" % t.title)
	var named := 0
	for n in t.names:
		if TourPro.find(n) != null:
			named += 1
	_check(named == 16, "a world tour field has the named pros (%d)" % named)
	_check(t.has_cut(), "a cut")
	var pars := _tournament_pars(18)
	var s := t.next_setup()
	_check(s.names.size() == 3 and s.pros.size() == 2 and s.wind_level >= Wind.Level.LIGHT, "the group, its pros and the wind")
	_check(s.pro_for(1) != null, "partners play as themselves")
	# The live board moves as the person plays.
	t.begin_round(s.tournament, pars)
	var early := 0
	var late := 0
	for i in t.names.size() - 1:
		early += t.live_thru(i, 0)
		late += t.live_thru(i, 18)
	_check(late > early, "the field plays on while the person does (%d, %d holes)" % [early, late])
	var rows := t.live_rows(9, {"Tester": [4, 4, 3, 4, 5, 4, 3, 4, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0]})
	_check(rows.size() == 72 and str(rows[0].pos) in ["1", "T1"], "live rows")
	var group := t.partner_indexes()
	var text := _play_tournament_round(t, pars, 0)
	print("  " + text)
	# The partners' real rounds (level par here) teach the field how the
	# course plays.
	var want := 0.0
	for i in group:
		want -= t.expected_to_par(i, pars, t.round_winds[0])
	want /= group.size() + CourseDifficulty.PRIOR_ROUNDS
	_check(CourseDifficulty.rounds("") == group.size(), "each partner's round is kept (%d)" % CourseDifficulty.rounds(""))
	_check_near(CourseDifficulty.shift(""), want, 1e-4, "the course shift")
	print("  course shift after round 1: %+.2f a round" % CourseDifficulty.shift(""))
	_check(text.begins_with("Kauri Cliffs Open, round 1: 72 (E)"), "round 1 text (%s)" % text)
	text = _play_tournament_round(t, pars, -1)
	print("  " + text)
	_check(not t.made_cut.is_empty() and t.made_cut[t.player_index()], "-18 after two rounds makes the cut")
	var made := t.made_cut.count(true)
	_check(made >= 50 and made < 72, "top 50 and ties make the cut (%d)" % made)
	t.save()
	var loaded := Tournament.load_saved()
	_check(loaded != null and loaded.round_id() == t.round_id() and loaded.total_of(loaded.player_index()) == -18, "save and load")
	t = loaded
	_play_tournament_round(t, pars, -1)
	text = _play_tournament_round(t, pars, -1)
	print("  " + text)
	_check(t.over() and int(t.result.pos) == 1, "-54 wins (%s)" % text)
	var paid := 0
	for m in t.money:
		paid += m
	_check(paid >= 990000 and paid < 1150000, "the purse is paid out, a little more for places past the cut number (%d)" % paid)
	_check(t.money[t.player_index()] > 150000, "the winner's share (%d)" % t.money[t.player_index()])
	# A missed cut plays the event out.
	var t2 := Tournament.create({"player": "Hacker", "format": Tournament.Format.STABLEFORD, "rounds": 3, "strength": 1,
		"field_size": 48, "cut": 0, "seed": 9}, keys, titles)
	_check(not t2.has_cut(), "no cut")
	_play_tournament_round(t2, pars, 0)
	t2.withdraw()
	_check(t2.over() and str(t2.result.status) == "WD" and t2.rounds_played() == 3, "withdraw plays it out")
	var board := t2.leaderboard_lines(5)
	_check(board.size() >= 5 and board[0].contains("pts"), "a Stableford board (%s)" % board[0])
	Tournament.remove()
	CourseDifficulty.remove()


func _test_tournament_match_play() -> void:
	var keys: Array[String] = [""]
	var titles: Array[String] = [PlaceholderCourseLoader.NAME]
	var t := Tournament.create({"player": "Tester", "format": Tournament.Format.MATCH, "field_size": 8, "strength": 4,
		"seed": 77}, keys, titles)
	_check(t.names.size() == 8 and t.rounds == 3 and t.bracket.size() == 1 and t.bracket[0].size() == 4, "an 8-player draw")
	var pars := _tournament_pars(9)
	var guard := 0
	while t.playing() and guard < 5:
		guard += 1
		var s := t.next_setup()
		_check(s.names.size() == 2 and s.mode == GameModes.Mode.MATCH, "a match")
		print("  " + _play_tournament_round(t, pars, -1))
	_check(t.over() and int(t.result.pos) == 1, "birdying every hole wins the match play")
	_check(t.bracket.size() == 3 and t.bracket_lines()[0] == "QUARTER-FINALS", "the draw (%s)" % t.bracket_lines()[0])
	var lost := Tournament.create({"player": "Tester", "format": Tournament.Format.MATCH, "field_size": 16, "seed": 78}, keys, titles)
	print("  " + _play_tournament_round(lost, pars, 2))
	_check(lost.over() and str(lost.result.status) == "OUT", "losing knocks you out and the draw plays out")
	_check(int(lost.bracket[-1][0][2]) >= 0, "someone wins it")


## Tour event: one click makes a PGA Tour-style week on one course.
func _test_tournament_tour_event() -> void:
	Tournament.path = "user://test_tournament.cfg"
	Tournament.remove()
	CourseDifficulty.path = "user://test_course_difficulty.cfg"
	CourseDifficulty.remove()
	var t := Tournament.tour_event("Tester", "", "Kauri Cliffs Golf Club", 7)
	_check(t.format == Tournament.Format.STROKE and t.rounds == 4, "72 holes of stroke play")
	_check(t.names.size() == 144 and t.names[-1] == "Tester", "a field of 144 (%d)" % t.names.size())
	_check(t.title.begins_with("Kauri Cliffs ") and t.title != "Kauri Cliffs Golf Club", "a sponsor-style name (%s)" % t.title)
	_check(t.course_index(3) == 0 and t.course_names.size() == 1, "every round on the one course")
	_check(t.has_cut() and t.purse == 8000000, "a cut and a tour purse")
	var named := 0
	for n in t.names:
		if TourPro.find(n) != null:
			named += 1
	_check(named > 0, "the named pros are in the field (%d)" % named)
	var pars := _tournament_pars(18)
	_check(not t.final_round(), "round 1 isn't Sunday")
	for k in 3:
		_play_tournament_round(t, pars, -1)
	var made := t.made_cut.count(true)
	_check(made >= 65 and made < 144, "top 65 and ties make the cut (%d)" % made)
	_check(t.final_round(), "round 4 is Sunday")
	_check(t.behind_lead(t.player_index()) == 0, "-54 leads going into Sunday")
	var text := _play_tournament_round(t, pars, -1)
	print("  " + text)
	_check(t.over() and int(t.result.pos) == 1, "-72 wins (%s)" % text)
	_check(TournamentPanel._trophy_text(t).begins_with("WINNER"), "the winner's caption (%s)" % TournamentPanel._trophy_text(t))
	Tournament.remove()
	CourseDifficulty.remove()


func _test_tournament_skins() -> void:
	var keys: Array[String] = [""]
	var titles: Array[String] = [PlaceholderCourseLoader.NAME]
	var t := Tournament.create({"player": "Tester", "format": Tournament.Format.SKINS, "rounds": 1, "purse": 1000000,
		"field_kind": Tournament.Field.WOMEN, "seed": 5}, keys, titles)
	_check(t.names.size() == 4, "a skins game of four")
	for i in 3:
		_check(TourPro.find(t.names[i]) != null and TourPro.find(t.names[i]).named, "against named pros")
	var pars := _tournament_pars(9)
	var s := t.next_setup()
	_check(s.mode == GameModes.Mode.SKINS and s.names.size() == 4, "everyone plays for real")
	t.begin_round(s.tournament, pars)
	var played := {}
	for i in s.names.size():
		var card: Array[int] = []
		for h in pars.size():
			card.append(pars[h] - (1 if i == 0 and h == 8 else 0))
		played[s.names[i]] = card
	print("  " + t.record_round(s.tournament, played, pars))
	var paid := 0
	for m in t.money:
		paid += m
	_check(absi(paid - 1000000) < 100, "every skin is paid (%d)" % paid)
	_check(t.money[t.player_index()] == paid, "a birdie on the last takes every carried skin")
	_check(t.over(), "over after one round")


func _test_weather() -> void:
	# Zones from where courses are.
	_check(Climate.zone_for(Vector2(55.53, -4.65), FreeAmbience.Setting.SEASIDE, "") == Climate.Zone.MARITIME, "Troon is maritime")
	_check(Climate.zone_for(Vector2(33.70, -116.40), FreeAmbience.Setting.DESERT, "") == Climate.Zone.DESERT, "Bighorn is desert")
	_check(Climate.zone_for(Vector2(36.57, -121.95), FreeAmbience.Setting.SEASIDE, "") == Climate.Zone.MEDITERRANEAN, "Pebble Beach is Mediterranean")
	_check(Climate.zone_for(Vector2(20.0, -155.82), FreeAmbience.Setting.SEASIDE, "") == Climate.Zone.TROPICAL, "Mauna Kea is tropical")
	_check(Climate.zone_for(Vector2(35.19, -79.47), FreeAmbience.Setting.PARKLAND, "") == Climate.Zone.SUBTROPICAL, "Pinehurst is subtropical")
	_check(Climate.zone_for(Vector2(51.16, -115.56), FreeAmbience.Setting.WOODLAND, "") == Climate.Zone.ALPINE, "Banff is mountain")
	_check(Climate.zone_for(Vector2(NAN, NAN), FreeAmbience.Setting.PARKLAND, Biome.SNOW) == Climate.Zone.ALPINE, "snow biome is mountain")
	_check(Climate.zone_for(Vector2(NAN, NAN), FreeAmbience.Setting.PARKLAND, "") == Climate.Zone.TEMPERATE, "unknown is temperate")
	# Seasons and hemispheres.
	_check_near(Climate.summer(7, 50.0), 1.0, 1e-6, "July is midsummer up north")
	_check_near(Climate.summer(1, -35.0), 1.0, 1e-6, "January is midsummer down south")
	_check_near(Climate.summer(1, 50.0), 0.0, 0.02, "January is midwinter up north")
	var uk_winter := Climate.normals(Climate.Zone.MARITIME, 1, 55.0, true)
	var uk_summer := Climate.normals(Climate.Zone.MARITIME, 7, 55.0, true)
	_check(float(uk_winter.wind) > float(uk_summer.wind) and float(uk_winter.temp) < float(uk_summer.temp), "a links winter is windier and colder")
	_check(float(uk_winter.wind) > float(Climate.normals(Climate.Zone.MARITIME, 1, 55.0).wind), "seaside is windier")
	# Draws: the same seed gives the same day, and climates differ over many.
	var n := Climate.normals(Climate.Zone.MARITIME, 1, 55.0, true)
	var a := RoundWeather.draw(n, 12345)
	var b := RoundWeather.draw(n, 12345)
	_check(a.cloud == b.cloud and a.rain == b.rain and a.wind_mps == b.wind_mps and a.fog == b.fog, "the same seed draws the same day")
	var wet_uk := 0
	var wet_desert := 0
	var windy_uk := 0.0
	var windy_desert := 0.0
	var desert := Climate.normals(Climate.Zone.DESERT, 6, 33.7)
	for i in 400:
		var u := RoundWeather.draw(n, i + 1)
		var d := RoundWeather.draw(desert, i + 1)
		wet_uk += 1 if u.rain != RoundWeather.Rain.NONE else 0
		wet_desert += 1 if d.rain != RoundWeather.Rain.NONE else 0
		windy_uk += u.wind_mps
		windy_desert += d.wind_mps
		_check(u.cloud >= 0.0 and u.cloud <= 1.0 and u.fog >= 0.0 and u.fog <= 1.0, "draw in range")
		if u.rain != RoundWeather.Rain.NONE:
			_check(u.cloud >= 0.8, "rain comes with cloud")
	_check(wet_uk > 120 and wet_uk < 280, "a Scottish January is often wet (%d of 400)" % wet_uk)
	_check(wet_desert < 40, "a desert June is dry (%d of 400)" % wet_desert)
	_check(windy_uk > windy_desert, "the links is windier than the desert")
	# The day's wind picks the round's Wind level.
	var w := RoundWeather.new()
	for pair: Array in [[0.3, Wind.Level.OFF], [2.0, Wind.Level.LIGHT], [4.5, Wind.Level.MODERATE], [9.0, Wind.Level.STRONG]]:
		w.wind_mps = pair[0]
		_check(w.wind_level() == pair[1], "%.1f m/s is %s" % [pair[0], Wind.LEVEL_NAMES[pair[1]]])
	_check(RoundWeather.fine().describe().begins_with("Sunny"), "a fine day is sunny")
	# A live Open-Meteo reply.
	var live := LiveWeather.parse('{"current": {"temperature_2m": 11.4, "precipitation": 0.3, "weather_code": 53, "cloud_cover": 96, "wind_speed_10m": 7.2, "visibility": 8000}}')
	_check(live != null and live.live and live.rain == RoundWeather.Rain.DRIZZLE and live.wind_level() == Wind.Level.STRONG, "live drizzle and wind")
	_check(live != null and live.describe() == "Drizzle, 11\u00b0C", "live describe")
	var fog := LiveWeather.parse('{"current": {"cloud_cover": 100, "wind_speed_10m": 1.0, "weather_code": 45}}')
	_check(fog != null and fog.fog >= 0.6 and fog.describe().begins_with("Fog"), "live fog")
	_check(LiveWeather.parse("not json") == null and LiveWeather.parse('{"current": {}}') == null, "bad replies give none")
	# The look: no cloud, no change; a full deck hides the sun; mist thickens the haze.
	_check_near(Scenery.overcast_of(0.0), 0.0, 1e-6, "clear sky")
	_check_near(Scenery.overcast_of(1.0), 1.0, 1e-6, "full deck")
	_check_near(Scenery.fog_scale(0.0), 1.0, 1e-6, "no mist")
	_check(RainFx.hiss().data.size() == RainFx.MIX_RATE * 4, "rain loop is two seconds")


## "View target": out to stand short of and above the aim point looking at
## it, back to exactly the aim view, smoothly both ways.
func _test_target_view() -> void:
	var flat := CourseTerrain.new()
	var ball := Vector3.ZERO
	var target := Vector3(0, 0, 230)
	var pose := TargetView.pose(flat, ball, target, false)
	var pos: Vector3 = pose[0]
	var look: Vector3 = pose[1]
	_check(pos.z < target.z and pos.z > target.z - TargetView.BACK_MAX - 0.01, "the view stands short of a drive's target (%.1f m)" % (target.z - pos.z))
	_check(pos.y >= TargetView.UP_MIN and pos.y <= TargetView.UP_MAX, "and above it (%.1f m)" % pos.y)
	_check(look.z >= target.z and look.z < target.z + 15.0 and absf(look.x) < 0.01, "looking at the target down the line")
	var down := rad_to_deg(atan2(pos.y - look.y, look.z - pos.z))
	_check(down > 10.0 and down < 45.0, "looking down on the landing area (%.0f degrees)" % down)
	var putt := TargetView.pose(flat, ball, Vector3(0, 0, 6), true)
	_check((putt[0] as Vector3).y < 3.0 and (putt[0] as Vector3).z > 2.0, "a putt's view is low, near the hole")
	# A ridge just short of the target is climbed over.
	var hill := _RidgeTerrain.new()
	var over := TargetView.pose(hill, ball, target, false)
	_check(RoundCamera.sight_clear(hill, over[0], target + Vector3.UP * 0.3), "the view climbs to see over a ridge (%.1f m up)" % (over[0] as Vector3).y)
	var tv := TargetView.new()
	tv.terrain = flat
	var home := [Vector3(0, 1.75, -4.2), Vector3(0, 2, 70)]
	tv.start(home[0], home[1], pose, home)
	_check(tv.busy() and tv.out(), "flying out")
	var steps := 0
	var biggest := 0.0
	var last := tv.position
	while tv.phase == TargetView.Phase.OUT and steps < 1000:
		tv.step(1.0 / 60.0)
		biggest = maxf(biggest, tv.position.distance_to(last))
		last = tv.position
		steps += 1
	_check(tv.phase == TargetView.Phase.THERE and tv.position.is_equal_approx(pos), "arrives at the target view")
	_check_near(steps / 60.0, TargetView.OUT_S, 0.05, "in about a second")
	_check(biggest < 6.0, "with no jumps on the way (largest step %.2f m)" % biggest)
	_check(TargetView.ease_in_out(0.0) == 0.0 and TargetView.ease_in_out(1.0) == 1.0 and TargetView.ease_in_out(0.02) < 0.001, "eases in and out")
	# Aiming while out there moves the view smoothly.
	var moved := TargetView.pose(flat, ball, Vector3(20, 0, 225), false)
	tv.retarget(moved, home)
	tv.step(1.0 / 60.0)
	_check(tv.position.distance_to(pos) > 0.01 and tv.position.distance_to(moved[0]) > 1.0, "follows a new aim smoothly")
	tv.go_home()
	var landed := false
	steps = 0
	while not landed and steps < 1000:
		landed = tv.step(1.0 / 60.0)
		steps += 1
	_check(landed and not tv.busy() and tv.position.is_equal_approx(home[0]), "lands home on the aim view")
	_check(not tv.step(1.0 / 60.0), "and stays there")
	tv.start(home[0], home[1], pose, home)
	tv.step(0.3)
	tv.go_home()
	_check(tv.phase == TargetView.Phase.BACK, "turns for home part way out")
	tv.go_out(pose)
	_check(tv.phase == TargetView.Phase.OUT, "and out again")
	tv.cancel()
	_check(not tv.busy(), "cancel hands the camera back")


class _RidgeTerrain extends CourseTerrain:
	func height_at(_x: float, z: float) -> float:
		# A 12 m ridge 15 m short of a 230 m target.
		return 12.0 * maxf(0.0, 1.0 - absf(z - 215.0) / 6.0)


## Terrain occlusion: a low thing behind the ridge is hidden, a tall
## one over it is not, and flat ground hides nothing. A batch hides only
## when every sampled top hides, so one tall tree over the crest keeps
## its cell visible.
func _test_terrain_occlusion() -> void:
	var hill := _RidgeTerrain.new()
	var flat := TiltTerrain.new(Vector2.ZERO)
	var eye := Vector3(0, 2, 0)
	var far := Vector3(0, 0, 230)
	_check(TerrainOcclusion.hidden_by_terrain(hill, eye, far + Vector3.UP * 8.0), "a low top behind the ridge is hidden")
	_check(not TerrainOcclusion.hidden_by_terrain(hill, eye, far + Vector3.UP * 20.0), "a tall top over the ridge is not")
	_check(not TerrainOcclusion.hidden_by_terrain(flat, eye, far + Vector3.UP * 8.0), "flat ground hides nothing")
	_check(not TerrainOcclusion.hidden_by_terrain(hill, eye, eye + Vector3(0, 0, 0.5)), "too short a sight line hides nothing")
	_check(not TerrainOcclusion.hidden_by_terrain(null, eye, far), "no terrain hides nothing")
	_check(TerrainOcclusion.batch_hidden(hill, eye, Vector3(0, 0, 240), 5.0, 6.0), "a low batch behind the ridge hides")
	_check(not TerrainOcclusion.batch_hidden(hill, eye, Vector3(0, 0, 240), 5.0, 20.0), "a tall batch over the ridge does not")
	_check(not TerrainOcclusion.batch_hidden(flat, eye, far, 10.0, 8.0), "a low batch on flat ground does not")
	# The setting: on by default, saved and read back.
	var g := GraphicsSettings.new()
	_check(g.terrain_occlusion, "terrain occlusion is on by default")
	var path := "user://test_occlusion.cfg"
	g.terrain_occlusion = false
	g.save(path)
	_check(not GraphicsSettings.load_saved(path).terrain_occlusion, "the setting is saved and read back")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Settings > Units: yards and feet (mph) or metres (km/h), saved with the
## settings, and the text that every distance on screen goes through.
func _test_units() -> void:
	var was := Units.metric
	Units.metric = false
	_check(Units.long(137.16) == "150 yd" and Units.long_caps(137.16) == "150 YD", "yards: %s" % Units.long(137.16))
	_check(Units.short(3.6576) == "12 ft" and Units.short(1.3716, true) == "4.5 ft", "feet: %s" % Units.short(1.3716, true))
	_check(Units.rise(3.6576) == "+12 ft" and Units.rise(0.1) == "Level", "rise in feet: %s" % Units.rise(3.6576))
	_check(Units.speed(10.0) == "10 mph" and Units.from_yards(281) == "281 yd", "mph and stored yards")
	_check(Units.long_words(406.9) == "445 yards", "hole card yards: %s" % Units.long_words(406.9))
	_check(GreenRead.length_text(0.7112) == "2' 4\"" and PuttRead.aim_text(0.1016) == "4\" left", "feet and inches on the green")
	Units.metric = true
	_check(Units.long(137.16) == "137 m" and Units.long_caps(137.16) == "137 M", "metres: %s" % Units.long(137.16))
	_check(Units.short(3.6576) == "3.7 m" and Units.short(12.4) == "12 m", "putts in metres: %s" % Units.short(3.6576))
	_check(Units.rise(3.6576) == "+4 m" and Units.height(28.2) == "28 m", "rise in metres: %s" % Units.rise(3.6576))
	_check(Units.speed(10.0) == "16 km/h" and Units.from_yards(281) == "257 m", "km/h and stored yards: %s" % Units.from_yards(281))
	_check(Units.long_words(406.9) == "407 metres", "hole card metres")
	_check(GreenRead.length_text(0.7112) == "71 cm" and PuttRead.aim_text(0.1016) == "10 cm left", "centimetres on the green: %s" % PuttRead.aim_text(0.1016))
	_check(AimReticle.label_for(224.0, true) == "BLIND  224 M", "aim reticle in metres")
	_check(CaddieAdvice.putt_text(CaddieAdvice.Detail.FULL, 3.0, 0.0, 0.0).begins_with("3.0 metres"), "caddie reads putts in metres")
	_check(GraphicsSettings.gimme_names()[1] == "Inside 60 cm", "gimmes in centimetres")
	# Saved and read back with the other settings, which sets Units.metric.
	var path := "user://test_units.cfg"
	var g := GraphicsSettings.new()
	g.metric_units = true
	g.save(path)
	Units.metric = false
	_check(GraphicsSettings.load_saved(path).metric_units and Units.metric, "the Units setting is saved and applied")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Units.metric = was


func _test_swing_guide() -> void:
	var path := "user://test_swing_guide.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var keep := ConfigFile.new()
	keep.set_value("game", "skill", 2)
	keep.save(path)
	_check(not SwingGuide.seen(SwingGuide.Kind.MOUSE, path), "a new player hasn't seen the mouse swing guide")
	SwingGuide.mark_seen(SwingGuide.Kind.MOUSE, path)
	_check(SwingGuide.seen(SwingGuide.Kind.MOUSE, path) and not SwingGuide.seen(SwingGuide.Kind.TOUCH, path),
			"once done with it is never shown again, and the touch guide is its own")
	var back := ConfigFile.new()
	back.load(path)
	_check(int(back.get_value("game", "skill", 0)) == 2, "the rest of the settings file is kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# The demonstration pulls back slowly, then pushes through quicker.
	_check(SwingGuide.demo_at(0.0).y == 0.0 and SwingGuide.demo_at(SwingGuide.BACK_S + 0.1).y == 1.0,
			"the drawing starts at the ball and reaches the top")
	var push := SwingGuide.demo_at(SwingGuide.BACK_S + SwingGuide.TOP_S + SwingGuide.DOWN_S * 0.5).y
	_check(push > 0.0 and push < 1.0, "then comes back through (%.2f)" % push)
	_check(SwingGuide.demo_at(SwingGuide.BACK_S + SwingGuide.TOP_S + SwingGuide.DOWN_S + 0.2).y == 0.0, "and rests at the ball")
	# The mouse meter's column stays clear of the rest of the HUD.
	var screen := Vector2(1280, 720)
	var wind := Rect2(1174, 50, 90, 112)
	var spin := Rect2(1134, 186, 140, 112)
	var target := Rect2(1080, 578, 176, 42)
	var room := Hud.room_for(screen, 50.0, 620.0, [wind, spin, target] as Array[Rect2])
	var r := MouseSwingControl.rect_in(screen, room)
	var label := Rect2(r.position - Vector2(r.size.x * 1.6, MouseSwingControl.LABEL_H), r.size * Vector2(4.2, 1.0) + Vector2(0, MouseSwingControl.LABEL_H))
	for b: Rect2 in [wind, spin, target]:
		_check(not label.intersects(b), "the mouse meter %s misses %s" % [label, b])
	_check(r.size.y > 200.0 and r.end.x < screen.x, "and is still tall (%.0f px)" % r.size.y)
	# Tour's hole map down the right: the meter goes down the left, under
	# the leaderboard.
	var map := Rect2(1119, 58, 137, 304)
	var rail := Rect2(0, 0, 308, 194)
	var tour_blocks: Array[Rect2] = [wind, map, rail, Rect2(1080, 478, 176, 42)]
	var tour_room := Hud.room_for(screen, 50.0, 520.0, tour_blocks)
	var tr := MouseSwingControl.rect_in(screen, tour_room)
	_check(tour_room.end.x < screen.x * 0.5 and tr.size.y > 150.0, "down the left in Tour (%s)" % tour_room)
	for b: Rect2 in tour_blocks:
		_check(not tour_room.intersects(b), "clear of %s in Tour" % b)
	# The card moves up off the green read panel rather than over it.
	var panel := Rect2(605, 372, 470, 172)
	var y := SwingGuide.place_y(Rect2(731, 314, 390, 214), 720.0, [panel] as Array[Rect2])
	_check(not Rect2(731, y, 390, 214).intersects(panel) and y >= 8.0, "the guide card misses the green read (y %.0f)" % y)
	# The wind dial just catching the card's corner above the green read
	# (no clear height in that column): the card slides aside to miss both.
	var dial := Rect2(1174, 50, 90, 112)
	var read := Rect2(794, 372, 470, 173)
	var avoid: Array[Rect2] = [dial, read, Rect2(1080, 578, 176, 42)]
	var at := SwingGuide.place(Rect2(785.3, 175, 390, 214), Vector2(1280, 720), avoid)
	var card := Rect2(at, Vector2(390, 214))
	for b: Rect2 in avoid:
		_check(not card.intersects(b), "the guide card %s misses %s" % [card, b])
	_check(card.position.x >= 8.0 and card.end.x <= 1272.0 and card.position.y >= 8.0, "and stays on screen (%s)" % card)
	# The mouse putt's distance scale: further putts sit higher up the
	# backswing, and the assistant's mark agrees with it.
	var feet := PackedFloat32Array()
	for i in 21:
		feet.append(i * 4.0)  # 80 ft for the full putt
	var m := LinksMouse.meter_for(1920)
	var h10 := MouseSwingControl.putt_height(MouseSwingControl.share_for_feet(feet, 10.0), m)
	var h30 := MouseSwingControl.putt_height(MouseSwingControl.share_for_feet(feet, 30.0), m)
	_check(h10 > m.ball_line and h30 > h10 and h30 <= m.height - 10, "a 30 ft putt needs a longer backswing than 10 ft (%.0f, %.0f)" % [h10, h30])
	_check_near(MouseSwingControl.share_for_feet(feet, 30.0), 0.375, 0.001, "30 ft of 80")
	_check(MouseSwingControl.share_for_feet(feet, 90.0) < 0.0, "past the scale: no share")
	var ms := MouseSwingControl.new()
	ms.putt = true
	ms.target = 0.375
	_check_near(ms.target_height(), h30, 0.01, "the assistant's mark on the empty putting meter")
	ms.free()
	_check(is_equal_approx(MouseSwingControl.rect_in(screen, Rect2()).size.y, screen.y * MouseSwingControl.METER_SHARE), "with no room given it sits as before")


## Set down at the next ball after his reaction to the last shot, the golfer
## is in his address pose at once: the clip blended out of the reaction and
## the skeleton kept that pose for a frame or two, so he stood twisted at
## the new ball (Michael, web build).
func _test_new_ball_pose() -> void:
	var golfer := FreeGolfer.create(PlayerLook.default_look())
	if golfer == null:
		_check(false, "the golfer loads for the new ball test")
		return
	golfer.walk_in = false
	root.add_child(golfer)
	golfer.set_ground(func(_x: float, _z: float) -> float: return 0.0)
	golfer.set_shot(_club("7i"), 150.0)
	golfer.play(&"address")
	golfer._play(&"post_shot", 0.0, 1.0)
	golfer._player.seek(golfer._player.current_animation_length - 0.05, true)
	var sk: Skeleton3D = golfer._skeleton
	var arm := sk.find_bone("lowerarm_r")
	var reacting := sk.get_bone_pose_rotation(arm)
	golfer.position = Vector3(30.0, 0.0, -40.0)
	golfer.play(&"address")
	var clip := golfer._player.current_animation
	_check(String(clip).begins_with("address"), "at a new ball he addresses it (%s)" % clip)
	var anim := golfer._player.get_animation(clip)
	var track := anim.find_track(NodePath("%s:lowerarm_r" % golfer._player.get_node(golfer._player.root_node).get_path_to(sk)), Animation.TYPE_ROTATION_3D)
	if track < 0:
		_check(false, "the address clip turns the right forearm")
	else:
		var want := anim.rotation_track_interpolate(track, golfer._player.current_animation_position)
		var now := sk.get_bone_pose_rotation(arm)
		_check(now.angle_to(want) < 0.05, "his forearm is in the address pose straight away (%.0f deg off, %.0f deg from the reaction)" % [rad_to_deg(now.angle_to(want)), rad_to_deg(want.angle_to(reacting))])
	golfer.queue_free()


## The club face's centre meets the ball's middle at impact, for the
## default person and the Custom body, every club, on flat and sloping lies
## (FreeGolfer.fit_strike). Before it, the ball met the face 3 to 10 cm in
## toward the hosel, and with the ball below his feet the driver passed 12
## cm over it. The moment is read as the game plays it: the clip at its
## moment of impact, the address blends gone, every modifier run.
func _test_strike_centred() -> void:
	var custom := PlayerLook.default_look()
	custom.person = ""
	for look: PlayerLook in [PlayerLook.default_look(), custom]:
		var golfer := FreeGolfer.create(look)
		if golfer == null:
			_check(false, "the golfer loads for the strike test")
			return
		golfer.walk_in = false
		root.add_child(golfer)
		var sk: Skeleton3D = golfer._skeleton
		var club_bone := sk.find_bone("club")
		var club_at := [Transform3D()]
		var read := func() -> void: club_at[0] = sk.global_transform * sk.get_bone_global_pose(club_bone)
		sk.skeleton_updated.connect(read)
		for slope: Vector2 in [Vector2.ZERO, Vector2(0.0, 0.2), Vector2(0.0, -0.2), Vector2(0.2, 0.0)]:
			var at := FreeGolfer.BALL
			var ground := func(x: float, z: float) -> float: return slope.x * (x - at.x) + slope.y * (z - at.z)
			golfer.set_ground(ground)
			for club: Club in [_club("Dr"), _club("7i"), _club("Pt")]:
				var lift := 0.025 if club.short_name == "Dr" else 0.0
				golfer.set_teed(lift > 0.0, lift)
				golfer.set_shot(club, 150.0)
				golfer.play(&"address")
				var kind := golfer.club_kind()
				var clip: StringName = &"putt" if kind == "putter" else (&"swing_iron" if kind == "iron" else &"swing")
				golfer._play(clip, 0.0, 1.0)
				golfer._player.speed_scale = 0.0
				OS.delay_msec(300)  # GolferFeet's address blend gone, as by impact
				golfer._player.seek(golfer.impact_time(clip), true)
				sk.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
				sk.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
				var sweet: Vector3 = club_at[0] * golfer._sweet_spot(kind)
				var ball := at + Vector3.UP * (FreeGolfer.BALL_RADIUS + lift)
				var what := "%s %s on %s" % [look.person if look.person != "" else "Custom", kind, slope]
				_check(absf(sweet.z - ball.z) < 0.025, "%s: the ball meets the face's middle, not toe or heel (%.1f cm off)" % [what, (sweet.z - ball.z) * 100.0])
				_check(absf(sweet.y - ball.y) < 0.045, "%s: the face's middle is level with the ball (%.1f cm off)" % [what, (sweet.y - ball.y) * 100.0])
				_check(absf(sweet.x - ball.x - FreeGolfer.BALL_RADIUS) < 0.03, "%s: the face is at the ball at the moment of impact (%.1f cm off)" % [what, (sweet.x - ball.x - FreeGolfer.BALL_RADIUS) * 100.0])
				golfer._player.speed_scale = 1.0
		sk.skeleton_updated.disconnect(read)
		# The frame of impact is drawn, and the ball is told to leave on it.
		golfer.set_ground(func(_x: float, _z: float) -> float: return 0.0)
		golfer.set_shot(_club("7i"), 150.0)
		golfer.play(&"address")
		var hits: Array[float] = []
		var on_hit := func() -> void: hits.append(golfer._player.current_animation_position)
		golfer.struck.connect(on_hit)
		golfer.play(&"swing")
		var waited := 0
		while hits.is_empty() and waited < 200:
			golfer._process(1.0 / 60.0)
			golfer._player.advance(1.0 / 60.0)
			golfer._process(1.0 / 60.0)
			waited += 1
		_check(hits.size() == 1 and is_equal_approx(hits[0], golfer.impact_time(&"swing_iron")),
			"the swing stops on the frame of impact and signals it (%s)" % [hits])
		golfer.struck.disconnect(on_hit)
		golfer.queue_free()


## The one-hole 2K25 pass: the course's sound stage, the club's swish,
## the gallery's clothes and the lite tree cards' real-size leaves.
func _test_one_hole_polish() -> void:
	# Boulders stand in a skirt of long grass on the rough, none on a fairway.
	if FescueField.available():
		var bases := PackedVector3Array([Vector3(10, 20, 0.8)])
		var skirt := FescueField.skirt(FlatTerrain.new(Surface.Type.DEEP_ROUGH), bases, 5)
		var sbuf: PackedFloat32Array = skirt.get_meta("buffer") if skirt != null else PackedFloat32Array()
		var reach := 0.0
		for i in sbuf.size() / 16:
			reach = maxf(reach, Vector2(sbuf[i * 16 + 3] - 10.0, sbuf[i * 16 + 11] - 20.0).length())
		_check(skirt != null and skirt.instance_count >= 20 and reach <= 0.8 + FescueField.SKIRT_OUT + 0.01, "a boulder stands in a skirt of long grass (%d tufts, out to %.1f m)" % [skirt.instance_count if skirt != null else 0, reach])
		_check(FescueField.skirt(FlatTerrain.new(Surface.Type.FAIRWAY), bases, 5) == null, "no skirt on a fairway")
		# Open deep rough grows scrub stands; nothing that isn't deep rough
		# all round counts as their place.
		var deep := FlatTerrain.new(Surface.Type.DEEP_ROUGH)
		var with_scrub := 0
		var without := 0
		for k in 9:
			var key := Vector2i(k % 3, int(k / 3.0))
			for m in FescueField.build_chunk(deep, key, 0.2, PackedVector3Array(), 1.1):
				with_scrub += m.instance_count
			for m in FescueField.build_chunk(deep, key, 0.2, PackedVector3Array(), 0.0):
				without += m.instance_count
		_check(with_scrub > without + 50, "open deep rough grows scrub stands (%d tufts more)" % (with_scrub - without))
		_check(FescueField._deep_all_round(deep, 0.0, 0.0, 10.0) and not FescueField._deep_all_round(FlatTerrain.new(Surface.Type.ROUGH), 0.0, 0.0, 10.0), "scrub only well inside the deep rough")
	# Look check's fairway view follows the route round a dogleg.
	var dog := HoleData.new()
	dog.tee = Vector3.ZERO
	dog.pin = Vector3(100, 0, 200)
	dog.route = PackedVector2Array([Vector2(0, 0), Vector2(0, 100), Vector2(100, 200)])
	var at: Array = LookCheck.along_route(dog, 150.0)
	_check((at[0] as Vector2).distance_to(Vector2(35.36, 135.36)) < 0.1 and (at[1] as Vector2).is_equal_approx(Vector2(1, 1).normalized()), "look check: the fairway view follows the route's second leg")
	# Sound stage: strikes carry the course's echo, far sounds go through
	# the air filter, the rest play dry (headless runs aren't the browser).
	_check(CourseAudio.bus_for("hit_driver") == CourseAudio.COURSE, "a strike carries the course's echo")
	_check(CourseAudio.bus_for("footsteps") == &"Master", "footsteps play dry")
	_check(CourseAudio.bus_for("land_fairway", -14.0) == CourseAudio.FAR, "a far bounce is heard through the air")
	_check(AudioServer.get_bus_index(CourseAudio.COURSE) > 0 and AudioServer.get_bus_index(CourseAudio.FAR) > 0, "the course buses exist")
	# The swish: takes, and a lead that lines its peak up with the strike.
	var bank := FreeSoundBank.new()
	_check(bank.takes("swish").size() >= 3, "swish takes")
	var driver := Club.new("Driver", "Dr", 70.0, 11.0, 2600.0, 250.0, 270.0)
	var wedge := Club.new("Pitching wedge", "PW", 45.0, 25.0, 8500.0, 120.0, 125.0)
	_check(FreeSoundBank.swish_lead_s(driver) > FreeSoundBank.swish_lead_s(wedge), "the deeper driver swish starts earlier (played slower)")
	_check(absf(FreeSoundBank.swish_lead_s(wedge) * 1.08 - FreeSoundBank.SWISH_LEAD_S) < 1e-4, "a take's peak, at its pitch, is the lead")
	bank.free()
	# The gallery dresses like a tour crowd: mostly white, navy, light blue,
	# grey and black, very little orange, yellow or purple.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var loud := 0
	var calm := 0
	var same := 0
	var calm_colours := [PlayerLook.CLOTH_COLOURS[0][1], PlayerLook.CLOTH_COLOURS[1][1], PlayerLook.CLOTH_COLOURS[2][1],
		PlayerLook.CLOTH_COLOURS[3][1], PlayerLook.CLOTH_COLOURS[4][1], PlayerLook.CLOTH_COLOURS[12][1]]
	for i in 2000:
		var top := PlayerLook.gallery_top(rng)
		var bottom := PlayerLook.gallery_bottom(rng, top)
		if top == bottom:
			same += 1
		if top in [PlayerLook.CLOTH_COLOURS[9][1], PlayerLook.CLOTH_COLOURS[10][1], PlayerLook.CLOTH_COLOURS[14][1]]:
			loud += 1
		if top in calm_colours:
			calm += 1
	_check(loud < 120 and calm > 1300, "gallery shirts mostly calm: %d calm, %d loud of 2000" % [calm, loud])
	_check(same < 10, "shirt and trousers differ: %d the same" % same)
	var spectator := PlayerLook.spectator(12345)
	_check(spectator.top != spectator.bottom, "a spectator's shirt and trousers differ")
	# Lite scanned trees: grown cards repeat their cluster instead of
	# magnifying it, so the leaves keep their size.
	if ScannedTree.available("red_oak"):
		var lite := ScannedTree.build("red_oak", false, true)
		var arrays := lite.surface_get_arrays(1)
		var tiles: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var rects: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
		_check(tiles.size() == (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() and tiles[0].x >= 2.0, "lite cards repeat their cluster: %s" % (tiles[0] if tiles.size() > 0 else Vector2.ZERO))
		_check(rects.size() == tiles.size() * 4, "each lite corner knows its cluster's rect")
		var full := ScannedTree.build("red_oak", false, false)
		_check(full.surface_get_arrays(1)[Mesh.ARRAY_TEX_UV2] == null, "full trees keep plain cards")
