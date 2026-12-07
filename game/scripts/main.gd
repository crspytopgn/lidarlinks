class_name GolfRound
extends Node3D
## One round of golf: aim, swing, watch the ball, hole out, next hole.
## Up to four players share the round (hot seat): everyone tees off in order
## of the honour, then whoever is furthest from the hole plays next. The game
## mode (RoundSetup, RoundScoring) decides what the cards mean. Any player can
## be a computer golfer (ComputerGolfer), which plans through the same
## ShotModel and swings with the mistakes of its level.
##
## Courses, objects, the golfer and sounds come from AssetProviders
## (placeholders until the decoders land) and the ball physics from a
## ShotModel, so none of them is wired in here.

## REMOTE: an online round waits for another player's shot or drop.
enum State { AIM, SWING, FLIGHT, SHOT_RESULT, HOLE_DONE, ROUND_DONE, COMPUTER, DROP, DRIVE, REMOTE, STRIKE }

const YARDS_PER_METRE := 1.0936
const FEET_PER_METRE := 3.2808
const MAX_STROKES := 10  ## pick up after this many on a hole
const FEET_IN_SAND := 0.03  ## metres a golfer works his feet into a bunker
const CHIP_RANGE_M := ComputerGolfer.CHIP_RANGE_M  ## the game picks a Chip within 100 ft of the hole
const CLOUD_SHADOW := 0.32  ## how much light a passing cloud's shadow takes
const AIM_RATE_DEG := 25.0  ## per second, holding left or right
const PUTT_AIM_RATE_DEG := 6.0
const RESULT_PAUSE := 2.5
## Quick pace's pause after a putt that stays out (Space or a click still
## goes on at once): the ball has stopped, the next putt is all there is.
const QUICK_PUTT_PAUSE := 1.0
## Quick pace: the pause after a full shot or chip comes to rest (Classic
## keeps RESULT_PAUSE). A click still skips it.
const QUICK_RESULT_PAUSE := 1.4
## Seconds into the flight the swing meter stays up to show the swing.
const METER_LINGER_S := 1.5
## A putt missed from inside this many metres (8 ft) gets a slump.
const SLUMP_PUTT := 2.5
const COMPUTER_HOLE_PAUSE := 4.0  ## between holes when nobody is at the keyboard
const HINT_AIM := "Left/Right or right-drag: aim (Shift: fine), right-click: aim there    Up/Down: club    Q/E/W/S or click the ball: spin    %s    Y: view target    D: drop    Tab: scorecard    I: details%s    Esc: menu"
## The object viewer needs the game folder, which browsers can't read.
const HINT_OBJECTS := "    O: objects"
const HINT_AIM_METER := "3-click swing: Space or click    K: use the mouse swing"
const HINT_AIM_MOUSE := "Mouse swing: hold the left button, pull back, push forward    Space: 3-click    K: use 3-click"
const HINT_PRACTICE := "Left/Right: aim (Shift: fine)    %s    V: read    N: new spot    [ ]: distance    L: slope    P: drill    T: next cup    H: next green    Esc: menu"
const HINT_FREE_DROP := "    F: free drop"
const HINT_DROP := "%s: option    Arrows: move the ball (Shift: fine, Page Down: back 10 m)    Space or click: drop here"
const HINT_DROP_CANCEL := "    Backspace: cancel"
## Courses don't say which water is a lateral (red) hazard, so every water
## hazard offers lateral relief; the Rules of Golf let a course mark them all
## red.
const LATERAL_WATER := true
const HINT_SWING := "Click or Space    1: start    2: set power    3: on the white line for a straight shot"
const HINT_MOUSE_SWING := "Keep holding: pull the mouse back, then push it forward briskly and straight"
const HINT_AIM_TOUCH := "Swing button: tap for the meter, or drag down from it then flick up    Tap the course: turn the aim there    Buttons: menu, club, aim"
const HINT_TOUCH_SWING := "Keep your finger down: drag it back, then flick it up briskly and straight"
const HINT_AIM_PAD := "    Pad: right stick swing, A meter, D-pad club, LB fine aim, Y view target"
const HINT_STICK_SWING := "Right stick: pull it back, then push it forward briskly and straight    B: call it off"
const HINT_COMPUTER := "%s is playing    Space or click: hurry up    Tab: scorecard"
const HINT_DRIVE := "Up/Down or W/S: drive    Left/Right or A/D: steer    Space or click: skip to the ball    %s to go"
const HINT_DRIVE_TOUCH := "Hold and drag up to drive, down to reverse, sideways to steer    Tap: skip to the ball    %s to go"
const DRIVE_STICK_PX := 90.0  ## a drag this far is full pedal or full lock
const DRIVE_TAP_PX := 14.0  ## a touch that moves less than this is a tap
const DRIVE_MIN_M := 40.0  ## closer than this, the player walks
const DRIVE_ARRIVE_M := 14.0  ## stopped this close, they get out and play
const DRIVE_ARRIVE_GREEN_M := 40.0  ## the cart stays off the green
const HINT_WAIT := "Space or click: continue    R: replay    Tab: scorecard"
const HINT_REMOTE := "%s is playing    Tab: scorecard"
const HINT_DONE := "Space or click: play again    X: copy result code    M: main menu    Esc: menu"
const HINT_CAREER_DONE := "Space or click: back to your career    X: copy result code    Esc: menu"
const HINT_TOURNAMENT_DONE := "Space or click: back to the tournament    X: copy result code    Esc: menu"
const MENU_SCENE := "res://scenes/boot.tscn"
## Broadcast replays: slow motion near the landing and the cup.
const REPLAY_SLOW := 0.35
const REPLAY_SLOW_SPAN := 0.9  ## seconds either side of the landing
const REPLAY_HOLD := 1.0  ## seconds held on the final picture
## Approach shots landing this close to the pin get the pin camera picture.
const PIP_RANGE := 50.0
const AUTO_REPLAY_DELAY := 1.4


## One player's ball on the current hole.
## In scramble and alternate shot a team shares one: its first member's, and
## the partners' own balls sit out the hole.
class PlayerBall:
	var at := Vector3.ZERO
	var strokes := 0
	var holed := false
	var picked_up := false
	var marker: MeshInstance3D
	var inactive := false  ## a partner's ball in a shared-ball mode
	## Who plays this ball: the player, or the team in a shared-ball mode.
	var members: Array[int] = []
	var shots := 0  ## swings on this hole, for alternate shot's turns
	## Scramble: members who have hit from here this round of shots, and the
	## best of their shots so far ({at, add, score, by}).
	var round_turn := 0
	var round_best := {}
	## This hole's stats: tee shot on the fairway (-1 on a par 3), green in
	## regulation, putts.
	var fairway := -1
	var gir := false
	var putts := 0

	func done() -> bool:
		return holed or picked_up or inactive

## Course to load; empty plays the placeholder course.
@export var course_path := ""
## Set by the boot screen's course picker before it opens this scene.
static var chosen_course := ""
## Set by the round setup menu; null plays one player, stroke play, on
## `course_path` or `chosen_course`.
static var setup: RoundSetup
## Seeds the wind; 0 gives different conditions each round. Tests set it so
## their rounds play the same way every run.
static var wind_seed := 0
## Keep finished rounds in RoundRecord.folder.
static var record_rounds := true
## A saved round to carry on with (SavedRound.load_state); start_round uses it
## once and clears it.
static var resume := {}
## An online round for the next GolfRound to play (the lobby sets it).
static var next_online: OnlineRound

var state: State = State.AIM
var course: CourseData
## The holes being played, in order (all of the course, or a nine).
var holes: Array[HoleData] = []
var hole: HoleData
var hole_index := 0
var round_setup: RoundSetup
## A Career round's title ("Kauri Classic, round 2") and the event
## leaderboard before it, for the ticker; empty otherwise.
var _career_title := ""
var _career_board: Array[String] = []
var scoring: RoundScoring
var players: Array[PlayerBall] = []
## Each player's computer golfer, or null for a person.
var opponents: Array[ComputerGolfer] = []
## The tournament this round is part of (RoundSetup.tournament), or null.
var _tournament: Tournament = null
var current := 0  ## whose ball is being played
var shooter := 0  ## who is hitting it (a partner, in a shared-ball mode)
## The last person to play, for the hot-seat hand-over; -1 at the start.
var _last_human := -1
## The ball each player plays: their own, or their team's in a shared-ball mode.
var ball_of: Array[int] = []
## Each player's stats over the holes finished so far (PlayerProfiles.STATS).
var round_stats: Array[Dictionary] = []
var honour: Array[int] = []  ## tee-off order for this hole
## The current player's card.
var card: Scorecard
var clubs: Array[Club] = []
var club_index := 0
var strokes := 0
var ball_at := Vector3.ZERO
var lie: int = Surface.Type.TEE
var aim_deg := 0.0
## Draw, fade, high or low for the next shot (Links 2003's shot setup).
var shape := ShotShape.new()
## The practice range (RoundSetup.practice): the launch monitor and the
## session's shots.
var monitor_panel: LaunchMonitorPanel = null
## The range's target game (RoundSetup.target_game), or null.
var range_game: RangeGame = null
var practice_session := LaunchMonitor.Session.new()
var shot: ShotResult
var shot_from := Vector3.ZERO
var shot_time := 0.0
var result_timer := 0.0
var _drive_noted := {}  ## seat -> a personal-best drive already noted this round
var _crowd_built := false  ## the gallery's "ooh" has played for this shot
var _land_time := INF  ## when the ball first lands; INF once the sound has played
## One line per shot on the current hole (who, club, lie, distances and
## outcome), for the tests and for tuning.
var shot_log := PackedStringArray()
var _computer_timer := 0.0
var _computer_ready := false  ## the computer has its plan and is addressing the ball
var _computer_backswing := false
## The shot is a Chip (Links 2003's shot type): picked as the game does it,
## within 100 ft of the hole off the green and out of sand. Chips swing on
## their own meter and take their own power.
var _chip := false
## What the computer golfer planned, added to its next shot_log line.
var _cpu_plan_note := ""
## F1: keep the key hints up in the Broadcast and Tour presentations.
var _show_controls := false
## What is driving the mouse swing: the mouse, a finger or a thumbstick.
enum SwingInput { MOUSE, TOUCH, STICK }
var _swing_input := SwingInput.MOUSE
## The game pad was the last thing used (so the first-time guide shows the
## stick swing rather than the mouse's).
var _pad_last := false
## SwingGuide.seen for each way of swinging, read once.
var _guide_seen: Array[bool] = [false, false, false]
## A touch or stick swing's movement turned into the mouse's (AnalogSwing).
var _analog: AnalogSwing.Tracker = null
## The finger that touched down while aiming (-1 none) and where.
var _touch_index := -1
## Driving the buggy by touch: the finger, where it went down, and the stick it makes.
var _drive_touch := -1
var _drive_touch_from := Vector2.ZERO
var _drive_touch_moved := false
var _drive_stick := Vector2.ZERO
## The shot read-outs put away while driving, to show again after.
var _drive_hidden: Array[CanvasItem] = []
var _touch_from := Vector2.ZERO
## A finger down on the course while aiming (index, -1 for none): it aims
## there only when it lifts as a tap (TOUCH_AIM_TAP_PX, TOUCH_AIM_TAP_MS).
var _aim_tap_index := -1
var _aim_tap_from := Vector2.ZERO
var _aim_tap_ms := 0
var _aim_tap_moved := 0.0
## A tap aims only if the finger moved less than this (screen pixels) and
## lifted within this many ms: a thumb resting on the glass, the start of a
## swipe or a pinch, or a press held to look, re-aimed the shot and swapped
## the driver for a lob wedge (Michael's iPhone, 2026-12-05).
const TOUCH_AIM_TAP_PX := 24.0
const TOUCH_AIM_TAP_MS := 450
## That finger's touch started the PowerStroke meter; dragging it back
## instead turns the meter off and swings with the swipe.
var _touch_started_meter := false
## When a finger last touched the screen (Time msec). The mouse clicks the
## engine and the browser make up from a touch arrive just after it.
var _touch_ms := -100000
## Mouse clicks this soon after a touch are taken as made up from it.
const TOUCH_MOUSE_IGNORE_MS := 800
## On a touch screen the swing starts only from the Swing button, and only
## this long after the shot is set up, so the tap that moved the game on to
## it (or a second, impatient one) can't start the meter by accident.
const TOUCH_SWING_READY_MS := 700
## The aim may move this far (degrees) before the gallery steps out of the
## new line of play.
const GALLERY_RECLEAR_DEG := 6.0
## Terrain occlusion (TerrainOcclusion): how often the hidden check runs,
## how far the camera must have moved to run it again, how close a thing
## must be to never hide, and how tall a tree batch is judged. The check
## itself is a few dozen height samples per batch, so it runs at most
## twice a second and only once the camera has moved — and a sweep is
## spread over frames at OCCLUSION_BUDGET_MS, so a hole's few hundred
## batches never stall one frame the way they did (120 to 400 ms).
const OCCLUSION_INTERVAL_S := 0.5
const OCCLUSION_MOVE_M := 8.0
const OCCLUSION_MIN_DIST_M := 60.0
const OCCLUSION_TREE_HEIGHT_M := 20.0
const OCCLUSION_BUDGET_MS := 4.0
var _aim_ready_ms := 0
var _gallery_aim := 1000.0
## A shot's flight can't be skipped this early, so the tap or click that
## struck the ball (or a made-up copy of it) doesn't skip straight to the
## landing.
const FLIGHT_SKIP_GRACE_S := 0.8
## The right stick as the last motion events left it, and its pad.
var _stick_raw := Vector2.ZERO
var _stick_device := -1
## A new stick swing waits for the stick to come back to rest first.
var _stick_armed := true
## The game's swing-help count per player (the mouse swing's help option).
var _swing_help: Array[LinksMouse.Help] = []
## Taking a drop (State.DROP): the DropRules.Reason, -1 when not dropping.
var _drop_reason := -1
var _drop_zones: Array[DropRules.Zone] = []
var _drop_choice := 0
var _drop_spot := Vector3.ZERO
var _drop_from := Vector3.ZERO  ## where the ball was, to cancel
var _drop_note := ""  ## why the last move was refused
var _drop_pending := false  ## the ball is in the water; drop before play moves on
var _water_entry := Vector3.ZERO

var shot_model: ShotModel
var wind: Wind
var _flag_motion := FlagMotion.new()  ## the pin flag's eased wind and ripple
## The round's weather (RoundWeather.fine() with Weather set to Always
## fine), its rain round the camera, and whether its wind set the round's
## Wind level (so a change to the Wind setting leaves it be).
var weather: RoundWeather
var rain_fx: RainFx
var _weather_wind := false
var _live_weather: LiveWeather
var sounds: SoundBank
var hud: Hud
var camera: RoundCamera
var ball: MeshInstance3D
var trail: MeshInstance3D
var aim_marker: MeshInstance3D
const AIM_FLAT := 0.1  ## height of the aim ring over its width
const AIM_LIFT := 0.03  ## metres the ring floats above the grass
const PUTT_AIM_LIFT := 0.01  ## the sim putt ring's, on the short green
## The aim ring's look. Classic Links keeps the game's bold yellow ring, a
## fifth of its radius wide, and a 50 cm hoop over the cup on putts. The
## Broadcast and Tour presentations draw it as a sim does (PGA Tour 2K25,
## TV aim graphics): a thin, see-through white line on the grass, and on
## putts a small ring that just rims the 10.8 cm cup instead of hiding it.
## Keys: colour, inner (inner radius over outer) and putt (the putt ring's
## radius, metres); full shots keep their size (_update_aim_marker).
const AIM_STYLE_CLASSIC := {"colour": Color(1.0, 0.9, 0.2, 0.75), "inner": 0.8, "putt_inner": 0.8, "putt": 0.25}
const AIM_STYLE_SIM := {"colour": Color(1.0, 1.0, 1.0, 0.5), "inner": 0.92, "putt_inner": 0.8, "putt": 0.09}
var _aim_ring: TorusMesh
var _aim_mat: StandardMaterial3D
var drop_marker: MeshInstance3D  ## the edge of the drop zone
var golfer: GolferRig  ## the golfer playing now: one of _golfers
## Each player's golfer this hole; players who look the same share one.
var _golfers: Array[GolferRig] = []
## Each player's look (PlayerLook), or null to use the game's own golfer.
var _looks: Array = []
var hole_root: Node3D
## The ground built for the course's terrain (DesignedTerrain only): the
## chunks, paths, water, rocks and plants are the same every hole, so a
## hole change keeps this node and only the distant trees are re-sorted
## (DesignedTerrain.refresh_distant_trees). Null when the terrain is not
## a DesignedTerrain, or until the first hole builds it; the terrain it
## was built for guards the reuse, so a new course or practice ground
## rebuilds from scratch.
var _terrain_visual: Node3D = null
var _terrain_visual_for: CourseTerrain = null
## The golfers, kept between holes by look (and the photo-golfer wrap):
## creating one bakes its meshes, so a hole change re-parents them to
## the new hole instead of dressing the same players again. The look's
## key is the cache key; a look edited mid-round (player creator) misses
## and is built fresh.
var _golfer_rigs := {}
var marks: CourseMarks  ## divots, pitch marks and sand craters on this hole
var graphics: GraphicsSettings
var scenery: Scenery
var settings_panel: SettingsPanel
var pause_menu: PauseMenu
var photo_mode: PhotoMode
var look_check: LookCheck
## The time of day the settings had before photo mode changed it.
var _time_before_photo := -1
var ambience: CourseAmbience
var free_ambience: FreeAmbience  ## for courses with no sounds of their own
var voice: GolferVoice
## Golfer voice lines still to come during the shot playing now.
var _voice_flight := ""
var _voice_flight_at := INF
var _voice_landing := ""
var post: PostProcess
## The course's picture was taken (or wasn't needed) this round.
var _picture_taken := false
var caddie: Caddie  ## Settings > Caddie; null when off
## The caddie's read when the caddie figure is off (CaddieAdvice), and its card.
var _advice: CaddieAdvice
var advice_note: CaddieNote
var buggy: GolfBuggy  ## Settings > Golf buggy; null when off
var stand_bag: StandBag  ## the player's bag, standing behind the golfer
var _bag_for := Vector3.INF  ## the ball the bag was set down for
var _drive_to := -1  ## the ball the buggy is driving to
var dynamic_resolution: DynamicResolution
var frame_watch: FrameWatch
var grass: GrassField
var fescue: FescueField  ## tall fescue on the deep rough, further out
var debris: DebrisField  ## litter, logs and stumps under tree lines (private pack)
var plants: ScannedPlants  ## real scanned plants round the tee and green (private pack)

var _trail_mesh := ImmediateMesh.new()
## Broadcast presentation pieces (GraphicsSettings.presentation).
var broadcast := false
## Who Broadcast's name strip last showed (_begin_turn).
var _lower_third_for := -1
var gallery: Gallery  ## the ropes, crowd and grandstand (Broadcast only)
## Things the terrain can hide from the camera this hole: {node, height,
## reach} — tree batches tagged with their cell reach, placed objects
## with their height (see _register_occludables). The camera the last
## check ran from, and the time until the next one. A sweep in progress
## keeps its place (_occlusion_index) and the eye it started from
## (_occlusion_eye), so the batches are judged a budget at a time over
## frames instead of all at once.
var _occludables: Array = []
var _occlusion_camera := Vector3.INF
var _occlusion_timer := 0.0
var _occlusion_index := 0
var _occlusion_eye := Vector3.ZERO
var tracer: BallTracer
var green_grid: GreenGrid
## The Tour presentation (GraphicsSettings.Presentation.TOUR): the tour
## graphics package on top of Broadcast.
var tour := false
var driving_zone: DrivingZone
var putt_read: PuttRead
var _tour_map: HoleMap
var _tour_dots: Array = []  ## [where a shot finished, player] this hole
var _putt := {}
var _putt_from := Vector3.INF
var grid_on := true
## Green reading and the practice green (GreenRead, PuttingPractice).
var breakline: BreaklineIndicator
var assistant: PuttRead  ## Links 2003's Putting Assistant
var _assist := {}
var _assist_from := Vector3.INF
## The putting meter in use (PuttMeterScale): one of Quick pace's fixed
## meters in feet, or the bare meter (Classic, the mouse swing, and
## wherever the meter shows no distances).
var _putt_meter := PuttMeterScale.bare()
## The full-swing and chip meter's carry scale (SwingMeter.yards), worked
## out a sample a frame: what it is for, and the samples still to do.
var _yard_key := []
var _yard_job := PackedFloat32Array()
var _yard_done := PackedFloat32Array()
## Carry scales already worked out, by _yard_cache_key(): switching back to
## a club and lie used before restores the scale at once instead of
## simulating the five samples again, one frame at a time.
var _yard_cache := {}
## The cache key of the job now running, so a model or green change
## mid-job does not file its samples under the wrong key.
var _yard_job_key := []
var read_view := 0  ## GreenRead.View
## "View target": the camera out over where the shot is aimed (Y, pad Y, or
## the HUD button), stepped in place of the round camera while it is busy.
var _target_view := TargetView.new()
## The Green Analyzer's free camera (GreenRead.orbit_*): which read view
## it was moved in (-1 none), its yaw, pitch and distance, the point it
## circles, and the drag in progress (mouse or finger, -2 none).
var _orbit_view := -1
var _orbit := Vector3.ZERO
var _orbit_pivot := Vector3.ZERO
var _orbit_drag := -2
var _orbit_fingers := {}
var _orbit_pinch := 0.0
## Degrees of turn per pixel dragged.
const ORBIT_DEG_PER_PX := 0.25
## Right-drag aiming (_click_aim_input): held, how far it has moved before
## it turns the aim, and where it was pressed.
var _aim_drag := false
var _aim_drag_px := 0.0
var _aim_drag_from := Vector2.ZERO
var practice: PuttingPractice  ## the putting green (RoundSetup.putting); null otherwise
var practice_cups: PracticeCups
var _chip_count := 0  ## balls chipped so far (RoundSetup.chipping), for the next spot
var putting_panel: PuttingPanel
var _home_pins := {}  ## HoleData -> its own pin, while practising
var _replaying := false
var _cloud_offset := Vector2.ZERO  ## metres the cloud shadows have drifted
var _replay_time := 0.0
var _replay_count := 0
var _ball_was_visible := true
var _shot_from_pin := 0.0
var _replay_delay := -1.0  ## counts down to an automatic replay
var _pip := false
var _commentary_rng := RandomNumberGenerator.new()
var _ball_base := Vector3.ZERO  ## bottom of the ball, as the physics sees it
var _strike_sound := {}  ## the last shot's club, lie and power, for its replay
## Seconds left before the ball leaves the club (GolferRig.impact_delay): the
## flight or replay holds the ball and the strike sound until the club gets
## there.
var _launch_wait := 0.0
## Every random draw in the round comes from this (wind_seed, or a new seed).
var round_seed := 1
## The round's shots and drops, so it can be played again and checked
## (RoundReplay, docs/online-play.md).
var record: RoundRecord
var _holes_started := 0
## The PowerStroke mouse stroke for the shot being played, or null (play_shot
## uses it once).
var _mouse_stroke: LinksMouse.Stroke = null
## The swing help count before that stroke.
var _mouse_help: LinksMouse.Help = null
## The online round this game is part of, or null (OnlineRound).
var online: OnlineRound
## Another player's shot being played here, to check against theirs.
var _incoming: ShotRecord = null
## When the person last touched a key, the mouse, the screen or a pad
## (msec ticks): the play-time clock stops after PlayerStats.IDLE_S without.
var _last_input_ms := Time.get_ticks_msec()
## Whether the play-time clock ran last frame: when it stops, PlayCount
## reports the total so far.
var _clock_ran := false


func _exit_tree() -> void:
	PlayCount.flush()
	PlayerStats.write_summary()
	# Physics still running on worker threads (BackgroundWork: the strike,
	# plans, shot reads) must end before the game can quit.
	BackgroundWork.wait_all()
	Gallery.free_spare_people()
	# The hole-change caches hold nodes the scene tree owns; drop the
	# references so a later round rebuilds rather than reusing a freed one.
	_golfer_rigs.clear()
	_terrain_visual = null
	_terrain_visual_for = null


func _ready() -> void:
	AssetProviders.ensure_defaults()
	shot_model = AssetProviders.shot_model
	clubs = Club.standard_set()
	FrameBenchmark.prepare()
	graphics = GraphicsSettings.load_saved()
	Glass.allow_blur = graphics.quality != GraphicsSettings.Quality.LOW
	GlassTheme.install()
	_build_world()
	_apply_graphics()
	if FrameBenchmark.wanted():
		add_child(FrameBenchmark.new(self))
	sounds = AssetProviders.create_sound_bank()
	add_child(sounds)
	var assets := AssetProviders.golfer_assets
	voice = GolferVoice.from_game_folder((assets as LinksGolferAssets).archive_path() if assets is LinksGolferAssets else "")
	if voice != null:
		add_child(voice)
		voice.spoke.connect(_caption_voice)
	var menu_sounds := MenuSounds.from_game_folder(false)
	if menu_sounds != null:
		add_child(menu_sounds)
	hud.meter.backswing_started.connect(_on_backswing_started)
	hud.meter.swing_finished.connect(_on_swing_finished)
	hud.mouse_swing.backswing_started.connect(_on_backswing_started)
	hud.mouse_swing.stroke_finished.connect(_on_mouse_stroke)
	hud.mouse_swing.stroke_cancelled.connect(_on_mouse_stroke_cancelled)
	for k in _guide_seen.size():
		_guide_seen[k] = SwingGuide.seen(k as SwingGuide.Kind)
	hud.swing_guide.dismissed.connect(_on_swing_guide_done)
	hud.touch_pad.club_pressed.connect(_change_club)
	hud.touch_pad.menu_pressed.connect(_escape)
	hud.target_button.pressed.connect(_toggle_target_view)
	hud.spin.spin_picked.connect(_pick_spin)
	hud.spin.backspin_picked.connect(_pick_backspin)
	if online == null:
		online = next_online
	next_online = null
	# Behind a loading card (SceneFade), the slowest parts are done a piece a
	# frame first, so the card can say what is happening and the browser
	# never sees a page stuck for many seconds.
	var carded := SceneFade.holding(get_tree())
	if carded:
		await _warm_up()
	start_round()
	if carded:
		_reveal_when_drawn()
	# Once the round has drawn for a few seconds, later loads skip the
	# first-start note about preparing the graphics.
	get_tree().create_timer(4.0).timeout.connect(SceneFade.mark_warm)


## The course read ahead by _warm_up(), and its path.
var _warm_course: CourseData
var _warm_path := ""


## The course at `path`: the one _warm_up() read, the first time.
func _load_course(path: String) -> CourseData:
	if _warm_course != null and _warm_path == path:
		var c := _warm_course
		_warm_course = null
		return c
	return AssetProviders.load_course(path)


## Frame time the warm-up spends before letting the loading card draw.
const WARM_STEP_MS := 50


## Reads the course and builds what the first hole needs most (the ground's
## meshes, the gallery's people) a piece at a time behind the loading card,
## saying what it is doing, before start_round() uses them. The round's own
## nodes are paused meanwhile, as there is no hole yet.
func _warm_up() -> void:
	var tree := get_tree()
	process_mode = Node.PROCESS_MODE_DISABLED
	SceneFade.status(tree, "Reading the course...")
	await tree.process_frame
	await tree.process_frame
	var s := setup if setup != null else RoundSetup.single(course_path if not course_path.is_empty() else chosen_course)
	if not s.facility:
		_warm_path = course_path if not course_path.is_empty() else s.course_path
		_warm_course = AssetProviders.load_course(_warm_path)
	if _warm_course != null and not _warm_course.holes.is_empty():
		var order := s.hole_indices(_warm_course.holes.size())
		var first := _warm_course.holes[clampi(order[0] if not order.is_empty() else 0, 0, _warm_course.holes.size() - 1)]
		if broadcast and _warm_course.tournament and graphics.quality > GraphicsSettings.Quality.LOW:
			# The crowd cards' people bake over the frames the ground takes
			# to shape (or come from the copy kept by an earlier round),
			# rather than after, while the loading card waits.
			CrowdImpostors.prepare()
		if first.terrain is DesignedTerrain:
			var ground := first.terrain as DesignedTerrain
			var n := ground.chunk_count()
			var t0 := Time.get_ticks_msec()
			for cj in n.y:
				for ci in n.x:
					ground.chunk_mesh(Vector2i(ci, cj))
					if Time.get_ticks_msec() - t0 >= WARM_STEP_MS:
						SceneFade.status(tree, "Shaping the ground...", float(cj * n.x + ci + 1) / (n.x * n.y))
						await tree.process_frame
						t0 = Time.get_ticks_msec()
		if broadcast and _warm_course.tournament and graphics.quality > GraphicsSettings.Quality.LOW:
			var want: int = Gallery.CROWD_BY_QUALITY[graphics.quality]
			var k := 0
			while Gallery.add_spare_person(want, 7919 * (k + 1)):
				k += 1
				SceneFade.status(tree, "Bringing out the gallery...", float(Gallery.spare_count()) / want)
				await tree.process_frame
	SceneFade.status(tree, "Setting up the first hole...")
	await tree.process_frame
	process_mode = Node.PROCESS_MODE_INHERIT


## Longest the loading card waits for the crowd cards' people to bake.
const CROWD_BAKE_WAIT_S := 15.0


## Keeps the loading card up while the first frames draw (the graphics
## driver builds each shader the first time it is drawn, which in a
## browser on Windows can take a while), then lets it go and starts the
## hole's flyover from the beginning, as it played unseen behind the card.
func _reveal_when_drawn() -> void:
	var tree := get_tree()
	SceneFade.status(tree, "Preparing the graphics for this device...")
	for i in 4:
		await tree.process_frame
	await _warm_shaders(tree)
	# The crowd cards draw flat silhouettes until their people are baked
	# (CrowdImpostors, a few dozen frames and a matte of each shot): wait
	# for it here, so a round never opens on paper cut-outs beside the tee
	# and the bake's work never hitches the flyover.
	var since := Time.get_ticks_msec()
	while CrowdImpostors.baking() and Time.get_ticks_msec() - since < CROWD_BAKE_WAIT_S * 1000.0:
		SceneFade.status(tree, "Bringing out the gallery...")
		await tree.process_frame
	SceneFade.release(tree)
	if LoadTimes.on_screen() and not LoadTimes.summary.is_empty():
		hud.show_message(LoadTimes.summary, 20.0)
	if hole != null and camera.flying():
		camera.start_flyover(hole)


## Behind the loading card, a hidden camera looks all round the tee and at
## the green, a frame each, so the graphics driver builds the shaders of
## everything the hole shows now rather than the first time each comes
## into view in play, where every new one is a hitch (seconds on some
## Windows browsers, which translate every shader for Direct3D).
func _warm_shaders(tree: SceneTree) -> void:
	var live := get_viewport().get_camera_3d()
	if live == null or hole == null:
		return
	var eye := Camera3D.new()
	eye.fov = live.fov
	eye.near = live.near
	eye.far = live.far
	add_child(eye)
	var views: Array = []
	var from := live.global_position
	for k in 8:
		var yaw := TAU * k / 8.0
		views.append([from, from + Vector3(sin(yaw), -0.2, cos(yaw))])
	views.append([hole.pin + Vector3(0.0, 30.0, -25.0), hole.pin])
	views.append([hole.pin + Vector3(12.0, 4.0, 12.0), hole.pin])
	eye.make_current()
	for i in views.size():
		SceneFade.status(tree, "Preparing the graphics for this device...", float(i + 1) / views.size())
		eye.look_at_from_position(views[i][0], views[i][1])
		await tree.process_frame
	if is_instance_valid(live):
		live.make_current()
	eye.queue_free()


