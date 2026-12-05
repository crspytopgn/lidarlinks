class_name DynamicResolution
extends Node
## Lowers the 3D resolution when frames take too long and raises it again
## when there's room, between half (0.8 in the browser) and the chosen render scale, so the game
## stays smooth on slow machines. The upscaler (FSR where there is one) and
## the sharpening hide most of the difference. Off when the target is 0.
##
## Still-frame sharpening (`rest_enabled`, the browser): golf's camera sits
## still for most of a round, while the player lines up a shot. Once the
## camera has held still for REST_AFTER seconds, nothing fast is on screen
## (`can_rest`, set by the round: aiming, no swing) and no key, click or
## touch has come in for WAKE_HOLD seconds, the frame rate halves and the 3D
## resolution goes up by the square root of two: the same pixels a second,
## so no more heat or battery, but a still picture with twice the pixels,
## where the eye has time to look. The moment anything moves or the player
## touches anything it is back to the full frame rate at the moving scale,
## and motion hides the softer picture. A stepped resolution change and a
## halved frame rate cost nothing on a still scene; on a slow machine it is
## the difference between a soft and a sharp golfer at address.

## Seconds the camera has to hold still before the picture sharpens.
const REST_AFTER := 0.4
## Seconds after any input before resting again (a key held down, a mouse
## swing, a drag of the aim all keep the full frame rate).
const WAKE_HOLD := 1.0
## Slower than this the camera counts as still: the TV cameraman's tripod
## drift (RoundCamera.OPERATOR_DRIFT_DEG) is a fraction of a degree a second.
const STILL_DEG_PER_S := 1.5
const STILL_M_PER_S := 0.25
## Highest 3D scale a still frame gets (native resolution).
const REST_MAX_SCALE := 1.0

const MIN_SCALE := 0.5
## In the browser the renderer has no upscaler but a plain stretch, so
## below this the golfer and every edge turn to visible stair steps (as on
## an iPad, which rarely holds 60 fps on the browser's one thread).
const WEB_MIN_SCALE := 0.8
const STEP := 0.05
const WINDOW := 0.5  ## seconds of frames averaged per decision

var target_fps := 0
var max_scale := 1.0
var min_scale := MIN_SCALE
var _viewport: Viewport
var _settings: GraphicsSettings
var _time := 0.0
var _frames := 0
var _calm := 0  ## windows in a row with time to spare

## Still-frame sharpening (see above): on in the browser.
var rest_enabled := false
## Whether nothing fast is on screen (set by the round); null = never rests.
var can_rest := Callable()
## True while the still frame is showing (half frame rate, higher scale).
var resting := false
## The scale dynamic resolution chose for moving frames, kept while resting.
var _moving_scale := 1.0
## The process frame the last rest ended on (its time spans a still frame).
var woke_frame := -10
var _still := 0.0
var _wake := 0.0
var _last_camera := Transform3D()
var _has_camera := false


func setup(viewport: Viewport, s: GraphicsSettings) -> void:
	if _viewport != null and _viewport.size_changed.is_connected(_on_resized):
		_viewport.size_changed.disconnect(_on_resized)
	_viewport = viewport
	_settings = s
	target_fps = s.target_fps()
	_wake_up()
	_on_resized()
	_viewport.size_changed.connect(_on_resized)
	_time = 0.0
	_frames = 0
	_calm = 0
	rest_enabled = OS.has_feature("web") and target_fps > 0


## The top scale follows the window: a bigger window on built-in graphics
## gets a lower one (GraphicsSettings.effective_render_scale).
func _on_resized() -> void:
	max_scale = _settings.effective_render_scale(_viewport)
	min_scale = minf(WEB_MIN_SCALE if OS.has_feature("web") else MIN_SCALE, max_scale)
	_moving_scale = max_scale
	_viewport.scaling_3d_scale = rest_scale(max_scale) if resting else max_scale


## The 3D scale a still frame gets when moving frames draw at `moving`: the
## same pixels a second at half the frame rate (twice the pixels a frame,
## so the square root of two along each side), never past native.
func rest_scale(moving: float) -> float:
	return maxf(moving, minf(moving * sqrt(2.0), maxf(REST_MAX_SCALE, max_scale)))


func _input(_event: InputEvent) -> void:
	_wake = WAKE_HOLD
	if resting:
		_wake_up()


## Back to the full frame rate at the moving scale.
func _wake_up() -> void:
	_still = 0.0
	if not resting:
		return
	resting = false
	woke_frame = Engine.get_process_frames()
	Engine.max_fps = 0
	if _viewport != null:
		_viewport.scaling_3d_scale = _moving_scale
	# The still frames' times aren't the frame rate.
	_time = 0.0
	_frames = 0
	_calm = 0


## Whether the camera moved faster than a still one between frames `delta`
## seconds apart, and remembers where it is.
func _camera_moved(delta: float) -> bool:
	var cam := _viewport.get_camera_3d()
	if cam == null:
		_has_camera = false
		return true
	var t := cam.global_transform
	var moved := not _has_camera
	if _has_camera and delta > 0.0:
		var metres := t.origin.distance_to(_last_camera.origin) / delta
		var turn := rad_to_deg((t.basis.get_rotation_quaternion().angle_to(_last_camera.basis.get_rotation_quaternion()))) / delta
		moved = metres > STILL_M_PER_S or turn > STILL_DEG_PER_S
	_last_camera = t
	_has_camera = true
	return moved


## Rests or wakes for this frame (see the class notes).
func _update_rest(delta: float) -> void:
	_wake = maxf(_wake - delta, 0.0)
	var moved := _camera_moved(delta)
	if not rest_enabled or _wake > 0.0 or moved or not can_rest.is_valid() or not bool(can_rest.call()):
		_wake_up()
		return
	if resting:
		return
	_still += delta
	if _still < REST_AFTER:
		return
	resting = true
	_moving_scale = _viewport.scaling_3d_scale
	_viewport.scaling_3d_scale = rest_scale(_moving_scale)
	@warning_ignore("integer_division")
	Engine.max_fps = maxi(target_fps / 2, 1)


func _exit_tree() -> void:
	_wake_up()


## Whether this frame's time is a still frame's (resting, or the frame that
## ended a rest), not the frame rate: FrameWatch leaves those out.
func still_frame() -> bool:
	return resting or Engine.get_process_frames() - woke_frame <= 1


func _process(delta: float) -> void:
	if _viewport == null or target_fps <= 0:
		return
	_update_rest(delta)
	if resting:
		return
	_time += delta
	_frames += 1
	if _time < WINDOW:
		return
	var frame := _time / _frames
	_time = 0.0
	_frames = 0
	var budget := 1.0 / target_fps
	var scale := _viewport.scaling_3d_scale
	if frame > budget * 1.15:
		_calm = 0
		scale = maxf(min_scale, scale - STEP)
	elif frame < budget * 1.02:
		# With v-sync on, frames never come in under the budget, so a few
		# calm seconds in a row are the sign there's room again.
		_calm += 1
		if _calm >= 6:
			_calm = 0
			scale = minf(max_scale, scale + STEP)
	_viewport.scaling_3d_scale = scale
