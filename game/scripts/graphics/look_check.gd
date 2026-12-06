class_name LookCheck
extends Node
## Look check: the same fixed views of the hole being played, taken with
## the HUD hidden and saved as full-size pictures, so a frame from the
## owner's Mac, iPad or phone can be laid beside the cloud's render of the
## very same view (tests/hole_audit.gd runs these views) and compared pixel
## for pixel: tee, down the hole, the fairway at 150 m, the green from 25 m,
## the tree line, the golfer at address. Before, each graphics pass took
## its own pictures from its own spots, and look problems on real devices
## (iPhone, Safari, an integrated GPU) were found by the owner first.
##
## Pause menu > Look check, or F9 in a round. On the desktop each view is
## saved to the user folder's look_check/ with a sheet of all six and a
## note of the device; in a browser, one sheet is downloaded (browsers let
## a page start one download per tap).

signal finished(note: String)

const VIEWS: Array[String] = ["tee", "down", "fairway", "green", "trees", "golfer"]
## Frames to wait on each view before taking it: the temporal upscaler and
## anti-aliasing, the grass and the trees' levels of detail settle over
## the first frames after a camera cut.
const SETTLE_FRAMES := 14
## The longest a view waits for its grass and fescue to finish building.
const GROW_WAIT_MS := 240000
## Each view's width in the browser's sheet (the desktop keeps full size).
const SHEET_CELL_WIDTH := 1280

var running := false


## Views of `game`'s current hole, one by one; `out_dir` overrides where
## the desktop files go (the audit harness). Returns the saved paths.
func run(game: GolfRound, out_dir := "") -> PackedStringArray:
	var saved := PackedStringArray()
	if running or game == null or game.hole == null:
		return saved
	running = true
	var layers: Array[CanvasLayer] = []
	for c in game.get_children():
		if c is CanvasLayer and c != game.post and (c as CanvasLayer).visible:
			(c as CanvasLayer).visible = false
			layers.append(c)
	if game.aim_marker != null and game.aim_marker.visible:
		game.aim_marker.visible = false
	var frames: Array[Image] = []
	for v in VIEWS:
		set_view(game, v)
		for i in SETTLE_FRAMES:
			await get_tree().process_frame
		# The grass and fescue round the new view build a few milliseconds
		# a frame; on a slow renderer (the cloud's, a few frames a second)
		# the frame was taken long before they had grown. Wait for them,
		# up to GROW_WAIT_MS.
		var grow_start := Time.get_ticks_msec()
		FescueField.fast_build = true
		while _growing(game) and Time.get_ticks_msec() - grow_start < GROW_WAIT_MS:
			await get_tree().process_frame
		FescueField.fast_build = false
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		frames.append(img)
	for l in layers:
		l.visible = true
	if game.aim_marker != null:
		game.aim_marker.visible = true
	game._aim_camera(true)
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "-")
	var tag := "%s-%s-%s" % [stamp, renderer_tag(), GraphicsSettings.LOOK_NAMES[game.graphics.look].to_lower().replace(" ", "")]
	var note := ""
	if OS.has_feature("web") and out_dir.is_empty():
		var sheet := make_sheet(frames, SHEET_CELL_WIDTH)
		var file := "lookcheck-%s.jpg" % tag
		JavaScriptBridge.download_buffer(sheet.save_jpg_to_buffer(0.9), file, "image/jpeg")
		note = "Look check saved %s to your downloads" % file
		saved.append(file)
	else:
		var dir := out_dir if not out_dir.is_empty() else "user://look_check"
		DirAccess.make_dir_recursive_absolute(dir)
		for i in frames.size():
			var path := "%s/%s-%s.jpg" % [dir, tag, VIEWS[i]]
			if frames[i] != null and not frames[i].is_empty() and frames[i].save_jpg(path, 0.92) == OK:
				saved.append(path)
		var sheet_path := "%s/%s-sheet.jpg" % [dir, tag]
		make_sheet(frames, mini(960, frames[0].get_width() if not frames.is_empty() else 960)).save_jpg(sheet_path, 0.9)
		saved.append(sheet_path)
		var f := FileAccess.open("%s/%s-device.txt" % [dir, tag], FileAccess.WRITE)
		if f != null:
			f.store_string(device_note(game))
		note = "Look check saved to %s" % ProjectSettings.globalize_path(dir)
	print(note)
	print(device_note(game))
	running = false
	finished.emit(note)
	return saved


## The point `d` metres along `hole`'s route from the tee (x, z) and the
## route's direction there: [Vector2 point, Vector2 unit direction]. A hole
## without a route goes straight from the tee to the pin.
static func along_route(hole: HoleData, d: float) -> Array:
	var pts := hole.route
	if pts.size() < 2:
		pts = PackedVector2Array([Vector2(hole.tee.x, hole.tee.z), Vector2(hole.pin.x, hole.pin.z)])
	var left := d
	for i in pts.size() - 1:
		var seg := pts[i + 1] - pts[i]
		var n := seg.length()
		if n <= 0.0:
			continue
		if left <= n or i == pts.size() - 2:
			return [pts[i] + seg / n * minf(left, n), seg / n]
		left -= n
	return [pts[0], Vector2(0, 1)]


