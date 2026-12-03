class_name Gallery
extends Node3D
## A tournament gallery for the Broadcast presentation: gallery ropes on
## stakes down both sides of the tee and around the back of the green, and
## spectators standing behind them, close enough to the cameras to be seen
## in the tee shot and the approach, as on tour coverage.
##
## Real scale, from tour photos: the stakes are about 1.1 m tall, 4 m
## apart, and carry a 12 mm rope hung at about 0.85 m that sags a few
## centimetres between stakes. On the tee the ropes run 7 m either side of
## the line, from just behind the markers to 30 m down the hole; at the
## green they stand about 5 m off the putting surface, round the back.
## The spectators are the player creator's people (FreeGolfer with a random
## PlayerLook) without clubs, standing upright, watching the golfer. They are
## scenery only: nothing collides with them or the ropes.

const STAKE_HEIGHT := 1.1
const STAKE_RADIUS := 0.022
const STAKE_GAP := 4.0
const ROPE_HEIGHT := 0.85
const ROPE_RADIUS := 0.01
const ROPE_SAG := 0.06
## The tee gallery: how far either side of the line, and how far it runs.
const TEE_SIDE := 7.0
const TEE_FROM := -4.0
const TEE_TO := 30.0
## The green gallery: how far past the edge of the putting surface, and how
## much of the way round the back of the green it goes (degrees).
const GREEN_MARGIN := 5.0
const GREEN_ARC := 200.0
const GREEN_SEARCH := 45.0
## Spectators stand this far behind the rope, at least this far apart.
const CROWD_NEAR := 1.0
const CROWD_FAR := 3.2
const CROWD_SPACING := 0.9
## How many spectators each quality level draws: they are full people, so
## the count is kept to the ones near the cameras.
const CROWD_BY_QUALITY: Array[int] = [0, 10, 18, 28]

const STAKE_COLOUR := Color(0.13, 0.22, 0.14)
const ROPE_COLOUR := Color(0.92, 0.9, 0.84)


## Builds the gallery for `hole`, with up to `crowd` spectators.
## With `stand`, a grandstand goes up behind the green too, if there is
## room for it.
## `quality` (GraphicsSettings.Quality) sets how many crowd cards stand
## further out.
static func build(hole: HoleData, toward: Vector3, crowd: int, seed_value: int, stand := false, quality := 3) -> Gallery:
	var g := Gallery.new()
	g.camera_blockers = ObstacleField.new()
	g.name = "Gallery"
	g._terrain = hole.terrain
	var lines := tee_lines(hole.terrain, hole.tee, toward)
	lines.append_array(green_lines(hole.terrain, hole.pin, hole.tee))
	g._build_ropes(hole.terrain, lines)
	var people: Array = []
	if crowd > 0:
		people = g._build_crowd(hole, lines, crowd, seed_value)
		g._build_people_cards()
	var cards := CARDS_BY_QUALITY[clampi(quality, 0, CARDS_BY_QUALITY.size() - 1)]
	if cards > 0:
		g._build_cards(hole, lines, people, cards, seed_value)
	if stand:
		var at := grandstand_spot(hole)
		if not at.is_empty():
			g._build_grandstand(hole.terrain, at[0], at[1], seed_value)
		if hole.par == 3:
			var tee_at := tee_stand_spot(hole, toward)
			if not tee_at.is_empty():
				g._build_grandstand(hole.terrain, tee_at[0], tee_at[1], seed_value + 11, TEE_STAND_WIDTH, "TeeGrandstand")
	g.camera_blockers.finalize()
	g._add_murmur(hole, toward)
	return g


# --- Crowd murmur ----------------------------------------------------------

## The gallery talking among itself (amb_murmur, see tools/audio), from where
## the crowds stand: along the tee ropes and behind the green's rope, never
## at the tee box or the pin themselves. A real gallery heard from the
## middle of a green is a soft background, well under the birds and breeze
## of a quiet course, so it plays low and falls off with distance. It hushes
## while the player stands over the ball, as a tour crowd does, and picks
## up again a few seconds after the shot.
const MURMUR_DB := -18.0
const MURMUR_HUSH_DB := -32.0
const MURMUR_UNIT := 12.0  ## metres at which it plays at MURMUR_DB
const MURMUR_MAX_M := 220.0  ## and past this it is not heard at all
const MURMUR_BACK := 3.0  ## seconds after the strike
## The green's gallery is heard from this far behind its rope (the middle of
## the crowd), on the far side of the green from the tee.
const MURMUR_GREEN_BACK := CROWD_FAR


## Where the murmurs play from: the middle of the tee gallery (to one side,
## halfway down the ropes) and the back of the green's gallery.
static func murmur_spots(hole: HoleData, toward: Vector3) -> Array[Vector3]:
	var dir := Vector3(toward.x - hole.tee.x, 0.0, toward.z - hole.tee.z)
	dir = Vector3(0, 0, 1) if dir.length() < 0.01 else dir.normalized()
	var side := Vector3.UP.cross(dir)
	var tee := hole.tee + dir * ((TEE_FROM + TEE_TO) * 0.25) + side * (TEE_SIDE + CROWD_FAR)
	var back := Vector3(hole.pin.x - hole.tee.x, 0.0, hole.pin.z - hole.tee.z)
	back = Vector3(0, 0, 1) if back.length() < 0.01 else back.normalized()
	var r := _green_edge(hole.terrain, hole.pin, back) + GREEN_MARGIN + MURMUR_GREEN_BACK
	var green := hole.pin + back * r
	tee.y = hole.terrain.height_at(tee.x, tee.z)
	green.y = hole.terrain.height_at(green.x, green.z)
	return [tee, green]


func _add_murmur(hole: HoleData, toward: Vector3) -> void:
	var stream := load("res://assets/sounds/amb_murmur.ogg") as AudioStreamOggVorbis
	if stream == null:
		return
	stream.loop = true
	var spots := murmur_spots(hole, toward)
	for i in spots.size():
		var p := AudioStreamPlayer3D.new()
		p.name = "Murmur%d" % i
		p.stream = stream
		p.unit_size = MURMUR_UNIT
		p.max_distance = MURMUR_MAX_M
		p.volume_db = MURMUR_DB
		p.attenuation_filter_cutoff_hz = 4000.0
		p.position = spots[i] + Vector3.UP * 1.6
		p.autoplay = true
		add_child(p)


## Fades the murmur to `db` after `delay` seconds.
func _murmur_to(db: float, delay: float) -> void:
	for c in get_children():
		var p := c as AudioStreamPlayer3D
		if p == null or not p.name.begins_with("Murmur"):
			continue
		var t := p.create_tween()
		t.tween_interval(delay)
		t.tween_property(p, "volume_db", db, 1.5)


func murmur_db() -> float:
	for c in get_children():
		if c is AudioStreamPlayer3D:
			return (c as AudioStreamPlayer3D).volume_db
	return -80.0


## The two rope lines down the sides of the tee, as stake positions, each
## broken where a stake would stand in water, sand or on a green.
static func tee_lines(terrain: CourseTerrain, tee: Vector3, toward: Vector3) -> Array[PackedVector3Array]:
	var dir := Vector3(toward.x - tee.x, 0.0, toward.z - tee.z)
	dir = Vector3(0, 0, 1) if dir.length() < 0.01 else dir.normalized()
	var side := Vector3.UP.cross(dir)
	var lines: Array[PackedVector3Array] = []
	for s: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		var along := TEE_FROM
		while along <= TEE_TO + 0.01:
			pts.append(tee + dir * along + side * (s * TEE_SIDE))
			along += STAKE_GAP
		lines.append_array(_split(terrain, pts))
	return lines


## The rope round the back of the green: an arc GREEN_MARGIN off the edge
## of the putting surface, on the far side from where the hole is played.
static func green_lines(terrain: CourseTerrain, pin: Vector3, tee: Vector3) -> Array[PackedVector3Array]:
	var back := Vector3(pin.x - tee.x, 0.0, pin.z - tee.z)
	back = Vector3(0, 0, 1) if back.length() < 0.01 else back.normalized()
	var centre_angle := atan2(back.x, back.z)
	var pts := PackedVector3Array()
	var half := deg_to_rad(GREEN_ARC * 0.5)
	var a := -half
	while a <= half + 1e-4:
		var d := Vector3(sin(centre_angle + a), 0.0, cos(centre_angle + a))
		var r := _green_edge(terrain, pin, d) + GREEN_MARGIN
		pts.append(pin + d * r)
		# Step round so the stakes stay about STAKE_GAP apart.
		a += STAKE_GAP / maxf(r, 4.0)
	return _split(terrain, pts)


