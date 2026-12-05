extends Control
## First screen and main menu: makes sure the game can find the player's own
## Links 2003 files, then offers the main menu (play a round, resume a saved
## round, players, settings) and the round setup page (RoundSetupPanel), then
## starts the round. On desktop
## the files come from a folder (asked for once, then remembered). In the
## browser the player picks their disc images or a game folder once; the
## browser keeps them locally and nothing is uploaded. Either way the game can
## be played with placeholder content.

const MAIN_SCENE := "res://scenes/main.tscn"
const DESIGNER_SCENE := "res://scenes/course_designer.tscn"

var _web: WebGameFiles
var _title: Label
var _status: Label
var _bar: ProgressBar
var _home: MenuHome
var _play: Button
var _main_box: Control
var _setup: RoundSetupPanel
var _online: OnlinePanel
var _leaderboard: LeaderboardPanel
## The menu's items as last shown (to add the online ones when the server
## answers).
var _items: Array = []
var _settings: SettingsPanel
var _players: PlayersPanel
var _stats: StatsPanel
var _creator: PlayerCreator
var _golfer_select: GolferSelectPanel
## Where the player creator goes back to: the Players page, or Select
## golfer (and from there the round setup page) when opened from it.
var _creator_from_select := false
## Select golfer was opened from the round setup page, which it goes back to.
var _select_from_setup := false
var _career: CareerPanel
var _tournament: TournamentPanel
var _courses: CoursesPanel
var _graphics: GraphicsSettings
var _community: VBoxContainer
var _community_hint: Label
var _course_paths: PackedStringArray = []
## What the setup page offers after the placeholder: the game's courses, then
## the player's own designs.
var _setup_paths: PackedStringArray = []
var _stored := {}  ## browser build: picked relative path -> size
var _busy := false
## Coming back to the menu from the designer doesn't open it again.
static var _opened_from_launcher := false


## The name players see. project.godot keeps config/name "OpenLinks2003"
## because it names the desktop save folder (user://) that the launcher and
## existing players' courses and settings live in, so the window and the web
## page are titled here instead.
const GAME_NAME := "LidarLinks"


func _show_title() -> void:
	get_window().title = GAME_NAME
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.title = '%s'" % GAME_NAME, true)


## The first menu of a run notes its time (LoadTimes) once.
static var _menu_noted := false


