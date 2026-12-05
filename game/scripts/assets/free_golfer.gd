class_name FreeGolfer
extends GolferRig
## The golfer used without the original game files: a realistic person built
## from MakeHuman's CC0 assets, dressed and shaped by the player's look
## (PlayerLook, from the player creator). The skeleton, clubs and animations
## are in the glTF written by tools/golfer/build_free_golfer.py, moving with
## motion capture retargeted by tools/golfer/mocap_swing.py: the address
## (with a look at the target), swing, putt, walk and reactions. At each new
## ball the golfer takes the club from the stand bag, walks round behind the
## ball to look down the line and steps in; on the green they first crouch
## behind the ball to read the putt. GolferFeet plants the feet
## on slopes, GolferLook turns the head to follow the ball and
## GolferHands keeps the right hand on the club for any body shape;
## GolferArms keeps the arms out of a deeper chest than the mocap actor's;
## GolferTwist spreads the forearms' and thighs' roll down
## their length so the skin doesn't wring.
## The body, clothes and hair come from the look pack (GolferParts), baked
## into plain meshes for the look.
## PlaceholderGolferAssets falls back to PlaceholderGolfer if either file is
## missing.

const SCENE_PATH := "res://assets/golfer/free_golfer.glb"
const SPECTATOR_TEXTURE := 512
const BLEND_TIME := 0.15
const REACT_BLEND := 0.4  ## out of the finish into a reaction
const LOOPING: Array[StringName] = [&"address", &"address_iron", &"address_putt", &"walk"]
## Address clips whose arms (and club) are held as the swing clip starts
## (hold_arms): Michael's takes address with a 20 (iron) to 28 (driver)
## degree forward press, the head soled 20 to 30 cm behind the ball, and
## the backswing then starts from the head at the ball.
const ADDRESS_ARMS := {&"address": &"backswing", &"address_iron": &"backswing_iron"}
## Clips with an iron version (`_iron`): a shorter, more upright club, so he
## stands closer to the ball and bends over more.
const IRON_CLIPS: Array[StringName] = [&"address", &"backswing", &"swing"]
## The walk up to a new ball: from this far behind the address spot, at the
## mocap walk's own speed (so the feet don't slide), easing into address.
const WALK_FROM := 2.2
## Measured from the clip's planted feet (0.74 m/s at full size, times
## the model's scale): at 0.89 the feet skated forward a fifth of each step.
const WALK_SPEED := 0.74
## He turns to face the ball over his last steps in, as people do, rather
## than spinning on the spot as he stops.
const TURN_IN := 0.7
const WALK_SETTLE := 0.35
## A move of more than this between addresses is a new ball.
const NEW_BALL := 0.5
## Where a putt is read from: crouched off to his side of the line, part
## way to the hole, looking across it at the slope, in the rig's frame
## (the target is -x). Behind the ball he crouched two metres in front of
## the putting camera, his back filling a third of the screen; from here he
## is a figure to one side of the line, as on TV. READ_AHEAD is how far
## towards the hole (at most READ_SHARE of a short putt).
const READ_SIDE := 1.4
const READ_AHEAD := 1.0
const READ_SHARE := 0.4
## Before a full shot: behind the ball, looking at the target for
## SURVEY_TIME seconds before walking in, as tour players do. He stands a
## step back and to his side of the target line rather than on it: on the
## line he stood a metre in front of the aim camera, his back filling the
## screen.
const SURVEY_SPOT := Vector3(1.1, 0.0, 0.5)
const SURVEY_TIME := 1.6
## Taking the club from the stand bag (pull_club, mocap_swing.py PULL_KEYS):
## the golfer stands on the bag's pocket side facing the way it leans, the
## bag's foot at PULL_BAG_FOOT in the rig's frame (as in the bake), lifts a
## club out by the shaft under its head (they stand heads up) and takes the
## grip in the left hand. The club shows from PULL_GRAB s, when the right
## hand closes on it.
## A bag further than PULL_MAX from the address spot is left alone.
const PULL_BAG_FOOT := Vector3(0.40, 0.0, 0.06)
const PULL_GRAB := 0.62
const PULL_MAX := 6.0
## Where the club meets the ball, seconds into the clip at normal speed:
## swing and swing_iron start at the top, the putt at address (Michael's
## Mixamo takes, tools/golfer/mixamo_bake.py prints them).
## The default: each body's own moment is measured with its strike
## (fit_strike, _impact_t), where the face's centre reaches the ball.
const SWING_IMPACT := 0.2667
## Where the backswing stops, seconds into its clip (driver, then irons):
## the takes swing on past parallel (the driver's shaft 33 degrees below
## level at the clip's end, the irons' 31), a long amateur's swing. A tour
## driver stops at about parallel and an iron short of it, so a full
## backswing ends here: the driver's shaft 13 degrees past level, the
## irons' 9 short of it (game/tests/golfer_pose_render.gd, side views).
const BACKSWING_TOP := 0.75
const BACKSWING_TOP_IRON := 0.70
const PUTT_IMPACT := 1.0
## The top of the putt's backstroke, seconds into the putt clip (the trail
## hand furthest back in the bake): a stroke the player drives is held
## from address up to here, then brought through to PUTT_IMPACT.
const PUTT_TOP := 0.63
## Each golfer's own tempo (speed of the backswing, swing and putt),
## picked from the look: tour downswings run ~0.25 s (quick players) to
## ~0.33 s (smooth ones).
const TEMPO_MIN := 0.9
const TEMPO_MAX := 1.15
## Everything else plays this much faster or slower each time, and a
## looping clip starts at a random point, so no two shots look the same.
const SPEED_JITTER := 0.06
## Each club head's toe, heel, sole, top and tip in the club bone's frame,
## for GolferFeet to keep out of the ground (read from the glb after
## tools/golfer/club_length.py; rerun if the club meshes change).
const CLUB_HEAD_POINTS := {
	"driver": [Vector3(-0.036, -0.149, -1.17), Vector3(0.073, -0.134, -1.16), Vector3(0.016, -0.192, -1.124), Vector3(-0.001, -0.092, -1.182), Vector3(0.015, -0.112, -1.211)],
	"iron": [Vector3(-0.027, -0.141, -0.906), Vector3(0.017, -0.08, -0.917), Vector3(-0.027, -0.148, -0.921), Vector3(0.004, -0.062, -0.934), Vector3(-0.007, -0.084, -0.967)],
	"putter": [Vector3(-0.024, -0.128, -0.818), Vector3(0.016, -0.13, -0.884), Vector3(0.012, -0.152, -0.891), Vector3(-0.009, -0.055, -0.92), Vector3(0.011, -0.065, -0.939)],
}
## How the putter is fitted to the body (_fit_clubs): its head mesh, the
## clip and the moment of it, and the sole's height over the green there
## (tools/golfer/club_length.py).
const CLUB_FIT := {
	"putter": ["Putter_head", &"address_putt", Vector2(0.5, 0.0), 0.003],
}
## The driver and irons (_fit_swings): head mesh, address clip, swing clip
## and the seconds to look for impact in.
const SWING_FIT := {
	"iron": ["Iron_head", &"address_iron", &"swing_iron", Vector2(0.15, 0.4)],
	"driver": ["Driver_head", &"address", &"swing", Vector2(0.15, 0.4)],
}
## The putter face this far behind the ball at address.
const PUTT_GAP := 0.012
const BALL_RADIUS := 0.02135
## The most a grip may be choked down (metres; negative lets it out):
## further and the right hand would come off the bottom of the grip.
const CLUB_CHOKE := Vector2(-0.02, 0.1)
const SURVEY_JITTER := 0.5  ## seconds either side of SURVEY_TIME
const SWING_CLIPS: Array[StringName] = [&"backswing", &"swing", &"backswing_iron", &"swing_iron", &"putt"]
## Where the ball sits in the rig (GolferRig): a taller or shorter golfer is
## scaled about this point, so the club still meets the ball.
const BALL := Vector3(0.0, 0.0, -0.75)
## Round the rig's root (on the ground under the hips), the space a body
## can fill in any pose: 1.4 m out each way for arms and a long stride,
## from under the ground (a sunk foot) to arms overhead on a tall person.
const BODY_REACH := AABB(Vector3(-1.4, -0.4, -1.4), Vector3(2.8, 3.0, 2.8))
## The left hand's bones, for the glove (with hand_l).
const GLOVE_FINGERS := ["thumb", "index", "middle", "ring", "pinky"]
## Clips with alternatives baked as name_2, name_3 (Michael's takes): one
## is picked at random each time.
const VARIED: Array[StringName] = [&"celebrate", &"fist_pump", &"slump", &"upset", &"post_shot", &"tee_up"]
## Seconds he holds the finish before the after-shot reaction (post_shot).
const FINISH_HOLD := 1.2
const SHAFT_COLOURS := {"steel": Color(0.75, 0.76, 0.78), "graphite": Color(0.16, 0.17, 0.19), "black": Color(0.04, 0.04, 0.045)}

## Downswings driven by the input reach impact this far into it (the
## swing clip is followed from the top up to here).
const IMPACT_NEAR := 0.97