## The fairway point nearest `p` across the hole (along `across`, out to
## 40 m either way), so the fairway view stands on mown turf; `p` itself
## when there is none.
static func _nearest_fairway(t: CourseTerrain, p: Vector2, across: Vector2) -> Vector2:
	for k in 81:
		var off := floorf((k + 1) * 0.5) * (1.0 if k % 2 == 1 else -1.0)
		var q := p + across * off
		if t.surface_at(q.x, q.y) == Surface.Type.FAIRWAY and t.surface_at(q.x + across.x * 3.0, q.y + across.y * 3.0) == Surface.Type.FAIRWAY:
			return q
	return p


## True while the grass or fescue round the camera is still being built.
static func _growing(game: GolfRound) -> bool:
	return (game.grass != null and game.grass.pending) or (game.fescue != null and game.fescue.pending)


## Points `game`'s camera at view `v` (one of VIEWS) of its current hole.
## Fixed by the hole's tee and pin, so every device sees the same frame.
static func set_view(game: GolfRound, v: String) -> void:
	var tee := game.hole.tee
	var pin := game.hole.pin
	var dir := Vector3(pin.x - tee.x, 0, pin.z - tee.z).normalized()
	var side := dir.cross(Vector3.UP)
	var t := game.hole.terrain
	var ground := func(p: Vector3) -> Vector3: return Vector3(p.x, t.height_at(p.x, p.z), p.z)
	match v:
		"tee":
			game._aim_camera(true)
		"down":
			game.camera.look_from(ground.call(tee - dir * 6.0) + Vector3.UP * 1.7, ground.call(tee + dir * 220.0))
		"fairway":
			# Along the hole's route, not the straight tee-to-pin line: on a
			# dogleg that line put the camera in the rough looking at trees.
			var at := along_route(game.hole, 150.0)
			var fd := Vector3(at[1].x, 0.0, at[1].y)
			var fs := fd.cross(Vector3.UP)
			# On the fairway itself: a route point can sit in the rough
			# beside it (Kettle Hollow's 2nd put the view in the rough).
			var on := _nearest_fairway(t, at[0], Vector2(fs.x, fs.z))
			var m: Vector3 = ground.call(Vector3(on.x, 0.0, on.y))
			game.camera.look_from(m + fs * 3.0 + Vector3.UP * 1.6, ground.call(m + fd * 8.0 + fs * 1.0))
		"green":
			game.camera.look_from(ground.call(pin - dir * 25.0) + Vector3.UP * 1.7, pin)
		"trees":
			var m2: Vector3 = ground.call(tee + dir * 120.0)
			game.camera.look_from(m2 + Vector3.UP * 1.7, ground.call(m2 + side * 40.0) + Vector3.UP * 6.0)
		"golfer":
			if game.golfer != null:
				var gp: Vector3 = game.golfer.global_position
				game.camera.look_from(gp + dir * 3.5 + side * 1.5 + Vector3.UP * 1.3, gp + Vector3.UP * 1.0)


## The frames side by side, three to a row, each `cell_width` wide.
static func make_sheet(frames: Array[Image], cell_width: int) -> Image:
	var good: Array[Image] = []
	for f in frames:
		if f != null and not f.is_empty():
			good.append(f)
	if good.is_empty():
		return Image.create(8, 8, false, Image.FORMAT_RGB8)
	var w := cell_width
	var h := int(round(float(good[0].get_height()) * w / good[0].get_width()))
	var cols := mini(3, good.size())
	var rows := ceili(good.size() / 3.0)
	var sheet := Image.create(w * cols, h * rows, false, Image.FORMAT_RGB8)
	for i in good.size():
		var cell := good[i].duplicate() as Image
		cell.convert(Image.FORMAT_RGB8)
		cell.resize(w, h, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(cell, Rect2i(0, 0, w, h), Vector2i((i % 3) * w, (i / 3) * h))
	return sheet


static func renderer_tag() -> String:
	return "forward" if GraphicsSettings.is_forward_plus() else "compat"


## What the pictures were taken on: renderer, GPU, look and quality,
## resolution, and the frame rate at the time.
static func device_note(game: GolfRound) -> String:
	var s := game.graphics
	var size := game.get_viewport().get_visible_rect().size
	return "LidarLinks look check\nbuild %s\nos %s\nrenderer %s, gpu %s (%s)\nlook %s, quality %d, scale %.2f\nscreen %dx%d, fps %d\nhole %d\n" % [
		BuildInfo.label(), OS.get_name(), renderer_tag(),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor(),
		GraphicsSettings.LOOK_NAMES[s.look], s.quality, s.render_scale, int(size.x), int(size.y),
		Engine.get_frames_per_second(), game.hole_index + 1]
