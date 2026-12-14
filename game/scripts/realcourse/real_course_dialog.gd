class_name RealCourseDialog
extends ConfirmationDialog
## The course designer's "Real course" window: type a club's name, pick the
## right place from the matches, and RealCourseFetcher builds it from
## OpenStreetMap and open elevation data. Builds go to the background queue
## (CourseBuilds), so several can be queued and the player can go and play
## while they build; each is saved to their courses when it is done. While
## the one picked here builds, a progress window shows each step and the
## time taken, with Keep playing (close the window, the build carries on)
## and Cancel; a failure stays on screen until it is read.

signal status(text: String)
## A course picked here was built and saved at `path`.
signal built(course: DesignedCourse, summary: Dictionary, path: String)

const SPINNER := ["|", "/", "-", "\\"]

## For searches; the builds themselves run in CourseBuilds.
var fetcher: RealCourseFetcher
var query: LineEdit
## The world map: the courses in view are marked; click one to pick it.
var map: CourseMap
var results: ItemList
var note: Label
## The window shown while a course builds, and after a failure.
var progress: AcceptDialog
var progress_text: Label
var progress_time: Label
var _places: Array = []
var _started := 0
var _spin := 0
var _step := ""
var _building := false
## Set while the window shows someone else's build (the designer's Update):
## Cancel calls it instead of the queue's.
var _external_cancel := Callable()
## The place this window last sent to the queue, whose build it shows.
var _watching: Dictionary = {}
var _queue: CourseBuilds
var _cancel_build: Button


func _ready() -> void:
	title = "Build a real course"
	ok_button_text = "Build course"
	get_ok_button().disabled = true
	fetcher = RealCourseFetcher.new()
	add_child(fetcher)
	fetcher.found.connect(_on_found)
	fetcher.search_failed.connect(_on_search_failed)
	_queue = CourseBuilds.on(get_tree())
	_queue.progress.connect(_on_queue_progress)
	_queue.built.connect(_on_queue_built)
	_queue.failed.connect(_on_queue_failed)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(640, 0)
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var intro := Label.new()
	intro.text = "Find a golf club on the map (zoom in to see its courses, then click one) or type its name. Its holes, greens, bunkers and water come from OpenStreetMap; its ground from national lidar where it is open (England, the Netherlands, Flanders, North Rhine-Westphalia, France, Norway, Japan, the US), else open elevation data; and its trees from the lidar or the country's aerial photos."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A wrapping label needs a width, or the window sizes itself for one
	# word a line and runs off the bottom of the screen.
	intro.custom_minimum_size = Vector2(640, 0)
	intro.add_theme_font_size_override("font_size", 13)
	box.add_child(intro)
	var row := HBoxContainer.new()
	box.add_child(row)
	query = LineEdit.new()
	query.placeholder_text = "e.g. St Andrews Old Course, Pebble Beach Golf Links"
	query.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	query.text_submitted.connect(func(_t: String) -> void: _search())
	row.add_child(query)
	var find := Button.new()
	find.text = "Search"
	find.pressed.connect(_search)
	row.add_child(find)
	map = CourseMap.new()
	map.custom_minimum_size = Vector2(640, 330)
	map.picked.connect(_on_map_picked)
	box.add_child(map)
	results = ItemList.new()
	results.custom_minimum_size = Vector2(0, 110)
	results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	results.item_selected.connect(func(i: int) -> void:
		get_ok_button().disabled = false
		if i < _places.size():
			var p: Dictionary = _places[i]
			map.chosen = p
			map.show_place(float(p["lat"]), float(p["lon"]), 14))
	results.item_activated.connect(func(_i: int) -> void:
		hide()
		_on_build())
	box.add_child(results)
	note = Label.new()
	note.text = "Courses build in the background: queue several and go and play; each is saved to your courses when it's ready. Map data (c) OpenStreetMap contributors (ODbL). Courses are only as complete as their map: check the holes in the designer after building."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(640, 0)
	note.add_theme_font_size_override("font_size", 12)
	note.modulate = Color(1, 1, 1, 0.7)
	box.add_child(note)
	confirmed.connect(_on_build)

	progress = AcceptDialog.new()
	progress.title = "Building a real course"
	progress.exclusive = true
	progress.dialog_close_on_escape = false
	var pbox := VBoxContainer.new()
	pbox.custom_minimum_size = Vector2(420, 0)
	pbox.add_theme_constant_override("separation", 8)
	progress.add_child(pbox)
	# A turning ring beside the step: it keeps moving while the build is
	# working, so a slow step never looks like a frozen game.
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 10)
	pbox.add_child(prow)
	var spinner := SceneFade.Spinner.new()
	spinner.custom_minimum_size = Vector2(20, 20)
	spinner.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	prow.add_child(spinner)
	progress_text = Label.new()
	progress_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	progress_text.custom_minimum_size = Vector2(420, 0)
	prow.add_child(progress_text)
	progress_time = Label.new()
	progress_time.add_theme_font_size_override("font_size", 12)
	progress_time.modulate = Color(1, 1, 1, 0.7)
	pbox.add_child(progress_time)
	progress.confirmed.connect(_on_progress_button)
	progress.canceled.connect(_on_progress_closed)
	_cancel_build = progress.add_button("Cancel build", true, "cancel_build")
	progress.custom_action.connect(func(_a: StringName) -> void: _on_cancel_build())
	# A sibling, not a child: a child window hides with this one.
	get_parent().add_child.call_deferred(progress)
	set_process(false)


