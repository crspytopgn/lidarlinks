class_name DesignedTerrain
extends CourseTerrain
## The ground of a DesignedCourse, for the round and the designer. Heights
## are the sculpted grid, shaped by the painted areas: bunkers are dug in,
## ponds are sunk below their water line and tee boxes become raised, level
## pads with mown banks, drawn and played at fine detail (TeePads).
## Surfaces come from a raster of the shapes at RES metres, painted in layer
## order (rough, then fairways, fringes, tees, greens, sand and water on top);
## greens get a fringe ring. Outside the course area is out of bounds.
##
## The designer edits the course in place and calls update_heights() or
## update_surfaces() with the area it changed; meshes are cached per chunk and
## rebuilt only where something changed.

const RES := 0.5  ## metres per surface raster cell
const CHUNK := 32  ## height cells per mesh chunk side
const FRINGE_WIDTH := 1.8
## The first cut: rough within this many metres of a fairway is mown a
## little longer than the fairway (about one mower's width, as on real
## courses). It plays as rough; only the look and the 3D grass differ.
const FIRST_CUT_WIDTH := 1.8
## Raster code of the first cut, after the Surface.Type codes.
const FIRST_CUT_CODE := 9
const FIRST_CUT_COLOR := Color(0.25, 0.43, 0.16)
## The collar: the ring of fringe right round each green, one mower's
## width, cut a little longer and denser than the green and mown round it
## rather than in stripes, so it frames the green as a deeper band (as in
## photos of real greens, where the green reads about a tenth lighter than
## its collar). Wider fringe beyond it is the approach, mown like fairway.
## It plays as fringe; only the look differs.
const COLLAR_WIDTH := 1.2
const COLLAR_CODE := 10
const COLLAR_COLOR := Color(0.255, 0.465, 0.165)
## The edges of greens, bunkers and tees are drawn from the exact distance
## to their outlines, baked at GREEN_EDGE_RES metres into the rows below
## the surface codes in the splat texture (GREEN_EDGE_RANGE metres each
## side, 0..255, 128 on the line), one block per surface side by side in
## EDGE_BLOCKS order: the 0.5 m codes alone draw them as a row of
## scallops, and real ones are cut in one clean line.
const GREEN_EDGE_RES := 1.0
const GREEN_EDGE_RANGE := 3.5
## Greens and tees share a block (they are never within a few metres of
## each other, and the shader tells them apart by the surface codes round
## the line), so the splat stays as small as it was with greens alone: two
## blocks of 1 m texels fit under the 0.5 m codes. Bunkers, which hug
## greens and tees, get their own.
## Fairways and fringes (the mown ground) get the third, so their line
## against the rough is one smooth curve too: from the 0.5 m codes it came
## out in half-metre stair steps wherever it ran at a shallow angle to the
## raster (West Essex, 2026-11-23).
static var EDGE_BLOCKS := [[Surface.Type.GREEN, Surface.Type.TEE], [Surface.Type.SAND], [Surface.Type.FAIRWAY, Surface.Type.FRINGE]]
## The first two share a size and texel in the splat texture; the
## fairways' goes wherever there is room (_place_fairway_block).
const SHARED_BLOCKS := 2
## Bunkers are built as real ones are, not as even dishes: a flat floor,
## a low, gently ramped side where the player walks in and the ball runs
## in, and on the side facing the hole's target a steep face of flashed sand
## up to a raised turf lip, so from the tee or fairway the bunker shows as
## a bright wall of sand under a shadowed grass edge (as on broadcast
## courses), and from behind as a dark hollow.
const BUNKER_DEPTH := 0.7  ## floor below the ground round it
const BUNKER_LIP := 2.5  ## metres inside the outline the low side reaches the floor
const BUNKER_LIP_OUT := 1.5  ## metres outside it where the low side's bank starts down
const BUNKER_FACE := 1.6  ## metres inside the outline the face reaches the floor
const BUNKER_FACE_LIFT := 0.4  ## how far the face's turf lip is built up above the ground
const BUNKER_FACE_OUT := 4.5  ## metres outside it over which the built-up lip falls back to the ground
const WATER_DROP := 0.3  ## water line below the lowest point of the bank
const WATER_BANK := 5.0  ## metres outside a pond over which the bank runs down to it
## Water surfaces: grid spacing inside a pond, and how far out from the
## bank the shallows reach (see water_surface_mesh()).
const SHORE_STEP := 4.0
const SHORE_REACH := 10.0
const APRON := 700.0  ## ground drawn beyond the course edge
## Paint order: later layers cover earlier ones.
static var LAYERS := [
	Surface.Type.DEEP_ROUGH, Surface.Type.OUT_OF_BOUNDS, Surface.Type.ROUGH, Surface.Type.FAIRWAY,
	Surface.Type.FRINGE, Surface.Type.TEE, Surface.Type.GREEN, Surface.Type.SAND, Surface.Type.WATER,
]
static var COLORS := [
	Color(0.29, 0.48, 0.19),  # tee (olive, as real turf reads in sun)
	Color(0.29, 0.47, 0.18),  # fairway
	Color(0.28, 0.47, 0.18),  # fringe (the approach; the collar is COLLAR_COLOR)
	Color(0.32, 0.55, 0.23),  # green
	Color(0.22, 0.38, 0.14),  # rough
	Color(0.19, 0.31, 0.12),  # deep rough
	Color(0.74, 0.72, 0.65),  # sand
	Color(0.12, 0.25, 0.35),  # water
	Color(0.13, 0.27, 0.10),  # out of bounds
]

## How far each surface's colour moves toward the aerial photo's (real
## courses with a photo): a little on the mown grass, so it keeps its game
## colours and stripes, more on the rough and beyond, so worn patches,
## fields, tracks and dry grass look as they really do. Same order as COLORS.
static var PHOTO_TINT := [0.15, 0.2, 0.2, 0.1, 0.55, 0.65, 0.5, 0.0, 0.75]
## Mowing stripes: how strong per surface, and how wide (the cut of the
## mower that mows it: fairway units about 3 m, triplex tee mowers 1.5 m,
## walk-behind greens mowers 0.55 m).
static var MOWN := {Surface.Type.FAIRWAY: 1.0, Surface.Type.FRINGE: 0.7, Surface.Type.TEE: 0.6, Surface.Type.GREEN: 0.35}
static var STRIPE_METRES := {Surface.Type.FAIRWAY: 3.0, Surface.Type.FRINGE: 3.0, Surface.Type.TEE: 1.5, Surface.Type.GREEN: 0.55}
const PHOTO_BLUR := 6.0  ## metres; crowns, cars and flags blur out
## Largest splat map side in texels (older phones and browsers top out at
## 4096); a bigger course gets a coarser one.
const SPLAT_MAX := 4096
## Hazard stakes (for the look only; the ball passes them, as stakes are
## movable): yellow round each pond a little outside its edge, white along
## out-of-bounds areas, a metre tall.
const STAKE_WATER_SPACING := 9.0
const STAKE_OB_SPACING := 18.0
const STAKE_WATER_OFFSET := 0.8
const STAKE_HEIGHT := 1.0
const STAKE_YELLOW := Color(0.86, 0.68, 0.08)
const STAKE_WHITE := Color(0.9, 0.9, 0.88)

var course: DesignedCourse

var _h := PackedFloat32Array()  ## heights after the shapes, on the course grid
var _g := PackedFloat32Array()  ## the same before the tee pads
## The highest height in each HEIGHT_TILE square of grid cells (a tee pad's
## own triangles included), for max_height_in(). Kept up to date by _derive().
var _tile_max := PackedFloat32Array()
var _tiles_w := 0
var _pads := TeePads.new()
var _img: Image  ## surface raster (R8 holds the Surface.Type)
## The raster as the shader gets it: the codes of _surf with the ground's
## finish (Finish) in the high four bits, looks only. The shader shows a
## finish only where the surface allows (beach sand only on sand, the rest
## only on unmown ground). Empty when no cell has one.
var _fin := PackedByteArray()
var _surf := PackedByteArray()
## The sea's height (Landscape.sea_level), or NAN on a course with no sea.
var _sea := NAN
var _sw := 0
var _sh := 0
var _vc := PackedColorArray()  ## surface colour per grid vertex
var _vw := PackedVector2Array()  ## rough and sand weights per grid vertex
var _vp := PackedFloat32Array()  ## surface colour per grid vertex before tint and stripes (RGB)
var _material: ShaderMaterial
var _splat: ImageTexture
var _edge_img: Image  ## edge distances (R8), GREEN_EDGE_RES per texel, a block per EDGE_BLOCKS
var _edge_w := 0  ## texels across one block of _edge_img
var _water_levels := {}  ## CourseShape -> water line
var _meshes := {}  ## Vector2i chunk -> ArrayMesh
var _tint := PackedByteArray()  ## softened photo colour per grid vertex (RGB8); empty without a photo
## Mowing stripes run along each hole: per hole, the unit vector across it
## (tee to pin), and on a coarse grid which hole each spot belongs to.
var _across: Array[Vector2] = []
var _pins := PackedVector2Array()  ## each striped hole's pin, in _across order
var _hole_tees: Array[PackedVector2Array] = []  ## and its tees
## Fairway this close to a pin is that hole's approach, striped with it.
const APPROACH_REACH := 45.0
var _owner := PackedByteArray()
var _path_surface: LinksGround.Params
var _path_bounds: Array[Rect2] = []
var _all_paths := Rect2()
var _owner_cols := 0


func _init(p_course: DesignedCourse) -> void:
	course = p_course
	rebuild()


## Everything from scratch: after loading, or a change to the course area.
func rebuild() -> void:
	_tree_rows = PackedFloat32Array()
	_sea = Landscape.sea_level(course) if not course.landscape.is_empty() else NAN
	_sw = int(ceil(course.area.size.x / RES))
	_sh = int(ceil(course.area.size.y / RES))
	_img = Image.create_empty(_sw, _sh, false, Image.FORMAT_R8)
	_fin = PackedByteArray()
	_edge_w = maxi(1, ceili(course.area.size.x / GREEN_EDGE_RES))
	_edge_img = Image.create_empty(_edge_w * DesignedTerrain.EDGE_BLOCKS.size(), maxi(1, ceili(course.area.size.y / GREEN_EDGE_RES)), false, Image.FORMAT_R8)
	_h = course.heights.duplicate()
	_g = _h.duplicate()
	_vc = PackedColorArray()
	_vc.resize(course.cols * course.rows)
	_vw = PackedVector2Array()
	_vw.resize(course.cols * course.rows)
	_vp = PackedFloat32Array()
	_vp.resize(course.cols * course.rows * 3)
	_meshes.clear()
	_make_tint()
	_make_owners()
	var all := Rect2i(0, 0, course.cols, course.rows)
	_raster(Rect2i(0, 0, _sw, _sh))
	_derive(all)
	_vertex_surfaces(all)
	_update_splat()
	update_objects()


## After sculpting: `cells` is the rect of height samples that changed.
func update_heights(cells: Rect2i) -> void:
	_tree_rows = PackedFloat32Array()
	var r := cells.grow(int(ceil(TeePads.REACH / DesignedCourse.CELL)) + 1).intersection(Rect2i(0, 0, course.cols, course.rows))
	# A pond's water line follows its bank, and a tee pad its mean height,
	# so a change near either redoes the whole shape.
	for s in course.shapes:
		if s.surface in [Surface.Type.WATER, Surface.Type.TEE] and _cells_of(s.bounds().grow(WATER_BANK)).intersects(r):
			r = r.merge(_cells_of(s.bounds().grow(WATER_BANK + DesignedCourse.CELL)))
	r = r.intersection(Rect2i(0, 0, course.cols, course.rows))
	_derive(r)
	_invalidate(r)


## After adding, moving or removing shapes: `area` (x, z) covers where the
## surfaces may have changed (the old and new outlines).
func update_surfaces(area: Rect2) -> void:
	var grown := area.grow(FRINGE_WIDTH + TeePads.REACH + DesignedCourse.CELL * 2.0)
	var o := course.area.position
	var px := Rect2i(Vector2i(floori((grown.position.x - o.x) / RES), floori((grown.position.y - o.y) / RES)),
		Vector2i(ceili(grown.size.x / RES) + 1, ceili(grown.size.y / RES) + 1)).intersection(Rect2i(0, 0, _sw, _sh))
	_raster(px)
	var cells := _cells_of(grown)
	for s in course.shapes:
		if s.surface in [Surface.Type.WATER, Surface.Type.TEE, Surface.Type.SAND] and _cells_of(s.bounds()).intersects(cells):
			cells = cells.merge(_cells_of(s.bounds().grow(WATER_BANK + DesignedCourse.CELL)))
	cells = cells.intersection(Rect2i(0, 0, course.cols, course.rows))
	_derive(cells)
	_vertex_surfaces(cells)
	_update_splat()
	_invalidate(cells)


## Each path's bounds, and all of them together, for links_surface_at():
## worked out once rather than on every step of a rolling ball.
func _cache_path_bounds() -> void:
	_path_bounds.clear()
	_all_paths = Rect2()
	var first := true
	for path in course.paths:
		var r := path.bounds()
		_path_bounds.append(r)
		if not path.bridge:
			_all_paths = r if first else _all_paths.merge(r)
			first = false


## After placing or removing trees and other objects (and paths).
func update_objects() -> void:
	_tree_rows = PackedFloat32Array()
	_cache_path_bounds()
	obstacles = ObstacleField.new()
	for o in course.objects:
		DesignerObjects.add_obstacles(obstacles, o, height_at(o.position.x, o.position.z), course.object_info)
	for p in course.paths:
		if p.bridge and p.is_valid():
			_add_bridge_obstacles(p)
	for b in course.buildings:
		CourseBuildings.add_obstacles(obstacles, b, self)
	obstacles.finalize()
	# Pine straw follows the crowns, so it is painted once they are known.
	if _sw > 0:
		_paint_finishes()
		_update_splat()


func height_at(x: float, z: float) -> float:
	var a := course.area
	var u := clampf((x - a.position.x) / DesignedCourse.CELL, 0.0, course.cols - 1.001)
	var v := clampf((z - a.position.y) / DesignedCourse.CELL, 0.0, course.rows - 1.001)
	var i := int(u)
	var j := int(v)
	var fu := u - i
	var fv := v - j
	var pad := _pads.pad_at_cell(course.cols, i, j)
	if pad != null:
		# On a tee pad the ball plays the pad's own triangles, as drawn.
		var y := pad.height_at(Vector2(x, z))
		if not is_nan(y):
			return y
	var k := j * course.cols + i
	return lerpf(lerpf(_h[k], _h[k + 1], fu), lerpf(_h[k + course.cols], _h[k + course.cols + 1], fu), fv)


## Grid cells to a side of a max_height_in() tile.
const HEIGHT_TILE := 8
## A max_height_in() rect over at most this many grid cells is bounded by
## the cells themselves rather than their tiles.
const FINE_CELLS := 16
## Each tee pad's highest point (and a hair), for max_height_in().
var _pad_top := PackedFloat32Array()


