extends SceneTree
# Dev tool: a top-down map of a course or of chosen holes: surfaces in
# colour over a hillshade, each hole's line, tees and pin, 1 m contours
# as faint lines. For checking holes by eye.
#   godot --headless --path game -s $PWD/tools/realcourse_bench/hole_map.gd -- course.olc out.png [hole ...]
# With holes given, the map frames those holes; otherwise the whole course.

const COLOURS := {
	Surface.Type.FAIRWAY: Color(0.36, 0.62, 0.25),
	Surface.Type.GREEN: Color(0.45, 0.80, 0.35),
	Surface.Type.FRINGE: Color(0.40, 0.72, 0.30),
	Surface.Type.TEE: Color(0.42, 0.75, 0.32),
	Surface.Type.ROUGH: Color(0.25, 0.45, 0.18),
	Surface.Type.DEEP_ROUGH: Color(0.62, 0.58, 0.32),
	Surface.Type.SAND: Color(0.93, 0.86, 0.62),
	Surface.Type.WATER: Color(0.20, 0.38, 0.70),
}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	AssetProviders.ensure_defaults()
	var c := DesignedCourse.load_file(a[0])
	var data := c.to_course_data()
	var t: CourseTerrain = data.holes[0].terrain
	var holes: Array[int] = []
	for k in range(2, a.size()):
		holes.append(int(a[k]) - 1)
	var box := Rect2()
	if holes.is_empty():
		box = c.area
	else:
		var first := true
		for i in holes:
			var dh: DesignedHole = c.holes[i]
			for p in dh.tees + dh.route + PackedVector2Array([dh.pin]):
				if first:
					box = Rect2(p, Vector2.ZERO)
					first = false
				box = box.expand(p)
		box = box.grow(70.0)
	var mpp := maxf(box.size.x, box.size.y) / 1000.0
	mpp = maxf(mpp, 0.5)
	var w := ceili(box.size.x / mpp)
	var h := ceili(box.size.y / mpp)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	# Tree crowns as discs (about 3.5 m across a unit of scale).
	var crowns := {}
	for o in c.objects:
		if not str(o.id).begins_with("tree") and not str(o.id).begins_with("bush"):
			continue
		var q := Vector2i(((Vector2(o.position.x, o.position.z) - box.position) / mpp).floor())
		var r := maxi(0, roundi(3.5 * o.scale / mpp))
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if dx * dx + dy * dy <= r * r:
					crowns[q + Vector2i(dx, dy)] = true
	var sun := Vector3(-1, 1.4, -1).normalized()
	for j in h:
		for i in w:
			var p := box.position + (Vector2(i, j) + Vector2(0.5, 0.5)) * mpp
			var s := t.surface_at(p.x, p.y)
			var col: Color = COLOURS.get(s, Color(0.3, 0.3, 0.3))
			var hx := t.height_at(p.x + 1, p.y) - t.height_at(p.x - 1, p.y)
			var hz := t.height_at(p.x, p.y + 1) - t.height_at(p.x, p.y - 1)
			var n := Vector3(-hx, 2.0, -hz).normalized()
			var shade := clampf(0.55 + 0.6 * (n.dot(sun) - 0.7), 0.35, 1.25)
			col = col * shade
			var hh := t.height_at(p.x, p.y)
			if fposmod(hh, 2.0) < mpp * 0.12 * maxf(1.0, Vector2(hx, hz).length() * 2.0):
				col = col.darkened(0.25)
			if crowns.has(Vector2i(i, j)):
				col = Color(0.08, 0.25, 0.08)
			img.set_pixel(i, j, Color(col.r, col.g, col.b))
	for i in range(c.holes.size()):
		if not holes.is_empty() and not holes.has(i):
			continue
		var dh: DesignedHole = c.holes[i]
		if dh.tees.is_empty():
			continue
		var line := PackedVector2Array([dh.tees[0]]) + dh.route + PackedVector2Array([dh.pin])
		for k in line.size() - 1:
			_seg(img, (line[k] - box.position) / mpp, (line[k + 1] - box.position) / mpp, Color(1, 1, 1))
		for tt in dh.tees:
			_dot(img, (tt - box.position) / mpp, 3, Color(0.1, 0.1, 0.9))
		_dot(img, (dh.pin - box.position) / mpp, 4, Color(0.9, 0.1, 0.1))
	img.save_png(a[1])
	if c.source.has("lat"):
		# Geo corners of the corner pixels' centres, for photo_compare.py.
		var frame := GeoFrame.new(float(c.source.get("lat", 0.0)), float(c.source.get("lon", 0.0)))
		var corners := {}
		for k: String in ["00", "10", "01", "11"]:
			var p := box.position + Vector2((w - 1) * int(k[0]) + 0.5, (h - 1) * int(k[1]) + 0.5) * mpp
			corners[k] = [frame.lat_of(p), frame.lon_of(p)]
		var f := FileAccess.open(a[1] + ".json", FileAccess.WRITE)
		f.store_string(JSON.stringify({"w": w, "h": h, "corners": corners}))
		f.close()
	print("map %s %dx%d %.2f m/px" % [a[1], w, h, mpp])
	quit()


func _seg(img: Image, a: Vector2, b: Vector2, col: Color) -> void:
	var n := ceili(a.distance_to(b))
	for k in n + 1:
		var p := a.lerp(b, float(k) / maxf(n, 1))
		if k % 6 < 4:
			_dot(img, p, 0, col)


func _dot(img: Image, p: Vector2, r: int, col: Color) -> void:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var q := Vector2i(p) + Vector2i(dx, dy)
			if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
				img.set_pixelv(q, col)
