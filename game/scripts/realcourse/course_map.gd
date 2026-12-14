class_name CourseMap
extends Control
## A world map to find a real course on: satellite tiles (Esri World
## Imagery, shown live with its credit and never saved, as the designer's
## satellite guide is) with every golf course OpenStreetMap has in view
## marked on it once the map is zoomed in far enough. Drag to move, scroll
## or pinch (or the + and - buttons) to zoom; click a course's marker to
## pick it. Desktop and browser.

## A course's marker was clicked: a place RealCourseFetcher.build takes.
signal picked(place: Dictionary)

const TILE := 256
const MIN_ZOOM := 2
const MAX_ZOOM := 17
## From this zoom (about 40 km across the map) the courses in view are
## asked for and marked.
const COURSE_ZOOM := 10
## Seconds the map must rest before the courses in view are asked for.
const ASK_AFTER := 0.7
## Seconds before the courses are asked for again after the servers failed.
const RETRY_SECS := 15.0
## Tiles downloaded at once, and kept in memory.
const DOWNLOADS := 6
const KEEP_TILES := 400
## Pixels from a marker a click still picks it.
const PICK_PX := 14.0
const MARKER := Color(1.0, 0.84, 0.2)
const MARKER_PICKED := Color(1.0, 0.35, 0.2)

## The map's middle and zoom.
var lat := 30.0
var lon := 0.0
var zoom := 2
## The courses marked, and the one picked.
var courses: Array[Dictionary] = []
var chosen: Dictionary = {}

var _tiles := {}  ## Vector3i(x, y, z) -> Texture2D (null while it downloads)
var _tile_order: Array[Vector3i] = []
var _wanted: Array[Vector3i] = []
var _free: Array[HTTPRequest] = []
var _dragging := false
var _moved := 0.0
var _rest := 0.0
var _asked_box := Rect2()
var _asking := false
var _fetcher: RealCourseFetcher
var _note := ""


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_CLICK
	for i in DOWNLOADS:
		var req := HTTPRequest.new()
		req.timeout = 20.0
		add_child(req)
		_free.append(req)
	_fetcher = RealCourseFetcher.new()
	add_child(_fetcher)
	var zoom_box := VBoxContainer.new()
	zoom_box.position = Vector2(8, 8)
	add_child(zoom_box)
	for z: int in [1, -1]:
		var b := Button.new()
		b.text = "+" if z > 0 else "-"
		b.custom_minimum_size = Vector2(32, 32)
		b.pressed.connect(func() -> void: zoom_by(z, size * 0.5))
		zoom_box.add_child(b)
	resized.connect(_view_changed)
	_view_changed()


## Centres the map on (p_lat, p_lon) at `p_zoom`.
func show_place(p_lat: float, p_lon: float, p_zoom := 14) -> void:
	lat = clampf(p_lat, -85.0, 85.0)
	lon = wrapf(p_lon, -180.0, 180.0)
	zoom = clampi(p_zoom, MIN_ZOOM, MAX_ZOOM)
	_view_changed()


## Zooms by `steps` levels, keeping the map point under `at` in place.
func zoom_by(steps: int, at: Vector2) -> void:
	var z := clampi(zoom + steps, MIN_ZOOM, MAX_ZOOM)
	if z == zoom:
		return
	# The point under `at` stays under it: the new middle is that point,
	# scaled to the new zoom, less its offset from the middle.
	var keep := screen_to_world(at) * pow(2.0, z - zoom)
	zoom = z
	var ll := lat_lon_of(keep - (at - size * 0.5), zoom)
	lat = ll.x
	lon = ll.y
	_view_changed()


# --- Web mercator -------------------------------------------------------------

## World pixel of (p_lat, p_lon) at zoom `z`.
static func world_of(p_lat: float, p_lon: float, z: int) -> Vector2:
	var n := TILE * pow(2.0, z)
	var la := deg_to_rad(clampf(p_lat, -85.05, 85.05))
	return Vector2((p_lon + 180.0) / 360.0 * n, (1.0 - log(tan(la) + 1.0 / cos(la)) / PI) * 0.5 * n)


