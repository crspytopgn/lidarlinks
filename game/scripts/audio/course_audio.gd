class_name CourseAudio
extends RefCounted
## The course's sound stage: the mix buses the game's sounds play through,
## so a strike sounds as it does outdoors rather than dry in the ear.
##
## - "Course": the strike, the swish and the crowd, with a faint, short
##   echo, as off the tree lines and the ground round a tee (a 45 ms
##   pre-delay and a small, damped room: on an open course there is no
##   tail to speak of, only that first slap). Without it a driver crack was
##   a dry click from nowhere (one-hole 2K25 pass).
## - "Far": anything heard from far off (SoundBank.heard_from fades it by
##   FAR_DB or more): the air takes the top off a distant sound before it
##   arrives, so a bounce 150 m away is a dull thud, not a quiet copy of a
##   near one, with a little more of the echo.
## - Master ends in a limiter, so a strike over a roar never clips.
##
## Desktop only: the browser build mixes on its one thread, and its sounds
## stay dry on Master.

const COURSE := &"Course"
const FAR := &"Far"
## Heard this many dB down for distance or more: on the Far bus.
const FAR_DB := -9.0
## Sounds that carry the course's echo (FreeSoundBank stems).
const ECHOED := ["hit_driver", "hit_wood", "hit_iron", "hit_wedge", "lie_rough", "lie_sand", "swish",
	"applause", "tee", "cheer", "roar", "groan", "ooh", "splash", "putt"]

static var _made := false


## Makes the buses once (no-op where they are left out).
static func ensure() -> void:
	if _made:
		return
	_made = true
	if not enabled():
		return
	var master := AudioServer.get_bus_index(&"Master")
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -0.5
	AudioServer.add_bus_effect(master, limiter)
	var course := _add_bus(COURSE)
	var echo := AudioEffectReverb.new()
	echo.predelay_msec = 45.0
	echo.predelay_feedback = 0.15
	echo.room_size = 0.28
	echo.damping = 0.7
	echo.spread = 0.8
	echo.hipass = 0.25
	echo.dry = 1.0
	echo.wet = 0.09
	AudioServer.add_bus_effect(course, echo)
	var far := _add_bus(FAR)
	var air := AudioEffectLowPassFilter.new()
	air.cutoff_hz = 2400.0
	air.resonance = 0.5
	AudioServer.add_bus_effect(far, air)
	var far_echo := echo.duplicate() as AudioEffectReverb
	far_echo.predelay_msec = 70.0
	far_echo.wet = 0.16
	AudioServer.add_bus_effect(far, far_echo)


static func enabled() -> bool:
	return not OS.has_feature("web") and AudioServer.get_bus_count() > 0


## The bus for a sound of FreeSoundBank stem `stem` heard `distance_db`
## down for distance.
static func bus_for(stem: String, distance_db := 0.0) -> StringName:
	ensure()
	if not enabled():
		return &"Master"
	if distance_db <= FAR_DB:
		return FAR
	return COURSE if stem in ECHOED else &"Master"


static func _add_bus(bus_name: StringName) -> int:
	var i := AudioServer.get_bus_index(bus_name)
	if i >= 0:
		return i
	AudioServer.add_bus()
	i = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(i, bus_name)
	AudioServer.set_bus_send(i, &"Master")
	return i