func max_height_in(x0: float, z0: float, x1: float, z1: float) -> float:
	if _tiles_w == 0:
		return INF
	var a := course.area
	var e := 0.001
	var top := course.cols - 1.001
	var side := course.rows - 1.001
	var ci0 := int(clampf((x0 - e - a.position.x) / DesignedCourse.CELL, 0.0, top))
	var ci1 := int(clampf((x1 + e - a.position.x) / DesignedCourse.CELL, 0.0, top))
	var cj0 := int(clampf((z0 - e - a.position.y) / DesignedCourse.CELL, 0.0, side))
	var cj1 := int(clampf((z1 + e - a.position.y) / DesignedCourse.CELL, 0.0, side))
	var m := -INF
	if (ci1 - ci0 + 1) * (cj1 - cj0 + 1) <= FINE_CELLS:
		# A small rect (a flight step near the ground): the corners of the
		# cells it covers, which bound the blend between them, and the top of
		# any pad on them.
		var cols := course.cols
		for j in range(cj0, cj1 + 1):
			for i in range(ci0, ci1 + 1):
				var k := j * cols + i
				m = maxf(m, maxf(maxf(_h[k], _h[k + 1]), maxf(_h[k + cols], _h[k + cols + 1])))
				if not _pads.cell_pad.is_empty():
					var pad := _pads.cell_pad[j * (cols - 1) + i]
					if pad > 0:
						m = maxf(m, _pad_top[pad - 1] if pad <= _pad_top.size() else INF)
		return m
	var i0 := ci0 / HEIGHT_TILE
	var i1 := ci1 / HEIGHT_TILE
	var j0 := cj0 / HEIGHT_TILE
	var j1 := cj1 / HEIGHT_TILE
	for tj in range(j0, j1 + 1):
		for ti in range(i0, i1 + 1):
			m = maxf(m, _tile_max[tj * _tiles_w + ti])
	return m


## Exact for the grid's bilinear cells; over a tee pad, only above its top.
func clear_above(a: Vector3, b: Vector3, margin: float) -> bool:
	if _h.is_empty():
		return false
	var o := course.area.position
	var cols := course.cols
	var u0 := (a.x - o.x) / DesignedCourse.CELL
	var v0 := (a.z - o.y) / DesignedCourse.CELL
	var du := (b.x - a.x) / DesignedCourse.CELL
	var dv := (b.z - a.z) / DesignedCourse.CELL
	# Only well inside the grid, where height_at() clamps nothing.
	var top := cols - 1.01
	var side := course.rows - 1.01
	if minf(u0, u0 + du) < 0.01 or maxf(u0, u0 + du) > top or minf(v0, v0 + dv) < 0.01 or maxf(v0, v0 + dv) > side:
		return false
	# The pieces of the segment in each grid cell, where the ground is one
	# bilinear patch: the height along a piece is a quadratic in t.
	var cuts := PackedFloat64Array([0.0, 1.0])
	for n in range(floori(minf(u0, u0 + du)) + 1, floori(maxf(u0, u0 + du)) + 1):
		cuts.append((n - u0) / du)
	for n in range(floori(minf(v0, v0 + dv)) + 1, floori(maxf(v0, v0 + dv)) + 1):
		cuts.append((n - v0) / dv)
	cuts.sort()
	var dy := b.y - a.y
	for k in cuts.size() - 1:
		var ta := cuts[k]
		var tb := cuts[k + 1]
		if not (tb > ta):
			continue
		var tm := 0.5 * (ta + tb)
		var i := int(u0 + du * tm)
		var j := int(v0 + dv * tm)
		if not _pads.cell_pad.is_empty():
			var pad := _pads.cell_pad[j * (cols - 1) + i]
			if pad > 0:
				# A tee pad plays its own triangles: clear of its top, or unsure.
				if pad <= _pad_top.size() and minf(a.y + dy * ta, a.y + dy * tb) > _pad_top[pad - 1] + margin:
					continue
				return false
		var c := j * cols + i
		var h00 := _h[c]
		var h10 := _h[c + 1]
		var h01 := _h[c + cols]
		var h11 := _h[c + cols + 1]
		var fa := a.y + dy * ta - _bilinear(h00, h10, h01, h11, u0 + du * ta - i, v0 + dv * ta - j)
		var fb := a.y + dy * tb - _bilinear(h00, h10, h01, h11, u0 + du * tb - i, v0 + dv * tb - j)
		if fa <= margin or fb <= margin:
			return false
		# Clearance z(t) - h(t) has second derivative -2 q: with q < 0 it may
		# dip between the ends, lowest where its slope is zero.
		var q := (h00 - h10 - h01 + h11) * du * dv
		if q < 0.0:
			var w := tb - ta
			var slope_a := (fb - fa) / w + q * w  # clearance slope at ta
			var t_low := ta - slope_a / (-2.0 * q)
			if t_low > ta and t_low < tb:
				var fl := a.y + dy * t_low - _bilinear(h00, h10, h01, h11, u0 + du * t_low - i, v0 + dv * t_low - j)
				if fl <= margin:
					return false
	return true


static func _bilinear(h00: float, h10: float, h01: float, h11: float, fu: float, fv: float) -> float:
	return lerpf(lerpf(h00, h10, fu), lerpf(h01, h11, fu), fv)


## Recomputes the max_height_in() tiles that hold a grid point in `cells`.
func _update_height_tiles(cells: Rect2i) -> void:
	var cols := course.cols
	var rows := course.rows
	var tw := ceili((cols - 1) / float(HEIGHT_TILE))
	var th := ceili((rows - 1) / float(HEIGHT_TILE))
	var t0 := Vector2i(maxi(cells.position.x - 1, 0) / HEIGHT_TILE, maxi(cells.position.y - 1, 0) / HEIGHT_TILE)
	var t1 := Vector2i(mini(cells.end.x - 1, cols - 2) / HEIGHT_TILE, mini(cells.end.y - 1, rows - 2) / HEIGHT_TILE)
	if _tile_max.size() != tw * th or _tiles_w != tw:
		_tile_max.resize(tw * th)
		_tiles_w = tw
		t0 = Vector2i.ZERO
		t1 = Vector2i(tw - 1, th - 1)
	# A pad plays its own triangles: no higher than its highest corner (and a
	# hair more, for the triangle test's tolerance at the edges).
	var pad_top := PackedFloat32Array()
	if not _pads.cell_pad.is_empty():
		for pad in _pads.pads:
			var top := -INF
			for y in pad.heights:
				top = maxf(top, y)
			pad_top.append(top + 0.01)
	_pad_top = pad_top
	for tj in range(t0.y, t1.y + 1):
		for ti in range(t0.x, t1.x + 1):
			var ci0 := ti * HEIGHT_TILE
			var cj0 := tj * HEIGHT_TILE
			var ci1 := mini(ci0 + HEIGHT_TILE, cols - 1)
			var cj1 := mini(cj0 + HEIGHT_TILE, rows - 1)
			var m := -INF
			for j in range(cj0, cj1 + 1):
				var row := j * cols
				for i in range(ci0, ci1 + 1):
					m = maxf(m, _h[row + i])
			if not pad_top.is_empty():
				for j in range(cj0, cj1):
					for i in range(ci0, ci1):
						var k := _pads.cell_pad[j * (cols - 1) + i]
						if k > 0:
							m = maxf(m, pad_top[k - 1])
			_tile_max[tj * tw + ti] = m


func surface_at(x: float, z: float) -> int:
	var a := course.area
	if not a.has_point(Vector2(x, z)):
		return Surface.Type.OUT_OF_BOUNDS
	var c := mini(int((x - a.position.x) / RES), _sw - 1)
	var r := mini(int((z - a.position.y) / RES), _sh - 1)
	var s := _surf[r * _sw + c]
	# The sea (Landscape draws it over the land below sea level): a ball
	# there is in the water, not on the sea floor.
	if not is_nan(_sea) and height_at(x, z) < _sea:
		return Surface.Type.WATER
	return Surface.Type.ROUGH if s == FIRST_CUT_CODE else (Surface.Type.FRINGE if s == COLLAR_CODE else s)


func cover_at(x: float, z: float) -> String:
	return course.cover_at(Vector2(x, z))


func first_cut_at(x: float, z: float) -> bool:
	var a := course.area
	if not a.has_point(Vector2(x, z)):
		return false
	var c := mini(int((x - a.position.x) / RES), _sw - 1)
	var r := mini(int((z - a.position.y) / RES), _sh - 1)
	return _surf[r * _sw + c] == FIRST_CUT_CODE


## Cart paths give a free drop, as on the game's own courses.
func free_drop_at(x: float, z: float) -> bool:
	for p in course.paths:
		if not p.bridge and p.distance_to(Vector2(x, z)) <= p.width * 0.5:
			return true
	return false


## On a cart path or road the ball bounces and runs as on tarmac (the Links
## path class), not as on the fairway its raster code plays as otherwise.
func links_surface_at(x: float, z: float) -> LinksGround.Params:
	var p := Vector2(x, z)
	if _path_bounds.size() != course.paths.size():
		_cache_path_bounds()
	if not _all_paths.has_point(p):
		return null
	for k in course.paths.size():
		var path := course.paths[k]
		if not path.bridge and _path_bounds[k].has_point(p) and path.distance_to(p) <= path.width * 0.5:
			if _path_surface == null:
				_path_surface = LinksGround.surface_for_class(LinksGround.PATH)
			return _path_surface
	return null


## The colour the ground is drawn with at the nearest grid vertex.
func ground_color_at(x: float, z: float) -> Color:
	var c := course.cell_of(Vector2(x, z))
	return _vc[c.y * course.cols + c.x]


## The water line of a pond shape (its bank's lowest point, less a little).
func water_level(shape: CourseShape) -> float:
	return _water_levels.get(shape, 0.0)


func chunk_count() -> Vector2i:
	return Vector2i(ceili(float(course.cols - 1) / CHUNK), ceili(float(course.rows - 1) / CHUNK))


## False when the chunk's mesh is out of date (or was never built).
func chunk_built(c: Vector2i) -> bool:
	return _meshes.has(c)


func chunk_mesh(c: Vector2i) -> ArrayMesh:
	if not _meshes.has(c):
		_meshes[c] = _build_chunk(c)
	return _meshes[c]


## The ground, ponds and the land beyond the course edge.
func build_visual() -> Node3D:
	var root := Node3D.new()
	root.name = "Terrain"
	var n := chunk_count()
	for cj in n.y:
		for ci in n.x:
			var inst := MeshInstance3D.new()
			inst.mesh = chunk_mesh(Vector2i(ci, cj))
			inst.material_override = material()
			inst.set_meta("chunk", Vector2i(ci, cj))
			root.add_child(inst)
	if not _lod_queue.is_empty() or not steepness.is_empty():
		root.add_child(LodRefiner.new(self, root))
	if course.landscape.is_empty():
		root.add_child(build_apron())
	else:
		root.add_child(Landscape.build(self))
	root.add_child(build_paths())
	root.add_child(build_water())
	if TreeFactory.enabled() and hole_number > 0:
		_add_distant_trees(root)
	var rocks := RockFormations.build(self)
	if rocks != null:
		root.add_child(rocks)
	var plants := DesertPlants.build(self)
	if plants != null:
		root.add_child(plants)
	return root


## The colour of `surface` (a Surface.Type) on this course: its biome's
## (Biome.GROUND) or the parkland default.
func surface_color(surface: int) -> Color:
	return Biome.ground_color(course.biome, surface, DesignedTerrain.COLORS[surface])


## The terrain shader's texture weights for `surface` (bare ground keeps
## the rough's, and the shader's surface_bare puts the sand texture under
## its own colour).
func surface_weights(surface: int) -> Vector2:
	return Materials.terrain_weights(surface)


## Rebuilds only the distant trees of a visual built by build_visual(),
## for the hole now being played: the ground, paths, water, rocks and
## plants are the same every hole (and the chunk meshes are cached), so a
## hole change keeps that node and only the woods beyond this hole are
## re-sorted. The old batches are freed at once, not queued: the new hole
## must not draw both sets for a frame.
func refresh_distant_trees(root: Node3D) -> void:
	if not TreeFactory.enabled() or hole_number <= 0:
		return
	var old: Array[Node] = []
	for c in root.get_children():
		if c.name == "DistantTrees":
			old.append(c)
	for c in old:
		root.remove_child(c)
		c.free()
	_add_distant_trees(root)


## Which of the desert plants in `root` cast a real-time sun shadow for
## the hole on `hole_path`: the same rule as a placed tree (main.gd, and
## object_casts_sun_shadow), judged per 400 m area node by its nearest
## plant. A saguaro's shadow reaches about 20 m, a palm's a little more,
## so most of a desert course's plants stand too far off the line of play
## for their shadows ever to be seen from the tee or the flyover, and the
## shadow pass skips them: on the desert courses most of what it drew was
## plants (see docs/graphics.md). Re-run on every hole change (main.gd
## start_hole), as the terrain itself is kept between holes. Nodes
## without a shadow height keep casting, so a plant built before this
## keeps its shadow.
static func refresh_plant_shadows(root: Node3D, hole_path: PackedVector2Array, sun_tan: float, shadow_distance: float) -> void:
	if root == null or hole_path.is_empty():
		return
	for plants in root.find_children("DesertPlants", "Node3D", false, false):
		for node in (plants as Node).find_children("*", "MultiMeshInstance3D", false, false):
			var mmi := node as MultiMeshInstance3D
			if mmi == null or mmi.multimesh == null or not mmi.has_meta("shadow_height"):
				continue
			var height := float(mmi.get_meta("shadow_height"))
			var mm := mmi.multimesh
			var buf := mm.buffer
			var nearest := INF
			for k in mm.instance_count:
				var d := CourseObjects.distance_to_path(Vector2(buf[k * 12 + 3], buf[k * 12 + 11]), hole_path)
				nearest = minf(nearest, d)
			var cast := object_casts_sun_shadow(nearest, height, sun_tan, shadow_distance)
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The course's trees beyond the ones the round places for this hole
## (DesignedCourse.near_hole), as batched trees that are impostors far off,
## so the woods across the course are seen rather than bare ground. Visual
## only: every tree's obstacles are in `obstacles` already.
func _add_distant_trees(root: Node3D) -> void:
	var dh := course.played_hole(hole_number)
	if dh == null:
		return
	if _tree_rows.is_empty():
		_tree_rows = _course_tree_rows()
	var trees := PackedFloat32Array()
	var near := DesignedCourse.HOLE_REACH * DesignedCourse.HOLE_REACH
	var full := DesignedCourse.FULL_TREE_REACH * DesignedCourse.FULL_TREE_REACH
	for k in range(0, _tree_rows.size(), 5):
		var d := DesignedCourse.hole_distance_squared(dh, Vector2(_tree_rows[k], _tree_rows[k + 2]))
		if d <= near:
			continue
		var species := _tree_rows[k + 4]
		trees.append_array(PackedFloat32Array([_tree_rows[k], _tree_rows[k + 1], _tree_rows[k + 2], _tree_rows[k + 3], species if d <= full else species + TreeFactory.FAR_ONLY]))
	for batch: Dictionary in TreeFactory.batches(trees, DISTANT_TREE_CELL):
		# They stand at least HOLE_REACH from the tees and the line of play,
		# so their shadows seldom reach the ground the player looks at, and
		# drawing them again for the sun is most of what woods cost.
		var node := TreeFactory.batch_node(batch, false)
		node.name = "DistantTrees"
		# As in CourseObjects._add_trees: only one cell's full trees can
		# hide behind a hill (TerrainOcclusion).
		if batch.get("full", false) and not batch.get("near", false):
			node.set_meta("occlusion_reach", float(batch.get("reach", 0.0)))
		root.add_child(node)