## Metres from the pin to the edge of the green (and fringe) along `d`.
static func _green_edge(terrain: CourseTerrain, pin: Vector3, d: Vector3) -> float:
	var r := 0.5
	while r < GREEN_SEARCH:
		var p := pin + d * r
		var s := terrain.surface_at(p.x, p.z)
		if s != Surface.Type.GREEN and s != Surface.Type.FRINGE:
			return r
		r += 0.5
	return GREEN_SEARCH


## Splits a run of stakes where one would stand somewhere a stake can't go,
## and drops any piece too short to carry a rope.
static func _split(terrain: CourseTerrain, pts: PackedVector3Array) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	var run := PackedVector3Array()
	for p in pts:
		var s := terrain.surface_at(p.x, p.z)
		if s == Surface.Type.WATER or s == Surface.Type.SAND or s == Surface.Type.GREEN:
			if run.size() >= 2:
				out.append(run)
			run = PackedVector3Array()
			continue
		run.append(Vector3(p.x, terrain.height_at(p.x, p.z), p.z))
	if run.size() >= 2:
		out.append(run)
	return out


## The rope's height above the ground `t` (0..1) of the way between stakes:
## highest at the stakes, sagging ROPE_SAG at the middle.
static func rope_drop(t: float) -> float:
	return ROPE_SAG * 4.0 * t * (1.0 - t)


func _build_ropes(terrain: CourseTerrain, lines: Array[PackedVector3Array]) -> void:
	var count := 0
	for line in lines:
		count += line.size()
	if count == 0:
		return
	# The stakes: one instanced mesh for the whole gallery.
	var stake := CylinderMesh.new()
	stake.top_radius = STAKE_RADIUS
	stake.bottom_radius = STAKE_RADIUS
	stake.height = STAKE_HEIGHT
	stake.radial_segments = 6
	stake.rings = 1
	var stake_mat := StandardMaterial3D.new()
	stake_mat.albedo_color = STAKE_COLOUR
	stake_mat.roughness = 0.7
	stake.material = stake_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = stake
	mm.instance_count = count
	var i := 0
	for line in lines:
		for p in line:
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p + Vector3.UP * (STAKE_HEIGHT * 0.5 - 0.05)))
			i += 1
	var stakes := MultiMeshInstance3D.new()
	# Thin cards or moving things: left out of the global illumination's
	# scene (SDFGI), which they would only blotch and slow; they still
	# receive its light.
	stakes.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	stakes.name = "Stakes"
	stakes.multimesh = mm
	add_child(stakes)
	# The rope: a thin four-sided tube through every span, in one mesh.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for line in lines:
		var path := PackedVector3Array()
		for k in line.size() - 1:
			var a := line[k]
			var b := line[k + 1]
			for j in 6:
				var t := j / 6.0
				var p := a.lerp(b, t)
				# Follow the ground between stakes, so the rope never dips into a rise.
				var ground := lerpf(a.y, b.y, t)
				ground = maxf(ground, terrain.height_at(p.x, p.z))
				path.append(Vector3(p.x, ground + ROPE_HEIGHT - rope_drop(t), p.z))
		var last := line[line.size() - 1]
		path.append(last + Vector3.UP * ROPE_HEIGHT)
		_tube(st, path)
	st.generate_normals()
	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = ROPE_COLOUR
	rope_mat.roughness = 0.85
	st.set_material(rope_mat)
	var rope := MeshInstance3D.new()
	rope.name = "Rope"
	rope.mesh = st.commit()
	rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rope)


static func _tube(st: SurfaceTool, path: PackedVector3Array) -> void:
	var n := path.size()
	for k in n - 1:
		var a := path[k]
		var b := path[k + 1]
		var fwd := (b - a).normalized()
		var s := fwd.cross(Vector3.UP).normalized() * ROPE_RADIUS
		var u := Vector3.UP * ROPE_RADIUS
		var ring_a := [a + u, a + s, a - u, a - s]
		var ring_b := [b + u, b + s, b - u, b - s]
		for q in 4:
			var q2 := (q + 1) % 4
			st.add_vertex(ring_a[q])
			st.add_vertex(ring_b[q])
			st.add_vertex(ring_b[q2])
			st.add_vertex(ring_a[q])
			st.add_vertex(ring_b[q2])
			st.add_vertex(ring_a[q2])


## How thickly the gallery stands at a spot along the ropes, 0 to 1. Real
## galleries gather in knots (behind the flag, by a walkway) with thin gaps
## between, never one even ring; this is a smooth pattern about 10 to 20 m
## across, different for each seed.
const CLUMP_FLOOR := 0.08  ## the chance a spot in the thinnest gap still gets someone
const CLUMP_DEEP := 1.6  ## thick knots of cards stand this much deeper than CARD_FAR
static func clump(p: Vector3, seed_value: int) -> float:
	var s := float(seed_value % 97) * 1.37
	var n := sin(p.x * 0.31 + s) * cos(p.z * 0.27 - s * 0.7)
	n += 0.6 * sin((p.x - p.z) * 0.13 + s * 2.1)
	n += 0.3 * sin((p.x + p.z) * 0.71 + s * 0.4)
	return smoothstep(-1.0, 0.8, n)