func start_round() -> void:
	_stop_replay()
	_picture_taken = false
	round_setup = setup
	if round_setup == null:
		round_setup = RoundSetup.single(course_path if not course_path.is_empty() else chosen_course)
	if course_path.is_empty():
		course_path = round_setup.course_path
	# The practice ground is built in, whatever course was picked.
	course = PracticeGround.new().load_course(PracticeGround.PATH) if round_setup.facility \
			else _load_course(course_path)
	round_setup.course_name = course.course_name
	if resume.is_empty():
		var kind := "round"
		if round_setup.facility or round_setup.practice or round_setup.putting:
			kind = "putting" if round_setup.putting else "range"
		PlayerStats.note_round_start(course.course_name, kind)
	if PlayCount.notice_once():
		get_tree().create_timer(4.0).timeout.connect(func() -> void: hud.show_message(PlayCount.NOTICE, 9.0))
	ScannedSurfaces.use_course(course)  # local cart paths and wood (private pack)
	if round_setup.putting:
		round_setup.trim_for_practice()
	round_seed = wind_seed if wind_seed != 0 else (randi() & 0x7fffffff) | 1
	# A friend's round: the same wind, shot for shot.
	if round_setup.round_seed != 0:
		round_seed = round_setup.round_seed
	var versus := round_setup.challenge
	if versus != null:
		round_seed = versus.round_seed
	practice = PuttingPractice.new(round_seed) if round_setup.putting else null
	for h: HoleData in _home_pins:
		h.pin = _home_pins[h]  # the last practice moved them
	_home_pins.clear()
	holes.clear()
	if round_setup.pin_seed == 0 or resume.is_empty():
		round_setup.pin_seed = round_seed
	var pars: Array[int] = []
	var numbers: Array[int] = []
	var stroke_index: Array[int] = []
	var indices := round_setup.hole_indices(course.holes.size())
	if round_setup.facility:
		indices = [PracticeGround.RANGE if round_setup.practice else PracticeGround.PUTTING_GREEN]
	for i in indices:
		var h := course.holes[i]
		if h.tees.size() > 1:
			h.tee = h.tees[round_setup.tee_index(h.tees.size())]
		h.pin = RoundSetup.pick_pin(h, round_setup.pins if versus == null else versus.pins, round_setup.pin_seed)
		holes.append(h)
		pars.append(h.par)
		numbers.append(h.number)
		stroke_index.append(h.stroke_index)
	scoring = RoundScoring.new(round_setup, pars, numbers, stroke_index)
	_career_title = ""
	_career_board.clear()
	if not round_setup.career.is_empty():
		var c := Career.load_saved()
		if c != null and c.round_id() == round_setup.career:
			_career_title = "%s, round %d" % [c.schedule[c.event].name, c.rounds_played() + 1]
			if c.rounds_played() > 0:
				_career_board.append("AFTER ROUND %d" % c.rounds_played())
				for line in c.leaderboard_lines(5):
					_career_board.append(line.to_upper())
	_tournament = null
	if not round_setup.tournament.is_empty():
		var t := Tournament.load_saved()
		if t != null and t.begin_round(round_setup.tournament, pars, stroke_index):
			_tournament = t
			_career_title = "%s, %s" % [t.title, t.next_text().get_slice(".", 0) if t.format == Tournament.Format.MATCH else ("final round" if t.final_round() else "round %d" % (t.rounds_played() + 1))]
			_update_tournament_board(0, 0)
	for p in players:
		if p.marker:
			p.marker.queue_free()
	players.clear()
	opponents.clear()
	honour.clear()
	ball_of.clear()
	var shared := GameModes.shared_ball(round_setup.mode)
	for i in scoring.player_count():
		ball_of.append(scoring.team_members(scoring.teams[i])[0] if shared else i)
	for i in scoring.player_count():
		var cpu: ComputerGolfer = null
		if round_setup.is_computer(i):
			cpu = ComputerGolfer.new(round_setup.computer_level(i), round_seed * 31 + i + 1, round_setup.pro_for(i))
			cpu.classic = graphics.computer_play == GraphicsSettings.ComputerPlay.CLASSIC
			cpu.start_round()
		opponents.append(cpu)
		var p := PlayerBall.new()
		p.marker = _make_ball_mesh()
		p.marker.visible = false
		add_child(p.marker)
		players.append(p)
		if ball_of[i] == i:
			honour.append(i)
	for i in scoring.player_count():
		players[ball_of[i]].members.append(i)
	_choose_looks()
	current = 0
	shooter = 0
	_last_human = -1
	hud.hand_over.close()
	card = scoring.cards[0]
	scenery.set_backdrop(course.horizon, course.sky)
	scenery.set_far_scenery(course)
	# The real land round an epic course is drawn kilometres out.
	camera.far = Landscape.CAMERA_FAR if course.landscape else 3000.0
	if ambience != null:
		ambience.queue_free()
		ambience = null
	if course.read_entry.is_valid():
		ambience = CourseAmbience.create(course.read_entry)
		if ambience != null:
			add_child(ambience)
	if free_ambience != null:
		free_ambience.queue_free()
		free_ambience = null
	if ambience == null:
		free_ambience = FreeAmbience.create(course)
		add_child(free_ambience)
	var wind_level := graphics.wind
	if round_setup.wind_level >= 0:
		wind_level = round_setup.wind_level
	if versus != null:
		wind_level = versus.wind_level
	weather = _draw_weather()
	# The climate's wind plays unless the round has set conditions (its own
	# wind, a friend's code, online).
	_weather_wind = graphics.weather != GraphicsSettings.WeatherMode.FINE and round_setup.wind_level < 0 \
		and versus == null and online == null and round_setup.challenge == null
	if _weather_wind:
		wind_level = weather.wind_level()
	wind = Wind.new(wind_level, round_seed)
	_show_weather()
	_fetch_live_weather()
	_holes_started = 0
	record = RoundRecord.begin(round_setup, round_seed, "links" if OlcoreShotModel.links_of(shot_model) != null else "standard", wind_level)
	# The greens: the round's own conditions, else the player's settings. A
	# friend's round plays theirs. They hold for the whole round.
	record.green_firmness = graphics.green_firmness if round_setup.green_firmness < 0 else round_setup.green_firmness
	record.green_speed = graphics.green_speed if round_setup.green_speed < 0 else round_setup.green_speed
	if versus != null:
		record.green_firmness = versus.green_firmness
		record.green_speed = versus.green_speed
	LinksGround.set_greens(record.green_firmness, record.green_speed)
	_putt_scales.clear()
	record.course_hash = RoundRecord.file_hash(course_path)
	record.course_file = course_path.get_file()
	hud.scorecard.visible = false
	round_stats.clear()
	_drive_noted.clear()
	_undo = {}
	_mulligans_taken.clear()
	for _i in scoring.player_count():
		round_stats.append(PlayerProfiles.empty_stats())
	_setup_practice()
	var saved := {} if round_setup.practice else resume
	resume = {}
	record.resumed = not saved.is_empty()
	if saved.is_empty():
		start_hole(0)
	else:
		_restore(saved)


## Carries on with a saved round: the cards, the honour, then the hole with
## each ball where it lay.
func _restore(saved: Dictionary) -> void:
	var saved_cards: Array = saved.get("cards", [])
	for i in mini(saved_cards.size(), scoring.cards.size()):
		var row: Array = Array(saved_cards[i])
		for h in mini(row.size(), holes.size()):
			scoring.cards[i].record(h, int(row[h]))
	var saved_stats: Array = saved.get("stats", [])
	for i in mini(saved_stats.size(), round_stats.size()):
		var st: Dictionary = saved_stats[i]
		for key: String in round_stats[i]:
			round_stats[i][key] = int(st.get(key, 0))
	var order: Array = Array(saved.get("honour", []))
	var sorted := order.duplicate()
	sorted.sort()
	var expected := honour.duplicate()
	expected.sort()
	if sorted == expected:
		honour.clear()
		for i in order:
			honour.append(int(i))
	start_hole(clampi(int(saved.get("hole", 0)), 0, holes.size() - 1))
	var balls: Array = saved.get("balls", [])
	if balls.size() != players.size():
		return
	for i in players.size():
		var b: Dictionary = balls[i]
		players[i].at = b.get("at", hole.tee)
		players[i].strokes = int(b.get("strokes", 0))
		players[i].holed = b.get("holed", false) == true
		players[i].picked_up = b.get("picked_up", false) == true
		players[i].shots = int(b.get("shots", 0))
		players[i].round_turn = int(b.get("round_turn", 0))
		players[i].round_best = b.get("round_best", {})
		players[i].fairway = int(b.get("fairway", -1))
		players[i].gir = b.get("gir", false) == true
		players[i].putts = int(b.get("putts", 0))
	current = clampi(int(saved.get("current", 0)), 0, players.size() - 1)
	var next := _next_player()
	if next < 0:
		# Saved on the end-of-hole screen: the stats already count the hole.
		_finish_hole(false)
		return
	_begin_turn(next, true)
	hud.show_message("Round resumed: %s to play" % scoring.names[shooter], 2.5)


## Saves where the round stands (SavedRound), so it can be resumed.
func _save_progress() -> void:
	if state == State.ROUND_DONE or practice != null or round_setup.practice or round_setup.play_through:
		return
	var saved_cards: Array = []
	for c in scoring.cards:
		saved_cards.append(PackedInt32Array(c.strokes))
	var balls: Array = []
	for p in players:
		balls.append({"at": p.at, "strokes": p.strokes, "holed": p.holed, "picked_up": p.picked_up,
			"shots": p.shots, "round_turn": p.round_turn, "round_best": p.round_best,
			"fairway": p.fairway, "gir": p.gir, "putts": p.putts})
	SavedRound.save(round_setup, {
		"hole": hole_index, "number": hole.number, "current": current,
		"honour": PackedInt32Array(honour), "cards": saved_cards, "balls": balls,
		"stats": round_stats,
	})


## The object and course viewers (O, C) come back to a new round scene, so
## the round is carried over as if resumed. Only between shots: a shot in
## the air would be lost.
func _visit(scene: String) -> void:
	if round_setup.practice:
		return
	if not (state == State.AIM or state == State.HOLE_DONE or state == State.ROUND_DONE):
		return
	prepare_return()
	SceneFade.change_scene(get_tree(), scene)


## Saves the round and keeps it to carry on with when this scene opens again.
func prepare_return() -> void:
	_save_progress()
	resume = SavedRound.load_state() if state != State.ROUND_DONE else {}


func _round_name() -> String:
	if not _career_title.is_empty():
		return _career_title
	var title := course.course_name
	if holes.size() < course.holes.size():
		title += "  (%s)" % RoundSetup.HOLES_NAMES[round_setup.holes].to_lower()
	if scoring.player_count() > 1 or round_setup.mode != GameModes.Mode.STROKE:
		title += "    " + GameModes.MODE_NAMES[round_setup.mode]
	return title


func start_hole(index: int) -> void:
	hole_index = index
	if frame_watch != null:
		frame_watch.restart()  # the new hole's loading isn't the frame rate
	_fold_hints()
	shot_log.clear()
	_undo = {}
	_drop_pending = false
	_drop_reason = -1
	drop_marker.visible = false
	hole = holes[index]
	# Courses that limit each hole to its own ground judge out of bounds by it.
	hole.terrain.hole_number = hole.number
	var practice_spot := Vector3.INF
	if practice != null:
		# The practice green's cups are cut round the hole's own pin; the one
		# being putted to is the pin while practising.
		if not _home_pins.has(hole):
			_home_pins[hole] = hole.pin
		hole.pin = _home_pins[hole]
		practice_spot = practice.setup(hole)
		hole.pin = practice.cup_position()
	if gallery != null and is_instance_valid(gallery):
		gallery.release_people()
	# What the next hole keeps: the golfers (building one bakes its
	# meshes again) and, for a designed course, the terrain's ground.
	# Both are lifted out before the old hole is freed, and put back
	# below; everything else is rebuilt for the hole.
	for key in _golfer_rigs.keys():
		var rig := _golfer_rigs[key] as GolferRig
		if rig == null or not is_instance_valid(rig):
			_golfer_rigs.erase(key)
		elif rig.get_parent() == hole_root:
			hole_root.remove_child(rig)
	var keep_terrain := _terrain_visual != null and is_instance_valid(_terrain_visual) \
			and _terrain_visual_for == hole.terrain and _terrain_visual.get_parent() == hole_root
	if keep_terrain:
		hole_root.remove_child(_terrain_visual)
	elif _terrain_visual != null and is_instance_valid(_terrain_visual) and _terrain_visual.get_parent() == null:
		_terrain_visual.free()
	if hole_root:
		hole_root.queue_free()
	hole_root = Node3D.new()
	hole_root.name = "Hole%d" % hole.number
	add_child(hole_root)
	# Snow lies on the trees' crowns on a snow course (tree_leaves, tree_impostor).
	RenderingServer.global_shader_parameter_set("tree_snow", 1.0 if Biome.of(hole.terrain) == Biome.SNOW else 0.0)
	LoadTimes.phase("Hole: ground")
	if keep_terrain:
		hole_root.add_child(_terrain_visual)
		(hole.terrain as DesignedTerrain).refresh_distant_trees(_terrain_visual)
	else:
		_terrain_visual = null
		_terrain_visual_for = null
		var visual := hole.terrain.build_visual()
		if hole.terrain is DesignedTerrain:
			_terrain_visual = visual
			_terrain_visual_for = hole.terrain
		hole_root.add_child(visual)
	var sun_travel := -scenery.sun.global_transform.basis.z if scenery.sun != null else Vector3(0.0, -1.0, 0.0)
	# No sun (or straight overhead): the conservative default, so nothing
	# is culled on a sun that isn't there to cast with.
	var sun_tan := DesignedTerrain.sun_tan(sun_travel) if scenery.sun != null else 0.35
	LoadTimes.phase("Hole: trees and objects")
	if course.objects != null:
		hole_root.add_child(course.objects.build_visual(hole, sun_tan, graphics.shadow_distance() if graphics != null else 600.0))
	var hole_path := PackedVector2Array([Vector2(hole.tee.x, hole.tee.z)])
	hole_path.append_array(hole.route)
	hole_path.append(Vector2(hole.pin.x, hole.pin.z))
	for o in hole.objects:
		var node := AssetProviders.object_library.instantiate(o.id)
		if node == null:
			continue
		node.position = o.position
		node.rotation_degrees.y = o.yaw_deg
		node.scale = Vector3.ONE * o.scale
		# A placed tree, bush or rock whose shadow cannot reach the line of
		# play casts none: the baked ground shade carries it, and the
		# shadow pass skips it (DesignedTerrain.object_casts_sun_shadow).
		var placed_height := GroundShade.placed_height(o.id) * o.scale
		if placed_height > 0.0:
			node.set_meta("occlusion_height", placed_height)
		if placed_height > 0.0 and not DesignedTerrain.object_casts_sun_shadow(
				CourseObjects.distance_to_path(Vector2(o.position.x, o.position.z), hole_path),
				placed_height, sun_tan,
				graphics.shadow_distance() if graphics != null else 600.0):
			for gi in node.find_children("*", "GeometryInstance3D", true, false):
				(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if node is GeometryInstance3D:
				(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hole_root.add_child(node)
	TreeFactory.batch_impostors(hole_root)
	_register_occludables()
	if hole.terrain is DesignedTerrain and _terrain_visual != null:
		# The desert plants' shadows, like a placed tree's: only the
		# areas near this hole's line of play cast (DesignedTerrain
		# .refresh_plant_shadows). The terrain is kept between holes, so
		# this runs on every hole change, not just when it is built.
		DesignedTerrain.refresh_plant_shadows(_terrain_visual, hole_path, sun_tan, graphics.shadow_distance() if graphics != null else 600.0)
	var on_range := _on_range()
	if practice != null:
		practice_cups = PracticeCups.new()
		hole_root.add_child(practice_cups)
		practice_cups.build(practice.cups, practice.cup)
	elif not on_range:
		_add_flag()
	if on_range:
		hole_root.add_child(RangeDressing.build(hole, graphics.quality if graphics != null else 1, hole.tee))
	else:
		_add_tee_markers()
	# The practice ground has none of a course's furniture or a gallery.
	var dressed := practice == null and not round_setup.facility
	if broadcast and dressed and graphics != null and graphics.quality > GraphicsSettings.Quality.LOW:
		# The course's furniture: tee sign, ball washer, bench, bunker rakes.
		hole_root.add_child(CourseProps.build(hole, _first_leg(), CourseProps.RAKES_BY_QUALITY[graphics.quality], course.course_name))
		# Photoscanned boulders on the banks and in the woods (private pack).
		var rocks := RockField.build(hole, graphics.quality, RockField.setting_of(course), graphics.grass > 0)
		if rocks != null:
			hole_root.add_child(rocks)
		# The course's field walls, where the map has them.
		var walls := StoneWalls.build(hole)
		if walls != null:
			hole_root.add_child(walls)
	if dressed:
		# The clubhouse and the houses round the course, where the map has them.
		var buildings := CourseBuildings.build(hole)
		if buildings != null:
			hole_root.add_child(buildings)
	LoadTimes.phase("Hole: gallery")
	if broadcast and dressed and course.tournament:
		# Tournament dressing: gallery ropes, and a crowd at the tee and green.
		var crowd := Gallery.CROWD_BY_QUALITY[graphics.quality] if graphics != null else 0
		# Grandstands go up where tournaments build them: at par 3s, the last
		# green and about half the other greens, so the gallery behind a
		# green rises in rows instead of reading as one thin line from a low
		# view (Gallery.green_stand).
		var stand := Gallery.green_stand(hole, hole_index == holes.size() - 1)
		gallery = Gallery.build(hole, _first_leg(), crowd, hole.number * 7919, stand, graphics.quality if graphics != null else 0)
		hole_root.add_child(gallery)
		# Its grandstands hide behind a hill like the trees do.
		_register_occludables()
	else:
		gallery = null
	camera.blockers = gallery.camera_blockers if gallery != null else null
	# The stands are solid: the ball bounces off them.
	hole.terrain.hole_obstacles = gallery.camera_blockers if gallery != null else null
	marks = CourseMarks.new()
	hole_root.add_child(marks)
	if on_range:
		RangeDressing.add_divots(marks, hole.terrain, hole.tee, clubs[clubs.size() / 2])
	LoadTimes.phase("Hole: ground shade")
	if scenery.sun != null:
		# The sun moves on through the round with that time of day.
		scenery.set_round_progress(float(index) / maxf(holes.size() - 1, 1))
		GroundShade.bake(hole, course.objects, -scenery.sun.global_transform.basis.z,
				GroundShade.max_pixels_for(graphics.quality if graphics != null else GraphicsSettings.Quality.HIGH))
	LoadTimes.phase("Hole: golfers")
	_make_golfers()
	LoadTimes.phase("Hole: the rest")
	camera.terrain = hole.terrain
	if grass.terrain != hole.terrain:
		grass.setup(hole.terrain, graphics.grass)
	if fescue.terrain != hole.terrain:
		fescue.setup(hole.terrain, graphics.grass)
	if debris.terrain != hole.terrain:
		debris.setup(hole.terrain, graphics.grass, course)
	plants.set_place(course)
	plants.setup(hole, graphics.grass)
	if ambience != null:
		ambience.start_hole(hole.tee)

	wind.start_hole()
	_holes_started += 1
	_update_wind_shaders(-1.0)
	if free_ambience != null:
		free_ambience.start_hole(hole, wind.velocity().length())
		if graphics != null:
			free_ambience.set_time(graphics.time_of_day, float(index) / maxf(holes.size() - 1, 1))
	for i in players.size():
		var p := players[i]
		p.at = hole.tee if practice == null else practice_spot
		if round_setup != null and round_setup.chipping:
			p.at = chip_spot(hole.terrain, hole.pin, hole.tee, hash([round_seed, index, _chip_count]))
		p.strokes = 0
		p.holed = false
		p.picked_up = false
		p.inactive = ball_of[i] != i
		p.shots = 0
		p.round_turn = 0
		p.round_best = {}
		p.fairway = -1
		p.gir = false
		p.putts = 0
		_tint_ball(p.marker, i)
	_clear_trail()
	hud.scorecard.visible = false
	if buggy != null:
		buggy.set_bags(players.size())
		_park_buggy(hole.tee)
	_begin_turn(_next_player(), true)
	var text := "Hole %d    Par %d    %s" % [hole.number, hole.par, Units.long_words(hole.length_m())]
	if practice != null:
		text = "Practice green: hole %d\n%s" % [hole.number, PuttingPractice.drill_help(practice.drill)]
		if round_setup.facility:
			text = "Practice putting green\n%s" % PuttingPractice.drill_help(practice.drill)
	if on_range:
		text = "Driving range: targets at %s to %s" % [Units.from_yards(50), Units.from_yards(250)] if range_game == null else range_game.status()
	if broadcast and dressed:
		text = ""
		hud.overlay.wipe()
		hud.overlay.hide_shot_card()  # the last hole's holing putt
		_tour_dots.clear()
		_putt_from = Vector3.INF
		var hole_map := HoleMap.build(hole)
		_tour_map = hole_map if tour else null
		hud.overlay.hole_card({"number": hole.number, "par": hole.par,
			"yards": roundi(hole.length_m() * YARDS_PER_METRE), "name": course.course_name}, hole_map)
		camera.start_flyover(hole)
	if players.size() > 1:
		text += ("\n" if not text.is_empty() else "") + "%s has the honour" % _side_name(current)
	hud.show_message(text, 3.0)
	_take_course_picture()


## The course's picture for the course pickers (CoursePictures), taken
## off screen on the first hole of a round on a course that has none yet.
func _take_course_picture() -> void:
	if _picture_taken or practice != null or round_setup == null or round_setup.facility or _on_range():
		return
	_picture_taken = true
	var key := round_setup.course_key if not round_setup.course_key.is_empty() else course_path
	if CoursePictures.needs_picture(key):
		CourseSnapshot.take(self, key, hole, camera, post)


## Who plays next: tee shots in order of the honour, then whoever is furthest
## from the hole. -1 once everyone has holed out or picked up.
func _next_player() -> int:
	# Scramble: the rest of the team hits from the same spot first.
	if current < players.size() and players[current].round_turn > 0 and not players[current].done():
		return current
	for i in honour:
		if players[i].strokes == 0 and not players[i].done():
			return i
	var best := -1
	var best_d := -1.0
	for i in players.size():
		if players[i].done():
			continue
		var d := _flat_distance(players[i].at, hole.pin)
		if d > best_d:
			best = i
			best_d = d
	return best


func _begin_turn(index: int, snap_camera: bool) -> void:
	current = index
	shooter = _shooter_of(index)
	_use_golfer(shooter)
	_tint_ball(ball, index)
	var p := players[index]
	ball_at = p.at
	strokes = p.strokes
	card = scoring.cards[shooter]
	ball.visible = true
	_update_markers()
	_prepare_shot(snap_camera)
	sounds.play(&"footsteps")  # stepping up to the ball
	# The name strip, as TV golf runs it: when a different player steps up
	# or a hole starts, not before every shot (the score bug already says
	# whose shot it is, and the strip stacked over the caddie's read).
	if broadcast:
		hud.overlay.show_detail()  # the shot detail shows as each player steps up
	if broadcast and (shooter != _lower_third_for or strokes == 0):
		_lower_third_for = shooter
		var thru := card.holes_played()
		hud.overlay.lower_third(scoring.names[shooter], "%s    THRU %d    SHOT %d    %s TO THE PIN" % [
			"E" if thru == 0 else Scorecard.format_to_par(card.to_par()), thru, strokes + 1, _pin_text().to_upper()])
	_hand_over()


## Hot seat: when the next swing is a different person's from the last one,
## dim the screen until they're at the keyboard. Computer golfers don't need
## it, and a person playing against them alone never sees it.
func _hand_over() -> void:
	if opponents[shooter] != null or online != null:
		return
	if _last_human >= 0 and _last_human != shooter:
		var detail := "Hole %d    Shot %d    %s to the pin" % [hole.number, strokes + 1, _pin_text()]
		if players[current].members.size() > 1:
			detail = "For %s    %s" % [_side_name(current), detail]
		hud.hand_over.open(scoring.names[shooter], detail)
	_last_human = shooter


## Shows the other players' balls where they lie.
func _update_markers() -> void:
	for i in players.size():
		var p := players[i]
		p.marker.visible = i != current and p.strokes > 0 and not p.done()
		if p.marker.visible:
			_size_ball(p.marker, p.at)


## Who hits ball `b` next: its player, or in a shared-ball mode the partner
## whose turn it is (alternate shot swaps every swing and on each tee).
func _shooter_of(b: int) -> int:
	var p := players[b]
	var n := p.members.size()
	if n <= 1:
		return b
	if round_setup.mode == GameModes.Mode.SCRAMBLE:
		return p.members[p.round_turn % n]
	return p.members[(p.shots + hole_index) % n]


## The player, or the team in a shared-ball mode, playing ball `b`.
func _side_name(b: int) -> String:
	if players[b].members.size() > 1:
		return scoring.team_name(scoring.teams[b])
	return scoring.names[b]


## Keeps the current player's ball and strokes in their PlayerBall.
func _store_turn() -> void:
	players[current].at = ball_at
	players[current].strokes = strokes


## Plays a shot with the current club and aim. The swing meter calls this;
## tests call it directly.
## `monitor` is a real swing from a launch monitor (OpenConnect), played as
## measured; power and accuracy then only drive the animation.
func play_shot(power: float, accuracy: float, monitor: OpenConnect.Launch = null) -> void:
	var club := clubs[club_index]
	_quiet_advice()
	players[current].shots += 1
	# The player's mouse brought the club down to the ball: it is struck now.
	var struck := golfer != null and golfer.at_impact()
	if golfer:
		golfer.set_shot(club, _flat_distance(ball_at, hole.pin), power)
		golfer.play(&"putt" if club.is_putter else &"swing")
		golfer.watch(ball, 0.7 if club.is_putter else 0.3)
	if gallery != null and is_instance_valid(gallery):
		gallery.watch(ball)
	_strike_sound = {"club": club, "lie": lie, "power": power}
	if is_pure_strike(power, accuracy, club.is_putter, _chip, monitor != null or (round_setup != null and round_setup.is_computer(shooter))):
		_strike_sound["power"] = 1.15  # flushed: the strike rings out, nothing on screen
	_launch_wait = _impact_wait(club.is_putter) if not struck else 0.0
	if not struck and not club.is_putter and golfer != null:
		_play_swish(club, power, golfer.impact_delay())
	if _launch_wait <= 0.0:
		sounds.play_detail(&"hit", _strike_sound)
	shot_from = ball_at
	_shot_from_pin = _flat_distance(ball_at, hole.pin)
	var p := players[current]
	_undo = {"strokes": strokes, "putts": p.putts, "fairway": p.fairway, "gir": p.gir, "shots": p.shots - 1,
		"lie": lie, "from": ball_at, "drive": int(round_stats[shooter].get("longest_drive_yd", 0)) if shooter < round_stats.size() else 0,
		"record": record.shots.size()}
	var rec := ShotRecord.new()
	rec.index = record.shots.size()
	rec.player = shooter
	rec.ball = current
	rec.hole = hole_index
	rec.holes_started = _holes_started
	rec.club = club_index
	rec.club_name = club.short_name
	rec.aim_deg = aim_deg
	rec.power = power
	rec.accuracy = accuracy
	rec.lie = lie
	rec.from = ball_at
	rec.skill = graphics.skill
	rec.computer = round_setup != null and round_setup.is_computer(shooter)
	rec.power_profile = PlayerPower.Profile.CLASSIC if rec.computer else graphics.power_profile
	# A Classic computer's swing or putt makes Links 2003's own computer misses.
	if rec.computer and _classic_computer(shooter):
		var sk := opponents[shooter].skill
		rec.cpu_ratings = PackedInt32Array([sk.links_tee, sk.links_irons, sk.links_chips, sk.links_putts, sk.links_max_power])
		rec.to_hole_m = ball_at.distance_to(hole.pin) if club.is_putter else _shot_from_pin
	rec.chip = _chip and not club.is_putter
	rec.stands = hole.terrain.hole_obstacles != null and hole.terrain.hole_obstacles.size() > 0
	rec.stroke = null if rec.computer else _mouse_stroke
	rec.help = null if rec.computer else _mouse_help
	if not rec.computer and not club.is_putter:
		var setup := shape.to_setup(club.short_name)
		rec.ball_position = setup.ball_position
		rec.face = setup.face
		rec.stance = setup.stance
		rec.backspin = shape.backspin(not broadcast)
	if monitor != null:
		rec.monitor = monitor.to_array()
		rec.stroke = null
		rec.help = null
	rec.wind_level = wind.level
	rec.wind = wind.velocity()
	if _incoming != null:
		rec.skill = _incoming.skill
		rec.power_profile = _incoming.power_profile
	_mouse_stroke = null
	_mouse_help = null
	# The flight and roll are worked out on a worker thread where the game
	# has threads (BackgroundWork), on a model of its own, while the club
	# comes down: worked out here, they stalled the frame of the strike.
	# Another player's shot online is checked as it arrives.
	if BackgroundWork.available() and _incoming == null:
		var model := shot_model.fresh()
		var terrain := hole.terrain
		var pin := hole.pin
		var shot_seed := round_seed
		var out: Array[ShotResult] = []
		var work := func() -> void: out.append(RoundReplay.run_shot(model, rec, club, terrain, pin, rec.wind, shot_seed))
		_strike = {"rec": rec, "club": club, "power": power, "accuracy": accuracy, "out": out}
		_strike["task"] = BackgroundWork.start(work, "strike")
		state = State.STRIKE
		return
	if _incoming == null and OS.has_feature("web"):
		# Only the web build chunks the strike: there are no worker
		# threads there, so the strike sim cannot start earlier, and
		# chunking it across frames keeps the page from freezing on a
		# shot (ResumableShot, Phase 3). The launch is cheap and runs
		# now, on a model of its own as the worker path does; the flight
		# and roll advance STRIKE_CHUNK_MS a frame in _process_strike,
		# while the club comes down, and give the same result as the
		# one-shot sim.
		# Everywhere else the shot flies the moment it is played, as
		# before: a desktop build with threads off (the headless tests
		# switch BackgroundWork off, and a one-core machine has no
		# threads either) used to fall through to the one-shot sim
		# below, and play_shot callers — the pause test, the launch
		# monitor, touch and stick swings, auto-play — all read the
		# shot and the FLIGHT state straight after play_shot returns.
		# Chunking there left them in STRIKE with no shot recorded,
		# which failed 22 checks in run_tests.gd.
		var chunk_model := shot_model.fresh()
		var start := RoundReplay.launch_shot(chunk_model, rec, club, round_seed)
		_strike = {"rec": rec, "club": club, "power": power, "accuracy": accuracy,
				"sim": chunk_model.simulate_chunked(start, hole.terrain, hole.pin, rec.wind),
				"start": start}
		state = State.STRIKE
		return
	_struck(rec, club, power, accuracy, RoundReplay.run_shot(shot_model, rec, club, hole.terrain, hole.pin, rec.wind, round_seed))


## The strike on a worker thread (play_shot): {rec, club, power, accuracy,
## out, task} while State.STRIKE. On the web build, where there are no
## worker threads, it is a chunked sim instead: {rec, club, power,
## accuracy, sim, start} (see play_shot).
var _strike := {}


## Milliseconds of strike sim per frame on the web build (ResumableShot):
## a 15-60 ms sim then takes a few frames of the club coming down, and no
## frame stalls on it.
const STRIKE_CHUNK_MS := 8.0


## State.STRIKE: the flight starts once the worker thread has it, or at
## once with `wait`.
func _process_strike(wait := false) -> void:
	if _strike.is_empty():
		return
	if _strike.has("sim"):
		var sim: ResumableShot = _strike["sim"]
		if wait:
			sim.run()
		elif not sim.advance_ms(STRIKE_CHUNK_MS):
			return
		var s := _strike
		_strike = {}
		var out := sim.result()
		out.launch = s["start"]
		_struck(s["rec"], s["club"], s["power"], s["accuracy"], out)
		return
	var task: int = _strike["task"]
	if wait:
		BackgroundWork.wait(task)
	elif not BackgroundWork.done(task):
		return
	var s := _strike
	_strike = {}
	var out: Array[ShotResult] = s["out"]
	_struck(s["rec"], s["club"], s["power"], s["accuracy"], out[0])


## The rest of play_shot, once the flight and roll are known.
func _struck(rec: ShotRecord, club: Club, power: float, accuracy: float, result: ShotResult) -> void:
	shot = result
	rec.rest = shot.rest
	rec.outcome = shot.outcome
	if golfer:
		var fore := fore_reaction(shot, ball_at, _aim_dir(), club.is_putter)
		if fore != &"":
			golfer.react(fore, FORE_DELAY)
	if rec.computer and shooter < opponents.size() and opponents[shooter] != null:
		opponents[shooter].learn(rec.from, club_index, shot)
	record.shots.append(rec)
	if marks != null:
		marks.add_divot(hole.terrain, ball_at, _aim_dir(), club, lie, _chip and not club.is_putter)
	if online != null:
		if _incoming == null:
			online.send_shot(rec)
		elif rec.outcome != _incoming.outcome or rec.rest.distance_to(_incoming.rest) > RoundReplay.REST_TOLERANCE_M:
			online.report_mismatch(online.seq - 1)
			hud.show_message("%s's shot stopped somewhere else here: the round is marked not agreed." % scoring.names[shooter], 3.0)
	wind.next_shot()
	_update_wind_shaders()
	if free_ambience != null:
		free_ambience.set_wind(wind.velocity().length())
	shot_time = 0.0
	_land_time = RoundCamera.time_near(shot, shot.first_landing) if shot.bounces > 0 else INF
	_crowd_built = false
	camera.golfer = golfer
	camera.follow(shot, hole.pin, club.is_putter)
	_plan_voice(power, accuracy)
	aim_marker.visible = false
	green_grid.visible = false
	_hide_green_aids()
	if broadcast:
		hud.overlay.hide_lower_third()
		hud.overlay.hide_shot_card()
		hud.overlay.set_status(_status(false))
		_pip = not club.is_putter and graphics.quality >= GraphicsSettings.Quality.MEDIUM \
			and shot.carry_m > 40.0 and _flat_distance(shot.first_landing, hole.pin) < PIP_RANGE
		if _pip:
			_place_pip_camera()
		hud.overlay.show_pip(_pip)
	hud.show_message(WHIFF_MESSAGE if _whiffed else "", 4.0 if _whiffed else 0.0)
	_whiffed = false
	hud.hint.text = "Space or click: skip"
	state = State.FLIGHT
	_update_tour()


## Advances the game one step without input, playing sensible shots: used by
## the headless tests to play a whole round.
func auto_play_step() -> void:
	hud.hand_over.close()
	match state:
		State.STRIKE:
			_process_strike(true)
		State.COMPUTER:
			opponents[shooter].finish()
			_show_computer_plan()
			_computer_swing()
		State.AIM, State.SWING:
			var club := clubs[club_index]
			var target := _aim_target()
			var d := _flat_distance(ball_at, target)
			var power := 1.0
			if club.is_putter:
				var v := sqrt(2.0 * Surface.rolling_resistance(Surface.Type.GREEN) * BallPhysics.GRAVITY * (d + 0.3))
				power = clampf(v / club.ball_speed_mps, 0.03, 1.0)
			else:
				power = clampf(d / _club_reach(), 0.3, 1.0)
			hud.meter.reset()
			play_shot(power, 0.0)
		State.FLIGHT:
			_complete_flight()
		State.SHOT_RESULT:
			_after_result()
		State.DROP:
			_finish_drop()
		State.DRIVE:
			_skip_drive()
		State.HOLE_DONE:
			_next_hole()
		State.REMOTE:
			_poll_online()
			_apply_remote()


func _process(delta: float) -> void:
	_drift_clouds(delta)
	_update_occlusion(delta)
	if rain_fx != null:
		rain_fx.follow(get_viewport().get_camera_3d())
	_update_wind_shaders(delta)
	_update_post_view()
	_adapt_to_shade(delta)
	# The pause menu and settings stop the round: the swing meter, the ball
	# in the air and the countdowns all wait.
	var paused := pause_menu.visible or settings_panel.visible or (photo_mode != null and photo_mode.active)
	hud.meter.set_process(not paused)
	_tick_play_clock(delta, paused)
	# Show the putting meter as soon as the putter is in hand, not only once
	# the stroke starts.
	if state == State.AIM and not hud.meter.is_swinging() and club_index < clubs.size():
		hud.meter.mode = _meter_mode()
	# The meter would sit on top of the drop options and means nothing there.
	# Nor during the shot once the ball is away, or over the result: it sat
	# in the corner of every broadcast camera saying "click to swing".
	var shot_over := state == State.SHOT_RESULT or state == State.HOLE_DONE or state == State.ROUND_DONE \
		or (state == State.FLIGHT and shot_time > METER_LINGER_S)
	hud.meter.visible = state != State.DROP and state != State.DRIVE and not (shot_over and practice == null and not round_setup.practice)
	if shot_over and practice == null and not round_setup.practice and hud.mouse_swing.club != null \
			and not hud.mouse_swing.is_swinging():
		# The mouse meter's stroke reading goes with the three-click meter:
		# it stayed up in the corner of every camera until the next aim.
		hud.mouse_swing.reset()
	_update_mouse_meter(paused)
	hud.swing_button.visible = hud.touch_pad.visible and state == State.AIM and not _replaying \
		and not hud.hand_over.visible and not paused and shooter < opponents.size() and opponents[shooter] == null and not _is_remote()
	hud.swing_button.armed = Time.get_ticks_msec() >= _aim_ready_ms and not camera.flying() and not _target_view.busy()
	hud.target_button.visible = _target_view_allowed() and not paused and not hud.scorecard.visible \
		and (read_view == GreenRead.View.PLAY or _target_view.busy())
	hud.target_button.out = _target_view.out()
	hud.spin.visible = state == State.AIM and not _replaying and not paused and not hud.hand_over.visible \
		and shooter < opponents.size() and opponents[shooter] == null and not _is_remote() \
		and not clubs[club_index].is_putter
	if state != State.AIM and hud.overlay != null:
		hud.overlay.end_hole_card()  # the hole card must not sit over the shot
	if online != null:
		_poll_online()
	if paused:
		pass
	elif _replaying:
		_process_replay(delta)
	else:
		match state:
			State.AIM:
				if not hud.hand_over.visible:
					_process_aim(delta)
			State.SWING:
				_follow_swing()
			State.STRIKE:
				_process_strike()
			State.FLIGHT:
				_process_flight(delta)
			State.SHOT_RESULT:
				result_timer -= delta
				if result_timer <= 0.0:
					_after_result()
			State.COMPUTER:
				_process_computer(delta)
			State.DRIVE:
				_process_drive(delta)
			State.REMOTE:
				_apply_remote()
			State.HOLE_DONE:
				# Online, every game moves on by itself so nobody waits.
				if (round_setup.all_computer() or online != null) and not pause_menu.visible and not settings_panel.visible:
					result_timer -= delta
					if result_timer <= 0.0:
						_next_hole()
	if _replay_delay >= 0.0 and not _replaying and not paused:
		_replay_delay -= delta
		if _replay_delay < 0.0:
			start_replay()
	if _target_view.busy() and not _target_view_allowed():
		# The turn moved on (a drop, the next player, a replay): the camera
		# is the round's again, wherever that has put it.
		_target_view.cancel()
		if state == State.AIM and not _replaying:
			_aim_camera(false)
	if _target_view.busy():
		_step_target_view(delta)
	elif state != State.DRIVE:
		camera.update(delta, _replay_time if _replaying else shot_time, _ball_base)
	_update_reticle(paused)
	_step_advice()
	_step_yard_scale()
	_step_putt_scale()
	grass.update_around(camera.global_position)
	fescue.facing = Vector2(-camera.global_basis.z.x, -camera.global_basis.z.z)
	fescue.update_around(camera.global_position)
	debris.update_around(camera.global_position)
	_update_ball_size()
	if broadcast:
		var playing := _replaying or state == State.FLIGHT
		hud.overlay.set_cam_tag(camera.director.cam_name(_replay_time if _replaying else shot_time) if playing and camera.director != null else "")
		if _pip and playing:
			var pc := hud.overlay.pip_camera
			pc.look_at(pip_target(pc.global_position, _ball_base))


func _unhandled_input(event: InputEvent) -> void:
	if photo_mode != null and photo_mode.active:
		return
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_START:
			_escape()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			match key.keycode:
				KEY_ESCAPE:
					_escape()
					get_viewport().set_input_as_handled()
					return
				KEY_F1:
					_show_controls = not _show_controls
					_fold_hints()
					get_viewport().set_input_as_handled()
					return
				KEY_F9:
					_run_look_check()
					get_viewport().set_input_as_handled()
					return
				KEY_F11:
					graphics.fullscreen = not graphics.fullscreen
					graphics.save()
					_apply_graphics()
					return
	if settings_panel.visible or pause_menu.visible:
		return
	if hud.hand_over.visible and not (event is InputEventKey and (event as InputEventKey).keycode == KEY_TAB):
		var go := event.is_action_pressed("swing") or event.is_action_pressed("ui_accept")
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			go = go or (mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT)
		if go:
			hud.hand_over.close()
			get_viewport().set_input_as_handled()
		return
	if state == State.DROP and event is InputEventKey and (event as InputEventKey).pressed:
		if _drop_key(event as InputEventKey):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			if _putting_key(key.keycode):
				get_viewport().set_input_as_handled()
				return
			match key.keycode:
				KEY_M:
					if state == State.ROUND_DONE:
						_quit_to_menu()
						return
				KEY_X:
					if state == State.ROUND_DONE:
						DisplayServer.clipboard_set(record.to_code())
						hud.show_message("Result code copied. Send it to a friend: their game checks it and can play the same course and wind.", 4.0)
						return
				KEY_O:
					if _objects_viewable():
						_visit("res://scenes/object_viewer.tscn")
					return
				KEY_I:
					if broadcast:
						hud.overlay.toggle_detail()
						hud.show_message("Shot details stay on" if hud.overlay.detail_pinned else "Shot details fold away after a few seconds", 2.0)
						return
				KEY_TAB:
					if hud.scorecard.visible:
						hud.scorecard.visible = false
					else:
						hud.scorecard.show_round(scoring, _round_name())
					return
				KEY_U:
					if state == State.SHOT_RESULT and _can_mulligan():
						_take_mulligan()
					return
				KEY_N, KEY_B:
					if (round_setup.practice or round_setup.play_through) and state == State.AIM and holes.size() > 1:
						var step := 1 if key.keycode == KEY_N else -1
						start_hole(posmod(hole_index + step, holes.size()))
					return
				KEY_Q, KEY_E, KEY_W, KEY_S:
					_shape_key(key.keycode)
					return
				KEY_UP:
					_change_club(-1)
					return
				KEY_DOWN:
					_change_club(1)
					return
				KEY_C:
					_visit("res://scenes/course_viewer.tscn")
					return
				KEY_K:
					if state == State.AIM and _human_turn():
						_toggle_swing_method()
					return
				KEY_Y:
					_toggle_target_view()
					return
				KEY_R:
					start_replay()
					return
				KEY_G:
					if key.ctrl_pressed:
						_cycle_grid_style()
					elif not _grid_allowed():
						hud.show_message("No grid at Elite skill, as in Links 2003", 2.0)
					else:
						grid_on = not grid_on
						_update_green_grid()
					return
				KEY_D:
					if state == State.AIM and opponents[shooter] == null and practice == null:
						_start_drop(DropRules.Reason.UNPLAYABLE)
					return
				KEY_F:
					if state == State.AIM and opponents[shooter] == null and practice == null and hole.terrain.free_drop_at(ball_at.x, ball_at.z):
						_start_drop(DropRules.Reason.FREE_RELIEF)
					return
	if state == State.DRIVE and _drive_touch_input(event):
		get_viewport().set_input_as_handled()
		return
	if _stick_swing_input(event) or _pad_button(event):
		get_viewport().set_input_as_handled()
		return
	if _orbit_input(event):
		get_viewport().set_input_as_handled()
		return
	if _click_aim_input(event):
		get_viewport().set_input_as_handled()
		return
	if _mouse_swing_input(event):
		get_viewport().set_input_as_handled()
		return
	var swing_pressed := event.is_action_pressed("swing")
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		swing_pressed = swing_pressed or (mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT)
	if swing_pressed:
		get_viewport().set_input_as_handled()
		# A press meant to skip the shot result or the walk can land just
		# as the next shot is set up, and the meter can't be stopped once it
		# runs: a stroke thrown away. The swing waits a moment after the aim.
		if state == State.AIM and Time.get_ticks_msec() < _aim_ready_ms:
			return
		_on_swing_pressed()


func _on_swing_pressed() -> void:
	if _replaying:
		_stop_replay()
		return
	if state == State.AIM and camera.flying():
		camera.end_flyover()
		return
	if state == State.AIM and _target_view.busy():
		_target_view.go_home()  # the swing is played from behind the ball
		return
	match state:
		State.AIM:
			hud.scorecard.visible = false
			state = State.SWING
			hud.hint.text = HINT_SWING
			hud.meter.mode = _meter_mode()
			hud.meter.click()
		State.SWING:
			# Space mid mouse swing would start the meter on top of it.
			if not hud.mouse_swing.is_swinging():
				hud.meter.click()
		State.FLIGHT:
			if shot_time >= FLIGHT_SKIP_GRACE_S:
				_complete_flight()
		State.SHOT_RESULT:
			_after_result()
		State.DROP:
			_finish_drop()
		State.DRIVE:
			_skip_drive()
		State.COMPUTER:
			# Hurry up: finish the plan and swing now.
			opponents[shooter].finish()
			_show_computer_plan()
			_computer_swing()
		State.HOLE_DONE:
			_next_hole()
		State.ROUND_DONE:
			if online != null or not round_setup.career.is_empty() or not round_setup.tournament.is_empty():
				_quit_to_menu()
			else:
				start_round()


## Esc (Start on a pad, the menu button on a touch screen): back out of the
## settings, close the pause menu, or open it.
func _escape() -> void:
	if settings_panel.visible:
		settings_panel.close()
		pause_menu.open()
	elif pause_menu.visible:
		pause_menu.close()
	else:
		open_pause_menu()


## Esc: the pause menu. A mouse swing in progress is called off, since the
## menu takes the button's release.
func open_pause_menu() -> void:
	if hud.mouse_swing.is_swinging():
		hud.mouse_swing.reset()
		_on_mouse_stroke_cancelled()
	_touch_index = -1
	hud.touch_pad.release_all()
	pause_menu.open()


## Links 2003's mouse swing: holding the left button while aiming starts
## it (with the mouse swing chosen); Space still uses the meter.
func _mouse_swing_input(event: InputEvent) -> bool:
	var ms := hud.mouse_swing
	if event is InputEventMouse and _made_from_touch(event as InputEventMouse):
		# The mouse events a touch screen makes up (the engine's, and on
		# iPad Safari's own): the finger has its own swing and meter taps,
		# so while aiming, swinging or watching the flight only the touch
		# counts. Otherwise one tap would click the meter twice. The same
		# goes for every other moment of the round (_touch_swing_input
		# moves the game on from the touch itself): the made-up click
		# arrives first, so letting it through would, say, end the shot
		# result and then have the touch start the next swing at once.
		return true
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if ms.is_swinging():
			if not mb.pressed and _swing_input == SwingInput.MOUSE:
				ms.release()
			return true
		if mb.pressed and graphics.swing_method == 1 and state == State.AIM and _target_view.busy():
			_target_view.go_home()
			return true
		if mb.pressed and graphics.swing_method == 1 and _can_start_swing() and Time.get_ticks_msec() >= _aim_ready_ms:
			_begin_mouse_swing(SwingInput.MOUSE)
			return true
	elif event is InputEventMouseMotion and ms.is_swinging():
		if _swing_input == SwingInput.MOUSE:
			ms.motion((event as InputEventMouseMotion).screen_relative)
		return true
	return false


## Right-click on the course, or a click on the Tour hole map: aim at that
## spot and take the club that reaches it (ClickAim). Putts only turn the
## aim. Holding the right button and dragging instead turns the aim finely
## and smoothly, a little for each pixel (ClickAim.drag_turn_deg; Shift for
## finer still), with no jump to the spot under the mouse.
func _click_aim_input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		return _aim_drag_motion(event as InputEventMouseMotion)
	if not event is InputEventMouseButton:
		return false
	var mb := event as InputEventMouseButton
	if mb.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	if mb.button_index == MOUSE_BUTTON_RIGHT and not mb.pressed:
		if not _aim_drag:
			return false
		_aim_drag = false
		# A click with no drag: aim at the spot clicked, as before.
		if _aim_drag_px < ClickAim.DRAG_DEAD_PX and _can_click_aim():
			_aim_at_screen(_aim_drag_from)
		else:
			_clear_gallery_line()
		return true
	if not mb.pressed:
		return false
	if mb.button_index != MOUSE_BUTTON_RIGHT and mb.button_index != MOUSE_BUTTON_LEFT:
		return false
	if not _can_click_aim():
		return false
	if tour:
		var local := hud.tour.make_input_local(mb) as InputEventMouseButton
		var on_map: Variant = hud.tour.map_spot(local.position)
		if on_map != null:
			var xz := on_map as Vector2
			aim_at(Vector3(xz.x, hole.terrain.height_at(xz.x, xz.y), xz.y))
			return true
	if mb.button_index != MOUSE_BUTTON_RIGHT:
		return false
	_aim_drag = true
	_aim_drag_px = 0.0
	_aim_drag_from = mb.position
	return true


## Whether a right-click or right-drag may aim now: the player's own shot,
## lining it up.
func _can_click_aim() -> bool:
	return state == State.AIM and not _replaying and not camera.flying() and opponents[shooter] == null


## The mouse moving with the right button held: once past a few pixels
## (so a click with a shaky hand still aims at its spot), each pixel turns
## the aim a little.
func _aim_drag_motion(mm: InputEventMouseMotion) -> bool:
	if not _aim_drag:
		return false
	if not _can_click_aim() or not (mm.button_mask & MOUSE_BUTTON_MASK_RIGHT):
		_aim_drag = false
		return false
	var dx := mm.screen_relative.x
	if _aim_drag_px < ClickAim.DRAG_DEAD_PX:
		_aim_drag_px += mm.screen_relative.length()
		return true
	_turn_aim(ClickAim.drag_turn_deg(dx, clubs[club_index].is_putter, Input.is_key_pressed(KEY_SHIFT)))
	return true


## Aims at the course spot under screen point `at`; a click on the sky does
## nothing.
func _aim_at_screen(at: Vector2, pick_club := true) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var hit: Variant = ClickAim.ray_ground(hole.terrain, cam.project_ray_origin(at), cam.project_ray_normal(at))
	if hit != null:
		aim_at(hit as Vector3, pick_club)


## Aims at `spot`, and away from the green takes the club whose full swing
## reaches it, unless `pick_club` is false (a finger: it only turns the
## aim, as Michael wants a tap to choose the direction, never the club).
func aim_at(spot: Vector3, pick_club := true) -> void:
	if _flat_distance(ball_at, spot) < 0.5:
		return
	aim_deg = rad_to_deg(atan2(spot.x - ball_at.x, spot.z - ball_at.z))
	if pick_club and not clubs[club_index].is_putter and not _chip:
		var reaches: Array[float] = []
		for c in clubs:
			reaches.append(-1.0 if c.is_putter else c.total_m * shot_model.reach_scale(c) * shot_model.lie_power(lie, c))
		var pick := ClickAim.club_for(reaches, _flat_distance(ball_at, spot))
		if pick != club_index:
			club_index = pick
			sounds.play(&"club")
			_tell_monitor()
			_place_golfer()
	if pick_club:
		hud.show_message("%s to the target" % Units.long(_flat_distance(ball_at, spot)), 1.5)
	_update_aim_marker()
	_update_hud()
	camera.glide_aim = not pick_club  # a finger's turn glides round
	_aim_camera(false)
	camera.glide_aim = false
	_update_green_grid()
	_update_green_aids()


## The Broadcast and Tour presentations fold the key hints away once the
## first shot of the round is played (to a small "F1: controls" tab), unless
## F1 brings them back: two lines of key help along the bottom of every
## shot read as a debug screen next to 2K25's clean frame.
func _fold_hints() -> void:
	if hud != null and hud.is_node_ready():
		# On a touch screen too: the line is tiny on a phone and the Swing
		# button's own card has shown how it goes.
		var folds := graphics.broadcast() or hud.touch_pad.visible
		hud.fold_hints(folds and (hole_index > 0 or strokes > 0) and not _show_controls)


## The hole's score name as said on screen: "Birdie!" under par, a plain
## "Bogey." over it ("Double bogey!" read as a celebration).
static func score_title(title: String, strokes: int, par: int) -> String:
	return title + ("!" if strokes < par else ".")


## Settings > Captions: the golfer's spoken line.
func _caption_voice(event_name: String) -> void:
	if graphics.captions:
		hud.show_sound_caption(SoundCaptions.voice(event_name, "Golfer" if players.size() == 1 else scoring.names[shooter]))


## Settings > Captions: the crowd after a broadcast shot.
func _caption_crowd(crowd: int) -> void:
	if not graphics.captions or not _crowd_on():
		return
	var sound: StringName = {Commentary.Crowd.POLITE: &"applause", Commentary.Crowd.CHEER: &"crowd_cheer",
		Commentary.Crowd.ROAR: &"crowd_roar", Commentary.Crowd.GROAN: &"crowd_groan",
		Commentary.Crowd.OOH: &"crowd_ooh"}.get(crowd, &"")
	var text := SoundCaptions.crowd(sound)
	if not text.is_empty():
		hud.show_sound_caption(text)


## Whether there is a crowd to clap: only on a course dressed for a
## tournament, not at an everyday local club.
func _crowd_on() -> bool:
	return course != null and course.tournament


## Whether the player may start a swing now.
func _can_start_swing() -> bool:
	return state == State.AIM and not _replaying and not camera.flying() and not hud.mouse_swing.is_swinging() \
		and not _target_view.busy()


## Starts Links 2003's mouse swing, driven by the mouse, a finger or a stick.
func _begin_mouse_swing(source: SwingInput) -> void:
	hud.scorecard.visible = false
	state = State.SWING
	hud.meter.reset()
	var club := clubs[club_index]
	var number := LinksMouse.PUTTER
	if not club.is_putter:
		number = LinksLaunch.CLUB_INDEX.get(club.short_name, 0)
	var chip := _chip and not club.is_putter
	_swing_input = source
	hud.mouse_swing.begin(number, graphics.skill, chip, source == SwingInput.MOUSE)
	var shot := LinksMouse.Shot.FULL
	if club.is_putter:
		shot = LinksMouse.Shot.PUTT
	elif chip:
		shot = LinksMouse.Shot.CHIP
	_analog = AnalogSwing.Tracker.new(AnalogSwing.reach_px(shot, number))
	match source:
		SwingInput.TOUCH:
			hud.hint.text = HINT_TOUCH_SWING
		SwingInput.STICK:
			hud.hint.text = HINT_STICK_SWING
		_:
			hud.hint.text = HINT_MOUSE_SWING


## Whether a mouse event was made up from a touch: by the engine, or by the
## browser just after a touch ended.
func _made_from_touch(e: InputEventMouse) -> bool:
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return true
	return e is InputEventMouseButton and Time.get_ticks_msec() - _touch_ms < TOUCH_MOUSE_IGNORE_MS


## Touches reach the swing before the HUD does, so a tap anywhere but on a
## button counts at once: over the info panels or the meter as well.
func _input(event: InputEvent) -> void:
	if not (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) < 0.3):
		_last_input_ms = Time.get_ticks_msec()
	if photo_mode != null and photo_mode.active:
		return
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.3):
		_pad_last = true
	elif event is InputEventMouseButton or event is InputEventKey:
		_pad_last = false
	if _meter_input(event):
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	_touch_ms = Time.get_ticks_msec()
	if settings_panel.visible or pause_menu.visible or hud.hand_over.visible:
		# A finger lifted over a menu still ends its touch, or the next
		# touches would all be taken for a second finger and ignored.
		if event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed \
				and (event as InputEventScreenTouch).index == _touch_index:
			_touch_index = -1
			_touch_started_meter = false
		return
	if _orbit_input(event) or _touch_swing_input(event):
		get_viewport().set_input_as_handled()


