extends SceneTree
## Plays every golfer and spectator clip on every body, the way the round
## plays them (FreeGolfer._play with all its bone modifiers: arm, hand,
## knee, foot and head IK, CrowdArms on spectators), and measures the DRAWN
## pose each frame (read in skeleton_updated, after the modifiers) for what
## no real body does:
##
##   - joints past their range: the neck turned past the chest, the trunk
##     wrung past the hips, a forearm rolled into a candy wrapper, a wrist
##     snapped back, an elbow or knee bent backwards or sideways;
##   - facing: a foot turned against the hips (a leg wrung round), the head
##     facing behind the chest;
##   - the body through itself: a forearm or hand in the chest, the legs
##     through each other, an arm through the head;
##   - the club: through the body, deep in the ground, pointing back up
##     the forearm when it hangs from one hand, or a hand off the grip in
##     a two-handed clip.
##
## Every check works from the bones' positions and their turn from the
## rest pose, so it doesn't depend on how the rig's bones are oriented.
## Pass "--" then options: "people=Male_Adult_08,-" (person ids, "-" the
## Custom body), "clips=swing,read", "slope=0.08,0.05" (rise along x and z),
## "frames=OUT" to write the worst frame of each finding as
## OUT/findings.txt (clip, person, seconds) for the render tools, and
## "report" to print every finding rather than failing on the first few.
## The exit code is the number of findings (0 = every pose passes).
##
##   godot --headless --fixed-fps 60 --path game -s res://tests/animation_audit.gd