## Where the spectators stand: behind each rope, away from the play, the
## nearest to the tee and the green first. Each is [position, the point
## they face].
static func crowd_spots(hole: HoleData, lines: Array[PackedVector3Array], count: int, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var candidates: Array = []
	for line in lines:
		var near_green := line[0].distance_to(hole.pin) < GREEN_SEARCH + GREEN_MARGIN + 5.0
		var focus := hole.pin if near_green else hole.tee
		for k in line.size() - 1:
			var a := line[k]
			var b := line[k + 1]
			var span := Vector3(b.x - a.x, 0.0, b.z - a.z)
			if span.length() < 0.1:
				continue
			var out := Vector3.UP.cross(span.normalized())
			# Outward is away from what the gallery is watching.
			var mid := (a + b) * 0.5
			if out.dot(Vector3(mid.x - focus.x, 0.0, mid.z - focus.z)) < 0.0:
				out = -out
			for j in 6:
				var at := a.lerp(b, rng.randf())
				# Thin spots along the rope are mostly skipped, and thick ones
				# stand deeper, so people bunch in knots, not an even ring.
				var thick := clump(at, seed_value)
				if rng.randf() > CLUMP_FLOOR + (1.0 - CLUMP_FLOOR) * thick:
					continue
				var back := rng.randf_range(CROWD_NEAR, lerpf(CROWD_NEAR + 0.8, CROWD_FAR, thick))
				var p := at + out * back
				candidates.append([p, focus, p.distance_to(focus), back < CROUCH_ROW])
	candidates.sort_custom(func(x: Array, y: Array) -> bool: return x[2] < y[2])
	var spots: Array = []
	for c: Array in candidates:
		if spots.size() >= count:
			break
		var p: Vector3 = c[0]
		var s := hole.terrain.surface_at(p.x, p.z)
		if s == Surface.Type.WATER or s == Surface.Type.SAND or s == Surface.Type.GREEN:
			continue
		var free := true
		for other: Array in spots:
			if (other[0] as Vector3).distance_to(p) < CROWD_SPACING:
				free = false
				break
		if free:
			spots.append([Vector3(p.x, hole.terrain.height_at(p.x, p.z), p.z), c[1], c[3]])
	return spots


## Spectators don't cast sun shadows: each person is a dozen meshes, and
## drawing them all again into every shadow split costs more than the rest
## of the hole. A soft contact shadow under each pair of feet grounds them.
const CONTACT_SHADOW := 0.9  ## metres across
const CONTACT_STRENGTH := 0.45
const PERSON_HEIGHT := 1.76  ## the 3D people's height, for their sun shadows
const SUN_SHADOW_SHADER := preload("res://shaders/person_shadow.gdshader")


## Returns where the 3D people stand.
func _build_crowd(hole: HoleData, lines: Array[PackedVector3Array], count: int, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 1
	var feet := PackedVector3Array()
	var spots := crowd_spots(hole, lines, count, seed_value)
	for spot: Array in spots:
		var look := PlayerLook.spectator(rng.randi())
		# A spectator from the last hole if one is spare: dressing a new one
		# bakes their meshes (several ms each, 28 at Ultra).
		var person: FreeGolfer = _spare_people.pop_back() if not _spare_people.is_empty() else null
		if person == null:
			person = _dress(look)
			if person == null:
				break  # no golfer model or look pack: ropes only
		var at: Vector3 = spot[0]
		var focus: Vector3 = spot[1]
		add_child(person)
		# Turn them to face the play, give or take a little. The gallery is
		# built before it joins the scene and stands at the origin, so local
		# is world here (global_position would need it in the tree).
		person.position = at
		person.rotation.y = facing_yaw(at, focus) + rng.randf_range(-0.25, 0.25)
		person.set_meta(&"lean", rng.randf_range(-0.2, 0.2))
		feet.append(at)
		_people.append(person)
		_people_home.append(at)
		_track_person(person)
		var player := person.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if player == null:
			continue
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_players.append(player)
		_player_person.append(_people.size() - 1)
		player.set_meta(&"stand", STAND_FRAMES[rng.randi() % STAND_FRAMES.size()])
		var arm := arm_pose(rng.randf())
		if player.has_meta(&"arms"):
			(player.get_meta(&"arms") as CrowdArms).pose = arm
		else:
			var skeletons := person.find_children("*", "Skeleton3D", true, false)
			if not skeletons.is_empty():
				var skeleton := skeletons[0] as Skeleton3D
				var arms := CrowdArms.new(arm)
				skeleton.add_child(arms)
				player.set_meta(&"arms", arms)
		_stand(player)
	_add_contact_shadows("ContactShadows", feet, hole.terrain)
	return spots


## A soft contact shadow under each of `feet`, all in one MultiMesh, and
## each person's sun shadow (shaders/person_shadow.gdshader) in another;
## `heights` are the people's heights (PERSON_HEIGHT when left out).
func _add_contact_shadows(node_name: String, feet: PackedVector3Array, terrain: CourseTerrain, heights := PackedFloat32Array()) -> void:
	if feet.is_empty():
		return
	_add_sun_shadows(node_name + "Sun", feet, terrain, heights)
	var quad := PlaneMesh.new()
	quad.size = Vector2(CONTACT_SHADOW, CONTACT_SHADOW)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ball_shadow.gdshader")
	mat.set_shader_parameter("strength", CONTACT_STRENGTH)
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = feet.size()
	for i in feet.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, feet[i] + Vector3.UP * 0.02))
	var shadows := MultiMeshInstance3D.new()
	shadows.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	shadows.name = node_name
	shadows.multimesh = mm
	shadows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadows)


## The sun shadows of people standing at `feet`, on the ground's slope.
func _add_sun_shadows(node_name: String, feet: PackedVector3Array, terrain: CourseTerrain, heights: PackedFloat32Array) -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	# The shader stretches each quad up to max_slant heights from the feet.
	quad.custom_aabb = AABB(Vector3(-3.2, -1.5, -3.2), Vector3(6.4, 3.0, 6.4))
	var mat := ShaderMaterial.new()
	mat.shader = SUN_SHADOW_SHADER
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = feet.size()
	for i in feet.size():
		var h := heights[i] if i < heights.size() else PERSON_HEIGHT
		var p := feet[i]
		var slope := Vector2.ZERO
		if terrain != null:
			slope = Vector2(terrain.height_at(p.x + 0.5, p.z) - terrain.height_at(p.x - 0.5, p.z),
					terrain.height_at(p.x, p.z + 0.5) - terrain.height_at(p.x, p.z - 0.5))
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(h, h, h)), p))
		mm.set_instance_custom_data(i, Color(slope.x, slope.y, 0.0, 0.0))
	var node := MultiMeshInstance3D.new()
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.name = node_name
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## The rig's yaw that turns a person at `at` to face `focus`. The body
## faces the rig's -z (at address the ball is in front, the target off to
## the left at -x).
static func facing_yaw(at: Vector3, focus: Vector3) -> float:
	return atan2(at.x - focus.x, at.z - focus.z)


## The crowd watches `node` (the golfer over the ball, then the ball in
## flight): heads follow it, and each spectator turns a little towards
## where it is, a moment apart from the others.
func watch(node: Node3D) -> void:
	if node == null or not is_inside_tree():
		return
	if node.name != "Focus":
		_murmur_to(MURMUR_DB, MURMUR_BACK)
	var at := node.global_position
	for c in get_children():
		var person := c as FreeGolfer
		if person == null:
			continue
		person.watch(node, randf_range(0.05, 0.5))
		var want := facing_yaw(person.global_position, at) + float(person.get_meta(&"lean", 0.0))
		var from := person.rotation.y
		# A turn still running when the hole ends must not reach the person
		# in the next hole's gallery (release_people).
		var serial: int = person.get_meta(&"serial", 0)
		var turn := func(k: float) -> void:
			if int(person.get_meta(&"serial", 0)) == serial:
				person.rotation.y = lerp_angle(from, want, k)
		var t := person.create_tween()
		t.tween_interval(randf_range(0.0, 0.6))
		t.tween_method(turn, 0.0, 1.0, randf_range(0.8, 1.4)).set_trans(Tween.TRANS_SINE)


## The crowd watches a spot (the golfer: about chest height over them).
func watch_point(at: Vector3) -> void:
	var mark := get_node_or_null("Focus") as Marker3D
	if mark == null:
		mark = Marker3D.new()
		mark.name = "Focus"
		add_child(mark)
	mark.global_position = at
	watch(mark)
	_murmur_to(MURMUR_HUSH_DB, 0.8)


# --- Crowd cards -------------------------------------------------------------

## Past the 3D people the gallery goes on as crowd cards
## (shaders/crowd_card.gdshader): flat camera-facing figures, two or three
## deep behind the ropes, hundreds in one draw call. From Low to Ultra.
const CARDS_BY_QUALITY: Array[int] = [80, 180, 300, 440]
const CARD_WIDTH := 0.62  ## metres, for a 1.8 m person
const CARD_SPACING := 0.7
const CARD_NEAR := 1.2
const CARD_FAR := 5.0
## Fallback for rigs with no idle clip: seconds into the walk where the
## feet pass under the body, an upright pose, the left or the right foot a little forward.
const STAND_FRAMES: Array[float] = [1.0, 0.35]
## How often each arm pose turns up in a gallery, from photos of tour
## galleries: arms folded most, then hanging, behind the back, in pockets.
const ARM_SHARES := {CrowdArms.Pose.FOLDED: 0.35, CrowdArms.Pose.HANGING: 0.25, CrowdArms.Pose.BEHIND: 0.22, CrowdArms.Pose.POCKETS: 0.18}
const CROUCH_ROW := 1.6  ## metres behind the rope that counts as the front row


static func card_spots(hole: HoleData, lines: Array[PackedVector3Array], people: Array, count: int, seed_value: int) -> PackedVector3Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 5
	var out := PackedVector3Array()
	var taken: Array[Vector3] = []
	for spot: Array in people:
		taken.append(spot[0])
	var total := 0.0
	for line in lines:
		for k in line.size() - 1:
			total += line[k].distance_to(line[k + 1])
	if total <= 0.0:
		return out
	var tries := count * 8
	while out.size() < count and tries > 0:
		tries -= 1
		# A random point along all the ropes, then back from it.
		var at := rng.randf() * total
		var a := Vector3.INF
		var b := Vector3.INF
		for l in lines:
			for j in l.size() - 1:
				var span := l[j].distance_to(l[j + 1])
				if at <= span and a == Vector3.INF:
					a = l[j]
					b = l[j + 1]
				elif a == Vector3.INF:
					at -= span
		if a == Vector3.INF:
			continue
		var span_v := Vector3(b.x - a.x, 0.0, b.z - a.z)
		if span_v.length() < 0.1:
			continue
		var focus := hole.pin if a.distance_to(hole.pin) < GREEN_SEARCH + GREEN_MARGIN + 5.0 else hole.tee
		var outward := Vector3.UP.cross(span_v.normalized())
		var mid := (a + b) * 0.5
		if outward.dot(Vector3(mid.x - focus.x, 0.0, mid.z - focus.z)) < 0.0:
			outward = -outward
		var on_rope := a.lerp(b, at / maxf(a.distance_to(b), 1e-3))
		var thick := clump(on_rope, seed_value)
		if rng.randf() > CLUMP_FLOOR + (1.0 - CLUMP_FLOOR) * thick:
			continue
		var p := on_rope + outward * rng.randf_range(CARD_NEAR, lerpf(CARD_NEAR + 1.0, CARD_FAR * CLUMP_DEEP, thick))
		var s := hole.terrain.surface_at(p.x, p.z)
		if s == Surface.Type.WATER or s == Surface.Type.SAND or s == Surface.Type.GREEN:
			continue
		var free := true
		for q in taken:
			if Vector2(q.x - p.x, q.z - p.z).length() < CARD_SPACING:
				free = false
				break
		if not free:
			continue
		p.y = hole.terrain.height_at(p.x, p.z)
		taken.append(p)
		out.append(p)
	return out


