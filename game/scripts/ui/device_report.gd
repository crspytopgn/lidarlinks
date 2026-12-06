class_name DeviceReport
extends CanvasLayer
## A small live line in the corner of the round, shown with ?loadtimes on
## the page's address (or --load-times, LoadTimes.on_screen()): the frame
## rate and the worst frame of the last two seconds, the 3D resolution, the
## look and what the game picked it from, and which golfer is drawn. One
## screenshot from a phone then says what it is running, so a slow or odd
## looking browser can be read off without guessing (Michael's iPhone,
## 2026-12-06: "unplayable", "yellow", "the old 2D golfer"). The same line
## goes to the console every ten seconds.

const WINDOW_S := 2.0
const PRINT_EVERY_S := 10.0

var game: GolfRound
var _label: Label
var _frames := PackedFloat32Array()
var _since_text := 0.0
var _since_print := 0.0


func _init(p_game: GolfRound) -> void:
	game = p_game
	layer = 120
	name = "DeviceReport"


func _ready() -> void:
	_label = Label.new()
	_label.position = Vector2(8, 4)
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func _process(delta: float) -> void:
	_frames.append(delta)
	var total := 0.0
	for d in _frames:
		total += d
	while _frames.size() > 1 and total - _frames[0] > WINDOW_S:
		total -= _frames[0]
		_frames.remove_at(0)
	_since_text += delta
	_since_print += delta
	if _since_text < 0.5:
		return
	_since_text = 0.0
	_label.text = report(total)
	if _since_print >= PRINT_EVERY_S:
		_since_print = 0.0
		print("LidarLinks device: " + _label.text.replace("\n", " | "))


## The report's text for the frames held (their sum `total` seconds).
func report(total: float) -> String:
	var worst := 0.0
	for d in _frames:
		worst = maxf(worst, d)
	var fps := float(_frames.size()) / maxf(total, 0.001)
	var vp := game.get_viewport()
	var size := Vector2(vp.get_visible_rect().size)
	if vp is Window:
		size = Vector2((vp as Window).size)
	var scale := vp.scaling_3d_scale
	var lines := PackedStringArray()
	lines.append("%.0f fps, worst %.0f ms, 3D %dx%d (%.2f), %d draws" % [fps, worst * 1000.0,
		roundi(size.x * scale), roundi(size.y * scale), scale,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	var g := game.graphics
	if g != null:
		lines.append("%s%s%s, quality %d, grass %d, trees %d, shadows %d m, %s" % [look_name(g.look),
			" (auto)" if g.auto_look else "", " lean" if g.lean else "", g.quality, g.grass, g.trees,
			roundi(g.shadow_distance()), tier_name()])
	lines.append("golfer: %s" % golfer_kind(game.golfer))
	return "\n".join(lines)


static func look_name(look: int) -> String:
	var names := GraphicsSettings.Look.keys()
	return str(names[look]).capitalize() if look >= 0 and look < names.size() else str(look)


## The browser's tier and whether it counts as a phone, or the platform.
static func tier_name() -> String:
	if not OS.has_feature("web"):
		return OS.get_name()
	var tier := str(WebDevice.Tier.keys()[GraphicsSettings.web_tier()]).capitalize()
	return "web %s%s, %s" % [tier, " phone" if GraphicsSettings.web_phone() else "", WebDevice.gpu()]


## What kind of golfer is on the tee: the 3D person, the filmed (2D)
## golfer, the player's disc golfer, or the stand-in.
static func golfer_kind(g: Node) -> String:
	if g == null:
		return "none"
	if g is PhotoGolfer:
		return "Filmed 2D (Select Golfer > Filmed golfer is on)"
	if g is FreeGolfer:
		return "3D person"
	if g is PlaceholderGolfer:
		return "stand-in (the 3D golfer did not load)"
	var script := g.get_script() as Script
	return "disc golfer (%s)" % (script.get_global_name() if script != null else g.get_class())
