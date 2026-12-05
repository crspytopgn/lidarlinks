class_name GolferWrists
extends SkeletonModifier3D
## Keeps each forearm's roll (the radius turning round the ulna: the
## elbow's twist plus the wrist's, about the forearm) inside what a forearm
## does, about 90 degrees either way from the neutral, thumb-forward hand.
## Past that a real arm turns at the shoulder instead, and so does this:
## the excess goes to the upper arm, swivelled about the shoulder-to-wrist
## line so the wrist stays where it is, and the hand is held as it was, so
## the club in it doesn't move. Without it some mocap (the reactions after
## a shot) wrung the forearm into a visible twist fold.
##
## Measured from the skin's bind pose (arms out, palms down, thumbs
## forward), which works on any rig: the Mixamo-rigged body rests every
## bone with no turn, so its rest says nothing about a joint.

const MAX_ROLL := 95.0  ## degrees either way from neutral
const MAX_SWIVEL := 75.0  ## degrees the shoulder may take
## Degrees a wrist may bend (back, forward or sideways, from straight in
## line with the forearm) when its hand holds the club alone or nothing:
## past it the hand is turned back about the wrist and the club in it goes
## with it; with both hands on the club the trail hand follows its grip.
const MAX_BEND := 80.0
const TWO_HANDS := 0.16  ## metres between the wrists: both on the club
const SIDES := ["l", "r"]

var _bones := {}  ## name -> index
var _bind := {}  ## name -> bind Basis (skeleton space)
var _axis := {}  ## side -> [forearm axis in upper arm's bind frame, in forearm's]


## Forget the bind frames (the look, and so the skin, changed).
func reset() -> void:
	_bind.clear()


func _read_binds(sk: Skeleton3D) -> bool:
	for mi in sk.get_children():
		var m := mi as MeshInstance3D
		if m == null or m.skin == null or m.skin.get_bind_count() < 20:
			continue
		var binds := {}
		for b in m.skin.get_bind_count():
			var bone_name := String(m.skin.get_bind_name(b))
			if bone_name == "" and m.skin.get_bind_bone(b) >= 0:
				bone_name = sk.get_bone_name(m.skin.get_bind_bone(b))
			binds[bone_name] = m.skin.get_bind_pose(b).affine_inverse()
		for s: String in SIDES:
			for n in ["upperarm_", "lowerarm_", "hand_"]:
				if not binds.has(n + s) or sk.find_bone(n + s) < 0:
					return false
		_bones.clear()
		for s: String in SIDES:
			for n in ["upperarm_", "lowerarm_", "hand_"]:
				_bones[n + s] = sk.find_bone(n + s)
				_bind[n + s] = (binds[n + s] as Transform3D).basis.orthonormalized()
			var along := ((binds["hand_" + s] as Transform3D).origin - (binds["lowerarm_" + s] as Transform3D).origin).normalized()
			_axis[s] = [(_bind["upperarm_" + s] as Basis).inverse() * along, (_bind["lowerarm_" + s] as Basis).inverse() * along]
		return true
	return false


## A rotation's twist about `axis` (in its own frame), degrees.
static func twist_deg(b: Basis, axis: Vector3) -> float:
	var q := b.get_rotation_quaternion()
	var d := Vector3(q.x, q.y, q.z).dot(axis)
	return wrapf(rad_to_deg(2.0 * atan2(d, q.w)), -180.0, 180.0)


## The joint's turn from the bind pose, in the parent's frame.
func _joint(parent: Basis, child: Basis, p_name: String, c_name: String) -> Basis:
	var bind := (_bind[p_name] as Basis).inverse() * (_bind[c_name] as Basis)
	return (parent.inverse() * child) * bind.inverse()