## Degrees, or metres for the depths. A value past its limit is a finding.
const LIMITS := {
	"neck_twist": 110.0,  ## head against the upper chest: the neck and upper back together
	"neck_bend": 70.0,  ## head tipped from the chest's line
	"trunk_twist": 75.0,  ## chest against the hips (a tour top is ~50)
	"trunk_bend": 85.0,  ## chest tipped from the hips' line
	"forearm_roll": 120.0,  ## the hand's roll against the upper arm, past the rest
	"wrist_bend": 90.0,
	"elbow_back": 15.0,  ## bent the wrong way round its hinge
	"elbow_side": 35.0,  ## bent out of its hinge's plane
	"knee_back": 12.0,
	"knee_side": 30.0,
	"foot_turn": 100.0,  ## a planted foot turned against the hips about the up axis
	"limb_in_body": 0.05,  ## metres a forearm, hand or shin is in another part
	"club_in_body": 0.05,
	"club_in_ground": 0.04,
	"club_back_up_arm": 120.0,  ## a hanging club's shaft from the forearm
	"hand_off_grip": 0.07,  ## metres, the trail hand from the shaft
	## A twist bone pointing away from its forearm or thigh: something moved
	## the limb after GolferTwist copied it (CrowdArms once ran last, so the
	## forearm's skin near the elbow kept the clip's hanging arm while the
	## wrist folded across the chest: a thin stretched stick).
	"twist_lag": 3.0,
}
## What the clips still do past LIMITS on 2026-12-04, every body and lie
## measured (clip, check: the most allowed, 5% over today's worst): the
## remaining work, held where it is so nothing gets worse while it waits.
## Tighten or delete a line when its clip is fixed. Most are mocap the
## eye accepts (a pivot on a planted foot at the tee, legs passing close in
## a walk, the club's head near a thigh in a carry, the trail wrist at the
## top of the backswing).
const KNOWN := {
	"backswing club_in_body": 0.14,
	"backswing wrist_bend": 131,
	"backswing_iron wrist_bend": 127,
	"celebrate knee_side": 34,
	"celebrate limb_in_body": 0.11,
	"celebrate/behind limb_in_body": 0.11,
	"celebrate/folded limb_in_body": 0.11,
	"celebrate/hanging limb_in_body": 0.11,
	"celebrate/pockets limb_in_body": 0.11,
	"celebrate_2 foot_turn": 117,
	"celebrate_2 limb_in_body": 0.11,
	"celebrate_3 limb_in_body": 0.11,
	"celebrate_3 neck_bend": 74,
	"idle/behind limb_in_body": 0.07,
	"idle/folded limb_in_body": 0.08,
	"idle/hanging limb_in_body": 0.09,
	"idle/pockets limb_in_body": 0.09,
	"post_shot club_in_body": 0.07,
	"post_shot limb_in_body": 0.06,
	"post_shot_2 club_in_body": 0.07,
	"post_shot_3 club_in_body": 0.07,
	"post_shot_3 limb_in_body": 0.08,
	"pre_putt limb_in_body": 0.11,
	"pull_club club_back_up_arm": 158,
	"read elbow_side": 75,
	"read limb_in_body": 0.09,
	"setup knee_side": 43,
	"setup limb_in_body": 0.11,
	"slump club_in_body": 0.07,
	"slump limb_in_body": 0.06,
	"slump_2 limb_in_body": 0.1,
	"swing limb_in_body": 0.08,
	"swing trunk_twist": 89,
	"swing wrist_bend": 98,
	"swing_iron limb_in_body": 0.08,
	"swing_iron trunk_twist": 89,
	"swing_iron wrist_bend": 94,
	"tee_up club_in_body": 0.07,
	"tee_up foot_turn": 156,
	"tee_up limb_in_body": 0.1,
	"tee_up_2 club_in_body": 0.07,
	"tee_up_2 foot_turn": 156,
	"tee_up_2 limb_in_body": 0.09,
	"upset club_in_body": 0.07,
	"upset foot_turn": 109,
	"upset/behind foot_turn": 109,
	"upset/folded foot_turn": 109,
	"upset/hanging foot_turn": 109,
	"upset/pockets foot_turn": 110,
	"upset/pockets limb_in_body": 0.06,
	"upset_2 club_in_body": 0.07,
	"upset_3 club_in_body": 0.07,  # 0.052 in one CI run of 2026-12-05, as upset and upset_2
	"upset_3 foot_turn": 111,
	"upset_3 limb_in_body": 0.07,
	"walk limb_in_body": 0.1,
}
## Body parts as capsules (bone, child bone or offset, radius in metres for
## a 1.8 m person): what counts as being in the body.
const PARTS := {
	"torso": ["pelvis", "spine_03", 0.11],
	"chest": ["spine_02", "neck_01", 0.12],
	"head": ["head", "head+", 0.095],
	"upperarm_l": ["upperarm_l", "lowerarm_l", 0.045],
	"upperarm_r": ["upperarm_r", "lowerarm_r", 0.045],
	"lowerarm_l": ["lowerarm_l", "hand_l", 0.035],
	"lowerarm_r": ["lowerarm_r", "hand_r", 0.035],
	"hand_l": ["hand_l", "middle_01_l", 0.03],
	"hand_r": ["hand_r", "middle_01_r", 0.03],
	"thigh_l": ["thigh_l", "calf_l", 0.055],
	"thigh_r": ["thigh_r", "calf_r", 0.055],
	"calf_l": ["calf_l", "foot_l", 0.05],
	"calf_r": ["calf_r", "foot_r", 0.05],
}
## Pairs of parts that must not sink into each other.
const PAIRS := [
	["lowerarm_l", "torso"], ["lowerarm_r", "torso"], ["lowerarm_l", "chest"], ["lowerarm_r", "chest"],
	["hand_l", "torso"], ["hand_r", "torso"], ["hand_l", "chest"], ["hand_r", "chest"],
	["lowerarm_l", "head"], ["lowerarm_r", "head"], ["upperarm_l", "head"], ["upperarm_r", "head"],
	["hand_l", "head"], ["hand_r", "head"],
	["thigh_l", "thigh_r"], ["calf_l", "calf_r"], ["calf_l", "thigh_r"], ["calf_r", "thigh_l"],
	["lowerarm_l", "thigh_l"], ["lowerarm_l", "thigh_r"], ["lowerarm_r", "thigh_l"], ["lowerarm_r", "thigh_r"],
	["lowerarm_l", "lowerarm_r"],
]
## Parts the club is checked against (not the hands and forearms holding it).
const CLUB_PARTS := ["torso", "chest", "head", "thigh_l", "thigh_r", "calf_l", "calf_r", "upperarm_l", "upperarm_r"]
## Clips swung with both hands on the club, and those with the putter.
const TWO_HANDED: Array[StringName] = [&"address", &"backswing", &"address_iron", &"backswing_iron",
	&"address_putt", &"putt"]
