extends SceneTree
## The hole audit: the in-game Look check (LookCheck) run from the command
## line, so the cloud's renders are the same six views a player saves with
## F9 on their own machine. The quality standard (docs/quality-standard.md)
## compares these frames, full size, with the reference shots.
##
##   godot --path game --rendering-method forward_plus --resolution 1920x1080 \
##       -s res://tests/hole_audit.gd -- OUT_DIR [hole] [look] [time] [course]
##
## hole: the hole number as the scorecard shows it (default 2, the reference
## hole). look: photoreal (default), natural, cinematic, classic or performance.
## time: a GraphicsSettings.TimeOfDay index (-1 keeps the default).
## course: a course path such as res://assets/courses/red_spire.olc (default
## the built-in Kettle Hollow), so the same views check every course. Headless runs draw nothing:
## run it under a display (xvfb-run) with a real renderer (lavapipe for
## Forward+ in the cloud). Prints "HOLE AUDIT DONE" when the files are in.

var _game: GolfRound
var _frames := 0
var _out := "/tmp/hole_audit"
var _hole := 2  ## 1-based, as on the scorecard
var _started := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_out = a[0]
	if a.size() > 1:
		_hole = int(a[1])
	GolfRound.wind_seed = 20031
	GraphicsSettings.force_look = GraphicsSettings.Look.PHOTOREAL
	if a.size() > 2:
		var names := {"photoreal": GraphicsSettings.Look.PHOTOREAL, "natural": GraphicsSettings.Look.NATURAL,
			"cinematic": GraphicsSettings.Look.CINEMATIC, "classic": GraphicsSettings.Look.CLASSIC,
			"performance": GraphicsSettings.Look.PERFORMANCE}
		GraphicsSettings.force_look = names.get(a[2], GraphicsSettings.Look.PHOTOREAL)
	GolfRound.chosen_course = a[4] if a.size() > 4 else ""
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate() as GolfRound
	root.add_child(_game)


func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 1:
		_game.graphics.dynamic_res = 0
		# The software renderer draws a frame a second: FrameWatch would step
		# the look down to Performance before the views are taken.
		_game.graphics.auto_look = false
		var a := OS.get_cmdline_user_args()
		if a.size() > 3 and int(a[3]) >= 0:
			_game.graphics.time_of_day = int(a[3])
		_game._apply_graphics()
	elif _frames == 2:
		_game.start_hole(_hole - 1)
	elif _frames == 20:
		_game.camera.end_flyover()
		if _game.hud.hand_over:
			_game.hud.hand_over.close()
	elif _frames > 50 and not _started and not CrowdImpostors.baking():
		_started = true
		_run()
	return false


func _run() -> void:
	var paths := await _game.look_check.run(_game, _out)
	for p in paths:
		print("saved ", p)
	print("HOLE AUDIT DONE")
	quit(0)