## Side (metres) of the cells the distant trees are batched in. A cell's
## node is drawn whole while any of it is within the impostor distance, so
## smaller cells waste less on trees already showing as impostors.
const DISTANT_TREE_CELL := 80.0


## Every tree of the course as [x, ground height, z, height, species], the
## same for every hole, so a new hole only sorts them by distance (it was a
## 60 ms stall at each hole change on Kettle Hollow's 7,700 trees).
## Emptied when the ground or the objects change.
var _tree_rows := PackedFloat32Array()


func _course_tree_rows() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for o in course.objects:
		var species := -1
		match o.id:
			"tree_pine":
				species = TreeFactory.Species.PINE
			"tree_broadleaf":
				species = TreeFactory.Species.BROADLEAF
		if species < 0:
			continue
		var p := Vector2(o.position.x, o.position.z)
		var h := TreeFactory.natural_height(species, p.x, p.y) * o.scale
		out.append_array(PackedFloat32Array([p.x, height_at(p.x, p.y), p.y, h, species]))
	return out


## The ground's material: the shared terrain shader with this course's
## splat map, so surface edges are drawn at the raster's 0.5 m rather than
## blended across the 2 m height grid.
func material() -> ShaderMaterial:
	if _material == null:
		_material = Materials.terrain().duplicate() as ShaderMaterial
		var cols := PackedVector3Array()
		var wts := PackedVector2Array()
		var mown := PackedFloat32Array()
		var widths := PackedFloat32Array()
		var cut := PackedFloat32Array()
		var tint := PackedFloat32Array()
		for i in DesignedTerrain.COLORS.size():
			# Under the water line, the bank: darker rough rather than the
			# map's blue, which would ring each pond.
			var c: Color = surface_color(Surface.Type.ROUGH).darkened(0.35) if i == Surface.Type.WATER else surface_color(i)
			cols.append(Vector3(c.r, c.g, c.b))
			wts.append(surface_weights(i))
			mown.append(float(DesignedTerrain.MOWN.get(i, 0.0)))
			widths.append(float(DesignedTerrain.STRIPE_METRES.get(i, 0.0)))
			cut.append(Materials.terrain_cut(i))
			tint.append(DesignedTerrain.PHOTO_TINT[i])
		# The splat's tenth entry: the first cut; the eleventh the collar.
		cols.append(Vector3(FIRST_CUT_COLOR.r, FIRST_CUT_COLOR.g, FIRST_CUT_COLOR.b))
		wts.append(Materials.terrain_weights(Surface.Type.ROUGH))
		mown.append(0.0)
		widths.append(0.0)
		cut.append(0.0)
		cols.append(Vector3(COLLAR_COLOR.r, COLLAR_COLOR.g, COLLAR_COLOR.b))
		wts.append(Materials.terrain_weights(Surface.Type.FRINGE))
		mown.append(0.0)
		widths.append(0.0)
		cut.append(Materials.COLLAR_CUT)
		tint.append(DesignedTerrain.PHOTO_TINT[Surface.Type.ROUGH])
		tint.append(DesignedTerrain.PHOTO_TINT[Surface.Type.FRINGE])
		_material.set_shader_parameter("surface_tint", tint)
		_material.set_shader_parameter("surface_stripe_metres", widths)
		_material.set_shader_parameter("surface_colors", cols)
		_material.set_shader_parameter("surface_cut", cut)
		_material.set_shader_parameter("surface_weights", wts)
		_material.set_shader_parameter("surface_mown", mown)
		var bare := PackedFloat32Array()
		for i in DesignedTerrain.COLORS.size() + 2:
			bare.append(1.0 if i < DesignedTerrain.COLORS.size() and Biome.is_bare(course.biome, i) else 0.0)
		_material.set_shader_parameter("surface_bare", bare)
		var land := Biome.land(course.biome)
		_material.set_shader_parameter("rock_slopes", Biome.BARE.has(course.biome))
		_material.set_shader_parameter("bare_style", {Biome.DESERT: 1, Biome.TROPICAL: 2}.get(course.biome, 0))
		# Long grass's far clumps (long_grass.gdshaderinc) where the biome grows it.
		_material.set_shader_parameter("long_grass", clampf(Biome.wild_grass(course.biome), 0.0, 1.0))
		_material.set_shader_parameter("slope_rock", land.rock)
		_material.set_shader_parameter("slope_rock2", land.rock2)
		_material.set_shader_parameter("has_splat", true)
		_update_splat()
	return _material


func _update_splat() -> void:
	if _material == null or _img == null:
		return
	# The surface codes, and below them the edge distances, coarser
	# where the codes leave too few rows (the codes keep their detail).
	var codes := _img
	if _fin.size() == _sw * _sh:
		# With the finish (Finish) in the high four bits, for the shader
		# only: everything else reads the plain codes in _surf.
		codes = Image.create_from_data(_sw, _sh, false, Image.FORMAT_R8, _fin)
	if _sw > SPLAT_MAX or _sh > SPLAT_MAX:
		var k := float(SPLAT_MAX) / maxi(_sw, _sh)
		codes = codes.duplicate() as Image if codes == _img else codes
		codes.resize(maxi(1, floori(_sw * k)), maxi(1, floori(_sh * k)), Image.INTERPOLATE_NEAREST)
	var edges := _edge_img.get_region(Rect2i(0, 0, _edge_w * SHARED_BLOCKS, _edge_img.get_height()))
	var blocks := SHARED_BLOCKS
	# The edge blocks go where the texture has most room for them: below
	# the codes side by side, or to their right, stacked or side by side.
	# Ember Coast's codes fill 3,836 of the 4,096 rows: below them the
	# blocks were cut to 7.4 m texels, and every green and bunker edge
	# came out in straight steps; stacked beside them they keep 1 m.
	var cs := codes.get_size()
	var ew := float(_edge_w)
	var eh := float(edges.get_height())
	var m := float(SPLAT_MAX)
	var layouts := [
		[minf((m - cs.y) / eh, m / (ew * blocks)), false, false],  # below, side by side
		[minf((m - cs.x) / ew, m / (eh * blocks)), true, true],  # beside, stacked
		[minf((m - cs.x) / (ew * blocks), m / eh), true, false],  # beside, side by side
		[minf((m - cs.y) / (eh * blocks), m / ew), false, true],  # below, stacked
	]
	var best: Array = layouts[0]
	for l: Array in layouts:
		if float(best[0]) < 1.0 and float(l[0]) > float(best[0]):
			best = l
	var e := minf(float(best[0]), 1.0)
	var beside: bool = best[1]
	var stacked: bool = best[2]
	var img := codes
	if e * minf(ew, eh) < 64.0:
		_material.set_shader_parameter("splat_codes", Vector2i.ZERO)
		_material.set_shader_parameter("fairway_edge", false)
	else:
		var block := Vector2i(_edge_w, edges.get_height())
		if e < 1.0:
			block = Vector2i(maxi(1, floori(_edge_w * e)), maxi(1, floori(edges.get_height() * e)))
			edges.resize(block.x * blocks, block.y, Image.INTERPOLATE_BILINEAR)
		var origin := Vector2i(cs.x, 0) if beside else Vector2i(0, cs.y)
		var step := Vector2i(0, block.y) if stacked else Vector2i(block.x, 0)
		var end := origin + step * (blocks - 1) + block
		var fw := _place_fairway_block(cs, Rect2i(origin, end - origin))
		var fw_at: Vector2i = fw[0]
		var fw_size: Vector2i = fw[1]
		var used := Vector2i(maxi(cs.x, end.x), maxi(cs.y, end.y))
		if fw_size.x > 0:
			used = Vector2i(maxi(used.x, fw_at.x + fw_size.x), maxi(used.y, fw_at.y + fw_size.y))
		img = Image.create_empty(used.x, used.y, false, Image.FORMAT_R8)
		img.blit_rect(codes, Rect2i(Vector2i.ZERO, cs), Vector2i.ZERO)
		for k in blocks:
			img.blit_rect(edges, Rect2i(Vector2i(block.x * k, 0), block), origin + step * k)
		if fw_size.x > 0:
			var fwi := _edge_img.get_region(Rect2i(_edge_w * SHARED_BLOCKS, 0, _edge_w, _edge_img.get_height()))
			if fw_size != fwi.get_size():
				fwi.resize(fw_size.x, fw_size.y, Image.INTERPOLATE_BILINEAR)
			img.blit_rect(fwi, Rect2i(Vector2i.ZERO, fw_size), fw_at)
			_material.set_shader_parameter("fairway_edge_origin", fw_at)
			_material.set_shader_parameter("fairway_edge_size", fw_size)
			_material.set_shader_parameter("fairway_edge_texel", GREEN_EDGE_RES * Vector2(_edge_w, _edge_img.get_height()) / Vector2(fw_size))
		_material.set_shader_parameter("splat_codes", cs)
		_material.set_shader_parameter("green_edge_size", block)
		_material.set_shader_parameter("green_edge_origin", origin)
		_material.set_shader_parameter("green_edge_step", step)
		_material.set_shader_parameter("green_edge_texel", GREEN_EDGE_RES * Vector2(_edge_w, _edge_img.get_height()) / Vector2(block))
		_material.set_shader_parameter("green_edge_range", GREEN_EDGE_RANGE)
		_material.set_shader_parameter("first_cut_width", FIRST_CUT_WIDTH)
		_material.set_shader_parameter("fairway_edge", fw_size.x > 0)
	if _splat == null or _splat.get_size() != Vector2(img.get_size()):
		_splat = ImageTexture.create_from_image(img)
		_material.set_shader_parameter("splat_tex", _splat)
	else:
		_splat.update(img)
	_material.set_shader_parameter("splat_origin", course.area.position)
	_material.set_shader_parameter("splat_size", Vector2(_sw, _sh) * RES)


## Where the fairways' edge block (EDGE_BLOCKS' third) goes in the splat
## texture, beside or below what the codes (`codes` texels) and the shared
## blocks (`shared`) already take: [corner, size], at 1 m texels or, where
## the texture has no room for those, 2 m (fairway curves are wide; past
## 2 m the line wanders off the codes' and is left out). Size 0 when it
## doesn't fit: the fairways keep the codes' line.
func _place_fairway_block(codes: Vector2i, shared: Rect2i) -> Array:
	var full := Vector2i(_edge_w, _edge_img.get_height())
	var taken: Array[Rect2i] = [Rect2i(Vector2i.ZERO, codes), shared]
	for k: int in [1, 2]:
		var size := Vector2i(maxi(1, ceili(full.x / float(k))), maxi(1, ceili(full.y / float(k))))
		for at: Vector2i in [Vector2i(shared.end.x, shared.position.y), Vector2i(shared.position.x, shared.end.y),
				Vector2i(codes.x, 0), Vector2i(0, codes.y), Vector2i(maxi(codes.x, shared.end.x), 0), Vector2i(0, maxi(codes.y, shared.end.y))]:
			var r := Rect2i(at, size)
			if r.end.x > SPLAT_MAX or r.end.y > SPLAT_MAX:
				continue
			var clear := true
			for t in taken:
				clear = clear and not t.intersects(r)
			if clear:
				return [at, size]
	return [Vector2i.ZERO, Vector2i.ZERO]


## The surfaces a cart path is not drawn over (it stops at their edge).
static var PATH_NOT_ON := [Surface.Type.SAND, Surface.Type.GREEN, Surface.Type.WATER]


## Cart paths draped on the ground, and bridges with their rails.
func build_paths() -> Node3D:
	var root := Node3D.new()
	root.name = "Paths"
	for p in course.paths:
		if p.is_valid():
			root.add_child(_path_mesh(p))
	return root


func _path_mesh(p: CoursePath) -> MeshInstance3D:
	var samples := p.samples()
	var g0 := height_at(p.points[0].x, p.points[0].y)
	var last := p.points[p.points.size() - 1]
	var g1 := height_at(last.x, last.y)
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var edges: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]  ## a bridge's deck edges, left and right
	for smp: Array in samples:
		var c: Vector2 = smp[0]
		var side: Vector2 = (smp[1] as Vector2).orthogonal() * p.width * 0.5
		var l := c + side
		var r := c - side
		var along: float = smp[2]
		if p.bridge:
			var y := p.deck_height(along, height_at(c.x, c.y), g0, g1)
			verts.append(Vector3(l.x, y, l.y))
			verts.append(Vector3(r.x, y, r.y))
			edges[0].append(Vector3(l.x, y, l.y))
			edges[1].append(Vector3(r.x, y, r.y))
		else:
			verts.append(Vector3(l.x, height_at(l.x, l.y) + 0.05, l.y))
			verts.append(Vector3(r.x, height_at(r.x, r.y) + 0.05, r.y))
		uvs.append(Vector2(0.0, along / p.width))
		uvs.append(Vector2(1.0, along / p.width))
	# A cart path on the ground stops at a bunker, green or pond rather
	# than being draped over it (as a flat grey slab across the sand).
	var clear := PackedByteArray()
	for v in verts.size():
		clear.append(1 if p.bridge or not DesignedTerrain.PATH_NOT_ON.has(surface_at(verts[v].x, verts[v].z)) else 0)
	var indices := PackedInt32Array()
	for k in samples.size() - 1:
		var a := 2 * k
		if clear[a] == 0 or clear[a + 1] == 0 or clear[a + 2] == 0 or clear[a + 3] == 0:
			continue
		_add_tri(indices, verts, a, a + 2, a + 1)
		_add_tri(indices, verts, a + 1, a + 2, a + 3)
	if indices.is_empty():
		return MeshInstance3D.new()  # all of it over sand, a green or water
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	_add_surface(mesh, arrays)
	# The UVs run 0 to 1 across and one unit per path width along, so a
	# scanned surface (private pack) spans the width in metres both ways.
	mesh.surface_set_material(0, ScannedSurfaces.uv_material("deck" if p.bridge else "path", p.width, _path_material(p.bridge), p.bridge))
	if p.bridge and edges[0].size() >= 2:
		mesh.surface_set_material(_add_railings(mesh, edges, p.width), ScannedSurfaces.uv_material("timber", p.width, _path_material(true)))
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	# A path lies 5 cm over the ground: its shadow falls under itself, so
	# it was only extra draws in each shadow split. A bridge keeps its own.
	if not p.bridge:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return inst