## (lat, lon) of world pixel `w` at zoom `z`.
static func lat_lon_of(w: Vector2, z: int) -> Vector2:
	var n := TILE * pow(2.0, z)
	var lo := w.x / n * 360.0 - 180.0
	var la := rad_to_deg(atan(sinh(PI * (1.0 - 2.0 * w.y / n))))
	return Vector2(clampf(la, -85.0, 85.0), wrapf(lo, -180.0, 180.0))


## World pixel under screen point `p`.
func screen_to_world(p: Vector2) -> Vector2:
	return world_of(lat, lon, zoom) + (p - size * 0.5)


func _screen_of(p_lat: float, p_lon: float) -> Vector2:
	return world_of(p_lat, p_lon, zoom) - world_of(lat, lon, zoom) + size * 0.5


## The view's box: south, west, north, east.
func view_box() -> Array:
	var tl := lat_lon_of(screen_to_world(Vector2.ZERO), zoom)
	var br := lat_lon_of(screen_to_world(size), zoom)
	return [br.x, tl.y, tl.x, br.y]


# --- Input ----------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_by(1, mb.position)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_by(-1, mb.position)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_moved = 0.0
				if mb.double_click:
					zoom_by(1, mb.position)
			else:
				_dragging = false
				if _moved < 6.0:
					_click(mb.position)
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_moved += mm.relative.length()
		var ll := lat_lon_of(world_of(lat, lon, zoom) - mm.relative, zoom)
		lat = ll.x
		lon = ll.y
		_view_changed()
		accept_event()
	elif event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		if mg.factor > 1.15:
			zoom_by(1, mg.position)
		elif mg.factor < 0.87:
			zoom_by(-1, mg.position)
		accept_event()


func _click(at: Vector2) -> void:
	var best := {}
	var best_d := PICK_PX
	for c in courses:
		var d := _screen_of(float(c["lat"]), float(c["lon"])).distance_to(at)
		if d < best_d:
			best_d = d
			best = c
	if best.is_empty():
		return
	chosen = best
	queue_redraw()
	picked.emit(best)


# --- Tiles and courses ------------------------------------------------------------

func _view_changed() -> void:
	_rest = 0.0
	_want_tiles()
	queue_redraw()


func _want_tiles() -> void:
	_wanted.clear()
	if size.x < 1.0 or size.y < 1.0:
		return
	var tl := screen_to_world(Vector2.ZERO)
	var br := screen_to_world(size)
	var n := int(pow(2.0, zoom))
	var mid := (tl + br) * 0.5 / TILE
	var keys: Array[Vector3i] = []
	for ty in range(floori(tl.y / TILE), floori(br.y / TILE) + 1):
		if ty < 0 or ty >= n:
			continue
		for tx in range(floori(tl.x / TILE), floori(br.x / TILE) + 1):
			keys.append(Vector3i(tx, ty, zoom))
	# Middle first.
	keys.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
		return Vector2(a.x + 0.5, a.y + 0.5).distance_squared_to(mid) < Vector2(b.x + 0.5, b.y + 0.5).distance_squared_to(mid))
	for k in keys:
		var key := Vector3i(posmod(k.x, n), k.y, k.z)
		if not _tiles.has(key) and not key in _wanted:
			_wanted.append(key)


func _process(delta: float) -> void:
	while not _wanted.is_empty() and not _free.is_empty():
		_download(_wanted.pop_front(), _free.pop_back())
	_rest += delta
	if zoom >= COURSE_ZOOM and _rest >= ASK_AFTER and not _asking:
		var b := view_box()
		var view := Rect2(float(b[1]), float(b[0]), float(b[3]) - float(b[1]), float(b[2]) - float(b[0]))
		if not _asked_box.encloses(view):
			_ask_courses(view)


func _download(key: Vector3i, req: HTTPRequest) -> void:
	_tiles[key] = null
	var url := str(AerialPhotos.GUIDE["url"]).replace("{z}", str(key.z)).replace("{x}", str(key.x)).replace("{y}", str(key.y))
	if req.request(url) != OK:
		_tiles.erase(key)
		_free.append(req)
		return
	var res: Array = await req.request_completed
	_free.append(req)
	if not is_instance_valid(self):
		return
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS or int(res[1]) != 200:
		_tiles.erase(key)
		return
	var img := Image.new()
	var bytes: PackedByteArray = res[3]
	if img.load_jpg_from_buffer(bytes) != OK and img.load_png_from_buffer(bytes) != OK:
		_tiles.erase(key)
		return
	_tiles[key] = ImageTexture.create_from_image(img)
	_tile_order.append(key)
	while _tile_order.size() > KEEP_TILES:
		_tiles.erase(_tile_order.pop_front())
	queue_redraw()