func _ready() -> void:
	_show_title()
	_graphics = GraphicsSettings.load_saved()
	# Once a run: the launch in the player's own stats, and the anonymous
	# start count (PlayCount, Settings > Play-time count).
	PlayerStats.note_launch()
	PlayCount.start()
	get_window().content_scale_factor = GraphicsSettings.UI_SCALES[_graphics.ui_scale]
	Glass.allow_blur = _graphics.quality != GraphicsSettings.Quality.LOW
	GlassTheme.install()
	# Browser on a phone or tablet: lets every text box open the keyboard.
	WebTextInput.install(get_tree())
	# Browser on a phone held upright: asks to turn it sideways.
	RotateHint.install(get_tree())
	if not OS.has_feature("web"):
		# The display mode, window size and volumes the launcher may have set.
		_graphics.apply_display(get_viewport())
		AudioSettings.apply()
	_build_ui()
	var menu_sounds := MenuSounds.from_game_folder(true)
	if menu_sounds != null:
		add_child(menu_sounds)
	if WebGameFiles.is_supported():
		_web = WebGameFiles.new()
		_web.progress.connect(_on_progress)
		_check_stored()
	elif _folder_ok(GameFolder.configured_path()):
		_show_ready(CourseFiles.in_folder(GameFolder.configured_path()), [["Change game folder...", _choose_folder]])
	else:
		_show_desktop_choice()
	if not _menu_noted:
		_menu_noted = true
		LoadTimes.note("menu built")
		get_tree().process_frame.connect(func() -> void: LoadTimes.note("menu on screen"), CONNECT_ONE_SHOT)
	# The launcher's Course builder button starts the game with --designer.
	if OS.get_cmdline_user_args().has("--designer") and not _opened_from_launcher:
		_opened_from_launcher = true
		_open_designer.call_deferred()


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_home = MenuHome.new()
	add_child(_home.backdrop())
	# The menus scroll when they are taller than the window: a 720p screen
	# at a bigger Settings > Interface size, or a phone held sideways.
	var scroll := ScrollContainer.new()
	scroll.name = "MenuScroll"
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var box := _home.info
	_main_box = _home
	_setup = RoundSetupPanel.new()
	_setup.start_pressed.connect(_on_setup_start)
	_setup.back_pressed.connect(_close_setup)
	center.add_child(_setup)
	_settings = SettingsPanel.new()
	_settings.changed.connect(func() -> void: _graphics.apply_display(get_viewport()))
	_settings.back_pressed.connect(_close_settings)
	center.add_child(_settings)
	_players = PlayersPanel.new()
	_players.back_pressed.connect(_close_players)
	_players.edit_golfer.connect(_open_creator)
	center.add_child(_players)
	_stats = StatsPanel.new()
	_stats.back_pressed.connect(_close_stats)
	center.add_child(_stats)
	_online = OnlinePanel.new()
	_online.start_pressed.connect(_on_online_start)
	_online.back_pressed.connect(_close_online)
	center.add_child(_online)
	_leaderboard = LeaderboardPanel.new()
	_leaderboard.back_pressed.connect(_close_leaderboard)
	_leaderboard.play_pressed.connect(func() -> void:
		_leaderboard.visible = false
		_main_box.visible = true
		_play_daily())
	center.add_child(_leaderboard)
	_probe_online()
	add_child(_home)
	_creator = PlayerCreator.new()
	_creator.closed.connect(_close_creator)
	add_child(_creator)
	_golfer_select = GolferSelectPanel.new()
	_golfer_select.closed.connect(_close_golfer_select)
	_golfer_select.edit_requested.connect(_edit_from_select)
	add_child(_golfer_select)
	_setup.golfer_pressed.connect(_open_golfer_select_from_setup)
	_career = CareerPanel.new()
	_career.back_pressed.connect(_close_career)
	_career.play_pressed.connect(_on_career_play)
	center.add_child(_career)
	_tournament = TournamentPanel.new()
	_tournament.back_pressed.connect(_close_tournament)
	_tournament.play_pressed.connect(_on_tournament_play)
	center.add_child(_tournament)
	_courses = CoursesPanel.new()
	_courses.back_pressed.connect(_close_courses)
	_courses.add_links_pressed.connect(_add_web_course)
	_courses.remove_web_pressed.connect(_remove_web_course)
	center.add_child(_courses)

	_title = _home.title
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 19)
	_status.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	_status.add_theme_constant_override("shadow_offset_y", 1)
	box.add_child(_status)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(0, 22)
	_bar.visible = false
	box.add_child(_bar)
	_build_community(box)
	var note := Label.new()
	note.text = "LidarLinks began as a Links 2003 remake and contains nothing from the original game. Your files are read on your own computer.\n" + BuildInfo.label()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 12)
	note.modulate = Color(1, 1, 1, 0.5)
	_home.add_footer(note)


## Links to free fan-made courses on Links Corner (CommunityCourses), shown
## with the course picker.
func _build_community(box: VBoxContainer) -> void:
	_community = VBoxContainer.new()
	_community.visible = false
	_community.add_theme_constant_override("separation", 2)
	box.add_child(_community)
	var heading := Label.new()
	heading.text = "Free community courses on Links Corner:"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 16)
	_community.add_child(heading)
	for course: Dictionary in CommunityCourses.COURSES:
		var link := LinkButton.new()
		link.text = CommunityCourses.label(course)
		link.uri = CommunityCourses.page_url(course)
		link.add_theme_font_size_override("font_size", 15)
		var row := CenterContainer.new()
		row.add_child(link)
		_community.add_child(row)
	_community_hint = Label.new()
	_community_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_community_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_community_hint.add_theme_font_size_override("font_size", 14)
	_community_hint.modulate = Color(1, 1, 1, 0.7)
	_community.add_child(_community_hint)


func _set_buttons(items: Array) -> void:
	_items = items
	var labels: Array = items.map(func(item: Array) -> String: return item[0])
	_play = _home.set_items(items, primary_button(labels))
	if _play:
		_play.grab_focus.call_deferred()