## A cart bridge's timber sides, as real ones are built: a deep fascia
## board along each deck edge, a kerb rail to stop the wheels, posts about
## every 2 m and a top and middle rail at 1.07 m (42 in) and 0.55 m.
## Returns the new surface's index. UVs are metres / `uv_metres`, along the
## length of each piece, so planks run along the rails and up the posts.
const RAIL_TOP := 1.07
const RAIL_MID := 0.55
const POST_EVERY := 2  ## samples (CoursePath.STEP apart) between posts

static func _add_railings(mesh: ArrayMesh, edges: Array[PackedVector3Array], uv_metres: float) -> int:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 2:
		var e: PackedVector3Array = edges[side]
		var n := e.size()
		var out := (Vector3(e[0].x, 0.0, e[0].z) - Vector3(edges[1 - side][0].x, 0.0, edges[1 - side][0].z)).normalized()
		for k in n - 1:
			var a := e[k]
			var b := e[k + 1]
			# Fascia: 0.3 m deep, flush with the deck's top.
			_beam(st, a + out * 0.03 + Vector3.DOWN * 0.15, b + out * 0.03 + Vector3.DOWN * 0.15, 0.03, 0.15, uv_metres)
			# Kerb rail along the deck edge, top and middle rails.
			_beam(st, a - out * 0.06 + Vector3.UP * 0.08, b - out * 0.06 + Vector3.UP * 0.08, 0.05, 0.08, uv_metres)
			_beam(st, a + Vector3.UP * (RAIL_TOP - 0.05), b + Vector3.UP * (RAIL_TOP - 0.05), 0.06, 0.05, uv_metres)
			_beam(st, a + out * 0.01 + Vector3.UP * RAIL_MID, b + out * 0.01 + Vector3.UP * RAIL_MID, 0.025, 0.07, uv_metres)
		for k in range(0, n, POST_EVERY):
			_post(st, e[k] + out * 0.02, 0.06, RAIL_TOP + 0.05, uv_metres)
		if (n - 1) % POST_EVERY != 0:
			_post(st, e[n - 1] + out * 0.02, 0.06, RAIL_TOP + 0.05, uv_metres)
	st.generate_tangents()
	st.commit(mesh)
	return mesh.get_surface_count() - 1


## A square post `half` wide from `foot` (0.3 m below the deck) to `height`.
static func _post(st: SurfaceTool, foot: Vector3, half: float, height: float, uv_metres: float) -> void:
	var lo := foot + Vector3.DOWN * 0.3
	var hi := foot + Vector3.UP * height
	_box(st, (lo + hi) * 0.5, Vector3.UP * (hi.y - lo.y) * 0.5, Vector3.RIGHT * half, Vector3.BACK * half, uv_metres)


## A beam from a to b (its centre line), `half_w` out to the sides and
## `half_h` up and down.
static func _beam(st: SurfaceTool, a: Vector3, b: Vector3, half_w: float, half_h: float, uv_metres: float) -> void:
	var along := b - a
	if along.length() < 0.001:
		return
	var side := Vector3(along.z, 0.0, -along.x).normalized()
	var up := side.cross(along).normalized()
	_box(st, (a + b) * 0.5, along * 0.5, side * half_w, up * half_h, uv_metres)


## A box round `c` with half axes `l` (its length, which the grain
## follows), `w` and `h`, all at right angles.
static func _box(st: SurfaceTool, c: Vector3, l: Vector3, w: Vector3, h: Vector3, uv_metres: float) -> void:
	# Each face: its normal and the two axes in its plane (u, v).
	for f: Array in [[h, l, w], [-h, l, w], [w, l, h], [-w, l, h], [l, w, h], [-l, w, h]]:
		var n: Vector3 = f[0]
		var a: Vector3 = f[1]
		var b: Vector3 = f[2]
		var o := c + n
		var corners := [o - a - b, o + a - b, o + a + b, o - a + b]
		var ua := a.length() * 2.0 / uv_metres
		var vb := b.length() * 2.0 / uv_metres
		var uv := [Vector2(0, vb), Vector2(ua, vb), Vector2(ua, 0), Vector2(0, 0)]
		# Godot's front faces wind clockwise seen from outside.
		var order := [0, 2, 1, 0, 3, 2] if a.cross(b).dot(n) > 0.0 else [0, 1, 2, 0, 2, 3]
		for k: int in order:
			st.set_normal(n.normalized())
			st.set_uv(uv[k])
			st.add_vertex(corners[k])


## Adds a surface, with tangents when a scanned surface (whose normal
## map needs them) is in the pack.
static func _add_surface(mesh: ArrayMesh, arrays: Array) -> void:
	if ScannedSurfaces.slots().is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.generate_tangents()
	st.commit(mesh)


static var _path_mat: StandardMaterial3D
static var _bridge_mat: StandardMaterial3D


static func _path_material(bridge: bool) -> StandardMaterial3D:
	if bridge:
		if _bridge_mat == null:
			_bridge_mat = StandardMaterial3D.new()
			_bridge_mat.albedo_color = Color(0.45, 0.33, 0.22)
			_bridge_mat.roughness = 0.85
			_bridge_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		return _bridge_mat
	if _path_mat == null:
		_path_mat = StandardMaterial3D.new()
		# Weathered asphalt, as most cart paths are (pale concrete read
		# as a bright line across the view from the tee).
		_path_mat.albedo_color = Color(0.36, 0.35, 0.33)
		_path_mat.roughness = 0.95
		# With the free textures: the scanned concrete's wear, cracks and
		# stains, darkened to old tarmac, and its relief. A flat colour read
		# as a grey slab laid on the grass (2K25 quality pass).
		var tex := FreeAssets.ground("path", "albedo") if FreeAssets.has_grounds() else null
		if tex != null:
			_path_mat.albedo_texture = tex
			_path_mat.albedo_color = Color(0.5, 0.49, 0.47)
			var nrm := FreeAssets.ground("path", "normal")
			if nrm != null:
				_path_mat.normal_enabled = true
				_path_mat.normal_texture = nrm
				_path_mat.normal_scale = 0.8
			# The UVs run 0 to 1 across the path and one unit per path width
			# along it: a 2:1 texture spans the width once.
			_path_mat.uv1_scale = Vector3(1.0, 0.5, 1.0)
	return _path_mat


## The deck of a bridge, as a chain of solid boxes 0.3 m thick.
func _add_bridge_obstacles(p: CoursePath) -> void:
	var samples := p.samples()
	var g0 := height_at(p.points[0].x, p.points[0].y)
	var last := p.points[p.points.size() - 1]
	var g1 := height_at(last.x, last.y)
	var k := 0
	while k < samples.size() - 1:
		var k2 := mini(k + 4, samples.size() - 1)
		var a: Vector2 = samples[k][0]
		var b: Vector2 = samples[k2][0]
		var ya := p.deck_height(samples[k][2], height_at(a.x, a.y), g0, g1)
		var yb := p.deck_height(samples[k2][2], height_at(b.x, b.y), g0, g1)
		var pa := Vector3(a.x, ya, a.y)
		var pb := Vector3(b.x, yb, b.y)
		var along := (pb - pa)
		if along.length() > 0.01:
			var x_axis := along.normalized()
			var z_axis := x_axis.cross(Vector3.UP).normalized()
			var y_axis := z_axis.cross(x_axis).normalized()
			var mid := (pa + pb) * 0.5 - y_axis * 0.15
			obstacles.add_box(mid, Basis(x_axis, y_axis, z_axis), Vector3(along.length() * 0.5 + 0.05, 0.15, p.width * 0.5), ObstacleField.Kind.SOLID)
		k = k2


## Side (m) of the squares the hazard stakes are grouped in (build_stakes).
const STAKE_CELL := 64.0


func build_water() -> Node3D:
	var root := Node3D.new()
	root.name = "Water"
	for s in course.shapes:
		if s.surface != Surface.Type.WATER:
			continue
		var poly := s.outline()
		var level := water_level(s)
		# Every hole draws the same water: a pond's mesh is kept for the
		# next (building them all was half a second at each hole change on
		# a real course with a hundred ponds).
		var key := hash([poly, level])
		var mesh: ArrayMesh = _water_meshes.get(key)
		if mesh == null:
			mesh = _water_mesh(poly, level)
			if mesh == null:
				continue
			_water_meshes[key] = mesh
		var inst := MeshInstance3D.new()
		inst.mesh = mesh
		inst.material_override = Materials.water_surface()
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(inst)
	var stakes := build_stakes()
	if stakes != null:
		root.add_child(stakes)
	return root


## Each pond's water mesh by a hash of its outline and level (build_water).
var _water_meshes := {}


## A pond's water surface, or null if its outline can't be filled.
func _water_mesh(poly: PackedVector2Array, level: float) -> ArrayMesh:
	if Geometry2D.triangulate_polygon(poly).is_empty():
		return null
	var surface := water_surface_mesh(poly, level)
	var verts: PackedVector3Array = surface[0]
	var open: PackedColorArray = surface[1]
	var indices: PackedInt32Array = surface[2]
	var uvs := PackedVector2Array()
	uvs.resize(verts.size())
	uvs.fill(Vector2(0.5, 0.5))
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = open
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The hazard stakes, a MultiMesh per area of the course, or null if the
## course has none.
func build_stakes() -> Node3D:
	var at: Array[Vector3] = []
	var colours: Array[Color] = []
	for s in course.shapes:
		if not s.is_valid():
			continue
		var line := PackedVector2Array()
		var spacing := 0.0
		var colour := STAKE_WHITE
		if s.surface == Surface.Type.WATER:
			var grown := Geometry2D.offset_polygon(s.outline(), STAKE_WATER_OFFSET)
			if grown.is_empty():
				continue
			line = grown[0]
			spacing = STAKE_WATER_SPACING
			colour = STAKE_YELLOW
		elif s.surface == Surface.Type.OUT_OF_BOUNDS:
			line = s.outline()
			spacing = STAKE_OB_SPACING
		else:
			continue
		for p in stake_points(line, spacing):
			at.append(Vector3(p.x, height_at(p.x, p.y), p.y))
			colours.append(colour)
	if at.is_empty():
		return null
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.022
	mesh.bottom_radius = 0.028
	mesh.height = STAKE_HEIGHT
	mesh.radial_segments = 6
	mesh.rings = 1
	mesh.cap_bottom = false  # knocked 5 cm into the ground
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	mat.metallic_specular = 0.3
	mesh.material = mat
	# One MultiMesh per STAKE_CELL square, so the renderer culls the
	# stakes out of view (and out of each shadow split) instead of drawing
	# every stake on the course into each of the sun's four shadow maps.
	var cells := {}
	for i in at.size():
		var key := Vector2i(floori(at[i].x / STAKE_CELL), floori(at[i].z / STAKE_CELL))
		var ids: PackedInt32Array = cells.get(key, PackedInt32Array())
		ids.append(i)
		cells[key] = ids  # (a packed array is copied, not shared)
	var root := Node3D.new()
	root.name = "Stakes"
	for key: Vector2i in cells:
		var ids: PackedInt32Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = ids.size()
		for j in ids.size():
			var i := ids[j]
			# A little lean, as stakes knocked in by hand stand.
			var lean := Basis(Vector3(sin(i * 1.7), 0.0, cos(i * 2.3)).normalized(), 0.04 * sin(i * 0.9))
			mm.set_instance_transform(j, Transform3D(lean, at[i] + Vector3(0.0, STAKE_HEIGHT * 0.5 - 0.05, 0.0)))
			mm.set_instance_color(j, colours[i])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		root.add_child(inst)
	return root


## How many stakes `build_stakes` placed.
static func stake_count(stakes: Node3D) -> int:
	var n := 0
	for c in stakes.get_children():
		n += (c as MultiMeshInstance3D).multimesh.instance_count
	return n


## Points every `spacing` metres round a closed outline, evenly spread so
## the last gap matches the others.
static func stake_points(poly: PackedVector2Array, spacing: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := poly.size()
	if n < 3 or spacing <= 0.0:
		return out
	var perimeter := 0.0
	for i in n:
		perimeter += poly[i].distance_to(poly[(i + 1) % n])
	var count := maxi(3, roundi(perimeter / spacing))
	var step := perimeter / count
	var next := 0.0
	var walked := 0.0
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var seg := a.distance_to(b)
		while next < walked + seg and out.size() < count:
			out.append(a.lerp(b, (next - walked) / seg))
			next += step
		walked += seg
	return out


## Ground running out from the course edge to the horizon, so the course
## doesn't end in a cliff.
func build_apron() -> MeshInstance3D:
	var a := course.area
	var border := PackedVector2Array()
	var step := 16.0
	var corners := [a.position, Vector2(a.end.x, a.position.y), a.end, Vector2(a.position.x, a.end.y)]
	for c in 4:
		var p0: Vector2 = corners[c]
		var p1: Vector2 = corners[(c + 1) % 4]
		var n := maxi(1, ceili(p0.distance_to(p1) / step))
		for k in n:
			border.append(p0.lerp(p1, float(k) / n))
	var centre := a.get_center()
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var far_color: Color = surface_color(Surface.Type.OUT_OF_BOUNDS)
	for p in border:
		var inner := p.move_toward(centre, 0.01)
		var h := height_at(inner.x, inner.y)
		var out := (p - centre)
		out = Vector2(signf(out.x) if absf(p.x - a.position.x) < 0.1 or absf(p.x - a.end.x) < 0.1 else 0.0,
			signf(out.y) if absf(p.y - a.position.y) < 0.1 or absf(p.y - a.end.y) < 0.1 else 0.0)
		var far := p + out * APRON
		verts.append(Vector3(p.x, h, p.y))
		verts.append(Vector3(far.x, h * 0.3 - 2.0, far.y))
		colors.append(far_color)
		colors.append(far_color.darkened(0.1))
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
	var indices := PackedInt32Array()
	var count := border.size()
	for k in count:
		var a0 := 2 * k
		var a1 := 2 * ((k + 1) % count)
		_add_tri(indices, verts, a0, a1, a0 + 1)
		_add_tri(indices, verts, a1, a1 + 1, a0 + 1)
	var weights := PackedVector2Array()
	weights.resize(verts.size())
	weights.fill(surface_weights(Surface.Type.OUT_OF_BOUNDS))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV2] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var inst := MeshInstance3D.new()
	inst.name = "Apron"
	inst.mesh = mesh
	inst.material_override = Materials.terrain()
	return inst