var look: PlayerLook
## The swing clip the player's input is driving (follow_backswing,
## follow_downswing), or empty.
var _following := &""
var _follow_f := 0.0
## Where play(&"putt") started the putt clip, seconds in: 0 from address,
## or as far as the player's stroke had brought the putter.
var _putt_from := 0.0
## False to settle into address on the spot (the player creator's preview).
var walk_in := true
## Largest texture side for this golfer's look (0: the pack's own). The
## crowd uses SPECTATOR_TEXTURE: six realistic people at full size would
## take some 300 MB of video memory for faces seen from 20 m.
var texture_cap := 0
var _model: Node3D
var _player: AnimationPlayer
var _skeleton: Skeleton3D
var _base_rests: Array[Transform3D] = []
var _look_nodes: Array[Node] = []
var _driver: Array[Node3D] = []
var _putter: Array[Node3D] = []
var _iron_meshes: Array[Node3D] = []
var _iron := false
var _putting := false
## Each club fitted to this body (_fit_clubs): club -> [the club bone's
## slide in its own frame (choked down the grip), the body's slide in the
## skeleton's frame].
var _fits := {}
## Where the model sits at address: off the origin when it is scaled for
## height (it is scaled about the ball).
var _rest := Vector3.ZERO
var _walk: Tween
var _bag: Node3D
## Taking the club from the bag or walking from it (busy()).
var _busy := false
## Which way he faces walking from the bag (rotation.y, unwrapped).
var _walk_yaw := 0.0
var _last_spot := Vector3.INF
## How far this shot is from the hole (set_shot), for where a putt is read.
var _to_hole := 10.0
## The clip he settles into at the end of the walk in (a club change on
## the way takes effect there).
var _walk_clip := &"address"
## A club in his hands (not on the way to the bag for one).
var _holding := true
var _look: GolferLook
## This golfer's swing tempo (TEMPO_MIN..TEMPO_MAX), from the look.
var tempo := 1.0
var _rng := RandomNumberGenerator.new()
## The speed the clip playing now runs at (the walk moves with it).
var _speed := 1.0
var _feet: GolferFeet
var _hands: GolferHands
var _wrists: GolferWrists  ## forearm roll kept in range (the shoulder takes the rest)
var _twist: GolferTwist
var _cloth: GolferCloth
## Forearm and neck muscles working through the swing; none on spectators.
var _flex: GolferFlex
var _arms: GolferArms
## This shot's ball is on a tee (set_teed): he tees it up before his setup.
var _teed := false
## How far up the tee peg the ball sits (set_teed), metres.
var _lift := 0.0
## The strike needs fitting again (fit_strike): new body, club, lie or ball.
var _strike_dirty := true
## Each strike clip's moment of impact for this body, seconds (fit_strike).
var _impact_t: Dictionary[StringName, float] = {}
## The strike clip playing last frame and how far in it was (_process
## draws the frame of impact).
var _last_clip := &""
var _last_pos := 0.0
## fit_strike's probe reads the club here once every modifier has run.
var _probe_club := Transform3D()
var _probing := false


## Null if the model or the look pack is missing, or the model has no
## animations.
static func create(p_look: PlayerLook = null, p_texture_cap := 0) -> FreeGolfer:
	if not ResourceLoader.exists(SCENE_PATH) or GolferParts.shared() == null:
		return null
	var scene := load(SCENE_PATH) as PackedScene
	if scene == null:
		return null
	var model := scene.instantiate() as Node3D
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if player == null or skeletons.is_empty():
		model.free()
		return null
	var golfer := FreeGolfer.new()
	golfer.texture_cap = p_texture_cap
	golfer.add_child(model)
	golfer._model = model
	golfer._player = player
	golfer._skeleton = skeletons[0]
	var twist := GolferTwist.rig(golfer._skeleton)
	# Before GolferFeet: its leg IK keeps the knee in the plane it finds.
	golfer._skeleton.add_child(GolferKnees.new())
	golfer._feet = GolferFeet.new()
	golfer._feet.player = player
	golfer._skeleton.add_child(golfer._feet)
	golfer._look = GolferLook.new()
	golfer._skeleton.add_child(golfer._look)
	golfer._arms = GolferArms.new()
	golfer._skeleton.add_child(golfer._arms)
	golfer._hands = GolferHands.new()
	golfer._skeleton.add_child(golfer._hands)
	golfer._hands.read_grips(golfer._skeleton, player)
	# After the hand IK: a forearm rolled past its range turns at the
	# shoulder instead, the hand (and club) held where it is.
	golfer._wrists = GolferWrists.new()
	golfer._skeleton.add_child(golfer._wrists)
	golfer._skeleton.skeleton_updated.connect(golfer._on_probe_pose)
	# After the AnimationPlayer each frame: _process draws the frame of impact.
	golfer.process_priority = 1
	golfer._skeleton.add_child(twist)
	golfer._twist = twist
	golfer._cloth = GolferCloth.new()
	golfer._skeleton.add_child(golfer._cloth)
	if p_texture_cap == 0:
		golfer._flex = GolferFlex.new()
		golfer._skeleton.add_child(golfer._flex)
	for i in golfer._skeleton.get_bone_count():
		golfer._base_rests.append(golfer._skeleton.get_bone_rest(i))
	for anim_name in LOOPING:
		if player.has_animation(anim_name):
			player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	for anim_name: StringName in ADDRESS_ARMS:
		hold_arms(golfer._skeleton, player, anim_name, ADDRESS_ARMS[anim_name])
	for node in model.find_children("*", "MeshInstance3D", true, false):
		if node.name.begins_with("Driver"):
			golfer._driver.append(node)
		elif node.name.begins_with("Putter"):
			golfer._putter.append(node)
		elif node.name.begins_with("Iron"):
			golfer._iron_meshes.append(node)
	player.animation_finished.connect(golfer._on_clip_done)
	golfer._show_putter(false)
	golfer.apply_look(p_look if p_look != null else PlayerLook.new())
	return golfer


## Every clip's body in the skeleton's frame: the root's travel in all of
## `player`'s clips, grown by BODY_REACH (a body standing or crouched, arms
## overhead or reaching to the turf, round its root). The culling box of
## the meshes that carry blend shapes (apply_look).
static func pose_bounds(player: AnimationPlayer) -> AABB:
	if player.has_meta(&"pose_bounds"):
		return player.get_meta(&"pose_bounds")
	var lo := Vector3.ZERO
	var hi := Vector3.ZERO
	for anim_name in player.get_animation_list():
		var anim := player.get_animation(anim_name)
		for tr in anim.get_track_count():
			if anim.track_get_type(tr) != Animation.TYPE_POSITION_3D:
				continue
			if not String(anim.track_get_path(tr)).ends_with(":Root"):
				continue
			for k in anim.track_get_key_count(tr):
				var at: Vector3 = anim.track_get_key_value(tr, k)
				lo = lo.min(at)
				hi = hi.max(at)
	var box := AABB(lo + BODY_REACH.position, hi - lo + BODY_REACH.size)
	player.set_meta(&"pose_bounds", box)
	return box


## Dresses and shapes the golfer: replaces the body, clothes and hair
## meshes, moves the joints to the new shape and scales to the height.
func apply_look(p_look: PlayerLook) -> void:
	look = p_look
	if _wrists:
		_wrists.reset()
	tempo = tempo_of(p_look)
	var parts := GolferParts.shared()
	for node in _look_nodes:
		node.queue_free()
	_look_nodes.clear()
	_cloth.clear_materials()
	if _flex != null:
		_flex.clear_materials()
	var who := person_info(look, parts.info)
	var weights := look.shape_weights() if who.is_empty() else {}
	var offsets := parts.joint_offsets(weights)
	if not who.is_empty():
		for bone: String in who.joints:
			var d: Array = who.joints[bone]
			offsets[bone] = Vector3(d[0], d[1], d[2])
	_fit_skeleton(offsets)
	if _flex != null:
		_flex.set_person(look, look.person)
	var skin := Skin.new()
	var glove_bones := PackedInt32Array()
	var names := parts.bone_names()
	names.append_array(GolferTwist.all_names())
	for i in names.size():
		if names[i] == "hand_l" or (names[i].ends_with("_l") and names[i].split("_")[0] in GLOVE_FINGERS):
			glove_bones.append(i)
	# A person rigged by Mixamo (tools/golfer/mixamo_person.py) keeps the
	# mesh in Mixamo's rest pose, with each bone's bind there: their skin
	# bends as Mixamo's does. Their arms carry no twist bones.
	var binds: Dictionary = who.get("binds", {}) if not who.is_empty() else {}
	for bone_name in names:
		var bone := _skeleton.find_bone(bone_name)
		var rest := _skeleton.get_bone_global_rest(bone) if bone >= 0 else Transform3D.IDENTITY
		if binds.has(bone_name):
			rest = bind_of(binds[bone_name])
		skin.add_named_bind(bone_name, rest.affine_inverse())
	var part_names := parts_for(look, parts.info) if who.is_empty() else person_parts(look, who, parts.info)
	# A person in their cap: whatever the cap presses down (a bun, modelled
	# hair) moves in under it (tools/golfer/person_cap.py "cap_press").
	var part_weights := weights
	if not who.is_empty() and part_names.has(cap_part(look)):
		part_weights = {"cap_press": 1.0}
	for part_name in part_names:
		if not parts.has_part(part_name):
			continue
		var mi := MeshInstance3D.new()
		mi.name = part_name
		var mat_name := parts.part_material(part_name)
		var is_skin := str(parts.info.materials[mat_name].get("tint", "")) == "skin"
		var gloved := (is_skin or str(parts.info.materials[mat_name].get("tint", "")) == "person") and look.glove
		mi.mesh = parts.bake(part_name, part_weights, glove_bones if gloved else PackedInt32Array())
		if binds.is_empty():
			mi.mesh = GolferTwist.reweight(mi.mesh, parts.bone_names(), _skeleton)
		if part_name.begins_with("Hair_") and look.wears_cap():
			mi.mesh = under_cap(mi.mesh, parts, weights)
		mi.skin = skin
		var std := _material(parts, mat_name)
		var mat: Material = null
		var tint := str(parts.info.materials[mat_name].get("tint", ""))
		if tint == "person":
			var pm := GolferSurface.person(std, look, _skin_regions(parts, mat_name),
				parts.info.materials[mat_name].get("region_means", []))
			_cloth.add_occluded(pm)
			if _flex != null:
				mi.mesh = GolferFlex.with_mask(mi.mesh, names, _skeleton, _rest_verts(mi.mesh, skin, names))
				_flex.add_material(pm)
			mat = pm
		elif tint == "person_hair":
			mat = _plain(_matt(std))
		elif is_skin:
			mat = GolferSurface.skin_shader(std, look, _skin_regions(parts, mat_name), _face_detail(parts, mat_name),
				_skin_occlusion(parts, mat_name))
			if mat == null:
				mat = GolferSurface.skin(std)
			else:
				_cloth.add_occluded(mat)
				if _flex != null:
					mi.mesh = GolferFlex.with_mask(mi.mesh, names, _skeleton, _rest_verts(mi.mesh, skin, names))
					_flex.add_material(mat)
		elif str(parts.info.materials[mat_name].get("tint", "")) == "hair" and std.albedo_texture != null:
			mat = GolferSurface.hair(std)
		elif mat_name == "Eyes" and std.albedo_texture != null:
			mat = GolferSurface.eye(std)
		elif mat_name == "Eyelashes" or mat_name == "Eyebrows":
			mat = GolferSurface.fine_hair(std, mat_name == "Eyelashes", look.hair_colour, look.sex >= 0.5)
		elif _moves(parts, part_name, mat_name):
			# Shirt, trousers, shorts and the polo's collar, placket and
			# buttons: moving in the wind and the swing (GolferCloth).
			mi.mesh = GolferCloth.with_mask(mi.mesh, names, _skeleton)
			if part_name.begins_with("Top_"):
				_arms.set_torso(mi.mesh, _skeleton)
			var cloth := GolferCloth.material(std)
			if part_name.begins_with("Buttons_"):
				cloth.set_shader_parameter("roughness", std.roughness)
			_cloth.add_material(cloth)
			_cloth.add_occluded(cloth)
			mat = cloth
		else:
			mat = _plain(GolferSurface.cloth(std) if _is_cloth(parts, mat_name) else _matt(std))
		if mi.mesh.get_surface_count() > 1:
			mi.set_surface_override_material(0, mat)
			mi.set_surface_override_material(1, _plain(GolferSurface.glove()))
		else:
			mi.material_override = mat
		if binds.is_empty():
			mi.mesh = GolferTwist.correct(mi.mesh, names, _skeleton)
		if mi.mesh.get_blend_shape_count() > 0:
			# A mesh with blend shapes is culled by a fixed box, not by its
			# bones' boxes, and the rest pose's box loses the head in a
			# crouched read and the whole body when a routine walks him
			# metres from where the rig stands: the box must hold every pose.
			mi.custom_aabb = pose_bounds(_player)
		_skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
		_twist.add_fix_mesh(mi)
		_look_nodes.append(mi)
	var standing := parts.standing_height(weights) if who.is_empty() else float(who.height)
	var s := clampf(look.height_cm / 100.0 / standing, 0.7, 1.4)
	_model.scale = Vector3.ONE * s
	_rest = BALL * (1.0 - s)
	if _walk == null:
		_model.position = _rest
	_dress_clubs()
	_fit_clubs()
	_fit_swings(offsets)
	_strike_dirty = true
	_club_fit("putter" if _putter.size() > 0 and _putter[0].visible else ("iron" if _iron else "driver"))