## The button that gets keyboard focus: the first "Play ..." one, so Enter
## starts a round ("Players" must not match).
static func primary_button(labels: Array) -> int:
	for i in labels.size():
		var label: String = labels[i]
		if label == "Play" or label.begins_with("Play "):
			return i
	return -1


# --- Browser ----------------------------------------------------------------

func _check_stored() -> void:
	_status.text = "Looking for your game files..."
	_community.visible = false
	_set_buttons([])
	var state: String = await _web.state()
	match state:
		"ready":
			_prepare()
		"reconnect":
			_status.text = ("Kettle Hollow and the other built-in courses are ready. For your Links 2003 courses, "
				+ "press Use my game files: your browser asks for your OK to read them again.")
			_set_buttons(home_menu([
				["Use my game files", _reconnect],
				["Load different files...", _pick.bind(false)],
			], _online_items(), _home_actions()))
		_:
			_ask_for_files()


func _ask_for_files(problem := "") -> void:
	var text := ("Kettle Hollow is ready. For the real Links 2003 courses, load your own discs (.b6i, .iso, "
		+ ".bin, .nrg or .mdf) or game folder from any drive. Nothing is copied or uploaded.")
	if not _web.remembers():
		text += " This browser can't remember them, so you'll pick them again next time (it only takes a moment)."
	_status.text = text if problem.is_empty() else problem + "\n\n" + text
	_set_buttons(home_menu([
		["Load disc images...", _pick.bind(false)],
		["Load a game folder...", _pick.bind(true)],
	], _online_items(), _home_actions()))


## The menu before the player's Links 2003 files are open (browser, or a
## desktop with no game folder): the whole game, with `files` (the buttons
## for those files) after the ways to play. The "Your browser needs your OK" screen once showed only its file
## buttons and "Play the built-in course", so a returning Chrome or Edge
## player saw no way to pick a course, build one or start a career, and the
## online check then added Play online and Leaderboard as the only tiles.
static func home_menu(files: Array, online: Array, actions: Dictionary) -> Array:
	var items: Array = []
	for label: String in ["Play now", "Daily round", "Play a round"]:
		items.append([label, actions[label]])
	items += online
	for label: String in ["Tour event", "Career", "Tournament", "Real course", "Course designer"]:
		items.append([label, actions[label]])
	items += files
	for label: String in ["Courses", "Select golfer", "Players", "Stats", "Settings"]:
		items.append([label, actions[label]])
	return items


func _home_actions() -> Dictionary:
	return {
		"Play now": _play_placeholders,
		"Daily round": _play_daily,
		"Play a round": _setup_placeholders,
		"Tour event": _open_tour_event,
		"Career": _open_career,
		"Tournament": _open_tournament,
		"Real course": _open_real_course,
		"Course designer": _open_designer,
		"Courses": _open_courses,
		"Select golfer": _open_golfer_select,
		"Players": _open_players,
		"Stats": _open_stats,
		"Settings": _open_settings,
	}


func _reconnect() -> void:
	if _busy:
		return
	_busy = true
	var result: String = await _web.reconnect()
	_busy = false
	if result == "ready":
		_prepare()
	else:
		_ask_for_files("Couldn't open your game files again%s." % (
			"" if result != "error" else " (%s)" % _web.last_error))


## Copies the few files the game reads before a round into memory, then shows
## the course picker.
func _prepare() -> void:
	var files: Dictionary = await _web.stored_files()
	_status.text = "Preparing your game files..."
	_bar.visible = true
	var ok: bool = await _web.copy_startup_files(files)
	_bar.visible = false
	if not ok:
		_ask_for_files("Couldn't read your game files (%s)." % _web.last_error)
		return
	GameFolder.override_path = WebGameFiles.ROOT
	_stored = files
	_show_ready(CourseFiles.in_list(files.keys()), [
		["Add a course...", _pick_courses],
		["Load different files...", _pick.bind(false)],
		["Forget my files", _forget],
	])


func _pick(folder: bool) -> void:
	if _busy:
		return
	_busy = true
	_status.text = "Choose your files in the dialog."
	_bar.visible = true
	_bar.value = 0
	var n: int = await _web.pick_and_import(folder)
	_bar.visible = false
	_busy = false
	if n < 0:
		_status.text = "That didn't work: %s" % _web.last_error
		return
	if n == 0:
		_check_stored()
		return
	_prepare()


