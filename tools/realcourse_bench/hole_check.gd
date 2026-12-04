extends SceneTree
# Dev tool: checks that a course's holes are plausible at real scale, for
# both real (built) and generated courses. Per hole: length per tee and par,
# green size, fairway width where drives land, fairway slope there, rise
# tee to green, greenside and fairway bunkers, water to carry from the
# forward tee, whether the flag can be seen from the back tee (par 3s) and
# the landing area from the back tee (4s and 5s), how close the next hole's
# line comes to the landing area and the walk from green to next tee.
#   godot --headless --path game -s $PWD/tools/realcourse_bench/hole_check.gd -- course.olc
# Prints one line a hole and a FLAGS summary. Dev tool only.

const EYE := 1.6

var _t: CourseTerrain
var _c: DesignedCourse


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	AssetProviders.ensure_defaults()
	for a in args:
		check(a)
	quit()


func check(path: String) -> void:
	_c = DesignedCourse.load_file(path)
	var data := _c.to_course_data()
	_t = data.holes[0].terrain
	var flags := PackedStringArray()
	var lines := PackedStringArray()
	var lines_of_play: Array[PackedVector2Array] = []
	for dh in _c.holes:
		lines_of_play.append(_line(dh))
	var gsum := 0.0
	var fw_n := 0
	var fw_sum := 0.0
	for i in _c.holes.size():
		var dh: DesignedHole = _c.holes[i]
		if dh.tees.is_empty():
			continue
		var f := PackedStringArray()
		var line := lines_of_play[i]
		var L := dh.length_m()
		var yards := PackedStringArray()
		for k in dh.tees.size():
			yards.append("%d" % roundi(_len_from(dh, k) * 1.0936))
		var y := L * 1.0936
		if (dh.par == 3 and (y < 90 or y > 260)) or (dh.par == 4 and (y < 240 or y > 520)) or (dh.par == 5 and (y < 440 or y > 680)):
			f.append("par %d at %d yd" % [dh.par, roundi(y)])
		# Green.
		var green := _shape_at(dh.pin, Surface.Type.GREEN)
		var garea := green.area() if green else 0.0
		gsum += garea
		if green == null:
			f.append("no green shape at the pin")
		elif garea < 250.0 or garea > 1200.0:
			f.append("green %d m2" % roundi(garea))
		# Pin height and rise.
		var tee3 := Vector3(dh.tees[0].x, _t.height_at(dh.tees[0].x, dh.tees[0].y), dh.tees[0].y)
		var pin3 := Vector3(dh.pin.x, _t.height_at(dh.pin.x, dh.pin.y), dh.pin.y)
		var rise := pin3.y - tee3.y
		if absf(rise) > 0.12 * L and absf(rise) > 15.0:
			f.append("rise %.0f m over %.0f m" % [rise, L])
		# Landing area: 230 m from the back tee along the line (par 4/5).
		var fw_w := -1.0
		var land_slope := 0.0
		var land := Vector2.ZERO
		if dh.par >= 4:
			var dist := minf(235.0, L - 120.0)
			land = _along(line, dist)
			var dir := (_along(line, dist + 5.0) - _along(line, dist - 5.0)).normalized()
			var side := Vector2(-dir.y, dir.x)
			fw_w = _run_width(land, side, Surface.Type.FAIRWAY)
			if fw_w < 0.5:
				# Some fairways start after a carry: look 20 m either way.
				for dd in [-20.0, 20.0, -40.0]:
					var q := _along(line, dist + dd)
					fw_w = maxf(fw_w, _run_width(q, side, Surface.Type.FAIRWAY))
			if fw_w > 0.0:
				fw_n += 1
				fw_sum += fw_w
			if fw_w < 0.5:
				f.append("no fairway where drives land")
			elif fw_w < 18.0 or fw_w > 75.0:
				f.append("fairway %.0f m wide where drives land" % fw_w)
			var sx := (_t.height_at(land.x + 5, land.y) - _t.height_at(land.x - 5, land.y)) / 10.0
			var sz := (_t.height_at(land.x, land.y + 5) - _t.height_at(land.x, land.y - 5)) / 10.0
			land_slope = Vector2(sx, sz).length()
			if land_slope > 0.15:
				f.append("landing slope %.0f%%" % (land_slope * 100))
		# Bunkers.
		var gs := 0
		var fs := 0
		var water_near_line := false
		for s in _c.shapes:
			if not s.is_valid():
				continue
			if s.surface == Surface.Type.SAND and s.cover == "":
				var cen := s.bounds().get_center()
				if cen.distance_to(dh.pin) < 40.0:
					gs += 1
				elif _dist_to_line(line, cen) < 35.0:
					fs += 1
			elif s.surface == Surface.Type.WATER:
				if _dist_to_line(line, s.bounds().get_center()) < 60.0:
					water_near_line = true
		# Water carry from the forward tee.
		var carry := _water_carry(dh)
		if carry > 120.0:
			f.append("forward tee carries %.0f m of water" % carry)
		# Sight lines.
		if dh.par == 3:
			if not _sees(tee3 + Vector3(0, EYE, 0), pin3 + Vector3(0, 1.0, 0)):
				f.append("green hidden from the tee")
		elif land != Vector2.ZERO:
			var l3 := Vector3(land.x, _t.height_at(land.x, land.y), land.y)
			if not _sees(tee3 + Vector3(0, EYE, 0), l3 + Vector3(0, 1.0, 0)):
				f.append("landing area blind")
		# Next hole's line near the landing area / green.
		var near_other := INF
		var probe := land if land != Vector2.ZERO else dh.pin
		for j in lines_of_play.size():
			if j == i:
				continue
			near_other = minf(near_other, _dist_to_line(lines_of_play[j], probe))
		if near_other < 30.0:
			f.append("hole %d's line %.0f m from the landing area" % [_nearest_line(lines_of_play, i, probe) + 1, near_other])
		# Walk to the next tee.
		var walk := 0.0
		if i + 1 < _c.holes.size() and not _c.holes[i + 1].tees.is_empty():
			walk = dh.pin.distance_to(_c.holes[i + 1].tees[0])
			if walk > 350.0:
				f.append("walk %.0f m to the next tee" % walk)
		lines.append("  %2d par %d %s yd green %4d m2 fw %4.0f m slope %2.0f%% rise %+4.0f m sand %d+%d%s walk %3.0f m: %s" % [
			i + 1, dh.par, "/".join(yards), roundi(garea), fw_w, land_slope * 100, rise, gs, fs,
			" water" if water_near_line else "", walk, "ok" if f.is_empty() else ", ".join(f)])
		for s in f:
			flags.append("%d: %s" % [i + 1, s])
	var par := 0
	var total := 0.0
	for dh in _c.holes:
		par += dh.par
		total += dh.length_m()
	print("COURSE %s: %d holes, par %d, %d yd, mean green %d m2, mean fairway %.0f m" % [_c.course_name, _c.holes.size(), par, roundi(total * 1.0936), roundi(gsum / maxf(1, _c.holes.size())), fw_sum / maxf(1, fw_n)])
	for l in lines:
		print(l)
	print("FLAGS %s: %d %s" % [_c.course_name, flags.size(), "; ".join(flags)])