## A bone's bind from the pack: its basis columns and origin.
static func bind_of(v: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]), Vector3(v[6], v[7], v[8])),
		Vector3(v[9], v[10], v[11]))


## The mesh's vertices carried from their binds to the skeleton's rest
## (where GolferFlex measures the arms); empty when the binds are the rest.
func _rest_verts(mesh: ArrayMesh, skin: Skin, names: PackedStringArray) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	var moves: Array[Transform3D] = []
	var any := false
	for i in skin.get_bind_count():
		var bone := _skeleton.find_bone(skin.get_bind_name(i))
		var rest := _skeleton.get_bone_global_rest(bone) if bone >= 0 else Transform3D.IDENTITY
		var m := rest * skin.get_bind_pose(i)
		any = any or not m.is_equal_approx(Transform3D.IDENTITY)
		moves.append(m)
	if not any:
		return out
	for si in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / maxi(1, verts.size())
		var moved := PackedVector3Array()
		moved.resize(verts.size())
		for v in verts.size():
			var p := Vector3.ZERO
			for k in per:
				var w := weights[v * per + k]
				if w > 0.0 and bones[v * per + k] < moves.size():
					p += (moves[bones[v * per + k]] * verts[v]) * w
			moved[v] = p
		out.append(moved)
	return out


## The look pack's realistic person `look` asks for (info["people"]), or
## an empty dictionary for the creator's own body.
static func person_info(p_look: PlayerLook, info: Dictionary) -> Dictionary:
	if p_look.person == "":
		return {}
	return (info.get("people", {}) as Dictionary).get(p_look.person, {})


## The person's cap part for the look's cap style (person_cap.py).
static func cap_part(p_look: PlayerLook) -> String:
	return "RB_%s_%s" % [p_look.person, "dadcap" if p_look.cap_style == "dad" else "cap"]


