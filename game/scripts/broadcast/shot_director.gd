class_name ShotDirector
extends RefCounted
## Broadcast-style camera work for one shot: plans a few cuts the way a TV
## director covers golf (behind the player as the ball leaves, a chase or
## side-on camera through the flight, then a landing or pin camera looking
## back up the hole as it comes down), and gives the camera's place for any
## moment of the shot. `variant` picks between the alternatives, so replays
## and consecutive shots don't look the same. Used by RoundCamera in the
## Broadcast presentation; Classic keeps the Links 2003 framing.
##
## With `follow_ball` (Settings > Shot camera > Follow the ball) a full shot
## gets one tracking camera instead of the cuts. It holds where the player
## stood and watches the ball climb (zooming like a standing TV camera);
## just after the top of the flight it swoops after the ball on a
## critically damped spring, to a place behind it and a few metres out to
## the side the shot curves to, so the tracer runs across the picture
## rather than straight away from the lens. On the way down the view turns
## towards the flag as far as it can with the ball still well in the
## picture, so the flag is in view as the ball lands. It then drops low
## behind the ball and rides over the bounces and roll, where the small
## bumps of the ground show, as in modern home sims.

enum Cam { BEHIND, CHASE, SIDE, LANDING, PIN, PUTT, FOLLOW }

const CAM_NAMES := ["", "Chase cam", "Side cam", "Landing cam", "Pin cam", "", "Ball cam"]
## The follow camera: how far behind the ball and above it it aims to be in
## the air and once the ball is on the ground, how stiff its spring is
## (radians per second: lower trails further and moves more lazily), the
## share of the ball's height it climbs to, and how fast it turns to a new
## heading (per second) as the ball curves or kicks.
const FOLLOW_BACK_AIR := 12.0
const FOLLOW_UP_AIR := 3.0
const FOLLOW_CLIMB := 0.6
const FOLLOW_BACK_ROLL := 7.0
const FOLLOW_UP_ROLL := 1.6
const FOLLOW_STIFF_AIR := 2.2
const FOLLOW_STIFF_ROLL := 2.8
const FOLLOW_TURN := 1.2
## The follow camera holds still until FOLLOW_HOLD_S after the top of the
## flight, or until the ball has come FOLLOW_HOLD_DROP of the way down to
## its landing, or is FOLLOW_HOLD_FAR_M away, whichever comes first.
const FOLLOW_HOLD_S := 0.4
const FOLLOW_HOLD_DROP := 0.2
const FOLLOW_HOLD_FAR_M := 170.0
## Then its spring stiffens from FOLLOW_SWOOP_SOFT of its full stiffness to
## all of it over FOLLOW_SWOOP_S, and never pulls harder than
## FOLLOW_MAX_ACCEL (m/s2): the swoop gathers pace over a second or two
## rather than leaping 100 m in one go.
const FOLLOW_SWOOP_S := 1.2
const FOLLOW_SWOOP_SOFT := 0.5
const FOLLOW_MAX_ACCEL := 200.0
## While it is more than FOLLOW_CATCH_FROM_M from its place it stiffens, up
## to FOLLOW_CATCH_UP times at FOLLOW_CATCH_FULL_M and beyond.
const FOLLOW_CATCH_UP := 2.4
const FOLLOW_CATCH_FROM_M := 15.0
const FOLLOW_CATCH_FULL_M := 70.0
## How far out to the side (m) it rides, towards the way the shot curves
## (picked once a shot, so a nearly straight one doesn't swing it from
## side to side), and the share of that it keeps over the roll.
const FOLLOW_SIDE := 4.0
const FOLLOW_SIDE_ROLL := 0.6
## On the way down the view turns towards the flag by at most this share
## of half the field of view, so the ball stays well in the picture; a flag
## more than FOLLOW_PIN_FAR_DEG off the ball's line is left alone.
const FOLLOW_PIN_TURN := 0.6
const FOLLOW_PIN_FAR_DEG := 95.0
## Seconds the follow camera takes to settle from its flight framing to its
## low roll framing after the first landing.
const FOLLOW_SETTLE_S := 1.2
## The follow camera's spring is stepped at most this many seconds at a time.
const FOLLOW_STEP_S := 0.05
## Shorter shots than this stay on the behind and pin cameras.
const FULL_SHOT_CARRY := 60.0
## Landings this close to the pin cut to the camera behind the green.
const PIN_CAM_RANGE := 45.0
const CHASE_BACK := 16.0
const CHASE_UP := 4.0
const LANDING_BEYOND := 32.0
const LANDING_SIDE := 10.0
const LANDING_UP := 6.0
const LANDING_PAST_REST := 20.0  ## the landing camera stands at least this far past where the ball stops
const PIN_BEYOND := 13.0
const PIN_UP := 2.6
## The putting camera keeps this far (sideways) from the golfer, who stands
## beside the line: easing after the ball it used to pass through their hips,
## and it stopped right behind them as they walked to the hole. 1.3 m from
## their feet still let their arms and hands, reaching out to the line, sweep
## across the lens as it eased after the ball.
const PUTT_GOLFER_CLEAR := 2.0
const KEEP_ABOVE_GROUND := 1.2
## How far (m) a putt runs before the putting camera starts to trail it,
## and where the ball sits in the frame (share of the way down from the
## middle to the bottom edge).
const PUTT_HOLD_M := 3.5
const PUTT_BALL_LOW := 0.55
## A fixed camera keeps this far from any tree trunk, canopy or building,
## so it never stands inside a tree with the screen full of leaves.
const CLEAR_M := 5.0
const PROBE_M := 40.0
const SIGHT_ROOM_M := 3.0
const CRANE_UP := 15.0