## Adds a triangle wound the way Godot draws front faces seen from above.
## A pond's water surface at `level`: [vertices, colours, indices]. The
## outline plus a grid of points inside it every SHORE_STEP metres,
## triangulated (Delaunay) and kept where a triangle's middle is inside.
## COLOR.r is how far each vertex is from the bank (0 on it, 1 from
## SHORE_REACH metres out), for the water shader's shallows and shoreline.
static func water_surface_mesh(poly: PackedVector2Array, level: float) -> Array:
	var points := poly.duplicate()
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	var step := maxf(SHORE_STEP, sqrt(box.get_area() / 1500.0))
	var y := box.position.y + step * 0.5
	while y < box.end.y:
		var x := box.position.x + step * 0.5
		while x < box.end.x:
			var p := Vector2(x, y)
			if Geometry2D.is_point_in_polygon(p, poly) and _edge_distance(p, poly) > step * 0.4:
				points.append(p)
			x += step
		y += step
	var verts := PackedVector3Array()
	var open := PackedColorArray()
	for p in points:
		verts.append(Vector3(p.x, level, p.y))
		open.append(Color(clampf(_edge_distance(p, poly) / SHORE_REACH, 0.0, 1.0), 0.0, 0.0))
	var indices := PackedInt32Array()
	var tris := Geometry2D.triangulate_delaunay(points)
	for t in range(0, tris.size(), 3):
		var mid := (points[tris[t]] + points[tris[t + 1]] + points[tris[t + 2]]) / 3.0
		if Geometry2D.is_point_in_polygon(mid, poly):
			_add_tri(indices, verts, tris[t], tris[t + 1], tris[t + 2])
	return [verts, open, indices]


static func _edge_distance(p: Vector2, poly: PackedVector2Array) -> float:
	var best := INF
	for i in poly.size():
		var q := Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()])
		best = minf(best, p.distance_to(q))
	return best


static func _add_tri(indices: PackedInt32Array, verts: PackedVector3Array, a: int, b: int, c: int) -> void:
	var n := (verts[b] - verts[a]).cross(verts[c] - verts[a])
	if n.y > 0.0:
		indices.append_array(PackedInt32Array([a, c, b]))
	else:
		indices.append_array(PackedInt32Array([a, b, c]))


# --- Internals ----------------------------------------------------------------

func _cells_of(r: Rect2) -> Rect2i:
	var lo := course.cell_of(r.position)
	var hi := course.cell_of(r.end)
	return Rect2i(lo, hi - lo + Vector2i.ONE)


func _invalidate(cells: Rect2i) -> void:
	var g := cells.grow(1)
	for c: Vector2i in _meshes.keys():
		var r := Rect2i(c * CHUNK, Vector2i.ONE * (CHUNK + 1))
		if r.intersects(g):
			_meshes.erase(c)
			lod_keys.erase(c)
			steepness.erase(c)


## Paints the surface raster inside `px` (raster cells).
func _raster(px: Rect2i) -> void:
	if px.size.x <= 0 or px.size.y <= 0:
		return
	_img.fill_rect(px, _code(Surface.Type.ROUGH))
	var o := course.area.position
	var world := Rect2(o + Vector2(px.position) * RES, Vector2(px.size) * RES)
	for layer: int in DesignedTerrain.LAYERS:
		for s in course.shapes:
			if s.surface == layer and s.is_valid() and s.bounds().intersects(world):
				_fill(s.outline(), layer, px)
		if layer == Surface.Type.FAIRWAY:
			# Cart paths play as fairway (firm and mown).
			for p in course.paths:
				if not p.bridge and p.is_valid() and p.bounds().intersects(world):
					_fill(p.outline(), Surface.Type.FAIRWAY, px)
		if layer == Surface.Type.FRINGE:
			# Every green gets a fringe ring under it.
			for s in course.shapes:
				if s.surface == Surface.Type.GREEN and s.is_valid() and s.bounds().grow(FRINGE_WIDTH).intersects(world):
					for ring in Geometry2D.offset_polygon(s.outline(), FRINGE_WIDTH):
						_fill(ring, Surface.Type.FRINGE, px)
	_surf = _img.get_data()
	_first_cut(px)
	_collar(px)
	_img.set_data(_sw, _sh, false, Image.FORMAT_R8, _surf)
	for k in DesignedTerrain.EDGE_BLOCKS.size():
		_bake_edges(world, DesignedTerrain.EDGE_BLOCKS[k], k * _edge_w)
	_paint_finishes()


## What bare ground looks like where it shows (the splat's high bits; the
## terrain shader's finish textures, docs/free-pack.md). Looks only: the
## ball plays the surface underneath.
enum Finish { NONE, BEACH, PINE_STRAW, MUD }
## Mud along the water's edge (m), where the bank is unmown.
const MUD_BAND := 1.2
## Pine straw under a conifer's crown, out to this share of its radius.
const STRAW_REACH := 0.95


## The finish at (x, z) (Finish), for the grass and foliage that leave
## bare ground bare.
func finish_at(x: float, z: float) -> int:
	var a := course.area
	if _fin.is_empty() or not a.has_point(Vector2(x, z)):
		return Finish.NONE
	var c := mini(int((x - a.position.x) / RES), _sw - 1)
	var r := mini(int((z - a.position.y) / RES), _sh - 1)
	return _fin[r * _sw + c] >> 4


## Paints the finishes inside `px` (raster cells), as general rules from
## what the course already says: pine straw under every conifer's crown,
## mud in a band along every pond, creek and sea shore, and beach sand on
## every sand shape mapped as a beach (CourseShape cover "beach": beaches,
## dunes and desert waste, not bunkers). Later rules win. Redone over the
## whole course: it only walks the cells that get a finish.
func _paint_finishes() -> void:
	if _surf.size() != _sw * _sh or _sw <= 0:
		return
	_fin = _surf.duplicate()
	var any := false
	var px := Rect2i(0, 0, _sw, _sh)
	var o := course.area.position
	var world := Rect2(o, Vector2(px.size) * RES)
	if obstacles != null:
		var crowns := obstacles.canopies()
		var conifer := obstacles.canopy_conifers()
		for k in crowns.size():
			if k >= conifer.size() or conifer[k] == 0:
				continue
			var cr := crowns[k]
			var rad := cr.z * STRAW_REACH
			if not world.grow(rad).has_point(Vector2(cr.x, cr.y)):
				continue
			_fill_disc(Vector2(cr.x, cr.y), rad, Finish.PINE_STRAW, px)
			any = true
	for s in course.shapes:
		if s.surface == Surface.Type.WATER and s.is_valid() and s.bounds().grow(MUD_BAND).intersects(world):
			for ring in Geometry2D.offset_polygon(s.outline(), MUD_BAND):
				_fill_finish(ring, Finish.MUD, px)
				any = true
	for s in course.shapes:
		if s.surface == Surface.Type.SAND and s.cover == "beach" and s.is_valid() and s.bounds().intersects(world):
			_fill_finish(s.outline(), Finish.BEACH, px)
			any = true
	if not any:
		_fin = PackedByteArray()


func _fill_finish(poly: PackedVector2Array, finish: int, px: Rect2i) -> void:
	var f := finish << 4
	for span in _spans(poly, px):
		var row: int = span.x * _sw
		for c in range(span.y, span.z + 1):
			if _finish_allowed(_surf[row + c], finish):
				_fin[row + c] = _surf[row + c] | f


## A finish only goes where its ground can be: beach sand on sand, pine
## straw and mud on the unmown rough, never in water or on mown turf.
static func _finish_allowed(code: int, finish: int) -> bool:
	if finish == Finish.BEACH:
		return code == Surface.Type.SAND
	return code == Surface.Type.ROUGH or code == Surface.Type.DEEP_ROUGH


func _fill_disc(centre: Vector2, radius: float, finish: int, px: Rect2i) -> void:
	var o := course.area.position
	var cy := (centre.y - o.y) / RES
	var cx := (centre.x - o.x) / RES
	var rr := radius / RES
	for r in range(maxi(px.position.y, floori(cy - rr)), mini(px.end.y, ceili(cy + rr) + 1)):
		var dy := r + 0.5 - cy
		var half := rr * rr - dy * dy
		if half <= 0.0:
			continue
		var w := sqrt(half)
		var row := r * _sw
		for c in range(maxi(px.position.x, floori(cx - w)), mini(px.end.x, ceili(cx + w))):
			if _finish_allowed(_surf[row + c], finish):
				_fin[row + c] = _surf[row + c] | (finish << 4)


## Marks the rough within FIRST_CUT_WIDTH of each fairway (not of cart
## paths) inside `px` as the first cut, in the raster bytes `_surf`.
func _first_cut(px: Rect2i) -> void:
	var o := course.area.position
	var world := Rect2(o + Vector2(px.position) * RES, Vector2(px.size) * RES)
	var rough := Surface.Type.ROUGH
	for s in course.shapes:
		if s.surface != Surface.Type.FAIRWAY or not s.is_valid() or not s.bounds().grow(FIRST_CUT_WIDTH).intersects(world):
			continue
		for poly in Geometry2D.offset_polygon(s.outline(), FIRST_CUT_WIDTH):
			for span in _spans(poly, px):
				var row: int = span.x * _sw
				for c in range(span.y, span.z + 1):
					if _surf[row + c] == rough:
						_surf[row + c] = FIRST_CUT_CODE


## Marks the fringe within COLLAR_WIDTH of each green inside `px` as the
## collar, in the raster bytes `_surf`.
func _collar(px: Rect2i) -> void:
	var o := course.area.position
	var world := Rect2(o + Vector2(px.position) * RES, Vector2(px.size) * RES)
	var fringe := Surface.Type.FRINGE
	for s in course.shapes:
		if s.surface != Surface.Type.GREEN or not s.is_valid() or not s.bounds().grow(COLLAR_WIDTH).intersects(world):
			continue
		for poly in Geometry2D.offset_polygon(s.outline(), COLLAR_WIDTH):
			for span in _spans(poly, px):
				var row: int = span.x * _sw
				for c in range(span.y, span.z + 1):
					if _surf[row + c] == fringe:
						_surf[row + c] = COLLAR_CODE


## Bakes the signed distance to the outline of each shape of the
## `surfaces` (positive inside) into the block of `_edge_img` that starts
## `x0` texels across, over the world rect `world`. With FRINGE among them,
## the fringe ring every green gets (FRINGE_WIDTH) counts too, and with
## FAIRWAY the cart paths, as they are painted (_raster).
func _bake_edges(world: Rect2, surfaces: Array, x0: int) -> void:
	if _edge_img == null:
		return
	var o := course.area.position
	var size := Vector2i(_edge_w, _edge_img.get_height())
	var lo := Vector2i(clampi(floori((world.position.x - o.x) / GREEN_EDGE_RES), 0, size.x), clampi(floori((world.position.y - o.y) / GREEN_EDGE_RES), 0, size.y))
	var hi := Vector2i(clampi(ceili((world.end.x - o.x) / GREEN_EDGE_RES), 0, size.x), clampi(ceili((world.end.y - o.y) / GREEN_EDGE_RES), 0, size.y))
	var region := Rect2i(lo, hi - lo)
	if region.size.x <= 0 or region.size.y <= 0:
		return
	_edge_img.fill_rect(Rect2i(region.position + Vector2i(x0, 0), region.size), Color(0.0, 0.0, 0.0))
	var polys: Array[PackedVector2Array] = []
	for s in course.shapes:
		if not s.is_valid():
			continue
		if s.surface in surfaces and s.bounds().grow(GREEN_EDGE_RANGE + GREEN_EDGE_RES).intersects(world):
			polys.append(s.outline())
		elif s.surface == Surface.Type.GREEN and Surface.Type.FRINGE in surfaces and s.bounds().grow(FRINGE_WIDTH + GREEN_EDGE_RANGE + GREEN_EDGE_RES).intersects(world):
			polys.append_array(Geometry2D.offset_polygon(s.outline(), FRINGE_WIDTH))
	if Surface.Type.FAIRWAY in surfaces:
		# Cart paths are painted as fairway (_raster), so the line goes
		# round them too.
		for cp in course.paths:
			if not cp.bridge and cp.is_valid() and cp.bounds().grow(GREEN_EDGE_RANGE + GREEN_EDGE_RES).intersects(world):
				polys.append(cp.outline())
	var scale := 127.5 / GREEN_EDGE_RANGE
	for poly in polys:
		var b_lo := Vector2(INF, INF)
		var b_hi := Vector2(-INF, -INF)
		for q in poly:
			b_lo = Vector2(minf(b_lo.x, q.x), minf(b_lo.y, q.y))
			b_hi = Vector2(maxf(b_hi.x, q.x), maxf(b_hi.y, q.y))
		var grown := Rect2(b_lo, b_hi - b_lo).grow(GREEN_EDGE_RANGE + GREEN_EDGE_RES)
		var box := Rect2i(Vector2i(floori((grown.position.x - o.x) / GREEN_EDGE_RES), floori((grown.position.y - o.y) / GREEN_EDGE_RES)),
			Vector2i(ceili(grown.size.x / GREEN_EDGE_RES) + 1, ceili(grown.size.y / GREEN_EDGE_RES) + 1)).intersection(region)
		if box.size.x <= 0 or box.size.y <= 0:
			continue
		# Unsigned distance to the outline, only near each segment.
		var dist := PackedFloat32Array()
		dist.resize(box.size.x * box.size.y)
		dist.fill(GREEN_EDGE_RANGE)
		var n := poly.size()
		for k in n:
			var a := poly[k]
			var b := poly[(k + 1) % n]
			var i0 := maxi(floori((minf(a.x, b.x) - GREEN_EDGE_RANGE - o.x) / GREEN_EDGE_RES), box.position.x)
			var i1 := mini(ceili((maxf(a.x, b.x) + GREEN_EDGE_RANGE - o.x) / GREEN_EDGE_RES), box.end.x - 1)
			var j0 := maxi(floori((minf(a.y, b.y) - GREEN_EDGE_RANGE - o.y) / GREEN_EDGE_RES), box.position.y)
			var j1 := mini(ceili((maxf(a.y, b.y) + GREEN_EDGE_RANGE - o.y) / GREEN_EDGE_RES), box.end.y - 1)
			for j in range(j0, j1 + 1):
				for i in range(i0, i1 + 1):
					var p := o + (Vector2(i, j) + Vector2(0.5, 0.5)) * GREEN_EDGE_RES
					var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
					var at := (j - box.position.y) * box.size.x + (i - box.position.x)
					if d < dist[at]:
						dist[at] = d
		# Inside or out by the crossings of each texel row (as the raster is
		# filled, _spans): a point-in-polygon test per texel made long
		# fairways slow to bake.
		var xs := PackedFloat32Array()
		for j in range(box.position.y, box.end.y):
			var y := o.y + (j + 0.5) * GREEN_EDGE_RES
			xs.clear()
			for k in n:
				var a := poly[k]
				var b := poly[(k + 1) % n]
				if (a.y <= y) != (b.y <= y):
					xs.append(a.x + (y - a.y) * (b.x - a.x) / (b.y - a.y))
			xs.sort()
			var next := 0
			var inside := false
			for i in range(box.position.x, box.end.x):
				var x := o.x + (i + 0.5) * GREEN_EDGE_RES
				while next < xs.size() and xs[next] <= x:
					inside = not inside
					next += 1
				var d := dist[(j - box.position.y) * box.size.x + (i - box.position.x)]
				if not inside and d >= GREEN_EDGE_RANGE:
					continue  # 0, as filled
				var v := clampf(127.5 + (d if inside else -d) * scale, 0.0, 255.0)
				# Shapes can touch: keep the largest (the most inside).
				if v / 255.0 > _edge_img.get_pixel(x0 + i, j).r:
					_edge_img.set_pixel(x0 + i, j, Color(v / 255.0, 0.0, 0.0))