func open() -> void:
	if _building and progress.visible:
		_show_progress()
		return
	popup_centered_clamped(Vector2i(700, 760), 0.92)
	query.grab_focus()


func _search() -> void:
	var q := query.text.strip_edges()
	if q.length() < 3 or fetcher.busy:
		return
	results.clear()
	_places.clear()
	get_ok_button().disabled = true
	results.add_item("Searching...")
	results.set_item_disabled(0, true)
	fetcher.search(q)


func _on_found(found: Array) -> void:
	results.clear()
	_places = found
	for p: Dictionary in found:
		results.add_item(("[golf course]  " if p["golf"] else "") + str(p["label"]))
	if found.is_empty():
		results.add_item("Nothing found. Try the club's full name and its town.")
		results.set_item_disabled(0, true)
	else:
		var first: Dictionary = found[0]
		map.show_place(float(first["lat"]), float(first["lon"]), 14 if first["golf"] else 12)
		if first["golf"]:
			results.select(0)
			map.chosen = first
			get_ok_button().disabled = false


## A course clicked on the map: it goes to the top of the list, picked.
func _on_map_picked(place: Dictionary) -> void:
	for i in _places.size():
		if _same_place(_places[i], place):
			results.select(i)
			get_ok_button().disabled = false
			return
	_places.insert(0, place)
	results.clear()
	for p: Dictionary in _places:
		results.add_item(("[golf course]  " if p["golf"] else "") + str(p["label"]))
	results.select(0)
	results.ensure_current_is_visible()
	get_ok_button().disabled = false


static func _same_place(a: Dictionary, b: Dictionary) -> bool:
	return str(a.get("name", "")) == str(b.get("name", "")) and absf(float(a.get("lat", 0.0)) - float(b.get("lat", 0.0))) < 0.002 \
		and absf(float(a.get("lon", 0.0)) - float(b.get("lon", 0.0))) < 0.002


func _on_search_failed(text: String) -> void:
	results.clear()
	_places.clear()
	results.add_item(text)
	results.set_item_disabled(0, true)


func _on_build() -> void:
	var picked := results.get_selected_items()
	if picked.is_empty() or picked[0] >= _places.size() or _external_cancel.is_valid():
		return
	var place: Dictionary = _places[picked[0]]
	var ahead := _queue.add(place)
	_watching = place
	if ahead > 0:
		# Another course is building: this one waits its turn.
		status.emit("%s is queued (%s). It builds in the background; carry on." % [CourseBuilds.place_name(place),
			"next" if ahead == 1 else "%d ahead of it" % (ahead - 1)])
		return
	_building = true
	_started = _queue.started_ms
	_step = _queue.step
	progress.title = "Building %s" % CourseBuilds.place_name(place)
	progress.ok_button_text = "Keep playing"
	_cancel_build.visible = true
	_show_progress()
	set_process(true)


