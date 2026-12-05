class_name RotateHint
extends CanvasLayer
## A phone held upright in the browser: a card over everything asking to
## turn it sideways. The game is laid out for a wide screen (1280 x 720):
## upright, the camera's fixed height left a narrow sliver of the hole,
## the golfer filled the screen, and the HUD and help cards came out tiny
## and piled on each other (Michael's iPhone, 2026-12-05). Safari can't lock
## the screen's orientation, so this is how every phone web game asks.
## "Keep it upright" hides it for the rest of the visit.

const TITLE := "Turn your phone sideways"
const BODY := "LidarLinks is played with the phone on its side, like watching golf on TV."
const KEEP := "Keep it upright"
## Taller than wide by this much counts as upright (a square-ish window,
## such as split view on a tablet, doesn't).
const UPRIGHT_ASPECT := 0.85

static var _installed := false
static var _dismissed := false

var _panel: Control
var _icon_t := 0.0


## Adds the card to the tree once, on phones in the browser only.
static func install(tree: SceneTree) -> void:
	if _installed or not applies():
		return
	_installed = true
	var node := RotateHint.new()
	node.name = "RotateHint"
	tree.root.add_child.call_deferred(node)


## Whether this device gets the card: a phone's browser.
static func applies() -> bool:
	return GraphicsSettings.web_phone()


## Whether a window of `size` is held upright.
static func upright(size: Vector2) -> bool:
	return size.x > 0.0 and size.y > 0.0 and size.x / size.y < UPRIGHT_ASPECT


func _ready() -> void:
	layer = 120
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.11, 0.08, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 36)
	_panel.add_child(box)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(260, 260)
	icon.draw.connect(_draw_phone.bind(icon))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.name = "Icon"
	box.add_child(icon)
	var title := Label.new()
	title.text = TITLE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", GlassTheme.font(700))
	title.add_theme_font_size_override("font_size", 64)
	box.add_child(title)
	var body := Label.new()
	body.text = BODY
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(900, 0)
	body.add_theme_font_size_override("font_size", 40)
	body.modulate = Color(1, 1, 1, 0.8)
	box.add_child(body)
	var keep := Button.new()
	keep.text = KEEP
	keep.flat = true
	keep.focus_mode = Control.FOCUS_NONE
	keep.add_theme_font_size_override("font_size", 36)
	keep.modulate = Color(1, 1, 1, 0.6)
	keep.pressed.connect(func() -> void:
		_dismissed = true
		_panel.visible = false)
	box.add_child(keep)
	get_viewport().size_changed.connect(_update)
	_update()


func _update() -> void:
	_panel.visible = not _dismissed and upright(get_viewport().get_visible_rect().size)


func _process(delta: float) -> void:
	if not _panel.visible:
		return
	_icon_t += delta
	(_panel.find_child("Icon", true, false) as Control).queue_redraw()


## A phone outline turning from upright to its side, then a pause.
func _draw_phone(c: Control) -> void:
	var u := fposmod(_icon_t, 2.4) / 1.2
	var turn := smoothstep(0.0, 1.0, clampf(u, 0.0, 1.0)) * -PI * 0.5
	var mid := c.size * 0.5
	c.draw_set_transform(mid, turn, Vector2.ONE)
	var r := Rect2(-55, -100, 110, 200)
	c.draw_rect(r, Color(1, 1, 1, 0.9), false, 6.0)
	c.draw_line(Vector2(-18, 84), Vector2(18, 84), Color(1, 1, 1, 0.9), 5.0)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