func _build_cards(hole: HoleData, lines: Array[PackedVector3Array], people: Array, count: int, seed_value: int) -> void:
	var spots := card_spots(hole, lines, people, count, seed_value)
	if spots.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 9
	var quad := QuadMesh.new()
	quad.size = Vector2(CARD_WIDTH / 1.8, 1.0)  # scaled by each person's height
	quad.center_offset = Vector3(0.0, 0.5, 0.0)
	# Baked real people once CrowdImpostors has its atlas, silhouettes until then.
	quad.material = CrowdImpostors.material()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = spots.size()
	var trousers := [0, 2, 3, 4, 5, 6, 1]
	var heights := PackedFloat32Array()
	for i in spots.size():
		var h := clampf(rng.randfn(1.72, 0.09), 1.5, 1.98)
		heights.append(h)
		var w := rng.randf_range(0.9, 1.2)  # build: slim to broad
		# Turned to face the play (the card picks the baked view from it).
		var focus := hole.pin if spots[i].distance_to(hole.pin) < GREEN_SEARCH + GREEN_MARGIN + 10.0 else hole.tee
		var yaw := facing_yaw(spots[i], focus) + rng.randf_range(-0.3, 0.3)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(h * w, h, h)), spots[i]))
		mm.set_instance_color(i, PlayerLook.CLOTH_COLOURS[rng.randi_range(0, PlayerLook.CLOTH_COLOURS.size() - 1)][1])
		var legs: Color = PlayerLook.CLOTH_COLOURS[trousers[rng.randi_range(0, trousers.size() - 1)]][1]
		mm.set_instance_custom_data(i, Color(legs.r, legs.g, legs.b, rng.randf()))
	_card_home = spots
	var node := MultiMeshInstance3D.new()
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.name = "CrowdCards"
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	# Grounded like the 3D people, one more draw for the lot.
	_add_contact_shadows("CardShadows", spots, hole.terrain, heights)


# --- Keeping the line of play clear --------------------------------------

## Spectators never stand in the line of play: as marshals move a gallery
## on tour, anyone between the camera behind the golfer and the target
## steps out to the side before the shot. The clear lane runs CLEAR_BEHIND
## metres back from the ball and up to CLEAR_AHEAD down the aim (no further
## than the target, so the gallery behind a green still frames it), and is
## CLEAR_HALF metres either side at the ball, opening CLEAR_SPREAD metres
## per metre further out (about 10 degrees).
const CLEAR_BEHIND := 14.0
const CLEAR_AHEAD := 80.0
const CLEAR_HALF := 3.0
const CLEAR_SPREAD := 0.18
const CLEAR_MARGIN := 0.8

var _terrain: CourseTerrain
var _people: Array[FreeGolfer] = []
var _people_home := PackedVector3Array()
## The crowd's animation players, stepped by the gallery itself: a third of
## them a frame, each by the time since its last step, so every spectator
## moves twenty times a second at 60 fps. Idling, clapping and turning read
## the same at that rate from where the camera stands, and the crowd costs
## a third of the time, which on the browser's one thread is frame rate.
const ANIM_GROUPS := 3
var _players: Array[AnimationPlayer] = []
var _anim_wait := PackedFloat32Array([0.0, 0.0, 0.0])
var _anim_turn := 0


func _process(delta: float) -> void:
	if _players.is_empty():
		return
	_update_lod()
	for g in ANIM_GROUPS:
		_anim_wait[g] += delta
	var turn := _anim_turn
	_anim_turn = (_anim_turn + 1) % ANIM_GROUPS
	var dt := _anim_wait[turn]
	_anim_wait[turn] = 0.0
	for i in range(turn, _players.size(), ANIM_GROUPS):
		var player := _players[i]
		if not is_instance_valid(player) or not player.is_inside_tree():
			continue
		var k := _player_person[i]
		if _person_idle[k]:
			# Out of sight or drawn as a card: its clip waits, and catches
			# up with the time it missed the moment it is seen again.
			_person_wait[k] += dt
			continue
		player.advance(dt + _person_wait[k])
		_person_wait[k] = 0.0


# --- Distant spectators as cards ----------------------------------------------

## The 3D spectators are full rigged people (up to 28 at Ultra), each with
## seven bone modifiers that run every frame and a few thousand triangles.
## Past PERSON_CARD_M from the camera (through the game's usual 40 degree
## lens) one is drawn as a crowd card instead (CrowdImpostors, in their own
## shirt and trouser colours and height), the same card the crowd behind
## them already is: at that range a person is about 30 pixels tall on a
## 1080p screen and the swap can't be told. One that is off
## screen (and not near enough to cast into view) keeps its place but its
## clip and bone modifiers pause. PERSON_NEAR_M is the way back, so a
## camera at the edge doesn't flicker between the two.
const PERSON_CARD_M := 80.0
## The field of view (degrees, vertical) those distances are for.
const LOD_FOV := 40.0
const PERSON_NEAR_M := 72.0
## Off screen by more than this (metres, round the person's middle) before
## a spectator pauses.
const PERSON_RADIUS := 1.4
var _person_far := PackedByteArray()
var _person_idle := PackedByteArray()
var _person_out := PackedByteArray()  ## out of the line of play with nowhere to stand
var _person_wait := PackedFloat32Array()
var _skeletons: Array[Skeleton3D] = []
var _player_person := PackedInt32Array()  ## _players index -> _people index


func _track_person(person: FreeGolfer) -> void:
	_person_far.append(0)
	_person_idle.append(0)
	_person_out.append(0)
	_person_wait.append(0.0)
	var sk := person.find_children("*", "Skeleton3D", true, false)
	_skeletons.append(sk[0] as Skeleton3D if not sk.is_empty() else null)


## Each spectator's level of detail for where the camera is now: near and on
## screen, the full person; far, the card; off screen, paused.
func _update_lod() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var zoom := 1.0
	if cam.projection == Camera3D.PROJECTION_PERSPECTIVE:
		zoom = tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(LOD_FOV) * 0.5)
	update_lod_from(cam.global_position, cam.get_frustum(), zoom)


## _update_lod for a camera at `eye` whose view is inside `planes` (pointing
## out, as Camera3D.get_frustum gives them), its lens `zoom` times as wide
## as LOD_FOV: through the TV's long lens (a narrow field of view) a person
## stays a full person much further off, as they fill as much of the screen
## as a nearer one through the usual lens.
func update_lod_from(eye: Vector3, planes: Array[Plane], zoom := 1.0) -> void:
	var cards := _multimesh("PeopleCards")
	for i in _people.size():
		var person := _people[i]
		if i >= _person_far.size() or not is_instance_valid(person):
			continue
		var at := (global_transform * person.position) if is_inside_tree() else person.position
		var d := eye.distance_to(at) * zoom
		var far := _person_far[i] == 1
		if far and d < PERSON_NEAR_M:
			far = false
		elif not far and d > PERSON_CARD_M:
			far = true
		var mid := at + Vector3.UP * 0.9
		var seen := true
		for pl: Plane in planes:
			if pl.distance_to(mid) > PERSON_RADIUS:
				seen = false
				break
		var idle := far or not seen or _person_out[i] == 1
		var shown := not far and _person_out[i] == 0
		if person.visible != shown:
			person.visible = shown
		if far != (_person_far[i] == 1):
			_person_far[i] = 1 if far else 0
			_move_instance(cards, i, person.position, far and _person_out[i] == 0)
		if idle != (_person_idle[i] == 1):
			_person_idle[i] = 1 if idle else 0
			var sk := _skeletons[i]
			if sk != null and is_instance_valid(sk):
				sk.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL if idle \
						else Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE


## One card per 3D spectator, folded away until that spectator is far
## (_update_lod): their own shirt, trousers and height.
func _build_people_cards() -> void:
	if _people.is_empty():
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(CARD_WIDTH / 1.8, 1.0)
	quad.center_offset = Vector3(0.0, 0.5, 0.0)
	quad.material = CrowdImpostors.material()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = _people.size()
	for i in _people.size():
		var person := _people[i]
		var look := person.look
		var h := clampf(look.height_cm / 100.0 if look != null else 1.75, 1.5, 1.98)
		var at := _people_home[i]
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, person.rotation.y) * Basis.from_scale(Vector3(h, h, h)), at))
		mm.set_instance_color(i, look.top if look != null else Color(0.3, 0.3, 0.4))
		var legs := look.bottom if look != null else Color(0.8, 0.75, 0.6)
		mm.set_instance_custom_data(i, Color(legs.r, legs.g, legs.b, float(i % 7) / 7.0))
	var node := MultiMeshInstance3D.new()
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.name = "PeopleCards"
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	for i in _people.size():
		_move_instance(mm, i, _people_home[i], false)


## Spectators kept from the last hole's gallery for the next one.
static var _spare_people: Array[FreeGolfer] = []
const SPARE_PEOPLE_MAX := 40


## Hands the crowd back for the next hole's gallery (call before freeing
## this one). Anything still timed for them (a turn, a cheer) is dropped.
func release_people() -> void:
	for person in _people:
		if not is_instance_valid(person) or person.is_queued_for_deletion():
			continue
		if person.get_parent() == self:
			remove_child(person)
		person.set_meta(&"serial", int(person.get_meta(&"serial", 0)) + 1)
		person.watch(null, 0.0)
		person.visible = true
		for sk in person.find_children("*", "Skeleton3D", true, false):
			(sk as Skeleton3D).modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE
		if _spare_people.size() < SPARE_PEOPLE_MAX:
			_spare_people.append(person)
		else:
			person.queue_free()
	_people.clear()
	_people_home = PackedVector3Array()
	_players.clear()
	_person_far = PackedByteArray()
	_person_idle = PackedByteArray()
	_person_out = PackedByteArray()
	_person_wait = PackedFloat32Array()
	_skeletons.clear()
	_player_person = PackedInt32Array()


## A spectator dressed in `look`, clubs hidden and casting no sun shadow;
## null without a golfer model or look pack.
static func _dress(look: PlayerLook) -> FreeGolfer:
	var person := FreeGolfer.create(look, FreeGolfer.SPECTATOR_TEXTURE)
	if person == null:
		return null
	person.walk_in = false
	for node in person.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.name.begins_with("Driver") or mi.name.begins_with("Putter") or mi.name.begins_with("Iron"):
			mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return person


## Dresses one spare spectator ahead of the first gallery, so a round's
## loading card can do it a person a frame (several ms to a tenth of a
## second each) instead of in one long stall. False once `count` are spare
## or there is no golfer model.
static func add_spare_person(count: int, seed_value: int) -> bool:
	if _spare_people.size() >= mini(count, SPARE_PEOPLE_MAX):
		return false
	var person := _dress(PlayerLook.spectator(seed_value))
	if person == null:
		return false
	_spare_people.append(person)
	return true


## Spectators spare for the next gallery.
static func spare_count() -> int:
	return _spare_people.size()


## Frees the spare spectators (when the round ends).
static func free_spare_people() -> void:
	for person in _spare_people:
		if is_instance_valid(person):
			person.queue_free()
	_spare_people.clear()
var _card_home := PackedVector3Array()
var _bases := {}  ## MultiMesh -> its instances' first bases


## How far a spectator at `p` steps sideways to leave the lane from `ball`
## along `dir` (flat, unit length) clear for `ahead` metres; zero when they
## are already out of it.
static func clear_offset(p: Vector3, ball: Vector3, dir: Vector3, ahead: float) -> Vector3:
	var rel := Vector3(p.x - ball.x, 0.0, p.z - ball.z)
	var along := rel.dot(dir)
	if along < -CLEAR_BEHIND or along > ahead:
		return Vector3.ZERO
	var side := Vector3.UP.cross(dir)
	var across := rel.dot(side)
	var half := CLEAR_HALF + maxf(along, 0.0) * CLEAR_SPREAD
	if absf(across) >= half:
		return Vector3.ZERO
	var s := 1.0 if across >= 0.0 else -1.0
	return side * (s * (half + CLEAR_MARGIN) - across)


## Moves the crowd (3D people and cards, with their shadows) out of the
## lane for a shot from `ball` along `dir`, `ahead` metres long, and puts
## everyone else back where they first stood. Anyone whose new spot would
## be in water, sand or on a green leaves the picture instead.
func clear_line(ball: Vector3, dir: Vector3, ahead: float) -> void:
	if _terrain == null:
		return
	dir = Vector3(dir.x, 0.0, dir.z)
	if dir.length() < 1e-4:
		return
	dir = dir.normalized()
	ahead = clampf(ahead, 0.0, CLEAR_AHEAD)
	var shadow := _multimesh("ContactShadows")
	var sun := _multimesh("ContactShadowsSun")
	var people_cards := _multimesh("PeopleCards")
	for i in _people.size():
		var person := _people[i]
		if not is_instance_valid(person):
			continue
		var at := _spot_out_of_lane(_people_home[i], ball, dir, ahead)
		var out := at == Vector3.INF
		if at == Vector3.INF:
			at = _people_home[i]
		person.position = at
		_move_instance(shadow, i, at + Vector3.UP * 0.02, not out)
		_move_instance(sun, i, at, not out)
		if i < _person_out.size():
			_person_out[i] = 1 if out else 0
			_move_instance(people_cards, i, at, not out and _person_far[i] == 1)
		person.visible = not out and (i >= _person_far.size() or _person_far[i] == 0)
	var cards := _multimesh("CrowdCards")
	var card_shadow := _multimesh("CardShadows")
	var card_sun := _multimesh("CardShadowsSun")
	for i in _card_home.size():
		var at := _spot_out_of_lane(_card_home[i], ball, dir, ahead)
		var shown := at != Vector3.INF
		if not shown:
			at = _card_home[i]
		_move_instance(cards, i, at, shown)
		_move_instance(card_shadow, i, at + Vector3.UP * 0.02, shown)
		_move_instance(card_sun, i, at, shown)


## Where someone first standing at `home` stands for this shot, or INF
## when there is nowhere nearby out of the lane to go.
func _spot_out_of_lane(home: Vector3, ball: Vector3, dir: Vector3, ahead: float) -> Vector3:
	var off := clear_offset(home, ball, dir, ahead)
	if off == Vector3.ZERO:
		return home
	var p := home + off
	var s := _terrain.surface_at(p.x, p.z)
	if s == Surface.Type.WATER or s == Surface.Type.SAND or s == Surface.Type.GREEN:
		return Vector3.INF
	return Vector3(p.x, _terrain.height_at(p.x, p.z), p.z)


func _multimesh(node_name: String) -> MultiMesh:
	var node := get_node_or_null(node_name) as MultiMeshInstance3D
	return node.multimesh if node != null else null


## Moves instance `i` of `mm` to `at`, keeping its turn and size, or folds
## it away to nothing when it isn't `shown`.
func _move_instance(mm: MultiMesh, i: int, at: Vector3, shown: bool) -> void:
	if mm == null or i >= mm.instance_count:
		return
	if not _bases.has(mm):
		var first: Array[Basis] = []
		for k in mm.instance_count:
			first.append(mm.get_instance_transform(k).basis)
		_bases[mm] = first
	var basis: Basis = _bases[mm][i]
	mm.set_instance_transform(i, Transform3D(basis if shown else basis.scaled(Vector3.ZERO), at))


func card_count() -> int:
	var node := get_node_or_null("CrowdCards") as MultiMeshInstance3D
	return node.multimesh.instance_count if node != null else 0