func _pick_courses() -> void:
	if _busy:
		return
	_busy = true
	_status.text = "Choose a course's .zip download or its .crz file."
	_bar.visible = true
	_bar.value = 0
	var n: int = await _web.pick_courses()
	_bar.visible = false
	_busy = false
	if n < 0:
		_status.text = "That didn't work: %s" % _web.last_error
		return
	_check_stored()


func _forget() -> void:
	await _web.forget()
	GameFolder.override_path = ""
	_stored = {}
	_course_paths = PackedStringArray()
	_check_stored()


# --- Ready to play ------------------------------------------------------------

## Shows the main menu: Play a round (the setup page offers the placeholder
## course plus any found in the player's files), `extra` buttons for the game
## files, Settings and Quit.
func _show_ready(courses: PackedStringArray, extra: Array) -> void:
	_course_paths = courses
	if courses.is_empty():
		_status.text = "Your game files are ready. No course files were found among them."
	else:
		_status.text = "Your game files are ready: %d courses." % courses.size()
	if _can_resume():
		_status.text += "
Saved round: %s." % SavedRound.describe()
	var items: Array = [["Play a round", _open_setup], ["Daily round", _play_daily]]
	items += _online_items()
	if _can_resume():
		items.append(["Resume round", _resume_round])
	items.append(["Tour event", _open_tour_event])
	items.append(["Career", _open_career])
	items.append(["Tournament", _open_tournament])
	items += extra + [["Select golfer", _open_golfer_select], ["Players", _open_players], ["Stats", _open_stats], ["Courses", _open_courses], ["Real course", _open_real_course], ["Course designer", _open_designer], ["Settings", _open_settings]]
	if not OS.has_feature("web"):
		items.append(["Quit", get_tree().quit])
	_set_buttons(items)
	if _web != null:
		_community_hint.text = "Download a course, then press Add a course and pick the .zip. It's played with your own copy of the game."
	else:
		_community_hint.text = "Download a course and put its .crz in your game folder's Courses folder."
	_community.visible = true
	# Back from a Career round: straight to the Career page.
	if Career.open_on_menu:
		Career.open_on_menu = false
		_open_career()
	elif Tournament.open_on_menu:
		Tournament.open_on_menu = false
		_open_tournament()


## Play now: straight onto Kettle Hollow's first tee with your last
## round's settings. It opened the full setup form (a dozen choices) before,
## which 2K25's one-press quick play made feel slow (2K25 quality pass).
## "Play a round" keeps the form.
func _play_placeholders() -> void:
	_course_paths = PackedStringArray()
	_open_setup()
	if _setup.visible:
		_setup._on_start()


## The daily round (DailyRound): today's built-in course, pins, wind and
## seed, the same for everyone.
func _play_daily() -> void:
	if _busy:
		return
	var saved := RoundSetup.load_saved()
	var player: String = saved.names[0] if not saved.names.is_empty() else "Player 1"
	var s := DailyRound.setup(DailyRound.today(), player)
	_setup_paths = _all_courses()
	var slot := 0 if s.course_key.is_empty() else _setup_paths.find(s.course_key) + 1
	GolfRound.resume = {}
	_launch(s, maxi(slot, 0))


func _setup_placeholders() -> void:
	_course_paths = PackedStringArray()
	_open_setup()


func _open_setup() -> void:
	if _busy:
		return
	var names := PackedStringArray([PlaceholderCourseLoader.NAME + " (built in)"])
	_setup_paths = CourseLibrary.shown(_all_courses())
	for path in _setup_paths:
		names.append(CourseFiles.display_name(path))
	var saved := RoundSetup.load_saved()
	# The last course played, or the first real one.
	var selected := 0 if _course_paths.is_empty() else 1
	var last := _last_course()
	if not last.is_empty() and _setup_paths.has(last):
		selected = _setup_paths.find(last) + 1
	_main_box.visible = false
	_settings.close()
	_players.close()
	_setup.course_paths = _setup_paths
	_setup.open(names, selected, saved)
	SceneFade.pop_in(_setup)


