class_name CourseBuilds
extends Node
## Real courses built in the background, one after another, while the
## player does something else: pick a course in the Real course window,
## press Build, and go and play. The builds live on the scene tree's root,
## so they carry on through every change of screen (menus, a round, the
## designer). Each finished course is saved to the player's courses at
## once, with the club's other courses beside it, and a small note in the
## corner of the screen says what is building and when it is ready.
##
## `CourseBuilds.on(tree)` gives the one queue, making it the first time.

signal progress(text: String)
## A course was built and saved at `path`. `place` is what was queued.
signal built(course: DesignedCourse, summary: Dictionary, path: String, place: Dictionary)
signal failed(place: Dictionary, text: String)
## The queue or the course building changed (for lists of it).
signal changed

## Seconds the "ready" or "couldn't build" note stays up.
const NOTE_SECS := 9.0
## Seconds without any progress before a build is given up on (as
## RealCourseUpdate.STALL_SECS).
const STALL_SECS := 150.0
## Milliseconds of build work between frames while nobody watches it (the
## player is in a round or a menu): the build runs on the game's own
## thread, and the full RealCourseFetcher.FRAME_BUDGET_MS would drop a round
## to about 15 frames a second.
const BACKGROUND_BUDGET_MS := 8

## True while a progress window shows the build: it then gets the full
## frame budget and builds faster.
var watched := false:
	set(v):
		watched = v
		if fetcher != null:
			fetcher.frame_budget_ms = RealCourseFetcher.FRAME_BUDGET_MS if v else BACKGROUND_BUDGET_MS

var fetcher: RealCourseFetcher
## The place building now ({} when idle) and the places waiting.
var current: Dictionary = {}
var waiting: Array[Dictionary] = []
## The step shown last, and when the build started (msec).
var step := ""
var started_ms := 0
var _last_progress_ms := 0
var _note: Label
var _note_panel: PanelContainer
var _note_until := 0.0
## "X is ready" kept in front of the next build's line for NOTE_SECS.
var _ready_text := ""
var _ready_ms := 0
static var _one: CourseBuilds


## The queue on `tree`'s root, made the first time it is asked for.
static func on(tree: SceneTree) -> CourseBuilds:
	if _one != null and is_instance_valid(_one):
		return _one
	_one = CourseBuilds.new()
	_one.name = "CourseBuilds"
	# Deferred: the first ask comes from a screen's _ready, while the root
	# is still busy adding that screen.
	tree.root.add_child.call_deferred(_one)
	return _one


## The queue if one was ever made (null otherwise), without making it.
static func find() -> CourseBuilds:
	return _one if _one != null and is_instance_valid(_one) else null


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_new_fetcher()
	_make_note()


func _new_fetcher() -> void:
	fetcher = RealCourseFetcher.new()
	fetcher.frame_budget_ms = RealCourseFetcher.FRAME_BUDGET_MS if watched else BACKGROUND_BUDGET_MS
	add_child(fetcher)
	fetcher.progress.connect(_on_progress)
	fetcher.built.connect(_on_built)
	fetcher.failed.connect(_on_failed)


var busy: bool:
	get:
		return not current.is_empty()


## Queues `place` (a RealCourseFetcher.search result) to build. A place
## already building or waiting isn't queued twice. Returns its place in the
## line: 0 building now, 1 next, and so on.
func add(place: Dictionary) -> int:
	if _same(place, current):
		return 0
	for i in waiting.size():
		if _same(place, waiting[i]):
			return i + 1
	waiting.append(place)
	changed.emit()
	if not busy:
		_next()
		return 0
	return waiting.size()


## Takes a waiting place off the queue.
func remove(place: Dictionary) -> void:
	for i in waiting.size():
		if _same(place, waiting[i]):
			waiting.remove_at(i)
			changed.emit()
			_show_note(status_text())
			return


## Stops the course building now; the next one starts.
func cancel() -> void:
	if busy:
		step = "Cancelling..."
		fetcher.cancel()


## One line on what is building: "Building X: step (2 more waiting)".
func status_text() -> String:
	if not busy:
		return ""
	var more := " (%d more waiting)" % waiting.size() if waiting.size() > 0 else ""
	var ready := _ready_text + " " if not _ready_text.is_empty() and Time.get_ticks_msec() - _ready_ms < NOTE_SECS * 1000.0 else ""
	return ready + "Building %s: %s%s" % [place_name(current), step.trim_suffix("...") + "..." if not step.is_empty() else "starting...", more]