# --- Crowd reactions ------------------------------------------------------

## Spectators react to a shot the way the crowd sounds (Commentary.Crowd):
## a roar has everyone celebrating, a cheer most of them, polite applause
## a few, a groan or an "ooh" some of them in dismay. Each reacts a moment
## apart, then settles back to standing.
func react(crowd: int) -> void:
	var clip := &"celebrate"
	var share := 0.0
	match crowd:
		Commentary.Crowd.ROAR:
			share = 1.0
		Commentary.Crowd.CHEER:
			share = 0.6
		Commentary.Crowd.POLITE:
			share = 0.25
		Commentary.Crowd.GROAN, Commentary.Crowd.OOH:
			clip = &"upset"
			share = 0.45
	if share <= 0.0 or not is_inside_tree():
		return
	for c in get_children():
		if not c is FreeGolfer or randf() > share:
			continue
		var player := c.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if player == null or not player.has_animation(clip):
			continue
		get_tree().create_timer(randf_range(0.1, 0.9)).timeout.connect(_react_one.bind(player, clip, c, int(c.get_meta(&"serial", 0))))


## `who` is a Variant: the hole can end, freeing the spectator, before the
## timer fires, and a freed object can't be passed as an AnimationPlayer.
static func _react_one(who: Variant, clip: StringName, person: Variant = null, serial := 0) -> void:
	if not is_instance_valid(who):
		return
	# Gone on to the next hole's gallery in the meantime.
	if is_instance_valid(person) and int((person as Node).get_meta(&"serial", 0)) != serial:
		return
	var player := who as AnimationPlayer
	if player.has_meta(&"arms"):
		(player.get_meta(&"arms") as CrowdArms).set_on(false)  # the clip has its own
	player.speed_scale = 1.0
	player.play(clip, 0.25)
	if not player.animation_finished.is_connected(_on_reacted):
		player.animation_finished.connect(_on_reacted.bind(player))


static func _on_reacted(_clip: StringName, player: AnimationPlayer) -> void:
	_stand(player)


## Stands a spectator upright: the rig's standing idle (weight shifts and
## breathing), or, for a rig without one, a still frame of the walk where
## the feet pass.
## The arm pose for a draw `u` in [0, 1), by ARM_SHARES.
static func arm_pose(u: float) -> CrowdArms.Pose:
	var total := 0.0
	for p: CrowdArms.Pose in ARM_SHARES:
		total += ARM_SHARES[p]
		if u < total:
			return p
	return CrowdArms.Pose.HANGING


static func _stand(player: AnimationPlayer) -> void:
	if player.has_meta(&"arms"):
		(player.get_meta(&"arms") as CrowdArms).set_on(true)
	# The rig's own standing clip (upright, weight shifts, breathing), each
	# spectator at their own point in it and pace, so the crowd doesn't
	# sway in step.
	if player.has_animation(&"idle"):
		player.get_animation(&"idle").loop_mode = Animation.LOOP_LINEAR
		player.play(&"idle", 0.3)
		player.seek(randf() * player.current_animation_length, true)
		player.speed_scale = randf_range(0.85, 1.15)
		return
	if not player.has_animation(&"walk"):
		return
	# Held still with a zero speed rather than paused, so the pose still
	# applies when the crowd is built before it joins the scene.
	player.play(&"walk", 0.0)
	player.seek(float(player.get_meta(&"stand", STAND_FRAMES[0])), true)
	player.speed_scale = 0.0


# --- Grandstand ------------------------------------------------------------

## The grandstands as solid boxes, for the TV cameras to keep out of and
## for the ball to hit (the round hands them to the terrain as its
## hole_obstacles).
var camera_blockers: ObstacleField
## Each grandstand's footprint: [front centre, facing, half width, depth].
var _stands: Array = []
## A ball at rest this close to a stand gets free relief.
const STAND_RELIEF_REACH := 1.0
## Dropped this far clear of the stand.
const STAND_RELIEF_CLEAR := 1.5

## A temporary tournament grandstand, the kind built behind the 18th green
## and round par 3s: aluminium bleacher rows on a scaffold, a dark green
## skirt round the sides and front, and a rail along the back. Real scale
## from tour photos and bleacher specs: rows 0.85 m deep rising 0.42 m, the
## first row 1.0 m up behind the front hoarding, 24 m wide.
const STAND_ROWS := 8
const STAND_TREAD := 0.85
const STAND_RISE := 0.42
const STAND_FIRST := 1.0
const STAND_WIDTH := 24.0
const STAND_RAIL := 1.05
## How far behind the green rope the front of the stand stands.
const STAND_BACK := 6.0
## The tee stand: narrower, past the crowd cards beside the tee rope, and
## where along the tee to try it (metres ahead of the tee markers).
const TEE_STAND_WIDTH := 16.0
const TEE_STAND_GAP := 1.5
const TEE_STAND_ALONG: Array[float] = [12.0, 4.0, 20.0]
const STAND_SEAT := 0.55  ## seat width per spectator
const STAND_FULL := 0.8  ## share of seats taken
const STEP_COLOUR := Color(0.78, 0.79, 0.8)
## The open back of each row under the seat plank, in shade: it draws the
## lines between the rows that make a stand read as seating, not a ramp.
const RISER_COLOUR := Color(0.5, 0.51, 0.52)
const SKIRT_COLOUR := Color(0.13, 0.3, 0.19)
## The white tube rails along the front, sides and back (tour stands are
## railed all round), and the gap between their posts.
const RAIL_COLOUR := Color(0.9, 0.91, 0.9)
const RAIL_TUBE := 0.05
const RAIL_POST_GAP := 2.0
## Seated people show from the top of the head to the hips (the row in
## front hides the rest): that share of a CrowdImpostors cell.
const SEATED_CUT := 0.48


## Whether a hole gets its grandstand behind the green: par 3s and the last
## hole always, other holes by their number (about half), so the same holes
## get them every round. A replay finds the stands from the shot record
## (ShotRecord.stands, stand_obstacles), so this choice needn't be replayed.
static func green_stand(hole: HoleData, last: bool) -> bool:
	return hole.par == 3 or last or posmod(hash(hole.number * 7919 + 13), 2) == 0


static func stand_depth() -> float:
	return STAND_ROWS * STAND_TREAD


## Where the tee shot is played toward: the route's first point off the
## tee, or the pin (what GolfRound builds the gallery toward).
static func first_leg(hole: HoleData) -> Vector3:
	for r in hole.route:
		if Vector2(hole.tee.x, hole.tee.z).distance_to(r) > 1.0:
			return Vector3(r.x, hole.tee.y, r.y)
	return hole.pin


## The solid boxes of the grandstands build() puts up on `hole` with
## `stand` on, without building them: a replay needs them where the round
## had them, for the shots that hit one (ShotRecord.stands).
static func stand_obstacles(hole: HoleData) -> ObstacleField:
	var field := ObstacleField.new()
	var at := grandstand_spot(hole)
	if not at.is_empty():
		_stand_box(field, hole.terrain, at[0], at[1], STAND_WIDTH)
	if hole.par == 3:
		var tee_at := tee_stand_spot(hole, first_leg(hole))
		if not tee_at.is_empty():
			_stand_box(field, hole.terrain, tee_at[0], tee_at[1], TEE_STAND_WIDTH)
	field.finalize()
	return field


## The stand's floor: level on the highest ground under it, so no corner
## sinks into a slope. [base, lowest ground].
static func _stand_base(terrain: CourseTerrain, front: Vector3, facing: Vector3, width: float) -> Vector2:
	var side := Vector3.UP.cross(facing)
	var depth := stand_depth()
	var base := front.y
	var low := front.y
	for i in 3:
		for j in 3:
			var p := front + side * ((i / 2.0 - 0.5) * width) - facing * (j / 2.0 * depth)
			var h := terrain.height_at(p.x, p.z)
			base = maxf(base, h)
			low = minf(low, h)
	return Vector2(base, low)