## Play online: the same course list as the setup page.
func _open_online() -> void:
	if _busy:
		return
	var names := PackedStringArray([PlaceholderCourseLoader.NAME + " (built in)"])
	_setup_paths = CourseLibrary.shown(_all_courses())
	for path in _setup_paths:
		names.append(CourseFiles.display_name(path))
	var saved := RoundSetup.load_saved()
	var me := saved.names[0] if not saved.names.is_empty() and saved.names[0] != RoundSetup.DEFAULT_NAMES[0] else ""
	_main_box.visible = false
	_online.course_paths = _setup_paths
	_online.open(names, me)
	SceneFade.pop_in(_online)


## Asks the online server if it's there (a few bytes, once a run). When it
## answers, the menu showing gets Play online and Leaderboard.
func _probe_online() -> void:
	if OnlineSettings.reachable or OnlineSettings.server().is_empty():
		return
	var http := HTTPRequest.new()
	http.timeout = 8.0
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or not OnlineSettings.is_hello(code, body):
			return
		OnlineSettings.reachable = true
		var labels: Array = _items.map(func(item: Array) -> String: return item[0])
		if _items.is_empty() or labels.has("Play online"):
			return
		var at := labels.find("Play a round")
		var items := _items.duplicate()
		var extra := _online_items()
		for i in extra.size():
			items.insert(at + 1 + i if at >= 0 else items.size(), extra[i])
		_set_buttons(items))
	if http.request(OnlineSettings.server() + "/") != OK:
		http.queue_free()


## "Play online" and "Leaderboard", once there is a server (OnlineSettings).
func _online_items() -> Array:
	if not OnlineSettings.available():
		return []
	return [["Play online", _open_online], ["Leaderboard", _open_leaderboard]]


func _open_leaderboard() -> void:
	if _busy:
		return
	_main_box.visible = false
	_leaderboard.open()
	SceneFade.pop_in(_leaderboard)


func _close_leaderboard() -> void:
	_leaderboard.visible = false
	_main_box.visible = true
	SceneFade.pop_in(_main_box)


func _close_online() -> void:
	_online.visible = false
	_main_box.visible = true
	SceneFade.pop_in(_main_box)


func _on_online_start(chosen: RoundSetup, course_index: int, online_round: OnlineRound) -> void:
	_online.visible = false
	GolfRound.next_online = online_round
	GolfRound.resume = {}
	_launch(chosen, course_index)


func _close_setup() -> void:
	_setup.visible = false
	_main_box.visible = true
	SceneFade.pop_in(_main_box)
	if _play:
		_play.grab_focus.call_deferred()


func _open_players() -> void:
	_main_box.visible = false
	_players.open()
	SceneFade.pop_in(_players)


func _open_creator(player_name: String) -> void:
	_players.close()
	_creator.open(player_name)
	SceneFade.pop_in(_creator)


func _close_creator(player_name: String) -> void:
	if _creator_from_select:
		_creator_from_select = false
		_golfer_select.open(player_name)
		SceneFade.pop_in(_golfer_select)
		return
	_open_players()


## Select golfer from the main menu: for the player who played last (the
## round setup's first player), as Play now plays them.
func _open_golfer_select() -> void:
	if _busy:
		return
	var saved := RoundSetup.load_saved()
	_main_box.visible = false
	_settings.close()
	_players.close()
	_select_from_setup = false
	_golfer_select.open(saved.names[0] if not saved.names.is_empty() else "")
	SceneFade.pop_in(_golfer_select)


func _open_golfer_select_from_setup(player_name: String) -> void:
	_setup.visible = false
	_select_from_setup = true
	_golfer_select.open(player_name)
	SceneFade.pop_in(_golfer_select)


func _close_golfer_select(_player_name: String) -> void:
	if _select_from_setup:
		_select_from_setup = false
		_setup.visible = true
		_setup.refresh_golfers()
		SceneFade.pop_in(_setup)
		return
	_main_box.visible = true
	SceneFade.pop_in(_main_box)
	if _play:
		_play.grab_focus.call_deferred()


func _edit_from_select(player_name: String) -> void:
	_creator_from_select = true
	_creator.open(player_name)
	SceneFade.pop_in(_creator)


func _open_stats() -> void:
	_main_box.visible = false
	_stats.open()
	SceneFade.pop_in(_stats)