func _line(dh: DesignedHole) -> PackedVector2Array:
	var p := PackedVector2Array()
	if dh.tees.is_empty():
		return p
	p.append(dh.tees[0])
	p.append_array(dh.route)
	p.append(dh.pin)
	return p


func _len_from(dh: DesignedHole, k: int) -> float:
	var total := 0.0
	var prev := dh.tees[k]
	for p in dh.route:
		total += prev.distance_to(p)
		prev = p
	return total + prev.distance_to(dh.pin)


func _along(line: PackedVector2Array, d: float) -> Vector2:
	d = maxf(d, 0.0)
	for k in line.size() - 1:
		var seg := line[k].distance_to(line[k + 1])
		if d <= seg:
			return line[k].lerp(line[k + 1], d / maxf(seg, 0.001))
		d -= seg
	return line[-1]


func _dist_to_line(line: PackedVector2Array, p: Vector2) -> float:
	var best := INF
	for k in line.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[k], line[k + 1])))
	return best


func _nearest_line(lines: Array[PackedVector2Array], i: int, p: Vector2) -> int:
	var best := INF
	var bj := -1
	for j in lines.size():
		if j != i and _dist_to_line(lines[j], p) < best:
			best = _dist_to_line(lines[j], p)
			bj = j
	return bj


func _shape_at(p: Vector2, surface: int) -> CourseShape:
	for s in _c.shapes:
		if s.surface == surface and s.is_valid() and s.contains(p):
			return s
	return null


## Width of the run of `surface` through `p` across `side`, in metres.
func _run_width(p: Vector2, side: Vector2, surface: int) -> float:
	if _t.surface_at(p.x, p.y) != surface:
		# Nearest run within 25 m of the line.
		for o in range(2, 26, 2):
			for sgn in [-1.0, 1.0]:
				var q: Vector2 = p + side * o * sgn
				if _t.surface_at(q.x, q.y) == surface:
					p = q
					break
			if _t.surface_at(p.x, p.y) == surface:
				break
		if _t.surface_at(p.x, p.y) != surface:
			return 0.0
	var w := 0.0
	for sgn in [-1.0, 1.0]:
		var d := 0.0
		while d < 90.0:
			var q: Vector2 = p + side * (d + 1.0) * sgn
			if _t.surface_at(q.x, q.y) != surface:
				break
			d += 1.0
		w += d
	return w


## The far edge of water the forward tee has to carry: a run of water
## along the line that starts within 100 m of the tee (later water can be
## laid up short of).
func _water_carry(dh: DesignedHole) -> float:
	var line := PackedVector2Array([dh.tees[-1]])
	line.append_array(dh.route)
	line.append(dh.pin)
	var total := 0.0
	for k in line.size() - 1:
		total += line[k].distance_to(line[k + 1])
	var d := 0.0
	var in_water := false
	while d < total:
		var q := _along(line, d)
		var wet := _t.surface_at(q.x, q.y) == Surface.Type.WATER
		if wet and not in_water:
			if d > 100.0:
				return 0.0
			in_water = true
		elif not wet and in_water:
			return d
		d += 2.0
	return total if in_water else 0.0


func _sees(a: Vector3, b: Vector3) -> bool:
	var n := ceili(a.distance_to(b) / 3.0)
	for k in range(2, n - 1):
		var p := a.lerp(b, float(k) / n)
		if _t.height_at(p.x, p.z) > p.y + 0.1:
			return false
	return true
