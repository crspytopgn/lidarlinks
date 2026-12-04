class_name Commentary
extends RefCounted
## Caption lines for the Broadcast presentation, picked from what a shot did,
## and the crowd reaction that goes with it. The lines are our own.

enum Crowd { NONE, POLITE, CHEER, ROAR, GROAN, OOH }

const HOLED_LONG := ["It's in! What a shot!", "Holed it! The crowd erupts!", "Unbelievable, straight in the cup!"]
const HOLED_PUTT := ["Right in the heart.", "Never in doubt.", "That one dropped nicely."]
const HOLED_BIG_PUTT := ["From way downtown, it drops!", "What a putt! Read it perfectly."]
const LIP := ["Oh, it lips out!", "Horseshoed out! So close.", "In and out!"]
const NEAR_SHORT := ["Stopped right on the edge.", "Just short. So close."]
const NEAR_PAST := ["Just slid by the edge.", "So close. That was nearly in."]
const STIFF := ["That's stiff! Tap-in range.", "Brilliant. Right at the flag.", "What a strike, that's close."]
const GREEN := ["Safely on the green.", "That's found the putting surface.", "Good, solid approach."]
## Just off the green: the shot card says Fringe, so the caption mustn't say
## it found the putting surface.
const FRINGE := ["Just on the fringe.", "On the edge of the green.", "Just off the putting surface."]
const FAIRWAY_LONG := ["Big drive, splitting the fairway.", "Smashed, right down the middle.", "That's a great position."]
const FAIRWAY := ["In the fairway.", "Nicely played.", "That'll do just fine."]
const ROUGH := ["That's caught the rough.", "A bit wayward, into the long stuff.", "Not ideal, the lie could be tricky."]
## Off the grass on a course whose deep rough is bare ground (Biome.BARE).
const BARE := {
	Biome.DESERT: ["That's found the desert.", "Off the grass and into the waste area.", "Into the desert, a tough lie."],
	Biome.SNOW: ["Into the snow.", "Off the grass and into the snow.", "That's in the snow, a tough lie."],
	Biome.TROPICAL: ["Into the lava rock.", "That's found the lava, a tough lie.", "Off the grass and on to the lava."],
}
const SAND := ["Into the bunker.", "That's found the sand.", "A tough bunker shot coming up."]
const WATER := ["Oh no, that's wet.", "Into the water, a costly mistake.", "Splash. That one's gone."]
const OUT := ["That's out of bounds.", "Way off line, out of bounds."]
const SHORT_PUTT_MISS := ["That will be disappointing.", "Pushed it, that's a missed chance."]
const PUTT := ["Good pace on that one.", "Lovely weight, that's a tap-in.", "Rolled it up nicely."]
const PUTT_LONG := ["Too firm, that ran well by.", "Charged it past, a testing one coming back.", "A touch strong."]
const PUTT_SHORT := ["Left it short.", "Never up, never in.", "Didn't give it enough."]
const PUTT_OFF := ["Ran right off the green.", "Far too firm, it's off the putting surface."]
## A lag that finishes inside this (or this share of the putt) earns the praise.
const LAG_GOOD_M := 0.9
const LAG_GOOD_SHARE := 0.08


## Picks a line and a crowd reaction. `rest_surface` is where it stopped,
## `to_pin_m` the distance left, `from_m` the distance before the shot,
## `past` whether it finished beyond the hole, `lipped` whether it rolled
## over the cup's edge.
static func pick(shot: ShotResult, rest_surface: int, putting: bool, to_pin_m: float, from_m: float, rng: RandomNumberGenerator, past := false, lipped := false, biome := "") -> Array:
	match shot.outcome:
		ShotResult.Outcome.HOLED:
			if not putting:
				return [_one(HOLED_LONG, rng), Crowd.ROAR]
			if from_m > 9.0:
				return [_one(HOLED_BIG_PUTT, rng), Crowd.ROAR]
			return [_one(HOLED_PUTT, rng), Crowd.CHEER if from_m > 2.5 else Crowd.POLITE]
		ShotResult.Outcome.WATER:
			return [_one(WATER, rng), Crowd.GROAN]
		ShotResult.Outcome.OUT_OF_BOUNDS:
			return [_one(OUT, rng), Crowd.GROAN]
	if putting:
		if lipped:
			return [_one(LIP, rng), Crowd.OOH]
		if to_pin_m < 0.35:
			# Stopping a foot short is no lip-out.
			return [_one(NEAR_PAST if past else NEAR_SHORT, rng), Crowd.OOH]
		if from_m < 2.5 and to_pin_m > 0.5:
			return [_one(SHORT_PUTT_MISS, rng), Crowd.GROAN]
		# "Good pace" was said of every putt, even one that ran 30 feet past
		# and off the green: the line now follows the pace.
		if rest_surface != Surface.Type.GREEN and rest_surface != Surface.Type.FRINGE:
			return [_one(PUTT_OFF, rng), Crowd.GROAN]
		if to_pin_m <= maxf(LAG_GOOD_M, from_m * LAG_GOOD_SHARE):
			return [_one(PUTT, rng), Crowd.NONE]
		if to_pin_m > maxf(1.5, from_m * 0.2):
			return [_one(PUTT_LONG if past else PUTT_SHORT, rng), Crowd.NONE]
		return ["", Crowd.NONE]
	if to_pin_m < 3.0 and from_m > 25.0:
		return [_one(STIFF, rng), Crowd.CHEER]
	match rest_surface:
		Surface.Type.GREEN:
			return [_one(GREEN, rng), Crowd.POLITE]
		Surface.Type.FRINGE:
			return [_one(FRINGE, rng), Crowd.POLITE]
		Surface.Type.FAIRWAY, Surface.Type.TEE:
			if shot.carry_m > 230.0:
				return [_one(FAIRWAY_LONG, rng), Crowd.POLITE]
			return [_one(FAIRWAY, rng), Crowd.NONE]
		Surface.Type.SAND:
			return [_one(SAND, rng), Crowd.OOH]
		Surface.Type.ROUGH, Surface.Type.DEEP_ROUGH:
			if rest_surface == Surface.Type.DEEP_ROUGH and Biome.is_bare(biome, rest_surface) and BARE.has(biome):
				return [_one(BARE[biome], rng), Crowd.NONE]
			return [_one(ROUGH, rng), Crowd.NONE]
	return ["", Crowd.NONE]


static func _one(lines: Array, rng: RandomNumberGenerator) -> String:
	return lines[rng.randi_range(0, lines.size() - 1)]


## Whether a ball's path rolled over the cup (its line passed within
## `edge_m` of the pin's centre) without dropping: a lip-out.
static func lipped(shot: ShotResult, pin: Vector3, edge_m := BallPhysics.CUP_RADIUS + 0.01) -> bool:
	if shot.outcome == ShotResult.Outcome.HOLED:
		return false
	var c := Vector2(pin.x, pin.z)
	for i in range(1, shot.points.size()):
		var a := shot.points[i - 1]
		var b := shot.points[i]
		if absf(a.y - pin.y) > 0.3:
			continue
		var p := Geometry2D.get_closest_point_to_segment(c, Vector2(a.x, a.z), Vector2(b.x, b.z))
		if p.distance_to(c) < edge_m:
			return true
	return false