func _close_stats() -> void:
	_stats.close()
	_main_box.visible = true
	SceneFade.pop_in(_main_box)


func _close_players() -> void:
	_players.close()
	_main_box.visible = true
	SceneFade.pop_in(_main_box)
	if _play:
		_play.grab_focus.call_deferred()


func _open_career() -> void:
	if _busy:
		return
	_setup_paths = _all_courses()
	var titles := PackedStringArray()
	for path in _setup_paths:
		titles.append(CourseFiles.display_name(path))
	_main_box.visible = false
	_settings.close()
	_players.close()
	_career.open(_setup_paths, titles)
	SceneFade.pop_in(_career)


func _close_career() -> void:
	_career.close()
	_main_box.visible = true
	SceneFade.pop_in(_main_box)
	if _play:
		_play.grab_focus.call_deferred()


## Plays the next Career round on its event's course, carrying on with it if
## it was saved part way through.
func _on_career_play(chosen: RoundSetup) -> void:
	if _busy or chosen == null:
		return
	var slot := 0
	if not chosen.course_key.is_empty():
		_setup_paths = _all_courses()
		slot = _setup_paths.find(chosen.course_key) + 1
		if slot <= 0:
			_career.set_problem("%s isn't among your courses now. Load your game files again, or withdraw from this event." % chosen.course_name)
			return
	var saved := SavedRound.load_setup()
	GolfRound.resume = {}
	if saved != null and saved.career == chosen.career:
		chosen = saved
		GolfRound.resume = SavedRound.load_state()
	_career.close()
	_launch(chosen, slot)


func _open_tournament() -> void:
	if _busy:
		return
	_setup_paths = _all_courses()
	var titles := PackedStringArray()
	for path in _setup_paths:
		titles.append(CourseFiles.display_name(path))
	_main_box.visible = false
	_settings.close()
	_players.close()
	_tournament.open(_setup_paths, titles)
	SceneFade.pop_in(_tournament)


## Tour event: one click builds a 72-hole PGA Tour-style week
## (Tournament.tour_event) on one of the courses and opens its page, ready
## for round 1. A tournament already under way opens as it is.
func _open_tour_event() -> void:
	if _busy:
		return
	var t := Tournament.load_saved()
	if t == null or t.over():
		var keys := CourseLibrary.shown(_all_courses())
		var picks: Array[String] = [""]  # Kettle Hollow
		var designed := DesignedCourse.saved_paths()
		for k in keys:
			if not designed.has(k):
				picks.append(k)
		var key: String = picks[randi() % picks.size()]
		var course_title := PlaceholderCourseLoader.NAME if key.is_empty() else CourseFiles.display_name(key)
		var saved := RoundSetup.load_saved()
		var player: String = saved.names[0] if not saved.names.is_empty() else "Player 1"
		Tournament.tour_event(player, key, course_title, randi()).save()
	_open_tournament()


func _close_tournament() -> void:
	_tournament.close()
	_main_box.visible = true
	SceneFade.pop_in(_main_box)
	if _play:
		_play.grab_focus.call_deferred()


## Plays the person's next tournament round on its course, carrying on with
## it if it was saved part way through.
func _on_tournament_play(chosen: RoundSetup) -> void:
	if _busy or chosen == null:
		return
	var slot := 0
	if not chosen.course_key.is_empty():
		_setup_paths = _all_courses()
		slot = _setup_paths.find(chosen.course_key) + 1
		if slot <= 0:
			_tournament.set_problem("%s isn't among your courses now. Load your game files again, or withdraw." % chosen.course_name)
			return
	var saved := SavedRound.load_setup()
	GolfRound.resume = {}
	if saved != null and saved.tournament == chosen.tournament:
		chosen = saved
		GolfRound.resume = SavedRound.load_state()
	_tournament.close()
	_launch(chosen, slot)


## Every course the setup page offers after the placeholder: the game's
## courses, the other built-in courses, those the player added (desktop),
## then the player's own designs.
## The setup and online pages leave out hidden ones (CourseLibrary.shown).
func _all_courses() -> PackedStringArray:
	return _course_paths + PackedStringArray(PlaceholderCourseLoader.EPIC.keys()) + CourseLibrary.added_courses() + DesignedCourse.saved_paths()


