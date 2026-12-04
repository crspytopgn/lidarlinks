class_name ScorecardPanel
extends PanelContainer
## The scorecard: holes across, par and each player's score down, like the
## card in Links, plus the game mode's own rows (points, skins, match, teams)
## and, with handicaps, each player's net row.
##
## Drawn as a TV golf scorecard (dark glass, condensed capitals, the course
## in gold, birdies ringed and bogeys boxed as broadcast cards mark them),
## or, in the Classic presentation (paper), as the cream card of the
## original.

const INK := Color(0.1, 0.1, 0.1)
const UNDER := Color(0.75, 0.1, 0.1)
const OVER := Color(0.1, 0.2, 0.7)
## The TV card's colours (BroadcastOverlay's).
const GLASS := Color(0.03, 0.05, 0.05, 0.9)
const GOLD := Color(0.914, 0.78, 0.4)
const WHITE := Color(1, 1, 1)
const DIM := Color(1, 1, 1, 0.6)
## Under par: a red ring (birdie), a filled red disc (eagle or better);
## over: a box (bogey), a filled box (double bogey or worse).
const TV_UNDER := Color(0.93, 0.3, 0.27)
const TV_OVER := Color(0.45, 0.62, 0.95)
const CELL := Vector2(34, 32)

## The Classic presentation's cream card instead of the TV one.
var paper := false:
	set(v):
		if v != paper:
			paper = v
			if is_node_ready():
				_style()

var _title: Label
var _grid: GridContainer
var _footer: Label
## A quiet link to Support under the final card (show_support).
var _support: LinkButton
## True while show_round draws an 18-hole card, which gets an Out column
## after the ninth hole.
var _split := false
## True while the hole and par rows are written: quieter type on the TV card.
var _quiet := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	_title = Label.new()
	box.add_child(_title)
	_grid = GridContainer.new()
	box.add_child(_grid)
	_footer = Label.new()
	box.add_child(_footer)
	_support = LinkButton.new()
	_support.name = "SupportLink"
	_support.text = Support.THANKS
	_support.tooltip_text = Support.TOOLTIP
	_support.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	_support.add_theme_font_size_override("font_size", 14)
	_support.size_flags_horizontal = Control.SIZE_SHRINK_END
	_support.focus_mode = Control.FOCUS_NONE
	_support.visible = false
	_support.pressed.connect(Support.open)
	box.add_child(_support)
	_style()


## The panel, title, footer and link for the TV card or the paper one.
func _style() -> void:
	var style := StyleBoxFlat.new()
	if paper:
		style.bg_color = Color(0.97, 0.96, 0.9, 0.96)
		style.set_corner_radius_all(16)
		style.set_content_margin_all(16)
	else:
		style.bg_color = GLASS
		style.border_color = Color(1, 1, 1, 0.14)
		style.set_border_width_all(1)
		style.set_corner_radius_all(18)
		style.content_margin_left = 22
		style.content_margin_right = 22
		style.content_margin_top = 14
		style.content_margin_bottom = 16
		style.shadow_color = Color(0, 0, 0, 0.35)
		style.shadow_size = 14
		style.anti_aliasing = true
	style.corner_detail = 12
	add_theme_stylebox_override("panel", style)
	var ink := Color(0.1, 0.25, 0.1)
	_title.add_theme_color_override("font_color", ink if paper else GOLD)
	_title.add_theme_font_size_override("font_size", 20 if paper else 24)
	if paper:
		_title.remove_theme_font_override("font")
		_footer.remove_theme_font_override("font")
	else:
		_title.add_theme_font_override("font", GlassTheme.display_font(700))
		_footer.add_theme_font_override("font", GlassTheme.display_font(600))
	_grid.add_theme_constant_override("h_separation", 14 if paper else 4)
	_grid.add_theme_constant_override("v_separation", 4 if paper else 6)
	_footer.add_theme_color_override("font_color", ink if paper else Color(1, 1, 1, 0.85))
	_footer.add_theme_font_size_override("font_size", 17 if paper else 18)
	_support.add_theme_color_override("font_color", Color(ink, 0.65) if paper else Color(GOLD, 0.75))
	_support.add_theme_color_override("font_hover_color", ink if paper else GOLD)


func show_card(card: Scorecard, course_name: String, footer := "") -> void:
	_support.visible = false
	_set_title(course_name, footer)
	_clear()
	_footer.visible = false
	var holes := card.pars.size()
	_grid.columns = holes + 2
	_quiet = true
	_cell("Hole", true, INK, true)
	for i in holes:
		_cell(str(i + 1), true)
	_cell("Tot", true)
	_cell("Par", true, INK, true)
	for p in card.pars:
		_cell(str(p), false)
	_cell(str(card.total_par()), true)
	_quiet = false
	_cell("Score", true, INK, true)
	for i in holes:
		_score_cell(card.strokes[i], card.pars[i])
	var played := card.holes_played()
	_cell("%d (%s)" % [card.total_strokes(), Scorecard.format_to_par(card.to_par())] if played > 0 else "-", true)
	visible = true


## Shows the quiet Support line under the card: only on the final card of
## a finished round, once ever (Support.thank_once), never mid-round.
func show_support() -> void:
	_support.visible = true