## The PowerStroke meter's clicks and swing keys, taken before the HUD sees
## them. Links 2003 polls the button every tick, so a click counts wherever
## the cursor is; here a click over an info panel or the meter, or Space
## while a HUD button has the focus, went to that control and was lost.
func _meter_input(event: InputEvent) -> bool:
	if settings_panel.visible or pause_menu.visible or hud.hand_over.visible:
		return false
	if event is InputEventKey and event.is_action_pressed("swing"):
		# A HUD button clicked earlier keeps the focus and would take Space
		# as its own press.
		var focus := get_viewport().gui_get_focus_owner()
		if focus is BaseButton:
			focus.release_focus()
	if state != State.SWING or _replaying or not hud.meter.is_swinging() or hud.mouse_swing.is_swinging():
		return false
	var click := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		click = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not _made_from_touch(mb)
	elif event is InputEventKey:
		click = event.is_action_pressed("swing")
	if click:
		hud.meter.click()
	return click


## Whether `at` is on a button (the touch pad's, the putting panel's...),
## which takes the tap instead of the swing.
func _over_button(at: Vector2) -> bool:
	if hud.touch_pad.covers(at):
		return true
	for layer: Node in get_children():
		if not (layer is CanvasLayer or layer is Control):
			continue
		for kind: String in TOUCH_CONTROLS:
			for n: Node in layer.find_children("*", kind, true, false):
				var c := n as Control
				if c.is_visible_in_tree() and c.mouse_filter != Control.MOUSE_FILTER_IGNORE and c.get_global_rect().has_point(at):
					return true
	return false


## The kinds of control that take a tap themselves: buttons, text boxes,
## sliders and lists.
const TOUCH_CONTROLS: Array[String] = ["BaseButton", "LineEdit", "TextEdit", "Range", "ItemList", "Tree", "TabBar"]


## The finger that landed on the course lifts at `at`: a quick tap that
## stayed put, once the shot is set up (_aim_ready_ms, as the swing waits:
## a tap meant to skip the last shot's result can land just as this one is
## set up), aims there. Anything else (a press held, a swipe, a pinch) does
## nothing.
func _end_aim_tap(at: Vector2) -> void:
	_aim_tap_index = -1
	var now := Time.get_ticks_msec()
	if not touch_aim_is_tap(maxf(_aim_tap_moved, at.distance_to(_aim_tap_from)), now - _aim_tap_ms):
		return
	if _aim_tap_ms < _aim_ready_ms or not _can_click_aim() or hud.scorecard.visible:
		return
	_touch_aim(_aim_tap_from)


## Whether a touch that moved `moved` px over `ms` milliseconds is a tap.
static func touch_aim_is_tap(moved: float, ms: int) -> bool:
	return moved < TOUCH_AIM_TAP_PX and ms <= TOUCH_AIM_TAP_MS


## A tap on the course while aiming aims there (right-click's job with a
## mouse), on the Tour hole map too.
func _touch_aim(at: Vector2) -> void:
	if opponents[shooter] != null:
		return
	if tour:
		var on_map: Variant = hud.tour.map_spot(hud.tour.get_global_transform_with_canvas().affine_inverse() * at)
		if on_map != null:
			var xz := on_map as Vector2
			aim_at(Vector3(xz.x, hole.terrain.height_at(xz.x, xz.y), xz.y), false)
			return
	_aim_at_screen(at, false)


## A finger on a touch screen. The swing starts only from the Swing button
## (hud.swing_button), a moment after the shot is set up; a tap elsewhere on
## the course aims there. Each tap is then a PowerStroke click the moment
## the finger lands: the first (on the button) starts the meter, the second
## sets the power and the third the accuracy, as Links 2003's clicks.
## Dragging back from the button instead turns it into the mouse swing
## (AnalogSwing turns the drag into the mouse's movement). While the ball
## flies, a tap skips to the landing, but not straight after the strike;
## after the shot a tap anywhere moves on. Each touch does one thing only.
func _touch_swing_input(event: InputEvent) -> bool:
	var ms := hud.mouse_swing
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _touch_index >= 0 or _over_button(t.position):
				return false
			if _replaying:
				_on_swing_pressed()  # ends the replay
				return true
			match state:
				State.AIM:
					if hud.scorecard.visible:
						hud.scorecard.visible = false
					elif camera.flying():
						_on_swing_pressed()  # ends the flyover
					elif not hud.swing_button.covers(t.position):
						# Aims when it lifts as a tap (_end_aim_tap).
						_aim_tap_index = t.index
						_aim_tap_from = t.position
						_aim_tap_ms = Time.get_ticks_msec()
						_aim_tap_moved = 0.0
					elif _target_view.busy():
						_on_swing_pressed()  # back behind the ball first
					elif _can_start_swing() and Time.get_ticks_msec() >= _aim_ready_ms:
						_touch_index = t.index
						_touch_from = t.position
						_on_swing_pressed()
						_touch_started_meter = hud.meter.is_swinging()
					return true
				State.SWING:
					if not ms.is_swinging():
						hud.meter.click()
					return true
				State.FLIGHT, State.SHOT_RESULT, State.DROP, State.COMPUTER, State.HOLE_DONE, State.ROUND_DONE:
					# A tap anywhere moves on, over the scorecard as well.
					_on_swing_pressed()
					return true
			return false
		if t.index == _aim_tap_index:
			_end_aim_tap(t.position)
			return true
		if t.index != _touch_index:
			return false
		_touch_index = -1
		_touch_started_meter = false
		if ms.is_swinging() and _swing_input == SwingInput.TOUCH:
			ms.release()  # before the downswing this calls the swing off
		return true
	if event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _aim_tap_index:
			_aim_tap_moved = maxf(_aim_tap_moved, d.position.distance_to(_aim_tap_from))
			return true
		if d.index != _touch_index:
			return false
		var at := AnalogSwing.touch(_touch_from, d.position, get_viewport().get_visible_rect().size.y)
		if not ms.is_swinging():
			if not _touch_started_meter or at.y <= AnalogSwing.START:
				return true
			# Dragged back, not tapped: the meter the touch started gives
			# way to the swipe swing, before the power is set.
			_touch_started_meter = false
			if hud.meter.phase != SwingMeter.Phase.BACKSWING or hud.meter.power_position != 0:
				return true
			hud.meter.reset()
			state = State.AIM
			if not _can_start_swing():
				return true
			_begin_mouse_swing(SwingInput.TOUCH)
		if _swing_input == SwingInput.TOUCH:
			ms.motion(_analog.feed(at))
		return true
	return false


## The right stick on a game pad: pulling it back while aiming starts the
## mouse swing and pushing it forward swings the club down (AnalogSwing).
## B calls it off before the downswing.
func _stick_swing_input(event: InputEvent) -> bool:
	var ms := hud.mouse_swing
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_B and ms.is_swinging() and _swing_input == SwingInput.STICK:
			ms.release()
			return true
		return false
	if not (event is InputEventJoypadMotion):
		return false
	var m := event as InputEventJoypadMotion
	if m.axis != JOY_AXIS_RIGHT_X and m.axis != JOY_AXIS_RIGHT_Y:
		return false
	if m.device != _stick_device:
		_stick_device = m.device
		_stick_raw = Vector2.ZERO
	if m.axis == JOY_AXIS_RIGHT_X:
		_stick_raw.x = m.axis_value
	else:
		_stick_raw.y = m.axis_value
	var at := AnalogSwing.stick(_stick_raw)
	if not ms.is_swinging():
		if at.y <= 0.0:
			_stick_armed = true
		if not _stick_armed or at.y <= AnalogSwing.START or not _can_start_swing():
			return true
		_stick_armed = false
		_begin_mouse_swing(SwingInput.STICK)
	if _swing_input == SwingInput.STICK:
		ms.motion(_analog.feed(at))
	return true


## A game pad's other buttons while playing: the D-pad changes club (left
## and right aim, as the arrow keys) and Back shows the scorecard.
func _pad_button(event: InputEvent) -> bool:
	if not (event is InputEventJoypadButton) or not (event as InputEventJoypadButton).pressed:
		return false
	match (event as InputEventJoypadButton).button_index:
		JOY_BUTTON_DPAD_UP:
			_change_club(-1)
		JOY_BUTTON_DPAD_DOWN:
			_change_club(1)
		JOY_BUTTON_BACK:
			if hud.scorecard.visible:
				hud.scorecard.visible = false
			else:
				hud.scorecard.show_round(scoring, _round_name())
		JOY_BUTTON_Y:
			_toggle_target_view()
		_:
			return false
	return true


## The club met the ball: Links 2003's mouse maths make the swing (the
## LinksShotModel uses it; the standard model gets a power and an accuracy).
func _on_mouse_stroke(stroke: LinksMouse.Stroke) -> void:
	if state != State.SWING:
		return
	_swing_guide_learnt(_guide_kind_for(_swing_input))
	while _swing_help.size() <= shooter:
		_swing_help.append(LinksMouse.Help.new())
	var help := _swing_help[shooter]
	help.enabled = graphics.swing_help
	# The swing's draws come from the round seed and the help count is kept
	# as it was before the swing, so a replay makes the same swing.
	_mouse_help = RoundReplay.copy_help(help)
	var mw := RoundReplay.mouse_outcome(stroke, round_seed, record.shots.size(), help)
	_mouse_stroke = stroke
	var inputs := RoundReplay.mouse_inputs(stroke, mw)
	# Links 2003's whiff: the mouse wandered too far sideways as the club
	# came down, so it missed the ball (power 0, a stroke). Say so, or it
	# looks like the ball refused to move.
	_whiffed = mw.whiff
	play_shot(inputs.x, inputs.y)


## The mouse swing just played missed the ball (LinksMouse.Outcome.whiff).
var _whiffed := false
const WHIFF_MESSAGE := "Whiff! The club missed the ball: keep the mouse straight as you swing through."


func _on_mouse_stroke_cancelled() -> void:
	if state == State.SWING:
		state = State.AIM
		hud.hint.text = _aim_hint()
		if golfer:
			golfer.play(&"address")


## The golfer's club goes where the player's swing has it, frame by frame:
## up with the meter's rise (held at the top while it comes back down), or
## with the mouse back and through, so the ball is struck as the mouse
## brings the club to it. Putts too: the putter goes back and through
## with the stroke (FreeGolfer.PUTT_TOP).
var _swing_top := 0.0
var _swished := false  ## this swing's swish has started
## From the mouse's downswing starting to the club reaching the ball, about.
const MOUSE_SWISH_S := 0.2