## A realistic person's parts: body and head, and either their hair or,
## with the cap on, the cap built on their own head (person_cap.py; the
## hair painted on the scalp still shows below it).
static func person_parts(p_look: PlayerLook, who: Dictionary, info: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var cap := cap_part(p_look)
	var capped := p_look.cap and (info.get("parts", {}) as Dictionary).has(cap)
	for part: String in who.parts:
		if capped and part.ends_with("_opacity"):
			continue
		out.append(part)
	if capped:
		out.append(cap)
	return out


## The look pack parts this look shows: the body pieces its outfit doesn't
## cover, the outfit, shoes, face and hair, and the cap.
static func parts_for(p_look: PlayerLook, info: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var chunks: Dictionary = info.get("body_chunks", {})
	for part_name: String in info.get("parts", {}):
		if part_name == "Body" or (part_name.begins_with("Body_") and not (chunks.get(part_name, []) as Array).has(p_look.outfit)):
			out.append(part_name)
	out.append_array(["Top_" + p_look.outfit, "Bottom_" + p_look.outfit, "Shoes", "Eyes", "Eyebrows", "Eyelashes"])
	# Polo collars, plackets and buttons (tools/golfer/collar.py).
	for extra: String in ["Collar_", "Placket_", "Buttons_"]:
		if (info.get("parts", {}) as Dictionary).has(extra + p_look.outfit):
			out.append(extra + p_look.outfit)
	if p_look.hair != "bald":
		out.append("Hair_" + p_look.hair)
	if p_look.wears_cap():
		out.append("Cap")
	return out


func _material(parts: GolferParts, material_name: String) -> StandardMaterial3D:
	var m: Dictionary = parts.info.materials[material_name]
	match str(m.get("tint", "")):
		"skin":
			var female := look.sex >= 0.5 and parts.info.has("skin_female")
			return parts.make_material(material_name, look.skin, int(parts.info.skin_female) if female else -1, texture_cap)
		"top":
			return parts.make_material(material_name, look.top, -1, texture_cap)
		"bottom":
			return parts.make_material(material_name, look.bottom, -1, texture_cap)
		"shoes":
			return parts.make_material(material_name, look.shoes, -1, texture_cap)
		"hair":
			return parts.make_material(material_name, look.hair_colour, -1, texture_cap)
		"brows":
			return parts.make_material(material_name, look.hair_colour.darkened(0.15), -1, texture_cap)
		"cap":
			return parts.make_material(material_name, look.cap_colour, -1, texture_cap)
	if material_name == "Eyes":
		var eyes: Dictionary = parts.info.get("eyes", {})
		return parts.make_material(material_name, Color.WHITE, int(eyes.get(look.eyes, -1)), texture_cap)
	return parts.make_material(material_name, Color.WHITE, -1, texture_cap)


## The hair without the part the cap covers: the cap fits the skull with
## room for flattened hair (tools/golfer/cap.py), as a real one presses
## the hair down, so the full hair would poke through it. Triangles whose
## middle is above the crown's lower edge ("cap_band", the band ring of
## the cap shaped like this golfer) are dropped, short of a ponytail.
## How far below the band at the front the hair is cut (the fringe).
const FRINGE_TUCK := 0.05


static func under_cap(hair: ArrayMesh, parts: GolferParts, weights: Dictionary) -> ArrayMesh:
	var band_ids: Array = parts.info.get("cap_band", [])
	var cap := parts.bake("Cap", weights)
	if band_ids.is_empty() or cap == null or hair == null:
		return hair
	var cap_verts: PackedVector3Array = cap.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ring := PackedVector3Array()
	var centre := Vector3.ZERO
	for i: int in band_ids:
		ring.append(cap_verts[i])
		centre += cap_verts[i]
	centre /= ring.size()
	# The band point nearest each degree round the head.
	var nearest := PackedInt32Array()
	nearest.resize(360)
	for deg in 360:
		var ang := deg_to_rad(deg - 180.0)
		var best_d := TAU
		for k in ring.size():
			var d := absf(wrapf(ang - atan2(ring[k].x - centre.x, ring[k].z - centre.z), -PI, PI))
			if d < best_d:
				best_d = d
				nearest[deg] = k
	var arrays := hair.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var m := (verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0
		var deg := clampi(int(rad_to_deg(atan2(m.x - centre.x, m.z - centre.z)) + 180.0), 0, 359)
		var best := nearest[deg]
		var edge := ring[best]
		var reach := Vector2(edge.x - centre.x, edge.z - centre.z).length()
		var out := Vector2(m.x - centre.x, m.z - centre.z).length()
		# Above the band and no further out than a ponytail's root; at the
		# front a fringe tucks up under the peak, so from a little lower.
		var front := maxf(0.0, -(m.z - centre.z) / maxf(out, 0.001))
		if m.y > edge.y - FRINGE_TUCK * front and out < reach + 0.03:
			continue
		kept.append_array([idx[t], idx[t + 1], idx[t + 2]])
	if kept.size() == idx.size():
		return hair
	arrays[Mesh.ARRAY_INDEX] = kept
	var mesh := ArrayMesh.new()
	if not kept.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The look pack's map of the face's regions for the skin shader, or null.
static func _skin_regions(parts: GolferParts, material_name: String) -> Texture2D:
	var index := int(parts.info.materials[material_name].get("regions", -1))
	return parts.texture(index) if index >= 0 else null


## The skin's baked occlusion (tools/golfer/skin_occlusion.py), or null
## (an older pack).
static func _skin_occlusion(parts: GolferParts, material_name: String) -> Texture2D:
	var index := int(parts.info.materials[material_name].get("occlusion", -1))
	return parts.texture(index) if index >= 0 else null


## The look pack's scanned face detail for the skin shader at
## GolferSurface.face_detail's tier, or empty (that tier is off, or an
## older pack).
static func _face_detail(parts: GolferParts, material_name: String) -> Dictionary:
	var fd: Variant = parts.info.materials[material_name].get("face_detail")
	if GolferSurface.face_detail <= 0 or not fd is Dictionary:
		return {}
	var size := 0 if GolferSurface.face_detail >= 2 else 512
	var r: Array = fd.rect
	return {"albedo": parts.texture(int(fd.albedo), size), "normal": parts.texture(int(fd.normal), size),
		"rect": Vector4(r[0], r[1], r[2], r[3])}


## Whether a part is clothing that moves (the cap stays put on the head).
static func _moves(parts: GolferParts, part_name: String, material_name: String) -> bool:
	var tint := str(parts.info.materials[material_name].get("tint", ""))
	return tint in ["top", "bottom"] or part_name.begins_with("Collar_") or part_name.begins_with("Placket_") or part_name.begins_with("Buttons_")


static func _is_cloth(parts: GolferParts, material_name: String) -> bool:
	return str(parts.info.materials[material_name].get("tint", "")) in ["top", "bottom", "cap"]


## Cloth, skin and hair as matt as they are in daylight: shinier materials
## look like plastic under the Photoreal sun.
## `mat` as GolferSurface.plain, taking the body's shade (GolferCloth).
func _plain(mat: StandardMaterial3D) -> Material:
	var m := GolferSurface.plain(mat)
	if m is ShaderMaterial:
		_cloth.add_occluded(m)
	return m


static func _matt(mat: StandardMaterial3D) -> StandardMaterial3D:
	mat.albedo_color = GolferSurface.real_albedo(mat.albedo_color)
	mat.roughness = maxf(mat.roughness, 0.8)
	mat.metallic_specular = minf(mat.metallic_specular, 0.3)
	return mat


## Moves each joint by the shape's offsets (bone name -> offset in the rig).
## Every rest rotation is the identity, so a joint's own move less its
## parent's is the change to its rest position.
func _fit_skeleton(offsets: Dictionary) -> void:
	var moved: Array[Vector3] = []
	moved.resize(_skeleton.get_bone_count())
	for i in _skeleton.get_bone_count():
		var parent := _skeleton.get_bone_parent(i)
		var inherited := moved[parent] if parent >= 0 and parent < i else Vector3.ZERO
		moved[i] = offsets.get(_skeleton.get_bone_name(i), inherited)
		var rest := _base_rests[i]
		rest.origin += moved[i] - inherited
		_skeleton.set_bone_rest(i, rest)
	GolferTwist.sync_rests(_skeleton)
	_skeleton.reset_bone_poses()


func _dress_clubs() -> void:
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if _look_nodes.has(mi):
			continue
		var colour := Color.TRANSPARENT
		var metal := 0.0
		if mi.name.ends_with("_shaft"):
			colour = SHAFT_COLOURS.get(look.shaft, SHAFT_COLOURS.steel)
			metal = 1.0 if look.shaft == "steel" else 0.2
		elif mi.name.ends_with("_grip"):
			colour = look.grip
		elif mi.name == "Driver_head":
			_paint_crown(mi, look.club_head)
			continue
		if colour.a == 0.0:
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colour
		mat.metallic = metal
		mat.roughness = 0.3 if metal > 0.0 else 0.9
		mi.material_override = mat


## The driver's crown takes the player's head colour; its face, sole and
## ferrule keep their own materials (tools/golfer/clubs.py).
static func _paint_crown(mi: MeshInstance3D, colour: Color) -> void:
	for i in mi.mesh.get_surface_count():
		var own := mi.mesh.surface_get_material(i)
		if own == null or own.resource_name != "DriverHead":
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colour
		mat.metallic = 0.4
		mat.roughness = 0.22
		mi.set_surface_override_material(i, mat)


func has_animation(animation: StringName) -> bool:
	return _player.has_animation(animation)


## Address in the putting stance with the putter on the green, and with an
## iron for every club but the woods and hybrids.
func set_shot(club: Club, distance_m: float, _power: float = 1.0) -> void:
	_to_hole = distance_m
	var was := [_putting, _iron]
	_putting = club.is_putter
	_iron = not _putting and not _iron_meshes.is_empty() and not is_long_club(club)
	if was != [_putting, _iron]:
		_strike_dirty = true


## Driver, woods and hybrids: swung from the driver's address.
static func is_long_club(club: Club) -> bool:
	return club.full_name == "Driver" or club.full_name.contains("Wood") or club.full_name.contains("Hybrid")


## The putter stays out after a putt, for the next address and the
## celebration, until a full swing.
func play(animation: StringName) -> void:
	match animation:
		&"putt":
			_putting = true
		&"backswing", &"swing":
			_putting = false
	if animation in [&"address", &"backswing", &"swing", &"putt"] and _following == &"":
		_ensure_strike()
	var clip := animation
	# The input brought the club down to the ball: on from impact, at his
	# tempo, rather than from the top again.
	if animation == &"swing" and at_impact():
		_following = &""
		_speed = tempo
		_player.play(_player.assigned_animation, 0.0, tempo)
		_player.seek(impact_time(_player.assigned_animation), true)
		_last_clip = _player.assigned_animation
		_last_pos = impact_time(_player.assigned_animation)
		return
	# A putt the player's stroke has been driving goes on from where the
	# putter is, at his tempo, rather than from address again.
	_putt_from = 0.0
	if animation == &"putt" and _following == &"putt":
		_following = &""
		_putt_from = minf(_player.current_animation_position, impact_time(&"putt"))
		_speed = tempo
		_player.play(&"putt", 0.0, tempo)
		_player.seek(_putt_from, true)
		return
	_following = &""
	if animation == &"address" and _putting:
		clip = &"address_putt"
	elif _iron and not _putting and animation in IRON_CLIPS and _player.has_animation(StringName(String(animation) + "_iron")):
		clip = StringName(String(animation) + "_iron")
	if animation == &"address" and _keep_address(clip):
		return
	clip = _variant(clip)
	_stop_walk()
	if _look:
		_look.track(null, 0.0)
	_show_putter(_putting)
	if animation == &"address":
		var new_ball := _last_spot == Vector3.INF or _ball_spot().distance_to(_last_spot) > NEW_BALL
		_last_spot = _ball_spot()
		if new_ball and walk_in and is_inside_tree() and _player.has_animation(&"walk"):
			_walk_in(clip)
			return
		if new_ball and _player.has_animation(clip):
			# Set down at a new ball: straight into the address, posed now.
			_play(clip, 0.0)
			snap_pose()
			return
	if _player.has_animation(clip):
		_play(clip, BLEND_TIME)


## Asked to address the same ball again (every frame while the player turns
## to aim, on a club change, as the computer settles its plan): he carries
## on with what he is doing, taking the new club, rather than snapping to
## the ball mid-walk or restarting the address clip at a random frame each
## time, which made him twitch while the aim turned. False to (re)start.
func _keep_address(clip: StringName) -> bool:
	if _last_spot == Vector3.INF or _ball_spot().distance_to(_last_spot) > NEW_BALL:
		return false
	_last_spot = _ball_spot()
	if _walk != null and _walk.is_valid():
		_walk_clip = clip
		if _holding:
			_show_putter(_putting)
		return true
	if _player.current_animation != clip or not _player.is_playing():
		return false
	_show_putter(_putting)
	return true


## Where the ball is: the address spot, which stays put as the golfer turns
## round it to aim (the rig itself circles the ball).
func _ball_spot() -> Vector3:
	return (global_transform if is_inside_tree() else transform) * BALL


func follow_backswing(f: float) -> void:
	if _putting:
		_follow_putt(clampf(f, 0.0, 1.0) * PUTT_TOP, f)
	else:
		_follow_clip(&"backswing", clampf(f, 0.0, 1.0))


func follow_downswing(f: float) -> void:
	if _putting:
		_follow_putt(lerpf(PUTT_TOP, impact_time(&"putt"), clampf(f, 0.0, 1.0)), 1.0 + f)
	else:
		_follow_clip(&"swing", clampf(f, 0.0, 1.0))


## The putter is at the ball: for a putt, _follow_f runs 0 to 1 on the
## backstroke and 1 to 2 coming through.
func at_impact() -> bool:
	if _following == &"putt":
		return _follow_f >= 1.0 + IMPACT_NEAR
	return _following != &"" and String(_following).begins_with("swing") and _follow_f >= IMPACT_NEAR


## Holds the putt clip `t` seconds in (the player's stroke).
func _follow_putt(t: float, f: float) -> void:
	if not _player.has_animation(&"putt"):
		return
	if _following != &"putt":
		_ensure_strike()
		_stop_walk()
		if _look:
			_look.track(null, 0.0)
		_show_putter(true)
		_speed = 1.0
		_player.play(&"putt", BLEND_TIME * 0.5, 1.0)
		if _hands:
			_hands.follow(&"putt", BLEND_TIME * 0.5)
		_following = &"putt"
	elif not _player.is_playing():
		_player.play(&"putt", 0.0, 1.0)
	_follow_f = f
	_player.seek(t, true)


## Holds `animation` (its iron take for an iron) at share `f` of the way
## to the top (the backswing) or to impact (the swing), blending in when
## the clip changes.
func _follow_clip(animation: StringName, f: float) -> void:
	var clip := animation
	if _iron and _player.has_animation(StringName(String(animation) + "_iron")):
		clip = StringName(String(animation) + "_iron")
	if not _player.has_animation(clip):
		return
	var length := _player.get_animation(clip).length
	var t := f * (impact_time(clip) if animation == &"swing" else backswing_top(clip, length))
	if _following != clip:
		_ensure_strike()
		_stop_walk()
		if _look:
			_look.track(null, 0.0)
		_putting = false
		_show_putter(false)
		_speed = 1.0
		_player.play(clip, BLEND_TIME * 0.5, 1.0)
		if _hands:
			_hands.follow(clip, BLEND_TIME * 0.5)
		_following = clip
	elif not _player.is_playing():
		_player.play(clip, 0.0, 1.0)
	_follow_f = f
	_player.seek(minf(t, length - 0.02), true)


## Seconds into a backswing clip where a full backswing stops
## (BACKSWING_TOP), never past the clip's `length`.
static func backswing_top(clip: StringName, length: float) -> float:
	return minf(length, BACKSWING_TOP_IRON if String(clip).contains("_iron") else BACKSWING_TOP)


func impact_delay() -> float:
	return impact_time(&"swing_iron" if _iron and _player.has_animation(&"swing_iron") else &"swing") / tempo


func putt_impact_delay() -> float:
	return maxf(impact_time(&"putt") - _putt_from, 0.0) / tempo


## A tempo for a look, the same every time for the same golfer.
static func tempo_of(p_look: PlayerLook) -> float:
	if p_look == null:
		return 1.0
	var h := hash(var_to_str(p_look.to_dict()))
	return lerpf(TEMPO_MIN, TEMPO_MAX, float(posmod(h, 1000)) / 999.0)


func react(animation: StringName, delay: float) -> void:
	if not is_inside_tree() or not _player.has_animation(animation):
		return
	var during := _player.current_animation
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		if is_instance_valid(self) and _player.current_animation == during:
			_play(animation, REACT_BLEND))


## Plays a clip, the right hand following onto the club or off it.
func _play(clip: StringName, blend: float, speed := 0.0) -> void:
	_speed = speed if speed > 0.0 else (tempo if clip in SWING_CLIPS else 1.0 + _rng.randf_range(-SPEED_JITTER, SPEED_JITTER))
	var length := _player.get_animation(clip).length if _player.has_animation(clip) else 0.0
	if String(clip).begins_with("backswing"):
		# Held at a tour top, not the take's overswing.
		_player.play_section(clip, 0.0, backswing_top(clip, length), blend, _speed)
	else:
		_player.play(clip, blend, _speed)
	var anim := _player.get_animation(clip)
	if anim and anim.loop_mode != Animation.LOOP_NONE and clip != &"walk":
		# (update now: seeking without it left the skeleton in the last
		# clip's pose for the next frame or two)
		_player.seek(_rng.randf() * anim.length, true)
	if _hands:
		_hands.follow(clip, blend)


func watch(target: Node3D, delay: float = 0.3) -> void:
	if _look:
		_look.track(target, delay)


func set_ground(height: Callable, sink: float = 0.0) -> void:
	if _feet:
		_feet.ground = height
		_feet.sink = sink
	_strike_dirty = true


func set_bag(bag: Node3D) -> void:
	_bag = bag


func set_teed(teed: bool, lift := 0.0) -> void:
	_teed = teed
	if not is_equal_approx(lift, _lift):
		_lift = lift
		_strike_dirty = true


func strikes() -> bool:
	return true


## Hidden through the flight, he stood in his last reaction's pose; shown
## at the next ball, the address clip blended out of it (BLEND_TIME), and
## the skeleton was only posed again on the next frame, so for a moment he
## stood twisted at the new ball. Cut the blend and pose him now.
func snap_pose() -> void:
	if _player == null or _skeleton == null:
		return
	var clip := _player.current_animation
	if clip != &"" and _player.is_playing():
		var at := _player.current_animation_position
		var speed := _player.get_playing_speed()
		_player.stop(true)
		_player.play(clip, 0.0, speed / maxf(_player.speed_scale, 1e-3))
		_player.seek(at, true)
		_player.advance(0.0)
	_skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)


## `clip` or one of its alternatives (clip_2, clip_3), at random.
func _variant(clip: StringName) -> StringName:
	if not clip in VARIED:
		return clip
	var options: Array[StringName] = [clip]
	for n in [2, 3]:
		var alt := StringName("%s_%d" % [clip, n])
		if _player.has_animation(alt):
			options.append(alt)
	return options[_rng.randi() % options.size()]


## After the swing's finish (held FINISH_HOLD), his reaction to the shot,
## unless something else has started by then.
func _on_clip_done(clip: StringName) -> void:
	if not clip in [&"swing", &"swing_iron"] or not _player.has_animation(&"post_shot") or not is_inside_tree():
		return
	get_tree().create_timer(FINISH_HOLD).timeout.connect(func() -> void:
		if is_instance_valid(self) and not _player.is_playing() and _player.assigned_animation == clip:
			_play(_variant(&"post_shot"), REACT_BLEND))


## Where a baked clip has him at `t` seconds: his hips over the ground and
## the way he faces, in the model's parent frame (the clip's root motion
## from the model at _rest, unturned).
func _clip_spot(clip: StringName, t: float) -> Transform3D:
	var anim := _player.get_animation(clip)
	var pos := Vector3.ZERO
	var rot := Quaternion.IDENTITY
	for i in anim.get_track_count():
		var path := String(anim.track_get_path(i))
		if anim.track_get_type(i) == Animation.TYPE_POSITION_3D and path.ends_with(":Root"):
			pos = anim.position_track_interpolate(i, t)
		elif anim.track_get_type(i) == Animation.TYPE_ROTATION_3D and path.ends_with(":pelvis"):
			rot = anim.rotation_track_interpolate(i, t)
	var hips := pos + _skeleton.get_bone_rest(_skeleton.find_bone("pelvis")).origin
	var ahead := Basis(rot) * Vector3.FORWARD
	return Transform3D(Basis(Vector3.UP, atan2(-ahead.x, -ahead.z)), _rest + Vector3(hips.x, 0.0, hips.z) * _model.scale.x)


## Queues on the walk: turning on the spot to where `clip` starts, then the
## clip itself played where it was baked (it carries him), at full length
## less the settle. `yaw` is which way he faces now. Returns where the clip
## leaves him.
func _routine(clip: StringName, yaw: float) -> Transform3D:
	var start := _clip_spot(clip, 0.0)
	_walk.tween_property(_model, "rotation:y", _near_yaw(yaw, start.basis.get_euler().y), WALK_SETTLE)
	_walk.tween_callback(func() -> void:
		_model.position = _rest
		_model.rotation.y = 0.0
		_play(clip, 0.0, 1.0))
	var length := _player.get_animation(clip).length
	_walk.tween_interval(length - WALK_SETTLE)
	return _clip_spot(clip, length)


## Queues on the walk: walking from `from` to `to` (positions and yaws).
func _walk_between(from: Transform3D, to: Transform3D, pace: float) -> void:
	var heading := to.origin - from.origin
	heading.y = 0.0
	var yaw := _near_yaw(from.basis.get_euler().y, atan2(-heading.x, -heading.z))
	_walk.tween_callback(func() -> void:
		_model.position = from.origin
		_model.rotation.y = from.basis.get_euler().y
		_play(&"walk", 0.0, pace))
	_walk.tween_property(_model, "rotation:y", yaw, WALK_SETTLE)
	_walk.tween_property(_model, "position", to.origin, heading.length() / _walk_speed(pace))


func busy() -> bool:
	return _busy


func walking() -> bool:
	return _walk != null and _walk.is_valid()


## Walks forward to the address spot, then settles into the clip. Before a
## putt the golfer reads it first, crouched behind the ball looking down the
## line; before a full shot he stands behind the ball looking at the target.
func _walk_in(clip: StringName) -> void:
	_walk = create_tween()
	_busy = false
	# The stride and the walk across the ground at the same pace, so the
	# feet don't slide.
	var pace := 1.0 + _rng.randf_range(-SPEED_JITTER, SPEED_JITTER)
	var from := Vector3(0, 0, WALK_FROM)
	var putt := clip == &"address_putt"
	var last := 0.0  # which way he walks in (rotation.y, unwrapped)
	if putt and _player.has_animation(&"pre_putt"):
		# His own routine: crouched behind the ball reading the line, then
		# in and over it (the clip carries him), into the putting address.
		var start := _clip_spot(&"pre_putt", 0.0)
		_model.position = start.origin
		_model.rotation.y = start.basis.get_euler().y
		_routine(&"pre_putt", _model.rotation.y)
		_settle_into(clip)
		return
	elif not putt and _player.has_animation(&"setup"):
		# The club from the bag, the ball teed up on the tee, then his own
		# setup: in behind the ball and over it (the clips carry him).
		var tee := _teed and _player.has_animation(&"tee_up")
		var tee_clip := _variant(&"tee_up")
		var first := _clip_spot(tee_clip if tee else &"setup", 0.0)
		var yaw := first.basis.get_euler().y
		if _pull_club(pace, first.origin - _rest):
			yaw = _walk_yaw
		else:
			_model.position = first.origin
			_model.rotation.y = yaw
			_show_putter(_putting)
		if tee:
			var done := _routine(tee_clip, yaw)
			var setup := _clip_spot(&"setup", 0.0)
			_walk_between(done, setup, pace)
			var heading := setup.origin - done.origin
			yaw = _near_yaw(done.basis.get_euler().y, atan2(-heading.x, -heading.z))
		_routine(&"setup", yaw)
		_settle_into(clip)
		return
	elif putt and _player.has_animation(&"read"):
		from = read_spot(_to_hole)
		_model.position = _rest + from
		_model.rotation.y = 0.0  # facing the line from the side
		_play(&"read", BLEND_TIME)
		_walk.tween_interval(_player.get_animation(&"read").length - WALK_SETTLE)
		var heading := -from.normalized()
		last = atan2(-heading.x, -heading.z)
		_walk.tween_callback(func() -> void: _play(&"walk", WALK_SETTLE, pace))
		_walk.tween_property(_model, "rotation:y", last, WALK_SETTLE)
	elif not putt and _player.has_animation(&"survey"):
		# The club from the bag and round behind the ball, or there already;
		# then looking down the target line, and in.
		var turned := PI / 2.0
		if _pull_club(pace):
			_walk.tween_callback(func() -> void: _play(&"survey", WALK_SETTLE))
			turned = _near_yaw(_walk_yaw, PI / 2.0)
			_walk.tween_property(_model, "rotation:y", turned, WALK_SETTLE)
		else:
			_model.position = _rest + SURVEY_SPOT
			_model.rotation.y = PI / 2.0
			_play(&"survey", BLEND_TIME)
		_walk.tween_interval(SURVEY_TIME + _rng.randf_range(-SURVEY_JITTER, SURVEY_JITTER))
		from = SURVEY_SPOT
		var heading := -from.normalized()
		last = _near_yaw(turned, atan2(-heading.x, -heading.z))
		_walk.tween_callback(func() -> void: _play(&"walk", WALK_SETTLE, pace))
		_walk.tween_property(_model, "rotation:y", last, WALK_SETTLE)
	else:
		_model.position = _rest + from
		_play(&"walk", BLEND_TIME, pace)
	var steps := from.length() / _walk_speed(pace)
	_walk.tween_property(_model, "position", _rest, steps)
	var turn := minf(TURN_IN, steps)
	_walk.parallel().tween_property(_model, "rotation:y", _near_yaw(last, 0.0), turn) \
		.set_delay(steps - turn).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_walk_clip = clip
	_walk.tween_callback(func() -> void:
		if _player.has_animation(_walk_clip):
			_play(_walk_clip, WALK_SETTLE))
	_walk.tween_interval(WALK_SETTLE)


## The end of a routine: into the address clip (or the one a club change
## on the way asked for).
func _settle_into(clip: StringName) -> void:
	_walk_clip = clip
	_walk.tween_callback(func() -> void:
		if _player.has_animation(_walk_clip):
			_play(_walk_clip, WALK_SETTLE))
	_walk.tween_interval(WALK_SETTLE)


## Where a putt of `to_hole` metres is read from, in the rig's frame.
static func read_spot(to_hole: float) -> Vector3:
	return Vector3(-minf(READ_AHEAD, to_hole * READ_SHARE), 0.0, READ_SIDE)


## How fast he covers the ground walking at `pace`: the clip's own speed,
## for his size.
func _walk_speed(pace: float) -> float:
	return WALK_SPEED * _model.scale.x * pace


## Stands the golfer at the bag and has him draw the club out of it
## (pull_club), then walk to the survey spot behind the ball. False (and
## nothing done) without a bag nearby or the clip.
func _pull_club(pace: float, dest := SURVEY_SPOT) -> bool:
	if _bag == null or not is_instance_valid(_bag) or not _bag.visible or not _bag.is_inside_tree() \
			or not _player.has_animation(&"pull_club"):
		return false
	var spot := pull_spot(global_transform.affine_inverse() * _bag.global_transform, _model.scale.x)
	var at := Vector3(spot.origin.x, _rest.y, spot.origin.z)
	if at.distance_to(_rest) > PULL_MAX:
		return false
	var yaw := spot.basis.get_euler().y
	_model.position = at
	_model.rotation.y = yaw
	_hide_clubs()
	_play(&"pull_club", BLEND_TIME)
	var speed := _speed
	_walk.tween_interval(PULL_GRAB / speed)
	_walk.tween_callback(func() -> void: _show_putter(_putting))
	_walk.tween_interval(maxf(0.0, (_player.get_animation(&"pull_club").length - PULL_GRAB) / speed - WALK_SETTLE))
	# Round to the survey spot, turning as he sets off.
	var to := _rest + dest
	var heading := to - at
	heading.y = 0.0
	var walk_yaw := _near_yaw(yaw, atan2(-heading.x, -heading.z))
	_walk.tween_callback(func() -> void: _play(&"walk", WALK_SETTLE, pace))
	_walk.tween_property(_model, "rotation:y", walk_yaw, WALK_SETTLE)
	_walk.tween_property(_model, "position", to, heading.length() / _walk_speed(pace))
	_walk_yaw = walk_yaw
	_busy = true
	_walk.tween_callback(func() -> void: _busy = false)
	return true


## Where the golfer stands to take a club from a bag at `bag` (the bag's
## transform in this golfer's frame) and which way he faces: the bag's foot
## at PULL_BAG_FOOT (times the model's `size`) in his frame, at his right
## front, facing the way the bag leans (its -z), as in the baked clip.
static func pull_spot(bag: Transform3D, size: float) -> Transform3D:
	var lean := -bag.basis.z
	lean.y = 0.0
	if lean.length_squared() < 1e-6:
		lean = Vector3.FORWARD
	lean = lean.normalized()
	var b := Basis(Vector3.UP, atan2(-lean.x, -lean.z))
	return Transform3D(b, bag.origin - b * (PULL_BAG_FOOT * size))


## `yaw` turned by whole turns to within half a turn of `from`, so a tween
## between them takes the short way round.
static func _near_yaw(from: float, yaw: float) -> float:
	return from + angle_difference(from, yaw)


## Empty-handed on the way to the bag.
func _hide_clubs() -> void:
	_holding = false
	if _feet:
		_feet.club_points = PackedVector3Array()
	for node in _driver + _iron_meshes + _putter:
		node.visible = false


func _stop_walk() -> void:
	if _walk and _walk.is_valid():
		_walk.kill()
	_walk = null
	_busy = false
	if _model:
		_model.position = _rest
		_model.rotation.y = 0.0


func _show_putter(on: bool) -> void:
	_holding = true
	for node in _driver:
		node.visible = not on and not _iron
	for node in _iron_meshes:
		node.visible = not on and _iron
	for node in _putter:
		node.visible = on
	if _feet:
		_feet.club_points = PackedVector3Array(CLUB_HEAD_POINTS["putter" if on else ("iron" if _iron else "driver")])
	_club_fit("putter" if on else ("iron" if _iron else "driver"))


## Where the ball sits on the face. The face's centre (the sweet spot,
## _sweet_spot) should meet the ball's middle: a driver struck a little
## above it, off a ball teed up, its sole clear of the ground (it sweeps the
## ball on the way up); an iron struck at the middle or, off the turf,
## low on the face (its sole on the ground: GolferFeet keeps it out of it);
## the putter's sole skimming the green.
const DRIVER_HIGH := 0.005
const PUTTER_SOLE := 0.003
## The most the strike may slide him (metres): beyond, something else is
## wrong and the slide would show.
const STRIKE_MAX := Vector3(0.0, 0.05, 0.15)
## Each club head's sweet spot in the club bone's frame, by head mesh.
static var _sweet := {}


## The club family in his hands: "driver", "iron" or "putter".
func club_kind() -> String:
	return "putter" if _putting else ("iron" if _iron else "driver")


## The middle of `club`'s face, in the club bone's frame: the centroid of
## the head's largest flat area facing the target at address (the hosel,
## sole and crown left out). The head's vertices' mean, which the clips
## were fitted to, sits toward the hosel: the ball met the face 2 to 9 cm
## in from the middle, on the heel.
func _sweet_spot(club: String) -> Vector3:
	var head_name: String = (SWING_FIT[club] if SWING_FIT.has(club) else CLUB_FIT[club])[0]
	if _sweet.has(head_name):
		return _sweet[head_name]
	var mi := _model.find_child(head_name, true, false) as MeshInstance3D
	var head := _club_head(head_name)
	if mi == null or head.is_empty():
		return Vector3.ZERO
	var bind := Transform3D.IDENTITY
	for b in mi.skin.get_bind_count():
		if mi.skin.get_bind_name(b) == &"club":
			bind = mi.skin.get_bind_pose(b)
	# The club's turn at address, to tell which way the face looks.
	var address: StringName = (SWING_FIT[club] if SWING_FIT.has(club) else CLUB_FIT[club])[1]
	var bone := _skeleton.find_bone("club")
	var turn := Basis.IDENTITY
	if bone >= 0 and _player.has_animation(address):
		turn = (_between(_model, _skeleton) * clip_pose(_skeleton, _player.get_animation(address), 0.5, bone)).basis.orthonormalized()
	var centres := PackedVector3Array()
	var normals := PackedVector3Array()
	var areas := PackedFloat32Array()
	for i in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(i)
		var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			idx.resize(vs.size())
			for k in vs.size():
				idx[k] = k
		for k in range(0, idx.size() - 2, 3):
			var a := bind * vs[idx[k]]
			var b := bind * vs[idx[k + 1]]
			var c := bind * vs[idx[k + 2]]
			var n := (b - a).cross(c - a)
			var area := n.length() * 0.5
			if area < 1e-9:
				continue
			n = n.normalized()
			if not ns.is_empty() and n.dot(bind.basis * (ns[idx[k]] + ns[idx[k + 1]] + ns[idx[k + 2]])) < 0.0:
				n = -n
			centres.append((a + b + c) / 3.0)
			normals.append((turn * n).normalized())
			areas.append(area)
	# Toward the target is -x; a lofted face looks up too. Start from every
	# facet facing forward, then keep those within 12 degrees of their mean.
	var mean := Vector3.LEFT
	var limit := 0.5
	for _pass in 6:
		var sum := Vector3.ZERO
		for k in normals.size():
			if normals[k].dot(mean) > limit:
				sum += normals[k] * areas[k]
		if sum.length_squared() < 1e-12:
			break
		mean = sum.normalized()
		limit = cos(deg_to_rad(12.0))
	var at := Vector3.ZERO
	var total := 0.0
	for k in normals.size():
		if normals[k].dot(mean) > limit:
			at += centres[k] * areas[k]
			total += areas[k]
	var out := at / total if total > 0.0 else Vector3.ZERO
	if total <= 0.0:
		for p in head:
			out += p
		out /= head.size()
	_sweet[head_name] = out
	return out


## Fits the strike for this body, club, lie and ball, if anything changed
## since the last time (at address and as the swing starts).
func _ensure_strike() -> void:
	if _strike_dirty and is_inside_tree() and _feet != null and _feet.ground.is_valid():
		fit_strike()


## Fits the strike: poses the address and the strike clip on the skeleton
## and runs every modifier (the body fitted to the clubs, the slope, the
## knees, the hands) to find where the face's centre meets the ball, then
## sets GolferFeet's slide to bring it onto the ball's middle (left and
## right on the face, and up and down as DRIVER_HIGH and PUTTER_SOLE say),
## and the clip's moment of impact. Three passes: the later ones take up
## what the slide itself changed (the knees, the club kept off the ground). The clip and the skeleton are
## left as they were.
func fit_strike() -> void:
	_strike_dirty = false
	var club := club_kind()
	var spec: Array = SWING_FIT[club] if SWING_FIT.has(club) else [CLUB_FIT[club][0], CLUB_FIT[club][1], &"putt", Vector2(0.8, 1.25)]
	var address: StringName = spec[1]
	var strike: StringName = spec[2]
	var bone := _skeleton.find_bone("club")
	if bone < 0 or not _player.has_animation(address) or not _player.has_animation(strike):
		return
	var sweet := _sweet_spot(club)
	# The club about to be swung, as fitted to this body (play() sets it
	# just after this).
	_feet.club_points = PackedVector3Array(CLUB_HEAD_POINTS[club])
	_club_fit(club)
	var strike_anim := _player.get_animation(strike)
	var count := _skeleton.get_bone_count()
	var saved: Array = []
	for i in count:
		saved.append([_skeleton.get_bone_pose_position(i), _skeleton.get_bone_pose_rotation(i), _skeleton.get_bone_pose_scale(i)])
	var off: Array[SkeletonModifier3D] = []
	for m: SkeletonModifier3D in [_look, _twist]:
		if m != null and m.active:
			m.active = false
			off.append(m)
	var hands_was := [_hands.influence, _hands.holding, _hands.grip] if _hands else []
	if _hands:
		var ref: StringName = GolferHands.GRIP_CLIPS.get(strike, &"")
		if _hands.grips.has(ref):
			_hands.grip = _hands.grips[ref]
			_hands.holding = true
			_hands.influence = 1.0
	_probing = true
	_skeleton.set_meta(&"probing", true)
	_feet.strike_address = Vector3.ZERO
	_feet.strike_impact = Vector3.ZERO
	var to_sk := _between(self, _skeleton).basis.inverse()
	var ball := global_transform * BALL
	ball.y = float(_feet.ground.call(ball.x, ball.z)) + BALL_RADIUS + _lift
	var key_times := PackedFloat32Array()
	var tracks := clip_tracks(strike_anim)
	var hand: int = tracks.get("%s %d" % [_skeleton.get_bone_name(_skeleton.get_bone_parent(bone)), Animation.TYPE_ROTATION_3D], -1)
	var window: Vector2 = spec[3]
	if hand >= 0:
		for k in strike_anim.track_get_key_count(hand):
			var t := strike_anim.track_get_key_time(hand, k)
			if t >= window.x - 0.05 and t <= window.y:
				key_times.append(t)
	var impact_t := -1.0
	for _pass in 3:
		_feet.probe_strike = _pass > 0
		# Address: the face's centre in line with the ball (out from him).
		var at := _probe(address, 0.5)
		var s := global_transform.affine_inverse() * (at * sweet)
		var b := global_transform.affine_inverse() * ball
		var add_z := clampf(b.z - s.z, -STRIKE_MAX.z, STRIKE_MAX.z)
		# Impact: the first moment the face's centre reaches the back of the
		# ball, down by it, between keys then halved down to a millimetre.
		# At impact the club is fitted clear of the ground by the slide itself:
		# GolferFeet's wrist turn (_keep_club_up) swings a head that is in
		# the turf out and up by a lever, the wrong way to fit by.
		var points := _feet.club_points
		_feet.club_points = PackedVector3Array()
		var reach := func(t: float) -> float:
			var g := _probe(strike, t)
			return (global_transform.affine_inverse() * (g * sweet)).x - (b.x + BALL_RADIUS)
		impact_t = -1.0
		var prev_t := -1.0
		var prev_d := 0.0
		for t in key_times:
			var d: float = reach.call(t)
			var low := (global_transform.affine_inverse() * (_probe_club * sweet)).y - b.y < 0.25
			if prev_t >= 0.0 and prev_d > 0.0 and d <= 0.0 and low:
				var lo := prev_t
				var hi := t
				for _i in 10:
					var mid := (lo + hi) * 0.5
					if float(reach.call(mid)) > 0.0:
						lo = mid
					else:
						hi = mid
				impact_t = hi
				break
			prev_t = t
			prev_d = d
		if impact_t < 0.0:
			_feet.club_points = points
			break
		var g := _probe(strike, impact_t)
		_feet.club_points = points
		s = global_transform.affine_inverse() * (g * sweet)
		var sole := INF
		for p in CLUB_HEAD_POINTS[club]:
			var w := g * (p as Vector3)
			sole = minf(sole, w.y - float(_feet.ground.call(w.x, w.z)))
		var dy := 0.0
		match club:
			"driver":
				dy = maxf(b.y - DRIVER_HIGH - s.y, -sole)
			"iron":
				dy = maxf(b.y - s.y, -sole)
			_:
				dy = PUTTER_SOLE - sole
		var imp := Vector3(0.0, clampf(dy, -STRIKE_MAX.y, STRIKE_MAX.y), clampf(b.z - s.z, -STRIKE_MAX.z, STRIKE_MAX.z))
		var add := Vector3(0.0, 0.0, add_z)
		if _pass == 0:
			_feet.strike_address = to_sk * add
			_feet.strike_impact = to_sk * imp
			_feet.impact_at[strike] = impact_t
		else:
			_feet.strike_address += to_sk * add
			_feet.strike_impact += to_sk * imp
	_feet.probe_clip = &""
	_feet.probe_strike = false
	_probing = false
	_skeleton.remove_meta(&"probing")
	for m in off:
		m.active = true
	if _hands:
		_hands.influence = hands_was[0]
		_hands.holding = hands_was[1]
		_hands.grip = hands_was[2]
	for i in count:
		_skeleton.set_bone_pose_position(i, saved[i][0])
		_skeleton.set_bone_pose_rotation(i, saved[i][1])
		_skeleton.set_bone_pose_scale(i, saved[i][2])
	if impact_t > 0.0:
		_impact_t[strike] = impact_t
		_feet.impact_at[strike] = impact_t
	else:
		_feet.strike_address = Vector3.ZERO
		_feet.strike_impact = Vector3.ZERO


## The club bone (world) with `clip` posed `t` seconds in and every
## modifier run on it, for fit_strike.
func _probe(clip: StringName, t: float) -> Transform3D:
	var anim := _player.get_animation(clip)
	for i in _skeleton.get_bone_count():
		_skeleton.reset_bone_pose(i)
	for i in anim.get_track_count():
		var bone := _skeleton.find_bone(anim.track_get_path(i).get_concatenated_subnames())
		if bone < 0:
			continue
		match anim.track_get_type(i):
			Animation.TYPE_POSITION_3D:
				_skeleton.set_bone_pose_position(bone, anim.position_track_interpolate(i, t))
			Animation.TYPE_ROTATION_3D:
				_skeleton.set_bone_pose_rotation(bone, anim.rotation_track_interpolate(i, t))
			Animation.TYPE_SCALE_3D:
				_skeleton.set_bone_pose_scale(bone, anim.scale_track_interpolate(i, t))
	_feet.probe_clip = clip
	_feet.probe_t = t
	_skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
	return _probe_club


func _on_probe_pose() -> void:
	if _probing:
		var bone := _skeleton.find_bone("club")
		_probe_club = _skeleton.global_transform * _skeleton.get_bone_global_pose(bone)


## True while fit_strike poses the skeleton (the cloth and muscles skip
## those updates).
func probing() -> bool:
	return _probing


## Draws the frame of impact. At 60 frames a second the club head moves
## some 70 cm between frames coming into the ball, so the frame where it is
## on the ball was never drawn: the ball just left as the head went by,
## behind it or past it. When a strike clip passes its moment of impact this
## frame, it is set back to that moment (under a frame's delay), and the
## ball leaves from it (`struck`).
func _process(_delta: float) -> void:
	if _player == null or not _player.is_playing():
		_last_clip = &""
		return
	var clip := _player.current_animation
	var pos := _player.current_animation_position
	if clip != _last_clip:
		_last_clip = clip
		_last_pos = pos if _following == &"" else INF
		return
	if _following == &"" and _impact_t.has(clip):
		var at: float = _impact_t[clip]
		if _last_pos < at and pos >= at and pos - at < 0.1:
			_player.seek(at, true)
			pos = at
			struck.emit()
	_last_pos = pos if _following == &"" else INF


## The moment of impact in `clip` for this body (fit_strike).
func impact_time(clip: StringName) -> float:
	return _impact_t.get(clip, PUTT_IMPACT if clip == &"putt" else SWING_IMPACT)


## GolferFeet holds the club in his hands as fitted to this body.
func _club_fit(club: String) -> void:
	if _feet:
		var fit: Array = _fits.get(club, [Vector3.ZERO, Vector3.ZERO])
		_feet.choke = fit[0]
		_feet.stance = fit[1]


## Fits the putter to this body. The clips were baked on the Mixamo person
## (tools/golfer/mixamo_bake.py, club_length.py); another body's joints put
## the hands elsewhere. On Man 2 the putter head landed 5 cm past the ball
## and 6 cm into the green, where GolferFeet lifted it by the wrist, further
## out and toe down: he stood too close, with the putter beyond the ball.
## At address the grip is choked down (or let out a little) until the sole
## sits on the green, and the body slides so the ball is in the middle of
## the face (the head's vertices' mean, as club_length.py) with the face
## PUTT_GAP behind it. The putt strikes from there.
func _fit_clubs() -> void:
	_fits.clear()
	for club: String in CLUB_FIT:
		var at := _club_at(club)
		if at.is_empty():
			continue
		var g: Transform3D = at.club
		var shaft: Vector3 = at.shaft
		var low := INF
		for p: Vector3 in at.head:
			low = minf(low, (g * p).y)
		var spec: Array = CLUB_FIT[club]
		var choke := 0.0
		if shaft.y < -0.1:
			choke = clampf((float(spec[3]) - low) / -shaft.y, CLUB_CHOKE.x, CLUB_CHOKE.y)
		var c: Vector3 = -(at.mid as Vector3).normalized() * choke / float(at.unit)
		var box := _club_box(at, c)
		var slide := Vector3(BALL.x + BALL_RADIUS + PUTT_GAP - box.position.x, 0.0, BALL.z - _club_middle(at, c).z)
		_fits[club] = [c, (at.to_golfer as Transform3D).basis.inverse() * slide]


## Fits the driver and irons to this body: as the Mixamo person the clips
## were baked on holds them (their strike checked by club_length.py and in
## the game), not to fixed numbers. On Man 2 the iron sat 5 cm further out
## and 8 cm into the ground at address and met the ball 2 cm out and 4 cm
## low. The grip is choked down (or let out) until the sole at impact is as
## low as the Mixamo person's, and the body slides in or out to split the
## difference between where the head sits at address and meets the ball.
func _fit_swings(offsets: Dictionary) -> void:
	var ref := _swing_reference(offsets)
	for club: String in SWING_FIT:
		var mine := swing_metrics(club)
		if mine.is_empty() or not ref.has(club):
			continue
		var theirs: Dictionary = ref[club]
		var shaft: Vector3 = mine.shaft
		var choke := 0.0
		if shaft.y < -0.1:
			choke = clampf((float(theirs.low) - float(mine.low)) / -shaft.y, CLUB_CHOKE.x, CLUB_CHOKE.y)
		var c: Vector3 = -(mine.dir as Vector3) * choke / float(mine.unit)
		mine = swing_metrics(club, c)
		var dz := ((theirs.address as Vector3).z - (mine.address as Vector3).z
			+ (theirs.impact as Vector3).z - (mine.impact as Vector3).z) * 0.5
		_fits[club] = [c, (mine.basis as Basis).inverse() * Vector3(0.0, 0.0, dz)]


## The Mixamo person's swing_metrics, read once (the skeleton is set to
## their joints for it, then back to `offsets`).
static var _swing_ref := {}


func _swing_reference(offsets: Dictionary) -> Dictionary:
	if not _swing_ref.is_empty():
		return _swing_ref
	var parts := GolferParts.shared()
	var who: Dictionary = (parts.info.get("people", {}) as Dictionary).get(PlayerLook.MIXAMO_PERSON, {})
	if who.is_empty():
		return {}
	var theirs := parts.joint_offsets({})
	for bone: String in who.joints:
		var d: Array = who.joints[bone]
		theirs[bone] = Vector3(d[0], d[1], d[2])
	_fit_skeleton(theirs)
	for club: String in SWING_FIT:
		var m := swing_metrics(club)
		if not m.is_empty():
			_swing_ref[club] = m
	_fit_skeleton(offsets)
	return _swing_ref


## Where `club`'s head sits from the clips alone, unscaled (golfer frame
## at height 1:1, the ball at BALL), with the club bone slid `choke` in its
## own frame: the middle of its vertices at address and at the impact key
## (the first, down at the ball, where the face has reached it) and its sole there, the
## shaft (grip to head) at impact, and the head's direction in the club's
## frame, metres per skeleton unit and the skeleton's basis.
func swing_metrics(club: String, choke := Vector3.ZERO) -> Dictionary:
	var spec: Array = SWING_FIT[club]
	var bone := _skeleton.find_bone("club")
	var head := _club_head(spec[0])
	if bone < 0 or head.is_empty() or not _player.has_animation(spec[1]) or not _player.has_animation(spec[2]):
		return {}
	var to := _between(_model, _skeleton)
	var mid := Vector3.ZERO
	for p in head:
		mid += p
	mid /= head.size()
	var out := {"dir": mid.normalized(), "unit": to.basis.get_scale().x, "basis": to.basis}
	var at := func(anim: Animation, t: float, tracks: Dictionary) -> Transform3D:
		var g := to * clip_pose(_skeleton, anim, t, bone, tracks)
		g.origin += g.basis * choke
		return g
	var anim := _player.get_animation(spec[1])
	out["address"] = (at.call(anim, 0.5, clip_tracks(anim)) as Transform3D) * mid
	anim = _player.get_animation(spec[2])
	var tracks := clip_tracks(anim)
	var hand: int = tracks.get("%s %d" % [_skeleton.get_bone_name(_skeleton.get_bone_parent(bone)), Animation.TYPE_ROTATION_3D], -1)
	if hand < 0:
		return {}
	var window: Vector2 = spec[3]
	for k in anim.track_get_key_count(hand):
		var t := anim.track_get_key_time(hand, k)
		if t < window.x or t > window.y:
			continue
		var g: Transform3D = at.call(anim, t, tracks)
		var lead := INF
		var low := INF
		for p in head:
			var q := g * p
			lead = minf(lead, q.x)
			low = minf(low, q.y)
		# (Near the ground: at the top the head is past the ball too.)
		if lead <= BALL.x + BALL_RADIUS and low < 0.2:
			out["impact"] = g * mid
			out["low"] = low
			out["shaft"] = (g * mid - g.origin).normalized()
			return out
	return {}


## The club head's bounds where it is fitted (CLUB_FIT), as fitted, in the
## golfer's frame (the clip and GolferFeet's part, before the other runtime
## helpers), and the middle of its vertices: for the tests.
func club_at_ball(club: String) -> Array:
	var at := _club_at(club)
	if at.is_empty():
		return [AABB(), Vector3.ZERO]
	var fit: Array = _fits.get(club, [Vector3.ZERO, Vector3.ZERO])
	var slide := (at.to_golfer as Transform3D).basis * (fit[1] as Vector3)
	var box := _club_box(at, fit[0])
	box.position += slide
	return [box, _club_middle(at, fit[0]) + slide]


## The club where it is fitted (CLUB_FIT), from the clip alone: the club bone and left
## wrist (golfer frame, the model at its spot), the head's vertices in the
## club's frame and their middle, the shaft (grip to head), metres per unit
## of the skeleton, and which club.
func _club_at(club: String) -> Dictionary:
	var spec: Array = CLUB_FIT[club]
	var bone := _skeleton.find_bone("club")
	var head := _club_head(spec[0])
	if bone < 0 or head.is_empty() or not _player.has_animation(spec[1]):
		return {}
	var anim := _player.get_animation(spec[1])
	var tracks := clip_tracks(anim)
	var to_golfer := Transform3D(Basis.from_scale(_model.scale), _rest) * _between(_model, _skeleton)
	var mid := Vector3.ZERO
	for p in head:
		mid += p
	mid /= head.size()
	var t: float = (spec[2] as Vector2).x
	var g := to_golfer * clip_pose(_skeleton, anim, t, bone, tracks)
	var wrist := to_golfer * clip_pose(_skeleton, anim, t, _skeleton.get_bone_parent(bone), tracks)
	return {"to_golfer": to_golfer, "club": g, "wrist": wrist.origin, "head": head, "mid": mid,
		"shaft": (g * mid - g.origin).normalized(), "unit": to_golfer.basis.get_scale().x, "name": club}


## The middle of the head's vertices, placed as _club_box places them.
func _club_middle(at: Dictionary, choke: Vector3) -> Vector3:
	var g := _club_lifted(at, choke)
	var sum := Vector3.ZERO
	for p: Vector3 in at.head:
		sum += g * p
	return sum / (at.head as PackedVector3Array).size()


## The head's bounds with the club bone slid `choke` in its own frame and,
## where the head is still in the ground (a choke at its limit), the wrist
## bent to lift it as GolferFeet._keep_club_up does on level ground.
func _club_box(at: Dictionary, choke: Vector3) -> AABB:
	var g := _club_lifted(at, choke)
	var head: PackedVector3Array = at.head
	var box := AABB(g * head[0], Vector3.ZERO)
	for p in head:
		box = box.expand(g * p)
	return box


## The club bone (golfer frame) for _club_box.
func _club_lifted(at: Dictionary, choke: Vector3) -> Transform3D:
	var g: Transform3D = at.club
	g.origin += g.basis * choke
	var wrist: Vector3 = at.wrist
	for _pass in 3:
		var lowest := 0.0
		var deepest := Vector3.ZERO
		for p in CLUB_HEAD_POINTS[at.name]:
			var q := g * (p as Vector3)
			if -q.y > lowest:
				lowest = -q.y
				deepest = q
		if lowest < 1e-3:
			break
		var v := deepest - wrist
		var flat := Vector3(v.x, 0.0, v.z)
		var axis := v.cross(Vector3.UP)
		if axis.length_squared() < 1e-6:
			break
		var turn := minf(lowest / maxf(flat.length(), GolferFeet.CLUB_MIN_REACH), GolferFeet.MAX_CLUB_TURN)
		var r := Basis(axis.normalized(), turn)
		g = Transform3D(r, wrist - r * wrist) * g
	return g


## The club head mesh `node_name`'s vertices in the club bone's frame.
func _club_head(node_name: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var mi := _model.find_child(node_name, true, false) as MeshInstance3D
	if mi == null or mi.mesh == null or mi.skin == null:
		return out
	var bind := Transform3D.IDENTITY
	var found := false
	for b in mi.skin.get_bind_count():
		if mi.skin.get_bind_name(b) == &"club":
			bind = mi.skin.get_bind_pose(b)
			found = true
	if not found:
		return out
	for i in mi.mesh.get_surface_count():
		for v: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			out.append(bind * v)
	return out


## `bone`'s pose in the skeleton's frame `t` seconds into `anim`, straight
## from its tracks and the skeleton's rests (no modifiers), without
## touching the skeleton.
static func clip_pose(sk: Skeleton3D, anim: Animation, t: float, bone: int, tracks := {}) -> Transform3D:
	if tracks.is_empty():
		tracks = clip_tracks(anim)
	var out := Transform3D.IDENTITY
	while bone >= 0:
		var local := sk.get_bone_rest(bone)
		var bone_name := sk.get_bone_name(bone)
		var at: int = tracks.get("%s %d" % [bone_name, Animation.TYPE_POSITION_3D], -1)
		if at >= 0:
			local.origin = anim.position_track_interpolate(at, t)
		at = tracks.get("%s %d" % [bone_name, Animation.TYPE_ROTATION_3D], -1)
		if at >= 0:
			local.basis = Basis(anim.rotation_track_interpolate(at, t))
		out = local * out
		bone = sk.get_bone_parent(bone)
	return out


## `anim`'s tracks by "bone type", for clip_pose.
static func clip_tracks(anim: Animation) -> Dictionary:
	var tracks := {}
	for i in anim.get_track_count():
		tracks["%s %d" % [anim.track_get_path(i).get_concatenated_subnames(), anim.track_get_type(i)]] = i
	return tracks


## Holds the arms, hands and club in `address` as `swing` has them at its
## start, so the club head rests just behind the ball, as a real golfer's
## does, and the takeaway starts from there with no jump; the body keeps
## the address clip's movement. The clips are shared by every golfer, so
## this runs once per clip.
static func hold_arms(sk: Skeleton3D, player: AnimationPlayer, address: StringName, swing: StringName) -> void:
	if not player.has_animation(address) or not player.has_animation(swing):
		return
	var anim := player.get_animation(address)
	if anim.has_meta(&"arms_held"):
		return
	anim.set_meta(&"arms_held", true)
	var from := player.get_animation(swing)
	var tracks := clip_tracks(from)
	var arms := {}
	for root_name in ["clavicle_l", "clavicle_r"]:
		var root := sk.find_bone(root_name)
		if root < 0:
			continue
		for bone in sk.get_bone_count():
			var b := bone
			while b >= 0 and b != root:
				b = sk.get_bone_parent(b)
			if b == root:
				arms[sk.get_bone_name(bone)] = true
	for i in anim.get_track_count():
		var bone_name := anim.track_get_path(i).get_concatenated_subnames()
		if not arms.has(bone_name):
			continue
		var type := anim.track_get_type(i)
		var at: int = tracks.get("%s %d" % [bone_name, type], -1)
		if at < 0:
			continue
		for k in anim.track_get_key_count(i):
			match type:
				Animation.TYPE_ROTATION_3D:
					anim.track_set_key_value(i, k, from.rotation_track_interpolate(at, 0.0))
				Animation.TYPE_POSITION_3D:
					anim.track_set_key_value(i, k, from.position_track_interpolate(at, 0.0))


## `node`'s transform relative to its ancestor `top`.
static func _between(top: Node3D, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != top and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t
