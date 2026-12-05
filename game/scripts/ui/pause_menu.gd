class_name PauseMenu
extends PanelContainer
## The in-round menu behind Esc: resume, scorecard, settings, restart, or back
## to the main menu.

signal resume_pressed
signal scorecard_pressed
signal settings_pressed
signal photo_pressed
signal look_check_pressed
signal restart_pressed
signal menu_pressed

var _first: Button
## A dark veil over the round behind the menu, so the panel doesn't sit on
## the live HUD and key hints as if it were one more of them.
var _veil: ColorRect


func _ready() -> void:
	MenuStyle.panel(self)
	set_anchors_preset(Control.PRESET_CENTER)
	_veil = ColorRect.new()
	_veil.color = Color(0.01, 0.02, 0.02, 0.55)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.visible = false
	_add_veil.call_deferred()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(300, 0)
	add_child(box)
	box.add_child(MenuStyle.heading("Paused"))
	_first = _button(box, "Resume", resume_pressed)
	_button(box, "Scorecard", scorecard_pressed)
	_button(box, "Settings", settings_pressed)
	_button(box, "Photo mode", photo_pressed)
	_button(box, "Look check", look_check_pressed)
	_button(box, "Restart round", restart_pressed)
	_button(box, "Quit to main menu", menu_pressed)
	visible = false


func _process(_delta: float) -> void:
	if visible:
		position = (get_viewport_rect().size - size) * 0.5


## The veil goes just under the menu, beside it in the same layer.
func _add_veil() -> void:
	var parent := get_parent()
	if parent == null or _veil.get_parent() != null:
		return
	parent.add_child(_veil)
	parent.move_child(_veil, get_index())


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _veil != null:
		_veil.visible = visible
	elif what == NOTIFICATION_PREDELETE and _veil != null and not _veil.is_queued_for_deletion() and _veil.get_parent() == null:
		_veil.free()


func open() -> void:
	visible = true
	SceneFade.pop_in(self)
	_first.grab_focus()


func close() -> void:
	visible = false


func _button(box: VBoxContainer, text: String, sig: Signal) -> Button:
	var b := MenuStyle.button(text)
	b.pressed.connect(sig.emit)
	box.add_child(b)
	return b