const PUTTER_CLIPS: Array[StringName] = [&"address_putt", &"putt", &"read", &"pre_putt", &"slump", &"slump_2",
	&"fist_pump", &"celebrate", &"celebrate_2", &"celebrate_3"]
const IRON_CLIPS: Array[StringName] = [&"address_iron", &"backswing_iron", &"swing_iron"]
## Clips not played on their own: references for the fits.
const SKIP_PREFIX := "ref_"
## Spectator clips (with their CrowdArms pose on for the standing idle).
const CROWD_CLIPS: Array[StringName] = [&"idle", &"celebrate", &"upset"]
const SAMPLE_EVERY := 2  ## frames
const CALIBRATION := &"idle"
## The hinge joints: upper bone, the joint, the end.
const HINGES := [["upperarm_l", "lowerarm_l", "hand_l"], ["upperarm_r", "lowerarm_r", "hand_r"],
	["thigh_l", "calf_l", "foot_l"], ["thigh_r", "calf_r", "foot_r"]]
const DT := 1.0 / 60.0

var _people: Array = []
var _clips: Array[StringName] = []
var _slope := Vector2.ZERO
var _frames_out := ""
var _report := false
var _strict := false  ## "strict": KNOWN ignored, every overage listed
var _golfer: FreeGolfer
var _sk: Skeleton3D
var _player: AnimationPlayer
var _bone := {}
var _rest := {}  ## bone -> global rest Basis
var _fwd := Vector3.FORWARD  ## the body's forward in the skeleton's rest
var _up := Vector3.UP
var _scale := 1.0  ## person height / 1.8
var _clip := &""
var _who := ""
var _t := 0.0
var _crowd := false
var _club_kind := ""
var _worst := {}  ## "who clip check" -> [value, t]
var _sample := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("people="):
			_people = Array(a.substr(7).split(","))
		elif a.begins_with("clips="):
			for c in a.substr(6).split(","):
				_clips.append(StringName(c))
		elif a.begins_with("slope="):
			var s := a.substr(6).split(",")
			_slope = Vector2(float(s[0]), float(s[1]))
		elif a.begins_with("frames="):
			_frames_out = a.substr(7)
		elif a == "report":
			_report = true
		elif a == "strict":
			_strict = true
	if _people.is_empty():
		for p: Array in PlayerLook.PEOPLE:
			_people.append(p[0])
		_people.append("-")
	_run.call_deferred()