## Every player's card for a round, with the rows the game mode adds.
func show_round(scoring: RoundScoring, course_name: String, footer := "") -> void:
	_support.visible = false
	_set_title(course_name, footer)
	_clear()
	var pars := scoring.cards[0].pars
	var holes := pars.size()
	var mode := scoring.mode
	_split = holes > 9
	_grid.columns = holes + 2 + (1 if _split else 0)
	_quiet = true
	_cell("Hole", true, INK, true)
	for i in holes:
		_cell(str(scoring.numbers[i]) if i < scoring.numbers.size() else str(i + 1), true)
		_out(i, "Out")
	_cell("Tot", true)
	_cell("Par", true, INK, true)
	var total_par := 0
	for i in holes:
		_cell(str(pars[i]), false)
		total_par += pars[i]
		_out(i, str(_front(pars)))
	_cell(str(total_par), true)
	_quiet = false
	for n in scoring.player_count():
		if GameModes.shared_ball(mode):
			break  # every member's card is the team's; the team rows show it
		var card := scoring.cards[n]
		_score_row(scoring.label(n), card)
		var scored := scoring.scored_card(n)
		if scoring.handicaps:
			_score_row("  net", scored)
		if mode == GameModes.Mode.STABLEFORD:
			_cell("  points", false, INK, true)
			var front := 0
			for i in holes:
				var s := scored.strokes[i]
				var pts := GameModes.stableford_points(s, pars[i]) if s > 0 else 0
				if i < 9:
					front += pts
				_cell(str(pts) if s > 0 else "", false)
				_out(i, str(front))
			_cell(str(GameModes.stableford_total(scored)), true)
	match mode:
		GameModes.Mode.BEST_BALL, GameModes.Mode.SCRAMBLE, GameModes.Mode.ALTERNATE_SHOT:
			for t in 2:
				_score_row("Team: " + scoring.team_name(t), scoring.team_card(t))
		GameModes.Mode.SKINS:
			var sk := GameModes.skins(scoring.strokes_table())
			_cell("Skin", true, INK, true)
			for i in holes:
				var w: int = sk.hole_winner[i]
				_cell(_initials(scoring.names[w]) if w >= 0 else ("=" if w == -1 else ""), false)
				_out(i, "")
			_cell("", false)
		GameModes.Mode.MATCH:
			_cell("Hole won", true, INK, true)
			var a := scoring.scores(0)
			var b := scoring.scores(1)
			for i in holes:
				if a[i] <= 0 or b[i] <= 0:
					_cell("", false)
				elif a[i] == b[i]:
					_cell("=", false)
				else:
					_cell(_initials(scoring.names[0] if a[i] < b[i] else scoring.names[1]), false)
				_out(i, "")
			_cell("", false)
	_footer.text = scoring.status_text()
	_footer.visible = not _footer.text.is_empty()
	_split = false
	visible = true


func _score_row(label: String, card: Scorecard) -> void:
	_cell(label, true, INK, true)
	for i in card.pars.size():
		_score_cell(card.strokes[i], card.pars[i])
		_out(i, str(_front(card.strokes)) if _front(card.strokes) > 0 else "-")
	_cell("%d (%s)" % [card.total_strokes(), Scorecard.format_to_par(card.to_par())] if card.holes_played() > 0 else "-", true)


## After the ninth hole of an 18-hole card: the front nine's subtotal.
func _out(i: int, text: String) -> void:
	if _split and i == 8:
		_cell(text, true)


static func _front(values: Array[int]) -> int:
	var total := 0
	for i in mini(9, values.size()):
		total += maxi(0, values[i])
	return total


## "Michael" -> "Mi", so a hole's winner fits in a column.
static func _initials(player_name: String) -> String:
	return player_name.strip_edges().left(2)


func _set_title(course_name: String, footer: String) -> void:
	var t := course_name + ("   " + footer if footer != "" else "")
	_title.text = t if paper else t.to_upper()


func _clear() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()


## A hole's score, marked as TV cards mark it (paper: red under par, blue
## over).
func _score_cell(s: int, par: int) -> void:
	var l := _cell(str(s) if s > 0 else "-", false, INK if s <= 0 or s == par else (UNDER if s < par else OVER))
	if paper or s <= 0 or s == par:
		return
	var mark := StyleBoxFlat.new()
	mark.anti_aliasing = true
	mark.corner_detail = 12
	var d := s - par
	var col := TV_UNDER if d < 0 else TV_OVER
	if d < 0:
		mark.set_corner_radius_all(int(CELL.y * 0.5))
	else:
		mark.set_corner_radius_all(3)
	if absi(d) >= 2:
		mark.bg_color = col
	else:
		mark.bg_color = Color(col, 0.0)
		mark.border_color = col
		mark.set_border_width_all(2)
	# Inset so the ring sits round the number with room between cells.
	mark.expand_margin_left = -2.0
	mark.expand_margin_right = -2.0
	mark.expand_margin_top = -1.0
	mark.expand_margin_bottom = -1.0
	l.add_theme_stylebox_override("normal", mark)
	l.add_theme_color_override("font_color", WHITE)


func _cell(text: String, bold: bool, color := INK, left := false) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER
	if paper:
		l.add_theme_color_override("font_color", color)
		l.add_theme_font_size_override("font_size", 18 if bold else 17)
	else:
		# Row names left in white, the hole and par rows quieter, totals
		# in gold, scores in big condensed numbers.
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(0 if left else CELL.x, CELL.y)
		l.add_theme_font_override("font", GlassTheme.display_font(700 if bold or not left else 600))
		var tv := WHITE
		l.text = text.to_upper()
		if left:
			tv = DIM if _quiet else WHITE
			l.custom_minimum_size.x = 96.0
		elif _quiet:
			tv = DIM
		elif bold:
			tv = GOLD
		l.add_theme_color_override("font_color", tv)
		l.add_theme_font_size_override("font_size", 16 if _quiet else (20 if not left else 18))
	_grid.add_child(l)
	return l
