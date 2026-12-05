class_name CrowdArms
extends SkeletonModifier3D
## What a spectator does with their arms while they watch, on top of the
## standing idle (whose arms hang a little forward, as a golfer's do
## between shots with a club in hand). Real galleries stand with their
## arms folded, hands behind the back or in the pockets, or just hanging,
## so each spectator gets one of those. Works from the bones' own
## positions, like the caddie's arms, so it doesn't depend on how the
## rig's bones are oriented. Fades out for a reaction (clapping, a groan),
## which has its own arms.

enum Pose { HANGING, FOLDED, BEHIND, POCKETS }

## Directions in the skeleton's space (the body faces -z, +y up) for the
## upper arm (shoulder to elbow) and the forearm (elbow to wrist), with x
## pointing out from that side of the body. FOLDED lifts the left forearm
## a little above the right, so the arms lie one over the other.
const ARMS := {
	Pose.HANGING: [Vector3(0.17, -1.0, 0.02), Vector3(0.03, -1.0, -0.15)],
	Pose.FOLDED: [Vector3(-0.07, -1.0, -0.55), Vector3(-1.0, 0.18, -0.1)],
	Pose.BEHIND: [Vector3(0.15, -1.0, 0.4), Vector3(-0.75, -0.45, 0.25)],
	Pose.POCKETS: [Vector3(0.3, -1.0, 0.1), Vector3(-0.12, -0.9, -0.28)],
}
const FOLD_LIFT := 0.07  ## left forearm over the right
const FADE := 0.3  ## seconds

var pose := Pose.HANGING
var _bones := {}
var _fade: Tween


func _init(p_pose: Pose = Pose.HANGING) -> void:
	pose = p_pose


## Runs before the modifiers that read the finished arm: GolferTwist (its
## forearm twist bones copy the forearm's turn and carry most of the
## forearm's skin) and the cloth after it. Added last, the arms were folded
## after those had copied the clip's hanging forearm, so the skin near the
## elbow still hung down while the wrist end folded across the chest, and
## the forearm was drawn as a thin stretched stick.
func _enter_tree() -> void:
	var sk := get_parent()
	if sk == null:
		return
	var twist := sk.get_node_or_null(^"GolferTwist")
	if twist and twist.get_index() < get_index():
		sk.move_child.call_deferred(self, twist.get_index())


## Eases the arms in (`on`) or out over FADE seconds.
func set_on(on: bool) -> void:
	if _fade:
		_fade.kill()
	if not is_inside_tree():
		influence = 1.0 if on else 0.0
		active = on
		return
	if on:
		active = true
	_fade = create_tween()
	_fade.tween_property(self, "influence", 1.0 if on else 0.0, FADE)
	if not on:
		# Off, not at no influence: at 0 the skeleton still took the arms'
		# pose, so a reacting spectator's clip (clapping, a groan) had its
		# arms wrung into the folded pose, elbows bent backwards.
		_fade.tween_callback(func() -> void: active = false)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or influence <= 0.0:
		return
	if _bones.is_empty():
		for b: String in ["upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r"]:
			_bones[b] = sk.find_bone(b)
	for side: String in ["l", "r"]:
		var upper: int = _bones["upperarm_" + side]
		var lower: int = _bones["lowerarm_" + side]
		var hand: int = _bones["hand_" + side]
		if upper < 0 or lower < 0 or hand < 0:
			return
		var out := signf(sk.get_bone_global_pose(upper).origin.x)
		if out == 0.0:
			out = 1.0 if side == "r" else -1.0
		var dirs: Array = ARMS[pose]
		var up_dir: Vector3 = dirs[0]
		var fore: Vector3 = dirs[1]
		if pose == Pose.FOLDED and out < 0.0:
			fore.y += FOLD_LIFT
		bend(sk, upper, lower, hand, Vector3(up_dir.x * out, up_dir.y, up_dir.z), Vector3(fore.x * out, fore.y, fore.z), _hinge(sk, side, upper, lower, hand))


## The elbow's hinge in the upper arm's frame, read once from the clip's
## own (slightly bent) arm: the axis the forearm folds about.
func _hinge(sk: Skeleton3D, side: String, upper: int, lower: int, hand: int) -> Vector3:
	var key := "hinge_" + side
	if _bones.has(key):
		return _bones[key]
	var u := sk.get_bone_global_pose(lower).origin - sk.get_bone_global_pose(upper).origin
	var f := sk.get_bone_global_pose(hand).origin - sk.get_bone_global_pose(lower).origin
	var axis := u.cross(f)
	if axis.length_squared() < 1e-10:
		return Vector3.ZERO  # straight: try again next frame
	var local := (sk.get_bone_global_pose(upper).basis.orthonormalized().inverse() * axis).normalized()
	_bones[key] = local
	return local


## Sets an arm along `up_dir` (shoulder to elbow) and `fore` (elbow to
## wrist) the way an arm moves: the upper arm is rolled about its length
## so the elbow's hinge (`hinge`, in the upper arm's frame) lies square to
## the fold, and the forearm then turns only about that hinge. Pointing
## each bone the shortest way instead left the roll to chance: elbows bent
## sideways or backwards and forearms wrung (folded arms most of all).
static func bend(sk: Skeleton3D, upper: int, lower: int, hand: int, up_dir: Vector3, fore: Vector3, hinge: Vector3) -> void:
	point(sk, upper, lower, up_dir)
	var u := up_dir.normalized()
	var f := fore.normalized()
	var want := u.cross(f)
	if hinge != Vector3.ZERO and want.length_squared() > 1e-6:
		var g := sk.get_bone_global_pose(upper)
		var now := g.basis.orthonormalized() * hinge
		now = (now - u * now.dot(u)).normalized()
		want = want.normalized()
		var roll := now.signed_angle_to(want, u)
		var parent := sk.get_bone_parent(upper)
		var parent_basis := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
		var local := parent_basis.inverse() * (Basis(u, roll) * g.basis)
		sk.set_bone_pose_rotation(upper, local.get_rotation_quaternion().normalized())
	point(sk, lower, hand, f)


## Turns `bone` so that its child `child` lies along `want` from it.
static func point(sk: Skeleton3D, bone: int, child: int, want: Vector3) -> void:
	var g := sk.get_bone_global_pose(bone)
	var along := sk.get_bone_global_pose(child).origin - g.origin
	if along.length_squared() < 1e-8:
		return
	var turn := Basis(Quaternion(along.normalized(), want.normalized()))
	var parent := sk.get_bone_parent(bone)
	var parent_basis := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var local := parent_basis.inverse() * (turn * g.basis)
	sk.set_bone_pose_rotation(bone, local.get_rotation_quaternion().normalized())