## Starts the club's swish through the air so that it peaks `to_impact_s`
## from now, when the club reaches the ball (part way in if that's sooner
## than the swish's own lead).
func _play_swish(club: Club, power: float, to_impact_s: float) -> void:
	if sounds == null:
		return
	var lead := FreeSoundBank.swish_lead_s(club)
	var detail := {"club": club, "power": power}
	if to_impact_s <= 0.05:
		return
	if to_impact_s >= lead:
		get_tree().create_timer(to_impact_s - lead).timeout.connect(sounds.play_detail.bind(&"swish", detail))
	else:
		detail["from_s"] = (lead - to_impact_s) * float(FreeSoundBank.SWISH_PITCH.get(SoundBank.club_kind(club), 1.0))
		sounds.play_detail(&"swish", detail)


func _follow_swing() -> void:
	if golfer == null:
		return
	var ms := hud.mouse_swing
	if ms.club != null:
		var c := ms.club
		var ball_line: float = c.meter.ball_line
		var h := c.club_height() - ball_line
		var top: float = c.meter.height - 10.0 - ball_line
		if c.phase == LinksMouse.Phase.BACKSWING:
			_swing_top = maxf(_swing_top, h)
			if h > 0.5:
				golfer.follow_backswing(h / top)
		elif c.phase == LinksMouse.Phase.DOWNSWING and _swing_top > 0.5:
			golfer.follow_downswing(1.0 - clampf(h / _swing_top, 0.0, 1.0))
			if not _swished and not clubs[club_index].is_putter:
				# The mouse is bringing the club down: its swish peaks about
				# when a real downswing would reach the ball.
				_swished = true
				_play_swish(clubs[club_index], clampf(_swing_top / maxf(top, 1.0), 0.0, 1.0), MOUSE_SWISH_S)
		return
	match hud.meter.phase:
		SwingMeter.Phase.BACKSWING:
			_swing_top = maxf(_swing_top, hud.meter.shown)
			golfer.follow_backswing(hud.meter.shown)
		SwingMeter.Phase.DOWNSWING:
			golfer.follow_backswing(_swing_top)  # at the top until the snap click


func _on_backswing_started() -> void:
	_swing_top = 0.0
	_swished = false
	_quiet_advice()
	if golfer and not clubs[club_index].is_putter:
		golfer.play(&"backswing")


func _on_swing_finished(power: float, accuracy: float) -> void:
	if state == State.SWING:
		if _chip and not clubs[club_index].is_putter:
			# A chip's meter position reads its own power table.
			power = LinksPowerStroke.chip_power(hud.meter.power_position) / 100.0
		elif clubs[club_index].is_putter:
			# Quick pace's fixed meters read in feet: the bar's value to
			# the full putt meter's power.
			power = _putt_meter.power_for_value(power)
		play_shot(power, accuracy)


func _change_club(step: int) -> void:
	if state != State.AIM:
		return
	var before := club_index
	club_index = clampi(club_index + step, 0, clubs.size() - 1)
	if club_index != before:
		sounds.play(&"club")
		_tell_monitor()
		hud.overlay.show_detail()
	_place_golfer()  # the golfer takes the new club
	_update_aim_marker()
	_update_hud()
	_aim_camera(false)
	_update_green_grid()
	_update_green_aids()


## Q/E draw and fade, W/S high and low, for a person's full swing or chip.
func _shape_key(keycode: Key) -> void:
	if state != State.AIM or opponents[shooter] != null or clubs[club_index].is_putter:
		return
	var changed := false
	match keycode:
		KEY_Q:
			changed = shape.nudge_curve(-1)
		KEY_E:
			changed = shape.nudge_curve(1)
		KEY_W:
			changed = shape.nudge_height(1)
		KEY_S:
			changed = shape.nudge_height(-1)
	if changed:
		sounds.play(&"club")
		_update_hud()


## A spot picked on the spin ball (SpinBall): the same shape as Q/E/W/S.
func _pick_spin(curve: int, height: int) -> void:
	if state != State.AIM or opponents[shooter] != null or clubs[club_index].is_putter:
		return
	shape.curve = clampi(curve, -ShotShape.MAX_CURVE, ShotShape.MAX_CURVE)
	shape.height = clampi(height, -ShotShape.MAX_HEIGHT, ShotShape.MAX_HEIGHT)
	sounds.play(&"club")
	_update_hud()


## The backspin slider on the spin ball (ShotShape.spin; not in Classic Links).
func _pick_backspin(steps: int) -> void:
	if state != State.AIM or opponents[shooter] != null or clubs[club_index].is_putter:
		return
	shape.spin = clampi(steps, -ShotShape.MAX_SPIN, ShotShape.MAX_SPIN)
	sounds.play(&"club")
	_update_hud()


## The shot just played, into PlayerStats (the person's own shots only).
func _note_player_stats(strokes_before: int) -> void:
	if not _counts_for_me(shooter):
		return
	var club := clubs[club_index]
	var penalty := ""
	if shot.outcome == ShotResult.Outcome.WATER:
		penalty = "water"
	elif shot.outcome == ShotResult.Outcome.OUT_OF_BOUNDS:
		penalty = "out"
	var tee_driver := strokes_before == 0 and club.short_name == "Dr" and shot.outcome == ShotResult.Outcome.REST
	var fairway := players[current].fairway if strokes_before == 0 and hole.par >= 4 else -1
	PlayerStats.note_shot(club.short_name, shot.total_m, club.is_putter, shot.outcome == ShotResult.Outcome.HOLED,
		_flat_distance(shot_from, hole.pin), tee_driver, fairway, penalty)


## A driver from the tee that stays in play counts for the longest drive.
func _note_drive(strokes_before: int) -> void:
	if strokes_before != 0 or clubs[club_index].short_name != "Dr" or shot.outcome != ShotResult.Outcome.REST:
		return
	if shooter >= round_stats.size():
		return
	var yd := roundi(shot.total_m * YARDS_PER_METRE)
	round_stats[shooter]["longest_drive_yd"] = maxi(int(round_stats[shooter].get("longest_drive_yd", 0)), yd)
	# Past the player's longest ever drive: a quiet note on the spot.
	if round_setup != null and not round_setup.is_computer(shooter) and not round_setup.practice:
		var best := int(PlayerProfiles.load_saved().records(scoring.names[shooter]).get("longest_drive_yd", 0))
		if best > 0 and yd > best and yd > int(_drive_noted.get(shooter, 0)):
			_drive_noted[shooter] = yd
			hud.badge.pop("Longest drive", "%s · was %s" % [Units.from_yards(yd), Units.from_yards(best)], ScoreBadge.PURE, false)


# --- Launch monitor ------------------------------------------------------------
# Settings > Launch monitor (desktop): a launch monitor app sends real shots
# over OpenConnect, and the person's next shot is played as measured.

var monitor_server: OpenConnectServer = null


func _set_monitor(on: bool) -> void:
	if on == (monitor_server != null):
		return
	if not on:
		monitor_server.stop()
		monitor_server.queue_free()
		monitor_server = null
		return
	monitor_server = OpenConnectServer.new()
	add_child(monitor_server)
	if not monitor_server.start():
		hud.show_message("Launch monitor: port %d is in use (is another simulator open?)." % OpenConnect.PORT, 4.0)
		monitor_server.queue_free()
		monitor_server = null
		return
	monitor_server.shot_received.connect(_on_monitor_shot)
	monitor_server.connected_changed.connect(func(c: bool) -> void:
		hud.show_message("Launch monitor connected." if c else "Launch monitor disconnected.", 2.5))
	_tell_monitor()


## The launch monitor app hears which club is up.
func _tell_monitor() -> void:
	if monitor_server != null and not clubs.is_empty():
		monitor_server.send_player(true, clubs[club_index].short_name)


func _on_monitor_shot(launch: OpenConnect.Launch) -> void:
	if _replaying or pause_menu.visible or settings_panel.visible:
		return
	if state != State.AIM or opponents[shooter] != null:
		return
	if camera.flying():
		camera.end_flyover()
	hud.hand_over.close()
	hud.scorecard.visible = false
	var club := clubs[club_index]
	var full := club.ball_speed_mps if club.ball_speed_mps > 0.0 else 1.0
	var power := clampf(launch.speed_mph * OpenConnect.MPS_PER_MPH / full, 0.05, 1.0)
	hud.meter.reset()
	play_shot(power, 0.0, launch)


# --- Mulligans ----------------------------------------------------------------
# Settings > Mulligans: right after a shot, U takes it again as if it never
# happened. The shot stays in the record, marked, and off the card.

## The state before the last shot, for a mulligan.
var _undo := {}
## Each player's mulligans so far: the hole index of each.
var _mulligans_taken: Array = []


func _can_mulligan() -> bool:
	if (graphics.mulligans == 0 and not round_setup.play_through) or _undo.is_empty() or round_setup.practice or not _house_rules():
		return false
	if GameModes.shared_ball(round_setup.mode) or opponents[shooter] != null or shot == null:
		return false
	if players[current].done() or state == State.HOLE_DONE:
		return false
	if shot.outcome == ShotResult.Outcome.HOLED or int(_undo.record) != record.shots.size() - 1:
		return false
	if round_setup.play_through:
		return true  # practice: as many as you like
	while _mulligans_taken.size() <= shooter:
		_mulligans_taken.append([])
	for h: int in _mulligans_taken[shooter]:
		if graphics.mulligans == 2 and h == hole_index:
			return false
		if graphics.mulligans == 1 and h / 9 == hole_index / 9:
			return false
	return true


func _take_mulligan() -> void:
	(_mulligans_taken[shooter] as Array).append(hole_index)
	var rec: ShotRecord = record.shots[int(_undo.record)]
	rec.mulligan = true
	var p := players[current]
	strokes = int(_undo.strokes)
	p.putts = int(_undo.putts)
	p.fairway = int(_undo.fairway)
	p.gir = bool(_undo.gir)
	p.shots = int(_undo.shots)
	if shooter < round_stats.size():
		round_stats[shooter]["longest_drive_yd"] = int(_undo.drive)
	_drop_pending = false
	ball_at = _undo.from
	_undo = {}
	_clear_trail()
	ball.visible = true
	_place_ball(ball_at)
	hud.show_message("%sMulligan: take it again." % ["" if players.size() == 1 else scoring.names[shooter] + ": "], 2.0)
	_prepare_shot(false)


# --- Pick up -----------------------------------------------------------------

## The score at which `par`'s hole is picked up for Settings > Pick up
## (GraphicsSettings.pickup), never past MAX_STROKES.
static func pickup_limit(setting: int, par: int) -> int:
	match setting:
		1:
			return mini(MAX_STROKES, 2 * par)
		2:
			return mini(MAX_STROKES, par + 3)
	return MAX_STROKES


## This hole's pick-up score. A friend's round keeps the usual limit so the
## result codes compare.
func _pickup_at() -> int:
	if not _house_rules():
		return MAX_STROKES
	return pickup_limit(graphics.pickup, hole.par)


## Whether this game's own Settings (mulligans, gimmes, pick up) apply. Not
## in a friend's round, so result codes compare, nor online, where each game
## must end every hole on the same shot as the others.
func _house_rules() -> bool:
	return round_setup.challenge == null and online == null and round_setup.daily.is_empty()


# --- Gimmes -------------------------------------------------------------------

## Settings > Gimmes: the ball stopped on the green close enough to concede.
## Not in a friend's round (the codes must play the same) or a scramble
## (whose best ball is picked after everyone has played).
func _gimme_now() -> bool:
	var feet: float = GraphicsSettings.GIMME_FEET[graphics.gimme]
	if feet <= 0.0 or shot.outcome != ShotResult.Outcome.REST or not _house_rules():
		return false
	if round_setup.mode == GameModes.Mode.SCRAMBLE:
		return false
	if hole.terrain.surface_at(shot.rest.x, shot.rest.z) != Surface.Type.GREEN:
		return false
	return _flat_distance(shot.rest, hole.pin) * FEET_PER_METRE <= feet


## The conceded putt counts one stroke, kept with the drops so the replay
## checker adds it to the card.
func _concede_putt() -> void:
	strokes += 1
	players[current].putts += 1
	record.drops.append({"ball": current, "hole": hole_index, "reason": -1, "penalty": 1, "gimme": true})
	shot_log.append("%s: gimme from %s" % [scoring.names[shooter], Units.short(_flat_distance(shot.rest, hole.pin), true)])
	hud.show_message("%sThat's a gimme." % ["" if players.size() == 1 else scoring.names[shooter] + ": "], 2.0)
	_hole_out(false)


# --- Practice range ----------------------------------------------------------
# RoundSetup.practice: one person hits from the tee as often as they like; the
# ball comes back each time and the launch monitor shows the shot. No scores,
# stats or saved progress.

func _setup_practice() -> void:
	if monitor_panel != null:
		monitor_panel.queue_free()
		monitor_panel = null
	practice_session = LaunchMonitor.Session.new()
	range_game = null
	if not round_setup.practice:
		return
	if round_setup.target_game:
		var targets: Array[Vector3] = []
		var terrain := holes[0].terrain
		for i in PracticeGround.TARGETS.size():
			var p := PracticeGround.target_position(terrain, i)
			targets.append(Vector3(p.x, p.z, PracticeGround.target_radius(i)))
		range_game = RangeGame.new(targets)
	monitor_panel = LaunchMonitorPanel.new()
	monitor_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	monitor_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	monitor_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	monitor_panel.position.x -= 16
	hud.add_child(monitor_panel)
	if range_game != null:
		monitor_panel.show_note(range_game.status())


## True on the practice ground's driving range.
func _on_range() -> bool:
	return round_setup != null and round_setup.facility and round_setup.practice


func _practice_shot_done() -> void:
	PlayerStats.note_practice_ball()
	var club := clubs[club_index]
	var reading := LaunchMonitor.read(club.full_name, shot, shot_from, aim_deg)
	practice_session.add(reading)
	if monitor_panel != null:
		monitor_panel.show_reading(reading, practice_session.summary(club.full_name))
	var msg := "Carry %s    Total %s    %s" % [Units.from_yards(reading.carry_yd), Units.from_yards(reading.total_yd),
		surface_name(hole.terrain.surface_at(shot.rest.x, shot.rest.z))]
	if round_setup.chipping:
		var left := _flat_distance(shot.rest, hole.pin)
		msg = "%s from the hole" % Units.short(left, left < 6.0)
	match shot.outcome:
		ShotResult.Outcome.HOLED:
			sounds.play(&"cup")
			msg = "In the hole!"
		ShotResult.Outcome.WATER:
			sounds.play(&"splash")
			msg = "In the water."
		ShotResult.Outcome.OUT_OF_BOUNDS:
			msg = "Out of bounds."
	if range_game != null:
		var points := range_game.add_shot(shot.first_landing, shot.rest)
		msg = range_game.last_text
		if points > 0:
			sounds.play(&"cup")
		if monitor_panel != null:
			monitor_panel.show_note(range_game.status())
	hud.show_message(msg)
	hud.hint.text = HINT_WAIT
	hud.mouse_swing.reset()
	state = State.SHOT_RESULT
	result_timer = RESULT_PAUSE * 2.0


## The ball comes back to the tee for the next practice shot.
## Chipping practice (RoundSetup.chipping): a spot round the green, off
## it, CHIP_MIN to CHIP_MAX metres from the pin and mostly on the side the
## hole is played from, on ground a ball could lie on (not water, a hazard,
## out of bounds or the green). The same `spot_seed` gives the same spot.
const CHIP_MIN := 5.0
const CHIP_MAX := 35.0
static func chip_spot(t: CourseTerrain, pin: Vector3, tee: Vector3, spot_seed: int) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = spot_seed
	var back := atan2(tee.x - pin.x, tee.z - pin.z)
	for attempt in 80:
		# Widen the search the longer it takes (a green ringed by water).
		var spread := deg_to_rad(lerpf(100.0, 180.0, attempt / 80.0))
		var a := back + rng.randf_range(-spread, spread)
		var d := rng.randf_range(CHIP_MIN, CHIP_MAX)
		var x := pin.x + sin(a) * d
		var z := pin.z + cos(a) * d
		var s := t.surface_at(x, z)
		if s == Surface.Type.GREEN or s == Surface.Type.WATER or s == Surface.Type.OUT_OF_BOUNDS:
			continue
		if t.hazard_at(x, z) or not t.in_bounds(x, z):
			continue
		return Vector3(x, t.height_at(x, z), z)
	var x0 := pin.x + sin(back) * CHIP_MAX
	var z0 := pin.z + cos(back) * CHIP_MAX
	return Vector3(x0, t.height_at(x0, z0), z0)


func _practice_reset() -> void:
	ball.visible = true
	ball_at = hole.tee
	if round_setup.chipping:
		_chip_count += 1
		ball_at = chip_spot(hole.terrain, hole.pin, hole.tee, hash([round_seed, hole_index, _chip_count]))
	_place_ball(ball_at)
	strokes = 0
	_prepare_shot(false)


# --- Shot flow ---------------------------------------------------------------

func _prepare_shot(snap_camera: bool) -> void:
	state = State.AIM
	lie = hole.terrain.surface_at(ball_at.x, ball_at.z)
	# Shots from the teeing ground (the first, or again after out of bounds
	# or a stroke-and-distance drop) are teed up, whatever mown grass the
	# course paints there.
	if ball_at.distance_to(hole.tee) < 0.5 and lie == Surface.Type.FAIRWAY:
		lie = Surface.Type.TEE
	shape.reset()
	_auto_club()
	_tell_monitor()
	var target := _aim_target()
	aim_deg = rad_to_deg(atan2(target.x - ball_at.x, target.z - ball_at.z))
	hud.meter.reset()
	hud.mouse_swing.reset()
	if broadcast and hud.overlay != null:
		# The last shot's card (6 s) sat on through the next aim, over the
		# green read panel on every putt and pushing the mouse meter over to
		# the left of the golfer: it has had the result pause, and slides
		# away as the player steps up (I keeps it).
		hud.overlay.end_shot_card()
	hud.hint.text = _aim_hint()
	if hole.terrain.free_drop_at(ball_at.x, ball_at.z):
		hud.hint.text += HINT_FREE_DROP
	_fold_hints()
	_place_ball(ball_at)
	_place_golfer()
	_touch_index = -1
	_touch_started_meter = false
	_aim_ready_ms = Time.get_ticks_msec() + TOUCH_SWING_READY_MS
	_gallery_aim = 1000.0
	_clear_gallery_line()
	if gallery != null and is_instance_valid(gallery):
		gallery.watch_point(ball_at + Vector3.UP * 1.2)
	read_view = GreenRead.View.PLAY
	if lie == Surface.Type.SAND and marks != null and ball_at.distance_to(_footprints_at) > 0.01:
		_footprints_at = ball_at
		marks.add_footprints(hole.terrain, ball_at, _aim_dir(), Vector3.UP.cross(_aim_dir()), CourseMarks.stance_for(clubs[club_index]))
	_update_aim_marker()
	_update_hud()
	_aim_camera(snap_camera)
	_update_green_grid()
	_update_green_aids()
	_save_progress()
	if _is_remote():
		_wait_remote()
		return
	_caddie_read()
	if opponents[shooter] != null:
		_start_computer_turn()


## The caddie (if on) reads the player's shot; computer golfers go without.
func _caddie_read() -> void:
	if caddie == null:
		# Without the caddie at the bag, the read still shows in the TV
		# presentations (Classic Links stays as the original): the club and
		# the power to swing at, worked out through the round's physics.
		_quiet_advice()
		if (broadcast or tour) and opponents[shooter] == null and state == State.AIM and practice == null:
			_advice = CaddieAdvice.new()
			_advice.start(shot_model, clubs, hole, ball_at, lie, wind.velocity(), graphics.skill, _caddie_putt_meter())
		return
	if opponents[shooter] != null or state != State.AIM:
		caddie.step_aside()
		return
	caddie.advise(shot_model, clubs, hole, ball_at, lie, wind.velocity(), graphics.skill, _aim_dir(), _caddie_putt_meter())


## The swing has started, or the shot isn't the player's: the read goes.
func _quiet_advice() -> void:
	if caddie != null:
		caddie.quiet()
	_advice = null
	if advice_note != null:
		advice_note.clear()


## Works on the read (without the caddie figure) a little each frame, so
## the web build never stalls, and shows it once it is ready.
func _step_advice() -> void:
	if _advice == null or advice_note == null or not advice_note.text_empty():
		return
	if _advice.step_background(Caddie.PLAN_BUDGET_MS):
		advice_note.say(_advice.text)


## Settings > Caddie switched on or off.
func _set_caddie(on: bool) -> void:
	if on == (caddie != null):
		return
	_quiet_advice()
	if not on:
		caddie.note.queue_free()
		caddie.queue_free()
		caddie = null
		return
	caddie = Caddie.new()
	add_child(caddie)
	hud.add_child(caddie.note)
	if hole != null and state == State.AIM:
		_caddie_read()


## Only the meter of the swing in hand: with the mouse swing chosen the
## three-click meter steps aside (until Space starts it) and the mouse
## swing's own meter stands empty while the player aims, placed clear of
## the rest of the HUD. The first time, SwingGuide shows how it goes.
func _update_mouse_meter(paused: bool) -> void:
	var ms := hud.mouse_swing
	var aiming := (state == State.AIM or state == State.SWING) and not paused and not _replaying \
		and not camera.flying() and not hud.hand_over.visible and not hud.scorecard.visible \
		and _human_turn() and not _is_remote() and read_view == GreenRead.View.PLAY \
		and not hud.meter.is_swinging()
	var kind := _guide_kind()
	if ms.is_swinging() or (kind != SwingGuide.Kind.TOUCH and graphics.swing_method == 1 and hud.meter.phase == SwingMeter.Phase.IDLE):
		hud.meter.visible = false
	ms.putt = club_index < clubs.size() and clubs[club_index].is_putter
	ms.idle = aiming and not ms.is_swinging() and kind != SwingGuide.Kind.TOUCH \
		and (graphics.swing_method == 1 or kind == SwingGuide.Kind.STICK)
	hud.mouse_meter = ms.idle or ms.is_swinging()
	# The green read panel (only up for putts) steps left for the meter's
	# column, as "View target" drops into the three-click meter's place, so
	# long as it stays clear of the middle of the picture, the ball and the
	# line to the hole; otherwise the meter fits above or below it.
	var aside := 0.0
	var vs := get_viewport().get_visible_rect().size
	if hud.mouse_meter:
		aside = MouseSwingControl.column_width(vs.y * MouseSwingControl.METER_SHARE)
		if vs.x - 16.0 - aside - PuttingPanel.WIDTH < vs.x * 0.56:
			aside = 0.0
	putting_panel.offset_right = -16.0 - aside
	putting_panel.offset_left = putting_panel.offset_right - PuttingPanel.WIDTH
	if putting_panel.visible:
		_lift_putting_panel()
	if ms.idle:
		# Kept still through the swing, as the spin ball and the rest hide.
		ms.area = hud.mouse_meter_room()
	elif not ms.is_swinging():
		ms.area = Rect2()
	elif not ms.area.has_area():
		ms.area = hud.mouse_meter_room()
	var guide := hud.swing_guide
	if aiming and not _guide_seen[kind] and (ms.idle or ms.is_swinging() or kind == SwingGuide.Kind.TOUCH):
		var at := ms.meter_rect()
		if kind == SwingGuide.Kind.TOUCH:
			at = hud.swing_button.get_global_rect()
		guide.show_for(kind, at, hud.pieces_showing())
	else:
		guide.hide_guide()
	ms.ghost = guide.ghost() if ms.idle else -1.0


## Which way the player swings now: the swing under way, else a touch
## screen's finger, the pad if that was used last, or the mouse.
func _guide_kind() -> SwingGuide.Kind:
	if hud.mouse_swing.is_swinging():
		return _guide_kind_for(_swing_input)
	if hud.touch_pad.visible:
		return SwingGuide.Kind.TOUCH
	if _pad_last and not Input.get_connected_joypads().is_empty():
		return SwingGuide.Kind.STICK
	return SwingGuide.Kind.MOUSE


static func _guide_kind_for(source: SwingInput) -> SwingGuide.Kind:
	match source:
		SwingInput.TOUCH:
			return SwingGuide.Kind.TOUCH
		SwingInput.STICK:
			return SwingGuide.Kind.STICK
	return SwingGuide.Kind.MOUSE


## A swing made that way: its guide is done with.
func _swing_guide_learnt(kind: SwingGuide.Kind) -> void:
	if _guide_seen[kind]:
		return
	if hud.swing_guide.showing() and hud.swing_guide.kind == kind:
		hud.swing_guide.dismiss()  # saves it through _on_swing_guide_done
	else:
		_on_swing_guide_done(kind)


func _on_swing_guide_done(kind: SwingGuide.Kind) -> void:
	_guide_seen[kind] = true
	SwingGuide.mark_seen(kind)


## K while aiming: switch between the 3-click meter and the mouse swing,
## kept for the next rounds (Settings > Swing and the round setup too).
func _toggle_swing_method() -> void:
	graphics.swing_method = 1 - graphics.swing_method
	graphics.save()
	hud.hint.text = _aim_hint()
	if hole != null and state == State.AIM:
		_update_green_aids()  # the fixed putt meters are the 3-click meter's
	hud.show_message("Mouse swing: hold the left button, pull the mouse back, then push it forward" if graphics.swing_method == 1 \
			else "3-click swing: click (or Space) to start, set the power, then on the white line", 3.0)


## The aiming keys, with the swing the settings chose.
func _aim_hint() -> String:
	if hud.touch_pad.visible:
		return HINT_AIM_TOUCH
	var swing: String = HINT_AIM_MOUSE if graphics.swing_method == 1 else HINT_AIM_METER
	if practice != null:
		return HINT_PRACTICE % swing
	var extra := HINT_OBJECTS if _objects_viewable() else ""
	if round_setup != null and round_setup.practice:
		extra = "    N/B: next/previous hole"
	var text := HINT_AIM % [swing, extra]
	if not Input.get_connected_joypads().is_empty():
		text += HINT_AIM_PAD
	return text


static func _objects_viewable() -> bool:
	return not OS.has_feature("web")


func _process_aim(delta: float) -> void:
	var turn := 0.0
	if KeyRemap.held(KEY_LEFT, "ui_left"):
		turn += 1.0
	if KeyRemap.held(KEY_RIGHT, "ui_right"):
		turn -= 1.0
	if turn == 0.0:
		if not _aim_drag:
			_clear_gallery_line()
		return
	var rate := PUTT_AIM_RATE_DEG if clubs[club_index].is_putter else AIM_RATE_DEG
	if Input.is_key_pressed(KEY_SHIFT) or _pad_held(JOY_BUTTON_LEFT_SHOULDER):
		rate *= 0.2
	_turn_aim(turn * rate * delta)


## Turns the aim `deg` degrees (positive to the golfer's left) and moves the
## golfer, the aim marker, the HUD and the camera with it.
func _turn_aim(deg: float) -> void:
	aim_deg = wrapf(aim_deg + deg, -180.0, 180.0)
	_place_golfer()
	_update_aim_marker()
	_update_hud()
	camera.glide_aim = true
	_aim_camera(false)
	camera.glide_aim = false


## The things the terrain can hide from the camera this hole: tree
## batches tagged with their cell reach (CourseObjects._add_trees,
## DesignedTerrain._add_distant_trees) and placed objects tagged with
## their height. A batch's node sits at its cell's centre, a placed
## object's at the object, and both stand on parents at the origin, so
## the global position is the place to judge from. The camera the last
## check ran from is forgotten, so the first update after a hole change
## always runs.
func _register_occludables() -> void:
	_occludables.clear()
	_occlusion_camera = Vector3.INF
	_occlusion_timer = 0.0
	_occlusion_index = 0
	if hole_root == null:
		return
	for c in hole_root.find_children("*", "Node3D", true, false):
		var node := c as Node3D
		if node == null:
			continue
		if node.has_meta("occlusion_reach"):
			_occludables.append({"node": node, "height": float(node.get_meta("occlusion_height", OCCLUSION_TREE_HEIGHT_M)), "reach": float(node.get_meta("occlusion_reach"))})
		elif node.has_meta("occlusion_height"):
			_occludables.append({"node": node, "height": float(node.get_meta("occlusion_height")), "reach": 0.0})


## Hides what the terrain hides from the camera, and shows it again when
## the camera rounds the hill. Throttled (and only once the camera has
## moved), so a hole's few hundred batches cost a few dozen height
## samples each at most twice a second — and a sweep is spread over
## frames at OCCLUSION_BUDGET_MS a frame, so it never stalls one frame
## the way judging every batch at once did. Off in the settings, or
## without a camera or a hole, nothing hides. Near things never hide: a
## tree beside the player popping out would read as a bug, a wood 60 m
## off reads as haze.
func _update_occlusion(delta: float) -> void:
	_occlusion_timer -= delta
	if _occludables.is_empty():
		return
	if _occlusion_index == 0:
		if _occlusion_timer > 0.0:
			return
		if graphics == null or not graphics.terrain_occlusion or hole == null or hole.terrain == null:
			return
		var camera := get_viewport().get_camera_3d()
		if camera == null:
			return
		var eye := camera.global_position
		if _occlusion_camera != Vector3.INF and eye.distance_to(_occlusion_camera) < OCCLUSION_MOVE_M:
			_occlusion_timer = OCCLUSION_INTERVAL_S
			return
		_occlusion_camera = eye
		_occlusion_eye = eye
	if hole == null or hole.terrain == null:
		_occlusion_index = 0
		return
	var terrain := hole.terrain
	var deadline := Time.get_ticks_usec() + int(OCCLUSION_BUDGET_MS * 1000.0)
	while _occlusion_index < _occludables.size():
		var entry: Dictionary = _occludables[_occlusion_index]
		var node := entry["node"] as Node3D
		if node == null or not is_instance_valid(node):
			_occludables.remove_at(_occlusion_index)
			continue
		var height := float(entry["height"])
		var hidden := false
		if _occlusion_eye.distance_to(node.global_position) >= OCCLUSION_MIN_DIST_M:
			if float(entry["reach"]) > 0.0:
				hidden = TerrainOcclusion.batch_hidden(terrain, _occlusion_eye, node.global_position, float(entry["reach"]), height)
			else:
				hidden = TerrainOcclusion.hidden_by_terrain(terrain, _occlusion_eye, node.global_position + Vector3.UP * height)
		var want := not hidden
		if node.visible != want:
			node.visible = want
		_occlusion_index += 1
		if Time.get_ticks_usec() >= deadline:
			return
	_occlusion_index = 0
	_occlusion_timer = OCCLUSION_INTERVAL_S


## Keeps the gallery out of the line of play (Gallery.clear_line): when
## the shot is set up, and again once the aim has settled on a new line.
func _clear_gallery_line() -> void:
	if gallery == null or not is_instance_valid(gallery):
		return
	if absf(angle_difference(deg_to_rad(aim_deg), deg_to_rad(_gallery_aim))) < deg_to_rad(GALLERY_RECLEAR_DEG):
		return
	_gallery_aim = aim_deg
	gallery.clear_line(ball_at, _aim_dir(), _flat_distance(ball_at, hole.pin) - 3.0)


static func _pad_held(button: JoyButton) -> bool:
	for pad in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(pad, button):
			return true
	return false


## A rig that signals `struck` is given this long past its impact_delay as
## a fallback: the ball leaves on the frame it draws the face on the ball.
const STRIKE_SLACK := 0.25


## Seconds the ball waits for the club to come down to it.
func _impact_wait(putting: bool) -> float:
	if golfer == null:
		return 0.0
	var wait := golfer.putt_impact_delay() if putting else golfer.impact_delay()
	if wait > 0.0 and golfer.strikes():
		if not golfer.struck.is_connected(_on_golfer_struck):
			golfer.struck.connect(_on_golfer_struck.bind(golfer))
		wait += STRIKE_SLACK
	return wait


## The golfer's club face is on the ball this frame: it leaves now (the
## next frame's flight starts from here).
func _on_golfer_struck(rig: GolferRig) -> void:
	if rig == golfer and _launch_wait > 0.0:
		_launch_wait = minf(_launch_wait, 1e-6)


## Counts down the club's way to the ball; true while the ball still waits.
## The strike sounds as it ends.
func _waiting_for_impact(delta: float) -> bool:
	if _launch_wait <= 0.0:
		return false
	_launch_wait -= delta
	if _launch_wait > 0.0:
		return true
	sounds.play_detail(&"hit", _strike_sound)
	return false


func _process_flight(delta: float) -> void:
	if _waiting_for_impact(delta):
		return
	shot_time += delta
	var p := shot.position_at(shot_time)
	_place_ball(p)
	_draw_trail(shot.sample_index_at(shot_time), p)
	if shot_time >= _voice_flight_at:
		_voice_flight_at = INF
		if voice != null:
			voice.say(_voice_flight)
	if shot_time >= _land_time:
		_land_time = INF
		_play_landing()
		if voice != null:
			voice.say(_voice_landing)
	_crowd_follow(p)
	if shot_time >= shot.time_s:
		_complete_flight()