static func _stand_box(field: ObstacleField, terrain: CourseTerrain, front: Vector3, facing: Vector3, width: float) -> void:
	var side := Vector3.UP.cross(facing)
	var depth := stand_depth()
	var base := _stand_base(terrain, front, facing, width).x
	var height := STAND_FIRST + STAND_ROWS * STAND_RISE + STAND_RAIL
	var centre := Vector3(front.x, base + height * 0.5, front.z) - facing * depth * 0.5
	field.add_box(centre, Basis(side, Vector3.UP, -facing), Vector3(width * 0.5, height * 0.5, depth * 0.5), ObstacleField.Kind.SOLID)


## Where a grandstand fits behind the green: [front centre, facing
## direction (toward the pin)], or empty if water, sand, a green or a tree
## is in the way whichever way it is tried.
static func grandstand_spot(hole: HoleData) -> Array:
	var t := hole.terrain
	var back := Vector3(hole.pin.x - hole.tee.x, 0.0, hole.pin.z - hole.tee.z)
	back = Vector3(0, 0, 1) if back.length() < 0.01 else back.normalized()
	for turn_deg: float in [0.0, 25.0, -25.0, 50.0, -50.0]:
		var d := back.rotated(Vector3.UP, deg_to_rad(turn_deg))
		var front := hole.pin + d * (_green_edge(t, hole.pin, d) + GREEN_MARGIN + STAND_BACK)
		if _stand_clear(hole, front, -d):
			return [Vector3(front.x, t.height_at(front.x, front.z), front.z), -d]
	return []


## Where a smaller grandstand fits beside the tee, past the crowd along
## the tee rope and a little ahead of the tee, looking across at the
## golfer: [front centre, facing], or empty if nothing fits either side.
## Tour par 3s often have one (the tee shot is the show there).
static func tee_stand_spot(hole: HoleData, toward: Vector3) -> Array:
	var t := hole.terrain
	var dir := Vector3(toward.x - hole.tee.x, 0.0, toward.z - hole.tee.z)
	dir = Vector3(0, 0, 1) if dir.length() < 0.01 else dir.normalized()
	var side := Vector3.UP.cross(dir)
	for along: float in TEE_STAND_ALONG:
		for s: float in [1.0, -1.0]:
			var out := side * s
			var front := hole.tee + dir * along + out * (TEE_SIDE + CARD_FAR + TEE_STAND_GAP)
			if _stand_clear(hole, front, -out, TEE_STAND_WIDTH):
				return [Vector3(front.x, t.height_at(front.x, front.z), front.z), -out]
	return []


static func _stand_clear(hole: HoleData, front: Vector3, facing: Vector3, width := STAND_WIDTH) -> bool:
	var side := Vector3.UP.cross(facing)
	var depth := stand_depth() + 1.0
	for i in 5:
		for j in 3:
			var p := front + side * ((i / 4.0 - 0.5) * width) - facing * (j / 2.0 * depth)
			var s := hole.terrain.surface_at(p.x, p.z)
			# Never on the ground in play: hazards, greens, tees, fairways.
			if s == Surface.Type.WATER or s == Surface.Type.SAND or s == Surface.Type.GREEN \
					or s == Surface.Type.TEE or s == Surface.Type.FAIRWAY or s == Surface.Type.FRINGE:
				return false
	var centre := front - facing * (depth * 0.5)
	var reach := Vector2(width * 0.5, depth * 0.5).length() + 3.0
	for o in hole.objects:
		if Vector2(o.position.x - centre.x, o.position.z - centre.z).length() < reach:
			return false
	return true


## Free relief from a grandstand (a temporary immovable obstruction): where
## a ball at rest on, under or against one is dropped, clear of it on the
## side nearest the ball and no nearer the hole where that can be, or
## Vector3.INF when the ball is clear of every stand.
##
## A stand in the line of sight to the hole gives relief too (the tour's
## local rule for temporary immovable obstructions): a ball that ran on
## past the green and came to rest a few metres behind a stand had its
## whole aim view filled by the stand's green back wall, with no way to
## see or play at the flag. It is moved round the hole, at the same
## distance, to the nearest spot with a clear view of the flag.
func stand_relief(ball: Vector3, pin: Vector3) -> Vector3:
	var near := _contact_relief(ball, pin)
	var sight := _sight_relief(near if near != Vector3.INF else ball, pin)
	return sight if sight != Vector3.INF else near


## Line-of-sight relief applies within this distance of a stand.
const STAND_SIGHT_REACH := 40.0
## Searched round the hole in steps this long, up to this far each way.
const STAND_SIGHT_STEP := 0.5
const STAND_SIGHT_MAX := 60.0
const EYE_HEIGHT := 1.5


## Whether the flag can be seen from `p` past every grandstand.
func stand_sight_clear(p: Vector3, pin: Vector3) -> bool:
	if camera_blockers == null or _stands.is_empty():
		return true
	return camera_blockers.segment_hit(p + Vector3.UP * EYE_HEIGHT, pin + Vector3.UP * EYE_HEIGHT).is_empty()


func _sight_relief(ball: Vector3, pin: Vector3) -> Vector3:
	if _terrain == null or stand_sight_clear(ball, pin):
		return Vector3.INF
	var close := false
	for st: Array in _stands:
		if Vector2(ball.x - (st[0] as Vector3).x, ball.z - (st[0] as Vector3).z).length() < STAND_SIGHT_REACH + float(st[2]):
			close = true
	if not close:
		return Vector3.INF
	var r := Vector2(ball.x - pin.x, ball.z - pin.z).length()
	if r < 1.0:
		return Vector3.INF
	var base := atan2(ball.z - pin.z, ball.x - pin.x)
	var step := STAND_SIGHT_STEP / r
	var extra := int(ceil(STAND_RELIEF_CLEAR * 2.0 / STAND_SIGHT_STEP))
	for k in range(1, int(STAND_SIGHT_MAX / STAND_SIGHT_STEP) + 1):
		for sgn: float in [1.0, -1.0]:
			var q := _arc_spot(pin, r, base + sgn * k * step)
			if not _droppable_spot(q, pin):
				continue
			# Clear, then a little further on for room to swing and see.
			var q2 := _arc_spot(pin, r, base + sgn * (k + extra) * step)
			if _droppable_spot(q2, pin):
				return q2
			return q
	return Vector3.INF


func _arc_spot(pin: Vector3, r: float, a: float) -> Vector3:
	var x := pin.x + cos(a) * r
	var z := pin.z + sin(a) * r
	return Vector3(x, _terrain.height_at(x, z), z)


func _droppable_spot(q: Vector3, pin: Vector3) -> bool:
	var surf := _terrain.surface_at(q.x, q.z)
	if surf == Surface.Type.WATER or surf == Surface.Type.OUT_OF_BOUNDS or surf == Surface.Type.GREEN:
		return false
	return stand_sight_clear(q, pin) and _contact_relief(q, pin) == Vector3.INF


## Relief from a stand the ball is on, under or against (within
## STAND_RELIEF_REACH), or Vector3.INF.
func _contact_relief(ball: Vector3, pin: Vector3) -> Vector3:
	for st: Array in _stands:
		var front: Vector3 = st[0]
		var facing: Vector3 = st[1]
		var half: float = st[2]
		var depth: float = st[3]
		var side := Vector3.UP.cross(facing)
		var rel := Vector3(ball.x - front.x, 0.0, ball.z - front.z)
		var u := rel.dot(side)  # across
		var v := -rel.dot(facing)  # back from the front, 0..depth
		var reach := STAND_RELIEF_REACH
		if absf(u) > half + reach or v < -reach or v > depth + reach:
			continue
		var out := [
			front + side * u + facing * STAND_RELIEF_CLEAR,
			front + side * u - facing * (depth + STAND_RELIEF_CLEAR),
			front + side * (half + STAND_RELIEF_CLEAR) - facing * clampf(v, 0.0, depth),
			front - side * (half + STAND_RELIEF_CLEAR) - facing * clampf(v, 0.0, depth),
		]
		var to_pin := Vector2(ball.x - pin.x, ball.z - pin.z).length()
		var best := Vector3.INF
		var best_d := INF
		for no_nearer in [true, false]:
			for p: Vector3 in out:
				if no_nearer and Vector2(p.x - pin.x, p.z - pin.z).length() < to_pin:
					continue
				var d := Vector2(p.x - ball.x, p.z - ball.z).length()
				if d < best_d:
					best_d = d
					best = p
			if best != Vector3.INF:
				break
		return Vector3(best.x, _terrain.height_at(best.x, best.z) if _terrain != null else ball.y, best.z)
	return Vector3.INF