## Cut times (seconds into the shot) and the camera each one switches to.
var cut_times := PackedFloat32Array()
var cut_cams := PackedInt32Array()
## Fixed camera places, by Cam (unused for the tracking cameras).
var fixed := {}

var _shot: ShotResult
var _pin := Vector3.ZERO
var _dir := Vector3.FORWARD
var _right := Vector3.RIGHT
var _terrain: CourseTerrain
## Things only the cameras keep out of (the gallery's grandstands).
var _blockers: ObstacleField
var _cut := -1
## Follow camera state: velocity, heading, the ball's last place, the first
## landing time and 0 (air) to 1 (rolling).
var _vel := Vector3.ZERO
var _fdir := Vector3.FORWARD
var _last_ball := Vector3.INF
var _t_land := INF
var _roll := 0.0
## When the follow camera stops holding and swoops (seconds into the
## shot), the side it rides on (+1 right of the heading, -1 left), its
## eased sideways offset, and the top of the flight and the landing's
## height, for how far down the ball has come.
var _t_swoop := 0.0
var _side_sign := 1.0
var _side := 0.0
var _t_top := 0.0
var _top_y := 0.0
var _land_y := 0.0
## The golfer the putting camera keeps clear of (null: none).
var golfer: Node3D
## Half the camera's vertical field of view (degrees), for framing putts.
var half_fov_deg := 20.0
## The putting camera's starting place and the ball's (see _putt_place).
var _putt_from := Vector3.INF
var _putt_start := Vector3.ZERO


## Once the ball has stopped: a ball still a speck 7 m or more away in a
## field of grass told the player nothing (one-hole 2K25 pass, round 4).
## The camera stays where it is, as TV's does, and zooms in on the lie,
## about REST_FRAME_M of picture height round the ball; when it stopped
## within REST_PIN_M of the hole with the flag in front of the camera, it
## turns and widens to hold ball and flag together, REST_PIN_ROOM times
## the angle between them. (Craning round behind the ball towards the
## hole was tried: by the ropes it backed into the gallery.)
const REST_FRAME_M := 2.0
const REST_PIN_M := 35.0
const REST_PIN_ROOM := 1.5
const REST_FLAG_UP := 1.2