## Asks the map servers for the courses in `view` (a little beyond it, so
## a small move needn't ask again).
func _ask_courses(view: Rect2) -> void:
	_asking = true
	var box := view.grow_individual(view.size.x * 0.25, view.size.y * 0.25, view.size.x * 0.25, view.size.y * 0.25)
	_note = "Finding the courses here..."
	queue_redraw()
	var found: Variant = await _fetcher.courses_in(box.position.y, box.position.x, box.end.y, box.end.x)
	if not is_instance_valid(self):
		return
	_asking = false
	if found == null:
		# Asked again after RETRY_SECS of rest, or as soon as the map moves on.
		_note = "The map servers are busy; trying again shortly."
		_rest = -RETRY_SECS
		queue_redraw()
		return
	_asked_box = box
	courses.assign(found)
	_note = "No golf courses mapped here." if courses.is_empty() else ""
	queue_redraw()


# --- Drawing ----------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.1, 0.12))
	var origin := world_of(lat, lon, zoom) - size * 0.5
	var n := int(pow(2.0, zoom))
	var tl := origin
	var br := origin + size
	for ty in range(floori(tl.y / TILE), floori(br.y / TILE) + 1):
		if ty < 0 or ty >= n:
			continue
		for tx in range(floori(tl.x / TILE), floori(br.x / TILE) + 1):
			var tex: Variant = _tiles.get(Vector3i(posmod(tx, n), ty, zoom))
			var at := Vector2(tx * TILE, ty * TILE) - origin
			if tex is Texture2D:
				draw_texture_rect(tex, Rect2(at, Vector2(TILE, TILE)), false)
			else:
				# The level above, scaled up, while this one downloads.
				var up: Variant = _tiles.get(Vector3i(posmod(tx, n) >> 1, ty >> 1, zoom - 1))
				if up is Texture2D:
					var src := Rect2(Vector2((posmod(tx, n) & 1) * TILE * 0.5, (ty & 1) * TILE * 0.5), Vector2(TILE * 0.5, TILE * 0.5))
					draw_texture_rect_region(up, Rect2(at, Vector2(TILE, TILE)), src)
	var font := get_theme_default_font()
	if zoom >= COURSE_ZOOM:
		for c in courses:
			var p := _screen_of(float(c["lat"]), float(c["lon"]))
			if not Rect2(Vector2.ZERO, size).grow(10.0).has_point(p):
				continue
			var picked_one := c == chosen
			draw_circle(p, 8.0 if picked_one else 6.0, Color(0, 0, 0, 0.6))
			draw_circle(p, 6.0 if picked_one else 4.5, MARKER_PICKED if picked_one else MARKER)
			if picked_one or zoom >= 13:
				var t := str(c["name"])
				draw_string_outline(font, p + Vector2(10, 5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.8))
				draw_string(font, p + Vector2(10, 5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	var hint := _note
	if zoom < COURSE_ZOOM:
		hint = "Zoom in on a place to see its golf courses, or search above."
	if not hint.is_empty():
		var w := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var at := Vector2((size.x - w) * 0.5, 26.0)
		draw_rect(Rect2(at + Vector2(-8, -18), Vector2(w + 16, 26)), Color(0, 0, 0, 0.6))
		draw_string(font, at, hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	var credit := "Powered by Esri. Source: Esri, Maxar, Earthstar Geographics. Courses (c) OpenStreetMap contributors"
	draw_string_outline(font, Vector2(6, size.y - 6), credit, HORIZONTAL_ALIGNMENT_LEFT, size.x - 12, 10, 3, Color(0, 0, 0, 0.8))
	draw_string(font, Vector2(6, size.y - 6), credit, HORIZONTAL_ALIGNMENT_LEFT, size.x - 12, 10, Color(1, 1, 1, 0.85))
