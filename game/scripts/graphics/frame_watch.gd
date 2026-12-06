class_name FrameWatch
extends Node
## Watches the frame rate in play and, when the machine can't keep 50 to 60
## frames a second on the look it was started on, steps the look down, as a console game
## would: Natural to Performance, then Performance to its lean form
## (GraphicsSettings.lean). Only a look the game picked itself is changed
## (GraphicsSettings.auto_look); a look the player chose is left alone.
## Dynamic resolution gets the first go: the look only steps down once the
## 3D resolution is already as low as it goes and frames are still slow.

## A frame this slow or slower, as the median of a window, is too slow for
## the richer looks: under 50 frames a second, as play should be smooth at
## 60 (a 60 Hz screen's frames come in at 16.7 ms). Performance only steps
## to its lean form under 30 (LEAN_MS), as that costs the trees and grass.
const SLOW_MS := 20.0
const LEAN_MS := 33.0
## Seconds of frames per decision, and slow windows in a row before a step.
const WINDOW := 5.0
const SLOW_WINDOWS := 2
## Frames longer than this are a hitch (loading, a hidden browser tab), not
## the frame rate, and are left out.
const HITCH_MS := 250.0
## Seconds after start and after each step before watching.
const SETTLE := 6.0

## A step must bring the median frame down to this share of what it was
## before it, or it is undone (see _check_step): a device held at a fixed
## frame rate (iOS Low Power Mode keeps Safari at 30 frames a second, and
## a hot phone throttles) reads as slow on every look, so FrameWatch took
## it all the way to the lean form, saved, and it looked broken and ran no
## faster (Michael's iPhone, 2026-12-06).
const HELP_RATIO := 0.85

## Called with the new look when it steps down.
signal stepped(look: int)
## Called with the look put back when a step down did not help.
signal restored(look: int)

var _settings: GraphicsSettings
var _viewport: Viewport
var _dynamic: DynamicResolution
var _times := PackedFloat32Array()
var _window := 0.0
var _slow := 0
var _settle := SETTLE
## The step being checked: the look, lean form and median frame (ms)
## from before it, or look -1 when none.
var _before_look := -1
var _before_lean := false
var _before_ms := 0.0
## Where a step is saved (tests point it elsewhere).
var save_path := GraphicsSettings.PATH
## Off while a hole is loading or a menu is up (set by the round).
var watching := true


func setup(settings: GraphicsSettings, viewport: Viewport, dynamic: DynamicResolution) -> void:
	_settings = settings
	_viewport = viewport
	_dynamic = dynamic
	restart()


## Starts watching again after SETTLE seconds.
func restart() -> void:
	_times.clear()
	_window = 0.0
	_slow = 0
	_settle = SETTLE


func _process(delta: float) -> void:
	if _settings == null or not watching or _settings.frame_capped:
		return
	if _before_look < 0 and next_look(_settings) < 0:
		return
	if _settle > 0.0:
		_settle -= delta
		return
	# Still-frame sharpening halves the frame rate on purpose.
	if _dynamic != null and _dynamic.still_frame():
		return
	var ms := delta * 1000.0
	if ms < HITCH_MS:
		_times.append(ms)
		_window += delta
	if _window < WINDOW:
		return
	var ms_now := median(_times)
	var slow := is_slow(_times, LEAN_MS if _settings.look == GraphicsSettings.Look.PERFORMANCE else SLOW_MS)
	_times.clear()
	if _before_look >= 0:
		_check_step(ms_now)
		return
	_window = 0.0
	# Dynamic resolution first: only once it is at its floor.
	var at_floor := _dynamic == null or _dynamic.target_fps <= 0 or _viewport == null \
		or _viewport.scaling_3d_scale <= _dynamic.min_scale + 0.01
	_slow = _slow + 1 if slow and at_floor else 0
	if _slow < SLOW_WINDOWS:
		return
	var to := next_look(_settings)
	_before_look = _settings.look
	_before_lean = _settings.lean
	_before_ms = ms_now
	step_down(_settings)
	_settings.save(save_path)
	restart()
	stepped.emit(to)


## The first full window after a step: kept when it helped (helped()),
## otherwise the old look is put back, saved, and the watch stops for good
## on this device (GraphicsSettings.frame_capped).
func _check_step(ms_now: float) -> void:
	var back := _before_look
	var back_lean := _before_lean
	_before_look = -1
	if ms_now <= 0.0 or helped(_before_ms, ms_now):
		return
	_settings.lean = back_lean
	_settings.apply_look(back)
	_settings.frame_capped = true
	_settings.save(save_path)
	restored.emit(back)


## Whether a step from a median frame of `before_ms` to `after_ms` sped
## the game up enough to keep (HELP_RATIO).
static func helped(before_ms: float, after_ms: float) -> bool:
	return after_ms <= before_ms * HELP_RATIO


## The median of `times` (0 when there are too few to say).
static func median(times: PackedFloat32Array) -> float:
	if times.size() < 10:
		return 0.0
	var sorted := times.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


## True when the median frame of `times` (ms) is `limit` or slower.
static func is_slow(times: PackedFloat32Array, limit := SLOW_MS) -> bool:
	if times.size() < 10:
		return false
	var sorted := times.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2] >= limit


## The look `s` would step down to, or -1 when it stays (a look the player
## chose, or already the leanest).
static func next_look(s: GraphicsSettings) -> int:
	if not s.auto_look:
		return -1
	match s.look:
		GraphicsSettings.Look.PHOTOREAL, GraphicsSettings.Look.CINEMATIC, GraphicsSettings.Look.NATURAL:
			return GraphicsSettings.Look.PERFORMANCE
		GraphicsSettings.Look.PERFORMANCE:
			# A browser on a capable chip stops at Performance, phones
			# with one included: its slow frames are a slow start (Safari
			# compiling shaders) or a frame-rate cap, and the lean form,
			# saved, kept it looking broken on every visit after.
			if s.lean or GraphicsSettings.web_good_chip():
				return -1
			return GraphicsSettings.Look.PERFORMANCE
	return -1


## Steps `s` down one look (next_look); Performance's next step is its lean
## form.
static func step_down(s: GraphicsSettings) -> void:
	var to := next_look(s)
	if to < 0:
		return
	if s.look == GraphicsSettings.Look.PERFORMANCE:
		s.lean = true
	s.apply_look(to)