## Plans the cameras for `shot`. `behind` is where the camera stood at
## address; `putting` keeps a single low tracking camera.
static func plan(shot: ShotResult, pin: Vector3, terrain: CourseTerrain, behind: Vector3, putting: bool, variant: int, blockers: ObstacleField = null, follow_ball := false) -> ShotDirector:
	var d := ShotDirector.new()
	d._blockers = blockers
	d._shot = shot
	d._pin = pin
	d._terrain = terrain
	var start := shot.points[0] if shot.points.size() > 0 else shot.rest
	var land := shot.first_landing if shot.bounces > 0 else shot.rest
	var flat := Vector3(land.x - start.x, 0.0, land.z - start.z)
	if flat.length() < 0.5:
		flat = Vector3(pin.x - start.x, 0.0, pin.z - start.z)
	d._dir = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	d._right = d._dir.cross(Vector3.UP)
	var side := 1.0 if variant % 2 == 0 else -1.0
	if putting:
		d._add(0.0, Cam.PUTT)
		return d
	d.fixed[Cam.BEHIND] = behind
	d._add(0.0, Cam.BEHIND)
	var t_land := RoundCamera.time_near(shot, land) if shot.bounces > 0 else shot.time_s
	if follow_ball and shot.carry_m >= FULL_SHOT_CARRY:
		d._fdir = d._dir
		d._t_land = t_land
		d._plan_follow(shot, land, t_land)
		d.cut_times.clear()
		d.cut_cams.clear()
		d._add(0.0, Cam.FOLLOW)
		return d
	var near_pin := _flat(land, pin) < PIN_CAM_RANGE
	var last_cut := 0.0
	if shot.carry_m >= FULL_SHOT_CARRY:
		var apex_i := 0
		for i in shot.points.size():
			if shot.points[i].y > shot.points[apex_i].y:
				apex_i = i
		var t_apex := shot.times[apex_i] if shot.times.size() > 0 else t_land * 0.5
		var t_mid := clampf(t_apex * 0.45, 0.9, 2.2)
		if t_mid < t_land - 1.5:
			if (variant / 2) % 2 == 0:
				d._add(t_mid, Cam.CHASE)
			else:
				var apex := shot.points[apex_i]
				var reach := clampf(shot.carry_m * 0.5, 30.0, 120.0)
				var spots: Array[Vector3] = []
				# Nearest the flight line first: far out to the side, a parkland
				# hole's side camera stood in the woods looking at pine trunks.
				for s: float in [side, -side]:
					for k: float in [0.5, 0.7, 1.0, 0.35]:
						var p := Vector3(apex.x, 0.0, apex.z) + d._right * s * reach * k
						p.y = maxf(d._ground(p) + 6.0, start.y + (apex.y - start.y) * 0.5)
						spots.append(p)
				d.fixed[Cam.SIDE] = d._pick(spots, apex)
				d._add(t_mid, Cam.SIDE)
			last_cut = t_mid
	var t_end := t_land - (1.0 if near_pin else 1.8)
	if t_end > last_cut + 0.8:
		if near_pin:
			var back := Vector3(pin.x - start.x, 0.0, pin.z - start.z).normalized()
			var spots: Array[Vector3] = []
			for s: float in [side, -side]:
				for beyond: float in [PIN_BEYOND, PIN_BEYOND * 0.7, PIN_BEYOND * 1.5]:
					spots.append(pin + back * beyond + back.cross(Vector3.UP) * s * 3.0 + Vector3.UP * PIN_UP)
			d.fixed[Cam.PIN] = d._pick(spots, land + Vector3.UP)
			d._add(t_end, Cam.PIN)
		elif shot.carry_m >= FULL_SHOT_CARRY:
			# Beyond where the ball stops, too: a drive that runs out rolled up
			# to the camera, which ended up staring straight down at the grass.
			var far := maxf(LANDING_BEYOND, _flat(land, shot.rest) + LANDING_PAST_REST)
			var spots: Array[Vector3] = []
			for s: float in [side, -side]:
				for beyond: float in [far, far * 0.8, far * 1.3, far * 1.6]:
					spots.append(land + d._dir * beyond + d._right * s * LANDING_SIDE + Vector3.UP * LANDING_UP)
			d.fixed[Cam.LANDING] = d._pick(spots, land + Vector3.UP)
			d._add(t_end, Cam.LANDING)
	return d