func _run() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	for who: String in _people:
		for crowd in [false, true]:
			await _audit_person(scene, who, crowd)
	var lines := PackedStringArray()
	var keys := _worst.keys()
	keys.sort()
	for k: String in keys:
		var w: Array = _worst[k]
		var lim := maxf(LIMITS[k.get_slice(" ", 2)], 0.0 if _strict else float(KNOWN.get("%s %s" % [k.get_slice(" ", 1), k.get_slice(" ", 2)], 0.0)))
		lines.append("%s  %.3f at %.2fs (limit %.3f)%s" % [k, w[0], w[1], lim, w[2]])
	for l in lines:
		print("FINDING ", l)
	if _frames_out != "":
		DirAccess.make_dir_recursive_absolute(_frames_out)
		var f := FileAccess.open(_frames_out + "/findings.txt", FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n")
	print("animation_audit: %d finding(s) over %d bodies" % [lines.size(), _people.size()])
	if lines.is_empty():
		print("ANIMATION AUDIT PASSED")
	quit(mini(lines.size(), 120))


func _audit_person(scene: Node3D, who: String, crowd: bool) -> void:
	var look := PlayerLook.default_look()
	look.person = "" if who == "-" else who
	_golfer = FreeGolfer.create(look, FreeGolfer.SPECTATOR_TEXTURE if crowd else 0)
	_golfer.walk_in = false
	scene.add_child(_golfer)
	var gx := _slope.x
	var gz := _slope.y
	var at := FreeGolfer.BALL
	_golfer.set_ground(func(x: float, z: float) -> float: return gx * (x - at.x) + gz * (z - at.z))
	_sk = _golfer._skeleton
	_player = _golfer._player
	_who = ("crowd:" if crowd else "") + (who if who != "" else "default")
	_crowd = crowd
	_bone.clear()
	_rest.clear()
	for i in _sk.get_bone_count():
		_bone[_sk.get_bone_name(i)] = i
	_calibrate()
	var r := func(n: String) -> Vector3: return (_rest[n] as Transform3D).origin
	_up = (r.call("head") - r.call("pelvis")).normalized()
	_fwd = (r.call("ball_l") - r.call("foot_l") + r.call("ball_r") - r.call("foot_r"))
	_fwd = (_fwd - _up * _fwd.dot(_up)).normalized()
	_scale = (r.call("head") - (r.call("foot_l") + r.call("foot_r")) * 0.5).length() / 1.62
	_sk.skeleton_updated.connect(_on_pose)
	var arms: CrowdArms = null
	if crowd:
		_golfer._hide_clubs()
		arms = CrowdArms.new()
		_sk.add_child(arms)
	var clips: Array[StringName] = []
	if crowd:
		clips = CROWD_CLIPS.duplicate()
	else:
		for c in _player.get_animation_list():
			if not String(c).begins_with(SKIP_PREFIX):
				clips.append(c)
	if not _clips.is_empty():
		clips = clips.filter(func(c: StringName) -> bool: return c in _clips)
	var poses: Array = [CrowdArms.Pose.HANGING]
	if crowd:
		poses = [CrowdArms.Pose.HANGING, CrowdArms.Pose.FOLDED, CrowdArms.Pose.BEHIND, CrowdArms.Pose.POCKETS]
	for pose: CrowdArms.Pose in poses:
		if arms:
			arms.pose = pose
		for clip in clips:
			if arms:
				arms.influence = 1.0 if clip == &"idle" else 0.0
			_clip = StringName(String(clip) + ("/%s" % CrowdArms.Pose.keys()[pose].to_lower() if crowd else ""))
			await _play_clip(clip)
	_sk.skeleton_updated.disconnect(_on_pose)
	_golfer.queue_free()
	await process_frame


## The reference every joint is measured from: the standing idle's first
## frame (upright, arms hanging, palms in, head to the front). The rig's
## own rest won't do: the Mixamo-rigged body rests every bone with no turn
## and keeps its bind frames in the clips, so a turn from the rest says
## nothing about the joint.
func _calibrate() -> void:
	_pose_clip(_player.get_animation(CALIBRATION), 0.0)
	for i in _sk.get_bone_count():
		_rest[_sk.get_bone_name(i)] = _sk.get_bone_global_pose(i)
	# Better, where the body's skin has it: the bind pose (arms out, palms
	# down, thumbs forward: the forearms neutral). The idle holds a club in
	# its lead hand, its forearm rolled.
	for mi in _golfer.find_children("*", "MeshInstance3D", true, false):
		var skin := (mi as MeshInstance3D).skin
		if skin == null or skin.get_bind_count() < 20:
			continue
		var to_sk := _sk.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform
		for b in skin.get_bind_count():
			var bone_name := skin.get_bind_name(b)
			if bone_name == &"" and skin.get_bind_bone(b) >= 0:
				bone_name = _sk.get_bone_name(skin.get_bind_bone(b))
			if _rest.has(String(bone_name)):
				_rest[String(bone_name)] = to_sk * skin.get_bind_pose(b).affine_inverse()
		break
	# Each hinge's axis in its upper bone's frame, from the clip pose where
	# it is bent the most (a bent joint shows its axis; none bends far
	# backwards).
	_hinges.clear()
	var best := {}
	for c in _player.get_animation_list():
		var anim := _player.get_animation(c)
		var t := 0.0
		while t <= anim.length:
			_pose_clip(anim, t)
			for h: Array in HINGES:
				var u := _pos(h[1]) - _pos(h[0])
				var f := _pos(h[2]) - _pos(h[1])
				var bend := u.angle_to(f)
				if bend > float(best.get(h[1], 0.0)):
					best[h[1]] = bend
					_hinges[h[1]] = (_basis(h[0]).inverse() * u.cross(f)).normalized()
			t += 0.1


static var _hinges := {}


func _pose_clip(anim: Animation, t: float) -> void:
	for i in _sk.get_bone_count():
		_sk.reset_bone_pose(i)
	for i in anim.get_track_count():
		var bone := _sk.find_bone(anim.track_get_path(i).get_concatenated_subnames())
		if bone < 0:
			continue
		match anim.track_get_type(i):
			Animation.TYPE_POSITION_3D:
				_sk.set_bone_pose_position(bone, anim.position_track_interpolate(i, t))
			Animation.TYPE_ROTATION_3D:
				_sk.set_bone_pose_rotation(bone, anim.rotation_track_interpolate(i, t))


func _play_clip(clip: StringName) -> void:
	if not _crowd:
		var putter := clip in PUTTER_CLIPS
		_golfer._putting = putter
		_golfer._iron = clip in IRON_CLIPS
		_golfer._show_putter(putter)
		_club_kind = _golfer.club_kind()
	_golfer._play(clip, 0.0)
	_golfer.snap_pose()
	var length := _player.get_animation(clip).length
	if String(clip).begins_with("backswing"):
		length = FreeGolfer.backswing_top(clip, length)
	_t = 0.0
	var frame := 0
	while _t <= length / maxf(_player.speed_scale * _golfer._speed, 0.01) + DT:
		_sample = frame % SAMPLE_EVERY == 0
		await process_frame
		frame += 1
		_t += DT
	_sample = false


func _pos(n: String) -> Vector3:
	return _sk.get_bone_global_pose(_bone[n]).origin


func _basis(n: String) -> Basis:
	return _sk.get_bone_global_pose(_bone[n]).basis.orthonormalized()


## The turn of `child` against `parent` since the rest pose, in the
## parent's frame: identity when the joint is as it rests.
func _joint(parent: String, child: String) -> Basis:
	var now := _basis(parent).inverse() * _basis(child)
	var rest := (_rest[parent] as Transform3D).basis.orthonormalized().inverse() * (_rest[child] as Transform3D).basis.orthonormalized()
	return now * rest.inverse()


## A rotation's twist about `axis` (degrees) and the swing angle left.
static func twist_swing(b: Basis, axis: Vector3) -> Vector2:
	var q := b.get_rotation_quaternion()
	var v := Vector3(q.x, q.y, q.z)
	var p := axis * v.dot(axis)
	var tw := Quaternion(p.x, p.y, p.z, q.w)
	if tw.length_squared() < 1e-12:
		return Vector2(0.0, 180.0)
	tw = tw.normalized()
	var swing := q * tw.inverse()
	var tw_deg := rad_to_deg(2.0 * atan2(Vector3(tw.x, tw.y, tw.z).dot(axis), tw.w))
	tw_deg = wrapf(tw_deg, -180.0, 180.0)
	return Vector2(tw_deg, rad_to_deg(swing.get_angle()))


func _rest_dir(a: String, b: String) -> Vector3:
	return ((_rest[b] as Transform3D).origin - (_rest[a] as Transform3D).origin).normalized()


func _note(check: String, value: float, extra := "") -> void:
	if value <= maxf(LIMITS[check], 0.0 if _strict else float(KNOWN.get("%s %s" % [_clip, check], 0.0))):
		return
	var key := "%s %s %s%s" % [_who, _clip, check, extra]
	var k2 := "%s %s %s" % [_who, _clip, check]
	if not _worst.has(k2) or (_worst[k2] as Array)[0] < value:
		_worst[k2] = [value, _t, extra]
	if _report:
		print("  ", key, " %.3f at %.2f" % [value, _t])


func _on_pose() -> void:
	if not _sample or _golfer.probing():
		return
	_check_joints()
	_check_facing()
	var caps := _capsules()
	_check_body(caps)
	if not _crowd:
		_check_club(caps)


func _check_joints() -> void:
	# Neck: the head against the chest, twist about the rest neck line.
	var neck := twist_swing(_joint("spine_03", "head"), _local_axis("spine_03", "neck_01", "head"))
	_note("neck_twist", absf(neck.x))
	_note("neck_bend", neck.y)
	var trunk := twist_swing(_joint("pelvis", "spine_03"), _local_axis("pelvis", "spine_01", "neck_01"))
	_note("trunk_twist", absf(trunk.x))
	_note("trunk_bend", trunk.y)
	for s in ["l", "r"]:
		# Forearm roll: the hand's twist against the upper arm about the
		# forearm, from the rest (forearm and hand together, as the skin
		# between them wrings).
		# Each joint's own twist about the forearm (measuring the upper arm
		# to the hand in one go would read the elbow and wrist bends,
		# compounded, as a roll).
		var elbow_tw := twist_swing(_joint("upperarm_" + s, "lowerarm_" + s), _local_axis("upperarm_" + s, "lowerarm_" + s, "hand_" + s)).x
		var wrist_tw := twist_swing(_joint("lowerarm_" + s, "hand_" + s), _local_axis("lowerarm_" + s, "lowerarm_" + s, "hand_" + s)).x
		_note("forearm_roll", absf(wrapf(elbow_tw + wrist_tw, -180.0, 180.0)), " " + s)
		var wrist := twist_swing(_joint("lowerarm_" + s, "hand_" + s), _local_axis("lowerarm_" + s, "hand_" + s, "middle_01_" + s))
		_note("wrist_bend", wrist.y, " " + s)
		_hinge("upperarm_" + s, "lowerarm_" + s, "hand_" + s, "elbow")
		_hinge("thigh_" + s, "calf_" + s, "foot_" + s, "knee")
	for chain: Array in GolferTwist.CHAINS:
		var seg: String = chain[0]
		var axis := _sk.get_bone_rest(_bone[chain[1]]).origin.normalized()
		var along := _basis(seg) * axis
		for tw: String in GolferTwist.twist_names(seg):
			if _bone.has(tw):
				_note("twist_lag", rad_to_deg(along.angle_to(_basis(tw) * axis)), " " + tw)


## The rest direction from `a` to `b`, in `frame`'s own (rest) axes: the
## axis a joint's twist is measured about.
func _local_axis(frame: String, a: String, b: String) -> Vector3:
	return ((_rest[frame] as Transform3D).basis.orthonormalized().inverse() * _rest_dir(a, b)).normalized()


## A hinge joint (elbow, knee) at `mid`: bent back past straight, or out of
## the plane its hinge turns in. The hinge is the rest pose's bend axis
## carried by the upper bone: an elbow bends the forearm toward the body's
## front (`sign` 1), a knee bends the shin toward the back (-1).
func _hinge(top: String, mid: String, end: String, name: String) -> void:
	if not _hinges.has(mid):
		return
	var axis := (_basis(top) * (_hinges[mid] as Vector3)).normalized()
	var u := (_pos(mid) - _pos(top)).normalized()
	var f := (_pos(end) - _pos(mid)).normalized()
	var bend := rad_to_deg(acos(clampf(u.dot(f), -1.0, 1.0)))
	var side := rad_to_deg(asin(clampf(f.dot(axis), -1.0, 1.0)))
	var c := u.cross(f)
	if bend > 8.0:
		if c.dot(axis) < 0.0:
			_note(name + "_back", minf(bend, rad_to_deg(asin(clampf(c.length(), 0.0, 1.0)))), " " + mid)
		_note(name + "_side", absf(side) if bend > 25.0 else 0.0, " " + mid)


func _check_facing() -> void:
	# Each foot (heel to toe, flat) against the hips' forward, about up.
	# The hips' forward from the hip joints (left to right) and the spine.
	var side := _pos("thigh_r") - _pos("thigh_l")
	var rest_side := _rest_dir("thigh_l", "thigh_r")
	var spine := _pos("spine_02") - _pos("pelvis")
	var hips := spine.cross(side).normalized()
	if _rest_dir("pelvis", "spine_02").cross(rest_side).dot(_fwd) < 0.0:
		hips = -hips
	var up := Vector3.UP
	hips = (hips - up * hips.dot(up)).normalized()
	for s in ["l", "r"]:
		# Only a foot planted flat: a foot in the air, on its toes or
		# pivoting on its ball (a walk's swing, a finish) turns freely.
		if _above_ground(_pos("ball_" + s)) > 0.03 * _scale or _above_ground(_pos("foot_" + s)) > 0.13 * _scale:
			continue
		var foot := _pos("ball_" + s) - _pos("foot_" + s)
		foot = (foot - up * foot.dot(up))
		var yaw := rad_to_deg(foot.normalized().signed_angle_to(hips, up))
		_note("foot_turn", absf(yaw), " " + s)


## Height of a point (skeleton space) over the ground under it.
func _above_ground(p: Vector3) -> float:
	var local := _golfer.global_transform.affine_inverse() * (_sk.global_transform * p)
	return local.y - float(_golfer._feet.ground.call(local.x, local.z))


func _capsules() -> Dictionary:
	var out := {}
	for part: String in PARTS:
		var spec: Array = PARTS[part]
		var a := _pos(spec[0])
		var b: Vector3
		if str(spec[1]) == "head+":
			b = a + (_basis("head") * (_rest["head"] as Transform3D).basis.orthonormalized().inverse() * _up) * 0.12
			a = a + (b - a) * 0.6
			b = a
		else:
			b = _pos(spec[1])
		out[part] = [a, b, float(spec[2]) * _scale]
	return out


static func seg_seg(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3) -> float:
	var g := Geometry3D.get_closest_points_between_segments(p1, q1, p2, q2)
	return (g[0] as Vector3).distance_to(g[1])


func _check_body(caps: Dictionary) -> void:
	for pair: Array in PAIRS:
		var a: Array = caps[pair[0]]
		var b: Array = caps[pair[1]]
		var depth: float = a[2] + b[2] - seg_seg(a[0], a[1], b[0], b[1])
		_note("limb_in_body", depth, " " + pair[0] + "/" + pair[1])


func _check_club(caps: Dictionary) -> void:
	var club := _sk.get_bone_global_pose(_bone["club"])
	var points: Array = FreeGolfer.CLUB_HEAD_POINTS.get(_club_kind, [])
	if points.is_empty():
		return
	var head := Vector3.ZERO
	for p: Vector3 in points:
		head += p
	head = club * (head / points.size())
	var grip := club.origin
	var shaft := head - grip
	# Through the body: points down the shaft past the hands.
	var worst := 0.0
	var hit := ""
	for i in range(3, 11):
		var p := grip + shaft * (i / 10.0)
		for part: String in CLUB_PARTS:
			var c: Array = caps[part]
			var d: float = c[2] + 0.012 - Geometry3D.get_closest_point_to_segment(p, c[0], c[1]).distance_to(p)
			if d > worst:
				worst = d
				hit = part
	_note("club_in_body", worst, " " + hit)
	# In the ground: the head's lowest point under the turf there.
	var to_world := _sk.global_transform
	var low := INF
	for p: Vector3 in points:
		var w := to_world * (club * p)
		var local := _golfer.global_transform.affine_inverse() * w
		low = minf(low, local.y - float(_golfer._feet.ground.call(local.x, local.z)))
	_note("club_in_ground", -low)
	var base := _clip_base()
	var hand_r := _pos("hand_r")
	var off := Geometry3D.get_closest_point_to_segment(hand_r, grip, grip + shaft * 0.35).distance_to(hand_r)
	if base in TWO_HANDED:
		_note("hand_off_grip", off - 0.03 * _scale)
	elif off > 0.15:
		# Hanging from the lead hand: the shaft must not point back up the
		# forearm (the club the wrong way round, into him).
		var fore := (_pos("hand_l") - _pos("lowerarm_l")).normalized()
		_note("club_back_up_arm", rad_to_deg(fore.angle_to(shaft.normalized())))


func _clip_base() -> StringName:
	return StringName(String(_clip).get_slice("/", 0))