func _build_grandstand(terrain: CourseTerrain, front: Vector3, facing: Vector3, seed_value: int, width := STAND_WIDTH, node_name := "Grandstand") -> void:
	var side := Vector3.UP.cross(facing)
	var depth := stand_depth()
	# Level on the highest ground under it, so no corner sinks into a slope.
	var floor_at := _stand_base(terrain, front, facing, width)
	var base := floor_at.x
	var low := floor_at.y
	var stand := Node3D.new()
	stand.name = node_name
	add_child(stand)
	stand.transform = Transform3D(Basis(side, Vector3.UP, -facing), Vector3(front.x, base, front.z))
	# Hidden, seats, crowd and all, when a hill stands between it and the
	# camera (GolfRound._update_occlusion): judged at its front's middle and
	# ends, up to the top row's heads.
	stand.set_meta("occlusion_reach", width * 0.5)
	stand.set_meta("occlusion_height", STAND_ROWS * STAND_RISE + STAND_RAIL + 1.0)
	_stands.append([front, facing, width * 0.5, depth])
	if camera_blockers != null:
		_stand_box(camera_blockers, terrain, front, facing, width)
	# In the stand's frame: x across, y up, +z back (away from the green).
	var w := width * 0.5
	var floor_y := low - base - 0.3
	var top := STAND_FIRST + (STAND_ROWS - 1) * STAND_RISE
	var steps := SurfaceTool.new()
	steps.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in STAND_ROWS:
		var y := STAND_FIRST + r * STAND_RISE
		var z0 := r * STAND_TREAD
		# The tread and, below it, the riser down to the row in front.
		_quad(steps, Vector3(-w, y, z0), Vector3(w, y, z0), Vector3(w, y, z0 + STAND_TREAD), Vector3(-w, y, z0 + STAND_TREAD))
	steps.generate_normals()
	stand.add_child(_mesh(steps, STEP_COLOUR, 0.45))
	var risers := SurfaceTool.new()
	risers.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in STAND_ROWS:
		var y := STAND_FIRST + r * STAND_RISE
		var z0 := r * STAND_TREAD
		_quad(risers, Vector3(-w, y - STAND_RISE, z0), Vector3(w, y - STAND_RISE, z0), Vector3(w, y, z0), Vector3(-w, y, z0))
	risers.generate_normals()
	stand.add_child(_mesh(risers, RISER_COLOUR, 0.7))
	var skirt := SurfaceTool.new()
	skirt.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The front hoarding, and the back skirted up to the top row: above it
	# only the rail, so a sun from behind the stand still lights the seats.
	_quad(skirt, Vector3(-w, floor_y, -0.02), Vector3(w, floor_y, -0.02), Vector3(w, STAND_FIRST + 0.1, -0.02), Vector3(-w, STAND_FIRST + 0.1, -0.02))
	_quad(skirt, Vector3(w, floor_y, depth), Vector3(-w, floor_y, depth), Vector3(-w, top, depth), Vector3(w, top, depth))
	# The two sides, stepped with the rows.
	for sx: float in [-w, w]:
		for r in STAND_ROWS:
			var y := STAND_FIRST + r * STAND_RISE
			var z0 := r * STAND_TREAD
			var a := Vector3(sx, floor_y, z0)
			var b := Vector3(sx, floor_y, z0 + STAND_TREAD)
			var c := Vector3(sx, y + 0.12, z0 + STAND_TREAD)
			var d := Vector3(sx, y + 0.12, z0)
			if sx < 0.0:
				_quad(skirt, b, a, d, c)
			else:
				_quad(skirt, a, b, c, d)
	skirt.generate_normals()
	stand.add_child(_mesh(skirt, SKIRT_COLOUR, 0.8))
	stand.add_child(_mesh(_rails(w, depth, top), RAIL_COLOUR, 0.35))
	_seat_crowd(stand, seed_value, width)


## The stand's rails in its own frame: a top and a middle rail with posts
## along the front over the hoarding, up both stepped sides and along the
## back.
static func _rails(w: float, depth: float, top: float) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var runs: Array = []
	var front_y := STAND_FIRST + 0.1
	runs.append([Vector3(-w, front_y, -0.02), Vector3(w, front_y, -0.02)])
	runs.append([Vector3(-w, top, depth), Vector3(w, top, depth)])
	for sx: float in [-w, w]:
		runs.append([Vector3(sx, front_y, -0.02), Vector3(sx, top, depth - STAND_TREAD)])
		runs.append([Vector3(sx, top, depth - STAND_TREAD), Vector3(sx, top, depth)])
	for run: Array in runs:
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		for k: float in [STAND_RAIL, STAND_RAIL * 0.5]:
			_bar(st, a + Vector3.UP * k, b + Vector3.UP * k)
		var posts := maxi(1, ceili(a.distance_to(b) / RAIL_POST_GAP))
		for i in posts + 1:
			var p := a.lerp(b, float(i) / posts)
			_bar(st, p, p + Vector3.UP * STAND_RAIL)
	st.generate_normals()
	return st


## A square tube RAIL_TUBE across from `a` to `b`.
static func _bar(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var along := (b - a).normalized()
	var u := Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT
	var x := along.cross(u).normalized() * RAIL_TUBE * 0.5
	var y := along.cross(x).normalized() * RAIL_TUBE * 0.5
	var c := [x + y, -x + y, -x - y, x - y]
	for i in 4:
		var p: Vector3 = c[i]
		var q: Vector3 = c[(i + 1) % 4]
		_quad(st, a + q, a + p, b + p, b + q)


func _seat_crowd(stand: Node3D, seed_value: int, width: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 3
	var seats: Array[Vector3] = []
	var per_row := int(width / STAND_SEAT) - 1
	for r in STAND_ROWS:
		for k in per_row:
			if rng.randf() < STAND_FULL:
				var x := (k + 0.5 - per_row * 0.5) * STAND_SEAT + rng.randf_range(-0.06, 0.06)
				seats.append(Vector3(x, STAND_FIRST + r * STAND_RISE, r * STAND_TREAD + 0.35))
	if seats.is_empty():
		return
	# Seated people: the crowd cards' baked people (CrowdImpostors), head
	# to hips, all facing the green, as one instanced card each. At
	# grandstand distance from the cameras that reads as a full stand
	# without paying for 3D people.
	var quad := QuadMesh.new()
	quad.size = Vector2(CARD_WIDTH / 1.8, 1.0)  # scaled by each person's height
	quad.center_offset = Vector3(0.0, 0.5, 0.0)
	var mat := CrowdImpostors.material()
	mat.set_shader_parameter("cut", SEATED_CUT)
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = seats.size()
	for i in seats.size():
		var h := clampf(rng.randfn(1.72, 0.09), 1.5, 1.98)
		var at := seats[i] + Vector3(0, 0.02, rng.randf_range(-0.04, 0.04))
		# The people face the stand's -z (the green), turned a little.
		var yaw := rng.randf_range(-0.25, 0.25)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(h, h, h)), at))
		mm.set_instance_color(i, PlayerLook.CLOTH_COLOURS[rng.randi_range(0, PlayerLook.CLOTH_COLOURS.size() - 1)][1])
		var legs: Color = PlayerLook.CLOTH_COLOURS[rng.randi_range(0, PlayerLook.CLOTH_COLOURS.size() - 1)][1]
		mm.set_instance_custom_data(i, Color(legs.r, legs.g, legs.b, rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.name = "Seated"
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stand.add_child(mi)


## Two triangles a b c, a c d; the normal (generate_normals) points to the
## side from which a, b, c, d run anticlockwise.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)


static func _mesh(st: SurfaceTool, colour: Color, roughness: float) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = roughness
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	# A real stand's seat planks have open gaps and an open back, so the sun
	# comes through between the rows; solid steps shadowing each other
	# would put the whole stand in shade whenever the sun is behind it.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func seated_count() -> int:
	var stand := get_node_or_null("Grandstand")
	if stand == null:
		return 0
	for c in stand.get_children():
		if c is MultiMeshInstance3D:
			return (c as MultiMeshInstance3D).multimesh.instance_count
	return 0


func crowd_count() -> int:
	var n := 0
	for c in get_children():
		if c is FreeGolfer:
			n += 1
	return n