## The camera at time `t`: [position, look target, true on a cut]. `from` is
## where the camera is now and `delta` the frame time, for the tracking
## cameras' easing.
func step(t: float, ball: Vector3, from: Vector3, delta: float) -> Array:
	var i := cut_index(t)
	# The first camera carries on from the aim camera rather than cutting:
	# the putting camera eases in from where the player stood, and nothing
	# jumps as the swing starts.
	var cut := i != _cut and _cut >= 0
	_cut = i
	var cam: int = cut_cams[i]
	var pos := from
	var look := ball
	match cam:
		Cam.CHASE:
			var want := _clear_above(_above(ball - _dir * CHASE_BACK + Vector3.UP * CHASE_UP))
			pos = want if cut else from.lerp(want, 1.0 - exp(-delta * 3.5))
		Cam.FOLLOW:
			pos = _follow(t, ball, from, delta)
			look = _follow_look(t, pos, ball)
		Cam.PUTT:
			pos = _putt_place(ball, from, delta)
			look = _putt_look(pos, ball)
		_:
			pos = fixed.get(cam, from)
	return [pos, look, cut]


## The follow camera's plan for `shot`: when it stops holding and swoops,
## and the side it rides on.
func _plan_follow(shot: ShotResult, land: Vector3, t_land: float) -> void:
	var n := shot.points.size()
	var start := shot.points[0] if n > 0 else shot.rest
	var top_i := 0
	for i in n:
		if shot.points[i].y > shot.points[top_i].y:
			top_i = i
	_t_top = shot.times[top_i] if shot.times.size() > top_i else t_land * 0.5
	_top_y = shot.points[top_i].y if n > 0 else land.y
	_land_y = land.y
	_t_swoop = minf(_t_top + FOLLOW_HOLD_S, t_land)
	var drop := maxf(_top_y - _land_y, 1.0) * FOLLOW_HOLD_DROP
	for i in n:
		var ti := shot.times[i] if shot.times.size() > i else 0.0
		if ti >= _t_swoop:
			break
		var p := shot.points[i]
		if (i > top_i and p.y < _top_y - drop) or _flat(p, start) > FOLLOW_HOLD_FAR_M:
			_t_swoop = ti
			break
	# The side: the way the whole flight curves, where it lands against the
	# line it set off on (right for a straight one).
	var early := shot.points[mini(n - 1, 10)] if n > 0 else land
	var off := Vector3(early.x - start.x, 0.0, early.z - start.z)
	var end := Vector3(land.x - start.x, 0.0, land.z - start.z)
	var curve := 0.0
	if off.length() > 0.01 and end.length() > 0.01:
		curve = end.normalized().dot(off.normalized().cross(Vector3.UP))
	_side_sign = -1.0 if curve < -0.01 else 1.0


