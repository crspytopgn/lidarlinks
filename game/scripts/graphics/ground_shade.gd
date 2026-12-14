class_name GroundShade
extends RefCounted
## Baked tree shadows and ambient occlusion on the ground, once per hole.
## Billboards and impostors cast no real-time shadows, and the real-time
## ones stop at the shadow distance, so every tree, bush, rock and model
## near the hole stamps a soft shadow (along the sun) and a soft dark patch
## at its foot (AO) into one top-down map. The stamps are drawn on the GPU:
## one MultiMesh of soft ellipses multiplied into a white off-screen
## viewport, read back once. The terrain and grass shaders darken the ground
## by it through global uniforms: R is the sun shadow, G the AO.
##
## The sun shadow fades out inside `ground_shade_near` of the camera, where
## the full 3D trees cast real ones. Headless runs render nothing and keep
## the ground unshaded.
##
## Under the stamps goes the ground's own shade (terrain_shade_bake): the
## hole's heights are sampled on a coarse grid, and a GPU pass looks from
## every sample towards the sun for a hill in the way (B, faded in past
## `ground_terrain_near`, the real-time shadow's reach) and round about for
## how much sky the land leaves open (into G). So far hills shade each other
## and hollows and valleys read deeper at any distance, while the real-time
## shadow map only has to cover the ground near the camera.

const STAMP_SHADER := preload("res://shaders/ground_shade_stamp.gdshader")
const TERRAIN_BAKE_SHADER := preload("res://shaders/terrain_shade_bake.gdshader")
const TERRAIN_LAYER_SHADER := preload("res://shaders/terrain_shade_layer.gdshader")
## The hill shade's height grid: samples at least this many metres apart,
## and at most TERRAIN_GRID along the longer side.
const TERRAIN_TEXEL := 2.5
const TERRAIN_GRID := 320
## Milliseconds of height sampling a frame, so the bake never stalls one.
const HEIGHT_BUDGET_MS := 3.0
const MARGIN := 250.0  ## metres around the hole's tee, route and pin
const MAX_PIXELS := 1536
const MIN_TEXEL := 0.5  ## metres per pixel at most this fine
const SHADOW := 0.45  ## how much of the light a crown's shadow takes
const AO := 0.3
## Sky a broadleaf or pine crown shuts out of the ground beneath it. Under a
## real crown only the sky through its gaps lights the grass, so the ground
## there reads a dark green even where the sun's shadow falls elsewhere.
const CROWN_AO := 0.5
const MAX_SLANT := 3.0  ## longest shadow per metre of height (low sun)
const CASTER_SIZE := 7  ## floats per caster, see stamps()
const FOOTPRINT_SIZE := 7  ## floats per footprint, see footprint_stamps()
const STAMP_SIZE := 8  ## floats per stamp, see stamps()
const SHAPE_CELL := 64  ## pixels per shadow shape in the atlas
const SHAPE_COLUMNS := 16

static var _atlas: ImageTexture
static var _atlas_of: Array = []  ## the shapes _atlas was built from
static var _atlas_of_objects: Array = []  ## and the footprints

static var _generation := 0
## The map on the ground now (null before the first bake).
static var map: ImageTexture
## Whether bakes carry the hill shade (terrain_layer); off for comparisons.
static var terrain_enabled := true
## What the shade on the ground now is (see _key_for): a bake that matches
## it is skipped, so a hole re-started or a relight with the sun unmoved
## costs nothing.
static var _last_key := ""
## The last hill shade's height grid and its key (terrain, rect, grid).
static var _heights_key := ""
static var _heights: Image
## The last hill shade layer and its key (heights key and sun).
static var _layer_key := ""
static var _layer: ImageTexture


## The bake's longest side in pixels, by quality: the full 1536 at High
## and Ultra, 1024 below — a third fewer texels to read back, and the
## shade is soft blobs, so a 0.9 m texel instead of a 0.6 m one.
static func max_pixels_for(quality: int) -> int:
	return MAX_PIXELS if quality >= GraphicsSettings.Quality.HIGH else 1024


## A checksum of `values` (the stamps' inputs): the size and a mix of
## every value, so any caster or footprint that moves changes the key.
static func _checksum(values: PackedFloat32Array) -> int:
	var h := values.size()
	for v in values:
		h = (h * 31 + int(v * 100.0)) & 0x7fffffff
	return h