## The gallery lives the ball's last yards with it: a rising "ooh" as a
## shot from off the green, or a long putt, runs at the hole (it was heard
## only once the ball had stopped). The roar or groan still comes at the end.
func _crowd_follow(p: Vector3) -> void:
	if _crowd_built or not _crowd_on() or not broadcast or shot.outcome == ShotResult.Outcome.WATER:
		return
	if shot_time < RoundCamera.time_near(shot, shot.first_landing) or shot_time > shot.time_s - 0.4:
		return
	if crowd_should_build(_flat_distance(p, hole.pin), _shot_from_pin, clubs[club_index].is_putter):
		_crowd_built = true
		_play_heard(&"crowd_ooh", {}, hole.pin)


## True when a ball `to_pin_m` from the hole, played from `from_m`, is
## close enough for the gallery to start willing it in.
static func crowd_should_build(to_pin_m: float, from_m: float, putting: bool) -> bool:
	if putting:
		return from_m > 6.0 and to_pin_m < 1.2
	return from_m > 25.0 and to_pin_m < maxf(2.0, from_m * 0.04)


## A struck full swing worth a PURE: near full power and on the snap line
## (within one meter position). Not for putts, chips, computers or a
## launch monitor's shots.
static func is_pure_strike(power: float, accuracy: float, putter: bool, chip: bool, not_player: bool) -> bool:
	return not putter and not chip and not not_player and power >= 0.85 and absf(accuracy) <= 1.0 / 15.0 + 1e-4


## BIRDIE / EAGLE / HOLE IN ONE as the ball drops, and CHIP-IN or a long
## putt holed for par.
func _badge_hole_out() -> void:
	var b := ScoreBadge.for_score(strokes, hole.par)
	var putting := clubs[club_index].is_putter
	var sub := ""
	if shot.outcome == ShotResult.Outcome.HOLED and strokes > 1:
		if not putting:
			sub = "Chip-in" if _shot_from_pin < 30.0 else "Holed from %s" % Units.long(_shot_from_pin)
		elif _shot_from_pin * FEET_PER_METRE >= 20.0:
			sub = "%s putt" % Units.short(_shot_from_pin)
	if b.is_empty():
		if sub.is_empty() or strokes > hole.par:
			return
		b = [sub, ScoreBadge.PURE]
		sub = ""
	var who := "" if players.size() == 1 else scoring.names[shooter]
	hud.badge.pop(b[0], sub if who.is_empty() else (who + ("  ·  " + sub if not sub.is_empty() else "")), b[1], true)


## The ball's first bounce, by the ground it lands on and how hard.
func _play_landing() -> void:
	var t := RoundCamera.time_near(shot, shot.first_landing)
	var speed := (shot.position_at(t) - shot.position_at(t - 0.05)).length() / 0.05
	_play_heard(&"land", {
		"surface": hole.terrain.surface_at(shot.first_landing.x, shot.first_landing.z), "speed": speed},
		shot.first_landing)
	if marks != null:
		var came := shot.position_at(t) - shot.position_at(t - 0.05)
		marks.add_landing(hole.terrain, shot.first_landing, Vector3(came.x, 0.0, came.z), speed)