## Where the follow camera at `pos` looks at time `t`: at the ball, and on
## the way down turned towards the flag as far as FOLLOW_PIN_TURN allows.
func _follow_look(t: float, pos: Vector3, ball: Vector3) -> Vector3:
	var to_ball := ball - pos
	var dist := to_ball.length()
	if dist < 0.5 or t <= _t_top:
		return ball
	var down := 1.0 if t >= _t_land else clampf((_top_y - ball.y) / maxf(_top_y - _land_y, 1.0), 0.0, 1.0)
	var a := to_ball / dist
	var b := (_pin + Vector3.UP * REST_FLAG_UP - pos).normalized()
	var apart := a.angle_to(b)
	if apart < 1e-4:
		return ball
	var far := 1.0 - smoothstep(deg_to_rad(FOLLOW_PIN_FAR_DEG - 25.0), deg_to_rad(FOLLOW_PIN_FAR_DEG), apart)
	var turn := minf(apart, deg_to_rad(half_fov_deg) * FOLLOW_PIN_TURN) * smoothstep(0.0, 1.0, down) * far
	return pos + a.slerp(b, turn / apart) * dist


## The follow camera's next place, from `from`, `delta` seconds on.
func _follow(t: float, ball: Vector3, from: Vector3, delta: float) -> Vector3:
	# In steps of at most FOLLOW_STEP_S: one long frame (a slow device, a
	# hitch) used to be cut to 0.05 s, so below 20 fps the camera fell
	# behind the ball it follows and the roll ended with the ball out of
	# the picture (one-hole 2K25 pass).
	var pos := from
	var left := delta
	while left > 1e-5:
		var dt := minf(left, FOLLOW_STEP_S)
		pos = _follow_step(t, ball, pos, dt)
		left -= dt
	return pos


## One step of the follow camera (see _follow).
func _follow_step(t: float, ball: Vector3, from: Vector3, dt: float) -> Vector3:
	if dt <= 0.0:
		return from
	# Turn towards where the ball is heading, slowly, so a fade or a kick
	# off a slope swings the view round rather than snapping it.
	if _last_ball != Vector3.INF:
		var step := Vector3(ball.x - _last_ball.x, 0.0, ball.z - _last_ball.z)
		if step.length() > 0.02 * dt * 60.0:
			_fdir = _fdir.lerp(step.normalized(), 1.0 - exp(-dt * FOLLOW_TURN)).normalized()
	_last_ball = ball
	if t < _t_swoop:
		# Holding where the player stood, watching the ball climb.
		_vel = Vector3.ZERO
		return from
	if t >= _t_land:
		_roll = move_toward(_roll, 1.0, dt / FOLLOW_SETTLE_S)
	var w := smoothstep(0.0, 1.0, _roll)
	var side_want := _side_sign * FOLLOW_SIDE * lerpf(1.0, FOLLOW_SIDE_ROLL, w)
	_side += (side_want - _side) * (1.0 - exp(-dt * 1.5))
	var ground := _ground(ball)
	var back := lerpf(FOLLOW_BACK_AIR, FOLLOW_BACK_ROLL, w)
	var spot := ball - _fdir * back + _fdir.cross(Vector3.UP) * _side
	var air_y := maxf(_ground(spot) + FOLLOW_UP_AIR, ground + (ball.y - ground) * FOLLOW_CLIMB + FOLLOW_UP_AIR)
	spot.y = lerpf(air_y, maxf(ball.y, ground) + FOLLOW_UP_ROLL, w)
	var want := _clear_above(_above(spot))
	# Critically damped: it gathers speed and eases to a stop without
	# overshooting, the lazy, smooth trail of a ball camera.
	var k := lerpf(FOLLOW_STIFF_AIR, FOLLOW_STIFF_ROLL, w)
	k *= lerpf(FOLLOW_SWOOP_SOFT, 1.0, smoothstep(0.0, 1.0, (t - _t_swoop) / FOLLOW_SWOOP_S))
	# Far behind (catching up from where the player stood) it pulls harder,
	# so it has closed in by the time the ball comes down.
	k *= lerpf(1.0, FOLLOW_CATCH_UP, smoothstep(FOLLOW_CATCH_FROM_M, FOLLOW_CATCH_FULL_M, from.distance_to(want)))
	_vel += ((want - from) * k * k - _vel * 2.0 * k).limit_length(FOLLOW_MAX_ACCEL) * dt
	return _above(from + _vel * dt)