## What a bake of `hole` (number `hole_number`, objects `objects_id`) over
## `rect` under `sun_travel` at `max_pixels` would put on the ground: two
## bakes with the same key are the same shade.
static func _key_for(hole_number: int, objects_id: int, rect: Rect2, sun_travel: Vector3, max_pixels: int, casters: PackedFloat32Array, footprints: PackedFloat32Array) -> String:
	return "%d|%d|%.1f,%.1f,%.1f,%.1f|%.2f,%.2f,%.2f|%d|%d|%d" % [hole_number, objects_id,
			rect.position.x, rect.position.y, rect.size.x, rect.size.y,
			sun_travel.x, sun_travel.y, sun_travel.z, max_pixels, _checksum(casters), _checksum(footprints)]


## The part of the course to bake for `hole`: its tee, route and pin with
## MARGIN around them.
static func hole_rect(hole: HoleData) -> Rect2:
	var r := Rect2(Vector2(hole.tee.x, hole.tee.z), Vector2.ZERO)
	for p in hole.route:
		r = r.expand(p)
	r = r.expand(Vector2(hole.pin.x, hole.pin.z))
	return r.grow(MARGIN)


## The stamps of the shadow casters `casters` (per caster: base x, y, z,
## crown bottom and top above the base, crown radius, shadow shape or -1,
## as from CourseObjects.shade_casters) for a sun shining along
## `sun_travel` (the way its light goes, pointing down). Per stamp: centre
## x, z, half length along the shadow, half width, the shadow's direction
## (radians about +y), how dark in R and in G, and the shadow shape (a
## cell of the shape atlas, see shape_atlas) or -1 for a soft ellipse.
static func stamps(casters: PackedFloat32Array, sun_travel: Vector3) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	@warning_ignore("integer_division")
	var n := casters.size() / CASTER_SIZE
	var down := maxf(-sun_travel.y, 0.05)
	var slant := Vector2(sun_travel.x, sun_travel.z) / down  # ground offset per metre of height
	if slant.length() > MAX_SLANT:
		slant = slant.normalized() * MAX_SLANT
	var angle := atan2(slant.x, slant.y)
	out.resize(n * 2 * STAMP_SIZE)
	var o := 0
	for i in n:
		var c := CASTER_SIZE * i
		var x := casters[c]
		var z := casters[c + 2]
		var bottom := casters[c + 3]
		var top := casters[c + 4]
		var r := casters[c + 5]
		var shape := casters[c + 6]
		var mid := slant * (bottom + top) * 0.5
		var values := [
			# Shadow of the crown, stretched along the sun.
			x + mid.x, z + mid.y, r + slant.length() * (top - bottom) * 0.5, r, angle, SHADOW, 0.0, shape,
			# Occlusion at the foot.
			x, z, r * 1.3, r * 1.3, 0.0, 0.0, CROWN_AO, -1.0,
		]
		for v in values:
			out[o] = v
			o += 1
	return out


## The stamps of 3D objects' own footprints (per footprint: middle x, z,
## half size along its x and z, turn about +y, height, and its cell in the
## shape atlas, as from CourseObjects.shade_footprints with the cell moved
## past the billboard shapes): the footprint itself darkens the ground at
## its foot (AO), and the same shape, moved along the sun by half the
## object's height, stands in for its shadow.
static func footprint_stamps(footprints: PackedFloat32Array, sun_travel: Vector3) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	@warning_ignore("integer_division")
	var n := footprints.size() / FOOTPRINT_SIZE
	var down := maxf(-sun_travel.y, 0.05)
	var slant := Vector2(sun_travel.x, sun_travel.z) / down
	if slant.length() > MAX_SLANT:
		slant = slant.normalized() * MAX_SLANT
	out.resize(n * 2 * STAMP_SIZE)
	var o := 0
	for i in n:
		var f := FOOTPRINT_SIZE * i
		var shift := slant * footprints[f + 5] * 0.5
		var values := [
			footprints[f] + shift.x, footprints[f + 1] + shift.y, footprints[f + 3], footprints[f + 2],
			footprints[f + 4], SHADOW, 0.0, footprints[f + 6],
			footprints[f], footprints[f + 1], footprints[f + 3], footprints[f + 2], footprints[f + 4], 0.0, AO * 1.5,
			footprints[f + 6],
		]
		for v in values:
			out[o] = v
			o += 1
	return out


## Bakes the map for `hole` and points the shaders at it. Call after the
## hole's objects are built; a newer call wins over one still baking. A
## bake that matches the shade already on the ground (same hole, sun,
## objects and size) is skipped: a hole re-started, or a relight with the
## sun unmoved, costs nothing. The bake starts a few frames past the hole
## change, so the hole change never waits on it; the GPU readback itself
## is still synchronous (GDScript has no async readback), it just lands
## after the flyover has started, and the key is only recorded once the
## new texture is actually showing, so a bake cut short by a newer one
## is retried rather than skipped as done.
static func bake(hole: HoleData, objects: CourseObjects, sun_travel: Vector3, max_pixels := MAX_PIXELS) -> void:
	_in_flight += 1
	await _bake(hole, objects, sun_travel, max_pixels)
	_in_flight -= 1