func _show_progress() -> void:
	_queue.watched = not _external_cancel.is_valid()
	_refresh()
	progress.popup_centered_clamped(Vector2i(460, 160), 0.9)


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	if not _building:
		return
	_spin = (_spin + 1) % (SPINNER.size() * 8)
	progress_text.text = _step
	var secs := floori((Time.get_ticks_msec() - _started) / 1000.0)
	var hint := "Big courses take a few minutes; keep this tab open." if _external_cancel.is_valid() \
		else "Big courses take a few minutes. Keep playing builds it in the background; keep the game open."
	progress_time.text = "%s  %d:%02d. %s" % [SPINNER[floori(_spin / 8.0)], floori(secs / 60.0), secs % 60, hint]


func _on_progress(text: String) -> void:
	_step = text
	status.emit(text)


## The queue's progress: shown while it is building the place watched here.
func _on_queue_progress(text: String) -> void:
	if _watching.is_empty() or not _queue._same(_watching, _queue.current):
		return
	if not _building and not _external_cancel.is_valid():
		# A queued course of this window's has started: follow it quietly.
		_started = _queue.started_ms
	_on_progress(text)


func _on_queue_built(c: DesignedCourse, s: Dictionary, path: String, place: Dictionary) -> void:
	if not _queue._same(place, _watching):
		return
	_watching = {}
	_finish()
	progress.hide()
	built.emit(c, s, path)


func _on_queue_failed(place: Dictionary, text: String) -> void:
	if not _queue._same(place, _watching):
		return
	_watching = {}
	_on_failed(text)


func _on_failed(text: String) -> void:
	status.emit(text)
	if not _building:
		return
	_finish()
	if text == "Cancelled.":
		progress.hide()
		return
	# Left on screen until read: a status line is easy to miss.
	progress.title = "Couldn't build the course"
	progress.ok_button_text = "OK"
	_cancel_build.visible = false
	progress_text.text = text
	progress_time.text = ""
	if not progress.visible:
		progress.popup_centered_clamped(Vector2i(460, 160), 0.9)


func _finish() -> void:
	_building = false
	_queue.watched = false
	set_process(false)


## Shows the progress window for a build this window didn't start (the
## designer's Update): feed it with step(), end it with end_external().
func begin_external(title_text: String, cancel: Callable) -> void:
	_external_cancel = cancel
	_building = true
	_started = Time.get_ticks_msec()
	_step = "Starting..."
	progress.title = title_text
	progress.ok_button_text = "Cancel"
	_cancel_build.visible = false
	_show_progress()
	set_process(true)


func step(text: String) -> void:
	_on_progress(text)


## Ends an external build: the window closes when it worked or was
## cancelled, and otherwise stays up with `text`.
func end_external(ok: bool, text: String, cancelled := false) -> void:
	_external_cancel = Callable()
	if ok or cancelled:
		_finish()
		progress.hide()
		status.emit(text)
		return
	_on_failed(text)


## The window's main button: Cancel for an Update, Keep playing for a
## build (it carries on in the background), OK after a failure.
func _on_progress_button() -> void:
	if not _building:
		return
	if _external_cancel.is_valid():
		_step = "Cancelling..."
		_external_cancel.call()
		# Keep the window up until the build has stopped.
		_show_progress.call_deferred()
		return
	_on_progress_closed()


## Closed without cancelling: a queued build carries on in the background.
func _on_progress_closed() -> void:
	if _external_cancel.is_valid():
		_on_progress_button()
		return
	if _building:
		_finish()
		status.emit("%s is building in the background; it will be in your courses when it's ready." % CourseBuilds.place_name(_watching))


func _on_cancel_build() -> void:
	if _building and not _external_cancel.is_valid():
		_step = "Cancelling..."
		_queue.cancel()
		_show_progress.call_deferred()
