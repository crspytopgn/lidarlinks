class_name LoadTimes
extends RefCounted
## How long each part of a load takes, said on the console as
## "LidarLinks load: ..." (the browser's console on the web, where the
## clock starts with the page, so the download and engine start count too).
## A round's load is timed from Play to the loading card going away, one
## line per loading-card status (SceneFade.status), so the slow part of a
## slow load on someone's device can be read off. With ?loadtimes on the
## page's address (or --load-times) the round's summary also shows on the
## screen as it starts.

static var _what := ""
static var _start := 0.0
static var _phase := ""
static var _phase_start := 0.0
static var _parts: Array = []
## The last finished load's summary.
static var summary := ""


## Milliseconds since the page opened (web) or the game started.
static func now_ms() -> float:
	if OS.has_feature("web"):
		var t: Variant = JavaScriptBridge.eval("performance.now()", true)
		if t is float or t is int:
			return float(t)
	return Time.get_ticks_usec() / 1000.0


## Whether the player asked to see the times on screen.
static func on_screen() -> bool:
	if OS.get_cmdline_user_args().has("--load-times"):
		return true
	if OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("location.search", true)
		return q is String and (q as String).contains("loadtimes")
	return false


## A moment worth noting outside a timed load (the menu up, say).
static func note(what: String) -> void:
	print("LidarLinks load: %s at %.1f s" % [what, now_ms() / 1000.0])


## A load starts (Play pressed).
static func begin(what: String) -> void:
	_what = what
	_start = now_ms()
	_phase = "Starting"
	_phase_start = _start
	_parts.clear()


## The load moves on to `text` (a loading-card status line).
static func phase(text: String) -> void:
	if _what.is_empty() or text == _phase:
		return
	_close_phase()
	_phase = text
	_phase_start = now_ms()


## The load is done: prints, and keeps, how long it took and its parts.
static func finish() -> String:
	if _what.is_empty():
		return ""
	_close_phase()
	var total := (now_ms() - _start) / 1000.0
	var bits := PackedStringArray()
	for p: Array in _parts:
		if p[1] >= 0.05:
			bits.append("%s %.1f s" % [p[0], p[1]])
	summary = "%s ready in %.1f s: %s" % [_what, total, ", ".join(bits)]
	print("LidarLinks load: " + summary)
	_what = ""
	return summary


static func _close_phase() -> void:
	var secs := (now_ms() - _phase_start) / 1000.0
	var label := _phase.trim_suffix("...")
	for p: Array in _parts:
		if p[0] == label:
			p[1] += secs
			return
	_parts.append([label, secs])