## Bakes running (each a few frames of height sampling and an off-screen
## viewport or two).
static var _in_flight := 0


## Whether a bake is still on its way: its off-screen viewports hold video
## memory until it lands (the render check waits it out, as its numbers
## read 980 to 1046 MB by how far the bake had got).
static func baking() -> bool:
	return _in_flight > 0


static func _bake(hole: HoleData, objects: CourseObjects, sun_travel: Vector3, max_pixels: int) -> void:
	_generation += 1
	var generation := _generation
	if DisplayServer.get_name() == "headless":
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var rect := hole_rect(hole)
	var casters := objects.shade_casters(rect) if objects != null else PackedFloat32Array()
	casters.append_array(placed_casters(hole))
	var footprints := objects.shade_footprints(rect) if objects != null else PackedFloat32Array()
	var terrain := hole.terrain
	if casters.is_empty() and footprints.is_empty() and terrain == null:
		clear()
		return
	var key := _key_for(hole.number, objects.get_instance_id() if objects != null else 0, rect, sun_travel, max_pixels, casters, footprints) \
			+ "|%d" % (terrain.get_instance_id() if terrain != null else 0)
	if key == _last_key:
		return  # already baked and still showing
	clear()
	var layer: ImageTexture = null
	if terrain != null and terrain_enabled:
		layer = await terrain_layer(terrain, rect, sun_travel, generation, max_pixels)
		if generation != _generation:
			return
	var texel := maxf(MIN_TEXEL, maxf(rect.size.x, rect.size.y) / max_pixels)
	var size := Vector2i(ceili(rect.size.x / texel), ceili(rect.size.y / texel))
	var vp := SubViewport.new()
	vp.name = "GroundShadeBake"
	vp.own_world_3d = true
	vp.size = size
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = size.y * texel
	cam.near = 1.0
	cam.far = 20.0
	# Looking straight down with +x to the right and +z down the image.
	cam.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(rect.get_center().x, 10.0, rect.get_center().y))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.WHITE
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam.environment = env
	vp.add_child(cam)
	var mi := MultiMeshInstance3D.new()
	var st := stamps(casters, sun_travel)
	if objects != null:
		var first := CourseObjects.shadow_shapes.size()
		for k in range(6, footprints.size(), FOOTPRINT_SIZE):
			footprints[k] += first
		st.append_array(footprint_stamps(footprints, sun_travel))
	mi.multimesh = _stamp_multimesh(st, shape_atlas(CourseObjects.shadow_shapes, CourseObjects.object_shapes))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vp.add_child(mi)
	if layer != null:
		# Multiplied in like the stamps.
		vp.add_child(_rect_quad(rect, TERRAIN_LAYER_SHADER, {"shade": layer}))
	tree.root.add_child.call_deferred(vp)
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if generation != _generation or img == null or img.is_empty():
		return
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	map = ImageTexture.create_from_image(img)
	RenderingServer.global_shader_parameter_set("ground_shade", map)
	RenderingServer.global_shader_parameter_set("ground_shade_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	_last_key = key  # only now is this shade the one on the ground


## The hill shade for `rect` of `terrain` under a sun shining along
## `sun_travel`: G the open sky, B the hill shadow, R white (see
## terrain_shade_bake). The heights are sampled a few milliseconds a frame;
## null when a newer bake (`generation`) took over meanwhile, or headless.
static func terrain_layer(terrain: CourseTerrain, rect: Rect2, sun_travel: Vector3, generation: int, max_pixels := MAX_PIXELS) -> ImageTexture:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or DisplayServer.get_name() == "headless":
		return null
	var grid := terrain_grid(rect)
	var hkey := "%d|%s|%s" % [terrain.get_instance_id(), rect, grid]
	var out_size := terrain_bake_size(grid, max_pixels)
	var lkey := "%s|%.3f,%.3f,%.3f|%s" % [hkey, sun_travel.x, sun_travel.y, sun_travel.z, out_size]
	if lkey == _layer_key and _layer != null:
		return _layer
	if hkey != _heights_key or _heights == null:
		var img: Image = await sample_heights(terrain, rect, grid, generation)
		if img == null:
			return null
		_heights = img
		_heights_key = hkey
	var towards := -Vector2(sun_travel.x, sun_travel.z)
	var flat := towards.length()
	var params := {
		"heights": ImageTexture.create_from_image(_heights),
		"rect": Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y),
		"grid": Vector2(grid),
		"sun_dir": towards / flat if flat > 1e-4 else Vector2(0.0, 1.0),
		"sun_tan": clampf(-sun_travel.y / maxf(flat, 1e-3), 0.0, 50.0),
	}
	var vp := _bake_viewport("TerrainShadeBake", rect, out_size)
	vp.add_child(_rect_quad(rect, TERRAIN_BAKE_SHADER, params))
	tree.root.add_child.call_deferred(vp)
	for i in 3:
		await RenderingServer.frame_post_draw
	var out := vp.get_texture().get_image()
	vp.queue_free()
	if generation != _generation or out == null or out.is_empty():
		return null
	out.convert(Image.FORMAT_RGB8)
	_layer = ImageTexture.create_from_image(out)
	_layer_key = lkey
	return _layer