## Plays a sound made at `at` as it would be heard where the camera
## stands: late by the time sound takes to get there, and fainter with
## distance (SoundBank.heard_from). From the tee a drive's bounce arrives
## most of a second after you see it; from a camera beside the green it's
## instant.
func _play_heard(event: StringName, detail: Dictionary, at: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	var heard := SoundBank.heard_from(cam.global_position.distance_to(at) if cam != null else 0.0)
	detail["gain_db"] = heard.gain_db
	if heard.delay_s < 0.03:
		sounds.play_detail(event, detail)
	else:
		get_tree().create_timer(heard.delay_s).timeout.connect(sounds.play_detail.bind(event, detail))


func _complete_flight() -> void:
	_launch_wait = 0.0
	shot_time = shot.time_s
	_place_ball(shot.rest)
	_draw_trail(shot.points.size() - 1, shot.rest)
	if practice != null:
		_practice_result()
		return
	if round_setup.practice:
		_practice_shot_done()
		return
	var strokes_before := strokes
	strokes += 1
	_count_stats(strokes_before)
	_note_drive(strokes_before)
	_note_player_stats(strokes_before)
	shot_log.append("%s %d: %s from %s %.0f m, %s, %.1f m left on %s" % [
		scoring.names[shooter], strokes, clubs[club_index].short_name, surface_name(lie),
		_flat_distance(shot_from, hole.pin), ShotResult.Outcome.keys()[shot.outcome],
		_flat_distance(shot.rest, hole.pin), surface_name(hole.terrain.surface_at(shot.rest.x, shot.rest.z))] + _cpu_plan_note)
	_cpu_plan_note = ""
	if voice != null:
		var rest_pin := _flat_distance(shot.rest, hole.pin)
		var past := Vector2(shot.rest.x - hole.pin.x, shot.rest.z - hole.pin.z).dot(Vector2(hole.pin.x - shot_from.x, hole.pin.z - shot_from.z)) > 0.0
		voice.say(GolferVoice.event_for(shot, hole.terrain.surface_at(shot.rest.x, shot.rest.z), clubs[club_index].is_putter,
			strokes == 1, hole.par, strokes, rest_pin, _shot_from_pin, past))
	if broadcast:
		_report_shot()
	if tour:
		_tour_dots.append([shot.rest, shooter])
	var msg := ""
	match shot.outcome:
		ShotResult.Outcome.HOLED:
			_play_heard(&"cup", {}, hole.pin)
			ball.visible = false
			_hole_out(false)
			return
		ShotResult.Outcome.WATER:
			_play_heard(&"splash", {}, shot.rest)
			strokes += 1
			ball_at = shot.rest
			_water_entry = DropRules.water_entry(shot.points, hole.terrain)
			_drop_pending = true
			msg = "Water hazard. One-stroke penalty, take a drop."
			if golfer:
				golfer.play(&"upset")
		ShotResult.Outcome.OUT_OF_BOUNDS:
			strokes += 1
			ball_at = shot_from
			msg = "Out of bounds. Stroke and distance."
			if golfer:
				golfer.play(&"upset")
		_:
			ball_at = shot.rest
			# On, under or against a grandstand: free relief, dropped clear.
			var relief := gallery.stand_relief(ball_at, hole.pin) if gallery != null and is_instance_valid(gallery) else Vector3.INF
			if relief != Vector3.INF:
				ball_at = relief
			var s := hole.terrain.surface_at(ball_at.x, ball_at.z)
			# Broadcast has its shot card for this; a second line under it
			# said the same again.
			if broadcast:
				msg = ""
			elif clubs[club_index].is_putter:
				msg = "%s to go" % Units.short(_flat_distance(ball_at, hole.pin))
			else:
				msg = "%s    Carry %s    Total %s" % [surface_name(s), Units.long(shot.carry_m), Units.long(shot.total_m)]
			if golfer and clubs[club_index].is_putter and _shot_from_pin < SLUMP_PUTT:
				golfer.play(&"slump")
			if relief != Vector3.INF:
				msg = "Grandstand: free relief, dropped clear of it."
	if _gimme_now():
		_concede_putt()
		return
	if round_setup.mode == GameModes.Mode.SCRAMBLE and players[current].members.size() > 1:
		msg = _scramble_shot(strokes_before, msg)
	if strokes >= _pickup_at():
		# A penalty on the last shot can't take the card past the limit.
		strokes = mini(strokes, _pickup_at())
		_hole_out(true)
		return
	if players.size() > 1 and not msg.is_empty():
		msg = scoring.names[shooter] + ": " + msg
	if not msg.is_empty() or not broadcast:
		hud.show_message(msg)
	hud.hint.text = HINT_WAIT
	# The mouse or touch swing's meter has had its say during the flight;
	# left up, it sat on top of the shot card.
	hud.mouse_swing.reset()
	state = State.SHOT_RESULT
	result_timer = RESULT_PAUSE
	if graphics.quick_pace:
		result_timer = QUICK_PUTT_PAUSE if clubs[club_index].is_putter else QUICK_RESULT_PAUSE
	if _can_mulligan():
		hud.hint.text = HINT_WAIT + "    U: mulligan"
		result_timer = RESULT_PAUSE * 2.0


## Fairways, greens in regulation and putts for the ball just played:
## `strokes_before` is its score before this shot.
func _count_stats(strokes_before: int) -> void:
	var p := players[current]
	if lie == Surface.Type.GREEN:
		p.putts += 1
	var holed := shot.outcome == ShotResult.Outcome.HOLED
	var on_ground := holed or not (shot.outcome == ShotResult.Outcome.WATER or shot.outcome == ShotResult.Outcome.OUT_OF_BOUNDS)
	var rest: int = hole.terrain.surface_at(shot.rest.x, shot.rest.z) if on_ground else Surface.Type.WATER
	if strokes_before == 0 and hole.par >= 4:
		p.fairway = 1 if holed or (on_ground and rest == Surface.Type.FAIRWAY) else 0
	# On the green (or in the hole) with two putts left for par.
	if strokes_before + 1 <= hole.par - 2 and (holed or (on_ground and rest == Surface.Type.GREEN)):
		p.gir = true


## Scramble: keeps this shot if it is the team's best so far. Until everyone
## has hit, the next partner plays from the same spot; then the team moves to
## the best ball and the round of shots counts once (with that shot's
## penalty, if it had one).
func _scramble_shot(strokes_before: int, msg: String) -> String:
	var p := players[current]
	# A shot in the water is dropped where the rules put it best, so the team
	# compares (and may play) a ball on dry land. The drop is never taken
	# from a spot the team doesn't keep.
	if _drop_pending:
		_drop_pending = false
		var zones := _drop_zones_for(DropRules.Reason.WATER, _water_entry, false)
		ball_at = zones[DropRules.best(zones, hole.pin)].spot
		msg = "Water hazard. One-stroke penalty, dropped."
	var add := strokes - strokes_before
	var s := hole.terrain.surface_at(ball_at.x, ball_at.z)
	var score := add + OpponentSkill.expected_strokes(_flat_distance(ball_at, hole.pin), s)
	if p.round_best.is_empty() or score < float(p.round_best.score):
		p.round_best = {"at": ball_at, "add": add, "score": score, "by": shooter}
	p.round_turn += 1
	if p.round_turn < p.members.size():
		strokes = strokes_before
		ball_at = shot_from
		return msg
	strokes = strokes_before + int(p.round_best.add)
	ball_at = p.round_best.at
	var by: int = p.round_best.by
	p.round_turn = 0
	p.round_best = {}
	var pick := "The team plays %s's ball." % scoring.names[by]
	return pick if msg.is_empty() else msg + "\n" + pick


func _after_result() -> void:
	_stop_replay()
	hud.show_message("")
	_clear_trail()
	if practice != null:
		_practice_drop()
		return
	if round_setup.practice:
		_practice_reset()
		return
	if _drop_pending:
		_drop_pending = false
		_begin_drop(DropRules.Reason.WATER)
		return
	_pass_turn()


## The current player's shot is over: whoever plays next takes over.
func _pass_turn() -> void:
	_store_turn()
	var next := _next_player()
	if next < 0:
		_finish_hole()
		return
	if _start_drive(next):
		return
	_take_turn(next)


func _take_turn(next: int) -> void:
	if next == current and _shooter_of(next) == shooter:
		_prepare_shot(false)
	else:
		_begin_turn(next, true)
		if players.size() > 1:
			# The last player's shot card would sit over the next player's
			# aim, as if it were theirs.
			hud.overlay.hide_shot_card()
			hud.show_message("%s to play" % scoring.names[shooter], 1.5)


# --- Golf buggy --------------------------------------------------------------

## Settings > Golf buggy switched on or off.
func _set_buggy(on: bool) -> void:
	if on == (buggy != null):
		return
	if not on:
		if state == State.DRIVE:
			_skip_drive()
		buggy.queue_free()
		buggy = null
		return
	buggy = GolfBuggy.new()
	add_child(buggy)
	buggy.set_bags(players.size())
	if hole != null:
		_park_buggy(ball_at)


## Leaves the buggy beside `p`, off the line to the pin.
func _park_buggy(p: Vector3) -> void:
	var spot := BuggyDrive.parking_spot(hole.terrain, p, hole.pin)
	buggy.park(spot, rad_to_deg(atan2(hole.pin.x - spot.x, hole.pin.z - spot.z)), hole.terrain)


## Drives to ball `next` if the buggy is on, a person plays it and it is
## far enough away; false to play on at once.
func _start_drive(next: int) -> bool:
	if buggy == null or opponents[_shooter_of(next)] != null:
		return false
	# Online, only the player's own game drives them to their ball.
	if online != null and not online.owns(_shooter_of(next)):
		return false
	var to := players[next].at
	if _flat_distance(buggy.drive.position, to) < DRIVE_MIN_M:
		return false
	_drive_to = next
	state = State.DRIVE
	# The golfer (and caddie) are aboard, the golfer at the wheel.
	if golfer:
		golfer.visible = false
	var shooter := _shooter_of(next)
	buggy.seat_driver(true, _looks[shooter] if shooter < _looks.size() else null)
	# Nothing about the shot on screen while driving: just the hint and the wind.
	# The last shot's card was someone else's (often a computer's), and the
	# score bug names who is driving to their ball.
	if broadcast:
		hud.overlay.hide_shot_card()
		var st := _status(false)
		st.player = scoring.names[shooter]
		st.stroke = players[next].strokes + 1
		hud.overlay.set_status(st)
	_drive_hidden.clear()
	for c: CanvasItem in [hud.meter, hud.info, hud.shot_panel, hud.windows, hud.tour, hud.mouse_swing]:
		if c != null and c.visible:
			c.visible = false
			_drive_hidden.append(c)
	_quiet_advice()
	if caddie != null:
		caddie.step_aside()
	aim_marker.position = Vector3(to.x, hole.terrain.height_at(to.x, to.z) + AIM_LIFT, to.z)
	_aim_ring.inner_radius = aim_style(broadcast).inner
	_aim_mat.albedo_color = aim_style(broadcast).colour
	aim_marker.scale = _aim_marker_scale(2.5)
	aim_marker.visible = true
	ball.visible = true
	hud.show_message("")
	return true


func _process_drive(delta: float) -> void:
	# Arrows, WASD, a pad's stick or d-pad (analog), or a finger dragged on the screen.
	var throttle := Input.get_axis("ui_down", "ui_up") - _drive_stick.y
	if Input.is_key_pressed(KEY_W):
		throttle += 1.0
	if Input.is_key_pressed(KEY_S):
		throttle -= 1.0
	var steer := Input.get_axis("ui_right", "ui_left") - _drive_stick.x
	if Input.is_key_pressed(KEY_A):
		steer += 1.0
	if Input.is_key_pressed(KEY_D):
		steer -= 1.0
	throttle = clampf(throttle, -1.0, 1.0)
	steer = clampf(steer, -1.0, 1.0)
	buggy.step(delta, throttle, steer, hole.terrain)
	var view: Array = buggy.chase(delta, hole.terrain)
	camera.position = view[0]
	camera.look_at(view[1])
	var to := players[_drive_to].at
	var left := _flat_distance(buggy.drive.position, to)
	hud.hint.text = (HINT_DRIVE_TOUCH if hud.touch_pad.visible else HINT_DRIVE) % Units.long(left)
	var s := hole.terrain.surface_at(to.x, to.z)
	var arrive := DRIVE_ARRIVE_GREEN_M if s == Surface.Type.GREEN or s == Surface.Type.FRINGE else DRIVE_ARRIVE_M
	if left < arrive and absf(buggy.drive.speed) < 0.5 and throttle <= 0.0:
		_end_drive()


## A finger on the screen while driving is a stick: drag up from where it
## went down to drive, down to reverse, sideways to steer. A tap skips the
## drive. Clicks the platform makes up from touches are ignored, so a drag
## doesn't also skip.
func _drive_touch_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and (event as InputEventMouseButton).device == InputEvent.DEVICE_ID_EMULATION:
		return true
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _drive_touch >= 0 or hud.touch_pad.covers(t.position):
				return false
			_drive_touch = t.index
			_drive_touch_from = t.position
			_drive_touch_moved = false
			return true
		if t.index != _drive_touch:
			return false
		_drive_touch = -1
		_drive_stick = Vector2.ZERO
		if not _drive_touch_moved:
			_skip_drive()
		return true
	if event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index != _drive_touch:
			return false
		var off := d.position - _drive_touch_from
		if off.length() > DRIVE_TAP_PX:
			_drive_touch_moved = true
		_drive_stick = (off / DRIVE_STICK_PX).clamp(-Vector2.ONE, Vector2.ONE)
		return true
	return false


## Space during a drive: the buggy is parked by the ball and play goes on.
func _skip_drive() -> void:
	_park_buggy(players[_drive_to].at)
	_end_drive()


func _end_drive() -> void:
	var next := _drive_to
	_drive_to = -1
	_drive_touch = -1
	_drive_stick = Vector2.ZERO
	if buggy != null:
		buggy.seat_driver(false)
	for c in _drive_hidden:
		if is_instance_valid(c):
			c.visible = true
	_drive_hidden.clear()
	state = State.SHOT_RESULT  # in between, until the turn begins
	_take_turn(next)


## The current player is done with the hole: holed, or picked up at the
## pick-up score (_pickup_at). The hole ends when everyone is.
func _hole_out(picked_up: bool) -> void:
	_store_turn()
	_drop_pending = false
	var p := players[current]
	p.holed = not picked_up
	p.picked_up = picked_up
	var title := "Picked up" if picked_up else Scorecard.score_name(strokes, hole.par)
	if not picked_up:
		_badge_hole_out()
	if not picked_up and strokes < hole.par:
		if _crowd_on():
			sounds.play(&"applause")
		_caption_crowd(Commentary.Crowd.POLITE)
		if golfer:
			# A fist pump for a birdie; both arms up for an eagle or better.
			golfer.play(&"fist_pump" if strokes == hole.par - 1 else &"celebrate")
	if _next_player() < 0:
		_finish_hole()
		return
	_update_markers()
	hud.show_message("%s: %s   %d on the par %d." % [_side_name(current), score_title(title, strokes, hole.par), strokes, hole.par])
	hud.hint.text = HINT_WAIT
	state = State.SHOT_RESULT
	result_timer = RESULT_PAUSE


## True for the person's own players: not a computer golfer, nor another
## person online. Only their shots and holes go into PlayerStats.
func _counts_for_me(i: int) -> bool:
	return round_setup != null and not round_setup.is_computer(i) and (online == null or online.owns(i))


## The play-time clock (PlayerStats, PlayCount, Support): runs while the
## round or the range is in front, not paused, with someone at the controls.
func _tick_play_clock(delta: float, paused: bool) -> void:
	var runs := not paused and get_window().has_focus() and Time.get_ticks_msec() - _last_input_ms <= int(PlayerStats.IDLE_S * 1000.0)
	if runs != _clock_ran:
		_clock_ran = runs
		if not runs:
			PlayCount.flush()
			PlayerStats.save()
	if not runs:
		return
	# A frame hitch (loading a hole) is not play.
	var dt := minf(delta, 0.5)
	PlayerStats.add_play_time(dt)
	PlayCount.add_play(dt)


func _finish_hole(add_stats := true) -> void:
	for i in players.size():
		var p := players[ball_of[i]]
		scoring.cards[i].record(hole_index, p.strokes)
		if i < opponents.size() and opponents[i] != null:
			opponents[i].end_hole(p.strokes - hole.par)
		if _counts_for_me(i):
			PlayerStats.note_hole(course.course_name, hole.par, p.strokes, p.picked_up)
			if add_stats:
				PlayerStats.note_green(p.gir)
		if not add_stats:
			continue
		var st := round_stats[i]
		if p.fairway >= 0:
			st.fairway_holes += 1
			st.fairways += p.fairway
		st.gir += 1 if p.gir else 0
		st.putts += p.putts
		st.holes += 1
	state = State.HOLE_DONE
	if broadcast and not _replaying and hole != null:
		camera.hole_out_view(hole.pin, hole.pin - shot_from)
	if _tournament != null:
		var done := card.holes_played()
		_update_tournament_board(done - 1, done)
	if players.size() == 1:
		var p := players[0]
		var title := "Picked up" if p.picked_up else Scorecard.score_name(p.strokes, hole.par)
		hud.show_message("%s   %d on the par %d.   Round: %s" % [score_title(title, p.strokes, hole.par), p.strokes, hole.par, Scorecard.format_to_par(card.to_par())])
	else:
		var parts: Array[String] = []
		for i in players.size():
			var p := players[i]
			if p.inactive:
				continue
			parts.append("%s %d%s" % [_side_name(i), p.strokes, " (picked up)" if p.picked_up else ""])
		var text := "   ".join(parts)
		var result := scoring.hole_result(hole_index)
		if not result.is_empty():
			text += "\n" + result
		hud.show_message(text)
	_update_honour()
	_update_markers()
	hud.scorecard.show_round(scoring, _round_name())
	hud.hint.text = HINT_WAIT
	result_timer = COMPUTER_HOLE_PAUSE
	_update_hud()
	_save_progress()


## The lowest score on the hole tees off first on the next; ties keep their
## order.
func _update_honour() -> void:
	var order := honour.duplicate()
	order.sort_custom(_tees_off_before)
	honour = order


func _tees_off_before(a: int, b: int) -> bool:
	var sa := players[a].strokes
	var sb := players[b].strokes
	return sa < sb or (sa == sb and honour.find(a) < honour.find(b))


func _next_hole() -> void:
	_stop_replay()
	if hole_index + 1 < holes.size() and not scoring.decided():
		start_hole(hole_index + 1)
		return
	state = State.ROUND_DONE
	SavedRound.clear()
	for p in players:
		p.marker.visible = false
	var text := "Round complete. " + scoring.winner_text()
	# In a Career or stroke-play tournament round the group's lowest score
	# doesn't "win" anything: the event report says where everyone stands.
	if not round_setup.career.is_empty() or (_tournament != null and _tournament.format != Tournament.Format.MATCH
			and _tournament.format != Tournament.Format.SKINS):
		text = "Round complete."
	if players.size() == 1 and round_setup.mode == GameModes.Mode.STROKE:
		text = "Round complete: %d (%s)." % [card.total_strokes(), Scorecard.format_to_par(card.to_par())]
		if scoring.handicaps:
			var net := scoring.scored_card(0)
			text += "  Net %d (%s)." % [net.total_strokes(), Scorecard.format_to_par(net.to_par())]
	var records := _record_rounds()
	_save_record()
	for i in scoring.player_count():
		if _counts_for_me(i) and scoring.cards[i].holes_played() == scoring.cards[i].pars.size():
			PlayerStats.note_round_done(course.course_name, scoring.cards[i].pars.size(), scoring.cards[i].total_strokes(), scoring.cards[i].to_par())
	PlayerStats.write_summary()
	PlayCount.flush()
	if not round_setup.daily.is_empty() and card.holes_played() == card.pars.size():
		var best := DailyRound.record(round_setup.daily, card.to_par())
		text += "\nDaily round: best today %s, %d in a row." % [Scorecard.format_to_par(best), DailyRound.streak(round_setup.daily)]
	if round_setup.challenge != null:
		text += "\nTheir round: " + round_setup.challenge.summary()
	if not records.is_empty():
		text += "\n" + records
	if not round_setup.career.is_empty():
		var report := _record_career()
		if not report.is_empty():
			text = report + "\n" + text
	if not round_setup.tournament.is_empty():
		var report := _record_tournament()
		if not report.is_empty():
			text = report + "\n" + text
	hud.show_message(text)
	if not round_setup.daily.is_empty() and card.holes_played() == card.pars.size() and not round_setup.play_through:
		_send_daily(text)
	hud.scorecard.show_round(scoring, _round_name(), "Final")
	if not round_setup.play_through and card.holes_played() >= mini(9, card.pars.size()) and Support.thank_once():
		hud.scorecard.show_support()
	hud.hint.text = HINT_DONE
	if not round_setup.career.is_empty():
		hud.hint.text = HINT_CAREER_DONE
	elif not round_setup.tournament.is_empty():
		hud.hint.text = HINT_TOURNAMENT_DONE


## Puts a finished daily round on the online leaderboard (DailyBoard) and
## adds where it came to `text`, the round's closing message. Does nothing
## without a server; a slow or missing connection never holds the game up.
func _send_daily(text: String) -> void:
	if not OnlineSettings.available() or record == null:
		return
	var http := HTTPRequest.new()
	http.timeout = 20.0
	add_child(http)
	http.request_completed.connect(func(result: int, _code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		var d: Variant = JSON.parse_string(body.get_string_from_utf8())
		var line := ""
		if result == HTTPRequest.RESULT_SUCCESS and d is Dictionary:
			line = DailyBoard.reply_text(d)
		elif result != HTTPRequest.RESULT_SUCCESS:
			line = "Daily leaderboard: no connection, so this round isn't on it."
		if not line.is_empty() and state == State.ROUND_DONE:
			hud.show_message(text + "\n" + line))
	var body := DailyBoard.submission(record, scoring.names[0], card.total_par())
	if http.request(DailyBoard.url(OnlineSettings.server(), round_setup.daily), ["Content-Type: application/json"],
			HTTPClient.METHOD_POST, body) != OK:
		http.queue_free()


## Keeps the finished round in user://replays/ (RoundRecord).
func _save_record() -> void:
	record.finished = true
	record.cards.clear()
	for c in scoring.cards:
		record.cards.append(c.strokes.duplicate())
	if record_rounds and not round_setup.play_through:
		record.save()


## Adds each person's finished card to their profile and says what it did to
## their handicap index. Rounds that stop early, or are shorter than nine
## holes, don't count.
func _record_rounds() -> String:
	if round_setup.play_through:
		return ""  # practice
	if GameModes.shared_ball(round_setup.mode):
		return ""  # team scores, not the players' own
	var profiles := PlayerProfiles.load_saved()
	var date := Time.get_date_string_from_system()
	var lines: Array[String] = []
	for i in scoring.player_count():
		# Computer golfers keep no profile, nor do the other people online.
		if round_setup.is_computer(i) or (online != null and not online.owns(i)):
			continue
		var player := scoring.names[i]
		var before := profiles.index_of(player)
		var usual := profiles.career(player)
		var was := profiles.records(player)
		if not profiles.record_round(player, scoring.cards[i], scoring.ranks, course.course_name, date, round_stats[i]):
			continue
		var who := "" if scoring.player_count() == 1 else player + ": "
		var vs := PlayerProfiles.round_vs_usual(round_stats[i], usual)
		if not vs.is_empty():
			lines.append(who + vs)
		for line in PlayerProfiles.new_records(was, profiles.records(player), course.course_name, scoring.cards[i].pars.size()):
			lines.append(who + line)
		var after := profiles.index_of(player)
		if after == Handicap.NONE:
			var left := 3 - profiles.rounds(player).size()
			lines.append("%s: %d more round%s for a handicap index." % [player, left, "" if left == 1 else "s"])
		elif before == Handicap.NONE or before == after:
			lines.append("%s's handicap index: %s." % [player, Handicap.format(after)])
		else:
			lines.append("%s's handicap index: %s (was %s)." % [player, Handicap.format(after), Handicap.format(before)])
	if not lines.is_empty():
		profiles.save()
	return "\n".join(lines)


## A Career round (RoundSetup.career): adds everyone's finished card to the
## event (Career.record_round) and says what it meant. The person is seat 0.
## A tournament round (RoundSetup.tournament): adds the group's cards to the
## tournament (the field was simulated alongside).
func _record_tournament() -> String:
	var t := Tournament.load_saved()
	if t == null:
		return ""
	var pars: Array[int] = []
	var stroke_index: Array[int] = []
	for h in holes:
		pars.append(h.par)
		stroke_index.append(h.stroke_index)
	var text := t.record_round(round_setup.tournament, _tournament_cards(), pars, stroke_index)
	if text.is_empty():
		return ""
	t.save()
	Tournament.open_on_menu = true
	_tournament = null
	return text


## The person's group's hole scores so far, by name.
func _tournament_cards() -> Dictionary:
	var out := {}
	for i in scoring.player_count():
		out[scoring.names[i]] = Array(scoring.cards[i].strokes)
	return out


## The live tournament leaderboard for the ticker, the Tour rail and the
## captions, after the person has played `after` holes (`before` at the last
## update): the field's birdies near the top in between become captions.
func _update_tournament_board(before: int, after: int) -> void:
	var t := _tournament
	if t == null:
		return
	_career_board.clear()
	if t.format == Tournament.Format.MATCH or t.format == Tournament.Format.SKINS:
		return
	var real := _tournament_cards()
	_career_board.append("LEADERBOARD")
	var rows := t.live_rows(after, real)
	for k in mini(5, rows.size()):
		var row: Dictionary = rows[k]
		_career_board.append(("%s  %s  %s%s" % [row.pos, row.name, t._value_text(int(row.total)),
			"" if int(row.thru) == 0 or int(row.thru) >= holes.size() else "  (%d)" % int(row.thru)]).to_upper())
	if before >= 0 and after > before:
		var news := t.live_news(before, after, 10, real)
		if not news.is_empty():
			if hud.broadcast:
				hud.overlay.caption(news[-1].to_upper(), 5.0)
			else:
				hud.show_message(news[-1], 4.0)


## How many strokes (or points) player `i` is behind the tournament lead
## now, or -1 outside a stroke or Stableford tournament.
func _tournament_gap(i: int) -> int:
	var t := _tournament
	if t == null or t.format == Tournament.Format.MATCH or t.format == Tournament.Format.SKINS:
		return -1
	var rows := t.live_rows(card.holes_played(), _tournament_cards())
	if rows.is_empty():
		return -1
	var lead := int(rows[0].total)
	for row: Dictionary in rows:
		if str(row.name) == scoring.names[i]:
			var gap := lead - int(row.total) if t.format == Tournament.Format.STABLEFORD else int(row.total) - lead
			return maxi(0, gap)
	return -1


func _record_career() -> String:
	var c := Career.load_saved()
	if c == null:
		return ""
	var played := {}
	for i in scoring.player_count():
		var cd := scoring.cards[i]
		if cd.holes_played() == cd.pars.size():
			played[scoring.names[i]] = cd.to_par()
	var me := scoring.cards[0]
	var text := ""
	if c.in_playoff():
		var strokes_on := {}
		for i in scoring.player_count():
			var cd := scoring.cards[i]
			if cd.holes_played() == cd.pars.size():
				strokes_on[scoring.names[i]] = cd.total_strokes()
		text = c.record_playoff(round_setup.career, strokes_on)
	else:
		text = c.record_round(round_setup.career, played, me.pars.size(), me.total_par(), me.total_strokes())
	if text.is_empty():
		return ""
	c.save()
	Career.open_on_menu = true
	return text


func _quit_to_menu() -> void:
	SceneFade.change_scene(get_tree(), MENU_SCENE)


# --- Drops -------------------------------------------------------------------
# Water, an unplayable lie (D) and free relief from a cart path (F), with the
# options and zones of DropRules. The player picks an option, can move the
# ball inside the zone and drops; computer golfers take the default.

## A drop the player asks for while aiming.
func _start_drop(reason: int) -> void:
	if reason == DropRules.Reason.UNPLAYABLE:
		if lie == Surface.Type.TEE:
			hud.show_message("You can't drop on the tee.", 2.0)
			return
		if lie == Surface.Type.GREEN:
			hud.show_message("The ball is never unplayable on the green.", 2.0)
			return
	_begin_drop(reason)


func _begin_drop(reason: int) -> void:
	_quiet_advice()
	var reference := _water_entry if reason == DropRules.Reason.WATER else ball_at
	var in_sand := reason == DropRules.Reason.UNPLAYABLE and lie == Surface.Type.SAND
	_drop_reason = reason
	_drop_from = ball_at
	_drop_note = ""
	_drop_zones = _drop_zones_for(reason, reference, in_sand)
	if reason == DropRules.Reason.FREE_RELIEF and not _drop_zones[0].found:
		_drop_reason = -1
		hud.show_message("There's no relief from the path near here.", 2.0)
		return
	_drop_choice = DropRules.best(_drop_zones, hole.pin)
	_drop_spot = _drop_zones[_drop_choice].spot
	if _is_remote():
		# Their game picks the spot; it arrives as an event.
		state = State.REMOTE
		hud.hint.text = HINT_REMOTE % scoring.names[shooter]
		return
	if opponents[shooter] != null:
		_finish_drop()
		return
	state = State.DROP
	aim_marker.visible = false
	green_grid.visible = false
	if golfer:
		golfer.visible = false
	var keys := "1" if _drop_zones.size() == 1 else "1-%d" % _drop_zones.size()
	hud.hint.text = HINT_DROP % keys
	if reason != DropRules.Reason.WATER:
		hud.hint.text += HINT_DROP_CANCEL
	_show_drop()


func _drop_zones_for(reason: int, reference: Vector3, in_sand: bool) -> Array[DropRules.Zone]:
	var zones: Array[DropRules.Zone] = []
	for option in DropRules.options(reason, LATERAL_WATER):
		zones.append(DropRules.zone(option, reference, shot_from, hole.pin, in_sand, hole.terrain))
	return zones


func _select_drop(i: int) -> void:
	_drop_choice = i
	_drop_spot = _drop_zones[i].spot
	_drop_note = "" if _drop_zones[i].found else "There's nowhere to drop that way."
	_show_drop()


func _show_drop() -> void:
	var z := _drop_zones[_drop_choice]
	_place_ball(_drop_spot)
	var radius := z.radius if z.option != DropRules.Option.BACK_ON_LINE else DropRules.CLUB_LENGTH
	var centre := z.reference if z.option != DropRules.Option.BACK_ON_LINE else _drop_spot
	drop_marker.visible = z.found and z.option != DropRules.Option.STROKE_AND_DISTANCE
	drop_marker.position = Vector3(centre.x, hole.terrain.height_at(centre.x, centre.z) + 0.05, centre.z)
	drop_marker.scale = Vector3(radius, 1.0, radius)
	var to_pin := Vector3(hole.pin.x - _drop_spot.x, 0.0, hole.pin.z - _drop_spot.z)
	camera.aim(_drop_spot, to_pin.normalized() if to_pin.length() > 0.01 else Vector3.FORWARD, false)
	var titles := ["Water hazard: one-stroke penalty.", "Unplayable lie: one-stroke penalty.", "Free drop from the path."]
	var lines: Array[String] = []
	if players.size() > 1:
		lines.append(scoring.names[shooter])
	lines.append(titles[_drop_reason])
	for i in _drop_zones.size():
		lines.append("%s %d  %s" % [">" if i == _drop_choice else " ", i + 1, DropRules.OPTION_NAMES[_drop_zones[i].option]])
	if not _drop_note.is_empty():
		lines.append(_drop_note)
	hud.show_message("\n".join(lines))


## Moves the ball inside the zone: `back` metres away from the pin, `left`
## metres to the left as the camera sees it.
func _move_drop(back: float, left: float) -> void:
	var z := _drop_zones[_drop_choice]
	if z.option == DropRules.Option.STROKE_AND_DISTANCE or not z.found:
		return
	var side := Vector3(-z.direction.z, 0.0, z.direction.x)
	var p := _drop_spot + z.direction * back + side * left
	var c := DropRules.check(z, p, hole.pin, hole.terrain)
	if c == DropRules.Check.OK:
		_drop_spot = Vector3(p.x, hole.terrain.height_at(p.x, p.z), p.z)
		_drop_note = ""
	else:
		_drop_note = DropRules.CHECK_TEXT[c]
	_show_drop()


## Keys while dropping; true if the key was used.
func _drop_key(key: InputEventKey) -> bool:
	var step := 0.25 if key.shift_pressed else 1.0
	match key.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			var i := int(key.keycode - KEY_1)
			if not key.echo and i < _drop_zones.size():
				_select_drop(i)
		KEY_UP:
			_move_drop(-step, 0.0)
		KEY_DOWN:
			_move_drop(step, 0.0)
		KEY_PAGEDOWN:
			_move_drop(10.0, 0.0)
		KEY_LEFT:
			_move_drop(0.0, step * 0.5)
		KEY_RIGHT:
			_move_drop(0.0, -step * 0.5)
		KEY_BACKSPACE, KEY_D, KEY_F:
			if not key.echo:
				_cancel_drop()
		_:
			return false
	return true


func _cancel_drop() -> void:
	if _drop_reason == DropRules.Reason.WATER:
		return
	_drop_reason = -1
	drop_marker.visible = false
	ball_at = _drop_from
	hud.show_message("")
	_prepare_shot(false)


const DROP_HEIGHT := 1.4  ## metres, about shoulder height
const DROP_PUSH := 0.6  ## m/s sideways, at most


## Links drops the ball rather than placing it: it falls from about
## shoulder height (Links 2003 follows the rules of its day) at `spot`,
## bounces and rolls on the course, and is dropped again if it rolls out
## of the zone (nearer the pin, into water, out of bounds, on to the green,
## or more than two club lengths from where it fell and outside the zone).
## After two drops that roll out it is placed
## where the drop was aimed. `drop_seed` picks the small sideways push each
## drop gets, so a replayed round drops the same way.
## Returns {"spot": Vector3, "note": String}.
static func drop_and_roll(model: ShotModel, z: DropRules.Zone, spot: Vector3, pin: Vector3, t: CourseTerrain, drop_seed: int) -> Dictionary:
	if model == null or t == null:
		return {"spot": spot, "note": ""}
	var rng := RandomNumberGenerator.new()
	rng.seed = drop_seed
	var ground := Vector3(spot.x, t.height_at(spot.x, spot.z), spot.z)
	for attempt in 2:
		var a := rng.randf() * TAU
		var push := Vector3(cos(a), 0.0, sin(a)) * rng.randf() * DROP_PUSH
		var start := BallState.new(ground + Vector3.UP * DROP_HEIGHT, push)
		var r := model.simulate(start, t, Vector3(0, 0, 1.0e7))
		var moved := Vector2(r.rest.x - ground.x, r.rest.z - ground.z).length()
		var c := DropRules.check(z, r.rest, pin, t) if r.outcome == ShotResult.Outcome.REST else DropRules.Check.HAZARD
		# A dropped ball may roll up to two club lengths from where it fell,
		# even past the zone's edge (but never nearer the pin or into trouble).
		if c == DropRules.Check.OUTSIDE_ZONE and moved <= 2.0 * DropRules.CLUB_LENGTH:
			c = DropRules.Check.OK
		if c == DropRules.Check.OK:
			var note := ""
			if attempt > 0:
				note = " It rolled out, so it was dropped again."
			elif moved >= 0.3:
				note = " It rolled %s." % Units.short(moved, true)
			return {"spot": r.rest, "note": note}
	return {"spot": ground, "note": " It rolled out twice, so it was placed."}


func _finish_drop() -> void:
	var z := _drop_zones[_drop_choice]
	if not z.found:
		_drop_note = "There's nowhere to drop that way. Pick another option."
		_show_drop()
		return
	var reason := _drop_reason
	_drop_reason = -1
	drop_marker.visible = false
	ball_at = _drop_spot
	var drop_note := ""
	if z.option != DropRules.Option.STROKE_AND_DISTANCE and not _is_remote():
		var dropped := drop_and_roll(shot_model, z, _drop_spot, hole.pin, hole.terrain,
				hash([round_seed, hole_index, current, strokes]))
		ball_at = dropped["spot"]
		drop_note = dropped["note"]
	# The water penalty was counted when the ball went in.
	if reason != DropRules.Reason.WATER:
		strokes += DropRules.penalty(reason)
	record.drops.append({"ball": current, "hole": hole_index, "reason": reason,
		"penalty": 0 if reason == DropRules.Reason.WATER else DropRules.penalty(reason),
		"spot": [ball_at.x, ball_at.y, ball_at.z]})
	if online != null and not _is_remote():
		online.send_drop(shooter, reason, _drop_choice, ball_at)
	var what := DropRules.OPTION_NAMES[z.option]
	if reason == DropRules.Reason.UNPLAYABLE:
		what = "Unplayable: " + what.to_lower()
	shot_log.append("%s: %s, %.0f m left" % [scoring.names[shooter], what, _flat_distance(ball_at, hole.pin)])
	if strokes >= _pickup_at():
		# A penalty on the last shot can't take the card past the limit.
		strokes = mini(strokes, _pickup_at())
		_hole_out(true)
		return
	var msg := what + "." + drop_note
	if players.size() > 1:
		msg = scoring.names[shooter] + ": " + msg
	if reason == DropRules.Reason.WATER:
		_pass_turn()
	else:
		_store_turn()  # so the saved round has the dropped ball
		_prepare_shot(false)
	hud.show_message(msg, 2.0)


# --- Online ------------------------------------------------------------------

## True when another game in the online round plays the current shooter.
func _is_remote() -> bool:
	return online != null and not online.owns(shooter)


func _wait_remote() -> void:
	state = State.REMOTE
	aim_marker.visible = false
	hud.hint.text = HINT_REMOTE % scoring.names[shooter]
	_apply_remote()


func _poll_online() -> void:
	online.poll()
	if not online.notices.is_empty():
		hud.show_message("\n".join(online.notices), 3.0)
		online.notices.clear()
	# Someone left and their seats came to this game: play them from here.
	if state == State.REMOTE and not _is_remote() and _drop_reason < 0:
		_prepare_shot(false)


## Plays the next event of the online round if it has arrived: another
## player's shot (their inputs, through this game's physics) or drop.
func _apply_remote() -> void:
	if state != State.REMOTE:
		return
	var ev := online.next_event()
	if ev.is_empty():
		return
	if int(ev.get("player", -1)) != shooter:
		hud.show_message("This game is out of step with the round.", 3.0)
		return
	online.done_event()
	if str(ev.get("kind", "")) == "drop":
		var reason := int(ev.get("reason", -1))
		if _drop_reason != reason:
			_begin_drop(reason)
		if _drop_zones.is_empty():
			return
		_drop_choice = clampi(int(ev.get("choice", 0)), 0, _drop_zones.size() - 1)
		var sp: Array = ev.get("spot", [])
		if sp.size() == 3:
			_drop_spot = Vector3(float(sp[0]), float(sp[1]), float(sp[2]))
		_finish_drop()
		return
	var rec := ShotRecord.from_dict(ev.get("shot", {}))
	club_index = clampi(rec.club, 0, clubs.size() - 1)
	aim_deg = rec.aim_deg
	_mouse_stroke = rec.stroke
	_mouse_help = rec.help
	_incoming = rec
	play_shot(rec.power, rec.accuracy)
	_incoming = null


# --- Computer golfers --------------------------------------------------------

func _start_computer_turn() -> void:
	state = State.COMPUTER
	_computer_timer = 0.0
	_computer_ready = false
	_computer_backswing = false
	opponents[shooter].plan(shot_model, clubs, hole, ball_at, lie, wind.velocity())
	hud.hint.text = HINT_COMPUTER % scoring.names[shooter]


## Plans over a few frames, lines up, then swings.
func _process_computer(delta: float) -> void:
	if pause_menu.visible or settings_panel.visible:
		return
	# Its routine starts once it has its club from the bag and is behind
	# the ball.
	if golfer and golfer.busy() and not _computer_ready:
		return
	# Its plan made, it addresses the ball once it has walked in: it used
	# to snap from behind the ball to address and swing.
	if _computer_ready and golfer and golfer.walking():
		return
	_computer_timer += delta
	var cpu := opponents[shooter]
	# Each golfer's own pre-shot routine: a quick player is over the ball and
	# away while a deliberate one is still reading the shot.
	if not _computer_ready:
		if cpu.step_background() and _computer_timer >= cpu.think_time():
			_show_computer_plan()
		return
	var address := cpu.address_time()
	if not _computer_backswing and _computer_timer >= address - 0.5:
		_computer_backswing = true
		if golfer and not cpu.is_putt():
			golfer.play(&"backswing")
	if _computer_timer >= address:
		_computer_swing()


## True when player `i` is a Classic computer golfer under Links 2003's
## physics, whose misses come from the game's own generators.
func _classic_computer(i: int) -> bool:
	return OlcoreShotModel.links_of(shot_model) != null and i < opponents.size() and opponents[i] != null and opponents[i].classic


## How tense this shot is for player `i`, 0 to 1: nothing early on, building
## over the last three holes when they are in the hunt (within two of the
## lead in their group, or of the tournament lead), most of all on the last.
## On a tournament Sunday it starts six holes out and builds higher.
func _pressure_on(i: int) -> float:
	var left := holes.size() - 1 - hole_index
	# Sunday in a tournament: the back nine's last six holes, and harder.
	var sunday := _tournament != null and _tournament.final_round() and holes.size() >= 18
	var window := 6.0 if sunday else 3.0
	if left > int(window) - 1 or i >= scoring.player_count():
		return 0.0
	var late := (window - left) / window
	if sunday:
		late = minf(1.0, 0.35 + late)
	var mine := scoring.cards[i].to_par()
	var best := mine
	for j in scoring.player_count():
		if j != i:
			best = mini(best, scoring.cards[j].to_par())
	var behind := mine - best
	var gap := _tournament_gap(i)
	if gap >= 0:
		behind = gap
	var close := 1.0 if behind <= 2 else (0.5 if behind <= 4 else 0.15)
	return clampf(late * close, 0.0, 1.0)


## Takes the club and line the computer chose and shows them.
func _show_computer_plan() -> void:
	var cpu := opponents[shooter]
	_computer_ready = true
	_computer_timer = 0.0
	club_index = cpu.club_index
	aim_deg = cpu.aim_deg
	_place_golfer()
	_update_aim_marker()
	_update_hud()
	_aim_camera(false)


func _computer_swing() -> void:
	var cpu := opponents[shooter]
	cpu.pressure = _pressure_on(shooter)
	var made := cpu.swing()
	_cpu_plan_note = " (planned %.1f m, errors x%.2f)" % [cpu.planned_left, cpu.last_error_scale]
	if _classic_computer(shooter):
		# Links 2003's own computer misses (play_shot); the plan keeps its shape.
		made = PackedFloat64Array([cpu.power, cpu.accuracy, cpu.aim_deg])
	aim_deg = made[2]
	hud.meter.reset()
	play_shot(made[0], made[1])


# --- Clubs and aim -----------------------------------------------------------

func _auto_club() -> void:
	var to_pin := _flat_distance(ball_at, hole.pin)
	_chip = false
	if lie == Surface.Type.GREEN or (lie == Surface.Type.FRINGE and to_pin < 15.0):
		club_index = clubs.size() - 1
		return
	# The game's own rule: a Chip within 100 ft (straight line, to a foot
	# above the hole) unless the ball is in sand.
	_chip = ComputerGolfer.is_chip(ball_at, hole.pin, lie)
	var target := hole.aim_point(ball_at, _reach_with(clubs[0]))
	club_index = 0
	# Off the tee with the green out of reach, take the driver: picking the
	# shortest club that reaches a route point leaves a hybrid off a par 4.
	if lie == Surface.Type.TEE and target != hole.pin:
		return
	# Off the tee, the longest club offered is the 3 wood: nobody takes the
	# driver off the deck, least of all out of the rough.
	if lie != Surface.Type.TEE and clubs.size() > 1 and clubs[0].short_name == "Dr":
		club_index = 1
	var d := _flat_distance(ball_at, target)
	# The shortest club that gets there; when none does, the one that goes
	# furthest from this lie (the 3-wood comes out of the rough shorter than
	# the 5-wood in Links 2003).
	var longest := club_index
	var reached := false
	for i in range(club_index, clubs.size()):
		if clubs[i].is_putter:
			continue
		var r := _reach_with(clubs[i])
		if r >= d:
			club_index = i
			reached = true
		if r > _reach_with(clubs[longest]):
			longest = i
	if not reached:
		club_index = longest


## Which of the game's meters the next swing uses.
func _meter_mode() -> int:
	if clubs[club_index].is_putter:
		return LinksPowerStroke.Mode.PUTT
	return LinksPowerStroke.Mode.CHIP if _chip else LinksPowerStroke.Mode.FULL


## Where the auto-aim points with the current club.
func _aim_target() -> Vector3:
	if clubs[club_index].is_putter:
		return hole.pin
	return hole.aim_point(ball_at, _club_reach())


## Full-power total distance with the current club from the current lie.
## A surface's name as this course draws it (Biome.lie_name: bare desert,
## snow or lava rather than "Deep rough").
func surface_name(s: int) -> String:
	return Biome.lie_name(Biome.of(hole.terrain) if hole != null else Biome.PARKLAND, s)


## The lie, with the share of a full swing's power it leaves (Links 2003's
## LiePower: rough 93 percent, deep grass 84), as the original's lie window
## shows it.
func lie_text(l: int) -> String:
	var p := shot_model.lie_power(l)
	if p >= 0.995:
		return surface_name(l)
	return "%s %d%%" % [surface_name(l), roundi(p * 100.0)]


func _club_reach() -> float:
	var club := clubs[club_index]
	if club.is_putter:
		return club.total_m
	return _reach_with(club)


## A full swing's total distance with `club` from the current lie.
func _reach_with(club: Club) -> float:
	return club.total_m * shot_model.reach_scale(club) * shot_model.lie_power(lie, club)


## The golfer points after a full shot heading out of bounds or this far
## off the aim line, FORE_DELAY s into the swing (once the ball is seen
## going), as tour players do.
const FORE_OFFLINE_M := 30.0
const FORE_MIN_M := 80.0
const FORE_DELAY := 1.4


## &"fore_right" or &"fore_left" when the shot from `from` along `aim`
## heads well offline to that side, else &"".
static func fore_reaction(p_shot: ShotResult, from: Vector3, aim: Vector3, putter: bool) -> StringName:
	if putter or p_shot == null:
		return &""
	var off := p_shot.rest - from
	off.y = 0.0
	if off.length() < FORE_MIN_M:
		return &""
	var side := off.dot(aim.cross(Vector3.UP))  # + to the golfer's right
	if absf(side) < FORE_OFFLINE_M and p_shot.outcome != ShotResult.Outcome.OUT_OF_BOUNDS:
		return &""
	return &"fore_right" if side > 0.0 else &"fore_left"


func _aim_dir() -> Vector3:
	var a := deg_to_rad(aim_deg)
	return Vector3(sin(a), 0.0, cos(a))


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- World and presentation --------------------------------------------------

func _build_world() -> void:
	scenery = Scenery.new()
	add_child(scenery)
	rain_fx = RainFx.new()
	add_child(rain_fx)

	ball = _make_ball_mesh()
	add_child(ball)
	_build_ball_details()
	add_child(CourseLife.new())  # birds now and then

	trail = MeshInstance3D.new()
	trail.mesh = _trail_mesh
	var trail_mat := StandardMaterial3D.new()
	trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail_mat.albedo_color = Color(1, 1, 0.6)
	trail.material_override = trail_mat
	add_child(trail)
	tracer = BallTracer.new()
	add_child(tracer)
	driving_zone = DrivingZone.new()
	driving_zone.visible = false
	add_child(driving_zone)
	putt_read = PuttRead.new()
	putt_read.visible = false
	add_child(putt_read)
	green_grid = GreenGrid.new()
	add_child(green_grid)
	breakline = BreaklineIndicator.new()
	add_child(breakline)
	assistant = PuttRead.new()
	assistant.visible = false
	add_child(assistant)

	aim_marker = MeshInstance3D.new()
	_aim_ring = TorusMesh.new()
	_aim_ring.inner_radius = AIM_STYLE_CLASSIC.inner
	_aim_ring.outer_radius = 1.0
	_aim_ring.rings = 96
	_aim_ring.ring_segments = 8
	aim_marker.mesh = _aim_ring
	aim_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aim_mat = StandardMaterial3D.new()
	_aim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aim_mat.albedo_color = AIM_STYLE_CLASSIC.colour
	_aim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aim_marker.material_override = _aim_mat
	add_child(aim_marker)

	drop_marker = MeshInstance3D.new()
	var drop_ring := TorusMesh.new()
	drop_ring.inner_radius = 0.96
	drop_ring.outer_radius = 1.0
	drop_marker.mesh = drop_ring
	var drop_mat := StandardMaterial3D.new()
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.albedo_color = Color(1.0, 1.0, 1.0)
	drop_marker.material_override = drop_mat
	drop_marker.visible = false
	add_child(drop_marker)

	camera = RoundCamera.new()
	camera.far = 3000.0
	add_child(camera)

	grass = GrassField.new()
	add_child(grass)
	fescue = FescueField.new()
	add_child(fescue)
	debris = DebrisField.new()
	add_child(debris)
	plants = ScannedPlants.new()
	add_child(plants)
	post = PostProcess.new()
	add_child(post)
	dynamic_resolution = DynamicResolution.new()
	dynamic_resolution.can_rest = _still_scene
	add_child(dynamic_resolution)
	# A look the game picked steps down if this machine can't keep up.
	if DisplayServer.get_name() != "headless" and not FrameBenchmark.wanted():
		frame_watch = FrameWatch.new()
		add_child(frame_watch)
		frame_watch.stepped.connect(_on_look_stepped)
		frame_watch.restored.connect(_on_look_restored)

	var canvas := CanvasLayer.new()
	add_child(canvas)
	hud = Hud.new()
	canvas.add_child(hud)
	hud.use_art(HudArt.load_from_game())
	putting_panel = PuttingPanel.new()
	hud.add_child(putting_panel)
	# Down the right, under the wind (and the original's windows), clear of
	# the ball and the line to the hole.
	putting_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	putting_panel.offset_left = -PuttingPanel.WIDTH - 16.0
	putting_panel.offset_right = -16.0
	putting_panel.offset_top = PUTTING_PANEL_TOP if hud.windows == null else 20.0 + ShotWindows.wanted_size().y
	putting_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	putting_panel.action.connect(_on_putting_action)
	settings_panel = SettingsPanel.new()
	canvas.add_child(settings_panel)
	settings_panel.changed.connect(_apply_graphics)
	settings_panel.back_pressed.connect(_on_settings_back)
	pause_menu = PauseMenu.new()
	canvas.add_child(pause_menu)
	pause_menu.resume_pressed.connect(pause_menu.close)
	pause_menu.scorecard_pressed.connect(_on_pause_scorecard)
	pause_menu.settings_pressed.connect(_on_pause_settings)
	pause_menu.restart_pressed.connect(_on_pause_restart)
	pause_menu.menu_pressed.connect(_quit_to_menu)
	pause_menu.photo_pressed.connect(_open_photo_mode)
	pause_menu.look_check_pressed.connect(_run_look_check)
	look_check = LookCheck.new()
	add_child(look_check)
	if LoadTimes.on_screen():
		add_child(DeviceReport.new(self))
	photo_mode = PhotoMode.new()
	add_child(photo_mode)
	photo_mode.time_changed.connect(_photo_time)
	photo_mode.closed.connect(_photo_closed)


const BALL_SHADER := preload("res://shaders/golf_ball.gdshader")


func _make_ball_mesh() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 40
	sphere.rings = 20
	m.mesh = sphere
	# A real ball's dimpled cover (shaders/golf_ball.gdshader), glowing a
	# little so it still reads at TV distances.
	var mat := ShaderMaterial.new()
	mat.shader = BALL_SHADER
	m.material_override = mat
	return m


func _on_pause_scorecard() -> void:
	pause_menu.close()
	hud.scorecard.show_round(scoring, _round_name())


func _on_pause_settings() -> void:
	pause_menu.close()
	settings_panel.open(graphics)


func _on_settings_back() -> void:
	settings_panel.close()
	pause_menu.open()


## Photo mode from the pause menu: the round waits under a free camera.
func _open_photo_mode() -> void:
	if hole == null:
		return
	pause_menu.close()
	var hide_nodes: Array = [aim_marker]
	for c in get_children():
		if c is CanvasLayer and c != post:
			hide_nodes.append(c)
	var terrain := hole.terrain
	photo_mode.height_at = func(x: float, z: float) -> float: return terrain.height_at(x, z)
	photo_mode.time_of_day = graphics.time_of_day
	_time_before_photo = graphics.time_of_day
	photo_mode.open(camera, hide_nodes)


## Look check (pause menu or F9): the fixed views of this hole saved as
## pictures, to compare a device's frames with the cloud's (LookCheck).
func _run_look_check() -> void:
	if hole == null or look_check == null or look_check.running or state != State.AIM:
		return
	pause_menu.close()
	look_check.finished.connect(func(note: String) -> void: hud.hint.text = note, CONNECT_ONE_SHOT)
	look_check.run(self)


## Relights the course for the time photo mode stepped to; only for the
## picture, the setting is put back on leaving.
func _photo_time(time: int) -> void:
	graphics.time_of_day = time
	_relight()


func _photo_closed() -> void:
	if _time_before_photo >= 0 and graphics.time_of_day != _time_before_photo:
		graphics.time_of_day = _time_before_photo
		_relight()
	_time_before_photo = -1
	pause_menu.open()


func _relight() -> void:
	scenery.apply(graphics)
	post.apply(graphics)
	if scenery.sun != null and hole != null:
		scenery.set_round_progress(float(hole_index) / maxf(holes.size() - 1, 1))
		GroundShade.bake(hole, course.objects, -scenery.sun.global_transform.basis.z,
				GroundShade.max_pixels_for(graphics.quality if graphics != null else GraphicsSettings.Quality.HIGH))


func _on_pause_restart() -> void:
	pause_menu.close()
	start_round()


func _apply_graphics() -> void:
	graphics.apply_display(get_viewport())
	# A round keeps the greens it started on (so its record replays); the
	# settings apply from the next round.
	if record == null:
		LinksGround.set_greens(graphics.green_firmness, graphics.green_speed)
		_putt_scales.clear()
	# Each shot records its own hitting distance, so this applies at once.
	if shot_model != null:
		shot_model.power_profile = graphics.power_profile
	scenery.apply(graphics)
	post.apply(graphics)
	dynamic_resolution.setup(get_viewport(), graphics)
	if frame_watch != null:
		frame_watch.setup(graphics, get_viewport(), dynamic_resolution)
	camera.fov = graphics.fov
	camera.base_fov = graphics.fov
	ScannedTree.hd = graphics.quality >= GraphicsSettings.Quality.HIGH and GraphicsSettings.is_forward_plus() \
		and not OS.has_feature("web")
	camera.attributes = _camera_attributes()
	RenderingServer.global_shader_parameter_set("foliage_sway", 1.0 if graphics.foliage_wind else 0.0)
	# Under a soft overcast the whole sky is cloud: no moving patches of shade.
	RenderingServer.global_shader_parameter_set("cloud_shadow", CLOUD_SHADOW if _cloud_shadows_on() else 0.0)
	TreeFactory.set_level(graphics.trees)
	Landscape.detail = graphics.quality
	GolferCloth.detail = graphics.quality
	GolferFlex.detail = mini(graphics.quality, 2)
	GolferSurface.face_detail = mini(graphics.quality, 2)
	CrzTerrain.photo_ground = graphics.lighting == GraphicsSettings.Lighting.PHOTOREAL
	RenderingServer.global_shader_parameter_set("billboard_photo", 1.0 if CrzTerrain.photo_ground else 0.0)
	GroundShade.set_near(TreeFactory.impostor_distance() if TreeFactory.enabled() else 0.0)
	GroundShade.set_terrain_near(graphics.shadow_distance())
	if grass.level != graphics.grass and hole != null:
		grass.setup(hole.terrain, graphics.grass)
		fescue.setup(hole.terrain, graphics.grass)
		debris.setup(hole.terrain, graphics.grass, course)
		plants.setup(hole, graphics.grass)
	broadcast = graphics.broadcast()
	tour = broadcast and graphics.tour()
	camera.broadcast = broadcast
	camera.follow_ball = graphics.follow_ball
	hud.set_broadcast(broadcast, tour)
	_fold_hints()
	trail.visible = not broadcast
	tracer.visible = broadcast
	tracer.set_style(tour)
	if tour and hole != null and _tour_map == null:
		_tour_map = HoleMap.build(hole)
	if not tour:
		driving_zone.clear()
		putt_read.clear()
	if not broadcast:
		hud.overlay.show_pip(false)
		camera.end_flyover()
	hud.meter.quick = graphics.quick_pace
	camera.quick = graphics.quick_pace
	_yard_key = []
	if hole != null and state == State.AIM:
		_update_green_grid()
		_update_green_aids()
		_update_yard_scale()
	if advice_note == null:
		advice_note = CaddieNote.new()
		hud.add_child(advice_note)
	_set_caddie(graphics.caddie)
	_set_buggy(graphics.buggy)
	_set_stand_bag()
	_set_monitor(graphics.launch_monitor)
	# A round on set conditions (online, or a friend's result code) keeps them.
	if wind != null and online == null and round_setup.wind_level < 0 and round_setup.challenge == null and not _weather_wind:
		wind.set_level(graphics.wind)
		_update_wind_shaders()
		if hole != null:
			_update_hud()


## Whether nothing fast is on screen, so a still camera can show a
## sharper picture at half the frame rate (DynamicResolution): the player
## lining up a shot, with the golfer over the ball rather than walking in.
func _still_scene() -> bool:
	return state == State.AIM and not _aim_drag and golfer != null \
			and not golfer.busy() and not golfer.walking()


## FrameWatch stepped the look down: apply it and say so.
func _on_look_stepped(_look: int) -> void:
	_apply_graphics()
	hud.show_message("Graphics lowered to keep play smooth (Settings > Look to change)", 5.0)


## FrameWatch put the look back: lowering it didn't speed this device up
## (its frame rate is capped), so it keeps the better look.
func _on_look_restored(_look: int) -> void:
	_apply_graphics()
	hud.show_message("Graphics put back: lowering them didn't make this device any faster", 5.0)


## Depth of field (Forward+ only): the far distance goes softly out of
## focus, like a camera lens on a bright day; null for none.
func _camera_attributes() -> CameraAttributes:
	if not graphics.dof or not GraphicsSettings.is_forward_plus():
		return null
	var a := CameraAttributesPractical.new()
	a.dof_blur_far_enabled = true
	a.dof_blur_far_distance = 260.0
	a.dof_blur_far_transition = 400.0
	a.dof_blur_amount = 0.05 if graphics.look == GraphicsSettings.Look.CINEMATIC else 0.03
	return a


## The round's weather: a fine day, or one drawn from the course's
## climate this month on the round's seed (the same day for everyone on a
## shared round).
func _draw_weather() -> RoundWeather:
	if graphics.weather == GraphicsSettings.WeatherMode.FINE:
		return RoundWeather.fine()
	return RoundWeather.draw(Climate.for_course(course), round_seed)


## Shows the weather: the sky, light and haze, the rain, and the cloud
## shadows on a day of broken cloud.
func _show_weather() -> void:
	scenery.set_weather(weather)
	rain_fx.set_rain(weather.rain_amount(), graphics.quality, wind.velocity() if wind != null else Vector3.ZERO)
	RenderingServer.global_shader_parameter_set("cloud_shadow", CLOUD_SHADOW if _cloud_shadows_on() else 0.0)
	if free_ambience != null:
		free_ambience.rain = weather.rain_amount()


## Cloud shadows: the setting, or a day of broken cloud (cumulus over a
## sunny course; a full deck casts none).
func _cloud_shadows_on() -> bool:
	if graphics.time_of_day == GraphicsSettings.TimeOfDay.OVERCAST:
		return false
	if graphics.cloud_shadows:
		return true
	return weather != null and weather.cloud > 0.3 and Scenery.overcast_of(weather.cloud) < 0.7


## With Weather set to Live, asks for the real weather at a real course.
## It replaces the drawn day when it comes; the wind changes with it only
## before the first shot.
func _fetch_live_weather() -> void:
	if _live_weather != null:
		_live_weather.queue_free()
		_live_weather = null
	if graphics.weather != GraphicsSettings.WeatherMode.LIVE or online != null or round_setup.challenge != null:
		return
	var at := FreeAmbience.location_of(course)
	if is_nan(at.x):
		return
	_live_weather = LiveWeather.new()
	add_child(_live_weather)
	_live_weather.arrived.connect(_on_live_weather)
	if not _live_weather.fetch(at):
		_live_weather.queue_free()
		_live_weather = null


func _on_live_weather(w: RoundWeather) -> void:
	if _live_weather != null:
		_live_weather.queue_free()
		_live_weather = null
	if w == null or wind == null:
		return
	weather = w
	if _weather_wind and hole_index == 0 and strokes == 0:
		wind.set_level(w.wind_level())
		if record != null:
			record.wind_level = wind.level
		_update_wind_shaders()
	_show_weather()
	if hole != null:
		_update_hud()


## Moves the cloud shadows on: the clouds ride a wind aloft that runs
## with the one on the course but stronger, and never quite stops.
func _drift_clouds(delta: float) -> void:
	if graphics == null or wind == null or not _cloud_shadows_on():
		return
	var v := wind.velocity()
	var aloft := Vector2(v.x, v.z) * 2.5
	if aloft.length() < 3.0:
		aloft = (aloft.normalized() if aloft.length() > 0.01 else Vector2(0.6, 0.8)) * 3.0
	_cloud_offset += aloft * delta
	RenderingServer.global_shader_parameter_set("cloud_offset", _cloud_offset)


## Tells the grass, trees and water which way the wind blows.
## The steady wind is the hole's own; WindGust adds the gusts and lulls
## the eye sees each frame (visual only: the ball flies in `wind`).
## `delta` moves the pin flag on (FlagMotion); a negative one snaps it to
## the wind at once, as at the start of a hole.
func _update_wind_shaders(delta := 0.0) -> void:
	if wind == null:
		return
	var v := wind.velocity()
	var t := Time.get_ticks_msec() * 0.001
	var seen := WindGust.visual_wind(Vector2(v.x, v.z), t, float(hole_index) if hole != null else 0.0)
	RenderingServer.global_shader_parameter_set("wind_vector", seen)
	if delta < 0.0:
		_flag_motion.snap(seen)
	else:
		_flag_motion.step(seen, delta)
	RenderingServer.global_shader_parameter_set("flag_wind", _flag_motion.wind)
	RenderingServer.global_shader_parameter_set("flag_phase", _flag_motion.phase)


## The heat shimmer needs the camera's horizon and height every frame.
func _update_post_view() -> void:
	if post == null or not post.visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var ground := cam.global_position.y - 2.0
	if hole != null and hole.terrain != null:
		ground = hole.terrain.height_at(cam.global_position.x, cam.global_position.z)
	post.update_view(cam, ground, scenery.sun if scenery != null else null)


## The exposure opens up when the camera's subject stands in tree shade
## (Scenery.adapt_to_shade): the point a few metres ahead of the camera,
## where the golfer stands in the aiming view, about chest high.
func _adapt_to_shade(delta: float) -> void:
	if scenery == null or hole == null or hole.terrain == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	var at := cam.global_position + (fwd.normalized() * 3.0 if fwd.length() > 1e-3 else Vector3.ZERO)
	var ground := hole.terrain.height_at(at.x, at.z)
	# A camera up in the air (the flyover, a tower view) sees the course
	# from above the trees, out in the sun.
	at.y = ground + 1.2 if cam.global_position.y - ground < 4.0 else cam.global_position.y
	scenery.adapt_to_shade(hole.terrain.obstacles, at, delta)


## Flagstick height: the Rules ask for at least 7 ft (2.13 m).
const FLAGSTICK_M := 2.13


func _add_flag() -> void:
	var pin := hole.pin
	# A tournament flagstick (tools/props/build_props.py): 19 mm white
	# fibreglass with a chrome cap, its foot down in the cup on a ferrule.
	var pole := CourseProps.instance("flagstick")
	if pole != null:
		pole.position = pin
	else:
		pole = MeshInstance3D.new()
		var pole_mesh := CylinderMesh.new()
		pole_mesh.top_radius = 0.0095
		pole_mesh.bottom_radius = 0.0095
		pole_mesh.height = FLAGSTICK_M
		pole_mesh.radial_segments = 8
		pole.mesh = pole_mesh
		pole.position = pin + Vector3(0, FLAGSTICK_M * 0.5, 0)
		var white := StandardMaterial3D.new()
		white.albedo_color = Color(0.95, 0.95, 0.92)
		pole.material_override = white
	hole_root.add_child(pole)

	# The flag flies with the wind (shaders/flag.gdshader).
	var flag := MeshInstance3D.new()
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = Vector2(0.51, 0.36)
	cloth.subdivide_width = 16
	cloth.subdivide_depth = 6
	flag.mesh = cloth
	flag.position = pin + Vector3(0, FLAGSTICK_M - 0.02, 0)
	flag.extra_cull_margin = 1.0  # the shader moves it well off the plane
	var cloth_mat := ShaderMaterial.new()
	cloth_mat.shader = load("res://shaders/flag.gdshader")
	flag.material_override = cloth_mat
	flag.name = "Flag"
	hole_root.add_child(flag)

	# The hole at its real size (4.25 in across), liner and all
	# (shaders/cup.gdshader).
	var cup := MeshInstance3D.new()
	var cup_mesh := PlaneMesh.new()
	cup_mesh.size = Vector2.ONE * BallPhysics.CUP_RADIUS * 2.0
	cup.mesh = cup_mesh
	cup.position = pin + Vector3(0, 0.004, 0)
	var cup_mat := ShaderMaterial.new()
	cup_mat.shader = load("res://shaders/cup.gdshader")
	cup.material_override = cup_mat
	cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hole_root.add_child(cup)


## The tee markers: a pair of turned-wood log markers (the kind members'
## clubs set out, about 22 cm long and 12 cm across), lying square to the
## line of the hole either side of the tee, as on a real tee box (Rule
## 6.2b: the teeing area runs back two club-lengths from them). The glossy
## red plastic balls they replaced read as toys in the tee view, the first
## thing a round shows (2K25 quality pass, 2026-11-17).
const TEE_MARKER_GAP := 5.5  ## metres between the two markers
const TEE_MARKER_AHEAD := 0.6  ## how far in front of the ball they stand
const TEE_MARKER_COLOUR := Color(0.36, 0.23, 0.13)
const TEE_MARKER_END := Color(0.78, 0.66, 0.5)
const TEE_MARKER_LENGTH := 0.22
const TEE_MARKER_RADIUS := 0.06
const TEE_MARKER_BARK := "res://assets/trees/textures/scan_red_oak_bark.jpg"
const TEE_MARKER_BARK_TINT := Color(1.0, 0.86, 0.7)


func _add_tee_markers() -> void:
	var body := CylinderMesh.new()
	body.top_radius = TEE_MARKER_RADIUS
	body.bottom_radius = TEE_MARKER_RADIUS
	body.height = TEE_MARKER_LENGTH
	body.radial_segments = 16
	body.rings = 1
	var bark := StandardMaterial3D.new()
	bark.albedo_color = TEE_MARKER_COLOUR
	bark.roughness = 0.85
	# Real bark (the scanned oak's), warmed to the turned wood's brown: a
	# flat colour read as a black tube in the tee view.
	if ResourceLoader.exists(TEE_MARKER_BARK):
		bark.albedo_texture = load(TEE_MARKER_BARK)
		bark.albedo_color = TEE_MARKER_BARK_TINT
		bark.uv1_scale = Vector3(2.0, 0.25, 1.0)
	body.material = bark
	# The sawn ends, paler wood.
	var ends := CylinderMesh.new()
	ends.top_radius = TEE_MARKER_RADIUS * 0.9
	ends.bottom_radius = TEE_MARKER_RADIUS * 0.9
	ends.height = TEE_MARKER_LENGTH + 0.004
	ends.radial_segments = 16
	ends.rings = 1
	var cut := StandardMaterial3D.new()
	cut.albedo_color = TEE_MARKER_END
	cut.roughness = 0.9
	ends.material = cut
	var dir := Vector3(_first_leg().x - hole.tee.x, 0.0, _first_leg().z - hole.tee.z)
	dir = Vector3(0, 0, 1) if dir.length() < 0.01 else dir.normalized()
	var side := Vector3.UP.cross(dir)
	for p in tee_marker_spots(hole.tee, _first_leg()):
		var m := Node3D.new()
		p.y = hole.terrain.height_at(p.x, p.z) + TEE_MARKER_RADIUS * 0.8
		m.position = p
		# Lying on its side, its length across the hole.
		# (The cylinder's axis is its local y: lay it along `side`.)
		m.basis = Basis(dir, side, Vector3.UP)
		for mesh: Mesh in [body, ends]:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			m.add_child(mi)
		hole_root.add_child(m)


## A point down the first leg of the hole from the tee, so tee markers and
## the gallery face down the fairway on a dogleg.
func _first_leg() -> Vector3:
	return Gallery.first_leg(hole)


## Where the two tee markers go: across the line from `tee` toward `toward`.
static func tee_marker_spots(tee: Vector3, toward: Vector3) -> Array[Vector3]:
	var dir := Vector3(toward.x - tee.x, 0.0, toward.z - tee.z)
	dir = Vector3(0, 0, 1) if dir.length() < 0.01 else dir.normalized()
	var side := Vector3.UP.cross(dir)
	var spots: Array[Vector3] = []
	for k: float in [-0.5, 0.5]:
		spots.append(tee + dir * TEE_MARKER_AHEAD + side * (k * TEE_MARKER_GAP))
	return spots


func _place_ball(p: Vector3) -> void:
	_ball_base = p
	_update_ball_size()


## Links 2003 draws the ball this much bigger per metre away (Settings >
## Ball size > Bigger far away): about 1% of the screen's height across.
const LINKS_BALL_GROWTH := 0.0045
## At true size the ball is never drawn smaller than this share of the
## view's height across (about 3 pixels on a 1080p screen), so it doesn't
## flicker out of sight in the air.
const BALL_MIN_SCREEN := 0.003


## The radius the ball is drawn at `distance` metres from a camera with this
## vertical field of view: its real 42.67 mm, kept from shrinking below
## BALL_MIN_SCREEN of the view; or Links 2003's bigger-far-away ball.
static func ball_radius(distance: float, fov_deg: float, true_size: bool) -> float:
	if not true_size:
		return maxf(BallPhysics.RADIUS, distance * LINKS_BALL_GROWTH)
	var half_view := distance * tan(deg_to_rad(fov_deg) * 0.5)
	return maxf(BallPhysics.RADIUS, half_view * BALL_MIN_SCREEN)


## Draws the balls at their size for the camera (ball_radius).
func _update_ball_size() -> void:
	if ball.visible:
		_size_ball(ball, _ball_base)
	for p in players:
		if p.marker.visible:
			_size_ball(p.marker, p.at)


func _size_ball(m: MeshInstance3D, base: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		cam = camera
	var r := ball_radius(cam.global_position.distance_to(base), cam.fov, graphics == null or graphics.true_size_ball)
	m.scale = Vector3.ONE * r
	var gap := _tee_gap() if m == ball else 0.0
	m.position = base + Vector3.UP * (r + gap)
	if m == ball:
		_update_ball_details(base, r, gap)


## Driver tee height: about half the ball above the club's crown.
const TEE_GAP_DRIVER := 0.025
const TEE_GAP_WOOD := 0.012  ## fairway woods and hybrids, teed low
const TEE_GAP_IRON := 0.005  ## irons, the ball just off the grass
var _tee_peg: MeshInstance3D
var _ball_shadow: MeshInstance3D
var _footprints_at := Vector3.INF  ## the bunker lie that last got footprints


## How far the ball sits above the ground on a tee peg while aiming from
## the teeing ground; 0 anywhere else, and once the ball is struck.
func _tee_gap() -> float:
	if lie != Surface.Type.TEE or not (state == State.AIM or state == State.COMPUTER) \
			or _ball_base.distance_to(ball_at) > 0.01 or clubs.is_empty():
		return 0.0
	return tee_gap_for(clubs[club_index])


## How far `club`'s ball sits up on its tee peg.
static func tee_gap_for(club: Club) -> float:
	if club.is_putter:
		return 0.0
	match SoundBank.club_kind(club):
		&"driver":
			return TEE_GAP_DRIVER
		&"wood":
			return TEE_GAP_WOOD
	return TEE_GAP_IRON


func _build_ball_details() -> void:
	# A white wooden tee, 70 mm long (tools/props/build_props.py), its
	# origin where the ball's bottom sits in its cup.
	_tee_peg = MeshInstance3D.new()
	_tee_peg.mesh = CourseProps.mesh("tee_peg")
	if _tee_peg.mesh == null:
		var shank := CylinderMesh.new()
		shank.top_radius = 0.0055
		shank.bottom_radius = 0.0022
		shank.height = 0.07
		shank.radial_segments = 8
		shank.rings = 1
		_tee_peg.mesh = shank
		var peg_mat := StandardMaterial3D.new()
		peg_mat.albedo_color = Color(0.92, 0.9, 0.84)
		peg_mat.roughness = 0.8
		_tee_peg.material_override = peg_mat
	_tee_peg.visible = false
	add_child(_tee_peg)
	_ball_shadow = MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	_ball_shadow.mesh = quad
	var shadow_mat := ShaderMaterial.new()
	shadow_mat.shader = load("res://shaders/ball_shadow.gdshader")
	_ball_shadow.material_override = shadow_mat
	_ball_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ball_shadow)


## The tee peg under a teed-up ball (it stays in the ground after the
## shot, as they mostly do), and the soft shadow that sits the ball in the
## grass and follows it along the ground in flight, fading as it climbs.
func _update_ball_details(base: Vector3, r: float, gap: float) -> void:
	if _tee_peg == null or hole == null:
		return
	if gap > 0.0:
		var ground := hole.terrain.height_at(base.x, base.z)
		# The ball sits in its cup; the rest of the peg is in the ground.
		var below := 0.035 if _tee_peg.mesh is CylinderMesh else 0.0
		_tee_peg.position = Vector3(base.x, ground + gap - below, base.z)
		_tee_peg.visible = ball.visible
	elif state == State.AIM or state == State.COMPUTER:
		_tee_peg.visible = false
	var ground_y := hole.terrain.height_at(base.x, base.z)
	var height := maxf(base.y - ground_y, 0.0)
	var fade := 1.0 - clampf(height / 2.0, 0.0, 1.0)
	_ball_shadow.visible = ball.visible and fade > 0.0
	if _ball_shadow.visible:
		_ball_shadow.position = Vector3(base.x, ground_y + 0.006, base.z)
		_ball_shadow.scale = Vector3.ONE * r * 2.6 * (1.0 + height)
		(_ball_shadow.material_override as ShaderMaterial).set_shader_parameter("strength", 0.6 * fade)


## Each player's look: the golfer they made in the player creator, or the
## standard golfer. Computer golfers get a look of their own (from their
## name) unless the game's own golfers are loaded.
func _choose_looks() -> void:
	_looks.clear()
	var profiles := PlayerProfiles.load_saved()
	var free := AssetProviders.golfer_assets is PlaceholderGolferAssets
	for i in scoring.player_count():
		var player_name: String = round_setup.names[i] if i < round_setup.names.size() else ""
		var look := profiles.look_of(player_name) if not player_name.is_empty() else null
		if look == null and free:
			look = GolferRoster.look_for(player_name) if round_setup.is_computer(i) else PlayerLook.default_look()
		_looks.append(look)


## This hole's golfers, one per look, hidden until their turn.
## The golfers for this hole: the same players as last hole keep their
## rigs (FreeGolfer.create bakes the meshes, several ms each), re-parented
## to the new hole; only a look the cache has never seen, or one edited
## since, is built fresh. A rig left visible, mid-pose or mid-walk from
## the last hole is reset where it is next used (_place_golfer).
func _make_golfers() -> void:
	_golfers.clear()
	golfer = null
	var made := {}
	for i in scoring.player_count():
		var look: PlayerLook = _looks[i] if i < _looks.size() else null
		var key := look.key() if look != null else ""
		if graphics != null and graphics.photo_golfer:
			key += "|photo"
		if not made.has(key):
			var g := _golfer_rigs.get(key) as GolferRig
			if g == null or not is_instance_valid(g):
				g = null
				if look != null:
					g = FreeGolfer.create(look)
				if g == null:
					g = AssetProviders.golfer_assets.create_golfer_for(look)
				if graphics != null and graphics.photo_golfer:
					g = PhotoGolfer.wrap(g, look)
				_golfer_rigs[key] = g
			g.visible = false
			if g.get_parent() != hole_root:
				hole_root.add_child(g)
			made[key] = g
		_golfers.append(made[key])
	if not _golfers.is_empty():
		golfer = _golfers[0]


## Makes player `i`'s golfer the one on the tee.
func _use_golfer(i: int) -> void:
	if _golfers.is_empty():
		return
	var g := _golfers[clampi(i, 0, _golfers.size() - 1)]
	if g != golfer and golfer != null:
		golfer.visible = false
	golfer = g


## Colours a ball as player `i` chose (white unless they picked another).
func _tint_ball(m: MeshInstance3D, i: int) -> void:
	if m == null:
		return
	var look: PlayerLook = _looks[i] if i < _looks.size() else null
	var mat := m.material_override as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("albedo", look.ball if look != null else Color.WHITE)


func _place_golfer() -> void:
	if golfer == null:
		return
	var dir := _aim_dir()
	var left := Vector3.UP.cross(dir)
	golfer.basis = Basis.looking_at(-left, Vector3.UP)
	golfer.position = ball_at + left * 0.75
	var was_hidden := not golfer.visible
	golfer.visible = true
	# Players wriggle their feet into the sand to take a bunker stance.
	var in_sand := hole.terrain.surface_at(ball_at.x, ball_at.z) == Surface.Type.SAND
	golfer.set_ground(hole.terrain.height_at, FEET_IN_SAND if in_sand else 0.0)
	golfer.set_shot(clubs[club_index], _flat_distance(ball_at, hole.pin))
	# The bag first: at a new ball the golfer takes his club out of it.
	_place_stand_bag()
	golfer.set_bag(stand_bag if stand_bag != null and stand_bag.visible else null)
	golfer.set_teed(lie == Surface.Type.TEE, tee_gap_for(clubs[club_index]) if lie == Surface.Type.TEE else 0.0)
	# Quick pace: straight over the ball, as in Links 2003. The full routine
	# (club from the bag, tee up, setup, putt read) ran 10 to 20 s a shot,
	# for the player and for every computer golfer, who waited it out.
	if golfer is FreeGolfer:
		(golfer as FreeGolfer).walk_in = not graphics.quick_pace
	golfer.play(&"address")
	if was_hidden:
		golfer.snap_pose()


## The stand bag for this quality (the light one on Low and the Web), or
## none while a caddie carries the bag or the clubs ride on the buggy.
func _set_stand_bag() -> void:
	var lite := StandBag.use_lite(graphics.quality)
	if stand_bag != null and stand_bag.mesh != StandBag.shared_mesh(lite):
		stand_bag.queue_free()
		stand_bag = null
	if stand_bag == null:
		stand_bag = StandBag.new(lite)
		add_child(stand_bag)
	if hole != null and state == State.AIM:
		_bag_for = Vector3.INF
		_place_stand_bag()
	else:
		stand_bag.visible = stand_bag.visible and caddie == null and buggy == null


## Sets the bag down behind the golfer for this shot, once per ball: it
## stays put while the player turns to aim or changes club.
func _place_stand_bag() -> void:
	if stand_bag == null or hole == null:
		return
	if caddie != null or buggy != null or golfer == null:
		stand_bag.visible = false
		_bag_for = Vector3.INF
		return
	if stand_bag.visible and ball_at.distance_to(_bag_for) < 0.01:
		return
	_bag_for = ball_at
	stand_bag.place(hole.terrain, ball_at, _aim_dir())


## The aim ring is a flat painted band, like a TV graphic laid on the
## grass, not a 20 cm tyre: the torus is squashed to AIM_FLAT of its width,
## so a putt's ring no longer stands over the cup like a yellow can.
static func _aim_marker_scale(size: float) -> Vector3:
	return Vector3(size, AIM_FLAT * size, size)


## The aim ring's look for the presentation: AIM_STYLE_SIM for Broadcast
## and Tour, AIM_STYLE_CLASSIC for Classic Links.
static func aim_style(sim: bool) -> Dictionary:
	return AIM_STYLE_SIM if sim else AIM_STYLE_CLASSIC


func _update_aim_marker() -> void:
	var club := clubs[club_index]
	var dir := _aim_dir()
	var reach := 0.0
	var size := 1.0
	var style := aim_style(broadcast)
	_aim_mat.albedo_color = style.colour
	_aim_ring.inner_radius = style.putt_inner if club.is_putter else style.inner
	if club.is_putter:
		reach = minf(_flat_distance(ball_at, hole.pin), club.total_m)
		size = style.putt
	else:
		reach = club.carry_m * shot_model.reach_scale(club) * shot_model.lie_power(lie, club)
		size = clampf(reach * 0.02, 1.0, 4.0)
	var p := ball_at + dir * reach
	# On a mown green a putt's ring lies on the grass, not floating over the cup.
	p.y = hole.terrain.height_at(p.x, p.z) + (PUTT_AIM_LIFT if club.is_putter and broadcast else AIM_LIFT)
	aim_marker.position = p
	aim_marker.scale = _aim_marker_scale(size)
	aim_marker.visible = true
	_update_breakline()


## The aim point over the picture (AimReticle) while a person lines up a
## full shot: the ring on the grass is lost behind crests and in the haze.
func _update_reticle(paused: bool) -> void:
	var r := hud.aim_reticle
	var show := (state == State.AIM or (state == State.SWING and not hud.meter.is_swinging() and not hud.mouse_swing.is_swinging())) \
		and not paused and not _replaying and not camera.flying() and not hud.hand_over.visible \
		and aim_marker != null and aim_marker.visible and _human_turn() and not clubs[club_index].is_putter \
		and not _chip and read_view == GreenRead.View.PLAY
	var at := aim_marker.global_position if aim_marker != null else Vector3.ZERO
	if not show or camera.is_position_behind(at):
		r.hide_reticle()
		return
	var p := camera.unproject_position(at)
	if not get_viewport().get_visible_rect().grow(-8.0).has_point(p):
		r.hide_reticle()
		return
	var blind := not RoundCamera.sight_clear(hole.terrain, camera.global_position, at + Vector3.UP * 0.3)
	r.show_at(p, AimReticle.label_for(_flat_distance(ball_at, at), blind), blind)


## The wind, and with Weather on the day's weather: "8 mph, against  ·  Drizzle, 11°C".
func _conditions_text() -> String:
	var text := wind.describe(aim_deg)
	if _weather_shown():
		text += "  \u00b7  " + weather.describe()
	return text


func _weather_shown() -> bool:
	return weather != null and graphics.weather != GraphicsSettings.WeatherMode.FINE


func _update_hud() -> void:
	var club := clubs[club_index]
	var to_pin := _flat_distance(ball_at, hole.pin)
	var pin_text := _pin_text()
	var club_text := club.full_name
	if _chip and not club.is_putter:
		club_text += " chip"
	elif not club.is_putter:
		club_text += " (%s)" % Units.long(_club_reach())
	if not club.is_putter and not shape.is_square():
		club_text += "  " + shape.describe()
	var thru := card.holes_played()
	var total := "E" if thru == 0 else Scorecard.format_to_par(card.to_par())
	var text := "%s    Hole %d    Par %d    %s\n" % [course.course_name, hole.number, hole.par, Units.long(hole.length_m())]
	if players.size() > 1 or opponents[shooter] != null:
		text += "%s    " % _player_label(shooter)
	text += "Stroke %d    To pin %s    Lie: %s\nClub: %s    Wind: %s\nRound: %s thru %d" % [
		strokes + 1, pin_text, lie_text(lie), club_text, _conditions_text(), total, thru]
	var status := scoring.status_text()
	if not status.is_empty():
		text += "\n" + status
	hud.info.text = text
	hud.show_wind(wind, aim_deg)
	hud.spin.show_shape(shape)
	# The aim marker sits on the ground where the shot is aimed.
	var aim_at := aim_marker.position
	var rise := hole.terrain.height_at(aim_at.x, aim_at.z) - 0.05 - ball_at.y if aim_marker.visible else 0.0
	var reach_text := Units.long(_club_reach())
	if club.is_putter:
		reach_text = pin_text
	hud.show_shot(club, reach_text, rise, surface_name(lie), 1.0 if club.is_putter else shot_model.lie_power(lie, club))
	if broadcast:
		hud.overlay.set_status(_status(state == State.AIM or state == State.SWING))
	_update_tour()
	_update_putting_panel()
	_update_yard_scale()


## The player's name, with the level of a computer golfer unless the name
## already says it.
func _player_label(i: int) -> String:
	var cpu := opponents[i]
	var label := scoring.names[i]
	if cpu != null and not label.begins_with(cpu.skill.level_name()):
		label += " (%s)" % cpu.skill.level_name()
	return label


func _clear_trail() -> void:
	_trail_mesh.clear_surfaces()
	tracer.clear()


func _draw_trail(upto: int, head: Vector3) -> void:
	_trail_mesh.clear_surfaces()
	tracer.clear()
	# Putts and other shots along the ground get no trail: the ball itself
	# shows the line, and a trail drew over it. The trail runs through the
	# ball's centre, not above it.
	if shot == null or upto < 1 or shot.carry_m < 1.0:
		return
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in upto + 1:
		_trail_mesh.surface_add_vertex(shot.points[i])
	_trail_mesh.surface_add_vertex(head)
	_trail_mesh.surface_end()
	if broadcast:
		# A TV tracer follows the flight and stops where the ball first
		# lands: the bounces and roll are never traced.
		var land := tracer_end(shot)
		if upto >= land:
			tracer.draw(shot.points, land - 1, shot.first_landing, camera.global_position, -camera.global_transform.basis.z)
		else:
			tracer.draw(shot.points, upto, head, camera.global_position, -camera.global_transform.basis.z)


## The index of the shot's first landing among its points (the last point
## for a shot that never leaves the ground, such as a putt).
static func tracer_end(s: ShotResult) -> int:
	var n := s.points.size()
	if s.carry_m < 1.0 or n < 2:
		return n - 1
	var best := n - 1
	var best_d := INF
	for i in range(1, n):
		var d := s.points[i].distance_squared_to(s.first_landing)
		if d < best_d:
			best_d = d
			best = i
	return best


# --- Camera ------------------------------------------------------------------

## Behind the ball, looking down the aim line. Links cuts straight to the
## new view rather than gliding, so this always snaps.
func _aim_camera(_snap: bool) -> void:
	if golfer:
		# Reading the putt, the golfer is the one looking, not standing over it.
		golfer.visible = read_view == GreenRead.View.PLAY
	if read_view != GreenRead.View.PLAY and hole != null:
		var pose := GreenRead.view_pose(read_view, hole.terrain, ball_at, hole.pin)
		if _orbit_view == read_view:
			pose = GreenRead.orbit_pose(hole.terrain, _orbit_pivot, _orbit)
		camera.look_from(pose[0], pose[1])
	else:
		camera.aim(ball_at, _aim_dir(), clubs[club_index].is_putter, _flat_distance(ball_at, _aim_target()))
	if _target_view.busy():
		# Out at the target the aim (or the club) changed: the view follows
		# the new target, and comes home to the new aim view. The round
		# camera has just been put there; the next step puts it back out.
		_target_view.retarget(_target_pose(), _camera_pose())


# --- View target -------------------------------------------------------------

## Whether the player can look out at the target now: their own turn,
## lining up the shot.
func _target_view_allowed() -> bool:
	return state == State.AIM and not _replaying and hole != null and aim_marker != null \
		and not camera.flying() and not hud.hand_over.visible and _human_turn() and not _is_remote() \
		and not hud.mouse_swing.is_swinging()


## Y, pad Y or the HUD button: out to look at the target, or back again.
func _toggle_target_view() -> void:
	if _target_view.out():
		_target_view.go_home()
		return
	if _target_view.busy():
		_target_view.go_out(_target_pose())
		return
	if not _target_view_allowed():
		return
	if read_view != GreenRead.View.PLAY:
		# Out from a putting read view, home to the usual view behind the ball.
		read_view = GreenRead.View.PLAY
		_orbit_view = -1
		_update_putting_panel()
		_aim_camera(false)
	_target_view.terrain = hole.terrain
	var home := _camera_pose()
	_target_view.start(home[0], home[1], _target_pose(), home)


## Where the camera stands now and what it looks at.
func _camera_pose() -> Array:
	var c := camera.global_transform
	return [c.origin, c.origin - c.basis.z * 50.0]


func _target_pose() -> Array:
	return TargetView.pose(hole.terrain, ball_at, aim_marker.position, clubs[club_index].is_putter)


func _step_target_view(delta: float) -> void:
	var home := _target_view.step(delta)
	if home:
		_aim_camera(false)  # exactly the aim view again
		return
	camera.position = _target_view.position
	var to_look := _target_view.look - _target_view.position
	if to_look.length() > 0.1 and absf(to_look.normalized().y) < 0.99:
		camera.look_at(_target_view.look)


# --- Broadcast presentation ---------------------------------------------------

func _pin_text() -> String:
	var to_pin := _flat_distance(ball_at, hole.pin)
	if lie == Surface.Type.GREEN or to_pin < 20.0:
		return Units.short(to_pin)
	return Units.long(to_pin)


## What the broadcast graphics show for the current player and shot.
func _status(aiming: bool) -> Dictionary:
	var club := clubs[club_index]
	var thru := card.holes_played()
	var club_text := club.full_name
	if not club.is_putter:
		club_text += "  (%s)" % Units.long(_club_reach())
		if not shape.is_square():
			club_text += "  " + shape.describe()
	var elev := Units.rise(hole.pin.y - ball_at.y)
	return {
		"hole": hole.number, "par": hole.par, "yards": roundi(hole.length_m() * YARDS_PER_METRE),
		"player": scoring.names[shooter], "to_par": "E" if thru == 0 else Scorecard.format_to_par(card.to_par()),
		# Once holed (or picked up), the strokes taken, not the next one: the
		# score bug said "SHOT 5" over a 4.
		"thru": thru, "stroke": strokes if players[current].done() else strokes + 1, "club": club_text, "to_pin": _pin_text(),
		"lie": lie_text(lie), "lie_type": lie, "lie_power": 1.0 if club.is_putter else shot_model.lie_power(lie, club),
		"wind": wind.describe(aim_deg), "elevation": elev,
		"ticker": _ticker_text(), "aiming": aiming,
	}


## The scrolling line along the bottom: the leaderboard with more than one
## player, otherwise the round so far.
func _ticker_text() -> String:
	var parts: Array[String] = []
	if round_setup.mode == GameModes.Mode.MATCH:
		# standings() is the final result ("Ann wins"); mid-match say who leads.
		parts.append(scoring.status_text().to_upper())
	elif not _career_title.is_empty():
		parts.append(_career_title.to_upper())
		parts.append_array(_career_board)
		parts.append("HOLE %d OF %d" % [hole_index + 1, holes.size()])
		var thru_c := card.holes_played()
		if thru_c > 0:
			parts.append("TODAY %s THRU %d" % [Scorecard.format_to_par(card.to_par()), thru_c])
	elif scoring.player_count() > 1:
		parts.append("LEADERBOARD")
		parts.append_array(leaderboard_lines(scoring.standings()))
	else:
		# A round on your own has no field to scroll: the course, hole,
		# score and wind are all on the score bug and the wind dial already,
		# and a ticker repeating them read as clutter (2K25 quality pass).
		return ""
	return "      \u00b7      ".join(parts)


## "1. ANN  72 (E)" per standings row; level scores share a place ("T2.").
static func leaderboard_lines(rows: Array) -> Array[String]:
	var out: Array[String] = []
	for i in rows.size():
		var pos := i
		while pos > 0 and str(rows[pos - 1][1]) == str(rows[i][1]):
			pos -= 1
		var tied := (i > 0 and str(rows[i - 1][1]) == str(rows[i][1])) \
			or (i + 1 < rows.size() and str(rows[i + 1][1]) == str(rows[i][1]))
		out.append("%s%d. %s  %s" % ["T" if tied else "", pos + 1, str(rows[i][0]).to_upper(), rows[i][1]])
	return out


## The shot card, a caption and the crowd after a shot (strokes already
## counted). Great shots get an automatic replay.
func _report_shot() -> void:
	var putting := clubs[club_index].is_putter
	var surface := hole.terrain.surface_at(shot.rest.x, shot.rest.z)
	var to_pin := _flat_distance(shot.rest, hole.pin)
	if shot.outcome == ShotResult.Outcome.HOLED:
		to_pin = 0.0
	hud.overlay.show_pip(false)
	var past := Vector2(shot.rest.x - hole.pin.x, shot.rest.z - hole.pin.z).dot(Vector2(hole.pin.x - shot_from.x, hole.pin.z - shot_from.z)) > 0.0
	var line: Array = Commentary.pick(shot, surface, putting, to_pin, _shot_from_pin, _commentary_rng, past, Commentary.lipped(shot, hole.pin), Biome.of(hole.terrain))
	_caption_crowd(line[1])
	if gallery != null and is_instance_valid(gallery):
		gallery.react(line[1])
	match line[1] if _crowd_on() else -1:
		Commentary.Crowd.POLITE:
			sounds.play(&"applause")
		Commentary.Crowd.CHEER:
			sounds.play(&"crowd_cheer")
		Commentary.Crowd.ROAR:
			sounds.play(&"crowd_roar")
		Commentary.Crowd.GROAN:
			sounds.play(&"crowd_groan")
		Commentary.Crowd.OOH:
			if not _crowd_built:  # it was heard as the ball ran at the hole
				sounds.play(&"crowd_ooh")
		_:
			# Spectators round the tee applaud a tee shot that finds the short grass.
			if _crowd_on() and strokes == 1 and not putting and (surface == Surface.Type.FAIRWAY or surface == Surface.Type.GREEN):
				sounds.play(&"crowd_tee")
	if not str(line[0]).is_empty():
		hud.show_message(line[0], 4.0)
	var where := "In the hole" if shot.outcome == ShotResult.Outcome.HOLED else surface_name(surface)
	if shot.outcome == ShotResult.Outcome.WATER:
		where = "Water"
	elif shot.outcome == ShotResult.Outcome.OUT_OF_BOUNDS:
		where = "Out of bounds"
	var left := "-" if to_pin == 0.0 else (Units.short(to_pin) if to_pin < 20.0 else Units.long(to_pin))
	var dist := func(m: float) -> String: return Units.short(m) if putting else Units.long(m)
	hud.overlay.shot_card({
		"title": "%s  shot %d" % [clubs[club_index].full_name, strokes],
		"putt": Units.short(_shot_from_pin) if putting else "-",
		"carry": "-" if putting else dist.call(shot.carry_m),
		"roll": "-" if putting else dist.call(maxf(0.0, shot.total_m - shot.carry_m)),
		"total": dist.call(shot.total_m),
		"height": "-" if putting else Units.height(shot.apex_m),
		"lie": where, "to_pin": left,
	})
	var great := shot.outcome == ShotResult.Outcome.HOLED and (not putting or _shot_from_pin > 9.0)
	great = great or (not putting and to_pin < 2.0 and _shot_from_pin > 60.0)
	if great:
		_replay_delay = AUTO_REPLAY_DELAY


## Replays the last shot from new camera angles, slowing down round the
## landing. Works between shots and after holing out; a click ends it.
func start_replay() -> bool:
	if shot == null or _replaying or not (state == State.SHOT_RESULT or state == State.HOLE_DONE):
		return false
	_replaying = true
	_replay_count += 1
	_replay_time = 0.0
	_ball_was_visible = ball.visible
	ball.visible = true
	hud.overlay.set_replay(true)
	hud.overlay.hide_shot_card()
	_clear_trail()
	var putting := clubs[club_index].is_putter
	camera.aim(shot_from, _aim_dir(), putting)
	camera.golfer = golfer
	camera.follow(shot, hole.pin, putting, _replay_count * 3 + 1)
	if golfer:
		golfer.play(&"putt" if putting else &"swing")
		golfer.watch(ball, 0.7 if putting else 0.3)
	_launch_wait = _impact_wait(putting)
	if _launch_wait <= 0.0:
		sounds.play_detail(&"hit", _strike_sound)
	return true


func _process_replay(delta: float) -> void:
	if _waiting_for_impact(delta):
		return
	var t_land := RoundCamera.time_near(shot, shot.first_landing) if shot.bounces > 0 else -100.0
	var slow := absf(_replay_time - t_land) < REPLAY_SLOW_SPAN
	slow = slow or (shot.outcome == ShotResult.Outcome.HOLED and _replay_time > shot.time_s - 1.2)
	_replay_time += delta * (REPLAY_SLOW if slow else 1.0)
	var p := shot.position_at(_replay_time)
	_place_ball(p)
	_draw_trail(shot.sample_index_at(_replay_time), p)
	if shot.outcome == ShotResult.Outcome.HOLED and _replay_time >= shot.time_s:
		ball.visible = false
	if _replay_time >= shot.time_s + REPLAY_HOLD:
		_stop_replay()


func _stop_replay() -> void:
	_replay_delay = -1.0
	_launch_wait = 0.0
	if not _replaying:
		return
	_replaying = false
	hud.overlay.set_replay(false)
	hud.overlay.wipe()
	ball.visible = _ball_was_visible
	_place_ball(shot.rest)
	_draw_trail(shot.points.size() - 1, shot.rest)
	result_timer = RESULT_PAUSE
	if broadcast and (state == State.HOLE_DONE or state == State.ROUND_DONE):
		camera.hole_out_view(hole.pin, hole.pin - shot_from)


## Where the green-side inset camera points: at the ball, but like a TV
## camera holding the green it tilts up at most PIP_MAX_TILT, so a high
## ball crosses the frame rather than the shot filling with sky.
const PIP_MAX_TILT := 12.0


static func pip_target(cam: Vector3, ball: Vector3) -> Vector3:
	var flat := Vector2(ball.x - cam.x, ball.z - cam.z).length()
	var t := ball
	t.y = minf(ball.y, cam.y + flat * tan(deg_to_rad(PIP_MAX_TILT)))
	return t


func _place_pip_camera() -> void:
	var start := shot.points[0]
	var back := Vector3(hole.pin.x - start.x, 0.0, hole.pin.z - start.z).normalized()
	var p := hole.pin + back * 9.0 + Vector3.UP * 2.0
	p.y = maxf(p.y, hole.terrain.height_at(p.x, p.z) + 1.5)
	var cam := hud.overlay.pip_camera
	cam.position = p
	cam.look_at(hole.pin + Vector3.UP * 0.5)
	hud.overlay.set_pip_look(post.material() if post != null and post.visible else null, camera.attributes)


## The putting grid: the Broadcast TV graphic, or Links 2003's grid at the
## skill levels that have it (Settings > Putting grid sets the look).
func _update_green_grid() -> void:
	var on := _grid_allowed() and grid_on and graphics.putting_grid > 0 and state == State.AIM \
		and clubs[club_index].is_putter and (lie == Surface.Type.GREEN or lie == Surface.Type.FRINGE)
	green_grid.visible = on
	if graphics.putting_grid > 0 and _grid_allowed():
		green_grid.style = (graphics.putting_grid - 1) as GreenGrid.Style
	if on:
		green_grid.build_async(hole.terrain, ball_at, hole.pin)
	elif graphics.putting_grid > 0 and _grid_allowed() and hole != null:
		# Built ahead from the tee, so it's up the moment the ball is on the
		# green.
		green_grid.prewarm(hole.terrain, hole.pin)


# --- Golfer voice -------------------------------------------------------------

## Picks the golfer's lines for the shot just struck: one at impact now, one
## during the flight or roll, one at the landing (GolferVoice). Timings are
## best guesses: a third of the way through a putt, a second into a flight.
func _plan_voice(power: float, accuracy: float) -> void:
	_voice_flight_at = INF
	_voice_landing = ""
	if voice == null:
		return
	var putting := clubs[club_index].is_putter
	var from_tee := strokes == 0 and hole.par > 3
	voice.say(GolferVoice.swing_event(power, accuracy, putting))
	var dir := _aim_dir()
	var land := shot.first_landing if shot.bounces > 0 else shot.rest
	var left_m := (land - shot_from).dot(Vector3.UP.cross(dir))
	var to_pin := 0.0 if shot.outcome == ShotResult.Outcome.HOLED else _flat_distance(shot.rest, hole.pin)
	var to_hole := Vector2(hole.pin.x - shot_from.x, hole.pin.z - shot_from.z)
	var past := Vector2(shot.rest.x - hole.pin.x, shot.rest.z - hole.pin.z).dot(to_hole) > 0.0
	_voice_flight = GolferVoice.flight_event(shot, putting, from_tee, to_pin, past, left_m)
	_voice_flight_at = shot.time_s * 0.35 if putting else minf(1.0, shot.time_s * 0.4)
	if not putting and shot.bounces > 0:
		var land_past := Vector2(land.x - hole.pin.x, land.z - hole.pin.z).dot(to_hole) > 0.0
		_voice_landing = GolferVoice.landing_event(shot, from_tee, _flat_distance(land, hole.pin), land_past)


# --- Tour graphics ------------------------------------------------------------

## Feeds TourGraphics and draws the driving zone or the putt read while a
## shot is being set up; hides them once it's struck.
func _update_tour() -> void:
	if not tour or hole == null:
		return
	var aiming := state == State.AIM or state == State.SWING
	var putting := clubs[club_index].is_putter
	var to_pin := _flat_distance(ball_at, hole.pin)
	var zone := {}
	if aiming and not putting and strokes == 0 and hole.par > 3:
		var spread: float = DrivingZone.SPREAD_DEG[clampi(graphics.skill, 0, DrivingZone.SPREAD_DEG.size() - 1)]
		zone = DrivingZone.compute(hole, ball_at, aim_deg, _club_reach(), strokes, spread)
		driving_zone.show_zone(zone, hole, ball_at, aim_deg)
	else:
		driving_zone.clear()
	hud.tour.zone = zone
	var read := {}
	if aiming and putting and (lie == Surface.Type.GREEN or (lie == Surface.Type.FRINGE and to_pin < 15.0)):
		if not _putt_from.is_equal_approx(ball_at):
			_putt = PuttRead.read(shot_model, clubs, hole, ball_at, lie)
			_putt_from = ball_at
		read = _putt
		putt_read.show_read(read, ball_at)
	else:
		putt_read.clear()
	hud.tour.putt = read
	if _tour_map == null:
		_tour_map = HoleMap.build(hole)
	if aiming and not putting:
		hud.overlay.hide_shot_card()  # the map has that corner while aiming
	hud.tour.set_map(_tour_map, _tour_dots, ball_at, aiming and not putting)
	hud.tour.set_state(_tour_state(aiming, putting, to_pin))


func _tour_state(aiming: bool, putting: bool, to_pin: float) -> Dictionary:
	var club := clubs[club_index]
	var rows: Array = []
	if _tournament != null and _tournament.format != Tournament.Format.MATCH and _tournament.format != Tournament.Format.SKINS:
		rows = _tournament_rail()
	else:
		for i in scoring.names.size():
			var c := scoring.cards[i]
			rows.append({"name": scoring.names[i], "player": i, "current": i == shooter,
				"score": c.to_par(), "to_par": "E" if c.holes_played() == 0 or c.to_par() == 0 else Scorecard.format_to_par(c.to_par())})
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score < b.score or (a.score == b.score and a.player < b.player))
		for i in rows.size():
			var score: int = rows[i].score
			var first := i
			while first > 0 and int(rows[first - 1].score) == score:
				first -= 1
			var tied: bool = first < i or (i + 1 < rows.size() and int(rows[i + 1].score) == score)
			rows[i].pos = ("T%d" if tied else "%d") % (first + 1)
	var round_text := course.course_name
	if _tournament != null:
		round_text = _career_title
	elif round_setup != null:
		round_text = "%s  \u00b7  %s" % [course.course_name, GameModes.MODE_NAMES[round_setup.mode]]
	return {
		"to_play": holes.size() - hole_index, "round": round_text,
		"rows": rows, "hole": hole.number, "par": hole.par, "yards": roundi(hole.length_m() * YARDS_PER_METRE),
		"stroke": strokes + 1, "aiming": aiming, "putting": putting, "club": club.full_name,
		"carry_yd": roundi(club.carry_m * shot_model.lie_power(lie, club) * YARDS_PER_METRE),
		"total_yd": roundi(_club_reach() * YARDS_PER_METRE), "to_pin_yd": roundi(to_pin * YARDS_PER_METRE),
		"wind_mph": 0.0 if wind.is_calm() else wind.speed_mph(), "wind_rel_deg": wind.relative_deg(aim_deg),
		"expected": strokes + OpponentSkill.expected_strokes(to_pin, lie),
	}


## The Tour rail in a tournament: the top of the live leaderboard, then
## anyone in the person's group below it, each with the holes they have
## played ("-6 (12)"). The golfer on the shot is picked out.
func _tournament_rail() -> Array:
	var t := _tournament
	var rows := t.live_rows(card.holes_played(), _tournament_cards())
	var out: Array = []
	for k in rows.size():
		var row: Dictionary = rows[k]
		var seat := scoring.names.find(str(row.name))
		if k >= 5 and seat < 0:
			continue
		var total := int(row.total)
		var text := t._value_text(total) if t.format == Tournament.Format.STABLEFORD else ("E" if total == 0 else Scorecard.format_to_par(total))
		var thru := int(row.thru)
		if thru > 0 and thru < holes.size():
			text += " (%d)" % thru
		elif thru >= holes.size():
			text += " F"
		out.append({"name": str(row.name), "player": seat if seat >= 0 else 4 + k, "current": seat == shooter,
			"score": total, "to_par": text, "pos": str(row.pos)})
		if out.size() >= 8:
			break
	return out


# --- Putting: green reading and the practice green -----------------------------

## The person at the keyboard is setting up a putt on (or by) the green.
func _putting_on_green() -> bool:
	return state == State.AIM and clubs[club_index].is_putter \
		and (lie == Surface.Type.GREEN or lie == Surface.Type.FRINGE) and _human_turn()


func _human_turn() -> bool:
	return shooter < opponents.size() and opponents[shooter] == null


## The grid shows as the Broadcast TV graphic, otherwise where Links 2003
## allows it (not at Elite skill).
func _grid_allowed() -> bool:
	return broadcast or GreenRead.grid_allowed(graphics.skill)


## The greens roll by Links 2003's own model (the game's executable found).
func _links_greens() -> bool:
	var links := OlcoreShotModel.links_of(shot_model)
	return links != null and links.aero != null


## Ctrl+G: the next look for the grid, as the game's Ctrl+G swaps its yellow
## and coloured grids.
func _cycle_grid_style() -> void:
	graphics.putting_grid = graphics.putting_grid % (GraphicsSettings.PUTTING_GRID_NAMES.size() - 1) + 1
	graphics.save()
	grid_on = true
	_update_green_grid()
	hud.show_message("Grid: " + GraphicsSettings.PUTTING_GRID_NAMES[graphics.putting_grid], 1.5)


func _update_green_aids() -> void:
	if hole == null:
		return
	_update_breakline()
	_update_putt_scale()  # first: the assistant's dot sits on this meter
	_update_assistant()
	_update_putting_panel()


## The Broadcast and Tour putting meter's distance scale: how far a putt at
## each point of the meter rolls on a level green of this course's speed,
## by the round's own physics, plus the hole's distance as a mark. In Quick
## pace with the meter it is one of PuttMeterScale's fixed meters, a ruler
## in feet. The player still reads the slope and makes the stroke; Classic
## Links keeps the original's bare meter.
func _update_putt_scale() -> void:
	if not hud.meter.modern or not _putting_on_green() or shot_model == null:
		hud.meter.set_putt_scale(PackedFloat32Array(), -1.0)
		hud.meter.putt_label = ""
		hud.mouse_swing.set_putt_scale(PackedFloat32Array(), -1.0)
		_putt_meter = PuttMeterScale.bare()
		return
	var hole_ft := Vector2(hole.pin.x - ball_at.x, hole.pin.z - ball_at.z).length() * LinksLaunch.FEET_PER_METRE
	# 21 putts on a level green: the same wherever the ball is, so worked
	# out once per putter, lie and green speed. Worked out a sample a frame
	# (_step_putt_scale), like the yard scale: all 21 at once stalled every
	# arrival on the green (about 400 ms on a slow machine).
	var key := _putt_scale_key()
	if not _putt_scales.has(key):
		if _putt_job_key != key:
			# A new key starts over (the putter or the lie changed under
			# a job still running); the meter reads the bare meter until
			# the samples land, as the yard scale does.
			_putt_job_key = key
			_putt_job = putt_meter_values()
			_putt_done = PackedFloat32Array()
			_putt_meter = PuttMeterScale.bare()
			hud.meter.set_putt_scale(PackedFloat32Array(), -1.0)
			hud.mouse_swing.set_putt_scale(PackedFloat32Array(), -1.0)
		return
	_putt_job_key = ""
	_putt_job = PackedFloat32Array()
	_putt_done = PackedFloat32Array()
	var full: PackedFloat32Array = _putt_scales[key]
	if graphics.quick_pace and graphics.swing_method != 1:
		_putt_meter = PuttMeterScale.for_hole(full, hole_ft)
	else:
		_putt_meter = PuttMeterScale.bare()
		_putt_meter.full = full
	hud.meter.set_putt_scale(_putt_meter.feet_scale(), hole_ft)
	hud.meter.putt_label = _putt_meter.label()
	# The mouse putt is not on the fixed meters: the full meter's scale.
	hud.mouse_swing.set_putt_scale(full, hole_ft)


## The putting meter the caddie talks in: the mouse swing's putt is not on
## the fixed meters.
func _caddie_putt_meter() -> PuttMeterScale:
	return PuttMeterScale.bare() if graphics.swing_method == 1 else _putt_meter


var _putt_scales := {}  ## see _update_putt_scale()
## A putt scale being worked out a sample a frame (_step_putt_scale): the
## key it is for, the meter values still to run and the samples so far.
var _putt_job_key := ""
var _putt_job := PackedFloat32Array()
var _putt_done := PackedFloat32Array()


## What a putt scale depends on: the shot model, the putter and the lie.
func _putt_scale_key() -> String:
	return "%d|%s|%d" % [shot_model.get_instance_id(), clubs[club_index].short_name, lie]


## The meter values the putt scale samples: 0, 1/20 ... 1 of a meter whose
## top is `share` of the full meter's power.
static func putt_meter_values(share := 1.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in 21:
		out.append(maxf(float(i) / 20.0 * share, 0.02))
	return out


## Feet a putt rolls on a level green for meter values 0, 1/20 ... 1 of a
## meter whose top is `share` of the full meter's power, by `model`'s own
## physics. The model's random numbers and mouse swing are left as they
## were, so the round plays out the same.
static func putt_roll_feet(model: ShotModel, putter: Club, from_lie: int, share := 1.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var flat := FlatTerrain.new(Surface.Type.GREEN)
	var links := OlcoreShotModel.links_of(model)
	var rng_state := links.rng.state if links != null else 0
	var mouse: LinksMouse.Outcome = links.mouse_swing if links != null else null
	if links != null:
		links.mouse_swing = null
	for v in putt_meter_values(share):
		out.append(putt_roll_one(model, putter, from_lie, flat, v))
	if links != null:
		links.rng.state = rng_state
		links.mouse_swing = mouse
	return out


## One sample of putt_roll_feet: feet a putt at meter value `v` rolls on
## the level green `flat`, by `model`'s own physics.
static func putt_roll_one(model: ShotModel, putter: Club, from_lie: int, flat: CourseTerrain, v: float) -> float:
	var start := model.launch(putter, v, 0.0, 0.0, from_lie, Vector3.ZERO)
	var r := model.simulate(start, flat, Vector3(0, 0, 1.0e5))
	return Vector2(r.rest.x, r.rest.z).length() * LinksLaunch.FEET_PER_METRE


## Works out a putt scale a sample a frame, like _step_yard_scale: one
## putt on a flat green per frame, with the model's random numbers and
## mouse swing held as putt_roll_feet (and carry_yards) hold them, so the
## samples land exactly as the all-at-once scale's and the round's own
## random numbers are left where they were.
func _step_putt_scale() -> void:
	if _putt_job.size() == 0 or _putt_done.size() >= _putt_job.size():
		return
	# A job for another putter or lie is dropped: _update_putt_scale
	# starts the right one when it is next asked.
	if _putt_job_key != _putt_scale_key():
		_putt_job_key = ""
		_putt_job = PackedFloat32Array()
		_putt_done = PackedFloat32Array()
		return
	var v := _putt_job[_putt_done.size()]
	var links := OlcoreShotModel.links_of(shot_model)
	var rng_state := links.rng.state if links != null else 0
	var mouse: LinksMouse.Outcome = links.mouse_swing if links != null else null
	if links != null:
		links.mouse_swing = null
	_putt_done.append(putt_roll_one(shot_model, clubs[club_index], lie, FlatTerrain.new(Surface.Type.GREEN), v))
	if links != null:
		links.rng.state = rng_state
		links.mouse_swing = mouse
	if _putt_done.size() == _putt_job.size():
		_putt_scales[_putt_job_key] = _putt_done.duplicate()
		_putt_job_key = ""
		_putt_job = PackedFloat32Array()
		_putt_done = PackedFloat32Array()
		_update_putt_scale()


## The Broadcast and Tour full-swing and chip meter's carry scale: what
## each quarter of the swing carries with this club from this lie, on the
## flat with no wind, by the round's own physics, so the bar reads in
## yards. Worked out a sample a frame (_step_yard_scale); Classic Links
## keeps the original's bare meter.
func _update_yard_scale() -> void:
	var club := clubs[club_index] if club_index < clubs.size() else null
	if not hud.meter.modern or shot_model == null or club == null or club.is_putter or not (state == State.AIM or state == State.SWING) or not _human_turn():
		_yard_key = []
		_yard_job = PackedFloat32Array()
		hud.meter.set_yard_scale(PackedFloat32Array(), PackedFloat32Array())
		return
	var key := [ball_at, club_index, lie, _chip]
	if key == _yard_key:
		return
	_yard_key = key
	# A scale already worked out for this club, lie and chip shot comes back
	# at once: the samples are run on the flat with no wind, so the ball's
	# own spot and the wind do not enter them.
	var cache_key := _yard_cache_key()
	var cached: Array = _yard_cache.get(cache_key, [])
	if not cached.is_empty():
		_yard_job = PackedFloat32Array()
		_yard_done = PackedFloat32Array()
		hud.meter.set_yard_scale(cached[0], cached[1])
		return
	_yard_job_key = cache_key
	_yard_job = yard_values(_chip)
	_yard_done = PackedFloat32Array()
	hud.meter.set_yard_scale(PackedFloat32Array(), PackedFloat32Array())


## What a yard scale depends on: the club, the lie and the chip shot. The
## shot model and the green record are in there so a model or green
## settings change re-works the scale instead of reusing a stale one.
func _yard_cache_key() -> Array:
	return [club_index, lie, _chip, shot_model, LinksGround.greens]


func _step_yard_scale() -> void:
	if _yard_job.size() == 0 or _yard_done.size() >= _yard_job.size():
		return
	var v := _yard_job[_yard_done.size()]
	_yard_done.append(carry_yards(shot_model, clubs[club_index], lie, _chip, v))
	if _yard_done.size() == _yard_job.size():
		if not _yard_job_key.is_empty():
			_yard_cache[_yard_job_key] = [_yard_job.duplicate(), _yard_done.duplicate()]
		hud.meter.set_yard_scale(_yard_job, _yard_done)
		_yard_job = PackedFloat32Array()


## The meter values the carry scale samples: the quarters, and a full
## swing's top of the overswing.
static func yard_values(chip: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.25, 0.5, 0.75, 1.0])
	if not chip:
		out.append(float(LinksPowerStroke.TOP - LinksPowerStroke.SNAP) / float(LinksPowerStroke.FULL_POWER - LinksPowerStroke.SNAP))
	return out


## Carry in yards of a square strike at meter value `v` with `club` from
## `from_lie`, on the flat with no wind (a chip's meter reads its own power
## table). The model's random numbers, mouse swing and chip flag are left
## as they were, so the round plays out the same.
static func carry_yards(model: ShotModel, club: Club, from_lie: int, chip: bool, v: float) -> float:
	var span := LinksPowerStroke.FULL_POWER - LinksPowerStroke.SNAP
	var power := v
	if chip:
		span = LinksPowerStroke.LAST - LinksPowerStroke.SNAP
		power = LinksPowerStroke.chip_power(LinksPowerStroke.SNAP + roundi(v * span)) / 100.0
	elif v > 1.0:
		power = LinksPowerStroke.full_power(LinksPowerStroke.SNAP + roundi(v * span))
	var links := OlcoreShotModel.links_of(model)
	var rng_state := links.rng.state if links != null else 0
	var mouse: LinksMouse.Outcome = links.mouse_swing if links != null else null
	var was_chip := links.chip if links != null else false
	if links != null:
		links.mouse_swing = null
		links.chip = chip
	var start := model.launch(club, power, 0.0, 0.0, from_lie, Vector3.ZERO)
	var r := model.simulate(start, FlatTerrain.new(Surface.Type.FAIRWAY), Vector3(0, 0, 1.0e5))
	if links != null:
		links.rng.state = rng_state
		links.mouse_swing = mouse
		links.chip = was_chip
	return r.carry_m * YARDS_PER_METRE


func _hide_green_aids() -> void:
	read_view = GreenRead.View.PLAY
	_orbit_view = -1
	if golfer:
		golfer.visible = true
	breakline.clear()
	assistant.clear()
	hud.meter.target = -1.0
	putting_panel.visible = false


## Links 2003's Breakline Indicator, at the aiming marker when it is on the
## green.
func _update_breakline() -> void:
	if breakline == null or hole == null:
		return
	var p := aim_marker.position
	if graphics.breakline and state == State.AIM and aim_marker.visible and _human_turn() \
			and hole.terrain.surface_at(p.x, p.z) == Surface.Type.GREEN:
		breakline.show_at(hole.terrain, p)
	else:
		breakline.clear()


## Links 2003's Putting Assistant: the read line and the power dot on the
## meter at Amateur, a band round the line at Professional.
func _update_assistant() -> void:
	var level := GreenRead.assistant_level(graphics.skill) if graphics.putting_assistant else 0
	if level == 0 or not _putting_on_green():
		assistant.clear()
		hud.meter.target = -1.0
		hud.mouse_swing.target = -1.0
		return
	if not _assist_from.is_equal_approx(ball_at):
		_assist = PuttRead.read(shot_model, clubs, hole, ball_at, lie)
		_assist_from = ball_at
	if level == 2:
		assistant.show_read(_assist, ball_at)
		# The dot is on this putt's meter (Quick pace sizes it to the putt).
		hud.meter.target = _putt_meter.value_for_power(float(_assist.power)) if not _assist.is_empty() else -1.0
		# The mouse swing's backswing mark: its putt is on the bare meter.
		hud.mouse_swing.target = clampf(float(_assist.power), 0.0, 1.0) if not _assist.is_empty() else -1.0
	else:
		assistant.show_band(_assist)
		hud.meter.target = -1.0
		hud.mouse_swing.target = -1.0


## The putting panel: the practice drill and tally, the speed of the
## greens and the slope at the ball, and the read view.
const PUTTING_PANEL_TOP := 136.0
const PUTTING_PANEL_TOP_TV := 372.0  ## below the wind dial and the shot card, which lingers into the next aim


func _update_putting_panel() -> void:
	if putting_panel == null or hole == null:
		return
	# Broadcast's shot card slides in where the panel sits once the putt is
	# struck, so the panel steps aside for it.
	var tv := graphics.broadcast()
	if not (state == State.AIM or state == State.SWING or (state == State.SHOT_RESULT and not tv)):
		putting_panel.visible = false
		return
	# Under the wind dial, which Broadcast moves down below its LIVE bug, and
	# its shot card.
	if hud.windows == null:
		putting_panel.offset_top = PUTTING_PANEL_TOP_TV if tv else PUTTING_PANEL_TOP
	else:
		putting_panel.offset_top = 20.0 + ShotWindows.wanted_size().y
	var lines: Array[String] = []
	if practice != null:
		lines.append(practice.status_text())
	var can_read := _putting_on_green()
	if can_read:
		var to_hole := Vector2(hole.pin.x - ball_at.x, hole.pin.z - ball_at.z)
		lines.append("Greens: %s\nSlope at the ball: %s" % [
			# The round's greens (its setup can override the settings).
			GreenRead.speed_text(record.green_firmness if record != null else graphics.green_firmness,
					record.green_speed if record != null else graphics.green_speed, _links_greens()),
			GreenRead.lie_text(hole.terrain, ball_at, to_hole)])
		var read := GreenRead.line(hole.terrain, ball_at, hole.pin)
		lines.append("Putt: " + GreenRead.putt_text(read, _grid_allowed()))
		if read_view != GreenRead.View.PLAY:
			lines.append("View: %s" % GreenRead.VIEW_NAMES[read_view])
	putting_panel.show_panel("\n".join(lines), practice != null and state == State.AIM, can_read)
	_lift_putting_panel()


## The panel grows a row in the read views; it steps up rather than run
## over the putt meter below it (it did, hiding the meter's labels).
## With the mouse swing's meter up, "View target" sits in the three-click
## meter's place and the panel keeps clear of it the same way.
func _lift_putting_panel() -> void:
	var m := hud.meter
	var meter_top := INF
	if m != null and m.visible and m.modern:
		meter_top = m.position.y
	if hud.mouse_meter and hud.target_button.visible:
		meter_top = minf(meter_top, hud.target_button.position.y)
	if meter_top == INF:
		return
	var top := putting_panel.offset_top
	var tall := putting_panel.get_combined_minimum_size().y
	if meter_top > top and top + tall > meter_top - 10.0:
		putting_panel.offset_top = maxf(PUTTING_PANEL_TOP, meter_top - 10.0 - tall)


## V: the next way of looking at the putt (GreenRead.View).
func _next_read_view() -> void:
	if not _putting_on_green():
		return
	var views := GreenRead.views_for(graphics.skill)
	var i := views.find(read_view)
	read_view = views[(i + 1) % views.size()]
	_orbit_view = -1
	_orbit_drag = -2
	_orbit_fingers.clear()
	_aim_camera(false)
	_update_putting_panel()
	if _can_orbit():
		hud.show_message("Drag to look round the green, wheel or pinch to zoom", 2.5)


## The Green Analyzer's free camera: in a read view, at the skill levels
## that have the analyzer, while the player is setting up the putt.
func _can_orbit() -> bool:
	return read_view != GreenRead.View.PLAY and state == State.AIM and hole != null \
		and GreenRead.analyzer_allowed(graphics.skill) and _human_turn() and not camera.flying()


## Starts the free camera from wherever the read view stands.
func _orbit_begin() -> void:
	if _orbit_view == read_view:
		return
	var pose := GreenRead.view_pose(read_view, hole.terrain, ball_at, hole.pin)
	_orbit_pivot = pose[1]
	_orbit = GreenRead.orbit_from(pose[0], pose[1])
	_orbit_view = read_view


func _orbit_by(drag: Vector2, zoom := 1.0) -> void:
	_orbit_begin()
	_orbit = GreenRead.orbit_moved(_orbit, drag, zoom)
	_aim_camera(false)


## Mouse drags and the wheel, and finger drags and pinches, move the Green
## Analyzer's camera; true if `event` was one. Taps on buttons still go to
## the buttons, and the swing button still swings.
func _orbit_input(event: InputEvent) -> bool:
	if not _can_orbit():
		_orbit_drag = -2
		_orbit_fingers.clear()
		return false
	if event is InputEventMouse and _made_from_touch(event as InputEventMouse):
		return false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					_orbit_by(Vector2.ZERO, 0.88)
				return true
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					_orbit_by(Vector2.ZERO, 1.0 / 0.88)
				return true
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE:
				_orbit_drag = -1 if mb.pressed else -2
				return true
		return false
	if event is InputEventMouseMotion and _orbit_drag == -1:
		var rel := (event as InputEventMouseMotion).screen_relative
		_orbit_by(Vector2(-rel.x, rel.y) * ORBIT_DEG_PER_PX)
		return true
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _over_button(t.position) or hud.swing_button.covers(t.position):
				return false
			_orbit_fingers[t.index] = t.position
		elif _orbit_fingers.has(t.index):
			_orbit_fingers.erase(t.index)
		else:
			return false
		_orbit_pinch = _finger_spread()
		return true
	if event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if not _orbit_fingers.has(d.index):
			return false
		_orbit_fingers[d.index] = d.position
		if _orbit_fingers.size() >= 2:
			var spread := _finger_spread()
			if _orbit_pinch > 1.0 and spread > 1.0:
				_orbit_by(Vector2.ZERO, _orbit_pinch / spread)
			_orbit_pinch = spread
		else:
			_orbit_by(Vector2(-d.screen_relative.x, d.screen_relative.y) * ORBIT_DEG_PER_PX)
		return true
	return false


## How far apart the first two fingers on the Green Analyzer are (pixels).
func _finger_spread() -> float:
	var at: Array = _orbit_fingers.values()
	return (at[0] as Vector2).distance_to(at[1]) if at.size() >= 2 else 0.0


## The putting keys; true if `code` was one.
func _putting_key(code: int) -> bool:
	if state != State.AIM:
		return false
	var id := &""
	match code:
		KEY_V:
			id = &"read"
		KEY_N:
			id = &"new_spot"
		KEY_BRACKETLEFT:
			id = &"closer"
		KEY_BRACKETRIGHT:
			id = &"further"
		KEY_L:
			id = &"slope"
		KEY_P:
			id = &"drill"
		KEY_T:
			id = &"next_cup"
		KEY_H:
			id = &"next_green"
	if id == &"" or (practice == null and id != &"read"):
		return false
	_on_putting_action(id)
	return true


func _on_putting_action(id: StringName) -> void:
	if state != State.AIM or hud.hand_over.visible:
		return
	if id == &"read":
		_next_read_view()
		return
	if practice == null:
		return
	match id:
		&"new_spot":
			practice.new_spot()
		&"closer":
			practice.change_distance(-1)
		&"further":
			practice.change_distance(1)
		&"slope":
			practice.next_slope()
		&"drill":
			practice.next_drill()
			hud.show_message("%s: %s" % [PuttingPractice.DRILL_NAMES[practice.drill], PuttingPractice.drill_help(practice.drill)], 4.0)
		&"next_cup":
			practice.next_cup()
			hole.pin = practice.cup_position()
			practice_cups.build(practice.cups, practice.cup)
		&"next_green":
			start_hole((hole_index + 1) % holes.size())
			return
		_:
			return
	_practice_drop()


## Drops the practice ball at the practice's spot, ready to putt.
func _practice_drop() -> void:
	_assist_from = Vector3.INF
	_putt_from = Vector3.INF
	ball.visible = true
	ball_at = practice.spot
	players[current].at = ball_at
	strokes = 0
	_clear_trail()
	_prepare_shot(true)


## A practice putt has finished: score it, say how it went, and drop the
## next ball once the pause is over (_after_result).
func _practice_result() -> void:
	PlayerStats.note_practice_ball()
	var holed := shot.outcome == ShotResult.Outcome.HOLED
	if holed:
		sounds.play(&"cup")
		ball.visible = false
	var msg := practice.record(shot.rest, holed)
	hud.show_message(msg, RESULT_PAUSE + 1.0)
	hud.hint.text = "Space or click: next putt    R: replay"
	state = State.SHOT_RESULT
	result_timer = RESULT_PAUSE
	_update_putting_panel()