## The forearm's roll (degrees) with the upper arm, forearm and hand
## turned to these global bases.
func roll(s: String, upper: Basis, lower: Basis, hand: Basis) -> float:
	var ax: Array = _axis[s]
	var elbow := twist_deg(_joint(upper, lower, "upperarm_" + s, "lowerarm_" + s), ax[0])
	var wrist := twist_deg(_joint(lower, hand, "lowerarm_" + s, "hand_" + s), ax[1])
	return wrapf(elbow + wrist, -180.0, 180.0)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or influence <= 0.0:
		return
	if _bind.is_empty() and not _read_binds(sk):
		return
	var apart := sk.get_bone_global_pose(_bones["hand_l"]).origin.distance_to(sk.get_bone_global_pose(_bones["hand_r"]).origin)
	for s: String in SIDES:
		_fix_roll(sk, s)
	if apart > TWO_HANDS:
		_fix_bend(sk, "l")
		_fix_bend(sk, "r")
	else:
		# Both hands on the club: the lead hand (which carries it) turned
		# back, and the trail arm reaching after it to keep its grip.
		var left := sk.get_bone_global_pose(_bones["hand_l"])
		var hold := left.affine_inverse() * sk.get_bone_global_pose(_bones["hand_r"])
		if _fix_bend(sk, "l"):
			var target := sk.get_bone_global_pose(_bones["hand_l"]) * hold
			GolferFeet._reach(sk, _bones["upperarm_r"], _bones["lowerarm_r"], _bones["hand_r"], target.origin)
			GolferLook.set_bone_basis(sk, _bones["hand_r"], target.basis)


## A wrist bent past MAX_BEND turned back to it, about the wrist (the
## forearm's roll left as it is).
func _fix_bend(sk: Skeleton3D, s: String) -> bool:
	var il: int = _bones["lowerarm_" + s]
	var ih: int = _bones["hand_" + s]
	var bl := sk.get_bone_global_pose(il).basis.orthonormalized()
	var bh := sk.get_bone_global_pose(ih).basis.orthonormalized()
	var j := _joint(bl, bh, "lowerarm_" + s, "hand_" + s).get_rotation_quaternion()
	var ax: Vector3 = (_axis[s] as Array)[1]
	var p := ax * Vector3(j.x, j.y, j.z).dot(ax)
	var tw := Quaternion(p.x, p.y, p.z, j.w)
	if tw.length_squared() < 1e-12:
		return false
	tw = tw.normalized()
	var swing := j * tw.inverse()
	var bend := rad_to_deg(swing.get_angle())
	if bend <= MAX_BEND:
		return false
	var eased := Quaternion.IDENTITY.slerp(swing, MAX_BEND / bend)
	var bind := (_bind["lowerarm_" + s] as Basis).inverse() * (_bind["hand_" + s] as Basis)
	var local := Basis(eased * tw) * bind
	sk.set_bone_pose_rotation(ih, local.get_rotation_quaternion().normalized())
	return true


## A forearm rolled past MAX_ROLL: the shoulder takes the excess.
func _fix_roll(sk: Skeleton3D, s: String) -> void:
	var iu: int = _bones["upperarm_" + s]
	var il: int = _bones["lowerarm_" + s]
	var ih: int = _bones["hand_" + s]
	var gu := sk.get_bone_global_pose(iu)
	var gl := sk.get_bone_global_pose(il)
	var gh := sk.get_bone_global_pose(ih)
	var bu := gu.basis.orthonormalized()
	var bl := gl.basis.orthonormalized()
	var bh := gh.basis.orthonormalized()
	var r := roll(s, bu, bl, bh)
	if absf(r) <= MAX_ROLL:
		return
	var axis := gh.origin - gu.origin
	if axis.length_squared() < 1e-6:
		return
	axis = axis.normalized()
	# Find the swivel that brings the roll back to the limit: the roll
	# after a swivel `phi` is near linear in it (secant steps).
	var want := signf(r) * MAX_ROLL
	var f := func(phi: float) -> float:
		var q := Basis(axis, deg_to_rad(phi))
		return wrapf(roll(s, q * bu, q * bl, bh) - want, -180.0, 180.0)
	var a := 0.0
	var fa: float = r - want
	var b := -signf(fa) * 20.0
	var fb: float = f.call(b)
	if absf(fb) > absf(fa):
		b = -b
		fb = f.call(b)
	for _i in 6:
		if absf(fb - fa) < 1e-4:
			break
		var c := clampf(b - fb * (b - a) / (fb - fa), -MAX_SWIVEL, MAX_SWIVEL)
		a = b
		fa = fb
		b = c
		fb = f.call(b)
		if absf(fb) < 0.5:
			break
	if absf(fb) >= absf(r - want):
		return  # no swivel helps (shouldn't happen): leave the arm
	var turn := Basis(axis, deg_to_rad(b))
	var parent := sk.get_bone_parent(iu)
	var pb := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(iu, (pb.inverse() * (turn * bu)).get_rotation_quaternion().normalized())
	# The hand held as it was (and with it the club and fingers).
	var new_lower := sk.get_bone_global_pose(il).basis.orthonormalized()
	sk.set_bone_pose_rotation(ih, (new_lower.inverse() * bh).get_rotation_quaternion().normalized())