## The hill shade is drawn this many pixels to a height sample (at most
## `max_pixels` along the longer side). One pixel a sample made each hill
## shadow's edge a row of 2.5 m blocks that the map's filtering turned into
## stairs across the fairway (2026-12-14); finer pixels look between the
## samples (the bake reads the heights bilinearly), so the edge follows
## the ground's shape.
const TERRAIN_SUPERSAMPLE := 4


## The hill shade bake's size in pixels for a height `grid`.
static func terrain_bake_size(grid: Vector2i, max_pixels: int) -> Vector2i:
	var scale := minf(float(TERRAIN_SUPERSAMPLE), float(max_pixels) / maxi(grid.x, grid.y))
	scale = maxf(scale, 1.0)
	return Vector2i(maxi(roundi(grid.x * scale), 2), maxi(roundi(grid.y * scale), 2))


## The hill shade's grid of height samples over `rect`: TERRAIN_TEXEL
## apart, or fewer to keep within TERRAIN_GRID along the longer side.
static func terrain_grid(rect: Rect2) -> Vector2i:
	var texel := maxf(TERRAIN_TEXEL, maxf(rect.size.x, rect.size.y) / TERRAIN_GRID)
	return Vector2i(maxi(ceili(rect.size.x / texel), 2), maxi(ceili(rect.size.y / texel), 2))


## `terrain`'s heights over `rect` on a `grid` of samples, one in the
## middle of each cell, as a float image, HEIGHT_BUDGET_MS a frame. Null
## if a newer bake (`generation`) takes over meanwhile.
static func sample_heights(terrain: CourseTerrain, rect: Rect2, grid: Vector2i, generation: int) -> Image:
	var tree := Engine.get_main_loop() as SceneTree
	var data := PackedFloat32Array()
	data.resize(grid.x * grid.y)
	var cell := rect.size / Vector2(grid)
	var budget := int(HEIGHT_BUDGET_MS * 1000.0)
	var start := Time.get_ticks_usec()
	for j in grid.y:
		var z := rect.position.y + (j + 0.5) * cell.y
		var row := j * grid.x
		for i in grid.x:
			data[row + i] = terrain.height_at(rect.position.x + (i + 0.5) * cell.x, z)
		if tree != null and Time.get_ticks_usec() - start > budget:
			await tree.process_frame
			if generation != _generation:
				return null
			start = Time.get_ticks_usec()
	return Image.create_from_data(grid.x, grid.y, false, Image.FORMAT_RF, data.to_byte_array())


## An off-screen viewport of `size` pixels with a camera looking straight
## down on `rect` (+x to the right, +z down the image), drawn once.
static func _bake_viewport(name: String, rect: Rect2, size: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.name = name
	vp.own_world_3d = true
	vp.size = size
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = rect.size.y
	cam.near = 1.0
	cam.far = 20.0
	cam.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(rect.get_center().x, 10.0, rect.get_center().y))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.WHITE
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam.environment = env
	vp.add_child(cam)
	return vp