static func _code(surface: int) -> Color:
	return Color(surface / 255.0, 0.0, 0.0)


## Scanline fill of a polygon into the raster, clipped to `px`.
func _fill(poly: PackedVector2Array, surface: int, px: Rect2i) -> void:
	var color := _code(surface)
	for span in _spans(poly, px):
		_img.fill_rect(Rect2i(span.y, span.x, span.z - span.y + 1, 1), color)


## The raster cells inside a polygon, clipped to `px`, as (row, first
## column, last column) runs.
func _spans(poly: PackedVector2Array, px: Rect2i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var o := course.area.position
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in poly:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var r0 := maxi(px.position.y, floori((lo.y - o.y) / RES))
	var r1 := mini(px.end.y - 1, ceili((hi.y - o.y) / RES))
	var n := poly.size()
	var xs := PackedFloat32Array()
	for r in range(r0, r1 + 1):
		var y := o.y + (r + 0.5) * RES
		xs.clear()
		for i in n:
			var a := poly[i]
			var b := poly[(i + 1) % n]
			if (a.y <= y) != (b.y <= y):
				xs.append(a.x + (y - a.y) * (b.x - a.x) / (b.y - a.y))
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			var c0 := maxi(px.position.x, ceili((xs[k] - o.x) / RES - 0.5))
			var c1 := mini(px.end.x - 1, floori((xs[k + 1] - o.x) / RES - 0.5))
			if c1 >= c0:
				out.append(Vector3i(r, c0, c1))
	return out


## Recomputes the shaped heights inside `cells` from the sculpted ones.
func _derive(cells: Rect2i) -> void:
	var cols := course.cols
	var whole := cells == Rect2i(0, 0, cols, course.rows)
	if whole:
		_h = course.heights.duplicate()
	else:
		for j in range(cells.position.y, cells.end.y):
			for i in range(cells.position.x, cells.end.x):
				_h[j * cols + i] = course.heights[j * cols + i]
	for s in course.shapes:
		if s.is_valid() and s.surface == Surface.Type.SAND and s.cover != "beach":
			# The bank starts a little outside the outline: begun at it, the
			# drop fell between whichever 2 m grid points happened to be
			# inside, so the bank wandered up to a cell either side of the
			# sand's edge and showed as a lumpy, notched lip.
			_bunker_heights(s, cells)
	for s in course.shapes:
		if s.is_valid() and s.surface == Surface.Type.WATER:
			var lowest := INF
			for p in s.outline():
				lowest = minf(lowest, course.base_height(p.x, p.y))
			var level := lowest - WATER_DROP
			_water_levels[s] = level
			# The bank runs down to the water line at the edge and on under
			# it, with no step: a dig that starts at the outline leaves a
			# cliff that the 2 m grid draws as a sawtooth shore.
			# A burn or ditch a few metres wide is a channel: dug to its
			# depth within its own half width (dug over 6 m as a pond is,
			# its middle stayed above the water and the 2 m grid showed a
			# dark, jagged trench with hardly any water), with banks as
			# steep as a burn's.
			var half := clampf(_half_width(s), 1.0, 6.0)
			var bank := clampf(half * 2.5, 2.5, WATER_BANK)
			var depth := lerpf(0.9, 1.95, (half - 1.0) / 5.0)
			_shape_heights(s, cells, bank, func(h: float, d: float) -> float:
				if d > 0.0:
					return minf(h, lerpf(level + 0.05, h, smoothstep(0.0, bank, d)))
				return minf(h, level + 0.05 - depth * smoothstep(0.0, half, -d)))
	# Tee pads last, on the ground as the hazards left it; the grid gets the
	# pads' shape at its own points, and TeePads the fine inserts.
	if whole:
		_g = _h.duplicate()
	else:
		for j in range(cells.position.y, cells.end.y):
			for i in range(cells.position.x, cells.end.x):
				_g[j * cols + i] = _h[j * cols + i]
	for s in course.shapes:
		if s.is_valid() and s.surface == Surface.Type.TEE:
			var level := TeePads.level_of(course, s)
			_shape_heights(s, cells, TeePads.REACH, func(h: float, d: float) -> float:
				return TeePads.profile(h, d, level))
	_pads.rebuild(course, _g, _h, cells)
	_update_height_tiles(cells)


## Digs bunker `s` into _h within `cells`: the floor, the low ramped side
## away from its target and the steep flashed face with a built-up lip
## toward it (see BUNKER_FACE).
func _bunker_heights(s: CourseShape, cells: Rect2i) -> void:
	var centre := Vector2.ZERO
	var ol := s.outline()
	for q in ol:
		centre += q
	centre /= maxf(1.0, ol.size())
	var b := s.bounds()
	var radius := maxf(2.0, 0.5 * minf(b.size.x, b.size.y))
	var face := bunker_face_dir(centre)
	var r := _cells_of(b.grow(BUNKER_FACE_OUT + DesignedCourse.CELL)).intersection(cells)
	if r.size.x <= 0 or r.size.y <= 0:
		return
	var cols := course.cols
	# The signed distance at every sample first (one cell more round the
	# edge, for its slope).
	var rr := r.grow(1).intersection(Rect2i(0, 0, cols, course.rows))
	var ds := PackedFloat32Array()
	ds.resize(rr.size.x * rr.size.y)
	for j in range(rr.position.y, rr.end.y):
		for i in range(rr.position.x, rr.end.x):
			ds[(j - rr.position.y) * rr.size.x + (i - rr.position.x)] = s.signed_distance(course.sample_pos(i, j))
	var cell := DesignedCourse.CELL
	for j in range(r.position.y, r.end.y):
		for i in range(r.position.x, r.end.x):
			var at := (j - rr.position.y) * rr.size.x + (i - rr.position.x)
			var d := ds[at]
			if d > BUNKER_FACE_OUT + cell:
				continue
			var p := course.sample_pos(i, j)
			# How much this spot is on the face side: 1 toward the target,
			# 0 across and behind, eased so the face wraps round its ends.
			var f := 0.0
			if face != Vector2.ZERO:
				f = smoothstep(-0.15, 0.75, (p - centre).dot(face) / radius)
			# The profile averaged over the ground this sample stands for
			# (its cell, across the outline): sampled at one point, the
			# steep face and its turf lip fell between the 2 m samples
			# differently all round the bunker, and the lip drew as a row of
			# saw teeth against the sand.
			var il := maxi(i - 1, rr.position.x) - rr.position.x
			var ir := mini(i + 1, rr.end.x - 1) - rr.position.x
			var jd := maxi(j - 1, rr.position.y) - rr.position.y
			var ju := mini(j + 1, rr.end.y - 1) - rr.position.y
			var row := (j - rr.position.y) * rr.size.x
			var gx := (ds[row + ir] - ds[row + il]) / (maxf(1.0, ir - il) * cell)
			var gz := (ds[ju * rr.size.x + i - rr.position.x] - ds[jd * rr.size.x + i - rr.position.x]) / (maxf(1.0, ju - jd) * cell)
			var g := Vector2(gx, gz)
			var half := 0.5 * cell * (absf(g.x) + absf(g.y)) / maxf(g.length(), 0.1)
			var lift := 0.0
			for k in 5:
				lift += bunker_profile(d + (k - 2) * 0.5 * half, f) * BOX5[k]
			_h[j * cols + i] += lift


const BOX5 := [0.125, 0.25, 0.25, 0.25, 0.125]


## A bunker's height change at signed distance `d` from its outline
## (negative inside), `f` of the way to its face side (see _bunker_heights).
static func bunker_profile(d: float, f: float) -> float:
	if d > BUNKER_FACE_OUT:
		return 0.0
	var low := BUNKER_DEPTH * smoothstep(-BUNKER_LIP_OUT, BUNKER_LIP, -d) if d <= BUNKER_LIP_OUT else 0.0
	# The face: the lip is built up just outside the line and falls back
	# to the ground over BUNKER_FACE_OUT; inside, the sand drops steeply
	# from the lip to the floor.
	var lift := BUNKER_FACE_LIFT * (1.0 - smoothstep(0.3, BUNKER_FACE_OUT, d))
	var steep := (BUNKER_DEPTH + BUNKER_FACE_LIFT) * smoothstep(0.0, BUNKER_FACE, -d)
	var hi := lift - steep if d < 0.0 else lift
	return lerpf(-low, hi, f)


## The way a bunker at `at` faces: toward the green of the hole it guards,
## so the face (on the side nearer the green) is what the tee and the
## approach look at. From the greens' outlines, not the pins, which move
## round the green from round to round (the ground must not). Zero with no
## holes.
func bunker_face_dir(at: Vector2) -> Vector2:
	var best := INF
	var dir := Vector2.ZERO
	for dh in course.holes:
		if dh.tees.is_empty():
			continue
		var a: Vector2 = dh.tees[0]
		var g := _green_centre(dh.pin)
		var ab := g - a
		var t := clampf((at - a).dot(ab) / maxf(ab.length_squared(), 1.0), 0.0, 1.0)
		var dist := at.distance_to(a + ab * t)
		if dist < best:
			best = dist
			dir = (g - at).normalized()
	return dir


## The middle of the green nearest `p` (`p` itself with no greens).
func _green_centre(p: Vector2) -> Vector2:
	var best := INF
	var out := p
	for s in course.shapes:
		if not s.is_valid() or s.surface != Surface.Type.GREEN:
			continue
		var c := s.bounds().get_center()
		var d := c.distance_squared_to(p)
		if d < best:
			best = d
			out = c
	return out


## Applies `f(height, signed distance)` to the samples inside the shape (or
## within `outside` metres of it) that fall in `cells`.
## About half the width of a shape (its area over its perimeter): half a
## strip's width, a fair share of a pond's.
static func _half_width(s: CourseShape) -> float:
	var ol := s.outline()
	var area := 0.0
	var run := 0.0
	for i in ol.size():
		var a := ol[i]
		var b := ol[(i + 1) % ol.size()]
		area += a.cross(b)
		run += a.distance_to(b)
	return absf(area) * 0.5 / maxf(run, 1e-3)


func _shape_heights(s: CourseShape, cells: Rect2i, outside: float, f: Callable) -> void:
	var r := _cells_of(s.bounds().grow(outside + DesignedCourse.CELL)).intersection(cells)
	var cols := course.cols
	for j in range(r.position.y, r.end.y):
		for i in range(r.position.x, r.end.x):
			var p := course.sample_pos(i, j)
			var d := s.signed_distance(p)
			if d <= outside:
				_h[j * cols + i] = f.call(_h[j * cols + i], d)


## Surface colour and texture weights for each grid vertex in `cells`,
## averaged over a little cross of raster samples so edges blend.
func _vertex_surfaces(cells: Rect2i) -> void:
	var cols := course.cols
	var step := roundi(DesignedCourse.CELL / RES)
	var off := 2  # raster cells, 1 m
	var palette: Array[Color] = []
	var wts: Array[Vector2] = []
	for s in DesignedTerrain.COLORS.size():
		palette.append(surface_color(s))
		wts.append(surface_weights(s))
	palette.append(FIRST_CUT_COLOR)
	wts.append(Materials.terrain_weights(Surface.Type.ROUGH))
	palette.append(COLLAR_COLOR)
	wts.append(Materials.terrain_weights(Surface.Type.FRINGE))
	for j in range(cells.position.y, cells.end.y):
		var r := mini(j * step, _sh - 1)
		var row := r * _sw
		var row_d := maxi(r - off, 0) * _sw
		var row_u := mini(r + off, _sh - 1) * _sw
		for i in range(cells.position.x, cells.end.x):
			var c := mini(i * step, _sw - 1)
			var cl := maxi(c - off, 0)
			var cr := mini(c + off, _sw - 1)
			var s0 := _surf[row + c]
			var s1 := _surf[row + cl]
			var s2 := _surf[row + cr]
			var s3 := _surf[row_d + c]
			var s4 := _surf[row_u + c]
			var col: Color = (palette[s0] + palette[s1] + palette[s2] + palette[s3] + palette[s4]) * 0.2
			var k := j * cols + i
			_vp[k * 3] = col.r
			_vp[k * 3 + 1] = col.g
			_vp[k * 3 + 2] = col.b
			if not _tint.is_empty():
				col = _photo_tinted(col, s0, k)
			col.a = 1.0
			_vc[k] = col
			_vw[k] = (wts[s0] + wts[s1] + wts[s2] + wts[s3] + wts[s4]) * 0.2


## The course photo, softened and resampled to one colour per grid vertex.
func _make_tint() -> void:
	_tint = PackedByteArray()
	var photo := course.tint_image()
	if photo == null or course.cols < 2 or course.rows < 2:
		return
	var img: Image = photo.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	var cell := DesignedCourse.CELL * PHOTO_BLUR / 2.0
	img.resize(maxi(2, ceili(course.area.size.x / cell)), maxi(2, ceili(course.area.size.y / cell)), Image.INTERPOLATE_LANCZOS)
	img.resize(course.cols, course.rows, Image.INTERPOLATE_BILINEAR)
	# The photo's first pixel is the north-west corner, the grid's the
	# south-east (+x is west, +z north).
	img.flip_x()
	img.flip_y()
	_tint = img.get_data()


## The ground mesh's colour at grid vertex `k`: the photo's colour there,
## alpha 1, where the course has a photo to tint by (the shader tints each
## pixel by its own surface, terrain.gdshader surface_tint), else the
## surface colour with alpha 0.
func mesh_color(k: int) -> Color:
	if _tint.is_empty():
		return Color(_vp[k * 3], _vp[k * 3 + 1], _vp[k * 3 + 2], 0.0)
	var t := Color8(_tint[k * 3], _tint[k * 3 + 1], _tint[k * 3 + 2])
	t.a = 0.0 if t.get_luminance() < 0.1 else 1.0
	return t


## A surface colour moved toward the photo's colour at grid vertex `k`,
## keeping roughly the game's brightness. Deep shade, crowns and water in
## the photo are left out.
func _photo_tinted(col: Color, surface: int, k: int) -> Color:
	var amount: float = DesignedTerrain.PHOTO_TINT[Surface.Type.ROUGH if surface == FIRST_CUT_CODE else (Surface.Type.FRINGE if surface == COLLAR_CODE else surface)]
	if amount <= 0.0:
		return col
	var t := Color8(_tint[k * 3], _tint[k * 3 + 1], _tint[k * 3 + 2])
	var lt := t.get_luminance()
	if lt < 0.1:
		return col
	var real := t * clampf(col.get_luminance() / lt, 0.75, 1.35)
	return col.lerp(real, amount)


func _build_chunk(c: Vector2i) -> ArrayMesh:
	var cols := course.cols
	var i0 := c.x * CHUNK
	var j0 := c.y * CHUNK
	var i1 := mini(i0 + CHUNK, cols - 1)
	var j1 := mini(j0 + CHUNK, course.rows - 1)
	var nx := i1 - i0 + 1
	var nz := j1 - j0 + 1
	var verts := PackedVector3Array()
	verts.resize(nx * nz)
	var normals := PackedVector3Array()
	normals.resize(nx * nz)
	var colors := PackedColorArray()
	colors.resize(nx * nz)
	var weights := PackedVector2Array()
	weights.resize(nx * nz)
	var palette := PackedFloat32Array()
	palette.resize(nx * nz * 4)
	var cell := DesignedCourse.CELL
	var rows := course.rows
	var origin := course.area.position
	var tinted := not _tint.is_empty()
	# Written out (no calls per vertex): this loop runs for every vertex of
	# the course as a round loads, which in a browser was seconds.
	var vi := 0
	for j in nz:
		var gj := j0 + j
		var row := gj * cols
		var row_d := maxi(gj - 1, 0) * cols
		var row_u := mini(gj + 1, rows - 1) * cols
		for i in nx:
			var gi := i0 + i
			var k := row + gi
			var xz := origin + Vector2(gi, gj) * cell
			verts[vi] = Vector3(xz.x, _h[k], xz.y)
			normals[vi] = Vector3(_h[row + maxi(gi - 1, 0)] - _h[row + mini(gi + 1, cols - 1)], 2.0 * cell,
					_h[row_d + gi] - _h[row_u + gi]).normalized()
			var r := _vp[k * 3]
			var g := _vp[k * 3 + 1]
			var b := _vp[k * 3 + 2]
			colors[vi] = mesh_color(k) if tinted else Color(r, g, b, 0.0)
			weights[vi] = _vw[k]
			palette[vi * 4] = r
			palette[vi * 4 + 1] = g
			palette[vi * 4 + 2] = b
			vi += 1
	var indices := PackedInt32Array()
	indices.resize((nx - 1) * (nz - 1) * 6)
	var n := 0
	var has_pad := false
	var pad_cells := _pads.cell_pad
	var pad_cols := cols - 1
	for j in nz - 1:
		var pad_row := (j0 + j) * pad_cols + i0
		for i in nx - 1:
			if not pad_cells.is_empty() and pad_cells[pad_row + i] > 0:
				has_pad = true
				continue  # drawn by its tee pad's insert below
			var a := j * nx + i
			var cc := a + nx
			# Clockwise seen from above, which Godot treats as front-facing.
			indices[n] = a
			indices[n + 1] = a + 1
			indices[n + 2] = cc
			indices[n + 3] = a + 1
			indices[n + 4] = cc + 1
			indices[n + 5] = cc
			n += 6
	indices.resize(n)
	var uvs := _stripe_uvs(i0, j0, nx, nz) if not _across.is_empty() else PackedVector2Array()
	# Packed arrays are passed by value, so the pads' part comes back to be joined on.
	var extra := _pad_parts(Rect2i(i0, j0, nx - 1, nz - 1), verts.size())
	var grid := nx * nz
	verts.append_array(extra[0])
	normals.append_array(extra[1])
	colors.append_array(extra[2])
	weights.append_array(extra[3])
	palette.append_array(extra[4])
	uvs.append_array(extra[5])
	indices.append_array(extra[6])
	# A skirt hangs from the chunk's edges inside the course, so where a
	# neighbour is drawn at a coarser level (refine_lods) the gap between
	# them shows ground, not sky. It hangs well below the deepest a level
	# can be off; under a heightfield it is never seen otherwise.
	var low := INF
	var high := -INF
	for v in grid:
		low = minf(low, verts[v].y)
		high = maxf(high, verts[v].y)
	var drop := maxf(SKIRT_DROP, high - low) + SKIRT_MIN
	var n_chunks := chunk_count()
	var sides := [c.y > 0, c.y < n_chunks.y - 1, c.x > 0, c.x < n_chunks.x - 1]
	var skirt := verts.size()
	for k in _ring(nx, nz):
		verts.append(verts[k] - Vector3(0.0, drop, 0.0))
		normals.append(normals[k])
		colors.append(colors[k])
		weights.append(weights[k])
		for ch in 4:
			palette.append(palette[k * 4 + ch])
		if not uvs.is_empty():
			uvs.append(uvs[k])
	indices.append_array(_skirt_indices(_positions(nx, 1), _positions(nz, 1), nx, nz, skirt, sides))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV2] = weights
	arrays[Mesh.ARRAY_CUSTOM0] = palette
	if not _across.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, ARRAY_FLAGS)
	if LOD_ENABLED and not has_pad:
		_lod_queue[c] = {key = c, mesh = mesh, arrays = arrays, nx = nx, nz = nz, grid = grid, skirt = skirt, sides = sides, pads = extra[6]}
	return mesh