## The putting camera's place: it holds where the player's view stood
## until the ball is PUTT_HOLD_M down the line, then trails it at that
## distance, as TV holds the shot and lets the ball run to the hole. It
## used to follow the ball from the stroke, 2.8 m behind it, so it ran
## past the golfer: his head went out of the top of the frame, or it
## looked steeply down at the grass with his feet at the top.
func _putt_place(ball: Vector3, from: Vector3, delta: float) -> Vector3:
	if _putt_from == Vector3.INF:
		_putt_from = from
		_putt_start = _shot.points[0] if _shot.points.size() > 0 else ball
	var line := Vector3(ball.x - _putt_start.x, 0.0, ball.z - _putt_start.z)
	var gone := line.dot(_dir)
	if gone < PUTT_HOLD_M:
		return _putt_from
	var keep := Vector3(_putt_from.x - _putt_start.x, 0.0, _putt_from.z - _putt_start.z).length() + PUTT_HOLD_M
	var want := _above(Vector3(ball.x, 0.0, ball.z) - _dir * keep + Vector3.UP * (ball.y + _putt_from.y - _putt_start.y))
	return _clear_of_golfer(from.lerp(want, 1.0 - exp(-minf(delta, 0.25) * 4.0)))


## Where the putting camera at `pos` looks: along the line past the ball,
## pitched so the ball sits PUTT_BALL_LOW of the way to the bottom of the
## frame (a fixed look at the ball turned the picture down at the turf).
func _putt_look(pos: Vector3, ball: Vector3) -> Vector3:
	var ahead := ball.lerp(_pin, 0.35)
	var flat := Vector2(ahead.x - pos.x, ahead.z - pos.z).length()
	var to_ball := Vector2(ball.x - pos.x, ball.z - pos.z).length()
	if flat < 0.5 or to_ball < 0.3:
		return ahead
	var pitch := atan2(pos.y - ball.y, to_ball) - deg_to_rad(half_fov_deg) * PUTT_BALL_LOW
	return Vector3(ahead.x, pos.y - tan(pitch) * flat, ahead.z)


## `p` moved straight out sideways until it is PUTT_GOLFER_CLEAR from the
## golfer.
func _clear_of_golfer(p: Vector3) -> Vector3:
	if golfer == null or not is_instance_valid(golfer):
		return p
	var g := golfer.global_position
	var off := Vector2(p.x - g.x, p.z - g.z)
	if off.length() >= PUTT_GOLFER_CLEAR:
		return p
	if off.length() < 0.01:
		off = Vector2(-_dir.x, -_dir.z)
	off = off.normalized() * PUTT_GOLFER_CLEAR
	return _above(Vector3(g.x + off.x, p.y, g.z + off.y))


## The framing once the ball has stopped, from a camera at `pos`, within
## `min_fov`..`base_fov` degrees: [look, fov], or [] for a putt (its
## camera already holds the ball and the hole) or a ball under the lens.
func rest_framing(pos: Vector3, ball: Vector3, base_fov: float, min_fov: float) -> Array:
	if cut_cams.is_empty() or cut_cams[maxi(_cut, 0)] == Cam.PUTT:
		return []
	var dist := pos.distance_to(ball)
	if dist < 0.5:
		return []
	if _flat(ball, _pin) < REST_PIN_M:
		var a := (ball - pos) / dist
		var b := (_pin + Vector3.UP * REST_FLAG_UP - pos).normalized()
		var apart := rad_to_deg(a.angle_to(b))
		if apart * REST_PIN_ROOM <= base_fov:
			return [pos + (a + b).normalized() * dist, clampf(apart * REST_PIN_ROOM, min_fov, base_fov)]
	var fov := rad_to_deg(2.0 * atan(REST_FRAME_M * 0.5 / dist))
	return [ball, clampf(fov, min_fov, base_fov)]