## A flat quad over `rect` at y = 0 drawn with `shader` and `params`.
static func _rect_quad(rect: Rect2, shader: Shader, params: Dictionary) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = rect.size
	var mat := ShaderMaterial.new()
	mat.shader = shader
	for k: String in params:
		mat.set_shader_parameter(k, params[k])
	plane.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position = Vector3(rect.get_center().x, 0.0, rect.get_center().y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## How close to the camera the baked hill shadow fades out (the real-time
## sun shadow's reach), in metres.
static func set_terrain_near(distance: float) -> void:
	RenderingServer.global_shader_parameter_set("ground_terrain_near", distance)


## No shading until the next bake.
static func clear() -> void:
	_last_key = ""
	RenderingServer.global_shader_parameter_set("ground_shade_rect", Vector4.ZERO)


## How close to the camera the baked sun shadow fades out (where the full
## 3D trees cast real-time shadows), in metres.
static func set_near(distance: float) -> void:
	RenderingServer.global_shader_parameter_set("ground_shade_near", distance)


## How tall a placed object's shadow is, by kind: the crown tops of
## placed_casters (before the object's own scale). Zero for kinds with no
## shadow of their own, so callers leave those alone.
static func placed_height(id: String) -> float:
	if id.begins_with("tree_pine"):
		return 17.0
	if id.begins_with("tree"):
		return 12.0
	if id.begins_with("bush"):
		return 1.5
	if id.begins_with("rock"):
		return 1.0
	return 0.0


## Casters for the objects placed on the hole (the placeholder course's
## and designed courses' trees and rocks), sizes by kind.
static func placed_casters(hole: HoleData) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for o in hole.objects:
		var s := o.scale
		var p := o.position
		if o.id.begins_with("tree_pine"):
			# A pine's crown is high and open (TreeFactory._grow_pine).
			out.append_array(PackedFloat32Array([p.x, p.y, p.z, 8.5 * s, 17.0 * s, 3.8 * s, -1]))
		elif o.id.begins_with("tree"):
			out.append_array(PackedFloat32Array([p.x, p.y, p.z, 4.0 * s, 12.0 * s, 3.8 * s, -1]))
		elif o.id.begins_with("bush"):
			out.append_array(PackedFloat32Array([p.x, p.y, p.z, 0.0, 1.5 * s, 1.2 * s, -1]))
		elif o.id.begins_with("rock"):
			out.append_array(PackedFloat32Array([p.x, p.y, p.z, 0.0, 1.0 * s, 1.0 * s, -1]))
	return out


## The shadow shapes (per billboard type an L8 Image or null) and the 3D
## objects' footprints (`objects`, the same, per mesh) packed into one
## texture, SHAPE_COLUMNS cells of SHAPE_CELL pixels a row: a type's shape
## in cell number type, a mesh's footprint in cell shapes.size() + mesh.
## Footprints are stored with their least y in row 0; they go in flipped,
## so a cell's v runs along the mesh's Godot +z like the stamp's. Null
## without any.
static func shape_atlas(shapes: Array, objects: Array = []) -> ImageTexture:
	if shapes.is_empty() and objects.is_empty():
		return null
	if _atlas != null and is_same(_atlas_of, shapes) and is_same(_atlas_of_objects, objects):
		return _atlas
	var count := shapes.size() + objects.size()
	@warning_ignore("integer_division")
	var rows := (count + SHAPE_COLUMNS - 1) / SHAPE_COLUMNS
	var img := Image.create(SHAPE_COLUMNS * SHAPE_CELL, rows * SHAPE_CELL, false, Image.FORMAT_L8)
	for t in count:
		var shape: Image = shapes[t] if t < shapes.size() else objects[t - shapes.size()]
		if shape == null:
			continue
		var cell := shape.duplicate() as Image
		if t >= shapes.size():
			cell.flip_y()
		cell.resize(SHAPE_CELL, SHAPE_CELL, Image.INTERPOLATE_BILINEAR)
		@warning_ignore("integer_division")
		img.blit_rect(cell, Rect2i(0, 0, SHAPE_CELL, SHAPE_CELL), Vector2i(t % SHAPE_COLUMNS, t / SHAPE_COLUMNS) * SHAPE_CELL)
	img.generate_mipmaps()
	_atlas = ImageTexture.create_from_image(img)
	_atlas_of = shapes
	_atlas_of_objects = objects
	return _atlas


static func _stamp_multimesh(st: PackedFloat32Array, atlas: ImageTexture) -> MultiMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = STAMP_SHADER
	if atlas != null:
		mat.set_shader_parameter("shapes", atlas)
		mat.set_shader_parameter("shape_grid", Vector2(atlas.get_size()) / SHAPE_CELL)
	plane.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = plane
	@warning_ignore("integer_division")
	var n := st.size() / STAMP_SIZE
	mm.instance_count = n
	for i in n:
		var o := STAMP_SIZE * i
		# Sized along its own axes, then turned.
		var b := Basis(Vector3.UP, st[o + 4]) * Basis.from_scale(Vector3(st[o + 3] * 2.0, 1.0, st[o + 2] * 2.0))
		mm.set_instance_transform(i, Transform3D(b, Vector3(st[o], 0.0, st[o + 1])))
		var shape := st[o + 7] if atlas != null else -1.0
		mm.set_instance_custom_data(i, Color(st[o + 5], st[o + 6], shape + 1.0, 0.0))
	return mm