## Milliseconds a frame spent giving the ground its far detail levels.
const LOD_BUDGET_MS := 1.5


## Steps refine_lods() each frame until every chunk has its levels.
class LodRefiner extends Node:
	var terrain: DesignedTerrain
	var ground: Node3D  ## the chunks' parent (build_visual's root)
	var sun: DirectionalLight3D
	var _sun_tan := -1.0
	var _light := Vector2.ZERO  ## the way the sunlight ran when the casters were set
	var _known := 0  ## steepness entries when the casters were last set

	func _init(t: DesignedTerrain, root: Node3D) -> void:
		terrain = t
		ground = root
		name = "LodRefiner"
		if not t._lod_queue.is_empty():
			add_to_group("lod_refiner")

	func _process(_delta: float) -> void:
		if is_in_group("lod_refiner") and terrain.refine_lods(LOD_BUDGET_MS):
			remove_from_group("lod_refiner")
		_update_casters()

	## Ground that can't shade itself at the sun's height casts no sun
	## shadow (see SHADOW_SLOPE_MARGIN): most of a parkland course in the
	## afternoon, which was most of the shadow pass's draws.
	func _update_casters() -> void:
		if sun == null or not is_instance_valid(sun):
			sun = null
			for l: Node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
				if (l as DirectionalLight3D).shadow_enabled:
					sun = l
					break
			if sun == null:
				return
		var up := sun.global_transform.basis.z.y  # sin of the sun's height
		var height := clampf(up, 0.0, 1.0)
		var t := height / maxf(sqrt(1.0 - height * height), 1e-3)
		# The way the light runs over the ground (the light shines along -z).
		var run := -Vector2(sun.global_transform.basis.z.x, sun.global_transform.basis.z.z)
		var light := run.normalized() if run.length() > 1e-4 else Vector2.ZERO
		if absf(t - _sun_tan) < 0.005 and light.distance_to(_light) < 0.01 and terrain.steepness.size() == _known:
			return
		_sun_tan = t
		_light = light
		_known = terrain.steepness.size()
		for inst in ground.get_children():
			if not inst is MeshInstance3D or not inst.has_meta("chunk"):
				continue
			var steep: float = terrain.steepness.get(inst.get_meta("chunk"), INF)
			# Only the ground falling away from the sun counts.
			var fall: Variant = terrain.falls.get(inst.get_meta("chunk"))
			if fall != null and light != Vector2.ZERO:
				steep = minf(steep, DesignedTerrain.fall_toward(fall, light))
			(inst as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if DesignedTerrain.casts_sun_shadow(steep, t) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A heightfield only shades itself (or anything standing on it) where it
## falls away from the sun more steeply than the sun is high, so a chunk
## whose steepest slope (rise over run) is below the sun's (with this
## margin) needs no sun shadow pass. Its own slopes still darken by N.L.
const SHADOW_SLOPE_MARGIN := 0.8


static func casts_sun_shadow(steep: float, sun_tan: float) -> bool:
	return steep >= sun_tan * SHADOW_SLOPE_MARGIN


## The sun's height as rise over run, from the way its light travels
## (pointing down): the same `t` _update_casters works out from the sun.
static func sun_tan(sun_travel: Vector3) -> float:
	var down := -sun_travel.y
	var flat := Vector2(sun_travel.x, sun_travel.z).length()
	return down / maxf(flat, 1e-3)


## How far (metres) off the line of play the camera can stand and still see
## a shadow there: the flyover and a ball well off line.
const SHADOW_VIEW := 30.0
## And how far off the line the camera itself can be (flyover), so an
## object still within the shadow camera's reach of it counts.
const SHADOW_CAMERA_OFF := 60.0


## Whether a thing standing `distance` from the line of play, `height`
## tall, casts a real-time sun shadow: its shadow only reaches
## `height / sun_tan` along the ground (at most MAX_SLANT heights, as
## GroundShade stamps it), and only where the shadow camera reaches. Past
## that the baked ground shade carries its shadow, so the shadow pass
## skips it — most of a course's woods from most tees. Conservative on
## both counts: the camera looks at the ball, which can be SHADOW_VIEW
## off the line, and the camera itself SHADOW_CAMERA_OFF.
static func object_casts_sun_shadow(distance: float, height: float, sun_tan_value: float, shadow_distance: float) -> bool:
	if height <= 0.0 or distance < 0.0:
		return false
	var reach := minf(height / maxf(sun_tan_value, 0.05), GroundShade.MAX_SLANT * height)
	return distance <= reach + SHADOW_VIEW and distance <= shadow_distance + SHADOW_CAMERA_OFF


const ARRAY_FLAGS := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
## Chunks built but not yet given their coarser levels: Vector2i -> what
## refine_lods() needs.
var _lod_queue := {}
## Each refined chunk's steepest slope (rise over run, over a 2 m cell):
## Vector2i -> float. Chunks not in it always cast sun shadows.
var steepness := {}


## The steepest slope among the chunk's grid cells (rise over run).
static func _steepest(verts: PackedVector3Array, nx: int, nz: int) -> float:
	var out := 0.0
	var inv := 1.0 / DesignedCourse.CELL
	for j in nz - 1:
		var row := j * nx
		for i in nx - 1:
			var h := verts[row + i].y
			var gx := (verts[row + i + 1].y - h) * inv
			var gz := (verts[row + nx + i].y - h) * inv
			out = maxf(out, sqrt(gx * gx + gz * gz))
	return out


## Headings the ground's fall is measured along (_falls).
const FALL_DIRS := 16
## Below this slope (rise over run) a cell can't shade anything at any sun
## height the game uses (tan 4 degrees), so _falls skips it.
const FALL_MIN := 0.07


## How steeply the chunk's ground falls away along each of FALL_DIRS
## headings: entry k is the steepest drop (rise over run, over a 2 m cell)
## going toward heading k (angle TAU * k / FALL_DIRS from +x toward +z).
## Ground only shades itself or what stands on it where it falls away from
## the sun more steeply than the sun is high: a slope facing the sun, however
## steep, shades nothing.
static func _falls(verts: PackedVector3Array, nx: int, nz: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(FALL_DIRS)
	out.fill(0.0)
	var dirs: Array[Vector2] = []
	for k in FALL_DIRS:
		var a := TAU * k / FALL_DIRS
		dirs.append(Vector2(cos(a), sin(a)))
	var inv := 1.0 / DesignedCourse.CELL
	var min2 := FALL_MIN * FALL_MIN
	for j in nz - 1:
		var row := j * nx
		for i in nx - 1:
			var h := verts[row + i].y
			var gx := (verts[row + i + 1].y - h) * inv
			var gz := (verts[row + nx + i].y - h) * inv
			if gx * gx + gz * gz < min2:
				continue
			for k in FALL_DIRS:
				out[k] = maxf(out[k], -(gx * dirs[k].x + gz * dirs[k].y))
	return out


## The steepest fall in `falls` (see _falls) along the way the sunlight
## runs, `light` (x, z, unit length): the two nearest headings' worst,
## grown for the angle between them (the fall along a heading between two
## measured ones is at most that over cos of half the gap).
static func fall_toward(falls: PackedFloat32Array, light: Vector2) -> float:
	var a := fposmod(atan2(light.y, light.x), TAU) / TAU * FALL_DIRS
	var k0 := int(floor(a)) % FALL_DIRS
	var k1 := (k0 + 1) % FALL_DIRS
	return maxf(falls[k0], falls[k1]) / cos(PI / FALL_DIRS)


## Each refined chunk's falls (_falls): Vector2i -> PackedFloat32Array.
var falls := {}


## The switch errors (m) of each chunk's coarser levels, finest first, once
## refine_lods() has given it them: Vector2i -> PackedFloat32Array.
var lod_keys := {}


## Gives built chunks their coarser detail levels for far ground, for about
## `budget_ms` a call (at least one chunk), so a course loads no slower:
## measuring a chunk takes a few milliseconds of script. Called each frame
## by the terrain's node (build_visual). True when none are left.
func refine_lods(budget_ms: float) -> bool:
	var start := Time.get_ticks_usec()
	while not _lod_queue.is_empty():
		var c: Vector2i = _lod_queue.keys()[0]
		var job: Dictionary = _lod_queue[c]
		_lod_queue.erase(c)
		if _meshes.get(c) == job.mesh:  # not rebuilt since
			_add_lods(job)
		if Time.get_ticks_usec() - start > budget_ms * 1000.0:
			break
	return _lod_queue.is_empty()


func _add_lods(job: Dictionary) -> void:
	var arrays: Array = job.arrays
	var nx: int = job.nx
	var nz: int = job.nz
	var grid: int = job.grid
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var weights: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var palette: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	steepness[job.key] = _steepest(verts, nx, nz)
	falls[job.key] = _falls(verts, nx, nz)
	var steps := _lod_errors(verts.slice(0, grid), colors.slice(0, grid), weights.slice(0, grid), palette.slice(0, grid * 4), uvs.slice(0, grid), nx, nz)
	if steps.is_empty():
		return
	var lods := {}
	var last_key := 0.0
	for st: Array in steps:
		var step: int = st[0]
		var key := maxf(float(st[1]), last_key * 1.01 + 0.001)
		last_key = key
		var xs := _positions(nx, step)
		var zs := _positions(nz, step)
		var lod := _grid_indices(xs, zs, nx)
		lod.append_array(job.pads)
		lod.append_array(_skirt_indices(xs, zs, nx, nz, job.skirt, job.sides))
		lods[key] = lod
	lod_keys[job.key] = PackedFloat32Array(lods.keys())
	var mesh: ArrayMesh = job.mesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, ARRAY_FLAGS)


## Coarser detail levels for far ground (each a coarser index list over the
## same vertices, which the renderer picks by distance: Godot's mesh LOD).
## A level is kept only where it can't be told apart once the renderer
## switches to it: it switches when the level's largest height error
## (metres) is under about a pixel on screen (mesh_lod_threshold, raised
## a little on the low tiers), and where the chunk's colours, surface
## weights or mowing stripes vary at all, the error counts as a fraction
## of the coarser cell instead, so painted detail stays sharp until it is
## far smaller than a pixel. Returns [[step, error], ...], finest first.
const LOD_ENABLED := true
static var LOD_STEPS := [2, 4, 8]
## Below this, two vertices' colours, weights or stripe UVs count as the same.
const LOD_ATTRIBUTE_TOLERANCE := 0.01
## Where they vary, the error a level counts is this share of its cell.
const LOD_ATTRIBUTE_SHARE := 0.5
## How far a skirt hangs below the chunk's lowest point (m): at least
## SKIRT_DROP, or the chunk's whole rise if more, plus SKIRT_MIN.
const SKIRT_DROP := 4.0
const SKIRT_MIN := 0.3
## Per side (first row, last row, first column, last column): which
## winding of a skirt quad faces out of the chunk.
static var SKIRT_WINDING := [true, false, false, true]


func _lod_errors(verts: PackedVector3Array, colors: PackedColorArray, weights: PackedVector2Array, palette: PackedFloat32Array, uvs: PackedVector2Array, nx: int, nz: int) -> Array:
	var out := []
	var plain := _uniform(colors, weights, palette)
	var hs := PackedFloat32Array()
	hs.resize(nx * nz)
	var low := INF
	var high := -INF
	for v in nx * nz:
		var y := verts[v].y
		hs[v] = y
		low = minf(low, y)
		high = maxf(high, y)
	var us := PackedFloat32Array()
	var vs := PackedFloat32Array()
	if plain and not uvs.is_empty():
		us.resize(nx * nz)
		vs.resize(nx * nz)
		for v in nx * nz:
			us[v] = uvs[v].x
			vs[v] = uvs[v].y
	# Each level's triangles are made of the next finer level's (the same
	# diagonals), so its error is at most its error at the finer level's
	# vertices plus the finer level's own error: a quarter of the work of
	# measuring every vertex. Chunks cut short at the course's edge are
	# measured at every vertex.
	var nested: bool = (nx - 1) % int(DesignedTerrain.LOD_STEPS[-1]) == 0 and (nz - 1) % int(DesignedTerrain.LOD_STEPS[-1]) == 0
	var finer := 1
	var finer_err := 0.0
	var finer_uv := 0.0
	for step: int in DesignedTerrain.LOD_STEPS:
		if step >= nx - 1 or step >= nz - 1:
			break
		var share := step * DesignedCourse.CELL * LOD_ATTRIBUTE_SHARE
		if not plain and high - low <= share:
			# Painted ground: the cell share counts, and no height error
			# can be larger than the chunk's whole rise.
			out.append([step, share])
			finer = step
			finer_err = high - low
			continue
		var at := finer if nested else 1
		var err := finer_err + _level_error(hs, nx, nz, step, at)
		var uv_err := 0.0
		if not us.is_empty():
			uv_err = finer_uv + maxf(_level_error(us, nx, nz, step, at), _level_error(vs, nx, nz, step, at))
		if not plain or uv_err > LOD_ATTRIBUTE_TOLERANCE:
			err = maxf(err, share)
		out.append([step, err])
		finer = step
		finer_err = err
		finer_uv = uv_err
	return out


## The largest difference between `values` (one per grid vertex) and the
## level of `step` drawn over them, looked at on the vertices every `at`.
static func _level_error(values: PackedFloat32Array, nx: int, nz: int, step: int, at: int) -> float:
	var xs := _positions(nx, step)
	var zs := _positions(nz, step)
	var err := 0.0
	for l in zs.size() - 1:
		var z0 := zs[l]
		var z1 := zs[l + 1]
		var dz := 1.0 / (z1 - z0)
		for k in xs.size() - 1:
			var x0 := xs[k]
			var x1 := xs[k + 1]
			var dx := 1.0 / (x1 - x0)
			var ha := values[z0 * nx + x0]
			var hb := values[z0 * nx + x1]
			var hc := values[z1 * nx + x0]
			var hd := values[z1 * nx + x1]
			for j in range(z0, z1 + 1, at):
				var fz := (j - z0) * dz
				var row := j * nx
				for i in range(x0, x1 + 1, at):
					var fx := (i - x0) * dx
					var h := ha + (hb - ha) * fx + (hc - ha) * fz if fx + fz <= 1.0 else hd + (hc - hd) * (1.0 - fx) + (hb - hd) * (1.0 - fz)
					var e := absf(h - values[row + i])
					if e > err:
						err = e
	return err


## True when every vertex of the chunk has the same colour, surface weights
## and surface colour (open rough and the land round the course).
static func _uniform(colors: PackedColorArray, weights: PackedVector2Array, palette: PackedFloat32Array) -> bool:
	var t := LOD_ATTRIBUTE_TOLERANCE
	var c0 := colors[0]
	var w0 := weights[0]
	for v in colors.size():
		var c := colors[v]
		if absf(c.r - c0.r) > t or absf(c.g - c0.g) > t or absf(c.b - c0.b) > t:
			return false
		var w := weights[v]
		if absf(w.x - w0.x) > t or absf(w.y - w0.y) > t:
			return false
		for ch in 3:
			if absf(palette[v * 4 + ch] - palette[ch]) > t:
				return false
	return true


## Grid positions 0, step, 2 step... along a side of `n` vertices, always
## ending on the last.
static func _positions(n: int, step: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var i := 0
	while i < n - 1:
		out.append(i)
		i += step
	out.append(n - 1)
	return out


## The grid's triangles over the vertices at columns `xs` and rows `zs`
## (no tee pad cells: chunks with pads have no coarser levels).
static func _grid_indices(xs: PackedInt32Array, zs: PackedInt32Array, nx: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize((xs.size() - 1) * (zs.size() - 1) * 6)
	var n := 0
	for l in zs.size() - 1:
		for k in xs.size() - 1:
			var a := zs[l] * nx + xs[k]
			var b := zs[l] * nx + xs[k + 1]
			var c := zs[l + 1] * nx + xs[k]
			var d := zs[l + 1] * nx + xs[k + 1]
			out[n] = a
			out[n + 1] = b
			out[n + 2] = c
			out[n + 3] = b
			out[n + 4] = d
			out[n + 5] = c
			n += 6
	return out


## The grid vertices round the chunk's edge, in the order their skirt
## vertices are added: the first row, the last row, the first column, the
## last column (corners twice).
static func _ring(nx: int, nz: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in nx:
		out.append(i)
	for i in nx:
		out.append((nz - 1) * nx + i)
	for j in nz:
		out.append(j * nx)
	for j in nz:
		out.append(j * nx + nx - 1)
	return out


## Skirt quads under the edge vertices at `xs` and `zs`, facing out of the
## chunk, on the `wanted` sides (_ring's order; none on the course's edge). `base` is the first skirt vertex (_ring's
## order).
static func _skirt_indices(xs: PackedInt32Array, zs: PackedInt32Array, nx: int, nz: int, base: int, wanted: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var side_out := DesignedTerrain.SKIRT_WINDING
	var sides := [
		[xs, 0, func(i: int) -> int: return i, base],
		[xs, 0, func(i: int) -> int: return (nz - 1) * nx + i, base + nx],
		[zs, 0, func(j: int) -> int: return j * nx, base + 2 * nx],
		[zs, 0, func(j: int) -> int: return j * nx + nx - 1, base + 2 * nx + nz],
	]
	for side_index in sides.size():
		if not wanted[side_index]:
			continue
		var side: Array = sides[side_index]
		var at: PackedInt32Array = side[0]
		var top: Callable = side[2]
		var low: int = side[3]
		for k in at.size() - 1:
			var p := at[k]
			var q := at[k + 1]
			var t0: int = top.call(p)
			var t1: int = top.call(q)
			var b0 := low + p
			var b1 := low + q
			# Facing out of the chunk: a gap is seen from the neighbour's side.
			if side_out[side_index]:
				out.append_array([t0, b0, t1, t1, b0, b1])
			else:
				out.append_array([t0, t1, b0, t1, b1, b0])
	return out


## The tee pad triangles whose middles fall in the chunk's `cells`, with
## their vertices' colours and weights blended from the grid's: [vertices,
## normals, colours, weights, palette, stripe UVs, indices], the indices
## counting from `base`.
func _pad_parts(cells: Rect2i, base: int) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var weights := PackedVector2Array()
	var palette := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var o := course.area.position
	var cell := DesignedCourse.CELL
	var world := Rect2(o + Vector2(cells.position) * cell, Vector2(cells.size) * cell)
	for pad in _pads.pads:
		if not pad.cells.intersects(cells):
			continue
		var remap := PackedInt32Array()
		remap.resize(pad.points.size())
		remap.fill(-1)
		for t in range(0, pad.tris.size(), 3):
			var mid := (pad.points[pad.tris[t]] + pad.points[pad.tris[t + 1]] + pad.points[pad.tris[t + 2]]) / 3.0
			if not world.has_point(mid):
				continue
			for e in 3:
				var v := pad.tris[t + e]
				if remap[v] < 0:
					remap[v] = base + verts.size()
					var p := pad.points[v]
					verts.append(Vector3(p.x, pad.heights[v], p.y))
					normals.append(pad.normals[v])
					var b := _blended(p)
					colors.append(b[0])
					weights.append(b[1])
					palette.append_array(b[2])
					if not _across.is_empty():
						uvs.append(_stripe_uv(p))
				indices.append(remap[v])
	return [verts, normals, colors, weights, palette, uvs, indices]


## Grid colour, weights and palette (RGBA) at `p`, bilinear between the vertices.
func _blended(p: Vector2) -> Array:
	var cols := course.cols
	var u := clampf((p.x - course.area.position.x) / DesignedCourse.CELL, 0.0, cols - 1.001)
	var v := clampf((p.y - course.area.position.y) / DesignedCourse.CELL, 0.0, course.rows - 1.001)
	var i := int(u)
	var j := int(v)
	var fu := u - i
	var fv := v - j
	var k := j * cols + i
	var ks := PackedInt32Array([k, k + 1, k + cols, k + cols + 1])
	var ws := PackedFloat32Array([(1.0 - fu) * (1.0 - fv), fu * (1.0 - fv), (1.0 - fu) * fv, fu * fv])
	var col := Color(0, 0, 0, 0)
	var wt := Vector2.ZERO
	var pal := Vector3.ZERO
	for q in 4:
		var kq := ks[q]
		var w := ws[q]
		col += mesh_color(kq) * w
		wt += _vw[kq] * w
		pal += Vector3(_vp[kq * 3], _vp[kq * 3 + 1], _vp[kq * 3 + 2]) * w
	return [col, wt, PackedFloat32Array([pal.x, pal.y, pal.z, 0.0])]


## Which hole each OWNER_CELL square of the course is nearest (by its line
## from the back tee through the aim points to the pin), and the direction
## across each hole, for stripes mown along it. Hole boundaries fall in the
## rough between holes, where nothing is striped.
const OWNER_CELL := 8.0


func _make_owners() -> void:
	_across.clear()
	_pins.clear()
	_hole_tees.clear()
	_owner = PackedByteArray()
	var lines: Array[PackedVector2Array] = []
	for dh in course.holes:
		if dh.tees.is_empty():
			continue
		var line := PackedVector2Array([dh.tees[0]])
		line.append_array(dh.route)
		line.append(dh.pin)
		var dir := dh.pin - dh.tees[0]
		if dir.length() < 1.0 or lines.size() >= 255:
			continue
		lines.append(line)
		_across.append(dir.normalized().orthogonal())
		_pins.append(dh.pin)
		_hole_tees.append(PackedVector2Array(dh.tees))
	if lines.is_empty():
		return
	var a := course.area
	_owner_cols = ceili(a.size.x / OWNER_CELL) + 1
	var rows := ceili(a.size.y / OWNER_CELL) + 1
	_owner.resize(_owner_cols * rows)
	for j in rows:
		for i in _owner_cols:
			var p := a.position + Vector2(i, j) * OWNER_CELL
			var best := INF
			var who := 0
			for h in lines.size():
				var line := lines[h]
				for k in range(1, line.size()):
					var d := p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, line[k - 1], line[k]))
					if d < best:
						best = d
						who = h
			_owner[j * _owner_cols + i] = who


## Per vertex: metres across its hole (UV.x) and -1 (UV.y), which the
## terrain shader reads as "stripe along the hole".
func _stripe_uvs(i0: int, j0: int, nx: int, nz: int) -> PackedVector2Array:
	var uvs := PackedVector2Array()
	uvs.resize(nx * nz)
	if not is_nan(_sea):
		# By the sea the surface also depends on the height (surface_at).
		for j in nz:
			for i in nx:
				uvs[j * nx + i] = _stripe_uv(course.sample_pos(i0 + i, j0 + j))
		return uvs
	# _stripe_uv written out for the grid (no calls per vertex: this runs
	# for every vertex of the course as a round loads).
	var a := course.area
	var rows := _owner.size() / _owner_cols
	var vi := 0
	for j in nz:
		for i in nx:
			var p := a.position + Vector2(i0 + i, j0 + j) * DesignedCourse.CELL
			var oi := clampi(roundi((p.x - a.position.x) / OWNER_CELL), 0, _owner_cols - 1)
			var oj := clampi(roundi((p.y - a.position.y) / OWNER_CELL), 0, rows - 1)
			var who := _owner[oj * _owner_cols + oi]
			var s := Surface.Type.OUT_OF_BOUNDS
			if a.has_point(p):
				var raw := _surf[mini(int((p.y - a.position.y) / RES), _sh - 1) * _sw + mini(int((p.x - a.position.x) / RES), _sw - 1)]
				s = Surface.Type.ROUGH if raw == FIRST_CUT_CODE else (Surface.Type.FRINGE if raw == COLLAR_CODE else raw)
			if s == Surface.Type.GREEN or s == Surface.Type.FRINGE or s == Surface.Type.FAIRWAY:
				var best := INF
				var near := -1
				for h in _pins.size():
					var d := p.distance_squared_to(_pins[h])
					if d < best:
						best = d
						near = h
				if near >= 0 and (s != Surface.Type.FAIRWAY or best < APPROACH_REACH * APPROACH_REACH):
					who = near
			elif s == Surface.Type.TEE:
				var best := INF
				for h in _hole_tees.size():
					for t in _hole_tees[h]:
						var d := p.distance_squared_to(t)
						if d < best:
							best = d
							who = h
			uvs[vi] = Vector2(_across[who].dot(p), -1.0)
			vi += 1
	return uvs


func _stripe_uv(p: Vector2) -> Vector2:
	var a := course.area
	var rows := _owner.size() / _owner_cols
	var oi := clampi(roundi((p.x - a.position.x) / OWNER_CELL), 0, _owner_cols - 1)
	var oj := clampi(roundi((p.y - a.position.y) / OWNER_CELL), 0, rows - 1)
	var who := _owner[oj * _owner_cols + oi]
	# Greens, their collars and approaches, and tees are striped for their
	# own hole even where another hole's line passes nearer (the next tee
	# beside a green), so the stripe direction never changes across them;
	# where it did, the 8 m owner squares showed as blocks of moire.
	var s := surface_at(p.x, p.y)
	if s == Surface.Type.GREEN or s == Surface.Type.FRINGE or s == Surface.Type.FAIRWAY:
		var best := INF
		var near := -1
		for h in _pins.size():
			var d := p.distance_squared_to(_pins[h])
			if d < best:
				best = d
				near = h
		if near >= 0 and (s != Surface.Type.FAIRWAY or best < APPROACH_REACH * APPROACH_REACH):
			who = near
	elif s == Surface.Type.TEE:
		var best := INF
		for h in _hole_tees.size():
			for t in _hole_tees[h]:
				var d := p.distance_squared_to(t)
				if d < best:
					best = d
					who = h
	return Vector2(_across[who].dot(p), -1.0)