## Which cut is live at `t`.## Which cut is live at `t`.
func cut_index(t: float) -> int:
	var i := 0
	while i + 1 < cut_times.size() and t >= cut_times[i + 1]:
		i += 1
	return i


## True while the live camera stands still and turns after the ball (behind
## the player, side, landing, pin), so it zooms like a TV camera; the
## chase, follow and putting cameras move with the ball instead.
func standing(t: float) -> bool:
	var cam := cut_cams[cut_index(t)]
	if cam == Cam.FOLLOW:
		return t < _t_swoop
	return cam == Cam.BEHIND or cam == Cam.SIDE or cam == Cam.LANDING or cam == Cam.PIN


## True while the ball camera (Cam.FOLLOW) is live.
func follows(t: float) -> bool:
	return cut_cams[cut_index(t)] == Cam.FOLLOW


## Name of the live camera for the on-screen tag ("" for the plain ones).
func cam_name(t: float) -> String:
	return CAM_NAMES[cut_cams[cut_index(t)]]


func _add(t: float, cam: Cam) -> void:
	cut_times.append(t)
	cut_cams.append(cam)


## The first of `spots` (lifted off the ground) that is clear of trees and
## sees `look`; failing that the first clear of trees; failing that the
## first raised until it is.
func _pick(spots: Array[Vector3], look: Vector3) -> Vector3:
	for p in spots:
		var q := _above(p)
		if view_clear(_terrain, q, look, _blockers):
			return q
	# Up over the treetops, a crane shot, before settling for a blocked view.
	for p in spots:
		var q := _above(p) + Vector3.UP * CRANE_UP
		if view_clear(_terrain, q, look, _blockers):
			return q
	for p in spots:
		var q := _above(p)
		if not near_obstacle(_terrain, q, _blockers):
			return q
	return _clear_above(_above(spots[0]))


## `p`, raised until it is out of the trees (up to about 30 m).
func _clear_above(p: Vector3) -> Vector3:
	var q := p
	for i in 8:
		if not near_obstacle(_terrain, q, _blockers):
			return q
		q.y += 4.0
	return q


## True when `p` is inside or under a tree canopy or building (or one of
## `extra`), or one is within CLEAR_M of it sideways. Segments that start
## inside an obstacle don't hit it, so the test comes in towards `p`:
## straight down from high above (anything over `p`, including one it
## stands inside) and from CLEAR_M away on each side (a trunk or wall
## right next to it).
static func near_obstacle(t: CourseTerrain, p: Vector3, extra: ObstacleField = null) -> bool:
	for field: ObstacleField in [t.obstacles if t != null else null, extra]:
		if field == null:
			continue
		if not field.segment_hit(p + Vector3.UP * PROBE_M, p).is_empty():
			return true
		for dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			if not field.segment_hit(p + dir * CLEAR_M, p).is_empty():
				return true
	return false


## True when a camera at `pos` stands clear of the trees and nothing solid
## hides `look` from it.
static func view_clear(t: CourseTerrain, pos: Vector3, look: Vector3, extra: ObstacleField = null) -> bool:
	if near_obstacle(t, pos, extra):
		return false
	# A fat line of sight: the trees' leaves spread wider than their
	# collision shapes, so look past them with some room either side.
	var side := (look - pos).cross(Vector3.UP).normalized() * SIGHT_ROOM_M
	for field: ObstacleField in [t.obstacles if t != null else null, extra]:
		if field == null:
			continue
		for o: Vector3 in [Vector3.ZERO, side, -side, Vector3.UP * SIGHT_ROOM_M]:
			if not field.segment_hit(pos + o, look + o).is_empty():
				return false
	return true


func _above(p: Vector3) -> Vector3:
	return Vector3(p.x, maxf(p.y, _ground(p) + KEEP_ABOVE_GROUND), p.z)


func _ground(p: Vector3) -> float:
	return _terrain.height_at(p.x, p.z) if _terrain != null else p.y


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