# --- Courses page ---------------------------------------------------------------

func _open_courses() -> void:
	if _busy:
		return
	_main_box.visible = false
	_settings.close()
	_players.close()
	_courses.open(_course_paths, await _web_added(), _web != null)
	SceneFade.pop_in(_courses)


func _close_courses() -> void:
	_courses.close()
	_main_box.visible = true
	SceneFade.pop_in(_main_box)
	if _play:
		_play.grab_focus.call_deferred()


## The browser's added courses among the game's course files.
func _web_added() -> PackedStringArray:
	if _web == null or _stored.is_empty():
		return PackedStringArray()
	return CourseFiles.in_list(Array(await _web.added_courses()))


func _add_web_course() -> void:
	if _busy or _web == null:
		return
	if _stored.is_empty():
		_courses.refresh(_course_paths, PackedStringArray(), "Load your game files first: Links courses are played with your own copy of the game.")
		return
	_busy = true
	var n: int = await _web.pick_courses()
	_busy = false
	await _reload_web_courses("That didn't work: %s" % _web.last_error if n < 0 else ("Added." if n > 0 else ""))


func _remove_web_course(rel: String) -> void:
	if _busy or _web == null:
		return
	_busy = true
	var ok: bool = await _web.remove_course(rel)
	_busy = false
	await _reload_web_courses(("Deleted %s." % rel.get_file().get_basename()) if ok else "Couldn't delete it: %s" % _web.last_error)


## Reads the browser's game files again after an add or remove.
func _reload_web_courses(message: String) -> void:
	_stored = await _web.stored_files()
	_course_paths = CourseFiles.in_list(_stored.keys())
	_courses.refresh(_course_paths, await _web_added(), message)


## True if there is a saved round and its course is among the player's files
## or designs (or it was on the placeholder course).
func _can_resume() -> bool:
	return _resume_slot() >= 0


## Where the saved round's course sits in the setup list (0: the
## placeholder), or -1 if there's no saved round or its course is gone.
## Fills the setup list, so the menu can resume before the setup page has
## been opened.
func _resume_slot() -> int:
	var s := SavedRound.load_setup()
	if s == null:
		return -1
	if s.course_key.is_empty():
		return 0
	_setup_paths = _all_courses()
	var i := _setup_paths.find(s.course_key)
	return -1 if i < 0 else i + 1


## Carries on with the saved round (SavedRound) from where it stopped.
func _resume_round() -> void:
	if _busy:
		return
	var slot := _resume_slot()
	if slot < 0:
		return
	GolfRound.resume = SavedRound.load_state()
	_launch(SavedRound.load_setup(), slot)


func _open_settings() -> void:
	_main_box.visible = false
	_settings.open(_graphics)
	SceneFade.pop_in(_settings)


func _close_settings() -> void:
	_settings.close()
	_main_box.visible = true
	SceneFade.pop_in(_main_box)
	if _play:
		_play.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		if _settings.visible:
			_close_settings()
		elif _setup.visible:
			_close_setup()
		elif _creator.visible:
			_creator.cancel()
		elif _golfer_select.visible:
			_golfer_select.cancel()
		elif _players.visible:
			_close_players()
		elif _stats.visible:
			_close_stats()
		elif _career.visible:
			_close_career()
		elif _tournament.visible:
			_close_tournament()
		elif _courses.visible and not _courses.busy():
			_close_courses()


static func _last_course() -> String:
	var cfg := ConfigFile.new()
	cfg.load(GameFolder.SETTINGS_PATH)
	return cfg.get_value("round", "course", "")


func _on_setup_start(chosen: RoundSetup, course_index: int) -> void:
	if _busy:
		return
	chosen.save()
	var cfg := ConfigFile.new()
	cfg.load(GameFolder.SETTINGS_PATH)
	cfg.set_value("round", "course", "" if course_index <= 0 else _setup_paths[course_index - 1])
	cfg.save(GameFolder.SETTINGS_PATH)
	GolfRound.resume = {}
	_launch(chosen, course_index)