static func place_name(place: Dictionary) -> String:
	return str(place.get("name", place.get("label", "a real course")))


func _same(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	return place_name(a) == place_name(b) and is_equal_approx(float(a.get("lat", 0.0)), float(b.get("lat", 0.0))) \
		and is_equal_approx(float(a.get("lon", 0.0)), float(b.get("lon", 0.0)))


func _next() -> void:
	if busy or waiting.is_empty():
		return
	current = waiting.pop_front()
	step = "Starting..."
	started_ms = Time.get_ticks_msec()
	_last_progress_ms = started_ms
	changed.emit()
	_show_note(status_text())
	fetcher.build(current)


func _process(delta: float) -> void:
	if busy and Time.get_ticks_msec() - _last_progress_ms > STALL_SECS * 1000.0:
		# A build that stopped moving: let it go and start a fresh fetcher.
		var place := current
		fetcher.cancel()
		fetcher.queue_free()
		_new_fetcher()
		_end_failed(place, "The build of %s stopped at \"%s\" and was given up on; try again in a few minutes." % [place_name(place), step.trim_suffix("...")])
		return
	if _note_panel.visible and not busy and _note_until > 0.0:
		_note_until -= delta
		if _note_until <= 0.0:
			_note_panel.visible = false


func _on_progress(text: String) -> void:
	step = text
	_last_progress_ms = Time.get_ticks_msec()
	progress.emit(text)
	if _note_panel.visible or busy:
		_note.text = status_text()


func _on_built(c: DesignedCourse, summary: Dictionary) -> void:
	var place := current
	current = {}
	var path := save_built(c, summary)
	if path.is_empty():
		_end_failed(place, "%s was built but couldn't be saved." % c.course_name)
		return
	var others: Array = summary.get("others", [])
	var more := " (and %s)" % ", ".join(others.map(func(o: DesignedCourse) -> String: return o.course_name)) if not others.is_empty() else ""
	_ready_text = "%s%s is ready: it's in your courses." % [c.course_name, more]
	_ready_ms = Time.get_ticks_msec()
	_show_note(_ready_text, true)
	changed.emit()
	built.emit(c, summary, path, place)
	_next()


func _on_failed(text: String) -> void:
	if not busy:
		return
	_end_failed(current, text)


func _end_failed(place: Dictionary, text: String) -> void:
	current = {}
	var cancelled := text == "Cancelled."
	_show_note("Stopped building %s." % place_name(place) if cancelled else text, true)
	changed.emit()
	failed.emit(place, text)
	_next()


## Saves a freshly built course (its photo and land cover beside it) and
## the club's other courses next to it. Returns the course's path, or "".
static func save_built(c: DesignedCourse, summary: Dictionary) -> String:
	var path := c.save_path()
	RealCourseUpdate.keep_images(c, summary, path)
	if c.save_file(path) != OK:
		return ""
	for o: DesignedCourse in summary.get("others", []):
		# The photo covers the first course's area; another course shares
		# it only if its area is the same.
		if o.area == c.area:
			for key in ["photo", "ground"]:
				if c.source.has(key):
					o.source[key] = c.source[key]
		o.save_file(o.save_path())
	return path


# --- The note in the corner -----------------------------------------------------

func _make_note() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	# Top middle, above the round's own messages (Hud MESSAGE_TOP) and clear
	# of the wind and the windows on the right.
	_note_panel = PanelContainer.new()
	_note_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_note_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_note_panel.offset_top = 10.0
	_note_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.06, 0.72)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	_note_panel.add_theme_stylebox_override("panel", style)
	_note = Label.new()
	_note.add_theme_font_size_override("font_size", 13)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(420, 0)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_panel.add_child(_note)
	_note_panel.visible = false
	layer.add_child(_note_panel)


## Shows `text` in the corner: while a course builds it stays up; `fades`
## takes it away after NOTE_SECS (once nothing is building).
func _show_note(text: String, fades := false) -> void:
	if text.is_empty():
		_note_panel.visible = false
		return
	_note.text = text
	_note_panel.visible = true
	_note_until = NOTE_SECS if fades else 0.0