## Starts the round in `chosen` on the course at `course_index` in the setup
## page's list (0 is the placeholder), copying the course into memory first in
## the browser.
func _launch(chosen: RoundSetup, course_index: int) -> void:
	chosen.course_key = "" if course_index <= 0 else _setup_paths[course_index - 1]
	GolfRound.setup = chosen
	if course_index <= 0:
		chosen.course_path = ""
		GolfRound.chosen_course = ""
		_start()
		return
	_close_setup()
	var path := _setup_paths[course_index - 1]
	if _web != null and from_picked_files(path, _stored):
		# In the browser a course from the player's own files is copied into
		# memory only when chosen.
		_busy = true
		_bar.visible = true
		_status.text = "Loading %s..." % CourseFiles.display_name(path)
		for rel: String in _course_files(path):
			if not await _web.copy_file(rel, _stored[rel]):
				_status.text = "Couldn't load the course: %s" % _web.last_error
				_bar.visible = false
				_busy = false
				return
		path = WebGameFiles.ROOT.path_join(path)
	chosen.course_path = path
	GolfRound.chosen_course = path
	_start()


## Whether a course is one of the player's picked game files (copied into
## memory before the round in the browser). The built-in courses (res://)
## and the player's designs (user://) are already there, and need no game
## files at all.
static func from_picked_files(path: String, stored: Dictionary) -> bool:
	return not path.begins_with("res://") and not path.begins_with("user://") and stored.has(path)


## The picked files that belong to a course: the course itself and any
## companions with the same base name.
func _course_files(rel: String) -> Array[String]:
	var out: Array[String] = [rel]
	var stem := rel.get_basename().to_lower()
	for other: String in _stored:
		if other.get_basename().to_lower() == stem and other != rel and other.get_extension().to_lower() in CourseFiles.COMPANIONS:
			out.append(other)
	return out


func _on_progress(file_name: String, done: int, total: int) -> void:
	if total > 0:
		_bar.value = 100.0 * done / total
	if not file_name.is_empty():
		_status.text = "%s   (%d of %d MB)" % [file_name, done / 1048576, total / 1048576]


# --- Desktop ----------------------------------------------------------------

func _show_desktop_choice() -> void:
	# No developer paths on the front page (2K25 quality pass): the folder
	# picker and docs/ explain the extracted-disc route.
	_status.text = "Kettle Hollow is ready. Add your Links 2003 game folder to play the original courses too."
	_set_buttons(home_menu([["Choose game folder...", _choose_folder]], _online_items(), _home_actions()))


func _choose_folder() -> void:
	var dlg := FileDialog.new()
	dlg.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	dlg.access = FileDialog.ACCESS_FILESYSTEM
	dlg.use_native_dialog = true
	dlg.title = "Choose your Links 2003 folder"
	dlg.dir_selected.connect(_on_folder_chosen)
	add_child(dlg)
	dlg.popup_centered_ratio(0.7)


func _on_folder_chosen(path: String) -> void:
	if not _folder_ok(path):
		_status.text = "That folder doesn't look like Links 2003 (no OBJECT.LIB, Courses or GAME folder). Try another."
		return
	var cfg := ConfigFile.new()
	cfg.load(GameFolder.SETTINGS_PATH)
	cfg.set_value("game", "folder", path)
	cfg.save(GameFolder.SETTINGS_PATH)
	_show_ready(CourseFiles.in_folder(path), [["Change game folder...", _choose_folder]])


static func _folder_ok(path: String) -> bool:
	if path.is_empty() or not DirAccess.dir_exists_absolute(path):
		return false
	var dir := DirAccess.open(path)
	if dir == null:
		return false
	for entry in dir.get_directories() + dir.get_files():
		if entry.to_lower() in ["game", "courses", "object.lib", "object"]:
			return true
	return false


func _start() -> void:
	SceneFade.change_scene(get_tree(), MAIN_SCENE, SceneFade.round_message())


## Real course: the designer with its real-course search open.
func _open_real_course() -> void:
	if _busy:
		return
	CourseDesigner.open_real = true
	_open_designer()


## Opens the course designer on the last course designed, if any.
func _open_designer() -> void:
	if _busy:
		return
	if CourseDesigner.last_path.is_empty():
		var saved := DesignedCourse.saved_paths()
		var last := _last_course()
		if saved.has(last):
			CourseDesigner.last_path = last
	SceneFade.change_scene(get_tree(), DESIGNER_SCENE)
