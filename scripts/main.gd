extends Node3D

# Rooftop XI v0.1 - rooftop world + batting vs AI bowler.
# Upgrades list: roof (#400-429), gameplay fixes 1-8, HUD (#456-461),
# effects (#470-474), staged rollout (#500).

const COL = {
	"sky_top": Color(0.36, 0.52, 0.64),
	"sky_horizon": Color(1.00, 0.74, 0.40),
	"ground_horizon": Color(0.80, 0.55, 0.34),
	"ground_bottom": Color(0.22, 0.12, 0.24),
	"sun": Color(1.0, 0.86, 0.66),
	"roof": Color(0.48, 0.47, 0.45),
	"parapet": Color(0.60, 0.53, 0.44),
	"skyline_far": Color(0.55, 0.62, 0.58),
	"skyline_near": Color(0.36, 0.50, 0.50),
	"teal": Color(0.13, 0.62, 0.60),
	"cream": Color(0.95, 0.89, 0.78),
	"rust": Color(0.80, 0.42, 0.24),
	"blue": Color(0.93, 0.92, 0.88),
	"yellow": Color(0.95, 0.80, 0.25),
	"plum": Color(0.38, 0.22, 0.45),
	"gold": Color(0.98, 0.78, 0.30),
	"red": Color(0.85, 0.25, 0.22),
	"green": Color(0.30, 0.72, 0.40),
	"skin": Color(0.78, 0.55, 0.38),
	"pants": Color(0.14, 0.17, 0.27),
	"wood": Color(0.87, 0.76, 0.55),
	"ball": Color(0.78, 0.16, 0.13),
}

const Z_STUMPS = 8.0
const Z_BOWL_STUMPS := -8.6
const CREASE_NEAR := 5.40
const CREASE_FAR := -7.80
const RUN_LEG_TIME := 1.50
const BOWL_RETURN_SPOT := Vector3(0, 0, -9.19)
const Z_CONTACT = 6.2
const Z_KEEPER = 9.4
const ROOF_HALF = 20.0
const PARAPET_H = 1.0
const GRAV = 18.0
const HIT_WINDOW = 0.40
var TOTAL_BALLS = 12
var TOTAL_WICKETS = 5

enum {TITLE, BOWL_RUNUP, BOWL_ARM, FLIGHT, HITBALL, BETWEEN, CHASE, RESULT, PAUSED, FLOWMENU, BOWLING}
var flow: Node = null
var bowl: Node = null
var ex: Node = null
var meta: Node = null
var cam_rig: Node = null
var cur_wide = false
var cur_noball = false
var free_hit = false
var house_six_out := false   # six-and-out house rule removed: a six is just a six
var daily_on := false
var season_label := ""
var season_nodes: Array = []
# #161: rooftop venues - one roof, four dressings, rotating per match
const VENUES = ["home", "school", "warehouse", "penthouse"]
const VENUE_NAMES = {"home": "HOME ROOF", "school": "SCHOOL ROOF", "warehouse": "WAREHOUSE", "penthouse": "PENTHOUSE"}
var venue_i := 0
var venue_groups := {}  # #167: a deterministic challenge per calendar day
const DAILY = [
	{"name": "MONSOON SIX-FEST", "tod": "sunset", "rain": true, "ball": 2, "sixout": false},
	{"name": "MIDNIGHT TAPE", "tod": "night", "rain": false, "ball": 2, "sixout": true},
	{"name": "DRY TURNER", "tod": "day", "rain": false, "ball": 0, "sixout": true, "turn": 1.5},
	{"name": "WINDY LEATHER", "tod": "dusk", "rain": false, "ball": 0, "sixout": true, "swing": 1.8},
]

func daily_challenge() -> Dictionary:
	var d = Time.get_date_dict_from_system()
	return DAILY[(d.year + d.month * 31 + d.day) % DAILY.size()]

func apply_daily():
	var c = daily_challenge()
	set_time_of_day(c.tod)
	rain_on = c.rain
	if wet_shine:
		wet_shine.visible = rain_on
	while ball_kind != c.ball:
		cycle_ball()
	if c.has("turn"):
		ph.wx_turn = c.turn
	if c.has("swing"):
		ph.wx_swing = c.swing
	show_callout("DAILY: " + c.name, COL.gold)

func build_venues():
	# #161: school, warehouse and penthouse dressings; home is the plain roof
	var school: Array = []
	# basketball hoop on the school roof edge
	school.append(add_cyl(self, 0.06, 3.0, Vector3(-17.5, 1.5, -14.0), Color(0.7, 0.7, 0.72)))
	school.append(add_box(self, Vector3(1.4, 0.9, 0.06), Vector3(-17.5, 3.1, -14.0), Color(0.95, 0.95, 0.95)))
	school.append(add_cyl(self, 0.22, 0.04, Vector3(-17.2, 2.8, -14.0), Color(0.9, 0.4, 0.1)))
	# bench
	school.append(add_box(self, Vector3(2.4, 0.1, 0.5), Vector3(16.5, 0.5, 12.0), COL.wood))
	school.append(add_box(self, Vector3(0.15, 0.5, 0.5), Vector3(15.5, 0.25, 12.0), COL.wood))
	school.append(add_box(self, Vector3(0.15, 0.5, 0.5), Vector3(17.5, 0.25, 12.0), COL.wood))
	var warehouse: Array = []
	# AC units and a pipe run
	for i in range(3):
		warehouse.append(add_box(self, Vector3(1.6, 1.0, 1.2), Vector3(-16.0, 0.5, -6.0 + i * 2.2), Color(0.55, 0.58, 0.60)))
		warehouse.append(add_cyl(self, 0.4, 0.1, Vector3(-16.0, 1.05, -6.0 + i * 2.2), Color(0.35, 0.38, 0.40)))
	var pipe = add_cyl(self, 0.09, 18.0, Vector3(17.5, 0.15, 0.0), Color(0.5, 0.45, 0.40))
	pipe.rotation_degrees.x = 90
	warehouse.append(pipe)
	var penthouse: Array = []
	# planters and deck loungers
	for i in range(4):
		penthouse.append(add_box(self, Vector3(1.0, 0.5, 1.0), Vector3(-16.5, 0.25, 4.0 + i * 3.0), Color(0.6, 0.45, 0.35)))
		penthouse.append(add_sphere(self, 0.55, Vector3(-16.5, 0.9, 4.0 + i * 3.0), Color(0.25, 0.5, 0.25)))
	for i in range(2):
		penthouse.append(add_box(self, Vector3(0.8, 0.25, 2.0), Vector3(16.0, 0.15, -8.0 + i * 3.0), Color(0.9, 0.85, 0.7)))
	venue_groups = {"school": school, "warehouse": warehouse, "penthouse": penthouse}
	apply_venue()

func apply_venue():
	for v in venue_groups:
		for n in venue_groups[v]:
			n.visible = VENUES[venue_i] == v

func build_season():
	# #179: seasonal rooftop dressing, picked from the calendar month
	var mo = Time.get_date_dict_from_system().month
	var cols: Array = []
	match mo:
		12, 1:
			cols = [Color(1, 0.85, 0.4), Color(0.9, 0.95, 1), Color(0.4, 0.9, 0.85)]
			season_label = "WINTER LIGHTS"
		3:
			cols = [Color(1, 0.3, 0.5), Color(0.4, 0.8, 1), Color(1, 0.8, 0.2)]
			season_label = "HOLI COLOURS"
		7, 8:
			cols = [Color(0.3, 0.6, 1), Color(0.5, 0.9, 1)]
			season_label = "MONSOON PENNANTS"
		10, 11:
			cols = [Color(1, 0.6, 0.2), Color(1, 0.85, 0.4)]
			season_label = "FESTIVE LANTERNS"
	if cols.is_empty():
		return
	for i in range(28):
		var x = -20.0 + i * (40.0 / 27.0)
		var c = cols[i % cols.size()]
		for z in [-ROOF_HALF - 0.5, ROOF_HALF + 0.5]:
			season_nodes.append(add_box(self, Vector3(0.18, 0.18, 0.18), Vector3(x, PARAPET_H + 0.12, z), c, true))

# #191/#192: designed summary card with the scoreline, stats and POTM (replaces the raw screenshot)
func _card_lab(vp: SubViewport, text: String, size: int, col: Color, rect: Rect2, center := true):
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.position = rect.position
	l.size = rect.size
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vp.add_child(l)

func _share_card_build() -> SubViewport:
	var vp = SubViewport.new()
	vp.size = Vector2i(1080, 1350)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var bg = ColorRect.new()
	bg.color = Color(0.05, 0.09, 0.16)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(bg)
	var glow = ColorRect.new()
	glow.color = Color(0.98, 0.76, 0.30, 0.14)
	glow.position = Vector2(0, 820)
	glow.size = Vector2(1080, 530)
	vp.add_child(glow)
	var band = ColorRect.new()
	band.color = Color(0.10, 0.42, 0.42)
	band.size = Vector2(1080, 190)
	vp.add_child(band)
	var gold = ColorRect.new()
	gold.color = Color(0.95, 0.76, 0.30)
	gold.position = Vector2(0, 190)
	gold.size = Vector2(1080, 6)
	vp.add_child(gold)
	_card_lab(vp, "ROOFTOP XI", 84, Color(0.98, 0.87, 0.55), Rect2(0, 42, 1080, 110))
	_card_lab(vp, result_title.text, 88, Color(0.98, 0.80, 0.30), Rect2(0, 270, 1080, 110))
	_card_lab(vp, result_lines.text, 44, Color(0.96, 0.93, 0.85), Rect2(60, 420, 960, 130))
	var div = ColorRect.new()
	div.color = Color(0.95, 0.76, 0.30, 0.6)
	div.position = Vector2(140, 600)
	div.size = Vector2(800, 4)
	vp.add_child(div)
	_card_lab(vp, result_stats.text, 34, Color(0.55, 0.85, 0.80), Rect2(80, 650, 920, 480))
	_card_lab(vp, "rooftopxi-200-eb1ad210.surge.sh  -  " + ui.BUILD_TAG, 28, Color(0.65, 0.70, 0.75), Rect2(0, 1260, 1080, 40))
	return vp

func share_card():
	if not OS.has_feature("web"):
		return
	var vp = _share_card_build()
	await RenderingServer.frame_post_draw
	var img = vp.get_texture().get_image()
	var b64 = Marshalls.raw_to_base64(img.save_png_to_buffer())
	vp.queue_free()
	JavaScriptBridge.eval("var a=document.createElement('a');a.href='data:image/png;base64," + b64 + "';a.download='rooftop-xi-scorecard.png';document.body.appendChild(a);a.click();a.remove();")
	show_callout("SCORECARD SAVED", COL.gold)

var cb_ball := false
var ball_kind := 0  # 0 leather (red), 1 tennis, 2 tape (#171)
var sens_mult := 1.0
var block_mode := false
var leave_mode := false
var pp_balls := 6
var pp_active := false
var force_extra = ""
var level_arg = ""
var super_test = false
var contacted = false
var bowl_first_test = false
var challenge_test := false
var stale_test := false
var practice_test = false
var ui_test = ""
var state = TITLE
var review_used := false  # #9: one review per innings
var review_bars: Array = []  # #180: letterbox frame during the review
var traj := preload("res://scripts/vector_ring.gd").new(1200)
var replay_on := false
var replay_i := 0.0
var ghost_ball: MeshInstance3D = null
var prev_state = TITLE

var rng = RandomNumberGenerator.new()
var font: Font = null

var cam: Camera3D
var cam_base := Vector3(-2.15, 4.64, 16.6)
var title_t := 0.0  # #175: title camera drift accumulator
const BAT_FOV = 64.0
const BAT_LOOK = Vector3(0.4, 3.0, -4.0)
var batter: Node3D
var bat_mesh: MeshInstance3D = null
var turntable_spot: SpotLight3D = null
var on_title := false
var bat_pivot: Node3D
var bowler: Node3D
var arm_pivot: Node3D
var keeper: Node3D
var fielders: Array = []
var field_restore = null  # #247: one-ball spot restore for the keeper-directed fielder
var vent_spots: Array = []
var head_look: Node = null
var debug_on := false
var debug_label: Label = null
var debug_lines: MeshInstance3D = null
var debug_im: ImmediateMesh
var debug_due := 0.0
var qa_log := false
var live_clock := 0.0
var played_ball_age := 0.0
var settled_chase_age := 0.0
var settled_chase_best := INF
var settled_chase_recovery := false
const SETTLED_CHASE_GRACE := 1.2
const PLAYED_BALL_SAFETY_TIME := 24.0
const LIVE_TICK := 1.0 / 120.0
var stepped_out := false
var lefty := false
var batter_home := Vector3.ZERO
var ball: MeshInstance3D
var ball_seam: MeshInstance3D
var ball_shadow: MeshInstance3D
var rain_nodes: Array = []
var rain_on := false
var wet_shine: MeshInstance3D = null
var clouds: Array = []
var cloths: Array = []
var pennants: Array = []  # #234: parapet pennants flutter {n, ph}
var anim_meshes_extra: Array = []  # #234: animated meshes kept out of merge_flush
var night_warmup := 0.0  # #233: seconds since the floodlights switched on
var kid_kite: Node3D = null  # #232: kid-flown kite over the crowd roof
var pigeons: Array = []
const FxPool = preload("res://scripts/fx_pool.gd")
var trail_pool: RefCounted
var confetti_pool: RefCounted
var dust_pool: RefCounted
var prop_lod: Array[Dictionary] = []
var crowd_lod: Array[Dictionary] = []
var lod_t := 0.0
var force_mobile_fx := false
var fx_clock := 0.0
var step_out_t := -1.0
var step_out_start := 0.0
var shot_path_hint: Array = []
var ghost_cap := 24
var quality := 2
var bat_tap_index := 0
var bat_setup_player: AnimationPlayer
var non_striker_setup: Array[Tween] = []
var batter_guard: MeshInstance3D
var stance_return: Tween
var waiting_for_guard := false
const RIGHT_GUARD_X := 0.28
const STRIKER_SPIN_DEPTH := -0.18
const STRIKER_PACE_DEPTH := 0.12
const GUARD_DEPTH := 0.18
const SPIN_TYPES = ["offspin", "legspin", "googly", "doosra", "carrom"]
var deject_tw: Tween = null
var aim_ring: MeshInstance3D = null
var low_fps_t := 0.0
var quality_cap := 2  # #198: player's configured quality ceiling for adaptive scaling
var good_fps_t := 0.0  # #198: sustained-good-fps timer
var auto_q_cd := 0.0  # #198: cooldown between auto quality steps

var hud_score: Label
var hud_target: Label
var hud_callout: Label
var hud_timing: Label
var field_bark: Label
var bark_tw: Tween
var flash_rect: ColorRect
var hud_aim: Array = []
var tb_marker: ColorRect
var btn_loft: Button
var btn_run: Control  # manual running between the wickets
var title_panel: Control
var ui_root: Control = null
var ui = null  # ui-mockup: UI skin module (scripts/ui_skin.gd)
var story = null  # Story Play runtime (scripts/story/story_run.gd), Batch 2 seam
var force_calm_weather := false  # story sessions pin neutral weather; normal matches never set this
var result_panel: Control
var result_title: Label
var result_lines: Label
var chase_ticker: Label
var pause_panel: Control
var pause_score: Label
var pause_overs: Label  # #166
var result_stats: Label

var runs = 0
var partnership_runs := 0  # #164
var wickets = 0
var balls = 0
var ai_runs = 0
var ai_wickets = 0
var ai_balls = 0
var target = 0

var ball_pos := Vector3.ZERO
var ball_vel := Vector3.ZERO
var ball_live = false
var bounced = false
var resolved = false
var stump_bound = false
var ph = null
var dd := {}
var delivery_launch := {}
var inbound_clock := 0.0
var ball_rolling := false
var pickup := {}
var rope_used := false
var catch_plan := {}
var catch_caller: Node3D
var catch_call_t := 0.0
var field_reset_tweens: Array[Tween] = []
var batting_field_base: Array = []
# Match the painted ring in floor_tex and clear its outer edge by two feet.
const FIELD_RING_CENTER_Z := 0.2
const FIELD_RING_RADIUS := 6.5
const FIELD_RING_HALF_PAINT := 0.15
const FIELD_MIN_RADIUS := FIELD_RING_RADIUS + FIELD_RING_HALF_PAINT + 0.6096 + 0.33
const FIELD_MIN_STRIP_X := 2.48
const FIELD_BATTER_CLEARANCE_FEET := 8.0
const FIELD_BATTER_CLEARANCE := FIELD_BATTER_CLEARANCE_FEET * 0.3048 + 0.33
const BATTING_POWERPLAY_SPOTS := [Vector3(3.3,0,8.7), Vector3(9.25,0,1.5), Vector3(-8.5,0,-3.0), Vector3(5.75,0,-13.0)]
var shot_zone_sample := Vector3.ZERO
var body_blocks := {}
var rebound_grace := 0.0
var keeper_standing_up := false
var over_spin := false
var keeper_over := -1
var over_deliveries: Array = []
var consult_next := false
var consult_time := 0.0
var bounce_count := 0
var last_bounce_age := 0.0
var trial_pending := false
var trial_live := false
var last_trial := false
var runner_origin_s := 7.0
var runner_origin_n := -8.0
var live_run_count := 0
var last_return := {}
var keeper_exchange := {}
var chase_trace: Array = []
var chase_clock := 0.0
var chase_orders := []
var seam_spin := Vector3.ZERO
var swing_missed = false
var edge_flag = false
var edge_kind := ""
var pad_checked := false
var running_extra := ""
var keeper_rolled = false
var max_flight_h = 0.0
var trail_on = false
var trail_t = 0.0

var swing_age = 99.0
var aim_idx = 2
const AIM_ANGLES = [-0.95, -0.45, 0.0, 0.45, 0.95]
var loft = false

var anim_t = 0.0
var runup_t = 0.0
var bstyle: Dictionary = {"run": "run", "bowl": "bowl_fast", "dur": 1.15, "z0": -13.5, "rs": 1.0}
var pending_dd: Dictionary = {}
var arm_t = 0.0
var between_t = 0.0
var warm_t = 0.0  # #204: pending fielder warm-up after the over-change skyline cut
var chase_t = 0.0
var freeze_t = 0.0
var shake_t = 0.0
var elapsed = 0.0

var auto_play = false
var twop_test = false
var fast = false
var quit_at_result = false
var shot_dir = ""
var banner_test = false
var pose_test = ""
var face_test = false
var face_done = false
var swap_test = false
var swap_done = false
var shot_times := []
var shot_i = 0
var result_printed = false
var pause_at = -1.0
var pause_done = false
var custom_shot_times := []
var seed_arg = -1
# Batting gestures. The lanes claim touches by index from start to lift.
const SWIPE_MIN = 22.0
const SWIPE_LOFT = 110.0
const NO_BAT_POINTER := -1000
const BAT_MOUSE_POINTER := -1001
const BAT_SWIPE_START := 16.0
var move_pointer := NO_BAT_POINTER
var shot_pointer := NO_BAT_POINTER
var move_start := Vector2.ZERO
var move_origin := Vector2.ZERO
var move_goal := Vector2.ZERO
var move_guard := Vector2.ZERO
var move_requested := false
var shot_start := Vector2.ZERO
var shot_last := Vector2.ZERO
var shot_last_at := 0
var shot_speed := 0.0
var shot_triggered := false
var shot_accepted := false
var last_bat_touch_at := -1000000
var swipe_ang = 0.0
var use_swipe_ang = false
var swipe_line: Line2D
var bowl_mark: MeshInstance3D
var pitch_spots: Array = []
var weather_name := ""

# #258: in WIND matches a slow gust envelope swells every sway together
# (palms, laundry, pennants, bushes), so the weather is visible, not just physics
func gust_mult() -> float:
	if weather_name != "WIND":
		return 1.0
	if cam_rig != null and cam_rig.reduce_motion:
		return 1.0
	return 1.0 + 2.2 * pow(maxf(0.0, sin(anim_t * 0.42)), 3.0)
var walls_on := true
var wall_hit := false
var wall_bonus := 0
var ball_scuff := 0.0
var replace_lost_ball := false
var prop_pockets: Array[AABB] = []
var trapped_age := 0.0
var trapped_label := ""
var bat_trail_t := 0.0
var charge := 0.0
var charge_start := -1
var swipe_test = ""
var bowler_test = ""   # --bowler-test=clip[,yaw]: park the bowler near the camera playing a clip
var bowler_test_done = false
var aim_test = ""   # --aim-test=ANGLE_RAD[,loft]: force a swipe angle at contact (360 check)
var swipe_test_done = false
var nonstriker: Node3D
var run_t = 0.0
var decided_runs := -1
var runs_started := false
var run_elapsed := 0.0
var run_twins := []
var held_hb = null
var run_shot_dir = ""
var run_face_s = 180.0
var run_face_n = 0.0
var force_aim = -1
var shot_contact_dir = ""
var force_loft = -1
# gameplay-screens: shot types, fielder AI
const SHOT_NAMES = ["PULL", "ON DRIVE", "STRAIGHT DRIVE", "COVER DRIVE", "CUT"]
const LOFT_NAMES = ["HOOK", "LOFTED ON", "LOFTED DRIVE", "LOFTED COVER", "UPPER CUT"]
const SWING_Y = [15.0, 65.0, 105.0, 140.0, 175.0]
const SWING_Z = [55.0, -5.0, -10.0, 5.0, 60.0]
var sw_y_end = 105.0
var sw_z_end = -10.0
var sw_x_end = 0.0
var sw_yaw = 0.0
var shot_name = ""
var locked_shot := {}
var wet_prep := 0.0
var called_shot_player: AudioStreamPlayer
var timing_tw: Tween
var pending_run_count := 0
var fielder_home := []
var catch_rolls := {}
const FIELDER_SPEED = 5.5
var bot_mode = ""
var planned_err = 0.0
var will_swing = true

# gameplay-screens: match stats for the result screen
var st_perfect = 0
var st_sixes = 0
var st_fours = 0
var st_best_dist = 0.0

# gameplay-screens: procedural sound effects (self-made WAVs, no licensing issues)
const SFX = {
	"bat": preload("res://sounds/bat.ogg"),
	"edge_tick": preload("res://sounds/edge_tick.ogg"),
	"pad_thump": preload("res://sounds/pad_thump.ogg"),
	"whoosh": preload("res://sounds/whoosh.ogg"),
	"bounce": preload("res://sounds/bounce.ogg"),
	"stumps": preload("res://sounds/stumps.ogg"),
	"cheer": preload("res://sounds/cheer.ogg"),
	"ooh": preload("res://sounds/ooh.ogg"),
	"tap": preload("res://sounds/tap.ogg"),
	"roar": preload("res://sounds/roar.ogg"),
	"groan": preload("res://sounds/groan.ogg"),
	"clap": preload("res://sounds/clap.ogg"),
	"whistle": preload("res://sounds/whistle.ogg"),
	"bat_crack": preload("res://sounds/bat_crack.ogg"),
	"bat_thwack": preload("res://sounds/bat_thwack.ogg"),
	"bat_thud": preload("res://sounds/bat_thud.ogg"),
	"ambient": preload("res://sounds/ambient.ogg"),
}
var sfx_pool := []
var shot_call_cache := {}
const MINE_CALL := preload("res://sounds/shot_calls/keeper_mine.ogg")
const VOICE_PRIORITIES := {"whoosh":1,"tap":1,"bounce":1,"clap":1,"ambient":1,"ooh":2,"groan":2,"pad_thump":2,"edge_tick":2,"cheer":2,"roar":2,"bat":3,"bat_thwack":3,"bat_thud":3,"bat_crack":3,"stumps":5,"whistle":5}

func play_effect_voice(stream: AudioStream, priority: int, vol_db: float, pitch: float):
	if stream == null or sfx_pool.is_empty() or (meta and meta.sfx_vol <= 0.001): return
	var chosen: AudioStreamPlayer
	var lowest := 99
	var cap := mini(sfx_pool.size(),[4,6,8][quality])
	for i in range(cap):
		var voice: AudioStreamPlayer = sfx_pool[i]
		if not voice.playing:
			chosen = voice
			break
		var current: int = voice.get_meta("priority",0)
		if current < lowest and current < priority:
			lowest = current
			chosen = voice
	if chosen == null: return
	chosen.set_meta("priority",priority)
	chosen.stream = stream
	chosen.volume_db = vol_db + (meta.sfx_db() if meta else 0.0)
	chosen.pitch_scale = pitch
	chosen.play()


func mix_gain(key: String) -> float:
	if key == "whoosh": return -3.0 if not rain_on else -1.0
	if key in ["bat","bat_crack","bat_thwack","bat_thud","edge_tick","pad_thump"]: return 1.4 if rain_on else .5
	if key in ["roar","cheer","ooh","groan","clap"]:
		if flow and flow.mode == "practice": return -6.0
		return -3.0 if state == RESULT else -2.0
	return 0.0

func sfx(key: String, vol_db := 0.0, pitch := 1.0):
	play_effect_voice(SFX.get(key),VOICE_PRIORITIES.get(key,2),vol_db+mix_gain(key),pitch)

func announce_shot(clip: String):
	if fast or not called_shot_player or meta.sfx_vol <= 0.001:
		return
	if not shot_call_cache.has(clip):
		shot_call_cache[clip] = load("res://sounds/shot_calls/" + clip.trim_prefix("bat_") + ".ogg")
	var speech: AudioStream = shot_call_cache[clip]
	if speech:
		called_shot_player.stream = speech
		called_shot_player.volume_db = -9.0 + meta.sfx_db()
		called_shot_player.play()

func _ready():
	rng.seed = 20261204
	var args = OS.get_cmdline_user_args()
	qa_log = OS.is_debug_build() or "--trace" in args or "--auto" in args
	for a in args:
		if a == "--auto": auto_play = true
		elif a == "--fast": fast = true
		elif a == "--wicket-test": wicket_test = true
		elif a == "--replay-test": replay_test = true
		elif a.begins_with("--replay-shots="): replay_shot_dir = a.get_slice("=", 1)
		elif a == "--bowl-first": bowl_first_test = true
		elif a == "--challenge-test": challenge_test = true
		elif a == "--stale-test": stale_test = true
		elif a == "--practice": practice_test = true
		elif a == "--2p": twop_test = true
		elif a == "--super-test": super_test = true
		elif a.begins_with("--level="): level_arg = a.get_slice("=", 1)
		elif a.begins_with("--force-extra="): force_extra = a.get_slice("=", 1)
		elif a.begins_with("--ui="): ui_test = a.get_slice("=", 1)
		elif a == "--quit-at-result": quit_at_result = true
		elif a == "--banner": banner_test = true
		elif a == "--perf": perf_test = true
		elif a == "--bowled-test": bowled_test = true
		elif a == "--catch-test": catch_test = true
		elif a == "--keeper-test":
			catch_test = true
			keeper_test = true
		elif a.begins_with("--tod="): tod_name = a.get_slice("=", 1)
		elif a.begins_with("--bat-team="): bat_team = a.get_slice("=", 1)
		elif a.begins_with("--field-team="): field_team = a.get_slice("=", 1)
		elif a == "--swap-test": swap_test = true
		elif a.begins_with("--pose="): pose_test = a.get_slice("=", 1)
		elif a == "--face-test": face_test = true
		elif a.begins_with("--shots="): shot_dir = a.get_slice("=", 1)
		elif a.begins_with("--shot-times="):
			for t in a.get_slice("=", 1).split(","):
				custom_shot_times.append(t.to_float())
		elif a.begins_with("--pause-at="): pause_at = a.get_slice("=", 1).to_float()
		elif a.begins_with("--seed="): seed_arg = a.get_slice("=", 1).to_int()
		elif a.begins_with("--bot="): bot_mode = a.get_slice("=", 1)
		elif a.begins_with("--shot-contact="): shot_contact_dir = a.get_slice("=", 1)
		elif a.begins_with("--run-shots="): run_shot_dir = a.get_slice("=", 1)
		elif a.begins_with("--swipe-test="): swipe_test = a.get_slice("=", 1)
		elif a.begins_with("--bowler-test="): bowler_test = a.get_slice("=", 1)
		elif a.begins_with("--aim-test="): aim_test = a.get_slice("=", 1)
		elif a.begins_with("--aim="): force_aim = a.get_slice("=", 1).to_int()
		elif a.begins_with("--loft="): force_loft = a.get_slice("=", 1).to_int()
	if OS.has_feature("web"):
		if str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('bowledtest') || ''")) == "1": bowled_test = true
		if str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('catchtest') || ''")) == "1": catch_test = true
	if ResourceLoader.exists("res://fonts/Bungee-Regular.ttf"):
		font = load("res://fonts/Bungee-Regular.ttf")
	build_world()
	# keep the world-building seed fixed for stable visuals, then re-seed for gameplay
	_build_grass_patch()
	_build_satellite_dish()
	_crane()
	_silhouettes()
	_build_practice_targets()
	_build_crowd()
	_apply_nyc_look()  # the second spectator group is created after the venue
	_spawn_vent_smoke()
	rng.seed = seed_arg if seed_arg >= 0 else randi()
	if seed_arg >= 0: seed(seed_arg)
	build_hud()
	flow = load("res://scripts/flow.gd").new()
	add_child(flow)
	flow.setup(self)
	bowl = load("res://scripts/bowling.gd").new()
	add_child(bowl)
	bowl.setup(self)
	ex = load("res://scripts/extras.gd").new()
	add_child(ex)
	ex.setup(self)
	ex.vary_fielders()
	ui = load("res://scripts/ui_skin.gd").new()
	ui.setup(self, ui_root)
	_build_rotate_overlay()
	ex.build_extra_fielders()
	ph = load("res://scripts/physics.gd").new()
	ph.setup(self)
	meta = load("res://scripts/meta.gd").new()
	add_child(meta)
	meta.setup(self)
	ui.sync_ambient_button()
	ui.refresh_rules()
	# Story Play (Batch 2): runtime bootstrap + launch seam. ui_skin emits
	# story_launch(scenario_id); the runtime returns via ui.open_story_map.
	story = load("res://scripts/story/story_run.gd").new()
	story.setup(self)
	add_child(story)
	story.hook(ui)
	var story_test := ""
	if OS.has_feature("web"):
		story_test = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('storytest') || ''"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--story="):
			story_test = a.get_slice("=", 1)
	if story_test != "":
		story.start(story_test)
	cam_rig = load("res://scripts/camera_rig.gd").new()
	add_child(cam_rig)
	cam_rig.setup(self)
	get_viewport().size_changed.connect(_cancel_bat_pointers)
	rp = load("res://scripts/replay.gd").new()
	rp.setup(self)
	ex.add_difficulty_button(flow.panel_setup)
	if level_arg != "":
		ex.set_difficulty(level_arg)
	for i in range(8):
		var ap = AudioStreamPlayer.new()
		add_child(ap)
		sfx_pool.append(ap)
	called_shot_player = AudioStreamPlayer.new()
	add_child(called_shot_player)
	if shot_dir != "":
		shot_times = [1.2, 2.3, 5.2, 7.2, 9.2, 11.2]
		if custom_shot_times.size() > 0:
			shot_times = custom_shot_times
	if ui_test == "settings":
		flow.open_setup()
		meta.toggle_panel()
		meta.show_toast("ACHIEVEMENT: FIRST SIX")
	if ui_test == "setup": flow.open_setup()
	elif ui_test == "toss": flow.open_toss()
	elif ui_test == "info":
		flow.force_defaults(false)
		flow.launch_match()
	elif ui_test == "practice": start_match_practice_ui()
	if auto_play:
		start_match()

func mat(c: Color, emission := false, unshaded := false, alpha := 1.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	var cc = c
	cc.a = alpha
	m.albedo_color = cc
	m.roughness = 0.92
	if emission:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.6
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

var merge_on := false
var merge_pending: Array = []

func merge_flush():
	merge_on = false
	var groups := {}
	for mi in merge_pending:
		if cloths.has(mi) or night_nodes.has(mi) or neon_nodes.has(mi) or chalk_nodes.has(mi) or drip_meshes.has(mi) or bush_meshes.has(mi) or anim_meshes_extra.has(mi):
			add_child(mi)
			continue
		var mt: StandardMaterial3D = mi.material_override
		var key = str(mt.albedo_color) + ("e" if mt.emission_enabled else "") + ("u" if mt.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED else "")
		if not groups.has(key):
			groups[key] = {"mat": mt, "v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
		var g = groups[key]
		var arrs = mi.mesh.get_mesh_arrays()
		var av: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		var an: PackedVector3Array = arrs[Mesh.ARRAY_NORMAL]
		var ai: PackedInt32Array = arrs[Mesh.ARRAY_INDEX]
		var xf: Transform3D = mi.transform
		var nb = xf.basis.inverse().transposed()
		var base = g["v"].size()
		for i in range(av.size()):
			g["v"].append(xf * av[i])
			g["n"].append((nb * an[i]).normalized())
		for i in range(ai.size()):
			g["i"].append(ai[i] + base)
		mi.free()
	merge_pending.clear()
	for k in groups.keys():
		var g = groups[k]
		var arr = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g["v"]
		arr[Mesh.ARRAY_NORMAL] = g["n"]
		arr[Mesh.ARRAY_INDEX] = g["i"]
		var am = ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var out = MeshInstance3D.new()
		out.mesh = am
		out.material_override = g["mat"]
		add_child(out)

func add_box(parent, size: Vector3, pos: Vector3, c: Color, emission := false) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(c, emission)
	mi.position = pos
	if merge_on and parent == self:
		merge_pending.append(mi)
		return mi
	parent.add_child(mi)
	return mi

func add_cyl(parent, r: float, h: float, pos: Vector3, c: Color, emission := false) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat(c, emission)
	mi.position = pos
	if merge_on and parent == self:
		merge_pending.append(mi)
		return mi
	parent.add_child(mi)
	return mi

func add_sphere(parent, r: float, pos: Vector3, c: Color, emission := false) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = mat(c, emission)
	mi.position = pos
	if merge_on and parent == self:
		merge_pending.append(mi)
		return mi
	parent.add_child(mi)
	return mi

const NYC = preload("res://scripts/nyc_environment.gd")
const ROOFTOP_LIGHTING = preload("res://scripts/rooftop_lighting.gd")
var rooftop_lighting: Node3D
var nyc: Node3D
var nyc_old_roof: Array[Node3D] = []
var nyc_old_palms: Array[Node3D] = []
var nyc_hut: Node3D
var nyc_roof_plane: MeshInstance3D
var nyc_first_innings := true
var nyc_legacy_track: Node3D
var nyc_legacy_garden: Node3D
var nyc_old_decor: Array[Node3D] = []
var nyc_neighbors: Array[Dictionary] = []

func _apply_nyc_look():
	if not nyc or not nyc.urban_roof: return
	var brooklyn := skyline_i == 0
	nyc.urban_roof.visible = brooklyn
	if rooftop_lighting: rooftop_lighting.set_venue(brooklyn)
	for n in nyc_old_palms: n.visible = not brooklyn
	for n in nyc_old_roof: n.visible = not brooklyn
	if nyc_hut: nyc_hut.visible = not brooklyn
	if nyc_legacy_track: nyc_legacy_track.visible = not brooklyn
	if nyc_legacy_garden: nyc_legacy_garden.visible = not brooklyn
	if peepal: peepal.visible = not brooklyn
	if crowd_3d: crowd_3d.position = Vector3(-16.4,1.,-5.) if brooklyn else Vector3(-14.5,8.34,-9.5)
	for n in nyc_old_decor: n.visible = not brooklyn
	for n in shaft_nodes: n.visible = not brooklyn and tod_name in ["golden", "sunset", "dusk"]
	for n in cshadow_nodes: n.visible = not brooklyn and tod_name in ["day","golden","sunset"]
	for neighbor in nyc_neighbors:
		var pos: Vector3 = neighbor.new if brooklyn else neighbor.old
		neighbor.rig.position = pos
		if neighbor.proxy: neighbor.proxy.position = pos
	if env_ref and TODS.has(tod_name):
		env_ref.fog_density = minf(.0017 if tod_name == "dusk" else .003,TODS[tod_name]["fog_d"]) if brooklyn else TODS[tod_name]["fog_d"]
		env_ref.fog_light_color = Color(.63,.56,.66) if brooklyn else TODS[tod_name]["fog"]
	if nyc_roof_plane: nyc_roof_plane.position.y = -.06 if brooklyn else 0.
	for n in chalk_nodes: n.visible = brooklyn or tod_name == "dusk"
	var sunset := brooklyn and tod_name in ["golden","sunset"]
	if skyfx and skyfx.mat:
		skyfx.mat.set_shader_parameter("nyc_plate_on",sunset)
		if sunset and not skyfx.mat.get_shader_parameter("nyc_plate"):
			skyfx.mat.set_shader_parameter("nyc_plate",nyc.sky())

func build_world():
	var we = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var sm = ProceduralSkyMaterial.new()
	sm.sky_top_color = COL.sky_top
	sm.sky_horizon_color = COL.sky_horizon
	sm.sky_curve = 0.06
	sm.ground_bottom_color = COL.ground_bottom
	sm.ground_horizon_color = COL.ground_horizon
	sm.sun_angle_max = 32.0
	sm.sun_curve = 0.04
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.86, 0.74, 0.62)
	e.ambient_light_energy = 0.46
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.0
	e.tonemap_white = 1.05
	e.adjustment_enabled = true
	e.adjustment_brightness = 1.0
	e.adjustment_contrast = 1.08
	e.adjustment_saturation = 1.16
	e.fog_enabled = true
	e.fog_light_color = COL.sky_horizon
	e.fog_density = 0.0075
	we.environment = e
	add_child(we)
	env_ref = e
	sky_mat = sm
	var sun = DirectionalLight3D.new()
	sun.light_color = COL.sun
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	sun.shadow_blur = 2.2  # UI pass: softer, painterly shadows like the mockups
	sun.shadow_opacity = 0.7  # UI pass D143: lower contrast shadows
	sun.rotation_degrees = Vector3(-28, 178, 0)
	add_child(sun)
	sun_light = sun
	var sunball = add_sphere(self, 6.0, Vector3(12, 24, -80), Color(1.0, 0.82, 0.50), true)
	var sm2 = mat(Color(1.0, 0.84, 0.52), true, true)
	sm2.disable_fog = true
	sunball.material_override = sm2
	sunball_node = sunball
	sunball_mat = sm2
	skyfx = load("res://scripts/skyfx.gd").new()
	add_child(skyfx)
	skyfx.setup(e, cam_base)
	sunball.visible = false
	nyc = NYC.new()
	nyc.name = "NYCEnvironment"
	add_child(nyc)
	var sky_c0 = get_child_count()
	build_skyline()
	_no_shadow_tree(sky_c0)  # skyline never casts sun shadows: low sun made wedge/stripe artifacts on facades (Z phone report)
	build_season()  # #179
	build_venues()  # #161
	var palms_at := get_child_count()
	merge_on = true
	build_palms()
	merge_flush()
	for i in range(palms_at,get_child_count()):
		var old := get_child(i) as Node3D
		if old: nyc_old_palms.append(old)
	build_roof()
	nyc.build_roof(self,ROOF_HALF,PARAPET_H)
	merge_on = true
	build_props()
	merge_flush()
	cam = Camera3D.new()
	cam.position = cam_base
	cam.fov = BAT_FOV
	cam.near = 0.3  # default 0.05 made the depth buffer coarse at skyline distances on mobile (z-fighting patches)
	cam.far = 600.0  # default 4000 wastes depth precision; the city ends around 120m
	add_child(cam)
	cam.look_at(BAT_LOOK, Vector3.UP)
	build_stumps(Vector3(0, 0, Z_STUMPS))
	build_stumps(Vector3(0, 0, Z_BOWL_STUMPS))
	# Chalk short of the stumps. Reveal it only when the striker takes guard.
	batter_guard = add_box(self, Vector3(0.065, 0.004, 0.27), Vector3(0.28, 0.015, 7.19), Color(0.88, 0.78, 0.56))
	batter_guard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batter_guard.hide()
	batter = build_kid(COL.teal, true)
	batter_home = Vector3(0.55, 0.0, 7.0)
	batter.position = Vector3(0.55, 0, 7.0)
	batter.rotation_degrees.y = 180
	add_child(batter)
	bat_pivot = Node3D.new()
	bat_pivot.position = Vector3(0.30, 0.95, -0.15)
	batter.add_child(bat_pivot)
	var bat = add_box(bat_pivot, Vector3(0.10, 1.0, 0.30), Vector3(0.15, -0.45, -0.10), COL.wood)
	bat_mesh = bat
	turntable_spot = SpotLight3D.new()  # #99
	turntable_spot.position = batter_home + Vector3(1.8, 4.2, 3.0)
	turntable_spot.light_energy = 4.0
	turntable_spot.spot_angle = 28.0
	turntable_spot.light_color = Color(1.0, 0.9, 0.7)
	turntable_spot.visible = false
	add_child(turntable_spot)
	turntable_spot.look_at(batter_home + Vector3(0, 1.0, 0))
	bat.rotation_degrees.x = 20
	bat_pivot.rotation_degrees = Vector3(0, -55, 30)
	nonstriker = build_kid(COL.teal, true)
	nonstriker.position = Vector3(-1.2, 0, -8.0)
	add_child(nonstriker)
	# #227: the umpire stands behind the bowler's-end stumps in white
	umpire = build_kid(Color(0.94, 0.92, 0.86), true)
	umpire.position = Vector3(1.6, 0, -11.0)
	umpire.scale = Vector3.ONE * 1.06
	add_child(umpire)
	var um_kit: Dictionary = KITS["sun"].duplicate()
	um_kit["shirt"] = Color(0.94, 0.92, 0.86)
	um_kit["cap"] = Color(0.94, 0.92, 0.86)
	um_kit["pants"] = Color(0.96, 0.96, 0.96)
	um_kit["stripe"] = Color(0.25, 0.25, 0.28)
	um_kit["badge"] = Color(0.25, 0.25, 0.28)
	_apply_kit(umpire, um_kit)
	Chars.set_role(umpire, "umpire")
	Chars.play(umpire, "idle")
	# #246: the square-leg umpire watches from square of the striker's crease - hands on knees while the ball is live, upright between balls
	sq_umpire = build_kid(Color(0.94, 0.92, 0.86), true)
	sq_umpire.position = Vector3(-8.0, 0, 8.0)
	sq_umpire.scale = Vector3.ONE * 1.06
	add_child(sq_umpire)
	_face_square_umpire(batter_home)
	_apply_kit(sq_umpire, um_kit)
	Chars.set_role(sq_umpire, "umpire")
	Chars.play(sq_umpire, "idle")
	bowler = build_kid(COL.rust, false)
	bowler.position = Vector3(0, 0, -13.5)
	add_child(bowler)
	arm_pivot = Node3D.new()
	arm_pivot.position = Vector3(0.34, 1.18, 0)
	bowler.add_child(arm_pivot)
	add_box(arm_pivot, Vector3(0.12, 0.55, 0.12), Vector3(0, -0.25, 0), COL.skin)
	if batter.has_meta("chars"):
		arm_pivot.visible = false
		bat_pivot.visible = false
		Chars.set_role(batter, "bat")
	keeper = build_kid(COL.blue, true)
	keeper.position = Vector3(0.15, 0, Z_KEEPER - 1.4)
	keeper.rotation_degrees.y = 180
	add_child(keeper)
	keeper_home = keeper.position
	# 6-a-side: bowler + keeper + 4 fielders
	var fpos = [Vector3(-8, 0, -4), Vector3(8, 0, -5), Vector3(-3, 0, -14), Vector3(6, 0, -13)]
	for p in fpos:
		var f = build_kid(COL.rust if fielders.size() % 2 == 0 else COL.blue, fielders.size() % 2 == 1)
		f.position = legal_field_spot(p)
		f.set_meta("home", f.position)
		add_child(f)
		f.look_at(Vector3(0, 0, 6), Vector3.UP)
		f.rotate_y(PI)
		fielders.append(f)
	if keeper.has_meta("chars"):
		Chars.set_role(keeper, "keeper")
	for f in fielders:
		fielder_home.append(f.position)
	# #92: heads track the ball (target bound after the ball is built)
	head_look = load("res://scripts/head_look.gd").new()
	head_look.game = self
	add_child(head_look)
	for f in fielders:
		head_look.add_watcher(f)
	ball = add_sphere(self, 0.16, Vector3(0, 1.5, -8), COL.ball)
	ghost_ball = add_sphere(self, 0.20, Vector3(0, -10, 0), COL.gold, true)  # #9
	ghost_ball.visible = false
	if head_look:
		head_look.target = ball
	var seam = MeshInstance3D.new()
	var tm = TorusMesh.new()
	tm.inner_radius = 0.145
	tm.outer_radius = 0.168
	var smat = StandardMaterial3D.new()
	smat.albedo_color = Color(0.88, 0.86, 0.78)
	seam.mesh = tm
	seam.material_override = smat
	ball.add_child(seam)
	ball_seam = seam
	ball_shadow = add_sphere(self, 0.20, Vector3(0, 0.02, -8), Color(0, 0, 0))
	ball_shadow.scale = Vector3(1, 0.06, 1)
	ball_shadow.material_override = mat(Color(0, 0, 0), false, true, 0.3)
	ball.visible = false
	aim_ring = add_cyl(self, 0.55, 0.02, Vector3(0, 0.03, 2.6), COL.gold)
	aim_ring.material_override = mat(COL.gold, false, true, 0.5)
	aim_ring.visible = false
	build_rain()
	build_weatherfx()
	build_floodlights()
	rooftop_lighting = ROOFTOP_LIGHTING.new()
	rooftop_lighting.name = "RooftopLighting"
	add_child(rooftop_lighting)
	rooftop_lighting.setup(self, env_ref, sun_light, skyline_groups[0], nyc.urban_roof)
	build_scene_looks()

func build_rain():
	wet_shine = add_box(self, Vector3(46, 0.01, 38), Vector3(0, 0.015, -6), Color(0.62, 0.76, 0.92))
	wet_shine.material_override = mat(Color(0.62, 0.76, 0.92), false, false, 0.14)
	wet_shine.visible = false
	for i in range(42):
		var st = add_box(self, Vector3(0.035, 0.8, 0.035), Vector3(rng.randf_range(-24, 24), rng.randf_range(0, 12), rng.randf_range(-26, 12)), Color(0.62, 0.72, 0.95))
		st.rotation_degrees.z = 14.0
		st.material_override = mat(Color(0.62, 0.72, 0.95), false, true, 0.65)
		st.visible = false
		rain_nodes.append(st)

func build_weatherfx():
	# batch-81: fireflies, cloud shadows, lightning, puddles, rainbow, heat haze
	var holder = Node3D.new()
	add_child(holder)
	# The same 12 instances remain in a single surface throughout the match.
	for i in range(12):
		firefly_base.append(Vector3(-17.0+i*3.0+randf()*1.5,1.3+randf()*.9,-18.6+randf()*.8))
	firefly_batch = ambient_batch(firefly_base,Color(.8,1,.5,.85))
	firefly_batch.hide()
	# #144: soft cloud-shadow patches drifting across the skyline
	for i in range(4):
		var cs = MeshInstance3D.new()
		var q = QuadMesh.new()
		q.size = Vector2(9.0 + i * 2.5, 5.0 + i)
		cs.mesh = q
		cs.material_override = mat(Color(0.08, 0.10, 0.18), false, true, 0.13)
		cs.position = Vector3(-30.0 + i * 16.0, 8.0 + i * 1.5, -20.9)
		holder.add_child(cs)
		cshadow_nodes.append(cs)
	var css = MeshInstance3D.new()
	var qs = QuadMesh.new()
	qs.size = Vector2(11.0, 6.0)
	css.mesh = qs
	css.material_override = mat(Color(0.08, 0.10, 0.18), false, true, 0.13)
	css.position = Vector3(20.9, 9.0, -6.0)
	css.rotation_degrees.y = -90
	holder.add_child(css)
	cshadow_nodes.append(css)
	# #145: rare distant lightning flash during monsoon matches
	lightning_flash = MeshInstance3D.new()
	var lq = QuadMesh.new()
	lq.size = Vector2(50.0, 18.0)
	lightning_flash.mesh = lq
	lightning_flash.material_override = mat(Color(0.95, 0.97, 1.0), true, true, 0.5)
	lightning_flash.material_override.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	lightning_flash.position = Vector3(0, 14, -42)
	lightning_flash.visible = false
	holder.add_child(lightning_flash)
	# #146: puddles spread on the roof while it rains
	for pp in [Vector3(-6, 0.03, 2), Vector3(5, 0.03, -3), Vector3(10, 0.03, 6), Vector3(-9, 0.03, -8), Vector3(2, 0.03, 10)]:
		var pd = add_sphere(holder, 1.1, pp, Color(0.10, 0.13, 0.20), false)
		pd.scale = Vector3(1.0, 0.03, 0.7 + randf() * 0.5)
		var pm = mat(Color(0.10, 0.13, 0.20), false, false, 0.0)
		pm.metallic = 0.85
		pm.roughness = 0.08
		pd.material_override = pm
		pd.visible = false
		puddle_nodes.append(pd)
	# #147: rainbow over the skyline when the sun is out in a monsoon match
	var img = Image.create(128, 64, false, Image.FORMAT_RGBA8)
	var rcols = [Color(1, 0.2, 0.2), Color(1, 0.6, 0.1), Color(1, 0.95, 0.2), Color(0.3, 0.85, 0.3), Color(0.25, 0.55, 1.0), Color(0.6, 0.35, 0.9)]
	for py in range(64):
		for px in range(128):
			var dx = px - 64.0
			var dy = 62.0 - py
			var r = Vector2(dx, dy).length()
			var band = (r - 34.0) / 24.0
			if band >= 0.0 and band < 1.0 and dy > 0.0:
				var c = rcols[min(5, int(band * 6.0))]
				var edge = min(band, 1.0 - band) * 2.0
				img.set_pixel(px, py, Color(c.r, c.g, c.b, 0.35 * clamp(edge, 0.0, 1.0)))
	rainbow_node = MeshInstance3D.new()
	var rq = QuadMesh.new()
	rq.size = Vector2(44.0, 22.0)
	rainbow_node.mesh = rq
	var rm = StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_texture = ImageTexture.create_from_image(img)
	rainbow_node.material_override = rm
	rainbow_node.position = Vector3(6, 11, -44)
	rainbow_node.visible = false
	holder.add_child(rainbow_node)
	# #148: heat shimmer rising off the pitch on hot days
	var himg = Image.create(32, 128, false, Image.FORMAT_RGBA8)
	for hy in range(128):
		for hx in range(32):
			var w = sin(hy * 0.25 + sin(hx * 0.5) * 2.0) * 0.5 + 0.5
			var fade = 1.0 - abs(hy / 127.0 - 0.5) * 2.0
			himg.set_pixel(hx, hy, Color(1.0, 0.95, 0.85, w * fade * 0.10))
	var htex = ImageTexture.create_from_image(himg)
	# #153: rare sun glint sweep across the glass at sunset
	glint_quad = MeshInstance3D.new()
	var gq = QuadMesh.new()
	gq.size = Vector2(5.0, 0.5)
	glint_quad.mesh = gq
	var gqm = mat(Color(1.0, 0.95, 0.8), true, true, 0.0)
	gqm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glint_quad.material_override = gqm
	glint_quad.position = Vector3(-35.0, 10.5, -20.8)
	glint_quad.rotation_degrees.z = 25.0
	glint_quad.visible = false
	holder.add_child(glint_quad)
	for hz in [-2.0, 3.0]:
		var hm = MeshInstance3D.new()
		var hq = QuadMesh.new()
		hq.size = Vector2(3.4, 2.6)
		hm.mesh = hq
		var hmat = StandardMaterial3D.new()
		hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		hmat.albedo_texture = htex
		hmat.uv1_scale = Vector3(1.0, 2.0, 1.0)
		hm.material_override = hmat
		hm.position = Vector3(0, 1.3, hz)
		hm.visible = false
		holder.add_child(hm)
		haze_nodes.append(hm)

func build_floodlights():
	# #151: roof floodlight rigs for night matches; #152: subtle flare streaks on the heads
	var holder = Node3D.new()
	add_child(holder)
	var spots2 = [Vector3(-17, 0, -17), Vector3(17, 0, -17), Vector3(-17, 0, 17), Vector3(17, 0, 17)]
	for fp in spots2:
		add_cyl(self, 0.16, 7.0, fp + Vector3(0, 3.5, 0), Color(0.35, 0.36, 0.40))
		add_box(self, Vector3(1.7, 0.16, 0.16), fp + Vector3(0, 7.0, 0), Color(0.35, 0.36, 0.40))
		var glow2 = add_sphere(holder, 0.22, fp + Vector3(0, 6.9, 0), Color(1.0, 0.95, 0.80), true)
		glow2.material_override = mat(Color(1.0, 0.95, 0.80), true, true, 0.85)
		glow2.visible = false
		flood_nodes.append(glow2)
		var streak = MeshInstance3D.new()
		var sq2 = QuadMesh.new()
		sq2.size = Vector2(2.6, 0.07)
		streak.mesh = sq2
		var stm = mat(Color(1.0, 0.95, 0.80), true, true, 0.22)
		stm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		streak.material_override = stm
		streak.position = fp + Vector3(0, 6.9, 0)
		streak.visible = false
		holder.add_child(streak)
		flood_nodes.append(streak)
	for fp2 in [Vector3(-17, 0, -17), Vector3(17, 0, 17)]:
		var sl = SpotLight3D.new()
		sl.position = fp2 + Vector3(0, 6.9, 0)
		sl.light_color = Color(1.0, 0.93, 0.78)
		sl.light_energy = 6.0
		sl.spot_angle = 45.0
		sl.shadow_enabled = false
		sl.visible = false
		holder.add_child(sl)
		sl.look_at(Vector3(0, 0, 0), Vector3.UP)
		flood_nodes.append(sl)

func build_palms():
	palm_fronds.clear()
	for p in [Vector3(-16, 0, -12), Vector3(17, 0, -9), Vector3(-18, 0, 2), Vector3(19, 0, 6), Vector3(23, 0, -19)]:
		var trunk = add_cyl(self, 0.26, 6.0, p + Vector3(0, 3.0, 0), Color(0.42, 0.30, 0.20))
		trunk.rotation_degrees.z = rng.randf_range(-7, 7)
		for i in range(9):
			var a = i * TAU / 9.0
			var fr = add_box(self, Vector3(3.6, 0.08, 0.6), p + Vector3(cos(a) * 1.7, 6.0, sin(a) * 1.7), Color(0.18, 0.42, 0.24))
			fr.rotation.y = -a
			fr.rotation.z = -0.4
			palm_fronds.append({"n": fr, "base": -0.4, "ph": p.x * 0.7 + p.z * 0.4 + i * 0.9})  # sway candidate
	# #224: coconut clusters under the palm crowns
	for p2 in [Vector3(-16, 0, -12), Vector3(17, 0, -9), Vector3(-18, 0, 2), Vector3(19, 0, 6), Vector3(23, 0, -19)]:
		for ci3 in range(3):
			var ca2 = ci3 * TAU / 3.0 + p2.x
			add_sphere(self, 0.16, p2 + Vector3(cos(ca2) * 0.38, 5.6, sin(ca2) * 0.38), Color(0.35, 0.23, 0.12))
	# lattice radio tower over the skyline, red beacon on top
	var tb = Vector3(15, 0, -70)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			add_box(self, Vector3(0.25, 34.0, 0.25), tb + Vector3(sx * 1.4, 17.0, sz * 1.4), Color(0.30, 0.34, 0.36))
	for i in range(10):
		add_box(self, Vector3(3.0, 0.18, 0.18), tb + Vector3(0, 3.0 + i * 3.2, 1.4), Color(0.30, 0.34, 0.36))
		add_box(self, Vector3(0.18, 0.18, 3.0), tb + Vector3(1.4, 3.0 + i * 3.2, 0), Color(0.30, 0.34, 0.36))
	add_sphere(self, 0.4, tb + Vector3(0, 35.0, 0), Color(1.0, 0.2, 0.2), true)
	# ledger #106: flowering krishnachura at the pitch corner
	var kp = Vector3(-23, 0, 6)
	add_cyl(self, 0.22, 5.0, kp + Vector3(0, 2.5, 0), Color(0.40, 0.28, 0.18))
	for ki2 in range(5):
		var ka = ki2 * TAU / 5.0
		add_sphere(self, 1.3, kp + Vector3(cos(ka) * 1.2, 5.2 + (ki2 % 2) * 0.5, sin(ka) * 1.2), Color(0.85, 0.25, 0.15))
	add_sphere(self, 1.5, kp + Vector3(0, 5.8, 0), Color(0.90, 0.35, 0.18))
	# clothesline on the left, on poles on the house roof in front of the tank, like the mockup
	add_cyl(self, 0.06, 1.0, Vector3(-17.0, 7.64, -10.2), COL.plum)
	add_cyl(self, 0.06, 1.0, Vector3(-11.5, 7.64, -10.2), COL.plum)
	add_box(self, Vector3(5.5, 0.03, 0.03), Vector3(-14.25, 8.05, -10.2), COL.cream)
	var lcols = [COL.teal, COL.rust, COL.cream, COL.plum, COL.blue, COL.rust]
	for i in range(6):
		var cl2 = add_box(self, Vector3(1.05, 1.25, 0.05), Vector3(-16.9 + i * 0.95, 7.32, -10.2), lcols[i])
		cloths.append(cl2)
	build_mural()

# Baku-authored set dressing. These scenes contain meshes only, never colliders.
const ROOFTOP_MURAL = preload("res://art/rooftop_props/pitch_mural.glb")
const IronzeeArt = preload("res://scripts/ironzee_rooftop_art.gd")

func _add_rooftop_prop(asset: PackedScene, at: Vector3, size := Vector3.ONE) -> Node3D:
	var prop := asset.instantiate() as Node3D
	prop.position = at
	prop.scale = size
	add_child(prop)
	return prop

func build_mural():
	var mural := _add_rooftop_prop(ROOFTOP_MURAL, Vector3(-14.25, 5.2, -9.30))
	for mesh: MeshInstance3D in mural.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func build_skyline():
	# #163: three neighborhood backdrops, one visible per match
	for i in range(3):
		var g = Node3D.new()
		g.name = "skyline_" + SKY_NAMES[i].to_lower()
		g.visible = i == 0
		add_child(g)
		skyline_groups.append(g)
		var legacy_start := get_child_count()
		skyline_profile = i
		batch_target = g
		batch_on = true
		_skyline_side(-1.0)
		_skyline_side(1.0)
		_skyline_edges()
		_flush_batches()  # keep the exact procedural RNG sequence for existing gameplay and venues
		# Legacy facade accents were direct children even when their roofs belonged to a backdrop.
		for child in get_children().slice(legacy_start):
			if child != g and child is Node3D: child.reparent(g,false)
		if i == 0:
			for legacy in g.get_children(): legacy.visible = false
			nyc.build_city(g)
	batch_target = null
	skyline_profile = 1

func _no_shadow_tree(from_idx: int):
	for i in range(from_idx, get_child_count()):
		_no_shadow_node(get_child(i))

func _no_shadow_node(n: Node):
	if n is GeometryInstance3D:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n is MeshInstance3D and n.mesh:
		# facades must not sample the sun shadow map at all: low sun + coarse mobile
		# shadow map made stripes crawl on the buildings (Z phone report, round 2)
		for si in range(n.mesh.get_surface_count()):
			var m2 = n.get_active_material(si)
			if m2 is BaseMaterial3D:
				m2.disable_receive_shadows = true
	for c in n.get_children():
		_no_shadow_node(c)

func _skyline_edges():
	# side streets: low and mid rises along both x edges so the dive/fielding cameras
	# never see open sky past the side parapets
	for sx in [-1.0, 1.0]:
		for row in range(2):
			var x = [30.0, 46.0][row] * sx
			var z = -26.0  # past |z| ~30 the side rows own the space; overlapping rows z-fought on phones
			while z < 26.0:
				var w = rng.randf_range(5.0, 10.0)
				if z + w > 26.0:
					# clamp the last block by EXTENT, not just start: a block starting
					# before 26 but ending past ~30 interpenetrated the z=34 side row
					# (replay-cam z-fight, batch-58)
					w = 26.0 - z
					if w < 1.5:
						break
				var dep = rng.randf_range(6.0, 10.0)
				var h = [rng.randf_range(6.0, 16.0), rng.randf_range(10.0, 26.0)][row]
				h *= [0.7, 0.72, 1.9][skyline_profile]  # UI pass: lower mid-rise skyline  # #163
				var kind = [0, 1, 4, 5][rng.randi() % 4]
				var fm = facade_emit[kind][2]
				_box_m(self, Vector3(dep, h, w), Vector3(x + sx * dep * 0.5, h / 2.0, z + w / 2.0), fm)
				if rng.randf() < 0.5:
					var w2 = w * rng.randf_range(0.5, 0.7)
					var h2 = rng.randf_range(1.5, 3.5)
					_box_m(self, Vector3(dep * 0.7, h2, w2), Vector3(x + sx * dep * 0.5, h + h2 / 2.0, z + w / 2.0), fm)
				z += w + rng.randf_range(0.4, 1.8)
	# city deck: a ground plane at roof level so there is no void below the skyline
	var gm = mat(Color(0.62, 0.55, 0.48))
	gm.roughness = 1.0
	_box_m(self, Vector3(280, 0.2, 280), Vector3(0, -0.15, 0), gm)

# ---- NYC-style skyline: textured brick/stone facades with window grids, cornices, setbacks,
# water towers, fire escapes. Windows live in the texture (one emission map) so it stays light on phones.
var neon_nodes: Array = []
var beacon_nodes: Array = []
var glow_cache := {}
var back_mats: Dictionary = {}
var flick_t = 0.0
var tod_glow = 0.5
var win_ramp_until := -1.0  # #137: steady-write held off while the dusk window ramp plays
var palm_fronds: Array = []  # gentle palm sway: {n, base, ph}
var perch_birds: Array = []  # #208: dusk perching birds {n, home}
var waver_kid: Node3D = null  # #215: balcony kid waves after a six
var whirly: Dictionary = {}  # #213: wind-driven whirlybird roof vent {head}
var drip_nodes: Array = []  # #214: monsoon gutter drips {n, top, fall, sp, ph}
var drip_meshes: Array = []  # #214: keeps drip streaks out of merge_flush
var bush_nodes: Array = []  # #218: planter bushes bob {n, y0, ph}
var bush_meshes: Array = []  # #218: keeps bobbing bushes out of merge_flush
var moth_nodes: Array = []  # #217: specks around the lantern strings {n, home, ph, r}
var ad_panel: MeshInstance3D = null  # #219: cycling rooftop ad panel
var ad_mat: StandardMaterial3D = null
var beacon_sweep: Node3D = null  # #220: rotating night beam on the crane
var bowling_follow_tw: Tween = null
var bowler_walk_tw: Tween = null  # #221: bowler jogs back to his mark
var queued_walkback := {}
var mynas: Array = []  # #222: field mynas {n, home, away, ph, flying, tw}
var balloon_node: Node3D = null  # #225: distant hot air balloon at golden/sunset
var dugout_subs: Array = []  # #226: seated substitutes on the far-parapet bench {n, home, tw}
var dog_head: Node3D = null  # #223: the charpai dog's head pivot
var dog_tail: MeshInstance3D = null  # #223: its tail
var umpire: Node3D = null  # #227: standing umpire in white at the bowler's end
var sq_umpire: Node3D = null  # white hat near the striker's crease
var sq_umpire_turn: Tween

func _face_square_umpire(target_pos: Vector3, duration := 0.0) -> void:
	if not is_instance_valid(sq_umpire):
		return
	var delta := target_pos - sq_umpire.position
	if Vector2(delta.x, delta.z).length_squared() < 0.04:
		return
	# The in-game character faces local +Z, not the camera forward axis (-Z).
	var yaw := atan2(delta.x, delta.z)
	if sq_umpire_turn and sq_umpire_turn.is_valid():
		sq_umpire_turn.kill()
	if duration > 0.0:
		yaw = sq_umpire.rotation.y + angle_difference(sq_umpire.rotation.y, yaw)
		sq_umpire_turn = create_tween()
		sq_umpire_turn.tween_property(sq_umpire, "rotation:y", yaw, duration).set_trans(Tween.TRANS_SINE)
	else:
		sq_umpire.rotation.y = yaw
var train_node: Node3D = null  # #229: elevated metro crossing the far skyline at dusk/night
var swing_node: Node3D = null  # #231: tyre swing on the krishnachura
var sil_node: Node3D = null  # #210: lit-window silhouette
var sil_base_x := 0.0
var petals: Array = []  # #202: drifting blossom petals {n, life, ph}
var petal_t := 0.0
const PETAL_SRCS = [Vector3(-15.5, 3.9, -1.0), Vector3(-23.0, 5.6, 6.0)]  # pergola vine + krishnachura
var facade_mats: Array = []   # [kind][row]
var facade_emit: Array = []
var iron_mat: StandardMaterial3D = null
var wood_mat: StandardMaterial3D = null

func make_facade_tex(kind: int, emit: bool) -> ImageTexture:
	# 256px tile = 8m x 8m. kind 0,1 brick, 2,3 glass curtain wall, 4 concrete with ribbon windows, 5 limestone grid
	var w = 256
	var h = 256
	var img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var n = fract2(sin(x * 12.9898 + y * 78.233 + kind * 3.1) * 43758.5453)
			var out = Color(0, 0, 0)
			if kind <= 1 or kind == 6:
				var wall = Color(0.72, 0.56, 0.40) if kind == 6 else [Color(0.60, 0.29, 0.22), Color(0.48, 0.27, 0.21)][kind]  # ledger #77: sandy brick
				var row = int(y / 8)
				var off = 8 if row % 2 == 1 else 0
				var mortar = ((x + off) % 16) < 1 or (y % 8) < 1
				var bn = fract2(sin(float(int((x + off) / 16) + row * 17 + kind * 5) * 91.7) * 4375.5)
				var c = wall.lightened(0.35) if mortar else wall * (0.94 + bn * 0.1)
				var cx = x % 64
				var cy = y % 64
				var fx = int(x / 64)
				var fy = int(y / 64)
				var lit = fract2(sin(float(fx * 7 + fy * 13 + kind * 29) * 12.9898) * 43758.5) > 0.42
				var warm = fract2(sin(float(fx * 5 + fy * 11 + kind * 17) * 7.77) * 913.7) > 0.45
				var inwin = cx >= 17 and cx < 47 and cy >= 14 and cy < 52
				var frame = cx >= 14 and cx < 50 and cy >= 11 and cy < 55
				var sill = cx >= 13 and cx < 51 and cy >= 52 and cy < 56
				var curt = fract2(sin(float(fx * 3 + fy * 7 + kind * 11) * 5.31) * 2345.6) > 0.62  # ledger #78
				if sill:
					out = Color(0.86, 0.82, 0.74)
				elif inwin:
					out = ((Color(0.78, 0.60, 0.36) if warm else Color(0.46, 0.54, 0.68)) if lit else Color(0.12, 0.17, 0.25))
					if cx == 32 or cy == 33:
						out = Color(0.85, 0.85, 0.85) if lit else Color(0.30, 0.30, 0.32)
					if curt and cy < 26 and not emit:
						out = Color(0.88, 0.82, 0.70) if (fx + fy) % 2 == 0 else Color(0.80, 0.68, 0.58)
				elif frame:
					out = Color(0.86, 0.84, 0.80)
				else:
					# UI pass A11-45: rain streaks under the sills - subtle vertical weathering
					# per window column, fading down the cell (mockup facades are lived-in)
					var st_h = fract2(sin(float(int(x / 8) * 31 + fx * 7 + fy * 13 + kind * 5) * 12.9898) * 43758.5)
					if st_h < 0.30 and cy > 56:
						var fade = clamp(1.0 - float(cy - 56) / 8.0, 0.0, 1.0)
						c = c * (1.0 - 0.12 * fade)
					out = c
				if emit:
					out = (Color(1.0, 0.70, 0.38) if warm else Color(1.0, 0.78, 0.50)) if (inwin and lit and cx != 32 and cy != 33 and not (curt and cy < 26)) else Color(0, 0, 0)
			elif kind <= 3:
				# glass curtain wall: reflective panes with a sky gradient per floor, soft spandrel bands
				# and mullions. Chunky 2m panes and softened detail: the old 1m panes, 1px mullions and a
				# bright diagonal glint minified into dancing shimmer on the phone GPU (Z phone report)
				var px = x % 64
				var py = y % 64
				var gx = int(x / 64)
				var gy = int(y / 64)
				var mull = px < 2
				var spand = py < 4
				var lit = fract2(sin(float(gx * 11 + gy * 17 + kind * 31) * 12.9898) * 43758.5) > 0.68
				var top = [Color(0.74, 0.89, 0.85), Color(0.93, 0.81, 0.60)][kind - 2]  # UI pass: warm teal and ochre like the mockup skyline
				var bot = [Color(0.32, 0.56, 0.56), Color(0.64, 0.46, 0.32)][kind - 2]
				var t = clamp(float(y % 256) / 256.0, 0.0, 1.0)
				var c = top.lerp(bot, t)
				c = c * (0.97 + 0.04 * fract2(sin(float(gx * 3 + gy * 5) * 7.7) * 99.1))
				if spand:
					c = c.lerp(Color(0.44, 0.47, 0.50), 0.55)
				if mull:
					c = c.lerp(Color(0.30, 0.34, 0.38), 0.6)
				out = c
				if emit:
					out = (Color(1.0, 0.74, 0.42) if fract2(sin(float(gx * 5 + gy * 3 + kind * 7) * 9.31) * 437.5) > 0.72 else Color(1.0, 0.78, 0.50)) if (lit and not mull and not spand) else Color(0, 0, 0)
			elif kind == 4:
				# concrete with continuous ribbon windows, one band per floor
				var py = y % 64
				var gx = int(x / 16)
				var gy = int(y / 64)
				var band = py >= 18 and py < 48
				var lit = fract2(sin(float(gx * 5 + gy * 19) * 12.9898) * 43758.5) > 0.45
				var cell = (x % 16) < 2  # 2px cells: 1px lines minified into shimmer on phones
				if band:
					out = Color(0.40, 0.45, 0.55) if (lit and not cell) else (Color(0.22, 0.27, 0.35) if not cell else Color(0.45, 0.45, 0.47))
					if emit:
						out = (Color(1.0, 0.72, 0.40) if fract2(sin(float(gx * 3 + gy * 9) * 6.17) * 811.3) > 0.6 else Color(1.0, 0.78, 0.50)) if (lit and not cell) else Color(0, 0, 0)
				else:
					out = (Color(0.62, 0.63, 0.65) * (0.96 + n * 0.06)) if not emit else Color(0, 0, 0)
			else:
				# limestone with tall punched windows
				var cx = x % 32
				var cy = y % 64
				var gx = int(x / 32)
				var gy = int(y / 64)
				var lit = fract2(sin(float(gx * 13 + gy * 7) * 12.9898) * 43758.5) > 0.45
				var inwin = cx >= 7 and cx < 25 and cy >= 12 and cy < 54
				if inwin:
					var warm2 = fract2(sin(float(gx * 7 + gy * 3) * 8.53) * 617.9) > 0.5
					out = (Color(0.72, 0.56, 0.34) if warm2 else Color(0.44, 0.50, 0.62)) if lit else Color(0.14, 0.20, 0.28)
					if emit:
						out = (Color(1.0, 0.70, 0.38) if warm2 else Color(1.0, 0.78, 0.50)) if lit else Color(0, 0, 0)
				else:
					out = (Color(0.84, 0.80, 0.70) * (0.96 + n * 0.06)) if not emit else Color(0, 0, 0)
			img.set_pixel(x, y, out)
	img.generate_mipmaps()   # without mipmaps distant windows alias and shimmer as the camera moves
	return ImageTexture.create_from_image(img)

func build_facade_mats():
	iron_mat = mat(Color(0.12, 0.13, 0.15))
	wood_mat = mat(Color(0.42, 0.28, 0.18))
	var tints = [Color(0.58, 0.66, 0.86), Color(0.72, 0.78, 0.94), Color(0.88, 0.92, 1.0), Color(0.98, 0.99, 1.0)]
	for k in range(7):
		var al = make_facade_tex(k, false)
		var em = make_facade_tex(k, true)
		var rowm: Array = []
		for r in range(4):
			var m = StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # nuclear fix: animated-sky ambient kept flipping facade colors on the phone GPU (Z phone report); flat albedo+emission cannot flicker, and the flat look matches the mockups
			m.albedo_texture = al
			m.albedo_color = tints[r]
			m.roughness = 0.45 if (k == 2 or k == 3) else 0.9  # UI pass: kill hot specular streaks on glass at the low sun
			m.metallic = 0.0
			m.metallic_specular = 0.2  # UI pass: low sun + shiny facades made moving glints on the side buildings (Z phone report)
			if r >= 2 and (k == 2 or k == 3 or k == 4):
				m.disable_fog = true
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.125, 0.125, 0.125)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			m.emission_enabled = true
			m.emission_texture = em
			m.emission_energy_multiplier = 0.0
			rowm.append(m)
			facade_mats.append(m)
		facade_emit.append(rowm)

func set_facade_glow(tod: String):
	# #139: night windows burn brighter against the dark facades
	var e = {"day": 0.0, "golden": 0.25, "sunset": 0.7, "dusk": 1.3, "night": 2.3}.get(tod, 0.5)
	tod_glow = e
	if e >= 1.0:
		# #137: the skyline windows light up one after another instead of all at once
		# (b89 repair: _flicker's steady-write stomped the ramp within 0.12s, so the
		# sequence never played; hold the steady-write off until the ramp finishes)
		var mi = 0
		for m in facade_mats:
			m.emission_energy_multiplier = 0.2
			var mm = m
			get_tree().create_timer(0.2 + mi * 0.09).timeout.connect(func(): mm.emission_energy_multiplier = e)
			mi += 1
		win_ramp_until = Time.get_ticks_msec() / 1000.0 + 0.2 + facade_mats.size() * 0.09 + 0.3
	else:
		for m in facade_mats:
			m.emission_energy_multiplier = e
	# ledger #97: glass facades pick up a warm tint at golden/sunset, cool at night
	var tints2 = [Color(0.58, 0.66, 0.86), Color(0.72, 0.78, 0.94), Color(0.88, 0.92, 1.0), Color(0.98, 0.99, 1.0)]
	var warm2 = {"day": Color(1, 1, 1), "golden": Color(1.08, 0.97, 0.88), "sunset": Color(1.12, 0.94, 0.78), "dusk": Color(0.98, 0.90, 0.97), "night": Color(0.85, 0.88, 1.0)}.get(tod, Color(1, 1, 1))
	for gk in [2, 3]:
		for r3 in range(4):
			facade_emit[gk][r3].albedo_color = tints2[r3] * warm2
	var neon_on = tod == "sunset" or tod == "dusk" or tod == "night"
	for n in neon_nodes:
		n.visible = neon_on and not skyline_groups[0].is_ancestor_of(n)
	var shafts_on = skyline_i != 0 and tod in ["golden", "sunset", "dusk"]
	for sh2 in shaft_nodes:
		sh2.visible = shafts_on
		# #149: golden-hour god rays read stronger (kept under the shimmer-safe cap)
		(sh2.material_override as StandardMaterial3D).albedo_color.a = 0.16 if tod == "golden" else 0.09
	if mote_batch: mote_batch.visible = tod == "golden"
	if firefly_batch: firefly_batch.visible = tod == "dusk"

# window glow and neon are held steady (no flicker); only the tower beacons blink. Ticks at ~8 Hz
func _flicker(delta: float):
	flick_t += delta
	if flick_t < 0.12 or tod_glow < 0.2:
		return
	flick_t = 0.0
	var t = Time.get_ticks_msec() / 1000.0
	# windows and neon stay steady: the old 10% pulse made whole facades and signs visibly twitch on the back and side buildings
	if t >= win_ramp_until:  # #137: do not stomp the dusk light-up ramp
		for i in range(facade_mats.size()):
			facade_mats[i].emission_energy_multiplier = tod_glow
	for j in range(neon_nodes.size()):
		neon_nodes[j].visible = tod_name in ["sunset", "dusk", "night"] and not skyline_groups[0].is_ancestor_of(neon_nodes[j])
	for b2 in range(beacon_nodes.size()):
		if is_instance_valid(beacon_nodes[b2]):
			beacon_nodes[b2].visible = tod_name == "day" or (int(t * 1.4 + b2 * 0.7) % 2 == 0)

var batch_on := false
var batch_target: Node = null
var skyline_profile := 0  # #163: 0 brooklyn, 1 mumbai, 2 dubai
var skyline_groups: Array = []
var skyline_i := 0
const SKY_NAMES = ["BROOKLYN", "MUMBAI", "DUBAI"]
var batch_data := {}
var _bbox_arrs: Array = []

func _flush_batches():
	batch_on = false
	for m in batch_data.keys():
		var g = batch_data[m]
		var arr = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g["v"]
		arr[Mesh.ARRAY_NORMAL] = g["n"]
		arr[Mesh.ARRAY_INDEX] = g["i"]
		var am = ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi = MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(batch_target if batch_target else self).add_child(mi)
	batch_data.clear()

func _batch_box(size: Vector3, pos: Vector3, m: Material):
	if _bbox_arrs.is_empty():
		var u = BoxMesh.new()
		u.size = Vector3.ONE
		_bbox_arrs = u.get_mesh_arrays()
	if not batch_data.has(m):
		batch_data[m] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	var g = batch_data[m]
	var base = g["v"].size()
	var av: PackedVector3Array = _bbox_arrs[Mesh.ARRAY_VERTEX]
	var an: PackedVector3Array = _bbox_arrs[Mesh.ARRAY_NORMAL]
	var ai: PackedInt32Array = _bbox_arrs[Mesh.ARRAY_INDEX]
	for i in range(av.size()):
		g["v"].append(av[i] * size + pos)
		g["n"].append(an[i])
	for i in range(ai.size()):
		g["i"].append(ai[i] + base)

func _box_m(parent, size: Vector3, pos: Vector3, m: Material, batch := true) -> MeshInstance3D:
	if batch_target and parent == self:
		# #batch-58: during build_skyline every box belongs to the CURRENT profile group.
		# Boxes created with parent=self (heroes, billboards, deck plane) escaped the group
		# node and stayed visible for ALL THREE profiles: exact-coplanar duplicates with
		# different rng facades fought per-pixel (the replay-cam tearing Z recorded).
		parent = batch_target
	if batch_on and batch and parent == (batch_target if batch_target else self):
		_batch_box(size, pos, m)
		return null
	var mi = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

func _building(x: float, z: float, w: float, h: float, row: int, sgn: float):
	h *= [0.7, 0.72, 1.9][skyline_profile]  # UI pass: lower mid-rise skyline  # #163
	var d = rng.randf_range(5.0, 10.0) if row <= 1 else rng.randf_range(4.0, 7.5)
	var kr = rng.randf()
	var kind = ([0, 1, 6][rng.randi() % 3]) if kr < 0.2 else ([2, 3][rng.randi() % 2] if kr < 0.55 else (4 if kr < 0.75 else 5))
	if skyline_profile == 0:
		kind = [0, 1, 4, 5, 6][rng.randi() % 5]  # brooklyn: brick and brownstone (+ sandy #77)
	elif skyline_profile == 2:
		kind = [2, 3][rng.randi() % 2]  # dubai: all glass towers
	var glass = kind == 2 or kind == 3
	var fm = facade_emit[kind][row]
	if sgn > 0.0:
		# the sun faces these head on, so use a warm-boosted copy to fake the sunlight now that facades are unshaded
		var key = "back_%d_%d" % [kind, row]
		if not back_mats.has(key):
			var bm2 = fm.duplicate()
			bm2.albedo_color = fm.albedo_color * Color(1.18, 1.06, 0.88)  # facades are unshaded now, so bake the sunlit warmth into the sun-facing albedo instead of darkening against blow-out
			back_mats[key] = bm2
			facade_mats.append(bm2)
		fm = back_mats[key]
	_box_m(self, Vector3(w, h, d), Vector3(x + w / 2.0, h / 2.0, z), fm)
	var cx = x + w / 2.0
	var stone = iron_mat if false else null
	if row >= 1 and not glass and kind != 4:
		# cornice
		var cbase = Color(0.80, 0.74, 0.64) if int(abs(x) * 2.2) % 3 != 1 else Color(0.72, 0.62, 0.52)  # ledger #98: cornice variety
		var cm = mat(cbase.darkened([0.4, 0.25, 0.1, 0.0][row]))
		_box_m(self, Vector3(w + 0.5, 0.35, d + 0.5), Vector3(cx, h + 0.21, z), cm)  # 4cm clear of the roof face: the old 5mm overlap z-fought on mobile depth
	var top = h + 0.35
	if row >= 1 and h > 6.0 and rng.randf() < (0.8 if glass else 0.5):
		# setback tier (stepped crown on the glass towers)
		var w2 = w * rng.randf_range(0.55, 0.75)
		var h2 = rng.randf_range(2.0, 4.0) * (1.6 if glass else 1.0)
		_box_m(self, Vector3(w2, h2, d * 0.7), Vector3(cx, top + h2 / 2.0, z - sgn * 0.3), fm)
		top += h2
		if glass and rng.randf() < 0.6:
			var w3 = w2 * 0.6
			_box_m(self, Vector3(w3, 2.0, d * 0.5), Vector3(cx, top + 1.0, z - sgn * 0.3), fm)
			top += 2.0
			_box_m(self, Vector3(0.12, 3.2, 0.12), Vector3(cx, top + 1.6, z - sgn * 0.3), iron_mat)
			top += 3.0
	if row <= 1 and h > 12.0 and rng.randf() < 0.45:
		# extra stepped crown: shrinking tier + antenna
		var w4 = w * rng.randf_range(0.35, 0.5)
		var h4 = rng.randf_range(1.5, 2.5)
		_box_m(self, Vector3(w4, h4, d * 0.5), Vector3(cx, top + h4 / 2.0, z), fm)
		top += h4
		_box_m(self, Vector3(0.14, 2.4, 0.14), Vector3(cx, top + 1.2, z), iron_mat)
		top += 2.4
	if row >= 1 and (not glass) and rng.randf() < 0.12:
		# wooden water tower on a steel frame
		var tx = cx + rng.randf_range(-w * 0.25, w * 0.25)
		for lx in [-0.5, 0.5]:
			_box_m(self, Vector3(0.08, 1.6, 0.08), Vector3(tx + lx, top + 0.8, z + lx), iron_mat)
		var cy = CylinderMesh.new()
		cy.top_radius = 0.85
		cy.bottom_radius = 0.85
		cy.height = 1.7
		cy.radial_segments = 10
		var t = MeshInstance3D.new()
		t.mesh = cy
		t.material_override = wood_mat
		t.position = Vector3(tx, top + 2.4, z)
		add_child(t)
		var cone = CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 1.0
		cone.height = 0.7
		cone.radial_segments = 10
		var cn = MeshInstance3D.new()
		cn.mesh = cone
		cn.material_override = iron_mat
		cn.position = Vector3(tx, top + 3.6, z)
		add_child(cn)
	elif row >= 2 and rng.randf() < 0.5:
		# rooftop vent / AC box + antenna
		var vx = cx + rng.randf_range(-1.0, 1.0)
		_box_m(self, Vector3(1.0, 0.7, 0.8), Vector3(vx, top + 0.35, z), iron_mat)
		if vent_spots.size() < 6:
			vent_spots.append(Vector3(vx, top + 0.72, z))
		if rng.randf() < 0.5:
			_box_m(self, Vector3(0.1, 2.6, 0.1), Vector3(cx + 1.2, top + 1.3, z), iron_mat)
	if row >= 1 and not glass and int(abs(x) * 1.7) % 3 == 0:
		# UI pass: squat rooftop water tank (mockup rooftops are full of them), no rng so the skyline layout stays put
		var tr = 0.55 + 0.10 * (int(abs(x) * 3.3) % 4)
		var th = 0.8 + 0.15 * (int(abs(x) * 1.7 + h) % 3)
		var tk = CylinderMesh.new()
		tk.top_radius = tr
		tk.bottom_radius = tr
		tk.height = th
		tk.radial_segments = 10
		var tkm = MeshInstance3D.new()
		tkm.mesh = tk
		tkm.material_override = mat(Color(0.30, 0.42, 0.44))
		tkm.position = Vector3(cx - w * 0.2, top + th / 2.0, z)
		add_child(tkm)
	if row >= 2 and not glass and int(abs(x) * 2.3 + h) % 4 == 1:
		# UI pass A8: satellite dish on some roofs, hash-placed like the tanks so the layout stays put
		var dx2 = cx + w * 0.22
		_box_m(self, Vector3(0.08, 0.9, 0.08), Vector3(dx2, top + 0.45, z), iron_mat)
		var dsh = SphereMesh.new()
		dsh.radius = 0.42
		dsh.height = 0.45
		dsh.radial_segments = 10
		var dshm = MeshInstance3D.new()
		dshm.mesh = dsh
		dshm.material_override = mat(Color(0.85, 0.87, 0.90))
		dshm.position = Vector3(dx2, top + 0.95, z)
		dshm.rotation_degrees.x = -35.0
		add_child(dshm)
	if row >= 2 and not glass and int(abs(x) * 1.9 + h) % 5 == 2:
		# UI pass A11-45: rooftop garden planters, hash-placed like the tanks
		for pi in range(3):
			var px = cx - w * 0.28 + pi * w * 0.28
			_box_m(self, Vector3(0.55, 0.30, 0.55), Vector3(px, top + 0.15, z + d * 0.18), mat(Color(0.55, 0.38, 0.28)))
			var bush = SphereMesh.new()
			bush.radius = 0.30
			bush.height = 0.55
			bush.radial_segments = 8
			var bm3 = MeshInstance3D.new()
			bm3.mesh = bush
			bm3.material_override = mat(Color(0.30, 0.50, 0.28) if pi != 1 else Color(0.42, 0.55, 0.26))
			bm3.position = Vector3(px, top + 0.55, z + d * 0.18)
			add_child(bm3)
	if row >= 1 and not glass and int(abs(x) * 3.7 + h) % 5 == 4:
		# ledger #94: pigeons perched on the parapet cap, hash-placed
		for pi2 in range(2):
			var pgx = cx - w * 0.30 + pi2 * w * 0.33
			var pg = SphereMesh.new()
			pg.radius = 0.09
			pg.height = 0.20
			pg.radial_segments = 6
			var pgm = MeshInstance3D.new()
			pgm.mesh = pg
			pgm.material_override = mat(Color(0.35, 0.36, 0.40))
			pgm.position = Vector3(pgx, top + 0.10, z - sgn * (d / 2.0 - 0.15))
			add_child(pgm)
			var ph = SphereMesh.new()
			ph.radius = 0.05
			ph.height = 0.11
			ph.radial_segments = 6
			var phm = MeshInstance3D.new()
			phm.mesh = ph
			phm.material_override = mat(Color(0.28, 0.30, 0.34))
			phm.position = Vector3(pgx + 0.08, top + 0.20, z - sgn * (d / 2.0 - 0.15))
			add_child(phm)
	if row >= 1 and not glass and int(abs(x) * 4.1 + h) % 4 == 1:
		# ledger #76: prayer-flag string along the front parapet, hash-placed
		var fcols = [Color(0.85, 0.30, 0.25), Color(0.95, 0.80, 0.30), Color(0.30, 0.60, 0.85), Color(0.95, 0.92, 0.88), Color(0.35, 0.70, 0.40)]
		var fz3 = z - sgn * (d / 2.0 + 0.05)
		_box_m(self, Vector3(w * 0.6, 0.02, 0.02), Vector3(cx, top + 0.72, fz3), iron_mat, false)
		for fi in range(5):
			var fx2 = cx - w * 0.27 + fi * w * 0.135
			_box_m(self, Vector3(0.16, 0.22, 0.015), Vector3(fx2, top + 0.58, fz3), mat(fcols[fi]), false)
	if row >= 2 and not glass and int(abs(x) * 3.3 + h) % 6 == 2:
		# ledger #81: stairwell bulkhead with a lit doorway, door glows at night
		var bhx = cx - w * 0.30
		_box_m(self, Vector3(1.4, 1.2, 1.1), Vector3(bhx, top + 0.6, z + d * 0.15), mat(Color(0.55, 0.50, 0.46)))
		var bdoor = _box_m(self, Vector3(0.34, 0.62, 0.06), Vector3(bhx, top + 0.31, z + d * 0.15 - sgn * 0.58), glow_mat(Color(1.0, 0.72, 0.35)), false)
		night_nodes.append(bdoor)
	if row >= 2 and not glass and (kind <= 1 or kind == 6) and int(abs(x) * 2.7 + h) % 3 == 0:
		# UI pass A11-45: shop awning over the ground floor, angled canvas strip
		var awc = Color(0.75, 0.35, 0.25) if int(abs(x) * 2.7) % 2 == 0 else Color(0.25, 0.55, 0.55)
		var aw = _box_m(self, Vector3(w * 0.5, 0.08, 1.1), Vector3(cx, 3.1, z - sgn * (d / 2.0 + 0.55)), mat(awc), false)
		aw.rotation_degrees.x = sgn * 18.0
	if row >= 3 and int(abs(x) * 1.3 + h) % 4 == 2:
		# UI pass A11-45: street-level traffic glow at the building base, lit at dusk/night via neon_nodes
		var tg = _box_m(self, Vector3(w * 0.7, 0.22, 0.10), Vector3(cx, 0.35, z - sgn * (d / 2.0 + 0.12)), glow_mat(Color(1.0, 0.62, 0.25)), false)
		neon_nodes.append(tg)
	if row >= 1 and h > 7.0 and not glass:
		# UI pass: balconies with AC units on the roof-facing wall, laundry on some. Hash of x, no rng, so the layout stays put
		var hx = int(abs(x) * 3.1 + h * 1.3)
		var fz2 = z - sgn * (d / 2.0 + 0.2)
		for bi in range(1 + hx % 3):
			var by = 2.4 + bi * 2.6 + float(hx % 2) * 0.4
			if by > h - 1.0:
				break
			var bx = cx + (float((hx + bi * 5) % 5) - 2.0) * w * 0.15
			_box_m(self, Vector3(1.7, 0.1, 0.8), Vector3(bx, by, fz2), mat(Color(0.74, 0.70, 0.62)), false)
			_box_m(self, Vector3(1.7, 0.45, 0.06), Vector3(bx, by + 0.28, fz2 - sgn * 0.37), mat(Color(0.35, 0.40, 0.42)), false)
			if (hx + bi) % 2 == 0:
				_box_m(self, Vector3(0.7, 0.5, 0.45), Vector3(bx + 0.45, by + 0.3, fz2), mat(Color(0.88, 0.86, 0.82)), false)
			if (hx + bi * 2) % 3 == 0:
				# ledger #79: plant pot on some balconies
				_box_m(self, Vector3(0.22, 0.18, 0.22), Vector3(bx - 0.55, by + 0.14, fz2), mat(Color(0.62, 0.34, 0.22)), false)
				var bp = SphereMesh.new()
				bp.radius = 0.16
				bp.height = 0.30
				bp.radial_segments = 6
				var bpm = MeshInstance3D.new()
				bpm.mesh = bp
				bpm.material_override = mat(Color(0.30, 0.52, 0.28))
				bpm.position = Vector3(bx - 0.55, by + 0.34, fz2)
				add_child(bpm)
			else:
				var lc = [Color(0.95, 0.55, 0.45), Color(0.45, 0.75, 0.80), Color(0.95, 0.85, 0.50)][(hx + bi) % 3]
				_box_m(self, Vector3(1.3, 0.04, 0.04), Vector3(bx, by + 1.2, fz2), mat(Color(0.3, 0.3, 0.3)), false)
				_box_m(self, Vector3(0.4, 0.6, 0.03), Vector3(bx - 0.3, by + 0.88, fz2), mat(lc), false)
				_box_m(self, Vector3(0.4, 0.6, 0.03), Vector3(bx + 0.3, by + 0.88, fz2), mat(lc.lightened(0.3)), false)
	if row >= 1 and rng.randf() < 0.4 and h > 4.0:
		# neon sign on the face that looks at the roof
		var nc = [Color(1.0, 0.25, 0.55), Color(0.2, 0.9, 1.0), Color(1.0, 0.7, 0.2), Color(0.55, 1.0, 0.45), Color(0.75, 0.35, 1.0), Color(1.0, 0.45, 0.30)][rng.randi() % 6]
		var vertical = rng.randf() < 0.5
		var nz = z - sgn * (d / 2.0 + 0.30)
		var nx = cx + rng.randf_range(-w * 0.3, w * 0.3)
		var nsz = Vector3(0.8, 3.6, 0.14) if vertical else Vector3(3.4, 0.95, 0.14)
		var nb = _box_m(self, nsz, Vector3(nx, rng.randf_range(2.5, max(2.6, h - 1.5)), nz), glow_mat(nc), false)
		neon_nodes.append(nb)
	if row >= 2 and not glass and int(abs(x) * 2.9 + h) % 4 == 3:
		# ledger #83: yagi TV antenna, hash-placed
		var ax2 = cx + w * 0.12
		_box_m(self, Vector3(0.06, 1.5, 0.06), Vector3(ax2, top + 0.75, z), iron_mat)
		_box_m(self, Vector3(1.0, 0.05, 0.05), Vector3(ax2, top + 1.45, z), iron_mat)
		for ei in range(3):
			_box_m(self, Vector3(0.5 - ei * 0.12, 0.04, 0.04), Vector3(ax2, top + 1.45, z - 0.25 + ei * 0.25), iron_mat)
	if row >= 2 and not glass and h > 14.0 and int(abs(x) * 1.7 + h) % 7 == 3:
		# ledger #87: helipad circle + H on a tall flat roof
		var hp = CylinderMesh.new()
		hp.top_radius = 1.3
		hp.bottom_radius = 1.3
		hp.height = 0.06
		hp.radial_segments = 16
		var hpm = MeshInstance3D.new()
		hpm.mesh = hp
		hpm.material_override = mat(Color(0.30, 0.32, 0.35))
		hpm.position = Vector3(cx, top + 0.03, z)
		add_child(hpm)
		var hring = CylinderMesh.new()
		hring.top_radius = 1.05
		hring.bottom_radius = 1.05
		hring.height = 0.07
		hring.radial_segments = 16
		var hrm = MeshInstance3D.new()
		hrm.mesh = hring
		hrm.material_override = mat(Color(0.88, 0.85, 0.78))
		hrm.position = Vector3(cx, top + 0.035, z)
		add_child(hrm)
		_box_m(self, Vector3(0.14, 0.08, 0.7), Vector3(cx - 0.28, top + 0.07, z), mat(Color(0.30, 0.32, 0.35)), false)
		_box_m(self, Vector3(0.14, 0.08, 0.7), Vector3(cx + 0.28, top + 0.07, z), mat(Color(0.30, 0.32, 0.35)), false)
		_box_m(self, Vector3(0.5, 0.08, 0.14), Vector3(cx, top + 0.07, z), mat(Color(0.30, 0.32, 0.35)), false)
	if row >= 1 and row <= 2 and not glass and int(abs(x) * 4.7 + h) % 9 == 3:
		# ledger #88: small graffiti piece low on the front wall
		var gz = z - sgn * (d / 2.0 + 0.06)
		var gcols = [Color(0.90, 0.30, 0.45), Color(0.30, 0.70, 0.90), Color(0.95, 0.75, 0.25)]
		for gi in range(3):
			_box_m(self, Vector3(0.7 - gi * 0.12, 0.5, 0.04), Vector3(cx - w * 0.2 + gi * 0.55, 1.6 + gi * 0.35, gz), mat(gcols[gi]), false)
	if row >= 1 and row <= 2 and int(abs(x) * 2.3 + h) % 5 == 0:
		# ledger #104: street tree poking up in front of the building
		var txx = cx + w * 0.28
		_box_m(self, Vector3(0.18, 2.2, 0.18), Vector3(txx, 1.1, z - sgn * (d / 2.0 + 0.9)), wood_mat)
		var tcan = SphereMesh.new()
		tcan.radius = 1.0
		tcan.height = 1.7
		tcan.radial_segments = 8
		var tcm = MeshInstance3D.new()
		tcm.mesh = tcan
		tcm.material_override = mat(Color(0.24, 0.46, 0.26))
		tcm.position = Vector3(txx, 2.8, z - sgn * (d / 2.0 + 0.9))
		add_child(tcm)
	if row == 0 and not glass and int(abs(x) * 2.1 + h) % 4 == 0:
		# ledger #89: corner shop annex with a lit sign strip, dusk/night via neon_nodes
		var shx = cx + w * 0.2
		_box_m(self, Vector3(2.0, 2.2, 1.6), Vector3(shx, 1.1, z - sgn * (d / 2.0 + 0.8)), mat(Color(0.50, 0.42, 0.38)))
		var shs = _box_m(self, Vector3(1.7, 0.30, 0.08), Vector3(shx, 1.95, z - sgn * (d / 2.0 + 1.62)), glow_mat(Color(0.4, 0.95, 0.6)), false)
		neon_nodes.append(shs)
	if row >= 2 and (kind <= 1 or kind == 6) and rng.randf() < 0.45 and h > 5.0:
		# fire escape on the face that looks at the roof
		var fz = z - sgn * (d / 2.0 + 0.35)
		var fx = cx + rng.randf_range(-w * 0.2, w * 0.2)
		var floors = int((h - 1.0) / 3.0)
		for f in range(1, floors + 1):
			_box_m(self, Vector3(1.8, 0.08, 0.7), Vector3(fx, f * 3.0, fz), iron_mat)
			_box_m(self, Vector3(1.8, 0.6, 0.04), Vector3(fx, f * 3.0 + 0.3, fz - sgn * 0.33), iron_mat)
			if int(abs(x) * 1.9) % 2 == 0 and f < floors:
				# ledger #91: zigzag stair variant on alternating escapes
				var zz = _box_m(self, Vector3(0.12, 3.2, 0.12), Vector3(fx, f * 3.0 + 1.5, fz), iron_mat)
				zz.rotation_degrees.z = 32.0
		_box_m(self, Vector3(0.06, floors * 3.0, 0.06), Vector3(fx - 0.9, floors * 1.5, fz), iron_mat)
		_box_m(self, Vector3(0.06, floors * 3.0, 0.06), Vector3(fx + 0.9, floors * 1.5, fz), iron_mat)

func _silhouettes():
	# ledger #85/#86: distant minaret and temple dome silhouettes, fixed landmarks (no rng)
	var mn = Node3D.new()
	mn.position = Vector3(-55.0, 0.0, -75.0)
	add_child(mn)
	var mc = mat(Color(0.86, 0.82, 0.72))
	var mcy = CylinderMesh.new()
	mcy.top_radius = 0.7
	mcy.bottom_radius = 0.9
	mcy.height = 18.0
	mcy.radial_segments = 10
	var mcym = MeshInstance3D.new()
	mcym.mesh = mcy
	mcym.material_override = mc
	mcym.position = Vector3(0, 9.0, 0)
	mn.add_child(mcym)
	_box_m(mn, Vector3(2.2, 0.5, 2.2), Vector3(0, 18.2, 0), mc)
	var md = add_sphere(mn, 1.1, Vector3(0, 19.0, 0), Color(0.80, 0.72, 0.55))
	md.scale = Vector3(1, 0.8, 1)
	_box_m(mn, Vector3(0.10, 1.6, 0.10), Vector3(0, 20.2, 0), iron_mat)
	var dm = Node3D.new()
	dm.position = Vector3(20.0, 0.0, -85.0)
	add_child(dm)
	var dc = mat(Color(0.82, 0.70, 0.55))
	_box_m(dm, Vector3(7.0, 7.0, 5.0), Vector3(0, 3.5, 0), dc)
	var dcy = CylinderMesh.new()
	dcy.top_radius = 2.4
	dcy.bottom_radius = 2.4
	dcy.height = 1.6
	dcy.radial_segments = 14
	var dcym = MeshInstance3D.new()
	dcym.mesh = dcy
	dcym.material_override = dc
	dcym.position = Vector3(0, 7.8, 0)
	dm.add_child(dcym)
	var dd = add_sphere(dm, 2.3, Vector3(0, 9.2, 0), Color(0.78, 0.62, 0.42))
	dd.scale = Vector3(1, 0.85, 1)
	_box_m(dm, Vector3(0.12, 1.4, 0.12), Vector3(0, 10.8, 0), iron_mat)

func _crane():
	# ledger #84: one construction crane rising over the far row, fixed landmark (no rng)
	var cn = Node3D.new()
	cn.position = Vector3(60.0, 0.0, -78.0)
	add_child(cn)
	var cmast = mat(Color(0.85, 0.60, 0.15))
	_box_m(cn, Vector3(0.5, 26.0, 0.5), Vector3(0, 13.0, 0), cmast)
	for ci in range(6):
		_box_m(cn, Vector3(0.7, 0.08, 0.08), Vector3(0, 2.2 + ci * 4.0, 0), cmast)
	_box_m(cn, Vector3(12.0, 0.35, 0.35), Vector3(-5.0, 25.6, 0), cmast)
	_box_m(cn, Vector3(3.5, 0.35, 0.35), Vector3(2.4, 25.6, 0), cmast)
	_box_m(cn, Vector3(0.9, 0.9, 0.9), Vector3(4.0, 25.1, 0), mat(Color(0.45, 0.45, 0.48)))
	_box_m(cn, Vector3(0.04, 6.0, 0.04), Vector3(-9.5, 22.4, 0), iron_mat)
	_box_m(cn, Vector3(0.5, 0.4, 0.5), Vector3(-9.5, 19.2, 0), cmast)
	var cbc = _box_m(cn, Vector3(0.35, 0.35, 0.35), Vector3(0, 26.4, 0), glow_mat(Color(1.0, 0.15, 0.10)), false)
	beacon_nodes.append(cbc)
	# #220: a slow rotating light beam from the crane beacon at night
	beacon_sweep = Node3D.new()
	beacon_sweep.position = Vector3(0, 26.4, 0)
	cn.add_child(beacon_sweep)
	var bm1 = add_box(beacon_sweep, Vector3(22.0, 0.55, 0.55), Vector3(11.0, 0, 0), Color(1.0, 0.9, 0.7))
	bm1.material_override = mat(Color(1.0, 0.9, 0.7), true, true, 0.10)
	var bm2 = add_box(beacon_sweep, Vector3(22.0, 0.22, 0.22), Vector3(11.0, 0, 0), Color(1.0, 0.95, 0.8))
	bm2.material_override = mat(Color(1.0, 0.95, 0.8), true, true, 0.20)
	beacon_sweep.visible = false

func _spire(cx: float, top: float, z: float, h: float):
	_box_m(self, Vector3(0.3, h, 0.3), Vector3(cx, top + h / 2.0, z), iron_mat)
	var b = add_sphere(self, 0.35, Vector3(cx, top + h + 0.3, z), Color(1.0, 0.15, 0.15), true)
	beacon_nodes.append(b)

func _hero_empire(x: float, zm: float, sgn: float):
	# Empire State style: tiered art deco limestone tower, gold floodlit crown, spire
	var z = sgn * zm
	var fm = facade_emit[5][0]
	var y = 0.0
	for t in [[16.0, 20.0, 11.0], [12.0, 11.0, 9.0], [8.5, 7.0, 7.0], [5.5, 5.0, 5.5], [3.0, 3.5, 3.5]]:
		_box_m(self, Vector3(t[0], t[1], t[2]), Vector3(x, y + t[1] / 2.0, z), fm)
		y += t[1]
	var gold = glow_c(Color(1.0, 0.72, 0.30))
	_box_m(self, Vector3(3.4, 0.7, 3.9), Vector3(x, y - 1.2, z), gold)
	_box_m(self, Vector3(3.2, 0.7, 3.7), Vector3(x, y - 2.6, z), gold)
	_box_m(self, Vector3(2.2, 1.6, 2.6), Vector3(x, y + 0.8, z), gold)
	_spire(x, y + 1.6, z, 7.0)

func _hero_wtc(x: float, zm: float, sgn: float):
	# One WTC style: tapered glass needle with a tall spire
	var z = sgn * zm
	var fm = facade_emit[2][0]
	var y = 0.0
	var w = 9.0
	for i in range(7):
		_box_m(self, Vector3(w, 6.0, w * 0.9), Vector3(x, y + 3.0, z), fm)
		y += 6.0
		w *= 0.9
	_spire(x, y, z, 9.0)

func _hero_chrysler(x: float, zm: float, sgn: float):
	# Chrysler style: brick shaft with a terraced bright steel crown and spire
	var z = sgn * zm
	var fm = facade_emit[0][1]
	_box_m(self, Vector3(8.0, 24.0, 7.0), Vector3(x, 12.0, z), fm)
	var y = 24.0
	var steel = glow_c(Color(0.72, 0.80, 0.92))
	var w = 7.0
	for i in range(5):
		var hh = 1.2 - i * 0.12
		_box_m(self, Vector3(w, hh, w * 0.85), Vector3(x, y + hh / 2.0, z), steel)
		y += hh
		w *= 0.72
	_spire(x, y, z, 6.0)

func _hero_pencil(x: float, zm: float, sgn: float, hh: float):
	# slim supertall pencil tower
	var z = sgn * zm
	var fm = facade_emit[3][0]
	_box_m(self, Vector3(3.0, hh, 3.4), Vector3(x, hh / 2.0, z), fm)
	_box_m(self, Vector3(2.2, 1.4, 2.6), Vector3(x, hh + 0.7, z), fm)

func _billboards(x: float, zm: float, sgn: float):
	# Times Square style stacked neon billboards on a near building face
	var z = sgn * zm
	_box_m(self, Vector3(13.0, 16.0, 6.0), Vector3(x, 8.0, z), facade_emit[0][3])
	var fz = z - sgn * 3.3
	var cols = [Color(1.0, 0.25, 0.55), Color(0.2, 0.9, 1.0), Color(1.0, 0.7, 0.2), Color(0.55, 1.0, 0.45), Color(1.0, 0.35, 0.25), Color(0.7, 0.5, 1.0)]
	for i in range(6):
		var bw = rng.randf_range(2.2, 4.2)
		var bh = rng.randf_range(0.9, 1.8)
		var sp = Vector3(x + rng.randf_range(-3.0, 3.0), 2.0 + i * rng.randf_range(1.7, 2.3), fz)
		var slab = _box_m(self, Vector3(bw, bh, 0.18), sp, glow_c(cols[i % cols.size()]), false)
		# UI pass E: dark frame and two "text" bars so the signs read as signs, not flat slabs
		var dk = mat(Color(0.12, 0.10, 0.14))
		# #99 fix: the frame belongs BEHIND the glow slab (+sgn); at -sgn it sat on the roof side and hid the slab, so the signs read dark
		_box_m(self, Vector3(bw + 0.35, bh + 0.35, 0.12), sp + Vector3(0, 0, sgn * 0.10), dk, false)
		for bi in range(2):
			_box_m(self, Vector3(bw * (0.7 - 0.25 * bi), bh * 0.14, 0.26), sp + Vector3(-bw * 0.1 * bi, bh * (0.18 - 0.36 * bi), -sgn * 0.26), dk, false)
		if i % 3 == 0:
			# ledger #99: badge disc style
			add_sphere(self, min(bw, bh) * 0.32, sp + Vector3(bw * 0.25, bh * 0.1, -sgn * 0.28), Color(0.95, 0.92, 0.88))
		elif i % 3 == 1:
			# ledger #99: extra stacked bar style
			_box_m(self, Vector3(bw * 0.45, bh * 0.14, 0.26), sp + Vector3(bw * 0.18, -bh * 0.34, -sgn * 0.26), dk, false)
		else:
			# ledger #99: heavy top-border style
			_box_m(self, Vector3(bw + 0.5, 0.14, 0.16), sp + Vector3(0, bh * 0.5 + 0.16, -sgn * 0.12), dk, false)
		neon_nodes.append(slab)  # UI pass: signs only light up at sunset/dusk/night, no rainbow slabs in daylight
	# #219: one ad panel on the sign face slowly cycles its glow color at night
	var adp = Node3D.new()
	adp.position = Vector3(x, 13.5, fz - sgn * 0.5)
	add_child(adp)
	ad_panel = add_box(adp, Vector3(4.6, 2.0, 0.16), Vector3.ZERO, Color(0.2, 0.9, 1.0))
	ad_mat = mat(Color(0.2, 0.9, 1.0), true, true)
	ad_panel.material_override = ad_mat
	var nb = _box_m(self, Vector3(4.6, 2.2, 0.2), Vector3(x, 13.5, fz), glow_mat(Color(1.0, 0.85, 0.3)), false)
	neon_nodes.append(nb)

func _build_traffic(sgn: float):
	# #79: live traffic far below - headlights one way, taillights the other
	var whites = glow_c(Color(1.0, 0.95, 0.8))
	var reds = glow_c(Color(1.0, 0.2, 0.15))
	for zm in [70.0, 54.0, 40.0]:
		for i in range(6):
			var dir = 1.0 if (i + int(zm)) % 2 == 0 else -1.0
			var car = MeshInstance3D.new()
			var bm = BoxMesh.new()
			bm.size = Vector3(1.4, 0.22, 0.28)
			car.mesh = bm
			car.material_override = whites if dir > 0 else reds
			car.position = Vector3(randf_range(-100.0, 100.0), 0.95, sgn * zm)
			car.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(car)
			traffic.append({"n": car, "v": dir * randf_range(5.0, 10.0)})

func _traffic_update(delta: float):
	for c in traffic:
		var n: Node3D = c.n
		n.position.x += c.v * delta
		if n.position.x > 112.0:
			n.position.x = -112.0
		elif n.position.x < -112.0:
			n.position.x = 112.0

func _street_glow(sgn: float):
	# warm lit streets between the rows, below the towers
	var sg = glow_c(Color(1.0, 0.62, 0.25))
	for zm in [70.0, 54.0, 40.0]:
		var sx2 = -100.0
		while sx2 < 100.0:
			var sw = rng.randf_range(6.0, 14.0)
			_box_m(self, Vector3(sw, 0.5, 0.3), Vector3(sx2 + sw / 2.0, 0.6, sgn * zm), sg)
			sx2 += sw + rng.randf_range(4.0, 10.0)

func _hero_x_ranges(sgn: float, row: int) -> Array:
	# x intervals the hero towers and billboard base occupy; row buildings must skip these or
	# two textured towers share one footprint and z-fight into blue patches on phones (Z phone report)
	if row == 1:
		return [[-24.0, -8.0], [26.0, 42.0], [53.0, 63.0]] if sgn > 0.0 else [[-60.0, -50.0], [-43.0, -21.0], [10.0, 26.0], [40.0, 56.0], [61.0, 71.0]]
	if row == 3 and sgn < 0.0:
		return [[-16.0, 4.0]]  # times-square billboard base
	return []

func _skyline_side(sgn: float):
	if facade_mats.is_empty():
		build_facade_mats()
	for row in range(4):
		if sgn > 0.0 and row == 1:
			continue  # fewer rows on the far side, keeps the box count down
		var z = [-78.0, -62.0, -46.0, -34.0][row] * -sgn
		var x = -110.0
		while x < 110.0:
			var w = rng.randf_range(4.5, 9.0)
			var h = [rng.randf_range(16.0, 34.0) * 0.5, rng.randf_range(12.0, 28.0) * 0.5, rng.randf_range(8.0, 22.0) * 0.5, rng.randf_range(5.0, 14.0) * 0.6][row]
			var vr = rng.randf()
			if row <= 1:
				if vr < 0.12: h *= 2.1
				elif vr < 0.35: h *= 1.5
				elif vr < 0.5: h *= 0.7
			elif row == 2 and vr < 0.2:
				h *= 1.6
			h *= 0.82  # UI pass A: lower the skyline toward the mockup (no rng change)
			if sgn < 0.0:
				h *= 0.7  # UI pass: more visible sky gradient over the far rows
			if sgn < 0.0 and x > -16.0 and x < 34.0:
				h *= 0.35  # UI pass D141: a low gap in the far skyline so the sun shows over it
			var skip = false
			for hx in _hero_x_ranges(sgn, row):
				if x < hx[1] and x + w > hx[0]:
					skip = true
					break
			if not skip:
				_building(x, z, w, h, row, sgn)
			x += w + rng.randf_range(0.3, 1.6)
	# Manhattan heroes: Empire State style + Chrysler crown + WTC needle + pencil towers
	if sgn < 0.0:
		_hero_empire(-32.0, 66.0, sgn)
		_hero_chrysler(18.0, 66.0, sgn)
		_hero_wtc(48.0, 68.0, sgn)
		_hero_pencil(-55.0, 62.0, sgn, rng.randf_range(42.0, 52.0))
		_hero_pencil(66.0, 60.0, sgn, rng.randf_range(38.0, 48.0))
		_billboards(-6.0, 33.0, sgn)
	else:
		_hero_wtc(-16.0, 66.0, sgn)
		_hero_chrysler(34.0, 64.0, sgn)
		_hero_pencil(58.0, 62.0, sgn, rng.randf_range(40.0, 50.0))
	_street_glow(sgn)
	_build_traffic(sgn)
	if sgn < 0.0:
		for sx in [-30.0, 30.0]:
			var h = rng.randf_range(5.0, 7.0)
			add_box(self, Vector3(8, h, 10), Vector3(sx, h / 2.0, -10), COL.skyline_near)

func fract2(f: float) -> float:
	return f - floor(f)

func make_roof_texture() -> ImageTexture:
	var w = 512
	var h = 512
	var data = PackedByteArray()
	data.resize(w * h * 4)
	var scale = float(w) / 44.0
	for y in range(h):
		for x in range(w):
			var i = (y * w + x) * 4
			var wx = x / scale - 22.0
			var wz = y / scale - 22.0
			var n = fract2(sin(x * 12.9898 + y * 78.233) * 43758.5453)
			var g = 0.90 + 0.18 * n
			var r = COL.roof.r * g
			var gg = COL.roof.g * g
			var b = COL.roof.b * g
			# worn concrete: soft blotches, slab seams, hairline cracks, stains
			var bl = 0.5 + 0.25 * sin(wx * 0.37 + sin(wz * 0.23) * 2.0) + 0.25 * sin(wz * 0.51 - wx * 0.19 + 1.3)
			var tone = 0.88 + 0.16 * bl
			r *= tone
			gg *= tone
			b *= tone
			var seam = abs(fmod(wx + 22.0, 5.5) - 2.75) > 2.68 or abs(fmod(wz + 22.0, 5.5) - 2.75) > 2.68
			if seam:
				r *= 0.80
				gg *= 0.80
				b *= 0.80
			var cr = abs(sin(wx * 1.1 + sin(wz * 0.8 + 1.0) * 2.4 + wz * 0.35))
			if cr < 0.035 and bl > 0.35:
				r *= 0.62
				gg *= 0.62
				b *= 0.64
			var st = sin(wx * 0.8 + 2.0) * sin(wz * 0.6 - 1.0)
			if st > 0.8:
				r *= 0.86
				gg *= 0.84
				b *= 0.82
			# worn concrete pitch strip between the two stump ends, lighter than the brick floor
			if abs(wx) < 1.55 and wz > -8.4 and wz < 8.8:
				var edge = clamp((1.55 - abs(wx)) / 0.35, 0.0, 1.0)
				var wear = 0.5 + 0.5 * sin(wz * 1.7 + wx * 3.0) * sin(wz * 0.43)
				var sr = 0.70 + 0.10 * wear + 0.05 * n
				var sg = 0.62 + 0.09 * wear + 0.05 * n
				var sb = 0.50 + 0.07 * wear + 0.05 * n
				r = lerp(r, sr, edge * 0.85)
				gg = lerp(gg, sg, edge * 0.85)
				b = lerp(b, sb, edge * 0.85)
			# UI pass B46: worn patches at both creases and the good-length spot, dusty edge scuffs
			if abs(wx) < 1.2 and wz > -8.4 and wz < 8.8:
				var crz = max(exp(-pow((wz - 6.2) / 1.1, 2.0)), exp(-pow((wz + 6.6) / 1.1, 2.0)))
				var gl = exp(-pow((wz - 1.2) / 0.9, 2.0)) * 0.7
				var sc = clamp(crz * 0.9 + gl, 0.0, 1.0) * (0.55 + 0.45 * n) * clamp((1.2 - abs(wx)) / 0.5, 0.0, 1.0)
				r = lerp(r, r * 0.74, sc * 0.6)
				gg = lerp(gg, gg * 0.72, sc * 0.6)
				b = lerp(b, b * 0.70, sc * 0.6)
			# faded painted ring and scuff arcs around the pitch
			var pd = Vector2(wx, wz - FIELD_RING_CENTER_Z).length()
			if abs(pd - FIELD_RING_RADIUS) < FIELD_RING_HALF_PAINT and n > 0.40:
				r = lerp(r, 0.94, 0.55)
				gg = lerp(gg, 0.89, 0.55)
				b = lerp(b, 0.80, 0.55)
			if abs(pd - 4.2) < 0.08 and n > 0.62:
				r *= 0.82
				gg *= 0.82
				b *= 0.84
			var chalk = false
			if abs(abs(wx) - 1.55) < 0.07 and wz > -8.0 and wz < 8.4: chalk = true
			if abs(wz - 5.4) < 0.10 and abs(wx) < 1.8: chalk = true
			if abs(wz - 8.0) < 0.08 and abs(wx) < 1.2: chalk = true
			if abs(wx - 1.3) < 0.08 and wz > 5.4 and wz < 8.6: chalk = true
			if abs(wx + 1.3) < 0.08 and wz > 5.4 and wz < 8.6: chalk = true
			if abs(wz + 7.8) < 0.10 and abs(wx) < 1.8: chalk = true
			if abs(wz + 13.8) < 0.06 and abs(wx) < 0.55: chalk = true  # #130: bowler's run-up mark
			if abs(abs(wx) - 0.55) < 0.05 and wz > -13.95 and wz < -13.65: chalk = true  # #130: mark end ticks
			if chalk:
				var cw = 0.55 + 0.30 * n
				r = lerp(r, 0.93, cw)
				gg = lerp(gg, 0.90, cw)
				b = lerp(b, 0.85, cw)
			data[i] = int(clamp(r * 255.0, 0, 255))
			data[i + 1] = int(clamp(gg * 255.0, 0, 255))
			data[i + 2] = int(clamp(b * 255.0, 0, 255))
			data[i + 3] = 255
	var img = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func build_roof():
	var mi = MeshInstance3D.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(44, 44)
	mi.mesh = pm
	var m = StandardMaterial3D.new()
	m.albedo_texture = make_roof_texture()
	m.roughness = 0.95
	mi.material_override = m
	roof_mat = m
	nyc_roof_plane = mi
	add_child(mi)
	var legacy_wall_at := get_child_count()
	# UI pass: pale cap stone on top of the parapet, like the mockup wall
	for cp in [[Vector3(43.4, 0.14, 1.3), Vector3(0, PARAPET_H + 0.07, -ROOF_HALF - 0.5)], [Vector3(43.4, 0.14, 1.3), Vector3(0, PARAPET_H + 0.07, ROOF_HALF + 0.5)], [Vector3(1.3, 0.14, 43.4), Vector3(-ROOF_HALF - 0.5, PARAPET_H + 0.07, 0)], [Vector3(1.3, 0.14, 43.4), Vector3(ROOF_HALF + 0.5, PARAPET_H + 0.07, 0)]]:
		parapet_nodes.append(add_box(self, cp[0], cp[1], Color(0.78, 0.74, 0.68)))
	parapet_nodes.append(add_box(self, Vector3(43, PARAPET_H, 1), Vector3(0, PARAPET_H / 2.0, -ROOF_HALF - 0.5), COL.parapet))
	parapet_nodes.append(add_box(self, Vector3(43, PARAPET_H, 1), Vector3(0, PARAPET_H / 2.0, ROOF_HALF + 0.5), COL.parapet))
	parapet_nodes.append(add_box(self, Vector3(1, PARAPET_H, 43), Vector3(-ROOF_HALF - 0.5, PARAPET_H / 2.0, 0), COL.parapet))
	parapet_nodes.append(add_box(self, Vector3(1, PARAPET_H, 43), Vector3(ROOF_HALF + 0.5, PARAPET_H / 2.0, 0), COL.parapet))
	# lighter cap strip on top of each wall
	var capc = Color(0.80, 0.76, 0.70)
	add_box(self, Vector3(44, 0.12, 1.25), Vector3(0, PARAPET_H + 0.06, -ROOF_HALF - 0.5), capc)
	add_box(self, Vector3(44, 0.12, 1.25), Vector3(0, PARAPET_H + 0.06, ROOF_HALF + 0.5), capc)
	add_box(self, Vector3(1.25, 0.12, 44), Vector3(-ROOF_HALF - 0.5, PARAPET_H + 0.06, 0), capc)
	add_box(self, Vector3(1.25, 0.12, 44), Vector3(ROOF_HALF + 0.5, PARAPET_H + 0.06, 0), capc)
	for i in range(legacy_wall_at,get_child_count()):
		var old := get_child(i) as Node3D
		if old: nyc_old_roof.append(old)
	# big leafy plants in terracotta pots at the back wall corners and mid
	for px in [-17.5, -9.0, 9.5, 17.5]:
		var pp = Vector3(px, 0, -ROOF_HALF + 1.3)
		add_cyl(self, 0.55, 0.9, pp + Vector3(0, 0.45, 0), Color(0.72, 0.38, 0.24))
		add_cyl(self, 0.60, 0.12, pp + Vector3(0, 0.92, 0), Color(0.66, 0.34, 0.22))
		for j in range(9):
			var a = j * 0.7 + px
			var lp = pp + Vector3(cos(a) * 0.45, 1.3 + (j % 3) * 0.32, sin(a) * 0.4)
			var lf = add_sphere(self, 0.42, lp, Color(0.20 + 0.08 * (j % 3), 0.46 + 0.06 * (j % 2), 0.22), true)
			lf.scale = Vector3(1.0, 1.5, 0.55)
			lf.rotation = Vector3(0, a, 0.5 * cos(a))

var stump_sets := {}

func build_stumps(base: Vector3):
	var parts: Array = []
	for dx in [-0.20, 0.0, 0.20]:
		parts.append(add_cyl(self, 0.065, 0.85, base + Vector3(dx, 0.425, 0), Color(0.80, 0.62, 0.40)))
	parts.append(add_box(self, Vector3(0.16, 0.04, 0.05), base + Vector3(-0.09, 0.87, 0), COL.wood))
	parts.append(add_box(self, Vector3(0.16, 0.04, 0.05), base + Vector3(0.09, 0.87, 0), COL.wood))
	var homes: Array = []
	for pn in parts:
		homes.append(pn.transform)
	stump_sets[base.z] = [parts, homes]

# stumps and bails fly apart; away = direction the ball was travelling
func break_stumps(zkey: float, away: Vector3):
	if not stump_sets.has(zkey):
		return
	dust_puff(Vector3(0, 0.2, zkey))  # wicket explosion dust (#68)
	var parts: Array = stump_sets[zkey][0]
	# #119: the stumps flash white for a beat on the hit before they scatter
	for pn in parts:
		var m0 = pn.material_override
		if m0:
			m0.emission_enabled = true
			m0.emission = Color(1.0, 0.95, 0.75)
			m0.emission_energy_multiplier = 2.5
			create_tween().tween_property(m0, "emission_energy_multiplier", 0.0, 0.4)
	for i in range(parts.size()):
		var pn: Node3D = parts[i]
		var bail = i >= 3
		var v = away * rng.randf_range(2.0, 4.0) + Vector3(rng.randf_range(-1.2, 1.2), 0.0, rng.randf_range(-0.5, 0.5))
		var up = rng.randf_range(2.2, 3.4) if bail else rng.randf_range(0.4, 1.2)
		var tw = create_tween().set_parallel(true)
		var t = 0.8
		tw.tween_property(pn, "position:x", pn.position.x + v.x * t, t)
		tw.tween_property(pn, "position:z", pn.position.z + v.z * t, t)
		var ty = create_tween()
		ty.tween_property(pn, "position:y", pn.position.y + up * 0.5, t * 0.4).set_ease(Tween.EASE_OUT)
		ty.tween_property(pn, "position:y", 0.05, t * 0.6).set_ease(Tween.EASE_IN)
		tw.tween_property(pn, "rotation:x", rng.randf_range(-3.0, 3.0), t)
		tw.tween_property(pn, "rotation:z", rng.randf_range(-3.0, 3.0), t)

func restore_stumps():
	for k in stump_sets.keys():
		var parts: Array = stump_sets[k][0]
		var homes: Array = stump_sets[k][1]
		for i in range(parts.size()):
			parts[i].transform = homes[i]

func build_props():
	IronzeeArt.place(self,"01","IronzeeWaterTank",Vector3(-26,0,-16),Vector3(2.14,1.95,2.14),28.0,true)
	var p1 = Vector3(9, 0, -16)
	var p2 = Vector3(16, 0, -16)
	add_cyl(self, 0.07, 2.5, p1 + Vector3(0, 1.25, 0), COL.plum)
	add_cyl(self, 0.07, 2.5, p2 + Vector3(0, 1.25, 0), COL.plum)
	add_box(self, Vector3(7.0, 0.03, 0.03), Vector3(12.5, 2.45, -16), COL.cream)
	var ccols = [COL.teal, COL.cream, COL.rust, COL.plum]
	for i in range(4):
		var cl = add_box(self, Vector3(0.9, 1.0, 0.04), Vector3(10.2 + i * 1.6, 1.9, -16), ccols[i])
		cloths.append(cl)
	for pp in [Vector3(16, 0, -8), Vector3(-16, 0, 6), Vector3(17, 0, 6), Vector3(-10, 0, 17)]:
		add_cyl(self, 0.45, 0.55, pp + Vector3(0, 0.28, 0), COL.rust)
		add_sphere(self, 0.62, pp + Vector3(0, 1.0, 0), COL.green)
	# #257: a bedsheet sight screen on a frame at the far end, so the bowler
	# reads against a plain backdrop; dragged sideways at each over break
	var ss = Node3D.new()
	ss.position = Vector3(1.8, 0, -17.6)
	add_child(ss)
	add_cyl(ss, 0.06, 2.6, Vector3(-1.8, 1.3, 0), COL.plum)
	add_cyl(ss, 0.06, 2.6, Vector3(1.8, 1.3, 0), COL.plum)
	add_box(ss, Vector3(3.8, 2.4, 0.06), Vector3(0, 1.45, 0), Color(0.94, 0.92, 0.86))
	add_box(ss, Vector3(3.9, 0.08, 0.08), Vector3(0, 2.68, 0), COL.wood)
	sight_screen = ss
	var ch = Node3D.new()
	ch.position = Vector3(-6, 0, 15.5)
	ch.rotation_degrees.y = 35
	add_child(ch)
	add_box(ch, Vector3(0.9, 0.08, 0.9), Vector3(0, 0.55, 0), COL.cream)
	add_box(ch, Vector3(0.9, 0.9, 0.08), Vector3(0, 1.0, -0.42), COL.cream)
	for dx in [-0.38, 0.38]:
		for dz in [-0.38, 0.38]:
			add_box(ch, Vector3(0.07, 0.55, 0.07), Vector3(dx, 0.27, dz), COL.cream)
	var cp = Node3D.new()
	cp.position = Vector3(-12.5, 0, 11)
	cp.rotation_degrees.y = -20
	add_child(cp)
	add_box(cp, Vector3(2.3, 0.12, 1.3), Vector3(0, 0.5, 0), COL.wood)
	for dx in [-1.0, 1.0]:
		for dz in [-0.5, 0.5]:
			add_box(cp, Vector3(0.1, 0.5, 0.1), Vector3(dx, 0.25, dz), COL.plum)
	add_cyl(self, 0.05, 3.4, Vector3(14, 1.7, -18), COL.plum)
	add_box(self, Vector3(1.1, 0.05, 0.05), Vector3(14, 3.1, -18), COL.plum)
	add_box(self, Vector3(0.8, 0.05, 0.05), Vector3(14, 2.7, -18), COL.plum)
	var dish = add_sphere(self, 0.8, Vector3(-18, 1.6, -6), COL.cream)
	dish.scale = Vector3(1, 0.45, 1)
	dish.rotation_degrees.z = 30
	add_cyl(self, 0.08, 1.6, Vector3(-18, 0.8, -6), COL.plum)
	for i in range(4):
		var pg = Node3D.new()
		pg.position = Vector3(ROOF_HALF + 0.5, PARAPET_H + 0.12, -2.0 + i * 1.8)
		var body = add_sphere(pg, 0.14, Vector3.ZERO, Color(0.55, 0.50, 0.58))
		body.scale = Vector3(1, 0.85, 1.25)
		add_sphere(pg, 0.08, Vector3(0, 0.12, 0.12), Color(0.45, 0.42, 0.52))
		add_child(pg)
		pigeons.append(pg)
	for i in range(5):
		var q = MeshInstance3D.new()
		var qm = QuadMesh.new()
		qm.size = Vector2(rng.randf_range(8, 16), rng.randf_range(2.5, 4.5))
		q.mesh = qm
		q.material_override = mat(Color(1.0, 0.80, 0.72), false, true, 0.55)
		q.position = Vector3(rng.randf_range(-50, 50), rng.randf_range(16, 30), -60)
		add_child(q)
		q.visible = false  # the sky shader paints the clouds now
		clouds.append(q)

const Chars = preload("res://scripts/chars.gd")
var use_chars = true

func build_kid(shirt: Color, cap: bool) -> Node3D:
	if use_chars:
		var ck = Chars.make(cap)
		if ck:
			ck.set_meta("shirt0", shirt)
			return ck
	return build_kid_old(shirt, cap)

func build_kid_old(shirt: Color, cap: bool) -> Node3D:
	var k = Node3D.new()
	k.set_meta("shoes", [add_box(k, Vector3(0.17, 0.08, 0.28), Vector3(-0.11, 0.04, 0.04), Color(0.96, 0.96, 0.94)), add_box(k, Vector3(0.17, 0.08, 0.28), Vector3(0.11, 0.04, 0.04), Color(0.96, 0.96, 0.94))])
	k.set_meta("stripes", [add_box(k, Vector3(0.03, 0.46, 0.155), Vector3(-0.19, 0.27, 0), Color(1, 0.85, 0.3)), add_box(k, Vector3(0.03, 0.46, 0.155), Vector3(0.19, 0.27, 0), Color(1, 0.85, 0.3))])
	k.set_meta("pants", [add_box(k, Vector3(0.15, 0.5, 0.15), Vector3(-0.11, 0.25, 0), COL.pants), add_box(k, Vector3(0.15, 0.5, 0.15), Vector3(0.11, 0.25, 0), COL.pants)])
	var cm = CapsuleMesh.new()
	cm.radius = 0.26
	cm.height = 0.95
	var torso = MeshInstance3D.new()
	torso.mesh = cm
	torso.material_override = mat(shirt)
	k.set_meta("torso", torso)
	var badge = add_sphere(k, 0.1, Vector3(0, 1.0, 0.2), Color(1, 0.8, 0.25))
	badge.scale = Vector3(1, 1, 0.3)
	k.set_meta("badge", badge)
	var collar = add_box(k, Vector3(0.36, 0.07, 0.3), Vector3(0, 1.28, 0), Color(0.96, 0.92, 0.82))
	k.set_meta("collar", collar)
	torso.position = Vector3(0, 0.85, 0)
	k.add_child(torso)
	add_box(k, Vector3(0.11, 0.42, 0.11), Vector3(-0.36, 0.88, 0), COL.skin)
	add_box(k, Vector3(0.11, 0.42, 0.11), Vector3(0.36, 0.88, 0), COL.skin)
	add_sphere(k, 0.21, Vector3(0, 1.42, 0), COL.skin)
	for ex in [-0.075, 0.075]:
		add_sphere(k, 0.028, Vector3(ex, 1.45, 0.185), Color(0.08, 0.05, 0.05))
	add_box(k, Vector3(0.09, 0.02, 0.02), Vector3(0, 1.36, 0.2), Color(0.45, 0.2, 0.18))
	if not cap:
		var hair = add_sphere(k, 0.225, Vector3(0, 1.50, -0.02), Color(0.10, 0.07, 0.06))
		hair.scale = Vector3(1, 0.7, 1)
	if cap:
		var c = add_sphere(k, 0.22, Vector3(0, 1.50, 0), Color(0.12, 0.17, 0.30))
		c.scale = Vector3(1, 0.55, 1)
		k.set_meta("cap", c)
	k.scale = Vector3(1.35, 1.35, 1.35)
	return k

func label(text: String, size: int, color: Color, parent: Control) -> Label:
	var l = Label.new()
	l.text = text
	if font: l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.20))
	l.add_theme_constant_override("outline_size", max(4, size / 6))
	parent.add_child(l)
	return l

func pill(parent: Control) -> PanelContainer:
	var p = PanelContainer.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.10, 0.22, 0.78)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p

func build_hud():
	var layer = CanvasLayer.new()
	add_child(layer)
	var root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var sp = pill(root)
	sp.position = Vector2(12, 10)
	var vb = HBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	sp.add_child(vb)
	label("ROOFTOP XI", 22, COL.cream, vb)
	var tab = PanelContainer.new()
	var tsb0 = StyleBoxFlat.new()
	tsb0.bg_color = COL.teal
	tsb0.set_corner_radius_all(8)
	tsb0.content_margin_left = 12
	tsb0.content_margin_right = 12
	tab.add_theme_stylebox_override("panel", tsb0)
	vb.add_child(tab)
	hud_score = label("0/0", 26, Color.WHITE, tab)
	hud_target = label("0.0 ov", 18, COL.cream, vb)
	# top-right badges (static placeholders, no real multiplayer yet)
	var badge = pill(root)
	badge.position = Vector2(560, 14)
	var bh = HBoxContainer.new()
	bh.add_theme_constant_override("separation", 12)
	badge.add_child(bh)
	label("LIVE", 16, COL.red, bh)
	label("3 PLAYERS", 14, COL.cream, bh)
	label("48 ms", 14, COL.green, bh)
	var plist = VBoxContainer.new()
	plist.position = Vector2(14, 78)
	root.add_child(plist)
	for nm in ["Aarav (You)", "Kabir", "Rehan"]:
		var lp = label(nm, 15, COL.cream, plist)
		lp.add_theme_constant_override("outline_size", 5)
	# shot timing bar (decorative until wired to the swing)
	var tb = TextureRect.new()
	var gr = Gradient.new()
	gr.colors = PackedColorArray([Color(0.8, 0.2, 0.15), Color(0.95, 0.8, 0.2), Color(0.25, 0.75, 0.35), Color(0.95, 0.8, 0.2), Color(0.8, 0.2, 0.15)])
	gr.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	var gt = GradientTexture2D.new()
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	tb.texture = gt
	tb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tb.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tb.position = Vector2(-130, -78)
	tb.size = Vector2(260, 12)
	root.add_child(tb)
	tb_marker = ColorRect.new()
	tb_marker.color = Color.WHITE
	tb_marker.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tb_marker.size = Vector2(5, 22)
	tb_marker.position = Vector2(-2, -83)
	tb_marker.modulate.a = 0.35
	root.add_child(tb_marker)
	var tl = label("SHOT TIMING", 12, COL.cream, root)
	tl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tl.position = Vector2(-48, -64)
	var pb = Button.new()
	pb.text = "II"
	if font: pb.add_theme_font_override("font", font)
	pb.add_theme_font_size_override("font_size", 20)
	pb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pb.position = Vector2(-60, 12)
	pb.size = Vector2(44, 40)
	pb.pressed.connect(_on_pause)
	root.add_child(pb)
	hud_callout = label("", 52, COL.gold, root)
	hud_callout.position = Vector2(237, 70)
	hud_callout.size = Vector2(380, 84)
	hud_callout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_callout.modulate.a = 0.0
	hud_timing = label("", 20, COL.cream, root)
	hud_timing.position = Vector2(187, 150)
	hud_timing.size = Vector2(480, 40)
	hud_timing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_timing.modulate.a = 0.0
	flash_rect = ColorRect.new()
	flash_rect.color = COL.gold
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.modulate.a = 0.0
	root.add_child(flash_rect)
	root.move_child(flash_rect, 0)
	field_bark = label("",15,COL.cream,root)
	field_bark.position = Vector2(673,145)
	field_bark.size = Vector2(178,28)
	field_bark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	field_bark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field_bark.hide()
	chase_ticker = label("", 22, COL.cream, root)
	chase_ticker.position = Vector2(187, 215)
	chase_ticker.size = Vector2(480, 40)
	chase_ticker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chase_ticker.visible = false
	var aim_box = HBoxContainer.new()
	aim_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	aim_box.position = Vector2(-120, -44)
	aim_box.add_theme_constant_override("separation", 14)
	root.add_child(aim_box)
	for t in ["<<", "<", "^", ">", ">>"]:
		var a = label(t, 24, Color(1, 1, 1, 0.35), aim_box)
		hud_aim.append(a)
	hud_aim[aim_idx].add_theme_color_override("font_color", COL.gold)
	var sb2 = Button.new()
	sb2.text = "SWING"
	if font: sb2.add_theme_font_override("font", font)
	sb2.add_theme_font_size_override("font_size", 22)
	sb2.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	sb2.position = Vector2(-150, -110)
	sb2.size = Vector2(130, 76)
	sb2.pressed.connect(_on_swing)
	sb2.button_down.connect(func(): charge_start = Time.get_ticks_msec())
	root.add_child(sb2)
	btn_loft = Button.new()
	btn_loft.text = "LOFT"
	if font: btn_loft.add_theme_font_override("font", font)
	btn_loft.add_theme_font_size_override("font_size", 18)
	btn_loft.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn_loft.position = Vector2(20, -100)
	btn_loft.size = Vector2(100, 60)
	btn_loft.toggle_mode = true
	btn_loft.toggled.connect(func(on): loft = on)
	root.add_child(btn_loft)
	title_panel = PanelContainer.new()
	var tsb = StyleBoxFlat.new()
	tsb.bg_color = Color(0.14, 0.08, 0.20, 0.72)
	title_panel.add_theme_stylebox_override("panel", tsb)
	title_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title_panel)
	var tv = VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 18)
	title_panel.add_child(tv)
	var t1 = label("ROOFTOP XI", 64, COL.gold, tv)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t1.add_theme_color_override("font_shadow_color", Color(0.1, 0.05, 0.02, 0.9))
	t1.add_theme_constant_override("shadow_offset_x", 4)
	t1.add_theme_constant_override("shadow_offset_y", 5)
	t1.add_theme_color_override("font_outline_color", Color(0.35, 0.18, 0.05, 1.0))
	t1.add_theme_constant_override("outline_size", 10)
	var t2 = label("street cricket at sunset", 22, COL.cream, tv)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var t3 = label("TAP TO PLAY", 30, COL.teal, tv)
	t3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t3.resized.connect(func(): t3.pivot_offset = t3.size / 2.0)
	var tpulse = create_tween().set_loops()
	tpulse.tween_property(t3, "scale", Vector2(1.09, 1.09), 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tpulse.tween_property(t3, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var t4 = label("v0.1 preview build", 14, Color(1, 1, 1, 0.5), tv)
	t4.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_panel = PanelContainer.new()
	var rsb = StyleBoxFlat.new()
	rsb.bg_color = Color(0.14, 0.08, 0.20, 0.85)
	rsb.set_corner_radius_all(14)
	rsb.border_color = Color(0.97, 0.92, 0.80, 0.6)
	rsb.set_border_width_all(3)
	result_panel.add_theme_stylebox_override("panel", rsb)
	result_panel.set_anchors_preset(Control.PRESET_CENTER)
	result_panel.position = Vector2(-200, -190)
	result_panel.size = Vector2(400, 380)
	result_panel.visible = false
	root.add_child(result_panel)
	var rv = VBoxContainer.new()
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_theme_constant_override("separation", 14)
	result_panel.add_child(rv)
	result_title = label("VICTORY!", 44, COL.gold, rv)
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_lines = label("", 20, COL.cream, rv)
	result_lines.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_stats = label("", 14, COL.teal, rv)
	result_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rb = Button.new()
	rb.text = "REMATCH"
	if font: rb.add_theme_font_override("font", font)
	rb.add_theme_font_size_override("font_size", 24)
	rb.custom_minimum_size = Vector2(220, 56)
	rb.pressed.connect(_on_rematch)
	rv.add_child(rb)
	pause_panel = PanelContainer.new()
	var psb = StyleBoxFlat.new()
	psb.bg_color = Color(0.14, 0.08, 0.20, 0.85)
	psb.set_corner_radius_all(14)
	psb.border_color = Color(0.97, 0.92, 0.80, 0.6)
	psb.set_border_width_all(3)
	pause_panel.add_theme_stylebox_override("panel", psb)
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.position = Vector2(-170, -150)
	pause_panel.size = Vector2(340, 300)
	pause_panel.visible = false
	root.add_child(pause_panel)
	var pv = VBoxContainer.new()
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_theme_constant_override("separation", 14)
	pause_panel.add_child(pv)
	var pl = label("PAUSED", 36, COL.gold, pv)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_score = label("", 18, COL.cream, pv)
	pause_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var prb = Button.new()
	prb.text = "RESUME"
	if font: prb.add_theme_font_override("font", font)
	prb.add_theme_font_size_override("font_size", 22)
	prb.custom_minimum_size = Vector2(200, 50)
	prb.pressed.connect(_on_pause)
	pv.add_child(prb)
	var prst = Button.new()
	prst.text = "RESTART"
	if font: prst.add_theme_font_override("font", font)
	prst.add_theme_font_size_override("font_size", 22)
	prst.custom_minimum_size = Vector2(200, 50)
	prst.pressed.connect(func():
		pause_panel.visible = false
		state = prev_state
		sfx("tap", -10.0)
		flow.hide_hud()
		flow.open_setup()
	)
	pv.add_child(prst)
	swipe_line = Line2D.new()
	swipe_line.width = 7.0
	swipe_line.default_color = Color(0.98, 0.78, 0.30, 0.85)
	swipe_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	swipe_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	swipe_line.visible = false
	root.add_child(swipe_line)
	ui_root = root

func start_match_practice_ui():
	practice_test = true
	start_match()

func start_match():
	# test/auto entry: skips the setup and toss screens
	title_panel.visible = false
	if practice_test:
		flow.mode = "practice"
		flow.begin_practice()
		return
	if challenge_test:
		start_bowl_challenge()
		if stale_test:
			get_tree().create_timer(4.0).timeout.connect(func():
				flow.force_defaults(true)
				flow.launch_match())
		return
	flow.force_defaults(not bowl_first_test)
	if twop_test: flow.mode = "two_p"
	if super_test:
		flow.start_super_over()
		return
	flow.launch_match()

# ---- FLOW SECTION hooks: one innings of the user's batting starts here ----
func begin_innings():
	if bowl != null:
		bowl.abort_if_stuck()
	waiting_for_guard = false
	if stance_return and stance_return.is_valid():
		stance_return.kill()
	if practice_targets:
		practice_targets.visible = flow.mode == "practice"
	# weather (#15): one condition per match, picked as the first innings starts
	ph.wx_grip = 1.0
	ph.wx_swing = 1.0
	ph.wx_turn = 1.0
	weather_name = "CALM" if force_calm_weather else ["DEW", "WIND", "DRY", "CALM"][rng.randi_range(0, 3)]
	match weather_name:
		"DEW": ph.wx_grip = 0.9
		"WIND": ph.wx_swing = 1.7
		"DRY": ph.wx_turn = 1.3
	if weather_name != "CALM":
		var note = {"DEW": "DEW - BALL SKIDS ON", "WIND": "WIND - SWING ABOUT", "DRY": "DRY - TURNING PITCH"}[weather_name]
		show_callout("WEATHER: " + note, COL.teal)
	if daily_on:
		apply_daily()
	meta.apply_volumes()
	if season_label != "" and not force_calm_weather:
		show_callout("SEASON: " + season_label, COL.teal)
	venue_i = (venue_i + 1) % VENUES.size()  # #161
	apply_venue()
	if nyc_first_innings:
		nyc_first_innings = false
	else:
		skyline_i = (skyline_i + 1) % skyline_groups.size()  # keep existing city rotation after the NYC opener
	for i2 in range(skyline_groups.size()):
		skyline_groups[i2].visible = i2 == skyline_i
	_apply_nyc_look()
	if VENUES[venue_i] != "home" or skyline_i != 1:
		show_callout("VENUE: " + VENUE_NAMES[VENUES[venue_i]] + " - " + SKY_NAMES[skyline_i], COL.teal)
	cam_rig.reset()
	meta.on_innings_start()
	ex.reset_card()
	ex.reset_summary()
	match_card = MatchCard.new(SQUAD_YOU,SQUAD_OPP)
	nonstriker.show()
	ex.apply_field()
	batting_field_base = fielder_home.duplicate()
	keeper_over = -1
	over_deliveries.clear()
	consult_next = false
	consult_time = 0.0
	trial_pending = meta.trial_ball and flow.mode != "practice" and not flow.super_over
	ball_scuff = 0.0
	replace_lost_ball = false
	ball_look()
	trial_live = false
	last_trial = false
	pp_active = false
	review_used = false
	free_hit = false
	flow.set_free_hit(false)
	title_panel.visible = false
	result_panel.visible = false
	runs = 0
	partnership_runs = 0
	wickets = 0
	if batter_guard:
		batter_guard.hide()
	balls = 0
	target = 0
	result_printed = false
	st_perfect = 0
	st_sixes = 0
	st_fours = 0
	st_best_dist = 0.0
	chase_ticker.visible = false
	update_score_hud()
	flow.update_target_hud()
	state = BETWEEN
	between_t = .76 if flow.mode == "practice" else -2.0
	if flow.mode != "practice": cam_rig.establish()  # #188
	print("[match] start")

func _on_rematch():
	if not flow.cup_match.is_empty():
		flow.hide_hud()
		ui.open_tournament()
		return
	if flow.mode == "practice" and not flow.trainer_shot.is_empty():
		ui.exit_practice()
		return
	result_panel.visible = false
	flow.hide_hud()
	flow.open_setup()

func _on_pause():
	_cancel_bat_pointers()
	if state == TITLE or state == RESULT or state == FLOWMENU:
		return
	if state == PAUSED:
		state = prev_state
		pause_panel.visible = false
	else:
		prev_state = state
		state = PAUSED
		pause_score.text = "%s %d/%d (%s)" % [ui.match_team_name(), runs, wickets, over_text(balls)]
		if pause_overs != null:
			pause_overs.text = ex.overs_ticker_text()  # #166
		if bowl.active:
			pause_score.text = "%s %d/%d (%s)" % [ui.match_team_name(true),bowl.r_runs,bowl.r_wkts,over_text(bowl.r_balls)]
			if bowl.target > 0: pause_score.text += "\n" + flow.required_text(bowl.target-bowl.r_runs,TOTAL_BALLS-bowl.r_balls)
		elif flow.chasing:
			pause_score.text += "\n" + flow.required_text(flow.chase_target-runs,TOTAL_BALLS-balls)
		pause_panel.visible = true
		sfx("tap", -10.0)

func over_text(b: int) -> String:
	return "%d.%d ov" % [b / 6, b % 6]

# ---- 6-a-side squads: same size both teams, with roles ----
const SQUAD_SIZE = 6
const SQUAD_YOU = ["AARAV (YOU)", "KABIR", "REHAN", "DEV", "IMRAN", "NEEL"]
const SQUAD_OPP = ["SUNNY", "ROCKY", "BUNTY", "PAPPU", "CHINTU", "GUDDU"]
# fielding roles for a squad of 6: bowler, keeper, 4 fielders (the 2 batters are the other team's)
const SQUAD_ROLES = ["BOWLER", "KEEPER", "FIELDER", "FIELDER", "FIELDER", "FIELDER"]

const MatchCard = preload("res://scripts/match_card.gd")
var match_card: RefCounted
var first_card: RefCounted

func batter_swap_ids():
	if match_card: match_card.swap()

func squad_batting_you() -> bool:
	return not (chase_ticker != null and chase_ticker.visible)

func squad_refresh():
	if ui == null or not ui.has_method("squad_update"):
		return
	var you = squad_batting_you()
	var outs = wickets if you else ai_wickets
	var active_card: RefCounted = match_card if you else (bowl.card if bowl and bowl.active else null)
	# story sessions carry an 11-name real card; the lineup strip must follow
	# the card's names, not the 6-name squad constants (same values normally)
	ui.squad_update(active_card.names if active_card else (SQUAD_YOU if you else SQUAD_OPP), outs, you, active_card)

func update_score_hud():
	squad_refresh()
	hud_score.text = "%d/%d" % [runs, wickets]
	hud_target.text = over_text(balls)
	if flow: flow.update_target_hud()

var catcher: Node3D = null
var bowled_test = false
var catch_test = false
var perf_test = false
var keeper_test = false
var catch_hand := Vector3.ZERO
var catch_hold := 0.0
var catch_hb: Node3D = null
var keeper_home := Vector3.ZERO

# full-body horizontal dive, ball in both hands, dust, short slow-mo and a closer side camera
func catch_cinematic(f: Node3D):
	if randi() % 5 < 2:
		spawn_call(f, "MINE!")
	catcher = f
	var fwd = Vector3(ball_vel.x, 0, ball_vel.z)
	if fwd.length() < 0.1:
		fwd = Vector3(0, 0, -1)
	fwd = fwd.normalized()
	f.rotation = Vector3(0, atan2(fwd.x, fwd.z), 0)
	var take := Vector3(ball_pos.x - fwd.x * 1.3, 0, ball_pos.z - fwd.z * 1.3)
	f.position = legal_field_spot(take, f.position) if f in fielders else take
	# pick the catch from the ball path (#31): high = jump, low = slide, else dive
	var cclip = "dive"
	if ball_pos.y > 1.7:
		cclip = "jump"
	elif ball_pos.y < 0.9:
		cclip = "slide"
	Chars.play(f, cclip, 1.0)
	var hand = Vector3(f.position.x + fwd.x * 2.4, 0.7, f.position.z + fwd.z * 2.4)
	catch_hand = hand
	catch_hold = 1.8
	var hb = f.get_meta("model").get_meta("hand_ball") if f.has_meta("teen") else null
	catch_hb = hb
	if hb:
		hb.visible = true
	spawn_dust(Vector3(f.position.x + fwd.x * 0.8, 0.1, f.position.z + fwd.z * 0.8), fwd)
	cam_rig.catch_cut(f.position + fwd * 0.8, fwd)
	var seq = balls
	await get_tree().create_timer(1.5, true, false, true).timeout
	if catcher == f and seq == balls:
		Chars.play(f, "celebrate", 1.0)

func spawn_dust(pos: Vector3, dir: Vector3):
	var pt = CPUParticles3D.new()
	pt.emitting = true
	pt.one_shot = true
	pt.amount = 22
	pt.lifetime = 0.9
	pt.explosiveness = 0.9
	pt.direction = Vector3(-dir.x, 0.6, -dir.z)
	pt.spread = 55.0
	pt.initial_velocity_min = 1.0
	pt.initial_velocity_max = 2.6
	pt.gravity = Vector3(0, -1.2, 0)
	pt.scale_amount_min = 0.7
	pt.scale_amount_max = 1.6
	var sm = SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	sm.radial_segments = 6
	sm.rings = 3
	var dm = StandardMaterial3D.new()
	dm.albedo_color = Color(0.82, 0.68, 0.48, 0.7)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = dm
	pt.mesh = sm
	pt.position = pos
	add_child(pt)
	get_tree().create_timer(1.6, true, false, true).timeout.connect(func(): if is_instance_valid(pt): pt.queue_free())

func _celebrate(who: Array):
	_cheer_neighbors()
	for k in who:
		if k and is_instance_valid(k) and k != catcher:
			# #115: half the time the keeper appeals first, then joins the celebration
			if k == keeper and k.has_meta("anim") and randf() < 0.5:
				Chars.play_oneshot_then_idle(k, "appeal", "celebrate")
			else:
				Chars.play(k, "celebrate", 1.0, randf() * 0.3)

func show_callout(text: String, c: Color):
	if text.begins_with("SIX") or text.begins_with("FOUR"):
		if ui != null and ui.has_method("boundary_pill"):
			ui.boundary_pill("SIX" if text.begins_with("SIX") else "FOUR")  # #161
		_celebrate([batter, nonstriker])
		if text.begins_with("SIX") and batter and batter.has_meta("chars"):
			Chars.play(batter, "six_pose")
			_crowd_moment()
			_wave_spectator()  # #215: balcony kid joins in
			_dugout_cheer()  # #226: the bench leaps up
			spawn_reaction(["WOW!", "HUGE!", "MASSIVE!"][randi() % 3])
	elif text.begins_with("BOWLED") or text.begins_with("CAUGHT") or text.begins_with("RUN OUT") or text.begins_with("WICKET"):
		_celebrate([bowler, keeper] + fielders)
		_crowd_moment()
		spawn_reaction(["OHH!", "GONE!", "OUT!"][randi() % 3])
		# Celebrate where they field. Never send the outfielders onto the strip.
	if ui != null:
		ui.show_banner(text, c)
		return
	hud_callout.text = text
	var bs = StyleBoxFlat.new()
	bs.bg_color = Color(0.10, 0.45, 0.45) if (c == COL.gold or c == COL.teal) else Color(0.70, 0.20, 0.16)
	bs.set_corner_radius_all(6)
	bs.border_color = Color(0.97, 0.92, 0.80)
	bs.set_border_width_all(4)
	bs.skew = Vector2(-0.18, 0)
	hud_callout.add_theme_stylebox_override("normal", bs)
	hud_callout.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84))
	hud_callout.rotation = -0.08
	hud_callout.modulate.a = 1.0
	hud_callout.scale = Vector2(0.3, 0.3)
	hud_callout.pivot_offset = Vector2(190, 42)
	var tw = create_tween()
	tw.tween_property(hud_callout, "scale", Vector2(1.15, 1.15), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.75)
	tw.tween_property(hud_callout, "modulate:a", 0.0, 0.25)

func show_field_bark(keeper_call: bool):
	if field_bark == null or flow.mode != "match" or fast: return
	if bark_tw and bark_tw.is_valid(): bark_tw.kill()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(.07,.23,.26,.90)
	style.set_corner_radius_all(11)
	style.border_color = COL.gold
	style.set_border_width_all(1)
	field_bark.add_theme_stylebox_override("normal",style)
	field_bark.text = "KEEPER · MINE!" if keeper_call else "FIELDER · MINE!"
	field_bark.modulate.a = 1.0
	field_bark.show()
	bark_tw = create_tween()
	bark_tw.tween_interval(.52)
	bark_tw.tween_property(field_bark,"modulate:a",0.0,.17)
	bark_tw.tween_callback(field_bark.hide)

func shot_timing_tint(name: String, edge: bool) -> Color:
	var spec: Dictionary = ph.SHOTS.get(name,{})
	if edge or float(spec.get("risk",0.0)) >= 1.30: return COL.rust.lightened(.22)
	if name.contains("DRIVE"): return COL.gold
	return COL.cream if name.contains("DEFENCE") else COL.teal.lightened(.38)

func contact_sparks(at: Vector3, exit: Vector3, type: String, q: float):
	if type == "edge":
		dust_mote(at,.07,Color(.98,.63,.34,.9),.12)
		return
	if exit.y > 3.0:
		spawn_confetti(at,2+int(round(q*4.0)),COL.gold.lightened(.18))
	else:
		var flat := Vector3(exit.x,0,exit.z).normalized()
		for i in range(2 + int(q >= .68)):
			dust_mote(at + flat*(.13+i*.15),.10-i*.021,Color(.95,.75,.39,.88-i*.15),.16+i*.03)

func move_marker(err: float):
	tb_marker.offset_left = -2 + clamp(err / HIT_WINDOW, -1.0, 1.0) * 128.0
	tb_marker.modulate.a = 1.0
	var tw = create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(tb_marker, "modulate:a", 0.35, 0.3)
	tw.tween_property(tb_marker, "offset_left", -2.0, 0.0)

func show_timing(text: String, tint := COL.cream):
	hud_timing.text = text
	hud_timing.add_theme_color_override("font_color",tint)
	hud_timing.modulate.a = 1.0
	if timing_tw and timing_tw.is_valid():
		timing_tw.kill()
	timing_tw = create_tween()
	timing_tw.tween_interval(1.0)
	timing_tw.tween_property(hud_timing, "modulate:a", 0.0, 0.3)

# timing feedback flash (#42): a quick full-screen tint so early/perfect/late
# reads without looking at the text
func flash_screen(c: Color, strength: float):
	if flash_rect == null:
		return
	flash_rect.color = c
	flash_rect.modulate.a = strength
	var tw = create_tween()
	tw.tween_property(flash_rect, "modulate:a", 0.0, 0.28)

func kill_non_striker_setup():
	for tw in non_striker_setup:
		if tw.is_valid():
			tw.kill()
	non_striker_setup.clear()

func striker_home() -> Vector3:
	return Vector3(-batter_home.x if lefty else batter_home.x, batter_home.y, batter_home.z)

func guard_x() -> float:
	return -RIGHT_GUARD_X if lefty else RIGHT_GUARD_X

func reveal_guard():
	batter_guard.position.x = guard_x()
	batter_guard.position.z = batter.position.z + GUARD_DEPTH
	batter_guard.show()

func settle_striker():
	if fast or waiting_for_guard or flow.innings_done() or not batter or not batter.has_meta("teen"):
		return
	if stance_return and stance_return.is_valid():
		stance_return.kill()
	var k: Node3D = batter
	var home := striker_home()
	var delay := 0.36 if contacted else 0.12
	stance_return = create_tween()
	stance_return.tween_interval(delay)
	stance_return.tween_callback(func():
		if k != batter or state != BETWEEN:
			return
		if absf(k.position.z - home.z) > 0.08:
			Chars.play(k, "run", 0.55)
		else:
			Chars.play(k, "idle"))
	stance_return.tween_property(k, "position", home, 0.36).set_trans(Tween.TRANS_SINE)
	stance_return.tween_callback(func():
		if k == batter and state == BETWEEN:
			Chars.play(k, "idle"))

func setup_non_striker():
	Chars.set_role(nonstriker, "bat")
	nonstriker.set_meta("idle_alias", "bat_backup_ready")
	Chars.play(nonstriker, "bat_backup_ready")

func backup_at_gather():
	if not nonstriker or not is_instance_valid(nonstriker):
		return
	var k: Node3D = nonstriker
	kill_non_striker_setup()
	k.position.x = -1.2
	var tw := create_tween()
	non_striker_setup.append(tw)
	Chars.play(k, "run", 0.78)
	tw.tween_property(k, "position:z", -7.1, 0.29).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		if k == nonstriker and state in [BOWL_ARM, FLIGHT]:
			Chars.play(k, "idle"))

func set_keeper_depth(spin: bool):
	keeper_standing_up = spin
	if not keeper:
		return
	keeper.position = Vector3(0.15, 0, Z_STUMPS + 0.63 if spin else Z_KEEPER + 0.95)
	keeper.rotation.y = PI
	keeper_home = keeper.position
	Chars.play(keeper, "keeper_up" if spin else "keeper_ready")

func set_preball_depth(kind: String):
	_cancel_bat_pointers()
	batter.position.x = striker_home().x
	batter.position.z = batter_home.z + (STRIKER_SPIN_DEPTH if kind in SPIN_TYPES else STRIKER_PACE_DEPTH)
	move_guard = Vector2(batter.position.x, batter.position.z)
	set_keeper_depth(kind in SPIN_TYPES)

func planned_over_delivery(over: int) -> Dictionary:
	var margin: float = over / maxf(1.0, ceilf(TOTAL_BALLS / 6.0))
	if keeper_over != over:
		keeper_over = over
		over_deliveries.clear()
		over_spin = (over == 1 or margin >= 0.34) and margin < 0.72
	var chosen: Dictionary = ph.roll_over_delivery(over, ceili(TOTAL_BALLS / 6.0), ex.diff_i, over_spin, over_deliveries)
	over_deliveries.append(chosen.type)
	return chosen

func next_ball():
	played_ball_age = 0.0
	reset_settled_chase()
	if bowling_follow_tw and bowling_follow_tw.is_valid():
		bowling_follow_tw.kill()
	pickup.clear()
	trapped_age = 0.0
	trapped_label = ""
	queued_walkback.clear()
	last_return.clear()
	catch_plan.clear()
	catch_caller = null
	catch_call_t = 0.0
	bounce_count = 0
	last_bounce_age = 0.0
	body_blocks.clear()
	rebound_grace = 0.0
	for tw in field_reset_tweens:
		if tw.is_valid(): tw.kill()
	field_reset_tweens.clear()
	rope_used = false
	live_run_count = 0
	keeper_exchange.clear()
	chase_clock = 0.0
	chase_orders.clear()
	if stance_return and stance_return.is_valid():
		stance_return.kill()
	kill_non_striker_setup()
	leave_mode = false
	wall_hit = false
	pp_balls = max(6, TOTAL_BALLS / 3)
	pp_active = flow.mode != "practice" and balls < pp_balls
	if ui != null and ui.pp_chip: ui.pp_chip.visible = pp_active
	if flow.mode != "practice" and balls > 0 and balls % 6 == 0 and not fast:
		cam_rig.over_handoff()  # keeps the new bowler and field in frame
		# #257: the sight screen is dragged to the other side for the new over
		if sight_screen != null and (cam_rig == null or not cam_rig.reduce_motion):
			var ss_tw := create_tween()
			ss_tw.tween_property(sight_screen, "position:x", -sign(sight_screen.position.x) * 1.8, 1.6).set_trans(Tween.TRANS_SINE)
	catcher = null
	decided_runs = -1
	runs_started = false
	run_elapsed = 0.0
	run_t = 0.0
	kill_run_tweens()
	if deject_tw and deject_tw.is_valid():
		deject_tw.kill()
	restore_stumps()
	clear_held_ball()
	if keeper_home != Vector3.ZERO and keeper:
		keeper.position = keeper_home
		keeper.rotation = Vector3(0, PI, 0)
		Chars.play(keeper, "keeper_up" if keeper_standing_up else "keeper_ready")
	ex.kill_react_tweens()
	if batting_field_base.size() == fielders.size():
		fielder_home = batting_field_base.duplicate()
	if pp_active:
		for i in range(mini(fielder_home.size(), BATTING_POWERPLAY_SPOTS.size())):
			var spot: Vector3 = BATTING_POWERPLAY_SPOTS[i]
			if lefty: spot.x = -spot.x
			fielder_home[i] = spot
	else:
		ex.adapt_field()
	# #204: queue a fielder warm-up once the over-change skyline cut hands back
	if flow.mode != "practice" and balls > 0 and balls % 6 == 0 and not fast:
		warm_t = .53
	if batter:
		batter.position = striker_home()
		batter.rotation = Vector3(0, PI, 0)
	stepped_out = false
	step_out_t = -1.0
	shot_path_hint.clear()
	if nonstriker:
		nonstriker.position = Vector3(-1.2, 0.0, -8.0)
		nonstriker.rotation = Vector3.ZERO
		setup_non_striker()
	rng.randf()  # preserve seeded delivery order after removing the old random tap
	Chars.play(batter, "idle")
	reset_fielders(not fast and balls > 0)
	# #254: on the first ball of an innings the field jogs out to its marks
	# as the bowler runs in (begin_innings itself fires under the intro cam;
	# placed after the powerplay preset so the jog targets the ATTACK spots)
	if balls == 0 and not fast and (cam_rig == null or not cam_rig.reduce_motion):
		var fan_i254 := 0
		for f254 in fielders:
			if f254 == null or not is_instance_valid(f254) or not f254.visible:
				continue
			var slot254: int = fielders.find(f254)
			var home254: Vector3 = fielder_home[slot254] if slot254 >= 0 and slot254 < fielder_home.size() else f254.position
			f254.position = legal_field_spot(home254 + Vector3(signf(home254.x) * 1.55, 0, -1.4), home254)
			f254.look_at(Vector3(home254.x, home254.y, home254.z + 0.01), Vector3.UP)
			if f254.has_meta("chars"):
				Chars.play(f254, "run")
			var tw254 := create_tween()
			field_reset_tweens.append(tw254)
			tw254.tween_interval(0.22 + 0.09 * fan_i254)
			tween_outfielder(tw254, f254, home254, 1.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			var cap254: Node3D = f254
			tw254.tween_callback(func():
				if is_instance_valid(cap254):
					cap254.look_at(Vector3(0, 0, 6), Vector3.UP)
					cap254.rotate_y(PI)
					if cap254.has_meta("chars"):
						Chars.play_oneshot_then_idle(cap254, "field_set", "keeper_ready")
						cap254.set_meta("last_clip", "keeper_ready"))
			fan_i254 += 1
	# #247: the directed fielder holds his new spot for one ball, then the preset takes him back
	if field_restore != null:
		var i247: int = field_restore["i"]
		if i247 < fielder_home.size():
			fielder_home[i247] = field_restore["home"]
		if bowl != null and i247 < bowl.field_home.size():
			bowl.field_home[i247] = field_restore["home"]
		field_restore = null
	ball.visible = false
	ball_live = false
	resolved = false
	bounced = false
	trail_on = false
	if aim_ring:
		aim_ring.visible = false
	swing_age = 99.0
	shot_name = ""
	locked_shot.clear()
	pending_run_count = 0
	bowler.position = Vector3(0, 0, -13.5)
	arm_pivot.rotation = Vector3.ZERO
	if flow.innings_done():
		waiting_for_guard = false
		innings_end()
		return
	if match_card and balls >= match_card.next_over:
		match_card.next_over += 6
		swap_strike()
	flow.on_ball_start(balls)
	if replace_lost_ball:
		prepare_replacement_ball()
	if free_hit:
		show_callout("FREE HIT", COL.gold)
		ex.react("extra")
	state = BOWL_RUNUP
	runup_t = 0.0
	trial_live = trial_pending
	trial_pending = false
	if trial_live:
		show_callout("TRIAL BALL • NO SCORE", COL.cream)
	consult_time = 0.49 if consult_next and not fast and not cam_rig.reduce_motion else 0.0
	consult_next = false
	# the delivery is chosen now so the bowler's run-up and action match it
	if flow.mode == "practice":
		pending_dd = flow.trainer_feed(-1.0 if lefty else 1.0) if not flow.trainer_shot.is_empty() else ph.make_delivery("fast", "good", "off")
	else:
		pending_dd = planned_over_delivery(int(balls / 6.0))
	set_preball_depth(String(pending_dd.get("type", "fast")))
	bstyle = style_for_delivery(pending_dd, balls, [0.9, 1.0, 1.08][ex.diff_i] * [1.0, 0.92, 1.03][ball_kind])
	claim_bowler_for_return()
	bowler.position = Vector3(0, 0, bstyle.z0)
	bowler.rotation = Vector3.ZERO
	hold_ball_with(bowler)
	# #246: the square-leg umpire leans in, hands on knees, as the ball comes live
	if sq_umpire != null and is_instance_valid(sq_umpire) and sq_umpire.has_meta("chars") and flow.mode == "match":
		_face_square_umpire(batter.position)
		Chars.play(sq_umpire, "keeper_ready")
	mynas_scatter()  # #222: the run-up flushes the mynas
	# #241: the close ring edges in with the bowler's run-up, legs moving
	var walkin := 0
	for f in fielders:
		if balls == 0:
			break  # #254: the innings-opening jog-out owns the fielders on ball 1
		if walkin >= 3:
			break
		if not is_instance_valid(f) or f == keeper:
			continue
		if f.global_position.distance_to(Vector3(0, 0, Z_STUMPS)) < 9.0:
			var fdir = (Vector3(0, 0, 4.0) - f.global_position).normalized() * 0.74
			if f.has_meta("chars"):
				Chars.play(f, "run", 1.1, 0.0)
			var ftw = create_tween()
			field_reset_tweens.append(ftw)
			ftw.tween_interval(0.50)
			var slot: int = fielders.find(f)
			var base: Vector3 = fielder_home[slot]
			tween_outfielder(ftw, f, base + fdir, 1.1).set_trans(Tween.TRANS_SINE)
			ftw.tween_callback(func():
				if state == BOWL_RUNUP and is_instance_valid(f) and f.has_meta("chars"):
					Chars.play_oneshot_then_idle(f, "field_set", "keeper_ready", 1.1)
					f.set_meta("last_clip", "keeper_ready")
			)
			walkin += 1
	bat_tap_index = 0
	bat_setup_player = batter.get_meta("anim", null) if batter.has_meta("teen") else null
	wet_prep = 0.48 if rain_on and bat_setup_player else 0.0
	if consult_time > 0.0:
		Chars.play(bowler, "bowl_consult")
	elif wet_prep > 0.0:
		Chars.play(batter, "bat_wet_wipe", 1.4)
		Chars.play(bowler, "idle")
	else:
		start_tap_runup()

func start_tap_runup():
	if bat_setup_player:
		Chars.play_controlled(batter, "bat_tap")
	Chars.play_controlled(bowler, bstyle.run)

func style_for_delivery(delivery: Dictionary, seq: int, speed_factor := 1.0) -> Dictionary:
	var t: String = delivery.get("type", "fast")
	var length: String = delivery.get("length", "good")
	if t not in SPIN_TYPES and t not in ["slower", "knuckle"] and length in ["yorker", "bouncer"]:
		t = length
	return Chars.Teen.bowl_style(t, float(delivery.get("kmh", 120.0)) * speed_factor, seq)

func animate_bowler_approach(style: Dictionary, t: float):
	var u := clampf(t / float(style.dur), 0, 1)
	var distance := Chars.Teen.approach_alpha(u, style.spin)
	var stride: int = style.stride
	var spread := 0.31 if style.spin else 0.48
	var skip := smoothstep(0.70, 0.9, u)
	var leg := (u - 0.80) / 0.20
	var bound := sin(clampf(leg,0,1)*PI)
	var lateral := sin(PI*u) * (0.11 if stride == 2 else (spread if stride == 0 else -spread*0.72))
	var y := bound * (0.17 if stride == 0 else (0.065 if stride == 1 else 0.022)) * (0.44 if style.spin else 1.0)
	bowler.position = Vector3(lateral, y, lerpf(style.z0, -8.8, distance))
	bowler.rotation.y = -lateral * 0.14 * (1.0 - skip)
	var ap: AnimationPlayer = bowler.get_meta("anim")
	var playback: float = fposmod(t * float(style.rs) + float(stride) * 0.09, float(style.gait_cycle))
	ap.seek(playback, true)

func begin_bowler_arm(style: Dictionary):
	Chars.play_controlled(bowler, style.bowl)

func animate_bowler_arm(style: Dictionary, at: float):
	var ap: AnimationPlayer = bowler.get_meta("anim")
	ap.seek(minf(at, 0.85), true)
	if arm_pivot.visible:
		arm_pivot.rotation_degrees.x = lerpf(0, 260, clampf(at / float(style.release), 0, 1))

func bowler_release_point() -> Vector3:
	return hand_point(bowler) if bowler.has_meta("teen") else bowler.global_position + Vector3(0.34, 1.55, 0.40)

func continue_bowler_action(style: Dictionary, interactive := false):
	var ap: AnimationPlayer = bowler.get_meta("anim")
	var release: float = style.release
	var begin := bowler.position
	bowling_follow_tw = create_tween()
	var finish := Vector3(-1.05, 0, -7.89) if style.spin else Vector3(-1.68, 0, -7.18)
	bowling_follow_tw.set_parallel(true)
	bowling_follow_tw.tween_method(func(u: float):
		ap.seek(lerpf(release,0.85,u),true)
		var s := smoothstep(0.0,1.0,u)
		var at := begin.lerp(finish,s)
		at.y = sin(PI*u*2.0) * sin(PI*u*2.0) * (0.048 if style.spin else 0.089) * (1.0-u)
		bowler.position = at, 0.0,1.0,0.57)
	bowling_follow_tw.chain().tween_callback(func():
		if interactive:
			Chars.play(bowler,"keeper_ready")
			return
		if not (state in [FLIGHT,HITBALL] and keeper_exchange.is_empty() and pickup.is_empty()):
			if (bowler.get_meta("anim") as AnimationPlayer).current_animation == style.bowl:
				Chars.play(bowler,"keeper_ready")
			return
		var direction := BOWL_RETURN_SPOT - bowler.position
		bowler.rotation.y = atan2(direction.x, direction.z)
		Chars.play(bowler, "bowl_slow_to_walk", 1.05)
		var back := create_tween()
		back.tween_property(bowler, "position", BOWL_RETURN_SPOT, 0.59).set_trans(Tween.TRANS_SINE)
		back.tween_callback(func():
			if pickup.is_empty() and keeper_exchange.is_empty() and state in [FLIGHT,HITBALL]:
				bowler.rotation.y = 0.0
				Chars.play(bowler, "keeper_ready"))
		bowling_follow_tw = back)

func innings_end():
	flow.hide_hud()
	if flow.super_over:
		finish_super_over()
		return
	if flow.mode == "practice":
		finish_practice()
	elif flow.mode == "two_p":
		if flow.chasing:
			finish_two_p()
		else:
			flow.start_p2_innings()
	elif flow.chasing:
		finish_match()
	else:
		start_chase()

func finish_practice():
	state = RESULT
	meta.on_practice()
	result_title.text = "PRACTICE DONE"
	result_title.add_theme_color_override("font_color", COL.gold)
	result_lines.text = "%d runs off %d shots\nBest shot: %s" % [runs, flow.PRACTICE_BALLS, "-" if flow.prac_best == 0 else str(flow.prac_best)]
	if not flow.trainer_shot.is_empty():
		result_lines.text = "%s\nBest grade: %s" % [flow.trainer_shot,["TRY AGAIN","C · CONTACT","B · GOOD","A · CLEAN"][flow.trainer_best]]
	result_stats.text = "SIXES %d   FOURS %d   PERFECT %d\n" % [st_sixes, st_fours, st_perfect] + ex.scorecard_text()
	result_panel.visible = true
	_pop_result(false)
	sfx("cheer", -8.0)
	print("[result] PRACTICE runs=%d best=%d" % [runs, flow.prac_best])
	if quit_at_result and not result_printed:
		result_printed = true
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()

func deliver():
	live_clock = 0.0
	played_ball_age = 0.0
	reset_settled_chase()
	if match_card: match_card.delivery_striker = match_card.striker
	for tw in field_reset_tweens:
		if tw.is_valid(): tw.kill()
	field_reset_tweens.clear()
	for f: Node3D in fielders:
		if f.visible and (f.get_meta("anim") as AnimationPlayer).current_animation in ["run", "field_walk"]:
			field_set_ready(f)
	if rp != null:
		rp.mark_release()
	if held_hb:
		held_hb.visible = false
		held_hb = null
	use_swipe_ang = false
	var line_r = rng.randf()
	var x_t: float
	if line_r < 0.60:
		x_t = rng.randf_range(-0.30, 0.30)
	elif line_r < 0.85:
		x_t = rng.randf_range(0.50, 1.00)
	else:
		x_t = rng.randf_range(-1.00, -0.50)
	var len_r = rng.randf()
	var z_t = 4.6 if len_r < 0.35 else (2.6 if len_r < 0.75 else 0.9)
	# EXTRAS: wides and no-balls (match mode only; practice stays clean)
	cur_wide = false
	cur_noball = false
	contacted = false
	if flow.mode != "practice" and not trial_live:
		var er = rng.randf()
		if force_extra == "noball" and balls % 3 == 0 and not free_hit: er = 0.10
		elif force_extra == "noball": er = 0.9
		elif force_extra == "wide": er = 0.0
		if er < 0.07:
			# Preserve these draws for seeded delivery profiles. Only the rare
			# wide uses this miss; the rest keep the bowler's planned line.
			x_t = rng.randf_range(1.5, 2.1) * (1.0 if rng.randf() < 0.5 else -1.0)
			cur_wide = er < ph.BOT_WIDE_CHANCE
		elif er < 0.12:
			cur_noball = true
			show_callout("NO BALL!", COL.yellow)
			umpire_ruling("no_ball")
			ex.react("extra")
	# PHYSICS: real delivery types (pace, swing, seam, spin) with line and length
	dd = pending_dd if not pending_dd.is_empty() else ph.make_delivery("fast", "good", "off")
	pending_dd = {}
	dd.kmh *= [0.9, 1.0, 1.08][ex.diff_i]
	dd.kmh *= [1.0, 0.92, 1.03][ball_kind]  # #171: tennis floats, tape zips
	if cur_wide:
		dd.x_t = x_t
		dd.swing = 0.0
	elif flow.mode != "match" or true:
		x_t = dd.x_t
	ball_pos = bowler_release_point()
	inbound_clock = 0.0
	delivery_launch = ph.launch(dd, ball_pos, ball_kind)
	ball_vel = delivery_launch.vel
	var pred: Vector3 = ph.predict_at_stumps(dd, ball_pos, ball_kind, surface_at)
	ball_rolling = false
	seam_spin = Vector3.ZERO
	stump_bound = abs(pred.x) < 0.38
	swing_missed = false
	edge_flag = false
	edge_kind = ""
	pad_checked = false
	running_extra = ""
	keeper_rolled = false
	bounced = false
	z_t = dd.z_t
	if aim_ring:
		if ex.diff_i == 0:
			aim_ring.position = Vector3(dd.x_t, 0.03, dd.z_t)
			aim_ring.visible = true
		else:
			aim_ring.visible = false
	var T = delivery_launch.tp
	if bot_mode == "human":
		planned_err = clamp(rng.randfn(0.0, 0.11), -0.38, 0.38)
		will_swing = rng.randf() > 0.12
		aim_idx = rng.randi_range(0, 4)
		update_aim_hud()
		loft = rng.randf() < 0.28
		# bot picks a sensible shot for the ball (mimics a thinking player)
		if rng.randf() < 0.75:
			var ln = dd.length
			var bx = dd.x_t
			if ln == "short" or ln == "bouncer":
				aim_idx = 0 if bx < 0.5 else 4
			elif ln == "yorker":
				aim_idx = 2
			elif bx > 0.8:
				aim_idx = 3 if ln == "full" else 4
			elif bx < 0.15:
				aim_idx = 1 if rng.randf() < 0.5 else 2
			else:
				aim_idx = 2 if rng.randf() < 0.5 else 3
			update_aim_hud()
			loft = rng.randf() < (0.18 if ln == "full" or ln == "good" else 0.08)
		if force_aim >= 0:
			aim_idx = force_aim
			update_aim_hud()
			planned_err = clamp(planned_err, -0.03, 0.03)
			will_swing = true
		if force_loft >= 0:
			loft = force_loft == 1
	max_flight_h = 0.0
	ball.visible = true
	ball_live = true
	traj.clear()  # #9: record this delivery for the review replay
	state = FLIGHT
	release_flash(ball_pos)
	if qa_log: print("[ball %d] line_x=%.2f len_z=%.1f tp=%.2f stump_bound=%s type=%s kmh=%d len=%s ws=%s sa=%.2f res=%s" % [balls + 1, x_t, z_t, T, str(stump_bound), dd.type, int(dd.kmh), dd.length, str(will_swing), swing_age, str(resolved)])

func prepare_replacement_ball():
	replace_lost_ball = false
	ball_scuff = 0.0
	ball_look()
	show_callout("REPLACEMENT BALL", COL.cream)

func ball_look():
	if ball == null:
		return
	if cb_ball:
		ball.material_override = mat(Color(1.0, 0.95, 0.10), true, false)
	else:
		var tint: Color = COL.ball
		if story != null and story.cosmetics.ball_color is Color:
			tint = story.cosmetics.ball_color
		ball.material_override = mat(tint.darkened(ball_scuff), false, false)

func set_cb_ball(on: bool):
	cb_ball = on

func cycle_ball() -> int:
	# #171: leather, tennis, tape - each plays differently
	ball_kind = (ball_kind + 1) % 3
	_apply_ball_look()
	return ball_kind

func _apply_ball_look():
	var cols = [COL.ball, Color(0.75, 0.9, 0.25), Color(0.92, 0.92, 0.88)]
	if ball:
		ball.material_override = mat(cols[ball_kind], false, false)
	ball_look()

func try_leave():
	if state == FLIGHT and not resolved:
		leave_mode = true
		show_timing("LEAVE")

# Recognize a man saving the single around point for the striker's handedness.
func point_field_is_up(hand: float) -> bool:
	var crease := Vector2(0.0, Z_CONTACT)
	for f: Node3D in fielders:
		var relative := Vector2(f.position.x * hand, f.position.z) - crease
		if relative.length_squared() <= 81.0 and relative.x >= 2.5 and relative.y >= -2.7 and relative.y <= 4.5:
			return true
	return false

func first_over_aim_hint() -> String:
	if auto_play or meta == null or int(meta.stats.get("matches",0)) > 0 or balls >= 6 or flow.mode != "match" or state not in [BOWL_RUNUP,BOWL_ARM,FLIGHT] or hint_delivery().is_empty(): return ""
	var d := hint_delivery()
	var a: float = swipe_ang if use_swipe_ang else AIM_ANGLES[aim_idx]
	var hand := -1.0 if lefty else 1.0
	return ph.choose_shot(a*hand,loft,not use_swipe_ang and aim_idx == 2,d,float(d.h_c),float(d.x_t)*hand,block_mode,point_field_is_up(hand))

func hint_delivery() -> Dictionary:
	return dd if state == FLIGHT else pending_dd

func _on_swing(gesture_power: float = 0.0, gesture_loft: bool = false):
	if leave_mode or state != FLIGHT or swing_age <= 0.45 or resolved:
		return
	swing_age = 0.0
	var a: float = swipe_ang if use_swipe_ang else AIM_ANGLES[aim_idx]
	var tapped := not use_swipe_ang and aim_idx == 2
	var want_loft: bool = loft or gesture_loft
	if aim_test != "":
		a = aim_test.get_slice(",", 0).to_float()
		want_loft = aim_test.contains(",loft")
		tapped = false
	var hand := -1.0 if lefty else 1.0
	var aim := a * hand
	var to_plane := clampf((Z_CONTACT - ball_pos.z) / maxf(0.01, ball_vel.z), 0.0, 0.5)
	var line := clampf(ball_pos.x + ball_vel.x * to_plane, -2.0, 2.0)
	var h := clampf(ball_pos.y + ball_vel.y * to_plane - 0.5 * ph.gravity_for(dd, bounced, true) * to_plane * to_plane, 0.16, 2.6)
	if not bounced and to_plane > 0.04:
		line = float(dd.get("x_t", line))
		h = float(dd.get("h_c", h))
	var chosen: String = ph.choose_shot(aim, want_loft, tapped, dd, h, line * hand, block_mode, point_field_is_up(hand))
	if flow.mode == "practice" and flow.trainer_matches(aim,want_loft,tapped):
		chosen = flow.trainer_shot
	var clip: String = ph.SHOTS[chosen].clip
	locked_shot = {"name": chosen, "aim": aim, "hand": hand, "loft": want_loft, "tapped": tapped, "clip": "bat_" + clip, "impact": 0.30, "pressed_z": ball_pos.z, "guide": Vector3.ZERO, "made_contact": false, "gesture_power": gesture_power, "gesture_height": h, "gesture_line": line}
	shot_kind = clip
	charge = 0.0
	if charge_start > 0 and Time.get_ticks_msec() - charge_start < 1500:
		charge = clamp((Time.get_ticks_msec() - charge_start) / 800.0, 0.0, 1.0)
	charge_start = -1
	if charge > 0.35:
		show_timing("POWER SHOT")
	Chars.play_controlled(batter, locked_shot.clip)
	var ap: AnimationPlayer = batter.get_meta("anim")
	ap.seek(0.30, true)
	var blade_z := (Chars.bat_transform(batter) * Chars.Teen.BLADE_CENTER).z
	ap.seek(0.0, true)
	locked_shot.zone_z = clampf(maxf(ball_pos.z, blade_z), Z_CONTACT - 0.50, Z_STUMPS - 0.14)
	locked_shot.timing = (ball_pos.z - blade_z) / maxf(1.0, ball_vel.z)
	bat_trail_t = 0.45
	sfx("whoosh", -19.0, rng.randf_range(0.95, 1.05))

func advance_swing(d: float):
	if locked_shot.is_empty() or not batter.has_meta("teen") or not state in [FLIGHT, HITBALL]:
		return
	var ap: AnimationPlayer = batter.get_meta("anim")
	if ap.current_animation != locked_shot.clip:
		return
	var impact: float = locked_shot.impact
	var end: float = ap.get_animation(locked_shot.clip).length
	var t := minf(ap.current_animation_position + d * 2.2, end - 0.001)
	if state == FLIGHT and not swing_missed and swing_age <= 0.45:
		var remaining := (float(locked_shot.zone_z) - ball_pos.z) / maxf(1.0, ball_vel.z)
		var lead := clampf(impact - remaining * 2.2, 0.0, impact - 0.006)
		t = minf(maxf(t, lead), impact - 0.006)
	ap.seek(t, true)
	if locked_shot.made_contact and t < impact + 0.20:
		var keep := 1.0 - smoothstep(impact, impact + 0.20, t)
		var authored := Chars.bat_transform(batter) * Chars.Teen.BLADE_CENTER
		var at: Vector3 = locked_shot.guide
		var follow := authored + (at - (locked_shot.pose_center as Vector3))
		Chars.guide_blade(batter, follow, keep, locked_shot.clip == "bat_reverse_sweep")
	if t >= end - 0.005 and not locked_shot.get("finished", false):
		locked_shot.finished = true
		if state == HITBALL and pending_run_count > 0:
			var r := pending_run_count
			pending_run_count = 0
			start_early_runs(r)
			Chars.play(batter, "run", 1.2)
			Chars.play(nonstriker, "run", 1.2)
		else:
			Chars.play(batter, "idle")

func quality_of(err: float, window := -1.0) -> float:
	var a = abs(err) / (ex.window_mult() if window <= 0.0 else window)
	if a <= 0.08:
		return 1.0
	if a <= 0.18:
		return 0.72
	return 0.42

# Show the miss without stopping the incoming trajectory or delaying the keeper.
func mark_swing_miss(shot: String):
	swing_missed = true
	charge = 0.0
	resolved = false
	locked_shot.made_contact = false
	shot_name = shot
	show_timing(shot + "  PLAY AND MISS", COL.rust)
	sfx("ooh",-14.0,.93)

# Do not move the ball to the animation. When the incoming substep crosses the
# strike plane, adjust the arms within their reach and test the actual blade.
func try_blade_contact(previous: Vector3):
	if locked_shot.is_empty() or swing_missed or swing_age > 0.45:
		return
	var zone: float = locked_shot.zone_z
	if ball_pos.z < zone:
		return
	var fraction := clampf((zone - previous.z) / maxf(0.00001, ball_pos.z - previous.z), 0.0, 1.0)
	var next := ball_pos
	var at := previous.lerp(next, fraction)
	var ap: AnimationPlayer = batter.get_meta("anim")
	ap.seek(locked_shot.impact, true)
	locked_shot.pose_center = Chars.bat_transform(batter) * Chars.Teen.BLADE_CENTER
	Chars.guide_blade(batter, at, 1.0, locked_shot.clip == "bat_reverse_sweep")
	var hit := Chars.blade_contact(batter, at, 0.16)
	if not hit.touch or absf(float(locked_shot.timing)) > 0.37:
		mark_swing_miss(locked_shot.name)
		return
	ball_pos = at
	locked_shot.guide = at
	locked_shot.made_contact = true
	if not contact(hit):
		ball_pos = next

func contact(hit: Dictionary) -> bool:
	resolved = true
	var err: float = locked_shot.timing
	if ex.assist:
		err *= 0.55  # aim assist (#60): a friendlier read of the moment
	if charge > 0.35:
		err *= 1.0 + 0.5 * charge  # power shot risk (#52)
	if locked_shot.is_empty():
		resolved = false
		return false
	var ang: float = locked_shot.aim
	use_swipe_ang = false
	if stepped_out:
		err *= 0.72
	var q = quality_of(err, ex.shot_window(locked_shot.name,dd))
	var res = ph.resolve_shot({"err": err, "aim": ang, "shot": locked_shot.name, "loft": locked_shot.loft, "tapped": locked_shot.tapped, "hand": locked_shot.hand, "ball_pos": ball_pos, "ball_vel": ball_vel, "d": dd, "window": ex.shot_window(locked_shot.name,dd), "edge_mult":ex.advanced_edges(), "blade": hit})
	shot_name = res.name
	if flow.mode == "practice": flow.grade_trainer(res.name,res.type,float(res.quality))
	if res.type != "miss" and flow.mode == "practice":
		_practice_target_check(res.vel)
	if res.type == "miss":
		mark_swing_miss(res.name)
		if qa_log: print("  MISS err=%dms shot=%s h=%.2f x=%.2f" % [int(err * 1000), res.name, ball_pos.y, ball_pos.x])
		return false
	contacted = true
	# #252: the square-leg umpire swivels to watch the ball off the bat, back to the pitch when it is dead
	if sq_umpire != null and is_instance_valid(sq_umpire) and flow.mode == "match":
		var land252: Vector3 = ball_pos + res.vel * 1.2
		land252.x = clampf(land252.x, -22.0, 22.0)
		land252.z = clampf(land252.z, -22.0, 22.0)
		_face_square_umpire(land252, 0.5)
		rp.mark_contact()
	contact_sparks(hit.point,res.vel,res.type,float(res.quality))
	if aim_ring:
		aim_ring.visible = false
	var gesture_boost: float = locked_shot.get("gesture_power", 0.0)
	var shot_boost := maxf(gesture_boost, charge if charge > 0.35 else 0.0)
	if shot_boost > 0.0:
		res.vel *= 1.0 + 0.22 * shot_boost
	charge = 0.0
	ball_vel = res.vel
	bounce_count = 0
	last_bounce_age = 0.0
	shot_zone_sample = ball_pos + ball_vel.normalized() * minf(23.0, Vector2(ball_vel.x, ball_vel.z).length() * 1.50)
	ball_rolling = false
	edge_flag = res.type == "edge"
	edge_kind = res.get("edge_kind", "")
	shot_name = res.name
	catch_rolls.clear()
	pitch_spots.clear()
	ball_look()
	bounced = false
	trail_on = true
	state = HITBALL
	if ph.SHOTS[shot_name].air or (res.vel.y > 4.0 and not edge_flag):
		cam_rig.track_big_hit()
	if not edge_flag:
		var pred = predict_shot_runs()
		if pred >= 1:
			decided_runs = pred
			if auto_runs():
				pending_run_count = pred
	var label_txt: String
	if q == 1.0:
		label_txt = "PERFECT!  %dms" % int(err * 1000)
		show_callout("PERFECT!", COL.gold)
		st_perfect += 1
	elif q > 0.5:
		label_txt = "GOOD  %dms" % int(err * 1000)
	else:
		label_txt = ("%s  %dms" % ["LATE" if err > 0 else "EARLY", int(err * 1000)])
	if edge_flag:
		show_callout(res.label, COL.rust)
		label_txt = res.label
	elif res.label != "":
		label_txt = res.label
	if float(res.quality) >= 0.90 and not edge_flag and cam_rig:
		cam_rig.contact_nudge(locked_shot.hand)
	if q == 1.0:
		flash_screen(COL.gold, 0.30)
		freeze_t = max(freeze_t, 0.07)
	elif q > 0.5:
		flash_screen(COL.teal, 0.20)
		freeze_t = max(freeze_t, 0.03)
	else:
		flash_screen(COL.rust, 0.16)
	release_flash(ball_pos)
	if flow.mode != "practice" or flow.trainer_shot.is_empty():
		show_timing(shot_name + "  " + label_txt, shot_timing_tint(shot_name,edge_flag))
	if shot_contact_dir != "":
		contact_shots()
	move_marker(err)
	meta.play_contact(res.type, res.quality)
	if edge_flag: sfx("ooh",-10.5,1.08)
	if qa_log: print("  contact err=%dms q=%.2f aim=%.2f loft=%s shot=%s %s h=%.2f" % [int(err * 1000), q, ang, str(loft), res.name, res.type, ball_pos.y])

	return true

func end_ball(r: int, wicket: bool, note: String):
	pending_run_count = 0
	wt_n += 1
	if wicket_test and not wicket and wt_n == 2:
		wicket = true
		r = 0
		show_callout("BOWLED!", COL.red)
	ball_live = false
	trail_on = false
	last_trial = trial_live
	if trial_live:
		trial_live = false
		wall_bonus = 0
		cancel_early_runs()
		runs_started = false
		state = BETWEEN
		between_t = 0.0
		show_timing("TRIAL BALL • NOT COUNTED")
		schedule_bowler_walkback(false)
		if qa_log: print("  -> trial ball (not counted)")
		return
	var rule: Dictionary = ph.delivery_penalty(cur_wide, cur_noball, contacted)
	var run_out := wicket and note.begins_with("run out")
	var off_throw: int = int(last_return.get("overthrow_runs",0))
	var actual_boundary := note.begins_with("FOUR") or note.begins_with("SIX")
	var run_extra := running_extra if not contacted else ""
	if rule.wide and r > 0:
		run_extra = "W"
	running_extra = ""
	if wicket and not run_out and (rule.wide or rule.no_ball or free_hit):
		wicket = false
		if free_hit or rule.no_ball:
			note = "free hit, not out" if free_hit else "no ball, not out"
			show_timing("FREE HIT: NOT OUT" if free_hit else "NO BALL: NOT OUT")
	if wicket:
		# #236: the close cordon appeals in chorus before the finger goes up
		var near_f = fielders.duplicate()
		near_f = near_f.filter(func(f): return is_instance_valid(f) and f != keeper)
		near_f.sort_custom(func(a, b): return a.global_position.distance_squared_to(Vector3(0, 0, Z_STUMPS)) < b.global_position.distance_squared_to(Vector3(0, 0, Z_STUMPS)))
		var chorus := [keeper]
		for ci in range(min(2, near_f.size())):
			chorus.append(near_f[ci])
		for c in chorus:
			if c and is_instance_valid(c) and c.has_meta("anim"):
				Chars.play_oneshot_then_idle(c, "appeal", "idle")
		if run_out:
			var end_official: Node3D = sq_umpire if float(last_return.end) > 0.0 else umpire
			Chars.play_oneshot_then_idle(end_official, "signal_out", "idle")
		else:
			_umpire_signal()
	for f in fielders:
		if f.get_meta("last_clip", "") in ["run", "field_walk", "field_sprint"]:
			Chars.play(f, "idle", 0.9, randf())
			f.set_meta("last_clip", "idle")
	# auto broadcast replay after a six, four or wicket (match mode, not the fast sim)
	if flow.mode == "match" and not fast and rp != null and (r == 4 or r == 6 or wicket) and (contacted or wicket) and (not auto_play or replay_test):
		rp.request("wicket" if wicket else "boundary", note)
	var extra: int = rule.runs
	var legal: bool = rule.legal
	r += wall_bonus  # #59: wall rebound bonus
	wall_bonus = 0
	ball_scuff = min(0.45, ball_scuff + 0.03)  # #57: the ball darkens as the innings goes on
	ball_look()
	var prev_runs = runs
	runs += r + extra
	partnership_runs += r + extra  # #164
	for mark in [50, 100]:
		if prev_runs < mark and runs >= mark:
			show_callout("%d UP!" % mark, COL.gold)
			sfx("cheer", -8.0)
			_high_five()
	if legal:
		balls += 1
	if rule.no_ball:
		free_hit = true
	elif legal:
		free_hit = false
	flow.set_free_hit(free_hit)
	var bat_runs := r if run_extra.is_empty() else 0
	var personal_mark := 0
	if match_card:
		var boundary := bat_runs if actual_boundary else 0
		var line: Dictionary = match_card.bat[match_card.delivery_striker]
		var old_runs: int = line.r
		match_card.record_bat(match_card.delivery_striker,bat_runs,not rule.wide,boundary)
		for mark in [100,50,25]:
			if old_runs < mark and int(line.r) >= mark:
				personal_mark = mark
				break
		var charged := extra + (r if run_extra in ["", "W"] else 0)
		var bowler_index: int = story.bowler_index(balls-int(legal)) if story and story.is_active() else match_card.ordered_bowler(balls-int(legal))
		match_card.record_bowl(bowler_index, charged, legal, wicket and not run_out)
		if rule.wide: match_card.extras.W += extra
		if rule.no_ball: match_card.extras.NB += extra
		if run_extra in ["B","LB","W"]: match_card.extras[run_extra] += r
	ex.record(bat_runs, legal, extra, wicket, rule.wide, rule.no_ball, r if not run_extra.is_empty() else 0, run_extra, actual_boundary)
	ex.dyn_note(bat_runs, wicket)
	ex.record_ball_token(r, legal, wicket, rule.wide, rule.no_ball, run_extra)
	if not shot_name.is_empty() and not locked_shot.is_empty():
		announce_shot(locked_shot.clip)
	if contacted:
		ex.record_shot(r, wicket, shot_zone_sample)
	if wicket:
		var was_solo: bool = match_card and match_card.solo
		if match_card: match_card.replace_out(match_card.striker, meta.last_man_allowed())
		var enters_solo: bool = match_card and match_card.solo and not was_solo
		if enters_solo:
			switch_to_solo()
		elif wickets + 1 < TOTAL_WICKETS and balls < TOTAL_BALLS:
			_deject(batter)
		if batter_guard:
			batter_guard.hide()
		wickets += 1
		partnership_runs = 0  # #164
	if qa_log: print("  -> %s (+%d, wk=%s) score %d/%d %s" % [note, r, str(wicket), runs, wickets, over_text(balls)])
	update_score_hud()
	flow.on_ball_end(r, wicket)
	if not story or not story.is_active():
		meta.on_ball(bat_runs, wicket)
	state = BETWEEN
	between_t = 0.0
	if waiting_for_guard and flow.innings_done():
		waiting_for_guard = false
		if deject_tw and deject_tw.is_valid():
			deject_tw.kill()
	mynas_return()  # #222: mynas settle back once the ball is dead
	finish_bowler_delivery(r, wicket, note)
	if walk_pending:
		walk_pending = false
		between_t = -2.95 if not flow.innings_done() else -0.8   # time for the walk off and the next batter walking in
	if rule.wide:
		show_callout("WIDE!", COL.yellow)
		umpire_ruling("wide")
		ex.react("extra")
	elif wicket:
		ex.react("wicket")
	elif run_extra == "LB" and r > 0:
		umpire_ruling("leg_bye")
	elif bat_runs == 6 and actual_boundary:
		ex.react("six")
		cam_rig.highlight("six")
		# #245: the striker twirls the bat in a little flourish after a boundary
		if batter != null and batter.has_meta("chars") and flow.mode == "match":
			Chars.play_oneshot_then_idle(batter, "bat_twirl")
	elif bat_runs == 4 and actual_boundary:
		ex.react("four")
		cam_rig.highlight("four")
		# #245: same flourish after a four
		if batter != null and batter.has_meta("chars") and flow.mode == "match":
			Chars.play_oneshot_then_idle(batter, "bat_twirl")
		# #251: the standing umpire waves the four across his chest (distinct from the #227 appeal finger)
		if umpire != null and is_instance_valid(umpire) and umpire.has_meta("chars") and flow.mode == "match":
			Chars.play_oneshot_then_idle(umpire, "signal_four", "idle")
	elif r >= 1 and contacted:
		cam_rig.pickup()
	if personal_mark > 0 and not wicket and flow.mode == "match":
		show_callout("%s · %d" % [match_card.names[match_card.delivery_striker],personal_mark],COL.gold)
		sfx("cheer",-8.0)
		if not cam_rig.reduce_motion and not fast:
			Chars.play_oneshot_then_idle(batter,"bat_twirl","bat_idle",1.1)
			if nonstriker.visible: Chars.play_oneshot_then_idle(nonstriker,"clap","idle")

	if not fast and not wicket and r == 0 and flow.mode == "match" and batter.has_meta("teen"):
		var check := int(balls) % 6 if legal else -1
		if check == 2 or check == 5:
			Chars.play_oneshot_then_idle(batter, "bat_check_glove" if check == 2 else "bat_check_helmet")
		elif not contacted and check == 4:
			# A compact rehearsal follows the missed delivery's shape, not a random drive.
			var rehearsal := "defend"
			if dd.get("length", "") in ["short", "bouncer"]:
				rehearsal = "pull" if float(dd.get("x_t", 0.0)) < 0.2 else "cut"
			elif dd.get("length", "") in ["full", "yorker"]:
				rehearsal = "straight_drive" if absf(float(dd.get("x_t", 0.0))) < 0.35 else "cover_drive"
			Chars.play_oneshot_then_idle(batter, "bat_" + rehearsal, "idle", 1.15)
		else:
			settle_striker()
	elif not wicket and r == 0 and not run_out:
		settle_striker()
	# #240: the non-striker practices the drive between deliveries - a shimmy across and a full swing
	if nonstriker != null and is_instance_valid(nonstriker) and nonstriker.has_meta("anim") and flow.mode == "match" and not wicket and r == 0 and randf() < 0.45:
		Chars.play_oneshot_then_idle(nonstriker, "swing", "idle")
		var nsx: float = nonstriker.position.x
		var ns_tw = create_tween()
		non_striker_setup.append(ns_tw)
		ns_tw.tween_property(nonstriker, "position:x", nsx + 0.45, 0.5).set_trans(Tween.TRANS_SINE)
		ns_tw.tween_property(nonstriker, "position:x", nsx, 0.5).set_trans(Tween.TRANS_SINE)
	# #249: after a dot ball the keeper sometimes rises and claps his gloves in encouragement
	var clapped249 := false
	if r == 0 and not wicket and keeper != null and is_instance_valid(keeper) and keeper.has_meta("chars") and flow.mode == "match" and randf() < 0.35:
		Chars.play_oneshot_then_idle(keeper, "clap", "keeper_ready")
		clapped249 = true
	# #246: ball dead - the square-leg umpire straightens up
	if sq_umpire != null and is_instance_valid(sq_umpire) and sq_umpire.has_meta("chars") and flow.mode == "match":
		_face_square_umpire(Vector3(-batter_home.x if lefty else batter_home.x, 0, batter_home.z), 0.5)
		if not (run_out or note == "fielded close call"):
			Chars.play(sq_umpire, "idle")
	# #247: between balls the keeper points a fielder into a new spot, and the fielder shuffles over and holds it for the next ball
	if not clapped249 and keeper != null and is_instance_valid(keeper) and keeper.has_meta("chars") and flow.mode == "match" and randf() < 0.5 and fielders.size() > 0:
		Chars.play_oneshot_then_idle(keeper, "point", "keeper_ready")
		var idx247 := randi() % fielders.size()
		var f247: Node3D = fielders[idx247]
		if f247 != null and is_instance_valid(f247) and idx247 < fielder_home.size():
			var home247: Vector3 = fielder_home[idx247]
			var shift247 := home247 + Vector3((1.8 if randf() < 0.5 else -1.8), 0, -1.2)
			shift247 = legal_field_spot(shift247.clamp(Vector3(-18,0,-18), Vector3(18,0,9)), home247)
			field_restore = {"i": idx247, "home": home247}
			fielder_home[idx247] = shift247
			if bowl != null and idx247 < bowl.field_home.size():
				bowl.field_home[idx247] = shift247
			var tw247 := create_tween()
			field_reset_tweens.append(tw247)
			tween_outfielder(tw247, f247, shift247, 0.7).set_trans(Tween.TRANS_SINE).set_delay(0.25)
	if r > 0 and not run_extra.is_empty() and (r >= 4 or run_out):
		show_timing(running_extra_label(r, run_extra, rule.no_ball))
	if r >= 1 and (r <= 3 or (runs_started and note.begins_with("fielded"))) and not run_out:
		var run_cols = [COL.cream, COL.cream, COL.teal, COL.gold]
		var run_line := "%d RUN%s" % [r, "S" if r > 1 else ""]
		if not run_extra.is_empty(): run_line = running_extra_label(r, run_extra, rule.no_ball)
		elif cur_noball: run_line = "NB +%d" % (r + 1)
		# Keep the batting milestone banner visible instead of replacing it with the run count.
		if personal_mark == 0 or wicket or flow.mode != "match" or not run_extra.is_empty() or cur_noball:
			show_callout(run_line, run_cols[mini(r,3)])
		if off_throw > 0: show_timing("%d RUNS • %d ON THE OVERTHROW" % [r,off_throw])
		sfx("cheer", -16.0, 1.3)
		if runs_started:
			# the batters set off at contact; just finish the strike swap here
			runs_started = false
			kill_run_tweens()
			between_t = -maxf(0.0, RUN_LEG_TIME * r - run_elapsed)
			if r % 2 == 1:
				swap_strike()
			else:
				batter.position = striker_home()
				nonstriker.position = Vector3(-1.2, 0.0, -8.0)
				batter.rotation.y = PI
				nonstriker.rotation.y = 0.0
				Chars.play(batter, "idle")
				Chars.play(nonstriker, "idle")
		elif auto_runs():
			run_between_wickets(r)
		if run_shot_dir != "" and r >= 2:
			run_shots()

	if match_card and not wicket and not flow.innings_done() and flow.mode != "practice" and not flow.super_over:
		var id: int = match_card.delivery_striker
		if match_card.try_retire(id,meta.retire_limit):
			show_timing("%s RETIRES AT %d" % [match_card.names[id],match_card.bat[id].r])
			partnership_runs = 0
			update_score_hud()

func running_extra_label(r: int, kind: String, no_ball: bool) -> String:
	if kind == "W": return "%d WIDES" % (r + 1)
	return "%s%d %s%s" % ["NB + " if no_ball else "", r, "LEG-BYE" if kind == "LB" else "BYE", "S" if r > 1 else ""]

# Deflections are a running shot in the open field, not a power shot.
func ground_runs(distance: float, stride: float) -> int:
	var cap := 2 if shot_name in ["LEG GLANCE", "PADDLE SWEEP"] and not edge_flag else 3
	return clampi(int(distance / stride), 0, cap)

# forward-simulate the shot from contact; returns the run count (0-3) when the ball
# clearly stays in play and uncatchable, else -1 (boundary, catch risk, or lost)
func ball_path(seconds := 3.6, sample := 0.08) -> Array:
	var path: Array = []
	var p := ball_pos
	var v := ball_vel
	var grounded := ball_rolling
	var landed: bool = bounced
	var t := 0.0
	var substeps := maxi(1, ceili(sample / ph.MAX_STEP))
	var dt := sample / substeps
	while t < seconds:
		for j in range(substeps):
			var sub: Dictionary = ph.field_step(p, v, grounded, ball_kind, dt, surface_at(p + v * dt))
			p = sub.p
			v = sub.v
			grounded = sub.rolling
			landed = landed or sub.bounce
			t += dt
			if absf(p.x) > ROOF_HALF or absf(p.z) > ROOF_HALF:
				return path
		path.append({"p": p, "v": v, "t": t, "ground": landed, "rest": grounded and v.length() < 0.08})
		if path.back().rest:
			break
	return path

func predict_shot_runs() -> int:
	var route := ball_path()
	shot_path_hint = route
	for point: Dictionary in route:
		var p: Vector3 = point.p
		var t: float = point.t
		if not point.ground and p.y < 2.6 and p.y > 0.3:
			for f in fielders:
				if Vector2(f.position.x - p.x, f.position.z - p.z).length() <= FIELDER_SPEED * t + 0.8:
					return -1
		if point.rest:
			return ground_runs(Vector2(p.x, p.z - Z_CONTACT).length(), 6.5)
	return -1

# #115: the player's batters only leave the crease on a Run call. The automated
# match harness (and any bot batting) keeps the old automatic running.
func auto_runs() -> bool:
	return auto_play

func run_call_legs() -> int:
	return 2 if match_card and match_card.solo else 1

# A run can be called while the ball is live after contact, or while the keeper
# is chasing a ball that beat the bat (a bye). Not during a catch, a decided
# run-out, a trial ball, or the automated harness.
func run_button_live() -> bool:
	if auto_play or not ball_live or trial_live:
		return false
	if state == HITBALL:
		if not pickup.is_empty() and pickup.get("phase", "") in ["catch_settle", "decision"]:
			return false
		return true
	if state == FLIGHT:
		return not resolved and keeper_exchange.get("phase", "") == "bye_chase"
	return false

func update_run_button():
	if btn_run == null:
		return
	var live := run_button_live()
	btn_run.visible = live
	if live:
		var legs := run_call_legs()
		var nxt := legs
		if runs_started:
			nxt = maxi(1, mini(ceili(run_elapsed / RUN_LEG_TIME), live_run_count)) + legs
		var label := "RUN" if nxt <= 1 else "RUN %d" % nxt
		if btn_run.text != label:
			btn_run.text = label
			btn_run.queue_redraw()

func _on_run_pressed():
	if not run_button_live():
		return
	sfx("tap", -10.0)
	var legs := run_call_legs()
	if not runs_started:
		if state == FLIGHT:
			running_extra = "LB" if pad_checked else "B"
		start_early_runs(legs)
	else:
		var underway := maxi(1, mini(ceili(run_elapsed / RUN_LEG_TIME), live_run_count))
		live_run_count = maxi(live_run_count, underway + legs)

func start_early_runs(r: int):
	if match_card and match_card.solo: r -= r % 2
	if r <= 0:
		return
	if runs_started:
		live_run_count = maxi(live_run_count, r)
		return
	kill_non_striker_setup()
	kill_run_tweens()
	runs_started = true
	run_elapsed = 0.0
	live_run_count = r
	runner_origin_s = batter.position.z
	runner_origin_n = nonstriker.position.z
	batter.set_meta("run_idle", false)
	Chars.play(batter, "run", 1.25)
	Chars.play(nonstriker, "run", 1.25)

func advance_live_runs(dt: float):
	run_elapsed = minf(run_elapsed + dt, float(live_run_count) * RUN_LEG_TIME)
	var leg := mini(int(run_elapsed / RUN_LEG_TIME), live_run_count - 1)
	var u := clampf(run_elapsed / RUN_LEG_TIME - leg, 0.0, 1.0)
	var near := leg % 2 == 0
	var from_s := runner_origin_s if leg == 0 else (7.0 if near else -8.15)
	var from_n := runner_origin_n if leg == 0 else (-8.15 if near else 7.0)
	batter.position.z = lerpf(from_s, -8.15 if near else 7.0, u)
	nonstriker.position.z = lerpf(from_n, 7.0 if near else -8.15, u)
	batter.rotation.y = PI if near else 0.0
	nonstriker.rotation.y = 0.0 if near else PI
	if u >= 1.0:
		if batter.get_meta("run_idle", false) == false:
			batter.set_meta("run_idle", true)
			Chars.play(batter, "idle")
			Chars.play(nonstriker, "idle")
		return
	if batter.get_meta("run_idle", false):
		batter.set_meta("run_idle", false)
		Chars.play(batter, "run", 1.25)
		Chars.play(nonstriker, "run", 1.25)
	batter.position.y = absf(sin(run_elapsed * 17.0)) * 0.09
	nonstriker.position.y = absf(sin(run_elapsed * 17.0 + 1.0)) * 0.09

func live_completed_runs() -> int:
	if not runs_started:
		return 0
	var complete := mini(int(run_elapsed / RUN_LEG_TIME), live_run_count)
	if complete < live_run_count and crease_margin(Z_STUMPS) >= 0.0 and crease_margin(Z_BOWL_STUMPS) >= 0.0:
		complete += 1
	return complete - complete % 2 if match_card and match_card.solo else complete

func crease_margin(z: float) -> float:
	if not runs_started or live_run_count == 0 or run_elapsed >= float(live_run_count) * RUN_LEG_TIME:
		return 1.0
	var leg := mini(int(run_elapsed / RUN_LEG_TIME), live_run_count - 1)
	var even := leg % 2 == 0
	var solo: bool = match_card and match_card.solo
	if solo and ((z > 0.0) == even): return 1.0
	var runner: Node3D = batter if solo else ((nonstriker if even else batter) if z > 0.0 else (batter if even else nonstriker))
	# Ground proxy: a planted lead foot (or grounded bat in the reach pose), not the torso centre.
	return runner.position.z + 0.28 - CREASE_NEAR if z > 0.0 else CREASE_FAR - runner.position.z + 0.28

func claim_bowler_for_return():
	if bowling_follow_tw and bowling_follow_tw.is_valid():
		bowling_follow_tw.kill()
	if bowler_walk_tw and bowler_walk_tw.is_valid():
		bowler_walk_tw.kill()

func finish_bowler_delivery(r: int, wicket: bool, note: String):
	var motion: bool = cam_rig == null or not cam_rig.reduce_motion
	if flow.mode != "practice" and not wicket and r in [4,6]:
		consult_next = true
	var ceremony := ""
	if wicket and (note == "lbw" or note == "bowled"):
		ceremony = "bowl_howzat"
	elif not wicket and r == 6:
		ceremony = "bowl_frustration"
	var delay := 0.0 if fast or not motion or ceremony.is_empty() else 0.51
	if delay > 0.0:
		claim_bowler_for_return()
		bowler.rotation.y = 0.0
		Chars.play_oneshot_then_idle(bowler,ceremony,"idle",1.14)
		between_t = -delay
	if not queued_walkback.is_empty():
		schedule_bowler_walkback(queued_walkback.interactive, queued_walkback.z, delay)
	else:
		schedule_bowler_walkback(false, 0.0, delay)

func schedule_bowler_walkback(interactive: bool, mark_z := 0.0, delay := 0.0):
	if not interactive and (not pickup.is_empty() or not keeper_exchange.is_empty()):
		queued_walkback = {"interactive": interactive, "z": mark_z}
		return
	queued_walkback.clear()
	if bowler_walk_tw and bowler_walk_tw.is_valid():
		bowler_walk_tw.kill()
	if bowling_follow_tw and bowling_follow_tw.is_valid():
		bowling_follow_tw.kill()
	var mark := Vector3(0, 0, mark_z if interactive else float(bstyle.z0))
	var toward := mark - bowler.position
	var between_guard := BOWLING if interactive else BETWEEN
	var show_wipe: bool = not fast and (rain_on or (tod_name in ["day", "golden"] and balls % 3 == 2)) and not cam_rig.reduce_motion
	var inspect: bool = not fast and balls % 3 == 1 and not cam_rig.reduce_motion
	if held_hb == null or held_hb != bowler.get_meta("model").get_meta("hand_ball"):
		hold_ball_with(bowler)
	bowler_walk_tw = create_tween()
	if fast:
		bowler_walk_tw.set_speed_scale(9.0)
	if delay > 0.0:
		bowler_walk_tw.tween_interval(delay)
	bowler_walk_tw.tween_callback(func():
		if state != between_guard: return
		if toward.length_squared() > 0.01:
			bowler.rotation.y = atan2(toward.x, toward.z)
		Chars.play(bowler, "bowl_wipe_walk" if show_wipe else "field_walk", 1.15))
	bowler_walk_tw.tween_property(bowler, "position", mark, 0.68).set_trans(Tween.TRANS_SINE)
	bowler_walk_tw.tween_callback(func():
		if state == between_guard:
			bowler.rotation.y = 0.0
			if inspect:
				Chars.play_oneshot_then_idle(bowler,"bowl_inspect","idle",1.14)
			else:
				Chars.play(bowler,"idle"))
	if inspect:
		bowler_walk_tw.tween_interval(0.39)

func bowler_back_for_return(dt: float):
	var to := Vector2(BOWL_RETURN_SPOT.x - bowler.position.x, BOWL_RETURN_SPOT.z - bowler.position.z)
	if to.length_squared() > 0.04:
		go_to_ball(bowler, to, dt)
	else:
		bowler.position = BOWL_RETURN_SPOT
		bowler.rotation.y = 0.0

func cancel_early_runs():
	if not runs_started:
		return
	for tw in run_twins:
		if tw and tw.is_valid():
			tw.kill()
	run_twins.clear()
	runs_started = false
	run_t = 0.0
	var rb = create_tween()
	var rn = create_tween()
	rb.tween_property(batter, "position:z", 7.0, 0.35)
	rn.tween_property(nonstriker, "position:z", -8.0, 0.35)
	run_twins = [rb, rn]

func hold_ball_with(f):
	if f == null:
		return
	var hb = f.get_meta("model").get_meta("hand_ball") if f.has_meta("teen") else null
	if hb:
		if held_hb and held_hb != hb:
			held_hb.visible = false
		hb.visible = true
		held_hb = hb
		ball.visible = false

func hold_ball_nearest():
	var best = null
	var bd = 1e18
	for f in fielders:
		var dd2 = Vector2(f.position.x - ball_pos.x, f.position.z - ball_pos.z).length_squared()
		if dd2 < bd:
			bd = dd2
			best = f
	hold_ball_with(best)

func run_between_wickets(r: int):
	kill_non_striker_setup()
	# both batters run r lengths of the pitch; odd runs swap strike
	var x_s = batter.position.x
	var x_n = nonstriker.position.x
	var z_near = 7.0
	var z_far = -8.0
	var ts = create_tween()
	var tn = create_tween()
	run_twins = [ts, tn]
	var at_far_s = false
	for i in range(r):
		var dest_s = z_far if not at_far_s else z_near
		var dest_n = z_near if not at_far_s else z_far
		ts.tween_callback(func(): run_face_s = 180.0 if dest_s < batter.position.z else 0.0)
		tn.tween_callback(func(): run_face_n = 180.0 if dest_n < nonstriker.position.z else 0.0)
		ts.tween_property(batter, "position:z", dest_s, 0.5)
		tn.tween_property(nonstriker, "position:z", dest_n, 0.5)
		at_far_s = not at_far_s
	run_t = 0.5 * r
	between_t = -0.5 * r
	if r % 2 == 1:
		ts.tween_callback(swap_strike)

func run_shots():
	for i in range(4):
		await get_tree().create_timer(0.35).timeout
		await save_shot("%s/r%d.png" % [run_shot_dir, i + 1])
	get_tree().quit()

func kill_run_tweens():
	for tw in run_twins:
		if tw and tw.is_valid():
			tw.kill()
	run_twins.clear()

func swap_strike():
	if match_card and match_card.solo: return
	kill_run_tweens()
	kill_non_striker_setup()
	batter_swap_ids()
	var old = batter
	batter = nonstriker
	nonstriker = old
	bat_pivot.reparent(batter, false)
	nonstriker.scale.x = absf(nonstriker.scale.x)
	set_lefty(lefty)
	Chars.set_role(batter, "bat")  # fix: the new striker's real bat and pads were never switched on after a swap (bat vanished after odd runs)
	batter.position = striker_home()
	nonstriker.position = Vector3(-1.2, 0.0, -8.0)
	nonstriker.rotation_degrees.y = 0.0
	setup_non_striker()

func switch_to_solo():
	kill_run_tweens()
	kill_non_striker_setup()
	var old := batter
	batter = nonstriker
	nonstriker = old
	bat_pivot.reparent(batter,false)
	set_lefty(lefty)
	Chars.set_role(batter,"bat")
	batter.position = striker_home()
	batter.rotation.y = PI
	Chars.play(batter,"bat_idle")
	nonstriker.hide()
	nonstriker.position = Vector3(-5,0,-7.8)
	show_timing("LAST BATTER • RUN IN PAIRS")


func start_chase(show_break := true):
	if show_break and not auto_play:
		flow.setup_break_for_bowling()
		return
	ph.wear = 0.6
	var base: int = flow.scheduled_balls if not flow.super_over and flow.scheduled_balls > 0 else TOTAL_BALLS
	var chase: Dictionary = flow.plan_chase(runs,base,rain_on and not flow.super_over)
	TOTAL_BALLS = chase.balls
	target = chase.target
	ai_runs = 0
	ai_wickets = 0
	ai_balls = 0
	if bowl.interactive():
		bowl.start(target, "chase")
		return
	first_card = MatchCard.new(SQUAD_OPP,SQUAD_YOU)
	state = CHASE
	chase_t = 0.0
	chase_ticker.visible = true
	ball.visible = false
	print("[chase] Strikers need %d off %d" % [target, TOTAL_BALLS])

func chase_step():
	ai_balls += 1
	var balls_left = TOTAL_BALLS - ai_balls
	var runs_needed = target - ai_runs
	# skill drops down the batting order
	var skills = [1.0, 0.88, 0.72, 0.55]
	var skill = skills[min(ai_wickets, skills.size() - 1)] * ex.ai_mult()
	# aggression follows the required rate: consolidate when cruising, slog when behind
	var rrr = float(max(runs_needed, 0)) / float(max(balls_left + 1, 1))
	var aggr = clamp(0.30 + (rrr - 0.9) * 0.45, 0.15, 1.0)
	if runs_needed <= 0:
		aggr = 0.10
	# outcome weights: more aggression buys boundaries at the cost of wickets
	var weights = [
		max(0.34 - 0.18 * aggr * skill, 0.06), # dot
		0.28, # 1 run
		0.09, # 2 runs
		0.05 + 0.12 * aggr * skill, # FOUR
		0.02 + 0.10 * aggr * skill, # SIX
		0.07 + 0.13 * aggr * (1.25 - skill), # WICKET
	]
	if bowl and bowl.active:
		var cov = bowl.field_coverage()
		if cov["deep"] >= 3:
			# boundary riders: fewer boundaries, more ones and twos into the gaps
			weights[1] *= 1.35
			weights[2] *= 1.25
			weights[3] *= 0.55
			weights[4] *= 0.5
		elif cov["close"] >= 4:
			# attacking ring: more wickets, but more boundaries through the gaps
			weights[1] *= 0.8
			weights[3] *= 1.3
			weights[4] *= 1.25
			weights[5] *= 1.4
	var total = 0.0
	for w in weights:
		total += w
	var r = rng.randf() * total
	var pick = 0
	var acc = 0.0
	for i in range(weights.size()):
		acc += weights[i]
		if r <= acc:
			pick = i
			break
	var note: String
	match pick:
		0: note = "dot"
		1:
			ai_runs += 1
			note = "1 run"
		2:
			ai_runs += 2
			note = "2 runs"
		3:
			ai_runs += 4
			note = "FOUR!"
		4:
			ai_runs += 6
			note = "SIX!"
		_:
			ai_wickets += 1
			note = "WICKET!"
	if first_card:
		var scored: int = [0,1,2,4,6,0][pick]
		first_card.record_bat(first_card.striker,scored,true,scored if scored >= 4 else 0)
		first_card.record_bowl(first_card.ordered_bowler(ai_balls-1),scored,true,pick == 5)
		if pick == 5: first_card.replace_out(first_card.striker,meta.last_man_allowed())
		elif scored % 2 == 1: first_card.swap()
		if ai_balls % 6 == 0: first_card.swap()
	chase_ticker.text = "%s %d/%d  %s  (need %d off %d)" % [ui.match_team_name(true).to_upper(),ai_runs, ai_wickets, over_text(ai_balls), max(0, target - ai_runs), TOTAL_BALLS - ai_balls]
	print("[chase] %s -> %d/%d %s (aggr=%.2f skill=%.2f)" % [note, ai_runs, ai_wickets, over_text(ai_balls), aggr, skill])
	if ai_runs >= target or ai_balls >= TOTAL_BALLS or ai_wickets >= TOTAL_WICKETS:
		finish_match()


func _pop_result(celebrate: bool):
	result_panel.pivot_offset = result_panel.size / 2.0
	result_panel.scale = Vector2(0.7, 0.7)
	var tw = create_tween()
	tw.tween_property(result_panel, "scale", Vector2(1.05, 1.05), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(result_panel, "scale", Vector2.ONE, 0.12)
	if state == RESULT and flow.mode == "match" and not fast:
		if celebrate:
			_victory_pile()
			cam_rig.result_beat(true)
		elif not result_title.text.begins_with("TIE"):
			_quiet_walk_off()
			cam_rig.result_beat(false)
	if celebrate:
		# win shower in the team kit colour (#70)
		spawn_confetti(Vector3(0, 5, -2), 40, COL.teal)
		spawn_confetti(Vector3(3, 6, -5), 30, COL.teal)
		spawn_confetti(Vector3(-3, 6, -5), 30, COL.teal)
		spawn_confetti(Vector3(0, 7, 0), 30, COL.gold)
		# #142: fireworks volley on a win
		fireworks(Vector3(-6, 1, -6))
		await get_tree().create_timer(0.6).timeout
		fireworks(Vector3(6, 1, 4))
		await get_tree().create_timer(0.6).timeout
		fireworks(Vector3(0, 1, -10))

# #120: on a win the kids swarm the middle of the pitch and celebrate together
func _victory_pile():
	var ctr = Vector3(0, 0, 1.0)
	var n = 0
	for k in [batter, nonstriker, bowler, keeper] + fielders:
		if k and is_instance_valid(k) and k.visible and k.has_meta("chars"):
			if cam_rig.reduce_motion:
				Chars.play(k,"celebrate",1.0)
				continue
			var ang = n * 0.9
			var tgt = ctr + Vector3(cos(ang), 0, sin(ang)) * (0.6 + 0.4 * (n % 2))
			n += 1
			var tw = create_tween()
			tw.tween_property(k, "position", tgt, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			tw.tween_callback(func():
				if is_instance_valid(k):
					Chars.play(k, "celebrate", 1.0, randf() * 0.3))

func _quiet_walk_off():
	for k: Node3D in [batter,nonstriker]:
		if not k or not k.visible: continue
		Chars.play(k,"dejected",.82)
		if cam_rig.reduce_motion: continue
		var tw := create_tween()
		tw.tween_interval(.28)
		tw.tween_callback(func():
			if state == RESULT:
				k.rotation.y = PI*.5
				Chars.play(k,"field_walk",.77))
		tw.tween_property(k,"position:x",11.3 if k == batter else 9.0,1.45).set_ease(Tween.EASE_IN_OUT)


func result_margin(chase_runs: int, to_win: int, chase_wickets: int, chase_balls: int) -> String:
	if chase_runs >= to_win:
		var left_w := maxi(0,TOTAL_WICKETS-chase_wickets)
		var left_b := maxi(0,TOTAL_BALLS-chase_balls)
		return "Won by %d wicket%s (%d ball%s left)" % [left_w,"" if left_w == 1 else "s",left_b,"" if left_b == 1 else "s"]
	if chase_runs == to_win - 1: return "Scores tied"
	var short := to_win-1-chase_runs
	return "Won by %d run%s" % [short,"" if short == 1 else "s"]

func finish_match():
	state = RESULT
	chase_ticker.visible = false
	if flow.super_over and flow.super_leg == 2:
		finish_super_over_result()
		return
	if flow.chasing:
		finish_user_chase()
		return
	if ai_runs == target - 1 and not flow.super_over:
		flow.start_super_over()
		return
	var win = ai_runs < target
	meta.on_match_end(win, false)
	result_title.text = "VICTORY!" if win else "SO CLOSE!"
	result_title.add_theme_color_override("font_color", COL.gold if win else COL.rust)
	result_lines.text = "%s %d/%d (%s)\n%s %d/%d (%s)" % [ui.match_team_name(), runs, wickets, over_text(balls), ui.match_team_name(true), ai_runs, ai_wickets, over_text(ai_balls)]
	result_lines.text += "\n" + result_margin(ai_runs,target,ai_wickets,ai_balls)
	result_stats.text = "SIXES %d   FOURS %d   PERFECT %d   BEST HIT %dm\n" % [st_sixes, st_fours, st_perfect, int(st_best_dist)] + ex.scorecard_text()
	# player of the match (#130): your bat and your wickets, weighed
	var potm_impact = runs + 20 * ai_wickets
	var potm = "AARAV (YOU) - %d off %d, %d wkts" % [ex.c_runs_bat, ex.c_balls, ai_wickets]
	if not win or potm_impact < 15:
		potm = "THE OPPOSITION" if not win else "AARAV (YOU)"
	result_stats.text += "\nPLAYER OF THE MATCH: " + potm
	# career line from saved stats (#20)
	var cb = max(1, meta.stats.get("balls", 0))
	result_stats.text += "\nCAREER: %d MATCHES   BEST %d   STRIKE RATE %d" % [meta.stats.matches, meta.stats.best_score, int(100.0 * meta.stats.total_runs / cb)]
	result_panel.visible = true
	_pop_result(win)
	sfx("cheer", -4.0) if win else sfx("ooh", -8.0)
	print("[result] %s you=%d/%d ai=%d/%d" % ["WIN" if win else "LOSS", runs, wickets, ai_runs, ai_wickets])
	if win:
		spawn_confetti(Vector3(0, 6, 0), 40)
	if quit_at_result and not result_printed:
		result_printed = true
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()

func finish_super_over():
	if flow.super_leg == 1:
		flow.super_leg = 2
		start_chase(false)
		return
	finish_super_over_result()

func finish_super_over_result():
	var win: bool = ai_runs < runs
	var tie: bool = ai_runs == runs
	if tie and flow.super_round < 3:
		flow.start_super_over(true)
		return
	state = RESULT
	chase_ticker.visible = false
	result_title.text = "VICTORY!" if win else ("TIE!" if tie else "SO CLOSE!")
	result_title.add_theme_color_override("font_color", COL.gold if win else COL.rust)
	result_lines.text = "SUPER OVER %d\n%s %d/%d\n%s %d/%d" % [flow.super_round,ui.match_team_name(),runs,wickets,ui.match_team_name(true),ai_runs,ai_wickets]
	result_lines.text += "\n" + result_margin(ai_runs,runs+1,ai_wickets,ai_balls)
	result_stats.text = ex.scorecard_text()
	result_panel.visible = true
	_pop_result(win)
	sfx("cheer", -4.0) if win else sfx("ooh", -8.0)
	print("[result] SUPER OVER %s you=%d/%d ai=%d/%d" % ["WIN" if win else ("TIE" if tie else "LOSS"),runs,wickets,ai_runs,ai_wickets])
	meta.on_match_end(win, tie, win)
	flow.super_over = false
	if quit_at_result and not result_printed:
		result_printed = true
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()

func finish_user_chase():
	if story and story.is_active():
		# Story Play: regulation win/tie/loss settles in the story runtime.
		# No standard Super Over, no career stats, no fictional-team result card
		# (a historical tie clears the level; the outro says what really happened).
		state = RESULT
		chase_ticker.visible = false
		if story.is_authentic_replay(): clear_authentic_replay_callouts()
		print("[story] regulation finish: %d/%d chasing %d" % [runs, wickets, flow.chase_target])
		return
	var win = runs >= flow.chase_target
	if not win and runs == flow.chase_target - 1:
		flow.start_super_over()
		return
	meta.on_match_end(win, false)
	result_title.text = "VICTORY!" if win else "SO CLOSE!"
	result_lines.text = "%s %d/%d (%s)\n%s %d/%d (%s)\n%s" % [ui.match_team_name(),runs,wickets,over_text(balls),ui.match_team_name(true),flow.ai_first_runs,flow.ai_first_wkts,over_text(flow.ai_first_balls),result_margin(runs,flow.chase_target,wickets,balls)]
	result_title.add_theme_color_override("font_color", COL.gold if win else COL.rust)
	result_stats.text = "SIXES %d   FOURS %d   PERFECT %d   BEST HIT %dm\n" % [st_sixes, st_fours, st_perfect, int(st_best_dist)] + ex.scorecard_text()
	result_panel.visible = true
	_pop_result(win)
	sfx("cheer", -4.0) if win else sfx("ooh", -8.0)
	print("[result] %s (chasing %d) you=%d/%d" % ["WIN" if win else "LOSS", flow.chase_target, runs, wickets])
	if win:
		spawn_confetti(Vector3(0, 6, 0), 40)
	if quit_at_result and not result_printed:
		result_printed = true
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()

func finish_two_p():
	# #174: player 2's chase is over - name the winner; careers stay untouched (no meta.on_match_end)
	state = RESULT
	chase_ticker.visible = false
	var win2 = runs > flow.p1_runs
	var tie = runs == flow.p1_runs
	result_title.text = "P2 WINS!" if win2 else ("TIED!" if tie else "P1 WINS!")
	result_title.add_theme_color_override("font_color", COL.gold if not tie else COL.yellow)
	result_lines.text = "PLAYER 1: %d/%d (%s)\nPLAYER 2: %d/%d (%s)" % [flow.p1_runs, flow.p1_wkts, over_text(flow.p1_balls), runs, wickets, over_text(balls)]
	result_lines.text += "\n" + result_margin(runs,flow.chase_target,wickets,balls)
	result_stats.text = "SIXES %d   FOURS %d   PERFECT %d   BEST HIT %dm\n" % [st_sixes, st_fours, st_perfect, int(st_best_dist)] + ex.scorecard_text()
	result_stats.text += "\npass-and-play on one device"
	result_panel.visible = true
	_pop_result(not tie)
	sfx("cheer", -4.0) if not tie else sfx("ooh", -8.0)
	print("[result] 2P %s p1=%d/%d p2=%d/%d" % ["P2 WINS" if win2 else ("TIE" if tie else "P1 WINS"), flow.p1_runs, flow.p1_wkts, runs, wickets])
	spawn_confetti(Vector3(0, 6, 0), 40)
	if quit_at_result and not result_printed:
		result_printed = true
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()

# #193/#194/#195/#197: live-apply the settings-panel display options
func apply_display_opts():
	if cam_rig != null:
		cam_rig.reduce_motion = meta.low_motion
	if ui != null:
		ui.apply_accessibility(meta.high_contrast, meta.big_text)
	if meta.battery_saver:
		apply_quality(0)
		Engine.max_fps = 30
	else:
		Engine.max_fps = 60
		apply_quality(meta.battery_prev_q)
		quality_cap = meta.battery_prev_q  # #198

func ambient_batch(points: Array, shade: Color) -> MultiMeshInstance3D:
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var mesh := fx_sphere()
	mesh.material = mat(shade,true,true,shade.a)
	batch.multimesh.mesh = mesh
	batch.multimesh.instance_count = points.size()
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	return batch

func update_ambient_particles():
	var portion: float = [.30,.65,1.0][quality]
	for pair in [[mote_batch,mote_base,false],[firefly_batch,firefly_base,true]]:
		var batch: MultiMeshInstance3D = pair[0]
		if not batch: continue
		var fly: bool = pair[2]
		batch.visible = tod_name == ("dusk" if fly else "golden")
		if not batch.visible: continue
		var points: Array = pair[1]
		var count := ceili(points.size()*portion)
		batch.multimesh.visible_instance_count = count
		for i in count:
			var t := fx_clock*(.5+i*.07 if fly else .4+i*.05)
			var pulse := .65*(.7+.5*sin(t*2.6+i*2.3)) if fly else .62
			batch.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*pulse),(points[i] as Vector3)+Vector3(sin(t+i)*.5,sin(t*.7+i*2.0)*.4,cos(t*.5+i)*.3)))

func make_spectator_lod(k: Node3D, shirt: Color):
	var cheap := Node3D.new()
	var tint := Color(shirt,.99)
	cheap.position = k.position
	cheap.rotation = k.rotation
	cheap.scale = k.scale
	add_child(cheap)
	var body := add_box(cheap,Vector3(.55,.94,.36),Vector3(0,.75,0),tint)
	var head := add_sphere(cheap,.22,Vector3(0,1.57,0),Color(.67,.43,.28))
	head.mesh.radial_segments = 8
	head.mesh.rings = 4
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cheap.hide()
	crowd_lod.append({"rig":k,"proxy":cheap,"geo":k.find_children("*","MeshInstance3D",true,false)})

func update_scene_lod():
	if cam == null: return
	var away := cam.global_position
	var far: float = [19.0,28.0,60.0][quality]
	for row: Dictionary in crowd_lod:
		var rig: Node3D = row.rig
		var simpler := away.distance_squared_to(rig.global_position)>far*far
		if rig.visible == simpler:
			rig.visible = not simpler
			row.proxy.visible = simpler
			if rig.has_meta("anim"): (rig.get_meta("anim") as AnimationPlayer).active = not simpler
	for row: Dictionary in prop_lod:
		var simpler := away.distance_squared_to(row.at)>far*far
		row.proxy.visible = simpler
		for geo: Node3D in row.detail: geo.visible = not simpler

func apply_quality(q: int):
	quality = clamp(q, 0, 2)
	if rooftop_lighting: rooftop_lighting.set_quality(quality)
	# screen-space reflections on glass towers, HIGH only (#75): cheap and optional
	if env_ref != null:
		env_ref.ssr_enabled = quality == 2 and RenderingServer.get_current_rendering_method() == "forward_plus"
		if quality == 2:
			env_ref.ssr_max_steps = 16
			env_ref.ssr_fade_in = 0.2
			env_ref.ssr_fade_out = 1.6
	# shadows tuned for phones (#154): off on LOW, shorter range on MEDIUM
	if sun_light != null:
		sun_light.shadow_enabled = quality >= 1
		var mobile_tier := OS.has_feature("web") or OS.has_feature("mobile") or force_mobile_fx
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if mobile_tier or quality < 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun_light.directional_shadow_max_distance = (32.0 if quality == 2 else 22.0) if mobile_tier else (50.0 if quality == 2 else 36.0)
		for row in crowd_lod:
			for geo: GeometryInstance3D in row.geo:
				geo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if quality == 2 and not mobile_tier else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for row in prop_lod:
			for geo: GeometryInstance3D in row.detail:
				geo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if quality == 2 and not mobile_tier else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range([4,6,8][quality],sfx_pool.size()): sfx_pool[i].stop()
	lod_t = 0.0
	update_scene_lod()
	ghost_cap = 24 if quality == 2 else (12 if quality == 1 else 8)
	if skyfx and is_instance_valid(skyfx):
		for b in skyfx.birds:
			b.visible = quality == 2
		for k in skyfx.kites:
			k.visible = quality >= 1
	for i in range(rain_nodes.size()):
		var st = rain_nodes[i]
		if is_instance_valid(st):
			st.visible = rain_on and (quality == 2 or (quality == 1 and i % 2 == 0) or (quality == 0 and i % 3 == 0))
	print("[perf] quality set to %d" % quality)

func _ensure_debug():
	# #39: tuning overlay (F3): FPS/state plus fielder-to-target lines
	if debug_label != null or OS.has_feature("rxi_release") or not OS.is_debug_build():
		return
	debug_label = Label.new()
	if font:
		debug_label.add_theme_font_override("font", font)
	debug_label.add_theme_font_size_override("font_size", 13)
	debug_label.position = Vector2(10, 40)
	debug_label.modulate = COL.teal
	var cl = CanvasLayer.new()
	cl.layer = 90
	cl.add_child(debug_label)
	add_child(cl)
	debug_im = ImmediateMesh.new()
	debug_lines = MeshInstance3D.new()
	debug_lines.mesh = debug_im
	var dm = StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.vertex_color_use_as_albedo = true
	dm.no_depth_test = true
	debug_lines.material_override = dm
	add_child(debug_lines)
	debug_label.visible = false
	debug_lines.visible = false

func _debug_update(delta: float):
	if not debug_on or debug_label == null:
		return
	debug_due -= delta
	if debug_due > 0.0: return
	debug_due = .25
	debug_label.text = "FPS %d   state %d   %d/%d target %d   ball %s" % [Engine.get_frames_per_second(), state, runs, wickets, target, str(ball_pos)]
	debug_im.clear_surfaces()
	debug_im.surface_begin(Mesh.PRIMITIVE_LINES)
	for f in fielders:
		if not is_instance_valid(f):
			continue
		var tgt = ball_pos if (state == HITBALL or state == CHASE) else (fielder_home[fielders.find(f)] if fielders.find(f) < fielder_home.size() else f.position)
		debug_im.surface_set_color(COL.teal)
		debug_im.surface_add_vertex(f.global_position + Vector3(0, 1.4, 0))
		debug_im.surface_set_color(COL.gold)
		debug_im.surface_add_vertex(tgt + Vector3(0, 0.1, 0))
	debug_im.surface_end()

func _practice_target_check(v: Vector3):
	# #168: solve the landing point from the hit and score ring hits
	var g = 18.0
	var y0 = ball_pos.y
	var disc = v.y * v.y + 2.0 * g * max(0.0, y0)
	if disc <= 0.0:
		return
	var t = (v.y + sqrt(disc)) / g
	var land = ball_pos + v * t
	if practice_targets == null:
		return
	for ring in practice_targets.get_children():
		if not ring is MeshInstance3D:
			continue
		var d2 = Vector2(land.x - ring.position.x, land.z - ring.position.z).length()
		var key = ring.get_instance_id()
		if d2 < 2.3 and target_cool.get(key, -99.0) < Time.get_ticks_msec() / 1000.0 - 6.0:
			target_cool[key] = Time.get_ticks_msec() / 1000.0
			show_callout("TARGET SMASHED!", COL.gold)
			sfx("cheer", -6.0)
			spawn_confetti(ring.position + Vector3(0, 1.0, 0), 14, COL.gold)

func set_lefty(v: bool):
	# #51: mirror the batter's rig and the whole aim map
	lefty = v
	if batter:
		batter.scale.x = -abs(batter.scale.x) if v else abs(batter.scale.x)
		batter.position.x = striker_home().x
	if batter_guard:
		batter_guard.position.x = guard_x()

func surface_at(p: Vector3) -> String:
	# #3: the rubber pitch mat, a grass patch by the east planters, concrete elsewhere
	if abs(p.x) <= 1.35 and p.z >= -2.0 and p.z <= 7.5:
		return "mat"
	if p.x >= 11.0 and p.x <= 17.5 and p.z >= 1.0 and p.z <= 7.0:
		return "grass"
	return "concrete"

func _spawn_vent_smoke():
	# #72: soft steam drifting from the rooftop vents
	for spot in vent_spots:
		var p = GPUParticles3D.new()
		p.amount = 10
		p.lifetime = 4.0
		p.preprocess = 4.0
		var pm = ParticleProcessMaterial.new()
		pm.direction = Vector3(0, 1, 0)
		pm.spread = 14.0
		pm.initial_velocity_min = 0.5
		pm.initial_velocity_max = 1.1
		pm.gravity = Vector3(0, 0.18, 0)
		pm.scale_min = 0.9
		pm.scale_max = 2.4
		pm.color = Color(0.78, 0.8, 0.86, 0.35)
		p.process_material = pm
		var qm = QuadMesh.new()
		qm.size = Vector2(1.1, 1.1)
		var smat = StandardMaterial3D.new()
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.albedo_color = Color(0.78, 0.8, 0.86, 0.18)
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		qm.material = smat
		p.draw_pass_1 = qm
		p.position = spot
		add_child(p)

func _process(delta):
	_bat_drag_update(delta)
	_debug_update(delta)
	fx_clock += delta
	lod_t -= delta
	if lod_t <= 0.0:
		lod_t = .20
		update_scene_lod()
	update_ambient_particles()
	for cs2 in cshadow_nodes:
		cs2.visible = skyline_i != 0 and ["day", "golden", "sunset"].has(tod_name)
		if cs2.visible:
			cs2.position.x += delta * 0.55
			if cs2.position.x > 38.0:
				cs2.position.x = -38.0
	if rain_on:
		lightning_t -= delta
		if lightning_t <= 0.0:
			lightning_t = randf_range(6.0, 14.0)
			lightning_flash.visible = true
			get_tree().create_timer(0.12).timeout.connect(func(): lightning_flash.visible = false)
			if randf() < 0.35:
				get_tree().create_timer(0.25).timeout.connect(func(): lightning_flash.visible = true)
				get_tree().create_timer(0.33).timeout.connect(func(): lightning_flash.visible = false)
	for pd2 in puddle_nodes:
		var pm3 = pd2.material_override as StandardMaterial3D
		if rain_on:
			pd2.visible = true
			pm3.albedo_color.a = min(0.85, pm3.albedo_color.a + delta * 0.25)
		else:
			pm3.albedo_color.a = max(0.0, pm3.albedo_color.a - delta * 0.5)
			if pm3.albedo_color.a <= 0.01:
				pd2.visible = false
	rainbow_node.visible = rain_on and ["day", "golden", "sunset"].has(tod_name)
	for hz2 in haze_nodes:
		hz2.visible = tod_name == "day" and not rain_on
		if hz2.visible:
			(hz2.material_override as StandardMaterial3D).uv1_offset.y -= delta * 0.35
	# #233: floodlights warm up with a staggered flicker when night falls
	var night_now2 = tod_name == "night"
	night_warmup = (night_warmup + delta) if night_now2 else 0.0
	for i in range(flood_nodes.size()):
		var fn2 = flood_nodes[i]
		if not night_now2:
			fn2.visible = false
		elif night_warmup < 3.4:
			var wt = night_warmup - i * 0.25
			fn2.visible = wt > 0.0 and (wt > 1.6 or fmod(wt * 7.0 + i * 0.5, 1.0) > 0.45)
		else:
			fn2.visible = true
	if tod_name == "sunset":
		glint_t -= delta
		if glint_t <= 0.0:
			glint_t = randf_range(15.0, 25.0)
			glint_active = true
	if glint_active:
		glint_quad.visible = true
		glint_quad.position.x += delta * 28.0
		var ga = 1.0 - abs(glint_quad.position.x / 35.0)
		(glint_quad.material_override as StandardMaterial3D).albedo_color.a = 0.4 * clamp(ga, 0.0, 1.0)
		if glint_quad.position.x > 35.0:
			glint_active = false
			glint_quad.visible = false
			glint_quad.position.x = -35.0
	if ambient_cycle:
		ambient_t += delta
		if ambient_t >= 8.0:
			ambient_t = 0.0
			ambient_i = (ambient_i + 1) % 5
			set_time_of_day(["day", "golden", "sunset", "dusk", "night"][ambient_i])
	if rp != null:
		if rp.tick(delta):
			return
		if flow.mode == "match" and not fast:
			rp.record(delta)
	_replay_update(delta)
	# #99: title-screen turntable - the batter slowly rotates under a spotlight
	var _tt = ui != null and ui.screens.has("title") and ui.screens["title"].visible
	if _tt:
		if turntable_spot:
			turntable_spot.visible = true
		if batter:
			batter.rotation.y += delta * 0.7
	elif on_title:
		if turntable_spot:
			turntable_spot.visible = false
		if batter:
			batter.rotation.y = PI
	on_title = _tt
	_traffic_update(delta)
	# step-out (#54): press LOFT against a spinner and the batter advances
	if state == FLIGHT and loft and not stepped_out and dd.get("name", "") == "SPIN" and batter:
		stepped_out = true
		step_out_t = 0.0
		step_out_start = batter.position.z
		show_callout("STEP OUT!", COL.teal)
	if step_out_t >= 0.0 and state == FLIGHT:
		step_out_t += delta
		batter.position.z = lerpf(step_out_start,batter_home.z-.85,clampf(step_out_t/.22,0,1))
		if step_out_t >= .22: step_out_t = -1.0
	# #198: frame-rate adaptive effect scaling - steps effects down under
	# sustained load and restores them when the frame rate recovers; never
	# above the player's configured cap, never while BATTERY saver is on
	if seed_arg < 0 and not (meta != null and meta.battery_saver):
		var fps_now = Engine.get_frames_per_second()
		if auto_q_cd > 0.0:
			auto_q_cd -= delta
		elif fps_now < 40.0 and quality > 0:
			low_fps_t += delta
			good_fps_t = 0.0
			if low_fps_t > 3.0:
				low_fps_t = 0.0
				auto_q_cd = 5.0
				apply_quality(quality - 1)
				if meta != null: meta.show_toast("PERF: EFFECTS BALANCED")
		elif fps_now > 55.0 and quality < quality_cap:
			good_fps_t += delta
			low_fps_t = 0.0
			if good_fps_t > 8.0:
				good_fps_t = 0.0
				auto_q_cd = 5.0
				apply_quality(quality + 1)
				if meta != null: meta.show_toast("PERF: EFFECTS RESTORED")
		else:
			low_fps_t = 0.0
			good_fps_t = 0.0
	elapsed += delta
	_flicker(delta)
	if pose_test != "" and state == TITLE and elapsed > 0.4:
		start_match()
	if face_test and state == TITLE and elapsed > 0.4:
		start_match()
	if face_test and not face_done and state != TITLE and elapsed > 1.5:
		face_done = true  # test flag: park the camera in front of the striker's face
		if ui: ui.goto("")
		var head = batter.global_position + Vector3(0, 2.2, 0)
		var fwd = batter.global_transform.basis.z.normalized()
		cam.global_position = head + fwd * 1.1 + Vector3(0.1, -0.06, 0)
		cam.look_at(head + Vector3(0, -0.04, 0), Vector3.UP)
		freeze_t = 99.0
	if swap_test and not swap_done and state != TITLE and elapsed > (0.6 if pose_test != "" else 2.0):
		swap_done = true  # test flag: force one strike swap, as after an odd run
		swap_strike()
		print("swap-test: new striker bat visible=", batter.get_meta("bat").visible if batter.has_meta("bat") else "n/a")
	if pose_test != "" and elapsed > 1.0 and swing_age >= 1.0 and elapsed < 1.2:
		shot_kind = pose_test
		swing_age = 0.0
		Chars.play(batter, "bat_" + pose_test, 1.0)
	if bowler_test != "" and elapsed > 1.0 and not bowler_test_done:
		bowler_test_done = true
		var bt = bowler_test.split(",")
		bowler.position = Vector3(0, 0, 1.5)
		bowler.rotation_degrees.y = float(bt[1]) if bt.size() > 1 else 0.0
		Chars.play(bowler, bt[0], 0.45)
		freeze_t = 99.0
	if swipe_test != "" and state == FLIGHT and ball_live and ball_pos.z > 3.6 and not resolved and swing_age > 0.45 and not swipe_test_done:
		swipe_test_done = true
		var sv = swipe_test.split(",")
		inject_swipe(sv[0].to_float(), sv[1].to_float())
	if state == BETWEEN:
		swipe_test_done = false
	if perf_test and elapsed > 3.0:
		perf_test = false
		var cnt := {}
		var tot := 0
		var vis := 0
		for n in find_children("*", "MeshInstance3D", true, false):
			tot += 1
			if n.is_visible_in_tree():
				vis += 1
				var key = n.mesh.get_class() + ":" + (n.get_parent().name if n.get_parent() != self else "root") + (":S" if n.cast_shadow != 0 else "")
				cnt[key] = cnt.get(key, 0) + 1
		var keys = cnt.keys()
		keys.sort_custom(func(a, b): return cnt[a] > cnt[b])
		print("[perf] meshinstances total=%d visible=%d" % [tot, vis])
		for k in keys.slice(0, 12):
			print("[perf]   %s = %d" % [k, cnt[k]])
		print("[perf] draw_calls=%d objects=%d primitives=%d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	if bowled_test and (state == BETWEEN or bowl.active):
		print("[testhook] bowled fired state=%d active=%s" % [state, str(bowl.active)])
		bowled_test = false
		show_callout("BOWLED!", COL.red)
		break_stumps(Z_STUMPS, Vector3(0, 0, 1))
		cam_rig.stump_cut(Vector3(0, 0, Z_STUMPS), Vector3(0, 0, 1))
		sfx("stumps", -5.0)
	if catch_test and (state == BETWEEN or bowl.active):
		print("[testhook] catch fired state=%d active=%s" % [state, str(bowl.active)])
		catch_test = false
		var cf = fielders[0]
		ball_pos = cf.position + Vector3(2.0, 1.2, -1.0)
		ball_vel = Vector3(-6, -1, 2)
		if keeper_test:
			cf = keeper
			keeper_home = keeper.position
			ball_pos = Vector3(0.7, 1.0, 9.0)
			ball_vel = Vector3(0.5, 0.2, 11.0)
		catch_cinematic(cf)
		show_callout("CAUGHT!", COL.red)
	if banner_test and elapsed > 2.0:
		banner_test = false
		show_callout("SIX!", COL.gold)
		fireworks(Vector3(ball_pos.x, 2.0, ball_pos.z))
		parapet_glow()
	if pause_at > 0.0 and not pause_done and elapsed >= pause_at:
		pause_done = true
		_on_pause()
	if shot_dir != "" and shot_i < shot_times.size() and elapsed >= shot_times[shot_i]:
		var p = "%s/shot%d.png" % [shot_dir, shot_i + 1]
		shot_i += 1
		save_shot(p)
		if shot_i >= shot_times.size():
			await get_tree().create_timer(0.4).timeout
			get_tree().quit()
	if catch_hold > 0.0:
		catch_hold -= delta
		if catch_hb != null:
			ball.visible = false
		else:
			ball.visible = true
			ball.position = ball.position.lerp(catch_hand, 0.25)
		if catch_hold <= 0.0 and catch_hb != null:
			held_hb = catch_hb  # stays in the hand until the next delivery
			catch_hb = null
	var d = min(delta, 0.10) * (6.0 if fast else 1.0)
	var play_dt := minf(delta,.12) * (6.0 if fast else 1.0)
	if state == PAUSED:
		return
	if freeze_t > 0:
		freeze_t -= delta
		return
	anim_t += d
	for i in range(clouds.size()):
		clouds[i].position.x += d * 0.35
		if clouds[i].position.x > 70:
			clouds[i].position.x = -70
	for i in range(cloths.size()):
		cloths[i].rotation_degrees.x = sin(anim_t * 1.8 + i * 1.3) * 9.0 * gust_mult()
	# #260: the pitchside elder wafts his fan
	if elder_fan_pivot != null:
		elder_fan_pivot.rotation.x = -0.55 + sin(anim_t * 2.0) * (0.0 if (cam_rig != null and cam_rig.reduce_motion) else 0.4)
	# #261: the sleeping dog's flank rises and falls
	if dog_body != null:
		dog_body.scale.y = 0.6 + sin(anim_t * 1.1) * (0.0 if (cam_rig != null and cam_rig.reduce_motion) else 0.035)
	# #265: the team flag waves over the crowd roof
	for i265b in range(flag_strips.size()):
		flag_strips[i265b].rotation.y = sin(anim_t * 2.4 + i265b * 0.9) * (0.05 if (cam_rig != null and cam_rig.reduce_motion) else 0.28)
	# #267: the peepal canopy sways gently
	if peepal != null:
		peepal.rotation.z = sin(anim_t * 0.8) * (0.0 if (cam_rig != null and cam_rig.reduce_motion) else 0.015)
	# #234: pennant bunting flutters in the rooftop breeze
	for i in range(pennants.size()):
		var pn = pennants[i]
		pn["n"].rotation.z = 0.78 + sin(anim_t * 2.4 + pn["ph"]) * 0.30 * gust_mult()
	# #232: the kid's kite bobs and tugs on its string over the crowd roof
	if kid_kite != null:
		kid_kite.position.y = 11.5 + sin(anim_t * 0.9) * 0.35
		kid_kite.position.x = -16.5 + sin(anim_t * 0.53 + 1.2) * 0.5
		kid_kite.rotation.z = sin(anim_t * 0.7 + 0.5) * 0.12
	# #222: mynas peck at the outfield while they are on the ground
	for m in mynas:
		if not m["flying"] and is_instance_valid(m["n"]):
			m["n"].rotation.x = 0.5 * pow(maxf(0.0, sin(anim_t * 2.1 + m["ph"])), 3.0)
	# #223: the charpai dog raises its head in a slow doze cycle, tail thumps while up
	if dog_head != null and is_instance_valid(dog_head):
		var d_lift = maxf(0.0, sin(anim_t * 0.45)) * (0.35 if (cam_rig != null and cam_rig.reduce_motion) else 1.0)
		dog_head.rotation.z = d_lift * 0.7
		dog_head.position.y = 0.24 + d_lift * 0.10
		if dog_tail != null and is_instance_valid(dog_tail):
			dog_tail.rotation.y = sin(anim_t * 6.0) * 0.45 * (1.0 if d_lift > 0.25 else 0.0)
	# #238: the roof turbine vent spins steadily in the breeze
	if vent_head != null and is_instance_valid(vent_head):
		vent_head.rotation.y = anim_t * 1.4
	# #239: the crow commutes on a slow loop, flapping only in flight
	if crow_node != null and is_instance_valid(crow_node):
		var ct = fmod(anim_t, 30.0)
		var flying = false
		if ct < 5.0:
			var cu = ct / 5.0
			crow_node.position = CROW_HOME.lerp(CROW_AWAY, cu) + Vector3(0, sin(cu * PI) * 1.6, 0)
			crow_node.rotation.y = atan2(CROW_AWAY.x - CROW_HOME.x, CROW_AWAY.z - CROW_HOME.z)
			flying = true
		elif ct < 18.0:
			crow_node.position = CROW_AWAY
			crow_node.rotation.y = 0.6
		elif ct < 23.0:
			var cu2 = (ct - 18.0) / 5.0
			crow_node.position = CROW_AWAY.lerp(CROW_HOME, cu2) + Vector3(0, sin(cu2 * PI) * 1.6, 0)
			crow_node.rotation.y = atan2(CROW_HOME.x - CROW_AWAY.x, CROW_HOME.z - CROW_AWAY.z)
			flying = true
		else:
			crow_node.position = CROW_HOME
			crow_node.rotation.y = 2.4
		var flap = sin(anim_t * 14.0) * 0.7 if flying else 0.12
		crow_wing_l.rotation.z = flap
		crow_wing_r.rotation.z = -flap
	# #225: the hot air balloon only flies at golden hour and sunset
	if balloon_node != null and is_instance_valid(balloon_node):
		var bal_on = (tod_name == "golden" or tod_name == "sunset")
		balloon_node.visible = bal_on
		if bal_on:
			balloon_node.position = Vector3(-80.0 + fposmod(anim_t * 1.1, 160.0), 58.0 + sin(anim_t * 0.12) * 2.0, -95.0)
			balloon_node.rotation.y = anim_t * 0.05
	# #229: the metro crosses the far skyline at dusk and night, windows warm
	if train_node != null and is_instance_valid(train_node):
		var tr_on = tod_name == "dusk" or tod_name == "night"
		train_node.visible = tr_on
		if tr_on:
			train_node.position.x = -115.0 + fposmod(anim_t * 4.5, 250.0)
	# #231: the tyre swing sways on the krishnachura branch
	if swing_node != null and is_instance_valid(swing_node):
		swing_node.rotation.z = sin(anim_t * 0.8) * 0.07
		swing_node.rotation.x = cos(anim_t * 0.61) * 0.045
	# gentle palm sway: weather-scaled, softened under LOW MOTION
	var sway_amt = (1.7 if rain_on else 1.0) * (0.3 if (cam_rig != null and cam_rig.reduce_motion) else 1.0) * gust_mult()
	for f in palm_fronds:
		if is_instance_valid(f["n"]):
			f["n"].rotation.z = f["base"] + sin(anim_t * 1.1 + f["ph"]) * 0.05 * sway_amt
	# #207: the keeper shuffles in anticipation while the bowler runs in
	if state == BOWL_RUNUP and keeper != null:
		var ksh = 0.3 if (cam_rig != null and cam_rig.reduce_motion) else 1.0
		keeper.position.x = keeper_home.x + sin(anim_t * 7.0) * 0.14 * ksh
	# #208: perched birds rock gently and hop now and then
	for i2 in range(perch_birds.size()):
		var bd3 = perch_birds[i2]
		if bd3["n"].visible:
			bd3["n"].rotation_degrees.z = sin(anim_t * 2.2 + i2 * 2.4) * 6.0
			bd3["n"].position.y = bd3["home"].y + pow(max(0.0, sin(anim_t * 0.9 + i2 * 2.6)), 24.0) * 0.18
	# #210: the lit-window silhouette drifts past slowly
	if sil_node != null and win_nodes.size() > 0:
		sil_node.visible = win_nodes[0].visible
		if sil_node.visible:
			sil_node.position.x = sil_base_x + sin(anim_t * 0.13) * 0.22
	# #211: lantern strings bob gently in the wind
	for i3 in range(string_bulbs.size()):
		var sb = string_bulbs[i3]
		if sb["n"].visible:
			sb["n"].position = sb["home"] + sb["ax"] * (sin(anim_t * 1.4 + i3 * 0.9) * 0.05 * sway_amt)
	# #213: whirlybird spins with the wind, faster in rain, LOW MOTION softened
	if whirly.has("head") and is_instance_valid(whirly["head"]):
		whirly["head"].rotation.y += delta * (2.6 if rain_on else 1.2) * (0.35 if (cam_rig != null and cam_rig.reduce_motion) else 1.0)
	# #214: gutter drips fall only while it rains
	for d2 in drip_nodes:
		var dn: MeshInstance3D = d2["n"]
		if not rain_on:
			dn.visible = false
			continue
		dn.visible = true
		var dcy = fmod(anim_t * d2["sp"] + d2["ph"], 1.0)
		dn.position.y = d2["top"] - dcy * d2["fall"]
		(dn.material_override as StandardMaterial3D).albedo_color.a = 0.5 * (1.0 - dcy * 0.6)
	# #218: planter bushes bob in the wind, rain-amplified, LOW MOTION softened
	for bn2 in bush_nodes:
		var bsh5: MeshInstance3D = bn2["n"]
		if not is_instance_valid(bsh5):
			continue
		bsh5.position.y = bn2["y0"] + sin(anim_t * 1.6 + bn2["ph"]) * 0.03 * sway_amt
		var bsq = 1.0 + sin(anim_t * 1.6 + bn2["ph"]) * 0.035 * sway_amt
		bsh5.scale = Vector3(bsq, 2.0 - bsq, bsq)
	# #217: moths orbit the lantern strings when the bulbs are on
	var bulbs_on = string_bulbs.size() > 0 and string_bulbs[0]["n"].visible
	for mo2 in moth_nodes:
		var mn3: MeshInstance3D = mo2["n"]
		mn3.visible = bulbs_on
		if bulbs_on:
			var mph = mo2["ph"]
			mn3.position = mo2["home"] + Vector3(sin(anim_t * 3.1 + mph) * mo2["r"], sin(anim_t * 4.3 + mph * 2.0) * 0.12, cos(anim_t * 2.7 + mph) * mo2["r"] * 0.6)
	# #219: the rooftop ad panel drifts through a neon palette at night
	if ad_panel != null and ad_mat != null:
		ad_panel.visible = skyline_i != 0 and tod_name in ["sunset", "dusk", "night"]
		if ad_panel.visible:
			ad_mat.albedo_color = Color.from_hsv(fmod(anim_t * 0.03, 1.0), 0.75, 1.0)
			ad_mat.emission = ad_mat.albedo_color
	# #220: crane beacon beam sweeps the skyline at night
	if beacon_sweep != null:
		beacon_sweep.visible = (tod_name == "night")
		if beacon_sweep.visible:
			beacon_sweep.rotation.y += delta * 0.22 * (0.35 if (cam_rig != null and cam_rig.reduce_motion) else 1.0)
	# #204: trigger the delayed warm-up once the skyline cut hands back
	if warm_t > 0.0:
		warm_t -= d
		if warm_t <= 0.0:
			var warm = fielders.duplicate()
			warm.shuffle()
			for wi in range(min(2, warm.size())):
				Chars.play_oneshot_then_idle(warm[wi], ["catch", "bowl"][wi % 2], "keeper_ready", 0.8)
				warm[wi].set_meta("last_clip", "keeper_ready")
	# #202: blossom petals drift off the pergola vine and krishnachura at golden
	# and sunset; they always drift outward (-x, away from the pitch) so they
	# never cross the ball line, and never spawn at LOW quality
	# (petals are ~10 tiny boxes: cheap enough to keep at every quality tier)
	if (tod_name == "golden" or tod_name == "sunset") and petals != null:
		petal_t -= d
		if petal_t <= 0.0 and petals.size() < (6 if quality == 0 else 12):
			petal_t = 1.4 if (cam_rig != null and cam_rig.reduce_motion) else 0.7
			var src = PETAL_SRCS[randi() % PETAL_SRCS.size()]
			var pq = add_box(self, Vector3(0.2, 0.03, 0.14), src + Vector3(randf_range(-1.2, 1.2), randf_range(-0.2, 0.2), randf_range(-1.0, 1.0)), Color(1.0, 0.50, 0.75))
			petals.append({"n": pq, "life": 5.0, "ph": randf() * TAU})
	for i in range(petals.size() - 1, -1, -1):
		var pt = petals[i]
		if not is_instance_valid(pt["n"]):
			petals.remove_at(i)
			continue
		pt["life"] -= d
		var n3 = pt["n"]
		n3.position += Vector3(-0.45 + sin(anim_t * 2.0 + pt["ph"]) * 0.25, -0.4, -0.12) * d
		n3.rotation.y += d * 1.5
		n3.rotation.z = sin(anim_t * 2.4 + pt["ph"]) * 0.6
		if pt["life"] < 1.0:
			n3.scale = Vector3.ONE * maxf(pt["life"], 0.05)
		if pt["life"] <= 0.0 or n3.position.y < 0.15:
			n3.queue_free()
			petals.remove_at(i)
	if batter and not (waiting_for_guard and state == BETWEEN):
		batter.position.y = 0.03 + 0.03 * sin(anim_t * 2.2)
	update_batter_pose(d)
	if run_t > 0.0:
		run_t -= d
		batter.rotation_degrees.y = run_face_s
		nonstriker.rotation_degrees.y = run_face_n
		batter.position.y = abs(sin(anim_t * 15.0)) * 0.15
		nonstriker.position.y = abs(sin(anim_t * 15.0 + 1.0)) * 0.15
	var shake_off = Vector3.ZERO
	if shake_t > 0:
		shake_t -= delta
		shake_off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.12 * shake_t
	if not cam_rig.update(d, shake_off):
		cam.position = cam_base + shake_off
		if state == TITLE:  # #175: slow cinematic camera drift behind the title
			title_t += delta
			cam.position += Vector3(sin(title_t * 0.11) * 0.55, sin(title_t * 0.07) * 0.18, 0.0)
			cam.look_at(BAT_LOOK + Vector3(sin(title_t * 0.09) * 0.9, sin(title_t * 0.06) * 0.22, 0.0), Vector3.UP)
	match state:
		BOWL_RUNUP:
			if consult_time > 0.0:
				consult_time = maxf(0.0, consult_time - d)
				if consult_time == 0.0:
					if wet_prep > 0.0:
						Chars.play(batter,"bat_wet_wipe",1.4)
					else:
						start_tap_runup()
				return
			if wet_prep > 0.0:
				wet_prep = maxf(0.0, wet_prep - d)
				if wet_prep == 0.0:
					start_tap_runup()
			else:
				runup_t += d
			var st = clamp(runup_t / bstyle.dur, 0.0, 1.0)
			if bat_setup_player and wet_prep <= 0.0:
				bat_setup_player.seek(minf(st, 0.999), true)
			while bat_tap_index < Chars.Teen.BAT_TAP_MARKS.size() and st >= Chars.Teen.BAT_TAP_MARKS[bat_tap_index]:
				if bat_tap_index == 0 and batter_guard and not batter_guard.visible:
					reveal_guard()
				sfx("tap", -15.0, 1.08 - 0.05 * bat_tap_index)
				bat_tap_index += 1
			if wet_prep <= 0.0:
				animate_bowler_approach(bstyle, runup_t)
			if runup_t >= bstyle.dur:
				state = BOWL_ARM
				arm_t = 0.0
				bat_setup_player = null
				Chars.play(batter, "bat_trigger")
				backup_at_gather()
				begin_bowler_arm(bstyle)
		BOWL_ARM:
			arm_t = minf(arm_t + d, float(bstyle.release))
			animate_bowler_arm(bstyle, arm_t)
			if arm_t >= float(bstyle.release):
				deliver()
				state = FLIGHT
				continue_bowler_action(bstyle)
		FLIGHT, HITBALL:
			advance_live_clock(d)

		BETWEEN:
			between_t += d
			if between_t >= (0.5 if fast else 1.1) and catch_hold <= 0.0 and not waiting_for_guard and not rp.pending and (not bowler_walk_tw or not bowler_walk_tw.is_running()):
				next_ball()
		CHASE:
			chase_t += d
			if chase_t >= (0.15 if fast else 0.6):
				chase_t = 0.0
				chase_step()

	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		loft = true
		if not btn_loft.button_pressed:
			btn_loft.set_pressed_no_signal(true)
	update_run_button()
	update_fx(d)
	if ball_shadow and is_instance_valid(ball_shadow) and ball:
		ball_shadow.visible = ball.visible
		ball_shadow.position = Vector3(ball_pos.x, 0.02, ball_pos.z)
		var bh = clamp(ball_pos.y, 0.0, 12.0)
		var bsc = lerp(1.0, 0.35, bh / 12.0)
		ball_shadow.scale = Vector3(bsc, 0.06, bsc)
	if aim_ring and aim_ring.visible:
		var ap = 1.0 + 0.12 * sin(anim_t * 9.0)
		aim_ring.scale = Vector3(ap, 1.0, ap)
	if rain_on:
		for st in rain_nodes:
			if not is_instance_valid(st):
				continue
			st.position.y -= d * 15.0
			st.position.x += d * 3.5
			if st.position.y < 0.0:
				st.position.y = 12.0
				st.position.x = randf_range(-24, 24)
				st.position.z = randf_range(-26, 12)
# The Web renderer can miss frames. Carry remainder between renders and test
# contact, pickups and leg completion on one common fixed-time clock.
func advance_live_clock(d: float) -> int:
	live_clock = minf(live_clock+d,.31)
	var n := 0
	while live_clock + 0.0000001 >= LIVE_TICK and state in [FLIGHT,HITBALL]:
		live_clock = maxf(0.0,live_clock-LIVE_TICK)
		n += 1
		advance_swing(LIVE_TICK)
		if runs_started and (state == HITBALL or not running_extra.is_empty()):
			advance_live_runs(LIVE_TICK)
		if state == HITBALL:
			played_ball_age += LIVE_TICK
		if state == FLIGHT:
			if keeper_exchange.is_empty() or keeper_exchange.get("phase") == "bye_chase":
				step_ball(LIVE_TICK)
			else:
				advance_keeper_exchange(LIVE_TICK)
		elif pickup.is_empty():
			step_ball(LIVE_TICK)
			if pickup.is_empty() and state == HITBALL and trapped_age <= 0.0:
				move_fielders(LIVE_TICK)
		else:
			advance_pickup(LIVE_TICK)
		# Recovery is a last resort, after giving ordinary fielding the full tick.
		if state == HITBALL and ball_live and played_ball_age >= PLAYED_BALL_SAFETY_TIME:
			settle_stalled_play()
		if state == FLIGHT and auto_play and bot_mode not in ["human","none"] and ball_live and not resolved and swing_age > .45 and ball_pos.z > Z_CONTACT - 1.6 and ball_vel.z > 0.0:
			aim_idx = rng.randi_range(0,4)
			update_aim_hud()
			loft = rng.randf() < .30
			_on_swing()
	if state not in [FLIGHT,HITBALL]: live_clock = 0.0
	return n

# Fallback root/body poses for legacy meshes. The teen rig plays the locked authored clip.
var shot_kind = "drive"
const SHOT_POSES = {
	"drive": {"y": 105.0, "z": -10.0, "body_yaw": -15.0, "lean": 4.0, "hop": 0.0, "dur": 0.26},
	"pull": {"y": 160.0, "z": -80.0, "body_yaw": 40.0, "lean": 8.0, "hop": 0.0, "dur": 0.22},
	"cut": {"y": 30.0, "z": -65.0, "body_yaw": -30.0, "lean": -8.0, "hop": 0.0, "dur": 0.2},
	"late_cut": {"y": 30.0, "z": -65.0, "body_yaw": -30.0, "lean": -8.0, "hop": 0.0, "dur": 0.2},
	"loft": {"y": 25.0, "z": 125.0, "body_yaw": -20.0, "lean": -14.0, "hop": 0.12, "dur": 0.3},
	"lofted_on": {"y": 25.0, "z": 125.0, "body_yaw": 22.0, "lean": -14.0, "hop": 0.12, "dur": 0.3},
	"defend": {"y": 20.0, "z": 12.0, "body_yaw": -5.0, "lean": 10.0, "hop": 0.0, "dur": 0.18},
	"dab": {"y": 20.0, "z": 12.0, "body_yaw": -4.0, "lean": 10.0, "hop": 0.0, "dur": 0.18},
	"straight_drive": {"y": 92.0, "z": -4.0, "body_yaw": -4.0, "lean": 9.0, "hop": 0.0, "dur": 0.27},
	"cover_drive": {"y": 128.0, "z": 18.0, "body_yaw": -38.0, "lean": 6.0, "hop": 0.0, "dur": 0.28},
	"on_drive": {"y": 78.0, "z": -28.0, "body_yaw": 28.0, "lean": 6.0, "hop": 0.0, "dur": 0.25},
	"hook": {"y": 178.0, "z": -100.0, "body_yaw": 62.0, "lean": 14.0, "hop": 0.1, "dur": 0.2},
	"glance": {"y": 58.0, "z": -34.0, "body_yaw": 36.0, "lean": -2.0, "hop": 0.0, "dur": 0.2},
	"flick": {"y": 58.0, "z": -34.0, "body_yaw": 42.0, "lean": -2.0, "hop": 0.0, "dur": 0.2},
	"fine_glance": {"y": 58.0, "z": -34.0, "body_yaw": 30.0, "lean": -2.0, "hop": 0.0, "dur": 0.2},
	"sweep": {"y": 150.0, "z": -42.0, "body_yaw": 34.0, "lean": 28.0, "hop": -0.06, "dur": 0.26},
	"reverse_sweep": {"y": 20.0, "z": -48.0, "body_yaw": -34.0, "lean": 30.0, "hop": -0.07, "dur": 0.26},
	"scoop": {"y": 175.0, "z": 150.0, "body_yaw": 20.0, "lean": 24.0, "hop": -0.04, "dur": 0.24},
	"ramp": {"y": 175.0, "z": 150.0, "body_yaw": -8.0, "lean": 24.0, "hop": -0.04, "dur": 0.24},
	"helicopter": {"y": 330.0, "z": 120.0, "body_yaw": 90.0, "lean": -10.0, "hop": 0.14, "dur": 0.34},
	"slog": {"y": 200.0, "z": 145.0, "body_yaw": 55.0, "lean": -18.0, "hop": 0.16, "dur": 0.3},
	"loft_cover": {"y": 112.0, "z": 122.0, "body_yaw": -34.0, "lean": -12.0, "hop": 0.12, "dur": 0.3},
	"upper_cut": {"y": 12.0, "z": 150.0, "body_yaw": -36.0, "lean": -10.0, "hop": 0.1, "dur": 0.24},
}

func _trail_dot(ay: float, az: float, _st: float, life := 0.22):
	if batter == null: return
	var a := deg_to_rad(ay)
	var loc := Vector3(0.30+1.35*sin(a),1.25+0.35*sin(deg_to_rad(az)),-0.15-1.35*cos(a))
	spawn_ghost(batter.to_global(loc),.13,life)

var hifive_t := 0.0
# #121: the batters meet mid-pitch for a high-five on a team milestone
func _high_five():
	if flow.mode != "match" or batter == null or nonstriker == null or (match_card and match_card.solo):
		return
	if not batter.has_meta("chars") or not nonstriker.has_meta("chars"):
		return
	hifive_t = 2.0
	var bh = batter.position
	var nh = nonstriker.position
	var mid = (bh + nh) * 0.5
	cam_rig.close_up(mid)  # #187: batter close-up after the milestone
	for pair in [[batter, mid + Vector3(0, 0, 0.7), bh], [nonstriker, mid - Vector3(0, 0, 0.7), nh]]:
		var k: Node3D = pair[0]
		var tw = create_tween()
		tw.set_speed_scale(1.0 / maxf(Engine.time_scale, 0.1))  # walk runs in real time even during a slow-mo beat
		tw.tween_property(k, "position", pair[1], 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(func():
			if is_instance_valid(k):
				k.look_at(Vector3(mid.x, k.position.y, mid.z), Vector3.UP)
				Chars.play_oneshot_then_idle(k, "highfive"))
		tw.tween_interval(1.0)
		tw.tween_property(k, "position", pair[2], 0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)

func update_batter_pose(d: float):
	if waiting_for_guard and state == BETWEEN:
		return
	if hifive_t > 0.0:
		hifive_t -= d
		return
	if swing_age >= 1.0:
		var tapx := 0.0
		if state == BOWL_RUNUP and batter and not batter.has_meta("teen"):
			var progress: float = runup_t / float(bstyle.dur)
			for t in Chars.Teen.BAT_TAP_MARKS:
				tapx = maxf(tapx, 24.0 * maxf(0.0, 1.0 - absf(progress - t + 0.10) / 0.10))
		bat_pivot.rotation_degrees = Vector3(tapx, -55 + 6.0 * sin(anim_t * 1.7), 30)
		if batter:
			batter.rotation_degrees = Vector3(0, 180, 0)
			if state in [BOWL_RUNUP, BOWL_ARM, FLIGHT] or (state == BETWEEN and stance_return and stance_return.is_running()):
				batter.position.y = 0.0
		return
	swing_age += d
	if batter and batter.has_meta("teen"):
		batter.rotation_degrees = Vector3(0, 180, 0)
		batter.position.y = 0.0
		return
	var p = SHOT_POSES.get(shot_kind, SHOT_POSES["drive"])
	var st = clamp(swing_age / p["dur"], 0.0, 1.0)
	st = st * st * (3.0 - 2.0 * st)
	var back = clamp((swing_age - 0.55) / 0.45, 0.0, 1.0)
	var k = st * (1.0 - back)
	bat_pivot.rotation_degrees.y = lerp(-55.0, p["y"], k)
	bat_pivot.rotation_degrees.z = lerp(30.0, p["z"], k)
	if k > 0.06 and back <= 0.0 and swing_age < 0.5 and not fast:
		_trail_dot(bat_pivot.rotation_degrees.y, bat_pivot.rotation_degrees.z, st)
	if batter:
		batter.rotation_degrees.y = 180.0 + p["body_yaw"] * k
		batter.rotation_degrees.x = p["lean"] * k
		batter.position.y = 0.03 + p["hop"] * sin(k * PI)

func step_ball(d: float):
	if not ball_live:
		return
	var steps := maxi(1, int(ceil(d / ph.MAX_STEP)))
	var sd: float = d / steps
	for s in range(steps):
		var previous := ball_pos
		var surf: String = surface_at(ball_pos + ball_vel * sd)
		var landed := false
		if state == HITBALL:
			last_bounce_age += sd
			rebound_grace = maxf(0.0, rebound_grace - sd)
			var sub: Dictionary = ph.field_step(ball_pos, ball_vel, ball_rolling, ball_kind, sd, surf)
			ball_pos = sub.p
			ball_vel = sub.v
			landed = sub.bounce
			ball_rolling = sub.rolling
		else:
			inbound_clock += sd
			if ball_rolling:
				var slowed: Vector3 = ph.roll(ball_vel, surf, ball_kind, sd)
				ball_pos += (ball_vel + slowed) * (0.5 * sd)
				ball_vel = slowed
			else:
				ball_vel = ph.integrate_air(ball_pos, ball_vel, dd, delivery_launch, ball_kind, sd, true, not bounced)
				ball_pos += ball_vel * sd
				landed = ball_pos.y <= ph.BALL_RADIUS and ball_vel.y < 0.0
				if landed:
					ball_pos.y = ph.BALL_RADIUS
					ball_vel = ph.bounce(dd, delivery_launch, ball_vel, surf, ball_kind, not bounced)
					if bounced and ball_vel.y < 0.66:
						ball_rolling = true
						ball_vel.y = 0.0
		max_flight_h = max(max_flight_h, ball_pos.y)
		if landed:
			if state == FLIGHT:
				bounced = true
				pitch_spots.append(Vector2(ball_pos.x, ball_pos.z))
				if aim_ring:
					aim_ring.visible = false
				dust_puff(ball_pos)
				# #259: DRY weather - the pitch bursts tan dust at the bounce
				# (the dry counterpart of #73's monsoon splash; ordinary bounce puff is one small ghost)
				if weather_name == "DRY":
					for dp259 in range(6):
						dust_mote(ball_pos+Vector3(rng.randf_range(-.6,.6),.10+rng.randf()*.3,rng.randf_range(-.4,.4)),.55,Color(.78,.60,.28,.85),.48)
				# #111: bounce sound per surface
				sfx("bounce", -12.0, {"mat": 1.0, "concrete": 1.06, "grass": 0.93}[surf] * rng.randf_range(0.97, 1.03))
				if rain_on:
					spawn_confetti(ball_pos, 3, Color(0.7, 0.85, 0.95))  # monsoon splash (#73)
			else:
				if not ball_rolling:
					bounce_count += 1
					last_bounce_age = 0.0
				bounced = true
				if aim_ring:
					aim_ring.visible = false
		if auto_play and bot_mode == "human" and state == FLIGHT and not resolved and swing_age > 0.45 and will_swing and ball_vel.z > 0 and ball_pos.z >= Z_CONTACT + planned_err * ball_vel.z - 0.02:
			_on_swing()
		if state == FLIGHT and not resolved and not swing_missed and swing_age <= 0.45 and ball_vel.z > 0:
			try_blade_contact(previous)
			if state == HITBALL:
				break
		if not pad_checked and ball_vel.z > 0.0 and ball_pos.z >= 6.4 and ball_pos.z <= 7.60 and ball_pos.y <= 1.02 and absf(ball_pos.x) < 1.45 and (state == FLIGHT or edge_kind == "inside"):
			if Chars.pad_touch(batter, ball_pos, 0.16):
				pad_checked = true
				meta.play_contact("pad", 0.0)
				ball_vel *= Vector3(0.63, 0.50, 0.45)
				if state == HITBALL:
					ball_vel.x += 1.42 * (1.0 if ball_pos.x >= batter.position.x else -1.0)
					ball_vel.y = maxf(ball_vel.y, 2.65)
					ball_rolling = false
				else:
					cur_wide = false # body contact prevents a wide
					if laws_pad_out(previous,ball_pos):
						resolved = true
						show_callout("LBW!",COL.red)
						end_ball(0,true,"lbw")
						return
					var side := 1.0 if ball_pos.x >= batter.position.x else -1.0
					ball_vel.x += side * (1.3 + absf(ball_vel.z) * 0.47)
					ball_vel.y = maxf(ball_vel.y, 0.90)
					ball_rolling = false

		if state == HITBALL and edge_kind == "inside" and previous.z < Z_STUMPS and ball_pos.z >= Z_STUMPS and absf(ball_pos.x) < 0.31 and ball_pos.y < 0.98:
			break_stumps(Z_STUMPS, Vector3(0, 0, 1))
			sfx("stumps", -5.0)
			end_ball(0, true, "played on")
			return
		# Street rules: the pad is live; the ball may still hit the stumps. No LBW.
		if state == FLIGHT and not resolved and previous.z < Z_STUMPS and ball_pos.z >= Z_STUMPS:
			if absf(ball_pos.x) < 0.42 and ball_pos.y < 1.05:
				resolved = true
				freeze_t = 0.06
				shake_t = 0.3
				show_callout("BOWLED!", COL.red)
				break_stumps(Z_STUMPS, Vector3(0, 0, 1))
				cam_rig.stump_cut(Vector3(0, 0, Z_STUMPS), Vector3(0, 0, 1))
				sfx("stumps", -5.0)
				sfx("ooh", -7.0)
				end_ball(0, true, "bowled")
				return
		if state == FLIGHT and not resolved and track_keeper_delivery(sd):
			return
		if state == HITBALL and edge_flag and not keeper_rolled and not bounced and not cur_noball and not free_hit and ball_vel.y < 1.8:
			var keeper_dxz := Vector2(ball_pos.x - keeper.position.x, ball_pos.z - keeper.position.z)
			if keeper_dxz.length_squared() <= 4.1 and ball_pos.y < 2.1 and ball_pos.y > 0.24:
				keeper_rolled = true
				if rng.randf() < (0.56 if edge_kind == "top" else 0.69):
					freeze_t = 0.06
					shake_t = 0.3
					catch_cinematic(keeper)
					show_callout("CAUGHT BEHIND!", COL.red)
					sfx("ooh", -6.0)
					end_ball(0, true, "caught behind")
					return
		if state == HITBALL:
			if check_trapped_ball(previous, sd):
				return
			if trapped_age > 0.0:
				break
			if catch_plan.get("short", false):
				catch_plan.clear()
			if not bounced and (pad_checked or ball_vel.length() < 10.5):
				try_short_chance()
			# The next chase tick forecasts once for both intercept and catch selection.
			if ball_vel.y < (0.62 if catch_plan.get("short", false) else 0.20) and not bounced and not cur_noball and not free_hit and try_live_catch():
				return
			if house_catch_ready() and try_house_catch():
				return
			if bounced and rebound_grace <= 0.0 and ball_pos.y <= 0.52 and field_ground_contact(previous):
				return
			# The fielding boundary is the roof edge, not the decorative inner ring.
			if maxf(absf(ball_pos.x), absf(ball_pos.z)) > ROOF_HALF - 0.82 and not rope_used and try_rope_save(previous):
				return
			if abs(ball_pos.x) > ROOF_HALF or abs(ball_pos.z) > ROOF_HALF:
				# street walls (#5, #59): a low aerial ball rebounds off the parapet for +2
				if walls_on and meta.rules_preset != 2 and not bounced and not wall_hit and ball_pos.y <= PARAPET_H + 0.4 and max_flight_h <= 3.2:
					wall_hit = true
					wall_bonus = 2
					bounced = true
					if abs(ball_pos.x) > ROOF_HALF:
						ball_vel.x = -ball_vel.x * 0.55
						ball_pos.x = sign(ball_pos.x) * (ROOF_HALF - 0.05)
					else:
						ball_vel.z = -ball_vel.z * 0.55
						ball_pos.z = sign(ball_pos.z) * (ROOF_HALF - 0.05)
					ball_vel.y = abs(ball_vel.y) * 0.4
					ball_rolling = false
					show_callout("OFF THE WALL! +2", COL.gold)
					sfx("bounce", -8.0, 0.7)
					shake_t = 0.15
					spawn_confetti(Vector3(ball_pos.x, 1.2, ball_pos.z), 8)
				elif not bounced and (ball_pos.y > PARAPET_H + 0.4 or max_flight_h > 3.2):
					freeze_t = 0.06
					shake_t = 0.35
					show_callout("SIX!", COL.gold)
					cam_rig.big_hit_beat()
					sfx("cheer", -6.0)
					st_sixes += 1
					st_best_dist = max(st_best_dist, Vector2(ball_pos.x, ball_pos.z - Z_CONTACT).length())
					pigeon_flutter()
					spawn_confetti(Vector3(ball_pos.x, 4, ball_pos.z), 24)
					fireworks(Vector3(ball_pos.x, 2.0, ball_pos.z))
					parapet_glow()
					cancel_early_runs()
					if flow.mode != "practice" and meta.rules_preset != 2:
						replace_lost_ball = true
						show_timing("BALL LOST • SIX")
					end_ball(6, false, "SIX")
				else:
					freeze_t = 0.06
					shake_t = 0.2
					show_callout("FOUR!", COL.teal)
					spawn_reaction(["FOUR!", "YES!", "SHABASH!"][randi() % 3])
					parapet_glow()
					sfx("cheer", -12.0, 1.15)
					st_fours += 1
					st_best_dist = max(st_best_dist, Vector2(ball_pos.x, ball_pos.z - Z_CONTACT).length())
					cancel_early_runs()
					end_ball(4, false, "FOUR")
				return
			# A stopped ball remains on the ground until a fielder reaches it.
			if ball_rolling and ball_vel.length() < 0.08 and fielders.is_empty():
				end_ball(ground_runs(Vector2(ball_pos.x, ball_pos.z - Z_CONTACT).length(), 6.5) if auto_runs() else live_completed_runs(), false, "runs")
				return
		if ball_pos.y < -2 or ball_pos.length() > 120:
			cancel_early_runs()
			end_ball(0, false, "lost ball")
			return
	if (state == FLIGHT or state == HITBALL) and ball_live:
		traj.append(ball_pos)
	ball.position = ball_pos
	if ball_seam != null and ball_live:
		if state == FLIGHT:
			var turn := float(dd.get("turn", 0.0))
			var spinny := absf(turn) > 0.5
			var spin_gain := [1.0, 1.12, 0.78][ball_kind] as float
			seam_spin += (Vector3(6.0, 13.5 * signf(turn), 4.1) if spinny else Vector3(15.0, 1.5 * signf(float(dd.get("swing", 0.0))), 0.7)) * spin_gain * d
		else:
			seam_spin += Vector3(ball_vel.z, 0, -ball_vel.x) * (d * 4.7)
		ball.rotation = seam_spin
	if bat_trail_t > 0.0:
		bat_trail_t -= d
		var sa = clamp((0.45 - bat_trail_t) / 0.45, 0.0, 1.0)
		var ba = lerp(-1.2, 1.6, sa)
		spawn_ghost(batter.position + Vector3(sin(ba) * 1.0, 1.1, -cos(ba) * 1.0))
	if trail_on:
		trail_t += d
		if trail_t >= 0.014:
			trail_t = 0.0
			spawn_ghost(ball_pos)

func start_review():
	# #9: once-per-innings ball-tracking replay of the last delivery
	if replay_on:
		return
	if review_used:
		show_callout("REVIEW USED", COL.red)
		return
	if state != BETWEEN or traj.size() < 8:
		show_callout("NO BALL TO REVIEW", COL.red)
		return
	review_used = true
	replay_on = true
	replay_i = 0.0
	ghost_ball.visible = true
	# #180: cinematic letterbox frame for the review
	var rb_top = ColorRect.new()
	rb_top.color = Color(0, 0, 0, 0.82)
	rb_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(rb_top)
	rb_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	rb_top.offset_bottom = 34
	var rb_bot = ColorRect.new()
	rb_bot.color = Color(0, 0, 0, 0.82)
	rb_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(rb_bot)
	rb_bot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	rb_bot.offset_top = -34
	review_bars = [rb_top, rb_bot]
	# #78: depth of field on the replay only
	var attr = CameraAttributesPractical.new()
	attr.dof_blur_far_enabled = true
	attr.dof_blur_far_distance = 16.0
	attr.dof_blur_far_transition = 8.0
	attr.dof_blur_amount = 0.12
	cam.attributes = attr
	show_callout("REVIEW - BALL TRACKING", COL.gold)
	sfx("tap")

func _replay_update(d: float):
	if not replay_on:
		return
	replay_i += d * 45.0
	var n = traj.size()
	var i0 = int(replay_i)
	if i0 >= n - 1:
		replay_on = false
		ghost_ball.visible = false
		cam.attributes = null
		for rb in review_bars:  # #180
			if is_instance_valid(rb):
				rb.queue_free()
		review_bars.clear()
		show_callout("DECISION STANDS", COL.cream)
		return
	ghost_ball.position = traj.sample(i0).lerp(traj.sample(i0 + 1), replay_i - i0)
	if i0 % 3 == 0:
		spawn_ghost(ghost_ball.position)

func contact_shots():
	for i in range(3):
		await get_tree().create_timer(0.12).timeout
		await save_shot("%s/c%d.png" % [shot_contact_dir, i + 1])
	if i_quit_after_contact():
		get_tree().quit()

func i_quit_after_contact() -> bool:
	return shot_contact_dir != ""

func boundary_extent(p: Vector3) -> float:
	return maxf(absf(p.x), absf(p.z))

func valid_catch_footing(who: Node3D) -> bool:
	# Takeoff/landing contact proxy from the rig's two grounded foot soles.
	if not who.has_meta("teen"):
		return boundary_extent(who.position) < ROOF_HALF - 0.17
	var model: Node3D = who.get_meta("model")
	var sk: Skeleton3D = model.get_node("Skeleton3D")
	for bone in ["knL", "knR"]:
		var foot := model.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)) * Vector3(0.0, -0.44, 0.11)
		if foot.y < 0.31 and boundary_extent(foot) >= ROOF_HALF - 0.11:
			return false
	return boundary_extent(who.position) < ROOF_HALF - 0.11

func house_catch_ready() -> bool:
	return contacted and flow.mode != "practice" and meta.bounce_rule > 0 and bounced and bounce_count == 1 and not ball_rolling and last_bounce_age < 0.48 and ball_pos.y > 0.35 and ball_pos.y < 1.62 and not cur_noball and not free_hit and not wall_hit

func try_house_catch() -> bool:
	var best_gap := 1.14 if meta.bounce_rule == 1 else 1.43
	var candidate: Node3D = null
	for f: Node3D in fielders:
		var gap := Vector2(f.position.x-ball_pos.x,f.position.z-ball_pos.z).length()
		if f.visible and not catch_rolls.has(f.get_instance_id()) and gap < best_gap:
			candidate = f
			best_gap = gap
	if not candidate:
		return false
	catch_plan = {"f":candidate,"at":Vector2(ball_pos.x,ball_pos.z),"time":0.08,"house":meta.bounce_rule}
	var result := try_live_catch()
	if not result:
		catch_plan.clear()
	return result

func try_live_catch() -> bool:
	if ball_pos.y < 0.26 or ball_pos.y > 2.63:
		return false
	var f: Node3D = catch_plan.get("f")
	if not f or not f.visible:
		return false
	var gap := Vector2(ball_pos.x - f.position.x, ball_pos.z - f.position.z).length()
	var max_reach := 1.66 if ball_pos.y <= 1.78 else 0.95
	if catch_plan.get("short", false):
		max_reach = 1.13
	if gap > max_reach:
		return false
	var fid := f.get_instance_id()
	if catch_rolls.has(fid):
		return false
	var short_chance: bool = catch_plan.get("short", false)
	var dive := gap > 0.83 and ball_pos.y <= 1.72 and not short_chance
	var chance := 0.78 if short_chance else (0.87 if not dive else 0.75)
	var success: bool = force_extra == "catch" or rng.randf() < ex.catch_prob(chance, ball_vel.length(), clampf(gap / 1.9, 0, 1))
	catch_rolls[fid] = success
	if not success:
		ex.on_drop()
		bounced = true
		ball_vel *= Vector3(0.31, 0.32, 0.31)
		ball_vel.y = -absf(ball_vel.y)
		catch_plan.clear()
		return false
	var reach := Vector3(ball_pos.x - f.position.x, 0.0, ball_pos.z - f.position.z)
	if reach.length_squared() > 0.01:
		f.rotation.y = atan2(reach.x, reach.z)
	var house: int = catch_plan.get("house", 0)
	var clip := "field_tip_one" if house == 1 else ("field_scoop" if house == 2 or short_chance else ("dive" if dive else ("jump" if ball_pos.y > 1.70 else "keeper_take")))
	var landing := f.position + reach * (0.72 if dive else 0.19)
	var momentum := Vector3(ball_vel.x, 0, ball_vel.z).normalized()
	landing += momentum * (0.37 if dive else 0.23)
	pickup = {"f": f, "phase": "catch_settle", "elapsed": 0.0, "start": ball_pos, "feet": f.position, "landing": landing, "footing": valid_catch_footing(f), "clip": clip, "house": house}
	Chars.play_controlled(f, clip)
	if dive:
		cam_rig.catch_cut(f.position, reach.normalized())
	return true

func advance_live_catch(dt: float):
	var f: Node3D = pickup.f
	var t := clampf(float(pickup.elapsed) / 0.39, 0, 1)
	var ap: AnimationPlayer = f.get_meta("anim")
	ap.seek(0.11 + 0.27 * t if pickup.clip == "dive" else 0.21 * t, true)
	f.position = legal_field_spot((pickup.feet as Vector3).lerp(pickup.landing, smoothstep(0.0, 1.0, t)), pickup.feet)
	if t < 0.55:
		Chars.field_hand_to(f, pickup.start, 1.0 - t)
		show_flying_ball((pickup.start as Vector3).lerp(hand_point(f), smoothstep(0.0, 0.55, t)))
	else:
		hold_ball_with(f)
	if t < 1.0:
		return
	var valid := bool(pickup.footing) and valid_catch_footing(f)
	var house: int = pickup.get("house", 0)
	last_return = {"catch": pickup.clip, "rope": not valid, "house": house}
	pickup.clear()
	cancel_early_runs()
	if valid:
		Chars.play(f, "celebrate", 1.0)
		show_callout("ONE TIP, ONE HAND!" if house == 1 else ("ONE-BOUNCE CATCH!" if house == 2 else "CAUGHT!"), COL.red)
		sfx("ooh", -6.0)
		end_ball(0, true, "one-tip catch" if house == 1 else ("one-bounce catch" if house == 2 else "caught"))
	else:
		clear_held_ball()
		show_callout("SIX!", COL.gold)
		parapet_glow()
		end_ball(4 if house > 0 else 6, false, "FOUR (fielder on rope)" if house > 0 else "SIX (fielder on rope)")

func try_rope_save(previous: Vector3) -> bool:
	var edge_normal := Vector3(signf(ball_pos.x), 0, 0) if absf(ball_pos.x) > absf(ball_pos.z) else Vector3(0, 0, signf(ball_pos.z))
	if ball_pos.y > 0.86 or ball_vel.dot(edge_normal) < 2.1 or boundary_extent(previous) >= ROOF_HALF:
		return false
	var best: Node3D = null
	var range_sq := 2.23 if bounced else 1.47
	for f: Node3D in fielders:
		var distance := Vector2(ball_pos.x - f.position.x, ball_pos.z - f.position.z).length_squared()
		if f.visible and distance < range_sq and valid_catch_footing(f):
			best = f
			range_sq = distance
	if not best:
		return false
	rope_used = true
	var at := Vector3(clampf(ball_pos.x, -ROOF_HALF + 0.27, ROOF_HALF - 0.27), ball_pos.y, clampf(ball_pos.z, -ROOF_HALF + 0.27, ROOF_HALF - 0.27))
	var direction := at - best.position
	best.rotation.y = atan2(direction.x, direction.z)
	Chars.play_controlled(best, "slide")
	pickup = {"f": best, "phase": "rope_save", "elapsed": 0.0, "start": at, "feet": best.position, "normal": edge_normal, "inbound": ball_vel}
	return true

func advance_rope_save(dt: float):
	var f: Node3D = pickup.f
	var t := clampf(float(pickup.elapsed) / 0.23, 0, 1)
	var ap: AnimationPlayer = f.get_meta("anim")
	ap.seek(0.08 + 0.29 * t, true)
	var foot: Vector3 = pickup.feet
	var at: Vector3 = pickup.start
	var normal: Vector3 = pickup.normal
	f.position = foot.lerp(Vector3(at.x, 0, at.z) - normal * 0.61, t)
	Chars.field_hand_to(f, at, smoothstep(0.0, 0.74, t))
	show_flying_ball(at)
	if t >= 1.0:
		var incoming: Vector3 = pickup.inbound
		if not valid_catch_footing(f):
			pickup.clear()
			cancel_early_runs()
			show_callout("FOUR!" if bounced else "SIX!", COL.gold)
			end_ball(4 if bounced else 6, false, "FOUR (fielder on rope)" if bounced else "SIX (fielder on rope)")
			return
		ball_vel = (incoming - normal * incoming.dot(normal) * 1.65) * 0.52
		ball_vel.y = 0.48
		bounced = true
		ball_rolling = false
		pickup.clear()
		catch_plan.clear()
		chase_clock = 0.0
		show_timing("SAVED AT THE ROPE")

func field_effort() -> float:
	if flow.mode == "practice":
		return 1.0
	return lerpf(1.0, 0.78, smoothstep(12.0, maxf(23.0, TOTAL_BALLS * 0.91), float(balls)))

func go_to_ball(f: Node3D, to: Vector2, dt: float, backup := false):
	var outfielder := f in fielders
	if outfielder:
		var target := legal_field_spot(f.position + Vector3(to.x, 0, to.y), f.position)
		to = Vector2(target.x - f.position.x, target.z - f.position.z)
	var distance := to.length()
	if distance < 0.10:
		f.position.y = 0.0
		if f.get_meta("last_clip", "") in ["run", "field_walk", "field_sprint"]:
			Chars.play(f, "idle")
			f.set_meta("last_clip", "idle")
		return
	var effort := field_effort() if outfielder else 1.0
	var running := distance > lerpf(22.0, 7.0, effort) and not backup
	var walking := distance < 1.6
	var pace := 1.75 if walking else (FIELDER_SPEED if running else 3.85)
	var clip := "field_walk" if walking else ("field_sprint" if running else "run")
	var step := to * minf(1.0,pace*effort*dt/distance)
	var next := f.position + Vector3(step.x, -f.position.y, step.y)
	f.position = legal_field_spot(next, f.position) if outfielder else next
	f.rotation.y = lerp_angle(f.rotation.y, atan2(to.x, to.y), 0.4)
	if f.get_meta("last_clip", "") != clip:
		Chars.play(f, clip, effort * (1.0 if walking or running else 0.82))
		f.set_meta("last_clip", clip)

func interception_orders(path: Array) -> Array:
	var sorted := []
	var effort := field_effort()
	var crossing := 0.0
	if path.is_empty() and boundary_extent(ball_pos) > ROOF_HALF - 2.0 and Vector2(ball_vel.x,ball_vel.z).length_squared() > 6.25:
		return sorted
	if not path.is_empty():
		var finish: Dictionary = path.back()
		var v: Vector3 = finish.get("v",Vector3.ZERO)
		var s2 := v.x*v.x+v.z*v.z
		var edge := ROOF_HALF-boundary_extent(finish.p)
		if edge < 2 and s2 > 6.25 and not finish.rest:
			crossing = float(finish.t)+maxf(0,edge)/sqrt(s2)
	var candidates := []
	for row: Dictionary in path:
		var p: Vector3 = row.p
		if p.y > (.52 if row.ground else 2.3): continue
		var t: float = row.t
		var v: Vector3 = row.get("v",Vector3.ZERO)
		var lane := Vector2(v.x,v.z)
		var facing := lane.normalized()*minf(.49,v.length()*.043)
		var reach: float = ph.field_distance_for_time(t,effort)
		candidates.append({"at":Vector2(p.x,p.z),"t":t,"lane":facing,"rest":row.rest,"reach2":reach*reach,"throw_lane":.045*absf(p.x)})
	var fallback := Vector2(ball_pos.x,ball_pos.z)
	for f: Node3D in fielders:
		if not f.visible: continue
		var from := Vector2(f.position.x,f.position.z)
		var best := INF
		var spot := fallback
		for row: Dictionary in candidates:
			var gap: Vector2 = row.at-from
			var d2 := gap.length_squared()
			if d2 > row.reach2: continue
			if crossing > 0.0 and row.t > crossing+.18: continue
			# Candidate ordering is squared-distance only. One exact sqrt for the selected target.
			var trailing: float = maxf(0.0,(row.lane as Vector2).dot(gap))/maxf(.2,ph.quick_length(gap))
			var value: float = float(row.t)+(0.0 if row.rest else trailing+float(row.throw_lane))
			if value < best:
				best = value
				spot = row.at
			if best < INF and float(row.t) > best+.10: break
		if best == INF and (not bounced or crossing > 0.0): continue
		var meters := from.distance_to(spot)
		var eta: float = ph.field_reach_seconds(meters,effort)
		sorted.append({"f":f,"at":spot,"time":maxf(best,eta) if best < INF else 3.0+eta})
	sorted.sort_custom(func(a,b): return a.time < b.time)
	return sorted

func plan_high_catch(path: Array) -> Dictionary:
	var best := {}
	var score := INF
	var effort := field_effort()
	for i in range(1, path.size()):
		var sample: Dictionary = path[i]
		var p: Vector3 = sample.p
		if sample.ground or p.y > 2.65 or p.y < 0.35 or p.y >= (path[i - 1].p as Vector3).y:
			continue
		for f: Node3D in fielders:
			if not f.visible or catch_rolls.has(f.get_instance_id()):
				continue
			var spot := Vector2(clampf(p.x, -ROOF_HALF + 0.24, ROOF_HALF - 0.24), clampf(p.z, -ROOF_HALF + 0.24, ROOF_HALF - 0.24))
			var meters: float = ph.quick_length(spot-Vector2(f.position.x,f.position.z))
			var late := meters / (6.4 * effort) - float(sample.t)
			if late > 0.26:
				continue
			var value := float(sample.t) + maxf(late, 0.0) * 4.0 + meters * 0.06
			if not catch_plan.is_empty() and f != catch_plan.f:
				value += 0.24
			if value < score:
				score = value
				best = {"f": f, "at": spot, "time": sample.t}
	return best

func commit_catcher(f: Node3D, spot: Vector2):
	if catch_caller == f:
		return
	if catch_caller and catch_caller.get_meta("last_clip", "") == "field_mine":
		Chars.play(catch_caller, "keeper_ready")
		catch_caller.set_meta("last_clip", "keeper_ready")
	catch_caller = f
	catch_call_t = 0.34
	var direction := spot - Vector2(f.position.x, f.position.z)
	if direction.length_squared() > 0.024:
		f.rotation.y = atan2(direction.x, direction.y)
	Chars.play(f, "field_mine", 1.0)
	f.set_meta("last_clip", "field_mine")
	if not fast:
		play_effect_voice(MINE_CALL,4,-11.0,1.10)
		show_field_bark(f == keeper)

func pull_up(f: Node3D):
	if f.get_meta("last_clip", "") in ["run", "field_walk", "field_sprint", "field_mine"]:
		Chars.play_oneshot_then_idle(f, "field_brake", "keeper_ready")
		f.set_meta("last_clip", "field_brake")

func backup_lane(lead: Vector2, direction: Vector2, from: Vector2) -> Vector2:
	if direction.length_squared() < 0.04:
		direction = (lead - Vector2(0, Z_CONTACT)).normalized()
	if direction.length_squared() < 0.04:
		direction = Vector2.UP
	var side := direction.orthogonal()
	var aim := lead + direction * 1.65 + side * (1.62 if side.dot(from - lead) > 0.0 else -1.62)
	return aim.clamp(Vector2.ONE * (-ROOF_HALF + 0.55), Vector2.ONE * (ROOF_HALF - 0.55))

func reset_settled_chase():
	settled_chase_age = 0.0
	settled_chase_best = INF
	settled_chase_recovery = false

func needs_settled_ball_recovery(d: float) -> bool:
	if not ball_rolling or ball_vel.length_squared() > 0.035:
		reset_settled_chase()
		return false
	if settled_chase_recovery:
		return true
	var nearest := INF
	for f: Node3D in fielders:
		if is_instance_valid(f) and f.visible:
			nearest = minf(nearest, Vector2(f.position.x - ball_pos.x, f.position.z - ball_pos.z).length())
	if nearest < settled_chase_best - 0.25:
		settled_chase_best = nearest
		settled_chase_age = 0.0
	else:
		settled_chase_age += d
	settled_chase_recovery = settled_chase_age >= SETTLED_CHASE_GRACE
	return settled_chase_recovery

func settle_stalled_play():
	# Do not award unfinished legs or guess a wicket once play has stalled.
	var complete := live_completed_runs()
	pickup.clear()
	keeper_exchange.clear()
	catch_plan.clear()
	if complete == 0 and runs_started:
		cancel_early_runs()
		Chars.play(batter, "idle")
		Chars.play(nonstriker, "idle")
	end_ball(complete, false, "fielded return (safety reset)")
	update_run_button()
	if qa_log: print("[fielding] live delivery recovered after safety timeout")

func move_fielders(d: float):
	if not ball_live or not pickup.is_empty():
		return
	# Bowler can cross the protected pitch area to collect a stopped ball.
	# Also hand over if the outfield chase stopped gaining ground, e.g. at the ring edge.
	if needs_settled_ball_recovery(d) or (ball_rolling and ball_vel.length_squared() < 0.64 and not fielders.is_empty() and legal_field_spot(ball_pos).distance_squared_to(ball_pos) > 0.64):
		for f: Node3D in fielders:
			pull_up(f)
		claim_bowler_for_return()
		var to_ball := Vector2(ball_pos.x - bowler.position.x, ball_pos.z - bowler.position.z)
		if to_ball.length_squared() < 0.72:
			begin_pickup(bowler)
		else:
			go_to_ball(bowler, to_ball, d)
		return
	chase_clock -= d
	if chase_clock <= 0.0:
		chase_clock = 0.11
		chase_trace = shot_path_hint if not shot_path_hint.is_empty() else ball_path(3.7,0.085)
		shot_path_hint = []
		chase_orders = interception_orders(chase_trace)
		var high := plan_high_catch(chase_trace) if not bounced else {}
		if not high.is_empty() or catch_plan.get("short", false) == false:
			catch_plan = high
	if not catch_plan.is_empty():
		var catcher0: Node3D = catch_plan.f
		var spot: Vector2 = catch_plan.at
		var to := spot - Vector2(catcher0.position.x, catcher0.position.z)
		if float(catch_plan.time) >= 0.23 and float(catch_plan.time) <= 1.1 and to.length_squared() < 9.61:
			commit_catcher(catcher0, spot)
		catch_call_t = maxf(0.0, catch_call_t - d)
		if catch_call_t > 0.0 and catcher0 == catch_caller:
			var short_step := to.limit_length(d * 2.4)
			catcher0.position = legal_field_spot(catcher0.position + Vector3(short_step.x, 0.0, short_step.y), catcher0.position)
		elif to.length_squared() > .0576:
			go_to_ball(catcher0, to, d)
		else:
			go_to_ball(catcher0, Vector2.ZERO, d)
			if catcher0.get_meta("last_clip", "") != "keeper_ready":
				Chars.play(catcher0, "keeper_ready", 1.0)
				catcher0.set_meta("last_clip", "keeper_ready")
		for cover: Node3D in fielders:
			if cover == catcher0:
				continue
			var offset := Vector2(cover.position.x, cover.position.z) - spot
			var d2 := offset.length_squared()
			if d2 < 6.25 and d2 > .0001:
				var length := sqrt(d2)
				go_to_ball(cover,offset*(2.65/length-1.0),d,true)
			else:
				pull_up(cover)
		return
	var leader: Node3D = chase_orders[0].f if not chase_orders.is_empty() else null
	var helper: Node3D = chase_orders[1].f if chase_orders.size() > 1 and chase_orders[1].time < 3.0 else null
	for f: Node3D in fielders:
		if f == leader:
			go_to_ball(f, (chase_orders[0].at as Vector2) - Vector2(f.position.x, f.position.z), d)
		elif f == helper:
			var from := Vector2(f.position.x, f.position.z)
			var aim := backup_lane(chase_orders[0].at, Vector2(ball_vel.x, ball_vel.z).normalized(), from)
			go_to_ball(f, aim - from, d, true)
		else:
			pull_up(f)

func try_short_chance():
	if ball_pos.y < 0.27 or ball_pos.y > 1.45 or ball_vel.y > 0.62:
		return
	if Vector2(ball_pos.x, ball_pos.z - Z_STUMPS).length() > 5.3:
		return
	var nearest := 1.13
	var chosen: Node3D = null
	for f: Node3D in fielders:
		if not f.visible or catch_rolls.has(f.get_instance_id()):
			continue
		var meters := Vector2(f.position.x - ball_pos.x, f.position.z - ball_pos.z).length()
		if meters < nearest:
			nearest = meters
			chosen = f
	if chosen:
		catch_plan = {"f": chosen, "at": Vector2(ball_pos.x, ball_pos.z), "time": 0.08, "short": true}

func field_ground_contact(previous: Vector3) -> bool:
	var from := Vector2(previous.x, previous.z)
	var to := Vector2(ball_pos.x, ball_pos.z)
	var speed := Vector2(ball_vel.x, ball_vel.z).length()
	for f: Node3D in fielders:
		if not f.visible:
			continue
		var feet := Vector2(f.position.x, f.position.z)
		if feet.distance_squared_to(Geometry2D.get_closest_point_to_segment(feet, from, to)) > 1.35:
			continue
		if speed < 10.1:
			begin_pickup(f)
			return true
		if feet.distance_squared_to(Geometry2D.get_closest_point_to_segment(feet, from, to)) < 0.46 and not body_blocks.has(f.get_instance_id()):
			var rebound := (to - feet).normalized()
			var incoming := Vector2(ball_vel.x, ball_vel.z).normalized()
			if rebound.length_squared() < 0.04 or absf(incoming.dot(rebound)) > 0.88:
				rebound = incoming.orthogonal()
			ball_vel = Vector3(rebound.x * speed * 0.23, 1.38, rebound.y * speed * 0.23)
			ball_rolling = false
			body_blocks[f.get_instance_id()] = true
			rebound_grace = 0.16
			f.rotation.y = atan2(-incoming.x, -incoming.y)
			Chars.play_oneshot_then_idle(f, "field_brake", "keeper_ready", 1.5)
			f.set_meta("last_clip", "field_brake")
			chase_clock = 0.0
			sfx("pad_thump", -10.0, 0.81)
			return false # Ball has actually deflected. Don't hand him the ball in the same frame.
	return false

func pickup_profile(speed: float, wet: bool) -> Dictionary:
	var baseline := clampf((speed - 4.9) * 0.042, 0.08, 0.29) if speed > 6.2 else 0.0
	var chance := minf(0.54, baseline + 0.14 + speed * 0.017) if wet else baseline
	return {"chance": chance, "duration": 0.39 if wet else 0.28, "recovery": 0.46 if wet else 0.34}

func begin_pickup(f: Node3D):
	catch_plan.clear()
	var speed := Vector2(ball_vel.x, ball_vel.z).length()
	var near_rope := maxf(absf(ball_pos.x), absf(ball_pos.z)) >= ROOF_HALF - 2.6
	var style := "field_barrier" if near_rope and speed >= 5.0 else ("field_attack" if speed >= 3.6 else "field_collect")
	var face := Vector2(ball_pos.x - f.position.x, ball_pos.z - f.position.z)
	if face.length_squared() > 0.005:
		f.rotation.y = atan2(face.x, face.y) + (0.27 if style == "field_attack" else 0.0)
	f.position.y = 0.0
	Chars.play_controlled(f, style)
	var profile := pickup_profile(speed, rain_on)
	pickup = {"f": f, "style": style, "phase": "gather", "elapsed": 0.0, "start": ball_pos,
		"runs": ground_runs(Vector2(ball_pos.x, ball_pos.z - Z_CONTACT).length(), 6.0),
		"duration": profile.duration, "recovery_time": profile.recovery,
		"fumble": float(profile.chance) > 0.0 and rng.randf() < float(profile.chance)}

func hand_point(f: Node3D) -> Vector3:
	var model: Node3D = f.get_meta("model")
	var sk: Skeleton3D = model.get_node("Skeleton3D")
	var hb: Node3D = model.get_meta("hand_ball")
	return model.global_transform * sk.get_bone_global_pose(sk.find_bone("wrR")) * hb.position

func show_flying_ball(at: Vector3):
	ball_pos = at
	ball.global_position = at
	ball.visible = true

func clear_held_ball():
	if held_hb:
		held_hb.visible = false
		held_hb = null

func advance_pickup(d: float):
	var f: Node3D = pickup.f
	var ap: AnimationPlayer = f.get_meta("anim")
	pickup.elapsed += d
	var t: float = pickup.elapsed
	var start: Vector3 = pickup.start
	match pickup.phase:
		"gather":
			var duration: float = pickup.get("duration", 0.28)
			var frame := minf(0.28, 0.28 * t / duration)
			ap.seek(frame, true)
			if pickup.style == "field_attack":
				var drift := Vector2(start.x - f.position.x, start.z - f.position.z).limit_length(1.1 * d)
				var step := f.position + Vector3(drift.x, 0.0, drift.y)
				f.position = legal_field_spot(step, f.position) if f in fielders else step
			var approach := Vector3(start.x - f.position.x, 0.0, start.z - f.position.z)
			var wanted := f.position + approach.limit_length(0.31)
			if approach.length_squared() > 0.01 and pickup.style != "field_attack":
				var step := f.position.move_toward(wanted, d * 0.74)
				f.position = legal_field_spot(step, f.position) if f in fielders else step
			var collect := start.lerp(f.position + Vector3(0, 0.16, 0), 0.20 * smoothstep(0.0, 0.22, frame))
			Chars.field_hand_to(f, collect, smoothstep(0.10, 0.25, frame))
			show_flying_ball(collect.lerp(hand_point(f), smoothstep(0.25, 0.28, frame)))
			if t >= duration:
				if pickup.fumble:
					pickup.phase = "fumble"
					pickup.start = ball_pos
					pickup.runs = mini(3, int(pickup.runs) + 1)
					pickup.elapsed = 0.0
				else:
					hold_ball_with(f)
					pickup.phase = "rise"
					pickup.elapsed = 0.0
					if int(pickup.runs) > 0 and auto_runs():
						start_early_runs(int(pickup.runs))
		"fumble":
			ap.seek(0.14 + minf(0.14, t * 0.42), true)
			var recover: float = pickup.get("recovery_time", 0.34)
			var progress := clampf(t / recover, 0.0, 1.0)
			var from := start + Vector3(0.18, 0, 0.22) * sin(progress * PI)
			Chars.field_hand_to(f, from, smoothstep(0.25, 0.85, progress))
			var at := from.lerp(hand_point(f), smoothstep(0.62, 1.0, progress))
			at.y = maxf(0.18, at.y + 0.37 * sin(progress * PI))
			show_flying_ball(at)
			if t >= recover:
				hold_ball_with(f)
				pickup.phase = "rise"
				pickup.elapsed = 0.0
		"rise":
			var set_time := 0.075 if pickup.style == "field_attack" else 0.137
			ap.seek(0.28 + 0.20 * clampf(t / set_time, 0.0, 1.0), true)
			if t >= set_time:
				if int(pickup.runs) > 0 and auto_runs():
					start_early_runs(int(pickup.runs))
				if pickup.get("recovery", 0) > 0:
					prepare_return_throw(f, pickup.end)
				else:
					plan_field_return(f)
		"throw":
			if pickup.end < 0.0:
				bowler_back_for_return(d)
			move_return_backup(d)
			ap.seek(minf(0.36, t * 1.47), true)
			if t >= 0.245:
				launch_field_throw(f)
		"relay_hold":
			ap.seek(0.23 + minf(t, 0.12), true)
			if t >= 0.12:
				pickup.relay_done = true
				prepare_return_throw(f, pickup.end)
		"return":
			advance_field_throw(d)
		"carry_break":
			var dest := Vector3(0, 0, Z_STUMPS + 0.51)
			var to := Vector2(dest.x - f.position.x, dest.z - f.position.z)
			if to.length() > 0.21 and t < 1.25:
				go_to_ball(f, to, d)
			else:
				Chars.play_controlled(f, "break_wicket")
				pickup.phase = "break"
				pickup.release_margin = crease_margin(Z_STUMPS)
				pickup.elapsed = 0.0
		"break":
			var recv: Node3D = pickup.recv
			var rp0: AnimationPlayer = recv.get_meta("anim")
			rp0.seek(minf(0.22, t * 1.7), true)
			var z: float = pickup.end
			var reach := Vector3(0, 0.84, z + signf(z) * 0.08)
			recv.rotation = Vector3(0, PI if z > 0.0 else 0.0, 0)
			recv.position.x = move_toward(recv.position.x, 0.0, d * 3.4)
			recv.position.z = move_toward(recv.position.z, z + signf(z) * 0.41, d * 2.2)
			Chars.field_hand_to(recv, reach, smoothstep(0.0, 0.11, t))
			if t >= 0.12:
				var hand := hand_point(recv) - Vector3(0, 0, z)
				var contact := Vector3(clampf(hand.x, -0.24, 0.24), clampf(hand.y, 0.02, 0.89), clampf(hand.z, -0.07, 0.07))
				if hand.distance_to(contact) <= ph.BALL_RADIUS + 0.105:
					judge_wicket(Vector3(0, 0, signf(z)), false)
				elif t >= 0.23:
					finish_field_return(false, "fielded return")
		"decision":
			if t >= (0.19 if cam_rig.reduce_motion else 0.31):
				finish_field_return(pickup.out, "run out (direct hit)" if pickup.out and pickup.direct_hit else ("run out (wicket broken)" if pickup.out else "fielded close call"))
		"overthrow":
			advance_overthrow(d)
		"rope_save":
			advance_rope_save(d)
		"catch_settle":
			advance_live_catch(d)

func choose_return_end(from: Vector3) -> float:
	var nearest := Z_STUMPS if absf(from.z - Z_STUMPS) <= absf(from.z - Z_BOWL_STUMPS) else Z_BOWL_STUMPS
	if not runs_started or live_run_count <= 0 or run_elapsed >= float(live_run_count) * RUN_LEG_TIME:
		return nearest
	# Reach debt weighs the runner's crease margin against the throw's travel time.
	var near_risk := -crease_margin(Z_STUMPS) - from.distance_to(Vector3(0, 0, Z_STUMPS)) * 0.43
	var far_risk := -crease_margin(Z_BOWL_STUMPS) - from.distance_to(Vector3(0, 0, Z_BOWL_STUMPS)) * 0.43
	return Z_STUMPS if near_risk >= far_risk else Z_BOWL_STUMPS

func plan_field_return(f: Node3D):
	var end := choose_return_end(f.position)
	if f == bowler:
		end = Z_STUMPS # the bowler returns the ball to the keeper, not to themself
	elif f == keeper and end > 0.0 and f.position.distance_to(Vector3(0,0,Z_STUMPS)) > 5.2:
		end = Z_BOWL_STUMPS
	pickup.end = end
	pickup.relay_done = false
	pickup.recovery = 0
	prepare_return_throw(f, end)

func reserve_return_backup(primary: Node3D, z: float, from: Vector3):
	var outward := Vector3(0, 0, signf(z))
	var through := (Vector3(0, 0, z) - Vector3(from.x, 0, from.z)).normalized()
	var target := Vector3(0, 0, z) + (through * 0.75 + outward * 0.25) * 3.35
	var best: Node3D = null
	var cost := INF
	var options := fielders.duplicate()
	if z > 0.0:
		options.append(bowler)
		# Keeper's coverage must remain behind the stumps even on diagonal throws.
		if bowler.visible and bowler != primary and absf(target.z - bowler.position.z) < 9.2:
			best = bowler
			cost = bowler.position.distance_to(target) - 1.9
	for candidate: Node3D in options:
		if candidate == primary or not candidate.visible:
			continue
		var value := candidate.position.distance_to(target)
		if z < 0.0:
			# The on/off fielders nearest the pitch are the normal bowler-end cover.
			value += maxf(0.0, absf(candidate.position.x) - 7.0) * 0.24
		if value < cost:
			best = candidate
			cost = value
	pickup.backup = best
	pickup.back_at = target
	if best == bowler:
		claim_bowler_for_return()

func move_return_backup(dt: float):
	var b: Node3D = pickup.get("backup")
	var z: float = pickup.get("end", Z_STUMPS)
	if z > 0 and bowler != pickup.f and b != bowler and not pickup.get("relay") and pickup.get("recovery",0) == 0:
		# Track the receiving lane as secondary cover, without overrunning the primary backup.
		if not pickup.get("bowler_cover", false):
			claim_bowler_for_return()
			pickup.bowler_cover = true
		var target := Vector3(-2.3 if ball_pos.x >= 0 else 2.3, 0.0, Z_STUMPS + 2.85)
		var to := Vector2(target.x - bowler.position.x, target.z - bowler.position.z)
		go_to_ball(bowler, to, dt)
	if b and b != pickup.f:
		var target: Vector3 = pickup.back_at
		go_to_ball(b, Vector2(target.x - b.position.x, target.z - b.position.z), dt)

func prepare_return_throw(f: Node3D, z: float):
	pickup.f = f
	pickup.phase = "throw"
	pickup.elapsed = 0.0
	pickup.relay = null
	pickup.recv = keeper if z > 0.0 else bowler
	if f == pickup.recv and z > 0.0:
		pickup.phase = "carry_break" # keeper breaks their own end, never throws to self
		return
	if z < 0.0:
		claim_bowler_for_return()
	if z > 0.0:
		keeper.position = Vector3(0, 0, Z_STUMPS + 0.72)
		keeper.rotation.y = PI
	var wicket := Vector3(0, 0, z)
	var range_m := f.position.distance_to(wicket)
	if range_m > 17.0 and not pickup.relay_done:
		var middle := f.position.lerp(wicket, 0.48)
		var best := 6.1
		for mate: Node3D in fielders:
			if mate == f or not mate.visible or mate.position.distance_to(wicket) > range_m - 3.0:
				continue
			var detour := mate.position.distance_to(middle)
			if detour < best:
				pickup.relay = mate
				best = detour
	var aim: Vector3 = pickup.relay.position if pickup.relay else wicket
	if f.position.distance_squared_to(aim) > 0.015:
		f.look_at(Vector3(aim.x, f.position.y, aim.z), Vector3.UP, true)
	if not pickup.relay:
		reserve_return_backup(f, z, f.position)
	Chars.play_controlled(f, "field_return_release")

func throw_scatter(distance: float) -> float:
	return 0.05 + pow(maxf(0.0, distance) / 14.0, 1.45) * 0.41

func launch_field_throw(f: Node3D):
	var recv: Node3D = pickup.relay if pickup.relay else pickup.recv
	var z: float = pickup.end
	var from := hand_point(f)
	var distance := f.position.distance_to(Vector3(0, 0, z))
	pickup.release_margin = crease_margin(z)
	var danger: bool = pickup.release_margin < 0.3
	var direct: bool = not pickup.relay and pickup.recovery == 0 and distance <= 12.0 and danger and (rng.randf() < 0.66 or force_extra == "runout")
	var error := rng.randfn(0.0, throw_scatter(distance)) * (0.38 if pickup.relay else (0.0 if pickup.recovery > 0 else 1.0))
	var arc := 0.08 if direct else lerpf(0.17, 1.14, smoothstep(5.8, 18.0, distance))
	pickup.arc = arc
	pickup.skip = not direct and not pickup.relay and z > 0.0 and distance > 11.4 and absf(error) < 0.75 and absf(from.x) > 3.1
	if force_extra == "runout" and direct:
		error = 0.0
	if pickup.relay:
		if recv.position.distance_squared_to(f.position) > 0.01:
			recv.look_at(Vector3(f.position.x, recv.position.y, f.position.z), Vector3.UP, true)
		pickup.goal = recv.position + Vector3(0, 1.07, 0)
	elif direct:
		var pass_z := signf(z - from.z)
		if pass_z == 0.0:
			pass_z = signf(z)
		var plane := Vector3(error, 0.60, z)
		var beyond := (plane - from) * (0.80 / maxf(0.65, absf(z - from.z)))
		pickup.goal = Vector3(plane.x + beyond.x, maxf(0.22, plane.y + beyond.y), z + pass_z * 0.80)
	else:
		pickup.goal = Vector3(error, 1.02, z + signf(z) * 0.84)
	pickup.start = from
	pickup.last = from
	pickup.direct = direct
	pickup.throw_error = error
	pickup.direct_hit = false
	pickup.dur = maxf(0.24, from.distance_to(pickup.goal) / (25.5 if direct else lerpf(23.5, 17.0, smoothstep(6.0, 19.0, distance))))
	clear_held_ball()
	show_flying_ball(from)
	Chars.play(f, "field_return_release", 1.15, 0.36)
	Chars.play_controlled(recv, "keeper_take")
	pickup.phase = "return"
	pickup.elapsed = 0.0

func return_hits_stumps(a: Vector3, b: Vector3, z: float) -> bool:
	# Continuous sweep through the stump plane, with ball-radius tolerance.
	if absf(b.z - a.z) < 0.0001:
		return false
	var alpha := (z - a.z) / (b.z - a.z)
	if alpha < 0.0 or alpha > 1.0:
		return false
	var hit := a.lerp(b, alpha)
	return absf(hit.x) <= 0.28 + ph.BALL_RADIUS and hit.y >= 0.0 and hit.y <= 0.89 + ph.BALL_RADIUS

func advance_field_throw(dt: float):
	var recv: Node3D = pickup.relay if pickup.relay else pickup.recv
	var z: float = pickup.end
	var relay: bool = pickup.relay != null
	var direct: bool = pickup.direct
	var u := clampf(float(pickup.elapsed) / float(pickup.dur), 0.0, 1.0)
	var ap: AnimationPlayer = recv.get_meta("anim")
	ap.seek(0.24 * u, true)
	move_return_backup(dt)
	var from: Vector3 = pickup.start
	var at := from.lerp(pickup.goal, u)
	at.y += sin(PI * u) * float(pickup.arc)
	if pickup.skip and u > 0.58:
		if u < 0.82:
			at.y = at.y * (1.0 - smoothstep(0.58, 0.82, u)) + ph.BALL_RADIUS * smoothstep(0.58, 0.82, u)
		else:
			at.y = lerpf(ph.BALL_RADIUS, float(pickup.goal.y), smoothstep(0.82, 1.0, u))
			if not pickup.get("skipped", false):
				pickup.skipped = true
				sfx("bounce", -14.0, 1.07)
	var accurate := absf(pickup.throw_error) <= 0.64
	if not direct and accurate and u > 0.80:
		at = at.lerp(hand_point(recv), smoothstep(0.88 if pickup.skip else 0.80, 1.0, u))
	if direct and return_hits_stumps(pickup.last, at, z):
		var hit := Vector3(clampf(at.x, -0.26, 0.26), clampf(at.y, 0.11, 0.87), z)
		show_flying_ball(hit)
		pickup.direct_hit = true
		judge_wicket((at - (pickup.last as Vector3)).normalized(), true)
		return
	show_flying_ball(at)
	pickup.last = at
	if u < 1.0:
		return
	if relay:
		hold_ball_with(recv)
		pickup.f = recv
		pickup.phase = "relay_hold"
		pickup.elapsed = 0.0
		show_timing("RELAY THROW")
	elif direct or not accurate:
		begin_overthrow((at - from).normalized())
	else:
		hold_ball_with(recv)
		var runner_close := runs_started and live_run_count > 0 and (run_elapsed < float(live_run_count) * RUN_LEG_TIME or float(pickup.release_margin) < 1.05)
		if runner_close and flow.mode != "practice":
			Chars.play_controlled(recv, "break_wicket")
			pickup.phase = "break"
			pickup.elapsed = 0.0
		else:
			Chars.play(recv, "keeper_take", 1.0, 0.24)
			finish_field_return(false, "fielded return")

func judge_wicket(away: Vector3, direct: bool):
	var z: float = pickup.end
	var margin := crease_margin(z)
	var out: bool = margin < 0.0 and flow.mode != "practice"
	break_stumps(z, away)
	sfx("stumps", -6.0)
	pickup.out = out
	pickup.direct_hit = direct
	pickup.completed = live_completed_runs()
	last_return = {"end": z, "direct": direct, "out": out, "margin": margin, "relay": pickup.relay_done}
	if out:
		show_timing("RUN OUT")
	else:
		show_timing("NOT OUT")
		Chars.play_oneshot_then_idle(sq_umpire if z > 0 else umpire, "signal_not_out", "idle")
	if direct and absf(margin) <= 1.15 and flow.mode == "match" and (not auto_play or replay_test):
		rp.request_runout(z,out)
	if direct or absf(margin) < 0.9:
		cam_rig.close_call(Vector3(0, 0, z), away)
	if out:
		live_run_count = int(pickup.completed)
		runs_started = false
		Chars.play(batter, "idle")
		Chars.play(nonstriker, "idle")
	pickup.phase = "decision"
	pickup.elapsed = 0.0

func begin_overthrow(dir: Vector3):
	var drift := Vector3(dir.x, 0.0, dir.z).normalized()
	ball_vel = drift * (6.2 + minf(absf(float(pickup.throw_error)), 2.3) * 1.9)
	ball_pos.y = ph.BALL_RADIUS
	pickup.phase = "overthrow"
	pickup.elapsed = 0.0
	pickup.backed = false
	pickup.at_throw_completed = live_completed_runs()
	pickup.recovery += 1

func advance_overthrow(dt: float):
	var sub: Dictionary = ph.field_step(ball_pos, ball_vel, true, ball_kind, dt, surface_at(ball_pos + ball_vel * dt))
	show_flying_ball(sub.p)
	ball_vel = sub.v
	var cover: Node3D = pickup.backup
	var quick: bool = pickup.elapsed <= 0.45
	if not quick and not pickup.get("extra_run", false) and (not cover or cover.position.distance_to(ball_pos) > 0.84):
		pickup.extra_run = true
		pickup.runs = maxi(int(pickup.get("at_throw_completed", 0)), maxi(int(pickup.runs), live_run_count)) + 1
		if auto_runs():
			start_early_runs(pickup.runs)
		show_timing("OVERTHROW")
	if (not cover or not quick) and fielders.size() > 0:
		var distance := INF
		for chaser: Node3D in fielders:
			var x := chaser.position.distance_squared_to(ball_pos)
			if chaser.visible and x < distance:
				cover = chaser
				distance = x
	if cover:
		var delta := Vector2(ball_pos.x - cover.position.x, ball_pos.z - cover.position.z)
		if delta.length() <= 0.70:
			pickup.f = cover
			pickup.start = ball_pos
			pickup.style = "field_collect"
			pickup.phase = "gather"
			pickup.elapsed = 0.0
			pickup.fumble = false
			pickup.duration = 0.30 if rain_on else 0.23
			pickup.backed = quick
			Chars.play_controlled(cover, "field_collect")
			if delta.length_squared() > 0.01:
				cover.rotation.y = atan2(delta.x, delta.y)
			if quick:
				show_timing("BACKED UP")
			return
		go_to_ball(cover, delta, dt)
	if pickup.elapsed > 3.0 or maxf(absf(ball_pos.x), absf(ball_pos.z)) > ROOF_HALF:
		finish_field_return(false, "fielded overthrow")

func check_trapped_ball(previous: Vector3, dt: float) -> bool:
	if flow.mode == "practice" or ball_pos.y > 1.45 or (not ball_rolling and ball_vel.length() > 7.4):
		trapped_age = 0.0
		return false
	var inside := false
	for i in range(prop_pockets.size()):
		var pocket := prop_pockets[i]
		if pocket.has_point(ball_pos) or pocket.intersects_segment(previous, ball_pos) != null:
			inside = true
			trapped_label = "CHAI CART" if i == prop_pockets.size() - 1 else "PLANTER"
			ball_vel *= exp(-28.0 * dt)
			break
	if not inside:
		trapped_age = 0.0
		return false
	trapped_age += dt
	if trapped_age < 0.13:
		return false
	dead_ball_rebowl(trapped_label)
	return true

func dead_ball_rebowl(reason: String):
	cancel_early_runs()
	running_extra = ""
	pickup.clear()
	keeper_exchange.clear()
	ball_live = false
	trail_on = false
	ball.visible = false
	resolved = true
	wall_bonus = 0
	last_return.clear()
	if trial_live:
		trial_pending = true
	trial_live = false
	show_callout("DEAD BALL",COL.cream)
	show_timing(reason + " • REBOWL")
	umpire_ruling("dead_ball")
	state = BETWEEN
	between_t = -0.38
	schedule_bowler_walkback(false,0.0,0.40)

func finish_field_return(out: bool, note: String):
	var r := int(pickup.completed) if out else live_completed_runs()
	var extra_throw: int = maxi(0,r-int(pickup.get("at_throw_completed",r))) if pickup.get("extra_run",false) else 0
	last_return.merge({"end": pickup.end, "out": out, "direct": pickup.get("direct_hit", false), "relay": pickup.get("relay_done", false), "overthrow": pickup.get("extra_run", false), "overthrow_runs":extra_throw, "backed": pickup.get("backed", false), "runs": r}, true)
	if r == 0 or out:
		if not out:
			cancel_early_runs()
		runs_started = false
		run_t = 0.0
		if out:
			var striker_dismissed: bool = (last_return.end > 0.0) == (r % 2 == 1)
			if not striker_dismissed:
				# Reuse the striker slot for the departing batter animation, even when it was the partner.
				swap_strike()
			show_callout("RUN OUT!", COL.red)
	var z: float = pickup.end
	pickup.clear()
	if not out and z > 0.0 and held_hb == keeper.get_meta("model").get_meta("hand_ball"):
		start_keeper_exchange(r, note, true)
	else:
		end_ball(r, out, note)

func laws_pad_out(previous: Vector3, impact: Vector3) -> bool:
	# Straight projected delivery + low impact in line. This is a simplified preset,
	# not a full implementation of MCC's pitching, shot and impact tests.
	return meta.rules_preset == 2 and flow.mode != "practice" and not trial_live and not free_hit and not cur_noball and not contacted and stump_bound and bounced and absf(dd.get("x_t",9.0)) <= .48 and absf(impact.x) < .38 and impact.y < .72 and previous.z < Z_STUMPS

func track_keeper_delivery(dt: float) -> bool:
	var chasing: bool = keeper_exchange.get("phase", "") == "bye_chase"
	if not chasing and ball_pos.z < keeper.position.z - 1.05 and not (pad_checked and ball_rolling) and inbound_clock < 3.3:
		return false
	if not chasing:
		var keeper_x := clampf(ball_pos.x, -1.82 if keeper_standing_up else -2.4, 1.82 if keeper_standing_up else 2.4)
		keeper.position.x = move_toward(keeper.position.x, keeper_x, dt * (5.4 if keeper_standing_up else 6.2))
		if ball_pos.z >= keeper.position.z - 0.40 and ball_pos.z <= keeper.position.z + 0.75 and absf(ball_pos.x - keeper.position.x) < 0.77 and ball_pos.y <= 2.65:
			start_keeper_exchange()
			return true
		if ball_pos.z >= keeper.position.z + 0.75 or inbound_clock > 3.3 or (pad_checked and ball_rolling):
			keeper_exchange = {"phase": "bye_chase", "elapsed": 0.0}
			chasing = true
	if chasing:
		var move := Vector2(ball_pos.x - keeper.position.x, ball_pos.z - keeper.position.z)
		var horizontal := Vector2(ball_vel.x, ball_vel.z)
		var led := move + horizontal.limit_length(7.7) * 0.23
		go_to_ball(keeper, led, dt)
		if not runs_started and not trial_live and flow.mode != "practice" and auto_runs() and (led.length_squared() > 4.84 or ball_pos.y > 2.1):
			running_extra = "LB" if pad_checked else "B"
			will_swing = false
			swing_missed = true
			start_early_runs(2 if match_card and match_card.solo else 1)
		elif auto_runs() and runs_started and live_run_count == 1 and live_completed_runs() == 1 and led.length() > 3.0:
			start_early_runs(2)
		if move.length() < 0.70 and ball_pos.y <= 1.54:
			if runs_started:
				keeper_exchange.clear()
				resolved = true
				state = HITBALL
				begin_pickup(keeper)
				pickup.runs = live_run_count
			else:
				start_keeper_exchange(0, "dot (keeper chased bye)")
			return true
		if inbound_clock > 6.4 or boundary_extent(ball_pos) >= ROOF_HALF:
			keeper_exchange.clear()
			if boundary_extent(ball_pos) >= ROOF_HALF and flow.mode != "practice" and not trial_live:
				cancel_early_runs()
				running_extra = "LB" if pad_checked else "B"
				end_ball(4, false, "boundary " + ("leg-byes" if pad_checked else "byes"))
			else:
				end_ball(live_completed_runs(), false, "keeper chase")
			return true
	return false

func start_keeper_exchange(r := 0, note := "", already_held := false):
	resolved = true
	ball.global_position = ball_pos
	if not already_held:
		keeper.rotation.y = PI
	Chars.play_controlled(keeper, "keeper_take")
	if already_held:
		(keeper.get_meta("anim") as AnimationPlayer).seek(0.24, true)
	keeper_exchange = {"phase": "hold" if already_held else "take", "elapsed": 0.0, "start": ball_pos, "runs": r, "note": note}
	state = FLIGHT

func advance_keeper_exchange(d: float):
	keeper_exchange.elapsed += d
	var t: float = keeper_exchange.elapsed
	var start: Vector3 = keeper_exchange.start
	var ap: AnimationPlayer = keeper.get_meta("anim")
	match keeper_exchange.phase:
		"take":
			ap.seek(minf(t * 2.5, 0.24), true)
			show_flying_ball(start.lerp(hand_point(keeper), clampf(t / 0.10, 0.0, 1.0)))
			if t >= 0.10:
				hold_ball_with(keeper)
				keeper_exchange.phase = "hold"
				keeper_exchange.elapsed = 0.0
		"hold":
			ap.seek(0.24 + minf(t, 0.17), true)
			if t >= 0.16:
				claim_bowler_for_return()
				bowler_back_for_return(0.24)
				keeper.look_at(Vector3(bowler.position.x, keeper.position.y, bowler.position.z), Vector3.UP, true)
				Chars.play_controlled(keeper, "throw")
				keeper_exchange.phase = "release"
				keeper_exchange.elapsed = 0.0
		"release":
			bowler_back_for_return(d)
			ap.seek(minf(t * 1.6, 0.38), true)
			if t >= 0.23:
				keeper_exchange.start = hand_point(keeper)
				clear_held_ball()
				show_flying_ball(keeper_exchange.start)
				Chars.play(keeper, "throw", 1.1, 0.38)
				Chars.play_controlled(bowler, "keeper_take")
				keeper_exchange.phase = "flight"
				keeper_exchange.elapsed = 0.0
		"flight":
			var u := clampf(t / 0.63, 0.0, 1.0)
			var receiver: AnimationPlayer = bowler.get_meta("anim")
			receiver.seek(0.24 * u, true)
			var at := start.lerp(hand_point(bowler), u)
			at.y += 0.85 * sin(u * PI)
			show_flying_ball(at)
			if u >= 1.0:
				hold_ball_with(bowler)
				Chars.play(bowler, "keeper_take", 1.0, 0.24)
				var runs_out: int = keeper_exchange.runs
				var reason: String = keeper_exchange.note
				keeper_exchange.clear()
				end_ball(runs_out, false, reason if not reason.is_empty() else ("off pads" if pad_checked else "dot (keeper)"))

# landing marker for the bowling aim (#48): teal disc on the pitch, moves with
# the direction slider and pulses with the power meter
func _make_bowl_mark():
	var cm = CylinderMesh.new()
	cm.top_radius = 0.45
	cm.bottom_radius = 0.45
	cm.height = 0.02
	var mat = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.20, 0.80, 0.78, 0.55)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.material = mat
	bowl_mark = MeshInstance3D.new()
	bowl_mark.mesh = cm
	bowl_mark.visible = false
	add_child(bowl_mark)

func set_bowl_mark(on: bool, x := 0.0, z := 5.0, pulse := 0.0):
	if bowl_mark == null:
		_make_bowl_mark()
	bowl_mark.visible = on
	if on:
		bowl_mark.position = Vector3(x, 0.03, z)
		var sc = 1.0 + 0.12 * sin(pulse * 6.0)
		bowl_mark.scale = Vector3(sc, 1.0, sc)

# Preserve the selected side of the strip and a full two-foot clear zone
# beyond the outer edge of the ring, with extra room for the rig's feet.
func legal_field_spot(at: Vector3, from := Vector3.RIGHT) -> Vector3:
	var p := Vector2(at.x, at.z - FIELD_RING_CENTER_Z)
	if p.length_squared() < FIELD_MIN_RADIUS * FIELD_MIN_RADIUS:
		var ray := p.normalized() if p.length_squared() > 0.0001 else Vector2(from.x, from.z - FIELD_RING_CENTER_Z).normalized()
		if ray.is_zero_approx(): ray = Vector2.RIGHT
		p = ray * FIELD_MIN_RADIUS
	at.x = p.x
	at.z = p.y + FIELD_RING_CENTER_Z
	var min_x := FIELD_MIN_STRIP_X if at.z > -9.05 and at.z < 9.45 else 0.0
	# Leave both batter stance areas clear, including mirrored guards and a
	# step to spin. Push sideways so the ring clearance can only increase.
	for crease: float in [7.0, -8.0]:
		var dz := maxf(0.0, absf(at.z - crease) - 0.95)
		if dz < FIELD_BATTER_CLEARANCE:
			min_x = maxf(min_x, 1.2 + sqrt(FIELD_BATTER_CLEARANCE * FIELD_BATTER_CLEARANCE - dz * dz))
	if absf(at.x) < min_x:
		var side := signf(at.x) if absf(at.x) > 0.01 else (-1.0 if from.x < 0.0 else 1.0)
		at.x = side * min_x
	return at

func tween_outfielder(tw: Tween, f: Node3D, target: Vector3, duration: float) -> MethodTweener:
	var start := legal_field_spot(f.position)
	var finish := legal_field_spot(target, start)
	return tw.tween_method(func(t: float):
		if is_instance_valid(f): f.position = legal_field_spot(start.lerp(finish, t), start), 0.0, 1.0, duration)

func reset_fielders(animated := false):
	for i in range(min(fielders.size(), fielder_home.size())):
		var f: Node3D = fielders[i]
		if not f.visible:
			continue
		var home: Vector3 = legal_field_spot(fielder_home[i], f.position)
		fielder_home[i] = home
		var stride := home - f.position
		if animated and stride.length() > 0.6:
			f.rotation.y = atan2(stride.x, stride.z)
			Chars.play(f, "field_walk", 1.12)
			var tw := create_tween()
			field_reset_tweens.append(tw)
			tween_outfielder(tw, f, home, minf(0.53, stride.length() * 0.10)).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(field_set_ready.bind(f))
		else:
			f.position = home
			field_set_ready(f)

func field_set_ready(f: Node3D):
	var toward := Vector3(0, 0, 6) - f.position
	f.rotation = Vector3(0, atan2(toward.x, toward.z), 0)
	Chars.play_oneshot_then_idle(f, "field_set", "keeper_ready")
	f.set_meta("last_clip", "keeper_ready")

func fx_sphere() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = .13
	mesh.height = .26
	mesh.radial_segments = 8
	mesh.rings = 4
	return mesh

func spawn_ghost(p: Vector3, radius := .13, life := .32):
	if trail_pool == null: trail_pool = FxPool.new(self,32,fx_sphere(),mat(COL.gold,true,true,.75))
	while trail_pool.active.size() >= ghost_cap: trail_pool.release_at(0)
	var node: MeshInstance3D = trail_pool.acquire(p)
	node.set_meta("radius",radius/.13)
	node.set_meta("life",life)
	node.set_meta("left",life)
	node.scale = Vector3.ONE*(radius/.13)
	node.material_override.albedo_color = Color(COL.gold,.78)

func dust_mote(p: Vector3, radius: float, tint: Color, life: float):
	if dust_pool == null: dust_pool = FxPool.new(self,24,fx_sphere(),mat(COL.cream,false,true,.60))
	var node: MeshInstance3D = dust_pool.acquire(p)
	node.set_meta("radius",radius/.13)
	node.set_meta("life",life)
	node.set_meta("left",life)
	node.set_meta("alpha",tint.a)
	node.scale = Vector3.ONE*(radius/.13)
	node.material_override.albedo_color = tint

func update_fx(dt: float):
	for pool in [trail_pool,dust_pool]:
		if pool == null: continue
		for i in range(pool.active.size()-1,-1,-1):
			var node: MeshInstance3D = pool.active[i]
			var left: float = node.get_meta("left")-dt
			if left <= 0.0:
				pool.release_at(i)
				continue
			node.set_meta("left",left)
			var f: float = left/float(node.get_meta("life"))
			node.scale = Vector3.ONE *float(node.get_meta("radius"))*lerpf(.18,1.0,f)
			var tint: Color = node.material_override.albedo_color
			tint.a = f*float(node.get_meta("alpha",.78))
			node.material_override.albedo_color = tint
	if confetti_pool:
		for i in range(confetti_pool.active.size()-1,-1,-1):
			var node: MeshInstance3D = confetti_pool.active[i]
			node.position.y -= dt*3.2
			node.rotation_degrees.x += dt*220
			node.rotation_degrees.z += dt*170
			if node.position.y < 0: confetti_pool.release_at(i)

# boundary light-up (#71): the parapet glows gold for a moment
func parapet_glow():
	if nyc and nyc.urban_roof and nyc.urban_roof.visible: nyc.flash_brick(COL.gold)
	for pn in parapet_nodes:
		if pn == null or not is_instance_valid(pn):
			continue
		var m0 = pn.material_override
		if m0 == null:
			continue
		m0.emission_enabled = true
		m0.emission = COL.gold
		m0.emission_energy_multiplier = 1.4
		var tw = create_tween()
		tw.tween_property(m0, "emission_energy_multiplier", 0.0, 0.7)

func spawn_reaction(text: String):
	return  # UI pass: no floating crowd text over the field (Z: clean field, commentary is audio only)
	var pool = neighbor_kids.filter(func(k): return k != null and is_instance_valid(k))
	if pool.is_empty():
		return
	var k = pool[randi() % pool.size()]
	var l = Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = 0.012
	l.outline_size = 18
	l.modulate = Color(1.0, 0.95, 0.6)
	l.outline_modulate = Color(0.25, 0.12, 0.05)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = k.position + Vector3(0, 3.1, 0)
	add_child(l)
	var tw = create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 1.2, 1.4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(l, "modulate:a", 0.0, 1.4)
	tw.chain().tween_callback(l.queue_free)

# fielder calls (#32): a quick "MINE!" bubble over the fielder going for it
func clear_authentic_replay_callouts() -> void:
	if bark_tw and bark_tw.is_valid(): bark_tw.kill()
	if field_bark: field_bark.hide()
	if hud_callout: hud_callout.modulate.a = 0.0
	for bubble in get_tree().get_nodes_in_group("field_callout_3d"):
		bubble.hide()

func spawn_call(f: Node3D, text: String):
	if f == null or not is_instance_valid(f):
		return
	var l = Label3D.new()
	l.text = text
	l.font_size = 72
	l.pixel_size = 0.012
	l.outline_size = 16
	l.modulate = Color(0.8, 1.0, 0.9)
	l.outline_modulate = Color(0.05, 0.2, 0.1)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = f.position + Vector3(0, 2.2, 0)
	add_child(l)
	l.add_to_group("field_callout_3d")
	var tw2 = create_tween().set_parallel(true)
	tw2.tween_property(l, "position:y", l.position.y + 0.8, 1.0).set_trans(Tween.TRANS_SINE)
	tw2.tween_property(l, "modulate:a", 0.0, 1.0)
	tw2.chain().tween_callback(l.queue_free)

func release_flash(p: Vector3):
	spawn_ghost(p,.16,.24)
	spawn_ghost(p,.30,.17)

func dust_puff(p: Vector3):
	dust_mote(p,.18,Color(COL.cream,.6),.34)

# six fireworks (#66): rockets rise, then burst into confetti
func fireworks(o: Vector3):
	if quality == 0:
		spawn_confetti(o, 16)
		return
	for i in range(3):
		var r0 = add_sphere(self, 0.1, o + Vector3(rng.randf_range(-2.0, 2.0), 0.0, rng.randf_range(-2.0, 2.0)), COL.gold, true)
		var apex = o + Vector3(rng.randf_range(-4.0, 4.0), rng.randf_range(6.0, 9.0), rng.randf_range(-4.0, 4.0))
		var tw = create_tween()
		tw.tween_property(r0, "position", apex, 0.5 + i * 0.18)
		tw.tween_callback(func(): spawn_confetti(apex, 14))
		tw.tween_callback(r0.queue_free)

func spawn_confetti(origin: Vector3, n: int, tint := Color(0, 0, 0, 0)):
	if confetti_pool == null:
		var box := BoxMesh.new()
		box.size = Vector3(.12,.02,.18)
		confetti_pool = FxPool.new(self,60,box,mat(COL.gold,true,true))
	n = max(1, int(n * (1.0 if quality == 2 else (0.65 if quality == 1 else 0.35))))
	var cols = [COL.gold, COL.teal, COL.rust, COL.cream, COL.plum] if tint.a <= 0.0 else [tint,tint,COL.gold,tint,COL.cream]
	for i in range(n):
		var at := origin + Vector3(rng.randf_range(-2.5, 2.5),rng.randf_range(0,2.5),rng.randf_range(-2.5,2.5))
		var node: MeshInstance3D = confetti_pool.acquire(at)
		var color: Color = cols[i%cols.size()]
		node.material_override.albedo_color = color
		node.material_override.emission = color

func pigeon_flutter():
	for pg in pigeons:
		var base = pg.position
		var tw = create_tween()
		tw.tween_property(pg, "position", base + Vector3(rng.randf_range(-3, -1), rng.randf_range(2, 4), rng.randf_range(-2, 2)), 0.35)
		tw.tween_interval(1.4)
		tw.tween_property(pg, "position", base, 0.8)

func update_aim_hud():
	for i in range(hud_aim.size()):
		hud_aim[i].add_theme_color_override("font_color", COL.gold if i == aim_idx else Color(1, 1, 1, 0.35))

func _input(event):
	# Owned gestures keep their lane after crossing the center or passing over HUD.
	if _owned_bat_event(event):
		get_viewport().set_input_as_handled()
		return
	if cam_rig != null and cam_rig.skippable and cam_rig.cine_t > 0.0:
		if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
			cam_rig.cine_t = 0.0
			cam_rig.skippable = false
	if rp != null and rp.playing:
		if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed) or (event is InputEventKey and event.pressed):
			rp.finish()
			get_viewport().set_input_as_handled()

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3 and OS.is_debug_build() and not OS.has_feature("rxi_release"):
		debug_on = not debug_on
		_ensure_debug()
		debug_label.visible = debug_on
		debug_lines.visible = debug_on
	if state == TITLE:
		if ui != null and ui.cur_screen == "trainer": return
		if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed) or (event is InputEventKey and event.pressed):
			flow.open_setup()
		return
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_SPACE:
				_on_swing()
			KEY_R:
				_on_run_pressed()
			KEY_A, KEY_LEFT:
				aim_idx = max(0, aim_idx - 1)
				update_aim_hud()
			KEY_D, KEY_RIGHT:
				aim_idx = min(4, aim_idx + 1)
				update_aim_hud()
			KEY_ESCAPE, KEY_P:
				_on_pause()
		return
	_begin_bat_event(event)

func batting_gestures_active() -> bool:
	var area := get_viewport().get_visible_rect().size
	return not auto_play and is_instance_valid(bowl) and not bowl.active and area.x >= area.y and state in [BOWL_RUNUP, BOWL_ARM, FLIGHT] and not (rp != null and rp.playing)

func _cancel_bat_pointers():
	move_pointer = NO_BAT_POINTER
	shot_pointer = NO_BAT_POINTER
	move_requested = false
	shot_triggered = false
	shot_accepted = false

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_cancel_bat_pointers()

func _begin_bat_event(event):
	if not batting_gestures_active(): return
	var id: int
	if event is InputEventScreenTouch and event.pressed:
		id = event.index
		last_bat_touch_at = Time.get_ticks_msec()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION and Time.get_ticks_msec() - last_bat_touch_at > 400:
		id = BAT_MOUSE_POINTER
	else:
		return
	var box := get_viewport().get_visible_rect()
	var pt: Vector2 = event.position
	if not box.has_point(pt): return
	var left_half := pt.x < box.get_center().x
	if left_half != lefty:
		if move_pointer != NO_BAT_POINTER: return
		move_pointer = id
		move_start = pt
		move_origin = Vector2(batter.position.x, batter.position.z)
		move_goal = move_origin
		move_requested = false
	else:
		if shot_pointer != NO_BAT_POINTER: return
		shot_pointer = id
		shot_start = pt
		shot_last = pt
		shot_last_at = Time.get_ticks_usec()
		shot_speed = 0.0
		shot_triggered = false
		shot_accepted = false
	if qa_log: print("[bat gesture] claim ", id, " lane=", "move" if id == move_pointer else "shot", " owners=", [move_pointer,shot_pointer])
	get_viewport().set_input_as_handled()

func _owned_bat_event(event) -> bool:
	if not batting_gestures_active():
		return false
	var id: int
	var lift := false
	var cancel := false
	var pos: Vector2
	if event is InputEventScreenTouch and not event.pressed:
		id = event.index
		pos = event.position
		lift = true
		cancel = event.canceled
	elif event is InputEventScreenDrag:
		id = event.index
		pos = event.position
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		id = BAT_MOUSE_POINTER
		pos = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		id = BAT_MOUSE_POINTER
		pos = event.position
		lift = true
	else:
		return false
	if id == move_pointer:
		if not cancel and not lift:
			var v := pos - move_start
			if move_requested or v.length_squared() >= 9.0:
				var size2 := get_viewport().get_visible_rect().size
				var k := maxf(1.0, minf(size2.x, size2.y))
				var desired := move_origin + v * Vector2(5.8, 3.25) / k
				move_goal = desired.clamp(move_guard - Vector2(1.04, 0.51), move_guard + Vector2(1.04, 0.43))
				if not move_requested:
					step_out_t = -1.0
					if qa_log: print("[bat gesture] move ", id, " target=", move_goal, " owners=", [move_pointer,shot_pointer])
				move_requested = true
		if lift: move_pointer = NO_BAT_POINTER
		return true
	if id == shot_pointer:
		# A release cannot fire. The moment the first directional drag crosses the
		# dead zone is the timing input; later drag samples only raise shot power.
		if not lift and not cancel: _sample_bat_swipe(pos)
		if lift: shot_pointer = NO_BAT_POINTER
		return true
	return false

func _sample_bat_swipe(pos: Vector2):
	var now := Time.get_ticks_usec()
	var v := pos - shot_start
	var dist := v.length()
	var dt := maxf(0.012, (now - shot_last_at) / 1000000.0)
	var instant := minf(2800.0, pos.distance_to(shot_last) / dt)
	shot_speed = maxf(shot_speed, instant)
	shot_last = pos
	shot_last_at = now
	if dist < BAT_SWIPE_START: return
	var distance_gain := smoothstep(BAT_SWIPE_START, 190.0 / sens_mult, dist)
	var speed_gain := smoothstep(180.0, 1800.0 / sens_mult, shot_speed)
	var power := distance_gain * lerpf(0.26, 1.0, speed_gain)
	var wants_lift := dist >= SWIPE_LOFT / sens_mult
	if not shot_triggered:
		shot_triggered = true
		if state == FLIGHT and not resolved and swing_age > 0.45 and not leave_mode:
			swipe_apply(v, false)
			_on_swing(power, wants_lift)
			shot_accepted = not locked_shot.is_empty()
			if qa_log and shot_accepted: print("[bat gesture] swing ", shot_pointer, " move=", move_pointer, " power=", power, " aim=", locked_shot.aim, " z=", locked_shot.pressed_z)
	elif shot_accepted and state == FLIGHT and not locked_shot.is_empty():
		locked_shot.gesture_power = maxf(float(locked_shot.gesture_power), power)
		if wants_lift and not locked_shot.loft and not swing_missed and not resolved:
			_promote_swipe_loft()

func _promote_swipe_loft():
	# A long stroke still gives access to lofted shots. Keep the timing, aim,
	# and contact plane from the first real swipe sample, even if loft comes later.
	var hand: float = locked_shot.hand
	var aim: float = locked_shot.aim
	var chosen: String = ph.choose_shot(aim, true, false, dd, locked_shot.gesture_height, float(locked_shot.gesture_line) * hand, block_mode, point_field_is_up(hand))
	if flow.mode == "practice" and flow.trainer_matches(aim, true, false): chosen = flow.trainer_shot
	var clip: String = ph.SHOTS[chosen].clip
	var ap: AnimationPlayer = batter.get_meta("anim")
	var phase := minf(ap.current_animation_position, float(locked_shot.impact) - 0.006)
	locked_shot.name = chosen
	locked_shot.loft = true
	locked_shot.clip = "bat_" + clip
	shot_kind = clip
	Chars.play_controlled(batter, locked_shot.clip)
	ap.seek(phase, true)

func _bat_drag_update(delta: float):
	if not batting_gestures_active():
		if move_requested or move_pointer != NO_BAT_POINTER or shot_pointer != NO_BAT_POINTER: _cancel_bat_pointers()
		return
	if not move_requested: return
	var b := 1.0 - exp(-17.0 * minf(delta, 0.06))
	batter.position.x = lerpf(batter.position.x, move_goal.x, b)
	batter.position.z = lerpf(batter.position.z, move_goal.y, b)

func swipe_apply(vec: Vector2, sets_loft: bool = true):
	# up the screen = straight; sideways = square; down = behind. Long swipe = loft.
	var a = atan2(vec.x, -vec.y)   # full 360: 0 straight, + off side, +-PI behind the batter
	swipe_ang = a
	a = clamp(a, -1.45, 1.45)   # bucket only for the 5-way HUD
	use_swipe_ang = true
	if a < -0.7: aim_idx = 0
	elif a < -0.2: aim_idx = 1
	elif a <= 0.2: aim_idx = 2
	elif a <= 0.7: aim_idx = 3
	else: aim_idx = 4
	update_aim_hud()
	if sets_loft: loft = vec.length() >= SWIPE_LOFT / sens_mult
	if btn_loft:
		btn_loft.set_pressed_no_signal(loft)

func inject_swipe(dx: float, dy: float):
	# test helper: synthetic touch press, drag and release
	var view := get_viewport().get_visible_rect().size
	var start := view * Vector2(0.25 if lefty else 0.75, 0.72)
	var xf := get_viewport().get_final_transform()
	var t = InputEventScreenTouch.new()
	t.position = xf * start
	t.pressed = true
	Input.parse_input_event(t)
	for i in range(1, 4):
		await get_tree().create_timer(0.03).timeout
		var dr = InputEventScreenDrag.new()
		dr.position = xf * (start + Vector2(dx, dy) * (i / 3.0))
		Input.parse_input_event(dr)
	var r = InputEventScreenTouch.new()
	r.position = xf * (start + Vector2(dx, dy))
	r.pressed = false
	Input.parse_input_event(r)

func save_shot(path: String):
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	img.save_png(path)
	print("[shot] " + path)


# ---- INPUT HOOKS for the on-screen controls (UI agent calls these) ----
# stick_aim(dir): dir is the stick vector, x right, y DOWN (screen space), length 0..1.
#   up = straight, left/right = square, down = behind. Length >= 0.85 = lofted.
#   A zero vector is ignored, so the last aim is kept when the thumb lifts.
func stick_aim(dir: Vector2):
	if dir.length() < 0.15:
		return
	swipe_apply(dir.normalized() * (SWIPE_LOFT if dir.length() >= 0.85 else 1.0))

# bat_swing(): the round bat button calls this once per press.
func bat_swing():
	_on_swing()

# =====================================================================
# SCENE LOOK (visuals): time of day, team kits, pergola, planters, string lights.
# Public hooks for menus/UI/gameplay:
#   set_time_of_day("day" | "sunset" | "dusk" | "night")
#   set_team_kits(bat_team, field_team)   teams: "sun" | "kites" | "monsoon"
# Web: add ?tod=night to the page URL to preview a time of day.
# =====================================================================
var env_ref: Environment
var sky_mat: ProceduralSkyMaterial
var sun_light: DirectionalLight3D
var sunball_node: MeshInstance3D
var sunball_mat: StandardMaterial3D
var tod_name = "day"
var skyfx: Node3D
var bat_team = "sun"
var field_team = "kites"
var night_nodes: Array = []
var string_bulbs: Array = []
var shaft_nodes: Array = []
var mote_batch: MultiMeshInstance3D
var mote_base: Array = []
var firefly_batch: MultiMeshInstance3D
var firefly_base: Array = []
var cshadow_nodes: Array = []
var puddle_nodes: Array = []
var haze_nodes: Array = []
var rainbow_node: MeshInstance3D = null
var lightning_flash: MeshInstance3D = null
var lightning_t := 8.0
var flood_nodes: Array = []
var glint_quad: MeshInstance3D = null
var glint_t := 6.0
var glint_active := false
var ambient_cycle := false
var ambient_t := 0.0
var ambient_i := 0
var neighbor_kids: Array = []
var moon_node: MeshInstance3D
var night_lights: Array = []
var win_nodes: Array = []
var parapet_nodes: Array = []
var roof_mat: StandardMaterial3D
var tex_cache = {}

const TODS = {
	"day": {"top": Color(0.24, 0.52, 0.94), "hor": Color(0.78, 0.88, 1.0), "gh": Color(0.80, 0.86, 0.94), "gb": Color(0.42, 0.44, 0.52),
		"sun_col": Color(1.0, 0.97, 0.9), "sun_e": 0.78, "amb": Color(0.78, 0.83, 0.95), "amb_e": 0.5, "fog": Color(0.68, 0.80, 0.97), "fog_d": 0.003,
		"disc": false, "disc_col": Color(1, 1, 0.9), "cloud": Color(1, 1, 1), "cloud_a": 0.85, "night": false, "sun_rot": Vector3(-50, 170, 0)},
	"golden": {"top": Color(0.42, 0.60, 0.82), "hor": Color(1.0, 0.86, 0.58), "gh": Color(0.85, 0.64, 0.40), "gb": Color(0.30, 0.20, 0.22),
		"sun_col": Color(1.0, 0.90, 0.68), "sun_e": 0.95, "amb": Color(0.72, 0.72, 0.90), "amb_e": 0.45, "fog": Color(1.0, 0.80, 0.52), "fog_d": 0.0058,
		"disc": true, "disc_col": Color(1.0, 0.9, 0.6), "cloud": Color(1.0, 0.88, 0.78), "cloud_a": 0.5, "night": false, "sun_rot": Vector3(-38, 178, 0)},
	"sunset": {"top": Color(0.36, 0.52, 0.64), "hor": Color(1.00, 0.66, 0.34), "gh": Color(0.80, 0.55, 0.34), "gb": Color(0.22, 0.12, 0.24),
		"sun_col": Color(1.0, 0.80, 0.55), "sun_e": 0.85, "amb": Color(0.62, 0.64, 0.84), "amb_e": 0.44, "fog": Color(1.0, 0.70, 0.40), "fog_d": 0.0068,
		"disc": true, "disc_col": Color(1.0, 0.92, 0.6), "cloud": Color(1.0, 0.80, 0.72), "cloud_a": 0.55, "night": false, "sun_rot": Vector3(-28, 178, 0)},
	"dusk": {"top": Color(0.30, 0.22, 0.52), "hor": Color(1.0, 0.52, 0.52), "gh": Color(0.70, 0.40, 0.50), "gb": Color(0.15, 0.10, 0.22),
		"sun_col": Color(1.0, 0.62, 0.58), "sun_e": 0.6, "amb": Color(0.62, 0.48, 0.70), "amb_e": 0.5, "fog": Color(1.0, 0.56, 0.50), "fog_d": 0.007,
		"disc": true, "disc_col": Color(1.0, 0.62, 0.45), "cloud": Color(0.95, 0.55, 0.65), "cloud_a": 0.6, "night": false, "sun_rot": Vector3(-14, 178, 0)},
	"night": {"top": Color(0.025, 0.045, 0.16), "hor": Color(0.14, 0.16, 0.38), "gh": Color(0.12, 0.14, 0.30), "gb": Color(0.04, 0.05, 0.10),
		"sun_col": Color(0.58, 0.68, 1.0), "sun_e": 0.6, "amb": Color(0.30, 0.36, 0.64), "amb_e": 0.75, "fog": Color(0.10, 0.13, 0.30), "fog_d": 0.006,
		"disc": false, "disc_col": Color(1, 1, 1), "cloud": Color(0.35, 0.38, 0.6), "cloud_a": 0.35, "night": true, "sun_rot": Vector3(-35, 160, 0)},
}

const KITS = {
	"sun": {"shirt": Color(0.13, 0.62, 0.60), "pants": Color(0.14, 0.17, 0.30), "cap": Color(0.96, 0.90, 0.78), "stripe": Color(1.0, 0.85, 0.3), "badge": Color(1.0, 0.8, 0.25), "stripe2": 0},
	"kites": {"shirt": Color(0.40, 0.25, 0.62), "pants": Color(0.30, 0.20, 0.48), "cap": Color(0.40, 0.25, 0.62), "stripe": Color(0.55, 0.9, 0.75), "badge": Color(0.55, 0.9, 0.75), "stripe2": 1},
	"monsoon": {"shirt": Color(0.20, 0.42, 0.88), "pants": Color(0.12, 0.16, 0.45), "cap": Color(0.96, 0.80, 0.25), "stripe": Color(0.98, 0.8, 0.25), "badge": Color(0.98, 0.85, 0.3), "stripe2": 1},
	"six": {"shirt": Color(0.85, 0.25, 0.35), "pants": Color(0.30, 0.12, 0.20), "cap": Color(0.85, 0.25, 0.35), "stripe": Color(1.0, 0.9, 0.5), "badge": Color(1.0, 0.9, 0.5), "stripe2": 0},
}

func build_scene_looks():
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("new URLSearchParams(location.search).get('tod') || ''")
		if typeof(q) == TYPE_STRING and TODS.has(q):
			tod_name = q
	merge_on = true
	build_pergola()
	build_rooftop_set()
	build_planters()
	build_dressing_extras()
	merge_flush()
	build_neighbors()
	build_cat()
	build_vent_spinner()
	build_crow()
	build_night_props()
	build_ironzee_roof_art()
	set_team_kits(bat_team, field_team)
	set_time_of_day(tod_name)

# Places display props in the existing spectator and rooftop staging areas.
func build_ironzee_roof_art():
	var art := Node3D.new()
	art.name="IronzeeRooftopArt"
	add_child(art)
	IronzeeArt.place(art,"02","WovenCharpai",Vector3(-14.4,0,2.75),Vector3(1.3,1.3,1.3),-16.,true)
	IronzeeArt.place(art,"03","PlasticChairs",Vector3(-13.6,0,3.75),Vector3(1.3,1.3,1.3),21.,true)
	var old_line := IronzeeArt.place(art,"04","NeighborLaundry",Vector3(-13.4,7.14,-14.2),Vector3(1.35,1.1,1.35),-8.)
	nyc_old_decor.append(old_line)
	nyc_old_decor.append(IronzeeArt.place(art,"05","AntennaAndDish",Vector3(-19.1,2.76,-18.35),Vector3.ONE,26.))
	IronzeeArt.place(art,"08","PigeonCoop",Vector3(-17.8,0,7.6),Vector3(1.25,1.25,1.25),22.,true)
	IronzeeArt.place(art,"09","PaintedPlanters",Vector3(-15.9,0,7.25),Vector3(1.4,1.4,1.4),8.)
	var sign := IronzeeArt.place(art,"11","SwappableRoofBillboard",Vector3(14.8,2.55,-21.0),Vector3(1.9,1.9,1.9),0.)
	var ink := Label3D.new()
	ink.text="ROOFTOP XI"
	ink.font=preload("res://fonts/Bungee-Regular.ttf")
	ink.font_size=43
	ink.pixel_size=.007
	ink.position=Vector3(0,1.12,-.142)
	ink.modulate=Color(.10,.24,.25)
	ink.outline_size=0
	sign.add_child(ink)
	IronzeeArt.place(art,"12","CornerStoreNeon",Vector3(14.8,2.37,-1.25),Vector3(1.05,1.05,1.05),-90.)
	IronzeeArt.place(art,"13","FairyLightStrand",Vector3(-15.6,2.46,-1.6),Vector3(1.35,1.0,1.15),90.)
	IronzeeArt.place(art,"14","KiteAndSpool",Vector3(-16.0,.24,4.2),Vector3.ONE,32.)
	# Gear corner: display-only, never confused with the active crease or ball.
	var rack_pos := Vector3(-11.2,0,-1.15)
	var rack_col := Color(.42,.24,.14)
	add_box(art,Vector3(1.30,.08,.40),rack_pos+Vector3(0,.04,0),rack_col)
	add_box(art,Vector3(1.30,.085,.075),rack_pos+Vector3(0,.48,-.115),rack_col)
	for x in [-.58,.58]: add_box(art,Vector3(.075,.48,.075),rack_pos+Vector3(x,.24,-.115),rack_col)
	IronzeeArt.place(art,"16","SpareWillowBat",rack_pos+Vector3(-.36,.04,.08),Vector3.ONE,0.,true).rotation_degrees.x=-15.
	IronzeeArt.place(art,"17","SpareTapedBat",rack_pos+Vector3(0,.04,.08),Vector3.ONE,0.,true).rotation_degrees.x=-15.
	IronzeeArt.place(art,"18","SpareStickerBat",rack_pos+Vector3(.36,.04,.08),Vector3.ONE,0.,true).rotation_degrees.x=-15.
	IronzeeArt.place(art,"19","SpareStumps",Vector3(-13.15,.11,-.25),Vector3(.85,.85,.85),-20.,true).rotation_degrees.x=82.
	add_box(art,Vector3(.95,.11,.32),Vector3(-12.2,.055,.75),rack_col)
	IronzeeArt.place(art,"20","FourBallDisplay",Vector3(-12.2,.12,.75),Vector3(.85,.85,.85),-16.)
	IronzeeArt.place(art,"21","OpenCricketKitBag",Vector3(-11.3,0,-.3),Vector3(1.28,1.28,1.28),17.,true)
	IronzeeArt.place(art,"22","SpareGlovesAndPads",Vector3(-12.75,0,.28),Vector3.ONE,-9.)
	# Named 15-bone models are lowered from T-pose for the audience only.
	# The match actors above still use their full authored animation rig.
	IronzeeArt.place(art,"23","AaravSpectator",Vector3(-14.0,.02,4.80),Vector3(1.16,1.16,1.16),70.)
	IronzeeArt.place(art,"24","KabirSpectator",Vector3(-14.05,.02,5.97),Vector3(1.15,1.15,1.15),77.)
	IronzeeArt.place(art,"25","RehanSpectator",Vector3(-14.05,.02,7.13),Vector3(1.12,1.12,1.12),74.)
	IronzeeArt.place(art,"26","MidnightKitesSpectator",Vector3(-14.0,.02,8.32),Vector3(1.18,1.18,1.18),66.)
	var duel := IronzeeArt.place(art,"27","NeighborKiteDuel",Vector3(-11.65,7.36,-12.5),Vector3(.88,.88,.88),48.)
	nyc_neighbors.append({"rig":duel,"proxy":null,"old":duel.position,"new":Vector3(-9.9,0.,-18.65)})

func build_pergola():
	var base = Vector3(-15.5, 0, -1.0)
	var wood = Color(0.55, 0.38, 0.28)
	for dz in [-2.4, 2.4]:
		for dx in [-1.2, 1.2]:
			add_box(self, Vector3(0.22, 3.3, 0.22), base + Vector3(dx, 1.65, dz), wood)
	for dz in [-2.4, 2.4]:
		add_box(self, Vector3(2.9, 0.2, 0.22), base + Vector3(0, 3.35, dz), wood)
	for i in range(9):
		add_box(self, Vector3(0.14, 0.12, 5.4), base + Vector3(-1.2 + i * 0.3, 3.5, 0), Color(0.50, 0.34, 0.25))
	var bl = [Color(0.92, 0.28, 0.58), Color(0.98, 0.45, 0.70), Color(0.85, 0.20, 0.50)]
	for i in range(26):
		var b = add_sphere(self, rng.randf_range(0.22, 0.4), base + Vector3(rng.randf_range(-1.5, 1.5), 3.6 + rng.randf_range(-0.1, 0.35), rng.randf_range(-2.8, 2.8)), bl[i % 3])
		b.scale = Vector3(1, 0.7, 1)
	for i in range(8):
		add_sphere(self, 0.3, base + Vector3(rng.randf_range(-1.3, 1.3), 3.0 - rng.randf() * 1.2, (2.4 if i % 2 == 0 else -2.4)), Color(0.22, 0.48, 0.25))

func build_planters():
	var cols = [Color(0.98, 0.78, 0.25), Color(0.95, 0.35, 0.55), Color(0.98, 0.55, 0.25), Color(0.96, 0.95, 0.9)]
	var idx = 0
	for x in range(-18, 19, 4):
		var pos = Vector3(x + rng.randf_range(-0.6, 0.6), 0, -ROOF_HALF + 1.2)
		prop_pockets.append(AABB(pos - Vector3(.42,0,.42),Vector3(.84,1.30,.84)))
		add_cyl(self, 0.42, 0.65, pos + Vector3(0, 0.32, 0), Color(0.78, 0.40, 0.25))
		var bsh = add_sphere(self, 0.55, pos + Vector3(0, 1.0, 0), Color(0.25, 0.52, 0.28))
		bush_nodes.append({"n": bsh, "y0": pos.y + 1.0, "ph": randf() * TAU})
		bush_meshes.append(bsh)
		for j in range(7):
			add_flower(pos + Vector3(rng.randf_range(-0.45, 0.45), 1.15 + rng.randf_range(-0.1, 0.5), rng.randf_range(-0.4, 0.4)), cols[(idx + j) % 4])
		idx += 1
	# bright flower pots along the near parapet and beside the pitch ends
	for x2 in [-16.0, -11.5, -7.0, 7.0, 11.5, 16.0]:
		var pp = Vector3(x2, 0, ROOF_HALF - 1.0)
		prop_pockets.append(AABB(pp - Vector3(.53,0,.46),Vector3(1.06,1.42,.92)))
		# UI pass: bigger foreground pots and fuller foliage like the mockup corners
		add_cyl(self, 0.5, 0.75, pp + Vector3(0, 0.37, 0), Color(0.85, 0.42, 0.26))
		add_cyl(self, 0.56, 0.12, pp + Vector3(0, 0.78, 0), Color(0.7, 0.34, 0.2))
		var bsh2 = add_sphere(self, 0.66, pp + Vector3(0, 1.25, 0), Color(0.27, 0.56, 0.3))
		bush_nodes.append({"n": bsh2, "y0": pp.y + 1.25, "ph": randf() * TAU})
		bush_meshes.append(bsh2)
		var bsh3 = add_sphere(self, 0.45, pp + Vector3(0.3, 1.0, 0.15), Color(0.22, 0.50, 0.28))
		bush_nodes.append({"n": bsh3, "y0": pp.y + 1.0, "ph": randf() * TAU})
		bush_meshes.append(bsh3)
		for j in range(6):
			add_flower(pp + Vector3(rng.randf_range(-0.45, 0.45), 1.45 + rng.randf() * 0.4, rng.randf_range(-0.45, 0.45)), cols[(idx + j) % 4])
		idx += 1
	for z in [-6.0, 4.0, 11.0]:
		for sx in [-1.0, 1.0]:
			var pos2 = Vector3(sx * (ROOF_HALF - 1.0), 0, z)
			prop_pockets.append(AABB(pos2 - Vector3(.39,0,.39),Vector3(.78,1.21,.78)))
			add_cyl(self, 0.38, 0.6, pos2 + Vector3(0, 0.3, 0), Color(0.78, 0.40, 0.25))
			var bsh4 = add_sphere(self, 0.5, pos2 + Vector3(0, 0.95, 0), Color(0.25, 0.52, 0.28))
			bush_nodes.append({"n": bsh4, "y0": pos2.y + 0.95, "ph": randf() * TAU})
			bush_meshes.append(bsh4)
			for j in range(5):
				add_flower(pos2 + Vector3(rng.randf_range(-0.4, 0.4), 1.1 + rng.randf() * 0.4, rng.randf_range(-0.4, 0.4)), cols[(idx + j) % 4])
			idx += 1

func glow_mat(c: Color) -> StandardMaterial3D:
	var m = mat(c, true, true)
	m.disable_fog = true
	return m

func glow_c(c: Color) -> Material:
	var k = c.to_html()
	if not glow_cache.has(k):
		glow_cache[k] = glow_mat(c)
	return glow_cache[k]

# extra lived-in dressing (integration-15): second tank, stair shed with AC units and
# pipes, a right-side laundry line, and pennant bunting on the near parapet
func build_dressing_extras():
	# The compact second tank fills the same visual pocket (no physics change).
	nyc_old_decor.append(IronzeeArt.place(self,"01","IronzeeSecondTank",Vector3(23.5,0,-18),Vector3(1.45,1.36,1.45),-28.))
	var shed := Vector3(-18.5,0,-17.8)
	IronzeeArt.place(self,"10","IronzeeStairwell",shed,Vector3(1.7,1.55,1.55),0.,true)
	IronzeeArt.place(self,"06","IronzeeACAndVent",Vector3(-14.3,0,-18.1),Vector3(1.2,1.2,1.2),-9.)
	nyc_old_decor.append(IronzeeArt.place(self,"07","IronzeePipes",Vector3(-18.8,2.70,-18.2),Vector3.ONE,12.))
	IronzeeArt.place(self,"15","IronzeeCratesTireBucket",Vector3(-15.6,0,-16.1),Vector3(1.18,1.18,1.18),16.)
	# UI pass B51-85: a cat sitting on the right parapet, watching the game
	var cat0 = Vector3(ROOF_HALF - 0.45, PARAPET_H, 5.5)
	add_box(self, Vector3(0.30, 0.34, 0.22), cat0 + Vector3(0, 0.17, 0), Color(0.25, 0.22, 0.20))
	add_sphere(self, 0.13, cat0 + Vector3(0, 0.44, 0.02), Color(0.25, 0.22, 0.20))
	add_box(self, Vector3(0.06, 0.10, 0.03), cat0 + Vector3(-0.07, 0.55, 0.02), Color(0.25, 0.22, 0.20))
	add_box(self, Vector3(0.06, 0.10, 0.03), cat0 + Vector3(0.07, 0.55, 0.02), Color(0.25, 0.22, 0.20))
	var tail = add_cyl(self, 0.025, 0.34, cat0 + Vector3(0.17, 0.16, -0.05), Color(0.25, 0.22, 0.20))
	tail.rotation_degrees.z = 25.0
	# UI pass B51-85: a kid's bike leaning on the bulkhead shed
	var bk0 = Vector3(-20.6, 0, -ROOF_HALF + 4.4)
	for woff in [-0.55, 0.55]:
		var wheel = MeshInstance3D.new()
		var tm = TorusMesh.new()
		tm.inner_radius = 0.24
		tm.outer_radius = 0.30
		wheel.mesh = tm
		wheel.material_override = mat(Color(0.15, 0.15, 0.17))
		wheel.position = bk0 + Vector3(woff, 0.30, 0)
		add_child(wheel)
	add_box(self, Vector3(0.9, 0.06, 0.05), bk0 + Vector3(0, 0.48, 0), Color(0.80, 0.30, 0.20)).rotation_degrees.z = -12.0
	add_box(self, Vector3(0.05, 0.45, 0.05), bk0 + Vector3(0.55, 0.55, 0), Color(0.80, 0.30, 0.20)).rotation_degrees.z = -8.0
	add_box(self, Vector3(0.30, 0.05, 0.05), bk0 + Vector3(0.58, 0.78, 0), Color(0.20, 0.20, 0.22))
	# UI pass D146-175: soft light shafts over the skyline at golden/sunset/dusk
	for i in range(3):
		var sm2 = StandardMaterial3D.new()
		sm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm2.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sm2.albedo_color = Color(1.0, 0.75, 0.45, 0.09)
		var pm = PlaneMesh.new()
		pm.size = Vector2(4.0, 15.0)
		var shf = MeshInstance3D.new()
		shf.mesh = pm
		shf.material_override = sm2
		shf.position = Vector3(-7.0 + i * 7.5, 11.0, -19.5)
		shf.rotation_degrees = Vector3(0, 0, -18.0)
		add_child(shf)
		shaft_nodes.append(shf)
	# right-side laundry line, visible from the batting camera
	var r1 = Vector3(ROOF_HALF - 1.2, 0, -7.0)
	var r2 = Vector3(ROOF_HALF - 1.2, 0, 3.0)
	add_cyl(self, 0.06, 2.6, r1 + Vector3(0, 1.3, 0), COL.plum)
	add_cyl(self, 0.06, 2.6, r2 + Vector3(0, 1.3, 0), COL.plum)
	add_box(self, Vector3(0.03, 0.03, 10.0), Vector3(ROOF_HALF - 1.2, 2.5, -2.0), COL.cream)
	var rcols = [COL.teal, COL.cream, COL.rust, COL.blue, COL.plum, COL.cream]
	for i in range(6):
		var cl3 = add_box(self, Vector3(0.05, 1.05, 0.95), Vector3(ROOF_HALF - 1.2, 1.9, -6.2 + i * 1.55), rcols[i])
		cloths.append(cl3)
	# pennant bunting along the near parapet cap
	var bcols = [COL.teal, Color(0.30, 0.55, 0.95), Color(0.55, 0.75, 1.0), COL.cream, Color(0.20, 0.35, 0.80)]
	add_box(self, Vector3(40.0, 0.025, 0.025), Vector3(0, PARAPET_H + 0.5, ROOF_HALF + 0.4), COL.cream)
	for i in range(25):
		var bx = -19.0 + i * 1.58
		var pen = add_box(self, Vector3(0.34, 0.42, 0.03), Vector3(bx, PARAPET_H + 0.22, ROOF_HALF + 0.4), bcols[i % 5])
		pen.rotation.z = 0.78
		pennants.append({"n": pen, "ph": bx * 0.35})  # #234
		anim_meshes_extra.append(pen)




func build_neighbors():
	var spots = [
		Vector3(-15.6, 7.64, -11.8), Vector3(-13.4, 7.64, -12.2),
		Vector3(-18.5, 2.77, -19.0), Vector3(ROOF_HALF + 0.35, 1.0, -8.0),
		Vector3(23.5, 4.95, -18.0), Vector3(-8.0, 1.05, -ROOF_HALF - 0.4),
	]
	var grounded := [Vector3(-17.2,0.,-7.),Vector3(-18.8,0.,-9.5),Vector3(-18.2,0.,-16.),Vector3(18.8,0.,-8.),Vector3(17.3,0.,-17.8),Vector3(-8.1,0.,-18.7)]
	var shirts = [Color(0.95, 0.75, 0.25), Color(0.30, 0.45, 0.90), Color(0.92, 0.92, 0.90), Color(0.85, 0.40, 0.30), Color(0.55, 0.25, 0.60), Color(0.20, 0.70, 0.40)]
	for i in range(spots.size()):
		var k = build_kid(shirts[i], i % 2 == 0)
		k.scale = Vector3.ONE * 1.2
		k.position = spots[i]
		add_child(k)
		k.look_at(Vector3(0, spots[i].y, 2.0))
		k.rotate_y(PI)
		Chars.play(k, "idle", 0.9, randf())
		neighbor_kids.append(k)
		make_spectator_lod(k,shirts[i])
		nyc_neighbors.append({"rig":k,"proxy":crowd_lod.back().proxy,"old":spots[i],"new":grounded[i]})
	# #215: a kid on the left house roof who waves when a six is hit
	waver_kid = build_kid(Color(0.95, 0.45, 0.20), true)
	waver_kid.scale = Vector3.ONE * 1.2
	waver_kid.position = Vector3(-23.5, 0.05, -8.5)
	add_child(waver_kid)
	waver_kid.look_at(Vector3(0, 0.05, 2.0))
	waver_kid.rotate_y(PI)
	Chars.play(waver_kid, "idle", 0.9, randf())

func _cheer_neighbors():
	for k in neighbor_kids:
		if k == null or not is_instance_valid(k):
			continue
		Chars.play(k, "celebrate", 1.0, randf())
		var tw = create_tween()
		tw.tween_interval(2.2 + randf())
		tw.tween_callback(Chars.play.bind(k, "idle", 0.9, randf()))

func _wave_spectator():
	# #215: the balcony kid pumps an arm at a six, then settles
	if waver_kid == null or not is_instance_valid(waver_kid):
		return
	Chars.play(waver_kid, "appeal", 1.1, 0.0)
	var wtw = create_tween()
	wtw.tween_interval(1.0)
	wtw.tween_callback(Chars.play.bind(waver_kid, "appeal", 1.1, 0.0))
	wtw.tween_interval(1.0)
	wtw.tween_callback(Chars.play.bind(waver_kid, "idle", 0.9, 0.0))

var walk_pending := false
var wicket_test := false
var rp = null
var replay_test := false
var replay_shot_dir := ""
var wt_n := 0

func _deject(k: Node3D):
	if k == null or not is_instance_valid(k) or not k.has_meta("chars"):
		return
	if fast or flow.mode != "match" or k != batter:
		Chars.play(k, "dejected", 0.85)
		return
	# dismissed batter: head down, walks off, then the next batter walks in
	# #132: three exits - the standard drag off to the left, a slower head-down trudge, or off to the right past the incoming batter
	var dstyle = randi() % 3
	waiting_for_guard = true
	walk_pending = true
	Chars.play(k, "dejected", [0.85, 0.65, 0.85][dstyle])
	if deject_tw and deject_tw.is_valid():
		deject_tw.kill()
	deject_tw = create_tween()
	deject_tw.tween_interval([0.6, 1.1, 0.6][dstyle])
	deject_tw.tween_callback(func():
		k.rotation.y = -PI / 2.0 if dstyle < 2 else PI / 2.0
		Chars.play(k, "run", [0.5, 0.38, 0.45][dstyle]))
	deject_tw.tween_property(k, "position", Vector3(-10.0 if dstyle < 2 else 10.0, 0.0, 8.5), [1.8, 2.4, 1.9][dstyle])
	# #131: the new batter walks in three ways - brisk jog, easy jog with a twirl, slow swagger with a bat salute
	var wstyle = randi() % 3
	deject_tw.tween_callback(func():
		k.position = Vector3(10.0, 0.0, 8.5)
		k.rotation.y = -PI / 2.0
		cam_rig.batter_entry()
		Chars.play(k, "run", [0.5, 0.38, 0.3][wstyle]))
	deject_tw.tween_property(k, "position", Vector3(0.55, 0.0, 7.0), [1.6, 2.0, 2.4][wstyle])
	deject_tw.tween_callback(func():
		k.rotation = Vector3(0, PI, 0)
		if wstyle == 1:
			Chars.play_oneshot_then_idle(k, "bat_twirl", "bat_idle")
		elif wstyle == 2:
			Chars.play_oneshot_then_idle(k, "highfive", "bat_idle")  # bat salute to the pavilion
		else:
			Chars.play(k, "bat_idle"))
	# The next striker takes guard on arrival. The next delivery waits for it.
	deject_tw.tween_callback(func():
		if k == batter:
			Chars.play(k, "bat_guard")
			if umpire and is_instance_valid(umpire):
				Chars.play_oneshot_then_idle(umpire, "point", "idle"))
	deject_tw.tween_interval(0.45)
	deject_tw.tween_callback(func():
		if k == batter:
			reveal_guard()
			sfx("tap", -16.0))
	deject_tw.tween_interval(0.22)
	deject_tw.tween_callback(func():
		waiting_for_guard = false
		if k == batter:
			Chars.play(k, "idle"))



var cat_node: Node3D

var vent_head: Node3D = null
var crow_node: Node3D = null
var crow_wing_l: MeshInstance3D = null
var crow_wing_r: MeshInstance3D = null
const CROW_HOME = Vector3(-22.6, 6.3, 5.6)   # nest in the krishnachura canopy
const CROW_AWAY = Vector3(-13.0, 8.15, -10.2)  # clothesline rail on the house roof

func build_crow():
	# #239: a crow commutes between the krishnachura nest and the clothesline roof
	crow_node = Node3D.new()
	add_child(crow_node)
	var black = Color(0.10, 0.09, 0.11)
	add_box(crow_node, Vector3(0.16, 0.14, 0.34), Vector3(0, 0.1, 0), black)
	add_sphere(crow_node, 0.085, Vector3(0, 0.22, 0.19), black)
	add_box(crow_node, Vector3(0.03, 0.03, 0.08), Vector3(0, 0.21, 0.28), Color(0.85, 0.70, 0.20))
	crow_wing_l = add_box(crow_node, Vector3(0.34, 0.02, 0.18), Vector3(-0.24, 0.14, 0), black)
	crow_wing_r = add_box(crow_node, Vector3(0.34, 0.02, 0.18), Vector3(0.24, 0.14, 0), black)
	add_box(self, Vector3(0.5, 0.1, 0.5), CROW_HOME + Vector3(0, -0.12, 0), Color(0.35, 0.25, 0.15))
	crow_node.position = CROW_HOME

func build_vent_spinner():
	# #238: a turbine vent spins on the neighbor house roof near the crowd kids
	var vent = Node3D.new()
	vent.position = Vector3(-12.0, 7.14, -10.2)
	add_child(vent)
	add_cyl(vent, 0.09, 0.5, Vector3(0, 0.25, 0), Color(0.55, 0.56, 0.60))
	var head = Node3D.new()
	head.position = Vector3(0, 0.58, 0)
	vent.add_child(head)
	add_sphere(head, 0.10, Vector3.ZERO, Color(0.70, 0.71, 0.75), true)
	for vi in range(6):
		var bang = vi * PI / 3.0
		var blade = add_box(head, Vector3(0.30, 0.16, 0.02), Vector3(0.17, 0, 0).rotated(Vector3.UP, bang), Color(0.84, 0.85, 0.88), true)
		blade.rotation.y = bang
		blade.rotation.z = 0.5
	vent_head = head

func build_cat():
	cat_node = Node3D.new()
	cat_node.position = Vector3(10.0, 0, 10.0)
	add_child(cat_node)
	var black = Color(0.12, 0.10, 0.12)
	var body = add_box(cat_node, Vector3(0.14, 0.14, 0.34), Vector3(0, 0.16, 0), black)
	body.rotation.x = 0.06
	add_sphere(cat_node, 0.085, Vector3(0, 0.27, 0.20), black)
	var ear_l = add_box(cat_node, Vector3(0.03, 0.05, 0.02), Vector3(-0.04, 0.35, 0.20), black)
	ear_l.rotation.z = 0.3
	var ear_r = add_box(cat_node, Vector3(0.03, 0.05, 0.02), Vector3(0.04, 0.35, 0.20), black)
	ear_r.rotation.z = -0.3
	var tail = add_box(cat_node, Vector3(0.03, 0.03, 0.26), Vector3(0, 0.24, -0.26), black)
	tail.rotation.x = -0.7
	_cat_wander()

func _cat_wander():
	if cat_node == null or not is_instance_valid(cat_node):
		return
	var spots = [Vector3(10, 0, 10), Vector3(-6, 0, 12), Vector3(14, 0, -2), Vector3(-11, 0, 6), Vector3(6, 0, -12)]
	var dst = spots[randi() % spots.size()]
	var tw = create_tween()
	tw.tween_interval(randf_range(2.0, 5.0))
	tw.tween_callback(_cat_face.bind(dst))
	tw.tween_property(cat_node, "position", dst, 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_cat_wander)

func _cat_face(dst: Vector3):
	if cat_node != null and is_instance_valid(cat_node) and cat_node.position.distance_to(dst) > 0.05:
		cat_node.look_at(Vector3(dst.x, 0, dst.z))

func mynas_scatter():
	# #222: run-up flushes the field mynas to the far parapet
	for m in mynas:
		if m["flying"] or not is_instance_valid(m["n"]):
			continue
		m["flying"] = true
		if m["tw"] != null and (m["tw"] as Tween).is_valid():
			(m["tw"] as Tween).kill()
		m["n"].rotation = Vector3.ZERO
		var tw2 = create_tween()
		m["tw"] = tw2
		tw2.tween_property(m["n"], "position", m["away"], 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func mynas_return():
	# #222: mynas settle back on the outfield once the ball is dead
	for m in mynas:
		if not m["flying"] or not is_instance_valid(m["n"]):
			continue
		if m["tw"] != null and (m["tw"] as Tween).is_valid():
			(m["tw"] as Tween).kill()
		var tw3 = create_tween()
		m["tw"] = tw3
		tw3.tween_interval(randf_range(6.0, 14.0))
		tw3.tween_property(m["n"], "position", m["home"], 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw3.tween_callback(func(): m["flying"] = false)

func umpire_ruling(kind: String):
	var clip: String = {"wide":"signal_wide","no_ball":"signal_no_ball","leg_bye":"signal_leg_bye","dead_ball":"signal_dead"}.get(kind, "")
	if clip.is_empty(): return
	if umpire and is_instance_valid(umpire):
		Chars.play_oneshot_then_idle(umpire,clip,"idle")
	if kind in ["wide", "no_ball", "dead_ball"]:
		announce_shot("wide_ball" if kind == "wide" else kind)

func _umpire_signal() -> void:
	if umpire == null or not is_instance_valid(umpire):
		return
	Chars.play_oneshot_then_idle(umpire, "appeal", "idle")

func _dugout_cheer():
	# #226: the substitutes hop off the bench for a six, then settle back
	for sb in dugout_subs:
		if not is_instance_valid(sb["n"]):
			continue
		if sb["tw"] != null and (sb["tw"] as Tween).is_valid():
			(sb["tw"] as Tween).kill()
		var tw4 = create_tween()
		sb["tw"] = tw4
		tw4.tween_property(sb["n"], "position:y", sb["home"].y + 0.35, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw4.tween_property(sb["n"], "position:y", sb["home"].y, 0.25)
		tw4.tween_interval(0.12)
		tw4.tween_property(sb["n"], "position:y", sb["home"].y + 0.30, 0.16)
		tw4.tween_property(sb["n"], "position:y", sb["home"].y, 0.28)

var practice_targets: Node3D = null
var crowd: Array = []
var traffic: Array = []
var sight_screen: Node3D = null
var elder_fan_pivot: Node3D = null
var dog_body: Node3D = null
var flag_strips: Array = []
var peepal: Node3D = null
var crowd_3d: AudioStreamPlayer3D = null
var target_cool := {}

func _build_crowd():
	# #93: neighbor kids cheering from the house roof (the clothesline roof on the left)
	# #94: one shared kid build, just different shirt colors and caps
	var roof_y = 7.14
	var spots = [Vector3(-16.2, roof_y, -9.6), Vector3(-14.8, roof_y, -9.4), Vector3(-13.4, roof_y, -9.7), Vector3(-12.2, roof_y, -9.4)]
	var cols = [Color(0.9, 0.5, 0.3), Color(0.4, 0.7, 0.9), Color(0.85, 0.8, 0.35), Color(0.6, 0.9, 0.55)]
	for i in range(spots.size()):
		var k = build_kid(cols[i], i % 2 == 0)
		k.position = spots[i]
		k.scale = Vector3.ONE * 0.8
		add_child(k)
		k.look_at(Vector3(0, roof_y, 0), Vector3.UP)
		Chars.play(k, "idle", 0.9, 0.23 * i)  # #127: the crowd watches quietly until a six or a wicket lifts them
		crowd.append(k)
		make_spectator_lod(k,cols[i])
		nyc_neighbors.append({"rig":k,"proxy":crowd_lod.back().proxy,"old":spots[i],"new":Vector3(-17.65+i*.80,0.,-4.75)})
	# #118: their cheering comes from their roof on the left, not from everywhere
	crowd_3d = AudioStreamPlayer3D.new()
	crowd_3d.stream = SFX["cheer"]
	crowd_3d.position = Vector3(-14.5, roof_y + 1.2, -9.5)
	crowd_3d.unit_size = 5.0
	crowd_3d.max_distance = 60.0
	add_child(crowd_3d)

var crowd_settle_tw: Tween = null
# #127/#128: on a six or a wicket the roof crowd and the neighbours jump up cheering, then settle back down
func _crowd_moment():
	var group = crowd + neighbor_kids
	for k in group:
		if k and is_instance_valid(k) and k.has_meta("chars"):
			Chars.play(k, "celebrate", 1.0, randf() * 0.3)
	if crowd_settle_tw and crowd_settle_tw.is_valid():
		crowd_settle_tw.kill()
	crowd_settle_tw = create_tween()
	crowd_settle_tw.tween_interval(3.5)
	crowd_settle_tw.tween_callback(func():
		for k2 in group:
			if k2 and is_instance_valid(k2) and k2.has_meta("chars"):
				Chars.play(k2, "idle", 0.9, randf()))

func crowd_cheer():
	# #118: positional cheer from the neighbor roof on big moments
	if crowd_3d and not crowd_3d.playing and meta and meta.sfx_vol > .001:
		crowd_3d.volume_db = -5.0 + meta.sfx_db() + mix_gain("cheer")
		crowd_3d.play()

func _build_practice_targets():
	# #168: target practice - smash the tank ring, smash the neon ring
	practice_targets = Node3D.new()
	add_child(practice_targets)
	for spec in [[Vector3(-10, 0.12, -12), COL.teal, "TANK"], [Vector3(12, 0.12, -10), Color(1.0, 0.25, 0.55), "NEON"]]:
		var ring = MeshInstance3D.new()
		var tm = TorusMesh.new()
		tm.inner_radius = 1.6
		tm.outer_radius = 2.3
		ring.mesh = tm
		ring.rotation_degrees.x = 90
		ring.position = spec[0]
		ring.material_override = glow_mat(spec[1])
		practice_targets.add_child(ring)
		var pole = add_sphere(practice_targets, 0.3, spec[0] + Vector3(0, 1.2, 0), spec[1], true)
		pole.material_override = glow_mat(spec[1])
	practice_targets.visible = false

func _build_satellite_dish():
	# #172: satellite dish prop on the parapet corner, like a real Mumbai roof
	var dish = Node3D.new()
	dish.position = Vector3(17.5, 0, 10.5)
	add_child(dish)
	add_cyl(dish, 0.07, 1.1, Vector3(0, 0.55, 0), COL.plum)
	var bowl = add_sphere(dish, 0.55, Vector3(0, 1.25, 0), Color(0.85, 0.87, 0.9))
	bowl.scale = Vector3(1.0, 0.45, 1.0)
	bowl.rotation_degrees.x = -35.0
	add_cyl(dish, 0.02, 0.7, Vector3(0, 1.45, 0.3), COL.plum).rotation_degrees.x = 35.0

	var proxy := Node3D.new()
	proxy.position = dish.position
	add_child(proxy)
	var cheek := add_box(proxy,Vector3(.93,.16,.55),Vector3(0,1.17,0),Color(.72,.75,.8))
	cheek.rotation.z = -.4
	cheek.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	proxy.hide()
	prop_lod.append({"at":dish.position,"proxy":proxy,"detail":dish.find_children("*","MeshInstance3D",true,false)})

func _build_grass_patch():
	# #3: the visible grass patch that matches the physics zone in surface_at
	add_box(self, Vector3(6.5, 0.03, 6.0), Vector3(14.2, 0.02, 4.0), Color(0.35, 0.55, 0.3))

func build_night_props():
	# wall lamps on the shed, pergola and bulkhead - warm halos for the night roof
	# #212: steady diya row along the far and right parapet caps, dusk/night via night_nodes
	var diya_spots: Array = []
	for dx2 in range(10):
		diya_spots.append(Vector3(-13.5 + dx2 * 3.0, PARAPET_H + 0.14, -ROOF_HALF - 0.5))
	for dz2 in range(5):
		diya_spots.append(Vector3(ROOF_HALF + 0.5, PARAPET_H + 0.14, -13.5 + dz2 * 3.0))
	for dspot in diya_spots:
		add_box(self, Vector3(0.12, 0.05, 0.12), dspot + Vector3(0, 0.025, 0), Color(0.45, 0.25, 0.15))
		var dfl = add_sphere(self, 0.045, dspot + Vector3(0, 0.09, 0), Color(1.0, 0.72, 0.30), true)
		dfl.material_override = glow_mat(Color(1.0, 0.72, 0.30))
		night_nodes.append(dfl)
		var dh = add_sphere(self, 0.15, dspot + Vector3(0, 0.09, 0), Color(1.0, 0.72, 0.30), true)
		dh.material_override = mat(Color(1.0, 0.72, 0.30), true, true, 0.20)
		night_nodes.append(dh)
	# #217: moths around the lantern strings at dusk and night
	for mi2 in range(6):
		if string_bulbs.size() <= mi2 * 2:
			break
		var mh = add_sphere(self, 0.022, string_bulbs[mi2 * 2]["home"], Color(0.95, 0.88, 0.70), true)
		moth_nodes.append({"n": mh, "home": string_bulbs[mi2 * 2]["home"], "ph": randf() * TAU, "r": randf_range(0.22, 0.40)})
	var lamp_spots = [
		Vector3(-18.5, 2.2, -16.6), Vector3(-15.5, 2.3, 1.6), Vector3(-15.5, 2.3, -3.6), Vector3(20.2, 2.0, -8.0),
	]
	for lp in lamp_spots:
		add_box(self, Vector3(0.16, 0.10, 0.12), lp, Color(0.25, 0.22, 0.20))
		var lb = add_sphere(self, 0.09, lp + Vector3(0, -0.12, 0), Color(1.0, 0.85, 0.55), true)
		lb.material_override = glow_mat(Color(1.0, 0.85, 0.55))
		night_nodes.append(lb)
		var halo = add_sphere(self, 0.34, lp + Vector3(0, -0.12, 0), Color(1.0, 0.82, 0.45), true)
		halo.material_override = mat(Color(1.0, 0.82, 0.45), true, true, 0.22)
		night_nodes.append(halo)
		# #76: cheap volumetric-style shaft card under the lamp
		var shaft = MeshInstance3D.new()
		var sq = QuadMesh.new()
		sq.size = Vector2(1.7, 2.4)
		shaft.mesh = sq
		var shmat = StandardMaterial3D.new()
		shmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		shmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		shmat.albedo_color = Color(1.0, 0.86, 0.5, 0.09)
		shaft.material_override = shmat
		shaft.position = lp + Vector3(0, -1.2, 0)
		add_child(shaft)
		shaft.look_at(Vector3(0, 0.6, 0), Vector3.UP)
		shaft.rotate_object_local(Vector3(1, 0, 0), 0.18)
		night_nodes.append(shaft)
		# #140: warm pool of light on the roof floor under the lamp
		var pool = add_sphere(self, 1.35, Vector3(clamp(lp.x, -19.0, 19.0), 0.035, clamp(lp.z, -19.0, 19.0)), Color(1.0, 0.85, 0.5), true)
		pool.scale.y = 0.03
		pool.material_override = mat(Color(1.0, 0.85, 0.5), true, true, 0.22)
		pool.material_override.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		night_nodes.append(pool)
	for i in range(20):
		mote_base.append(Vector3(-8.0+randf()*16.0,3.0+randf()*7.0,-19.5+randf()*1.2))
	mote_batch = ambient_batch(mote_base,Color(1,.85,.55,.90))
	mote_batch.hide()
	var glow = Color(1.0, 0.85, 0.5)
	var lantern_cols = [Color(1.0, 0.85, 0.45), Color(1.0, 0.6, 0.35), Color(1.0, 0.92, 0.7)]
	for i in range(34):
		var t = float(i) / 33.0
		var x = lerp(-19.0, 19.0, t)
		var y = 3.6 - 0.5 * abs(sin(t * PI * 4.0)) * 1.8
		var lc = lantern_cols[i % 3]
		var bulb = add_sphere(self, 0.15, Vector3(x, y, -ROOF_HALF + 0.6), lc, true)
		bulb.scale = Vector3(1, 1.4, 1)
		bulb.material_override = glow_mat(lc)
		night_nodes.append(bulb)
		string_bulbs.append({"n": bulb, "home": bulb.position, "ax": Vector3(0, 0, 1)})  # #211
	for sx in [-1.0, 1.0]:
		for i in range(20):
			var t2 = float(i) / 19.0
			var z = lerp(-19.0, 14.0, t2)
			var y2 = 3.5 - 0.45 * abs(sin(t2 * PI * 3.0))
			var lc2 = lantern_cols[i % 3]
			var bulb2 = add_sphere(self, 0.15, Vector3(sx * (ROOF_HALF - 0.4), y2, z), lc2, true)
			bulb2.scale = Vector3(1, 1.4, 1)
			bulb2.material_override = glow_mat(lc2)
			night_nodes.append(bulb2)
			string_bulbs.append({"n": bulb2, "home": bulb2.position, "ax": Vector3(1, 0, 0)})  # #211

	# rooftop story props: plastic chairs, woven charpai, satellite dish + TV antenna on the shed
	var shed_p = Vector3(-18.5, 0, -ROOF_HALF + 2.2)
	var chair_cols = [Color(0.92, 0.90, 0.84), Color(0.15, 0.62, 0.58)]
	for ci in range(2):
		var ch = Node3D.new()
		ch.position = Vector3(-12.5 + ci * 1.5, 0, 2.2)
		ch.rotation.y = PI * (0.75 + ci * 0.5)
		add_child(ch)
		add_box(ch, Vector3(0.45, 0.05, 0.42), Vector3(0, 0.42, 0), chair_cols[ci])
		add_box(ch, Vector3(0.45, 0.5, 0.05), Vector3(0, 0.7, -0.21), chair_cols[ci])
		for lx in [-0.18, 0.18]:
			for lz in [-0.16, 0.16]:
				add_cyl(ch, 0.025, 0.42, Vector3(lx, 0.21, lz), chair_cols[ci])
	# #260: an elder watches from the plastic chair by the pitch, fanning himself
	# (the roof crowd #93 stands and the #226 bench sits at the far parapet; nobody sits pitchside)
	var el = Node3D.new()
	el.position = Vector3(-11.0, 0, 2.2)
	el.rotation.y = PI * 1.25
	add_child(el)
	var skin260 = Color(0.72, 0.52, 0.38)
	add_box(el, Vector3(0.34, 0.46, 0.22), Vector3(0, 0.70, 0), Color(0.90, 0.88, 0.80))
	add_sphere(el, 0.15, Vector3(0, 1.06, 0), skin260)
	add_box(el, Vector3(0.17, 0.10, 0.12), Vector3(0, 0.96, 0.10), Color(0.85, 0.85, 0.85))
	add_box(el, Vector3(0.20, 0.07, 0.20), Vector3(0, 1.17, 0), Color(0.75, 0.75, 0.78))
	for sx260 in [-0.09, 0.09]:
		add_box(el, Vector3(0.10, 0.10, 0.32), Vector3(sx260, 0.45, 0.20), Color(0.55, 0.45, 0.35))
		add_box(el, Vector3(0.09, 0.40, 0.09), Vector3(sx260, 0.22, 0.36), skin260)
	add_box(el, Vector3(0.09, 0.36, 0.09), Vector3(-0.23, 0.66, 0.05), Color(0.90, 0.88, 0.80))
	elder_fan_pivot = Node3D.new()
	elder_fan_pivot.position = Vector3(0.23, 0.84, 0.02)
	el.add_child(elder_fan_pivot)
	add_box(elder_fan_pivot, Vector3(0.08, 0.30, 0.08), Vector3(0, -0.13, 0.06), Color(0.90, 0.88, 0.80))
	add_box(elder_fan_pivot, Vector3(0.20, 0.02, 0.16), Vector3(0, -0.30, 0.12), Color(0.85, 0.70, 0.40))
	# #261: the elder's street dog dozes curled up beside the chairs, breathing softly
	# (mynas #222 and perched birds #208 are the only animals so far)
	var dog = Node3D.new()
	dog.position = Vector3(-9.9, 0, 2.8)
	dog.rotation.y = PI * 1.1
	add_child(dog)
	var dog_fur = Color(0.68, 0.52, 0.32)
	dog_body = add_sphere(dog, 0.30, Vector3(0, 0.17, 0), dog_fur)
	dog_body.scale = Vector3(1.5, 0.6, 0.85)
	var dhead261 = add_sphere(dog, 0.17, Vector3(0.47, 0.20, 0.05), dog_fur)
	dhead261.scale = Vector3(1.15, 0.8, 0.8)
	add_sphere(dog, 0.04, Vector3(0.64, 0.17, 0.05), Color(0.15, 0.12, 0.10))
	add_box(dog, Vector3(0.08, 0.13, 0.05), Vector3(0.40, 0.33, -0.06), dog_fur * Color(0.7, 0.7, 0.7))
	add_box(dog, Vector3(0.08, 0.13, 0.05), Vector3(0.40, 0.33, 0.16), dog_fur * Color(0.7, 0.7, 0.7))
	var dtail = add_cyl(dog, 0.035, 0.34, Vector3(-0.38, 0.12, 0.18), dog_fur * Color(0.85, 0.85, 0.85))
	dtail.rotation.z = PI * 0.5
	dtail.rotation.y = -0.5
	# #262: a broadcast cameraman films the match from the right boundary edge
	# (complements #253's broadcast push-in; no other screen/broadcast crew exists)
	var tv = Node3D.new()
	tv.position = Vector3(13.5, 0, -3)
	tv.rotation.y = PI * 0.55
	add_child(tv)
	var rig_col = Color(0.16, 0.16, 0.18)
	for ta262 in [0.0, 2.094, 4.188]:
		var leg262 = add_cyl(tv, 0.028, 1.35, Vector3(sin(ta262) * 0.26, 0.66, cos(ta262) * 0.26), rig_col)
		leg262.rotation.x = cos(ta262) * 0.22
		leg262.rotation.z = -sin(ta262) * 0.22
	add_box(tv, Vector3(0.42, 0.26, 0.62), Vector3(0, 1.44, -0.05), rig_col)
	var lens262 = add_cyl(tv, 0.07, 0.24, Vector3(0, 1.44, -0.44), Color(0.08, 0.08, 0.09))
	lens262.rotation.x = PI * 0.5
	add_box(tv, Vector3(0.12, 0.10, 0.16), Vector3(0, 1.62, 0.02), rig_col)
	var tally = add_sphere(tv, 0.03, Vector3(0.14, 1.58, -0.20), Color(0.9, 0.15, 0.12))
	tally.material_override = mat(Color(0.9, 0.15, 0.12), true)
	add_box(tv, Vector3(0.52, 0.30, 0.34), Vector3(-0.75, 0.15, 0.35), Color(0.12, 0.12, 0.14))
	var op_skin = Color(0.62, 0.44, 0.30)
	for sx262 in [-0.10, 0.10]:
		add_box(tv, Vector3(0.12, 0.86, 0.12), Vector3(sx262 + 0.18, 0.43, 0.62), Color(0.35, 0.30, 0.22))
	add_box(tv, Vector3(0.38, 0.58, 0.24), Vector3(0.18, 1.15, 0.62), Color(0.15, 0.25, 0.45))
	add_sphere(tv, 0.15, Vector3(0.18, 1.58, 0.62), op_skin)
	add_box(tv, Vector3(0.24, 0.06, 0.24), Vector3(0.18, 1.71, 0.62), Color(0.10, 0.10, 0.10))
	add_box(tv, Vector3(0.06, 0.10, 0.06), Vector3(0.33, 1.63, 0.62), Color(0.10, 0.10, 0.10))
	for sx262b in [-0.03, 0.39]:
		var arm262 = add_box(tv, Vector3(0.08, 0.46, 0.08), Vector3(sx262b, 1.26, 0.38), Color(0.15, 0.25, 0.45))
		arm262.rotation.x = -0.9
	# #263: a chai thela by the right boundary serves the match, vendor at the counter
	# (shop awnings #A11-45 and lit sign strips #89 live on skyline facades; nothing on the roof itself)
	var thela = Node3D.new()
	thela.position = Vector3(14.8, 0, -1.2)
	thela.rotation.y = PI * 0.5
	add_child(thela)
	var wood263 = Color(0.55, 0.38, 0.22)
	add_box(thela, Vector3(1.5, 0.7, 0.8), Vector3(0, 0.72, 0), wood263)
	add_box(thela, Vector3(1.56, 0.06, 0.86), Vector3(0, 1.10, 0), Color(0.68, 0.50, 0.30))
	for wz in [-0.48, 0.48]:
		var wheel263 = add_cyl(thela, 0.30, 0.08, Vector3(wz, 0.30, 0.42), Color(0.20, 0.16, 0.12))
		wheel263.rotation.z = PI * 0.5
	for lz263 in [-0.6, 0.6]:
		add_box(thela, Vector3(0.07, 0.35, 0.07), Vector3(lz263, 0.17, -0.35), wood263)
	for pz263 in [-0.62, 0.62]:
		for px263 in [-0.36, 0.36]:
			add_cyl(thela, 0.03, 1.25, Vector3(pz263, 1.72, px263), Color(0.30, 0.24, 0.16))
	for si263 in range(5):
		add_box(thela, Vector3(0.30, 0.05, 1.0), Vector3(-0.60 + si263 * 0.30, 2.36 + si263 * 0.012, 0), Color(0.80, 0.36, 0.22) if si263 % 2 == 0 else Color(0.92, 0.88, 0.78))
	add_cyl(thela, 0.13, 0.24, Vector3(-0.35, 1.25, 0.05), Color(0.75, 0.75, 0.78))
	var spout263 = add_cyl(thela, 0.03, 0.18, Vector3(-0.24, 1.32, 0.12), Color(0.75, 0.75, 0.78))
	spout263.rotation.z = -0.7
	for gi263 in range(4):
		add_cyl(thela, 0.035, 0.10, Vector3(0.10 + gi263 * 0.14, 1.18, 0.18), Color(0.92, 0.90, 0.84))
	add_box(thela, Vector3(0.5, 0.34, 0.4), Vector3(0.55, 0.17, 0.75), Color(0.45, 0.30, 0.16))
	var vw263 = Color(0.60, 0.42, 0.28)
	for sx263 in [-0.10, 0.10]:
		add_box(thela, Vector3(0.11, 0.80, 0.11), Vector3(0.15 + sx263, 0.40, 0.78), Color(0.30, 0.26, 0.20))
	add_box(thela, Vector3(0.36, 0.58, 0.22), Vector3(0.15, 1.10, 0.78), Color(0.88, 0.84, 0.72))
	add_sphere(thela, 0.15, Vector3(0.15, 1.54, 0.78), vw263)
	add_box(thela, Vector3(0.22, 0.06, 0.22), Vector3(0.15, 1.66, 0.78), Color(0.30, 0.22, 0.14))
	add_box(thela, Vector3(0.10, 0.42, 0.06), Vector3(0.02, 1.22, 0.66), Color(0.95, 0.93, 0.88))
	var arm263 = add_box(thela, Vector3(0.08, 0.40, 0.08), Vector3(0.32, 1.24, 0.60), Color(0.88, 0.84, 0.72))
	arm263.rotation.x = -1.1
	add_cyl(thela, 0.035, 0.10, Vector3(0.32, 1.38, 0.42), Color(0.92, 0.90, 0.84))
	# #265: a big team flag flies over the crowd roof, waving in strips
	# (#234 is small pennant triangles on the far skyline wires; #211 is a hanging lantern)
	var flag_group := Node3D.new()
	flag_group.name = "LegacyRooftopFlag"
	add_child(flag_group)
	nyc_old_decor.append(flag_group)
	add_cyl(flag_group, 0.045, 2.8, Vector3(-11.5, 7.14 + 1.4, -9.5), Color(0.50, 0.50, 0.54))
	add_sphere(flag_group, 0.09, Vector3(-11.5, 7.14 + 2.86, -9.5), COL.gold)
	for i265 in range(5):
		var strip = add_box(flag_group, Vector3(0.34, 0.52, 0.02), Vector3(-11.5 + 0.19 + i265 * 0.33, 7.14 + 2.42, -9.5), COL.gold if i265 != 2 else Color(0.10, 0.45, 0.48))
		flag_strips.append(strip)
	# #266: a heavy pitch roller parked at the left edge, ready to roll the deck
	var roller = Node3D.new()
	roller.position = Vector3(-13.7, 0, -2.6)
	roller.rotation.y = 2.79
	add_child(roller)
	var drum266 = add_cyl(roller, 0.46, 1.15, Vector3(0, 0.46, 0), Color(0.62, 0.16, 0.12))
	drum266.rotation.z = PI * 0.5
	add_cyl(roller, 0.12, 1.25, Vector3(0, 0.46, 0), Color(0.25, 0.25, 0.28)).rotation.z = PI * 0.5
	for sx266 in [-0.55, 0.55]:
		var rail266 = add_box(roller, Vector3(0.08, 0.08, 1.3), Vector3(sx266, 0.72, 0.55), Color(0.30, 0.30, 0.33))
		rail266.rotation.x = -0.5
	add_box(roller, Vector3(1.2, 0.07, 0.07), Vector3(0, 1.12, 1.05), Color(0.30, 0.30, 0.33))
	add_box(roller, Vector3(0.5, 0.05, 0.35), Vector3(0, 0.03, -0.75), Color(0.45, 0.30, 0.16))
	# #267: a neighbor's peepal overhangs the right parapet, branches and leaves in frame
	# (palms #201 stand in planters, the krishnachura #106 is at the pitch corner; no overhanging canopy)
	peepal = Node3D.new()
	peepal.position = Vector3(11.6, 5.2, 5.4)
	peepal.rotation.y = PI * 0.5
	add_child(peepal)
	for br267 in [[0.0, 0.0, -2.6, 0.45], [0.4, 0.5, -1.9, 0.75], [-0.3, -0.4, -2.2, 0.2]]:
		var branch = add_cyl(peepal, 0.09, 2.6, Vector3(br267[0], br267[1], br267[2] * 0.5), Color(0.35, 0.26, 0.18))
		branch.rotation.x = PI * 0.5 - br267[3] * 0.3
	var leaf_cols267 = [Color(0.16, 0.38, 0.16), Color(0.20, 0.46, 0.20), Color(0.12, 0.32, 0.14)]
	var leaf_spots267 = [[0.0, 0.3, -2.4], [0.8, 0.8, -1.7], [-0.7, 0.6, -1.9], [0.2, 1.1, -2.2], [-0.4, -0.1, -2.6], [1.1, 0.3, -2.3], [-1.1, 0.9, -1.4]]
	for li267 in range(leaf_spots267.size()):
		var sp267 = leaf_spots267[li267]
		var leaf = add_sphere(peepal, 0.55, Vector3(sp267[0], sp267[1], sp267[2]), leaf_cols267[li267 % 3])
		leaf.scale = Vector3(1.35, 0.72, 1.15)
	# #268: a rangoli brightens the roof floor in front of the house door
	# (the mural #256 is on the wall face; the floor has only the boundary markings)
	var rang = Node3D.new()
	rang.position = Vector3(-12.3, 0, -7.4)
	add_child(rang)
	add_cyl(rang, 0.28, 0.02, Vector3(0, 0.02, 0), COL.gold)
	for ri268 in range(8):
		var ra268 = ri268 * PI / 4.0
		add_cyl(rang, 0.22, 0.02, Vector3(sin(ra268) * 0.62, 0.02, cos(ra268) * 0.62), [Color(0.85, 0.40, 0.16), Color(0.10, 0.45, 0.48), Color(0.92, 0.90, 0.84), Color(0.80, 0.20, 0.35)][ri268 % 4])
	for ri268b in range(12):
		var rb268 = ri268b * PI / 6.0
		add_cyl(rang, 0.09, 0.02, Vector3(sin(rb268) * 1.05, 0.02, cos(rb268) * 1.05), Color(0.92, 0.90, 0.84) if ri268b % 2 == 0 else Color(0.85, 0.40, 0.16))
	var cot = Node3D.new()
	cot.position = Vector3(13.5, 0, -ROOF_HALF + 2.8)
	cot.rotation.y = 0.35
	add_child(cot)
	add_box(cot, Vector3(1.9, 0.09, 0.95), Vector3(0, 0.42, 0), Color(0.6, 0.45, 0.28))
	for wi in range(5):
		add_box(cot, Vector3(1.86, 0.02, 0.08), Vector3(0, 0.47, -0.36 + wi * 0.18), Color(0.85, 0.80, 0.65))
	for lx2 in [-0.85, 0.85]:
		for lz2 in [-0.38, 0.38]:
			add_cyl(cot, 0.04, 0.42, Vector3(lx2, 0.21, lz2), Color(0.45, 0.32, 0.18))
	var dish = Node3D.new()
	dish.position = shed_p + Vector3(0.9, 2.77, 0.3)
	dish.rotation.y = -0.7
	add_child(dish)
	add_cyl(dish, 0.03, 0.5, Vector3(0, 0.25, 0), Color(0.55, 0.55, 0.6))
	var dhead = add_sphere(dish, 0.45, Vector3(0, 0.55, 0), Color(0.85, 0.85, 0.88))
	dhead.scale.y = 0.35
	dhead.rotation.x = -0.9
	add_box(dish, Vector3(0.06, 0.06, 0.3), Vector3(0, 0.72, 0.3), Color(0.2, 0.2, 0.22))
	var ant = Node3D.new()
	ant.position = shed_p + Vector3(-0.7, 2.77, -0.5)
	add_child(ant)
	add_cyl(ant, 0.02, 2.2, Vector3(0, 1.1, 0), Color(0.4, 0.42, 0.48))
	for ai in range(3):
		add_box(ant, Vector3(0.8 - ai * 0.15, 0.02, 0.02), Vector3(0, 1.7 + ai * 0.2, 0), Color(0.4, 0.42, 0.48))

	for fx in [-17.0, 17.0]:
		var pole = add_cyl(self, 0.12, 6.0, Vector3(fx, 3.0, -17.0), Color(0.3, 0.3, 0.34))
		var panel = add_box(self, Vector3(1.4, 0.8, 0.12), Vector3(fx, 6.2, -16.8), Color(1.0, 0.97, 0.85), true)
		panel.material_override = glow_mat(Color(1.0, 0.97, 0.85))
		night_nodes.append(panel)
		var ol = OmniLight3D.new()
		ol.position = Vector3(fx * 0.7, 6.0, -8.0)
		ol.light_color = Color(1.0, 0.9, 0.7)
		ol.omni_range = 26.0
		ol.light_energy = 1.6
		add_child(ol)
		night_lights.append(ol)
	moon_node = add_sphere(self, 6.5, Vector3(-18, 32, -85), Color(0.95, 0.96, 1.0), true)
	moon_node.material_override = glow_mat(Color(0.95, 0.96, 1.0))
	for i in range(70):
		var st = add_sphere(self, 0.18, Vector3(rng.randf_range(-70, 70), rng.randf_range(24, 55), -90), Color(1, 1, 0.9), true)
		st.material_override = glow_mat(Color(1, 1, 0.95))
		night_nodes.append(st)

func set_time_of_day(tod: String):
	if not TODS.has(tod):
		return
	tod_name = tod
	var p = TODS[tod]
	sky_mat.sky_top_color = p["top"]
	sky_mat.sky_horizon_color = p["hor"]
	sky_mat.ground_horizon_color = p["gh"]
	sky_mat.ground_bottom_color = p["gb"]
	env_ref.ambient_light_color = p["amb"]
	env_ref.ambient_light_energy = p["amb_e"]
	env_ref.fog_light_color = p["fog"]
	env_ref.fog_density = p["fog_d"]
	sun_light.light_color = p["sun_col"]
	sun_light.light_energy = p["sun_e"]
	sun_light.rotation_degrees = p["sun_rot"]
	# #133: player shadows soften toward evening and go faint at night
	sun_light.shadow_blur = {"day": 1.55, "golden": 2.65, "sunset": 3.15, "dusk": 3.4, "night": 3.2}.get(tod, 2.2)
	sun_light.shadow_opacity = {"day": 0.89, "golden": 0.8, "sunset": 0.82, "dusk": 0.68, "night": 0.42}.get(tod, 0.7)
	if ui != null and ui.has_method("set_vignette"):
		ui.set_vignette(tod)  # #157
	sunball_node.visible = false
	skyfx.apply(tod)
	sunball_mat.albedo_color = p["disc_col"]
	sunball_mat.emission = p["disc_col"]
	moon_node.visible = false
	for n in night_nodes:
		n.visible = p["night"] or tod == "dusk"
	for b in string_bulbs:
		b["n"].visible = tod != "day"
	for bd2 in perch_birds:  # #208: birds perch at dusk, flutter off when it ends
		var bn2 = bd2["n"]
		if tod == "dusk":
			bn2.visible = true
			bn2.position = bd2["home"]
		elif bn2.visible:
			var btw = create_tween()
			btw.tween_property(bn2, "position", bd2["home"] + Vector3(2.5, 3.0, -2.0), 1.1)
			btw.tween_callback(func(): if is_instance_valid(bn2): bn2.visible = false)
	for l in night_lights:
		l.visible = p["night"]
	apply_surfaces(tod)
	_apply_nyc_look()
	set_facade_glow(tod)
	if rooftop_lighting: rooftop_lighting.apply_time(tod, p, string_bulbs)
	if tod != "day":
		# #137: standalone windows flick on one by one
		var wi = 0
		for wn in win_nodes:
			var w2 = wn
			w2.visible = false
			get_tree().create_timer(0.15 + wi * 0.12).timeout.connect(func(): if is_instance_valid(w2) and tod_name == tod: w2.visible = true)
			wi += 1
	else:
		for wn in win_nodes:
			wn.visible = false
	for c in clouds:
		var cm = c.material_override as StandardMaterial3D
		if cm:
			cm.albedo_color = Color(p["cloud"].r, p["cloud"].g, p["cloud"].b, p["cloud_a"])

func set_team_kits(bat: String, field: String):
	rain_on = bat == "monsoon" or field == "monsoon"
	if meta != null: meta.apply_volumes()
	if wet_shine:
		wet_shine.visible = rain_on
	apply_quality(quality)
	quality_cap = quality  # #198
	if meta and meta.has_method("_apply_weather"):
		meta._apply_weather()
	bat_team = bat
	field_team = field
	for k in [batter, nonstriker]:
		if k:
			_apply_kit(k, KITS.get(bat, KITS["sun"]))
	for k in [bowler, keeper] + fielders:
		if k:
			_apply_kit(k, KITS.get(field, KITS["kites"]))
	apply_gear()

func start_bowl_challenge():
	# #169: straight into the bowling challenge from the title screen
	bowl.challenge = true
	bowl.ch_stumps = 0
	bowl.start(0, "first")

func apply_gear():
	# #170: equip unlocked bats and kits over the team defaults
	if not meta:
		return
	var cs = meta.career_scale()  # #166: the kid grows across seasons
	for k0 in [batter, nonstriker]:
		if k0:
			k0.scale = Vector3.ONE * cs
	var bcols = {"bat_gold": Color(1.0, 0.8, 0.25), "bat_neon": Color(0.3, 1.0, 0.9)}
	if bat_mesh:
		var bid = meta.gear_bat
		bat_mesh.material_override = mat(bcols.get(bid, COL.wood), bid == "bat_neon", false)
	for player in [batter,nonstriker]:
		if is_instance_valid(player) and player.has_meta("teen"):
			Chars.Teen.BeachArt.tint_blade(player.get_meta("model"), bcols.get(meta.gear_bat,Color.WHITE))
	var kcols = {"kit_ghost": Color(0.92, 0.94, 0.97), "kit_midnight": Color(0.15, 0.1, 0.35)}
	if kcols.has(meta.gear_kit):
		for k in [batter, nonstriker]:
			if k and k.has_meta("teen"):
				var model: Node3D = k.get_meta("model")
				var pal: PackedColorArray = model.get_meta("pal")
				pal[2] = kcols[meta.gear_kit]
				model.set_meta("pal", pal)
				model.get_meta("mat").set_shader_parameter("pal", pal)
			elif k and k.has_meta("torso"):
				k.get_meta("torso").material_override = mat(kcols[meta.gear_kit])

func _apply_kit(k: Node3D, kit: Dictionary):
	if k.has_meta("torso"):
		var t: MeshInstance3D = k.get_meta("torso")
		t.material_override = mat(kit["shirt"])
	if k.has_meta("chars"):
		Chars.apply_kit(k, kit)
		return
	if k.has_meta("stripes"):
		for sb in k.get_meta("stripes"):
			sb.material_override = mat(kit["stripe"])
	if k.has_meta("badge"):
		k.get_meta("badge").material_override = mat(kit["badge"], true)
	if k.has_meta("pants"):
		for pb in k.get_meta("pants"):
			pb.material_override = mat(kit["pants"])
	if k.has_meta("cap"):
		var c: MeshInstance3D = k.get_meta("cap")
		c.material_override = mat(kit["cap"])

func add_flower(p: Vector3, c: Color):
	var f = add_cyl(self, 0.16, 0.05, p, c)
	f.rotation_degrees = Vector3(rng.randf_range(-25, 25), 0, rng.randf_range(-25, 25))
	add_sphere(self, 0.06, p + Vector3(0, 0.04, 0), Color(0.98, 0.85, 0.25))
	add_cyl(self, 0.02, 0.35, p + Vector3(0, -0.18, 0), Color(0.25, 0.5, 0.25))

func make_surface_tex(kind: String) -> ImageTexture:
	if tex_cache.has(kind):
		return tex_cache[kind]
	var w = 256
	var h = 256
	var img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var n = fract2(sin(x * 12.9898 + y * 78.233) * 43758.5453)
			var c: Color
			if kind == "brick":
				var row = int(y / 16)
				var off = 16 if row % 2 == 1 else 0
				var bx = (x + off) % 32
				var by = y % 16
				var mortar = bx < 2 or by < 2
				var bn = fract2(sin(float(int((x + off) / 32) + row * 13) * 91.7) * 4375.5)
				c = Color(0.84, 0.78, 0.70) if mortar else Color(0.70 + bn * 0.10, 0.40 + bn * 0.05, 0.32 + bn * 0.04)
				c = c * (0.94 + n * 0.1)
			else:
				var g = 0.62 + n * 0.08
				c = Color(g, g * 0.98, g * 0.95)
				if (x % 64 < 2) or (y % 64 < 2):
					c = c * 0.78
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var t = ImageTexture.create_from_image(img)
	tex_cache[kind] = t
	return t

func apply_surfaces(tod: String):
	var brick = tod == "dusk"
	if brick:
		var rm = roof_mat
		rm.albedo_texture = make_surface_tex("brick")
		rm.uv1_scale = Vector3(7, 7, 1)
		rm.albedo_color = Color(0.92, 0.88, 0.85)
	else:
		roof_mat.albedo_texture = roof_tex_orig
		roof_mat.uv1_scale = Vector3(1, 1, 1)
		roof_mat.albedo_color = Color(1, 1, 1) if tod != "night" else Color(0.9, 0.95, 1.1)
	for ln in chalk_nodes:
		ln.visible = brick
	for p in parapet_nodes:
		var pm = StandardMaterial3D.new()
		pm.albedo_texture = make_surface_tex("brick" if brick else "concrete")
		pm.albedo_color = Color(0.9, 0.9, 0.93) if not brick else Color(1, 1, 1)
		pm.uv1_triplanar = true
		pm.uv1_scale = Vector3(0.35, 0.35, 0.35)
		pm.roughness = 0.9
		p.material_override = pm

var chalk_nodes: Array = []
var roof_tex_orig: Texture2D
func chalk_tex() -> Texture2D:
	return roof_tex_orig

func make_strip_tex() -> ImageTexture:
	var w = 64
	var h = 256
	var img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var u = (x + 0.5) / w * 2.0 - 1.0
			var n = fract2(sin(x * 12.9898 + y * 78.233) * 43758.5453)
			var edge = clamp((1.0 - abs(u)) / 0.22, 0.0, 1.0)
			var wear = 0.5 + 0.5 * sin(y * 0.21 + u * 3.0) * sin(y * 0.07)
			var c = Color(0.80 + 0.06 * wear + 0.04 * n, 0.72 + 0.06 * wear + 0.04 * n, 0.60 + 0.05 * wear + 0.04 * n, 0.72 * edge)
			if abs(abs(u) - 0.90) < 0.035:
				c = Color(0.97, 0.95, 0.90, 0.9)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func build_pitch_strip():
	var mi = MeshInstance3D.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(3.4, 17.0)
	mi.mesh = pm
	var m = StandardMaterial3D.new()
	m.albedo_texture = make_strip_tex()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	mi.material_override = m
	mi.position = Vector3(0, 0.008, 0.3)
	add_child(mi)

func build_rooftop_set():
	roof_tex_orig = roof_mat.albedo_texture
	build_pitch_strip()
	var chalkc = Color(0.95, 0.93, 0.88)
	for L in [[Vector3(3.6, 0.02, 0.12), Vector3(0, 0.015, 5.4)], [Vector3(2.4, 0.02, 0.1), Vector3(0, 0.015, 8.0)], [Vector3(0.1, 0.02, 3.2), Vector3(1.3, 0.015, 7.0)], [Vector3(0.1, 0.02, 3.2), Vector3(-1.3, 0.015, 7.0)], [Vector3(3.6, 0.02, 0.12), Vector3(0, 0.015, -7.8)]]:
		chalk_nodes.append(add_box(self, L[0], L[1], chalkc))
	var wall = Color(0.78, 0.74, 0.66)
	var G = Node3D.new()
	nyc_hut = G
	G.position = Vector3(-14.0, 0, -12.5)
	G.scale = Vector3(1.4, 1.4, 1.4)
	add_child(G)
	add_box(G, Vector3(5.0, 5.0, 4.5), Vector3(0, 2.5, 0), wall)
	add_box(G, Vector3(5.4, 0.3, 4.9), Vector3(0, 5.1, 0), Color(0.62, 0.58, 0.52))
	add_box(G, Vector3(1.3, 2.6, 0.12), Vector3(1.2, 1.3, 2.3), Color(0.12, 0.45, 0.45))
	var win = add_box(G, Vector3(1.0, 1.2, 0.12), Vector3(-1.2, 3.0, 2.3), Color(1.0, 0.8, 0.45), true)
	win_nodes.append(win)
	# #210: a figure drifts past the lit hut window at dusk/night
	sil_node = Node3D.new()
	sil_node.position = Vector3(-1.2, 0, 2.38)
	G.add_child(sil_node)
	var silcol = Color(0.10, 0.08, 0.09)
	add_box(sil_node, Vector3(0.30, 0.72, 0.04), Vector3(0, 2.72, 0), silcol)
	add_sphere(sil_node, 0.13, Vector3(0, 3.22, 0), silcol)
	sil_node.visible = false
	sil_base_x = -1.2
	# #208: small birds perch on the laundry lines at dusk
	for bp in [[Vector3(10.5, 2.52, -16), 0.0], [Vector3(13.5, 2.52, -16), 25.0], [Vector3(ROOF_HALF - 1.2, 2.57, -3.0), 90.0]]:
		var bd = Node3D.new()
		bd.position = bp[0]
		bd.rotation_degrees.y = bp[1]
		add_child(bd)
		var bcol = Color(0.12, 0.10, 0.14)
		add_sphere(bd, 0.09, Vector3(0, 0.05, 0), bcol)
		add_sphere(bd, 0.05, Vector3(0, 0.13, 0.07), bcol)
		add_box(bd, Vector3(0.05, 0.02, 0.12), Vector3(0, 0.05, -0.12), bcol)
		bd.visible = false
		perch_birds.append({"n": bd, "home": bp[0]})
	# #213: whirlybird turbine vent on the far parapet cap, spins with the wind (relocated twice: first inside a blank facade, then behind the palm line)
	var wb = Node3D.new()
	wb.position = Vector3(-2.0, 1.07, -19.9)
	add_child(wb)
	add_cyl(wb, 0.09, 0.5, Vector3(0, 0.25, 0), Color(0.55, 0.55, 0.58))
	var wbh = Node3D.new()
	wbh.position = Vector3(0, 0.62, 0)
	wb.add_child(wbh)
	add_sphere(wbh, 0.22, Vector3.ZERO, Color(0.75, 0.76, 0.78))
	for fi2 in range(6):
		var fa = fi2 * PI / 3.0
		var fin = add_box(wbh, Vector3(0.02, 0.30, 0.20), Vector3(sin(fa) * 0.16, 0, cos(fa) * 0.16), Color(0.70, 0.71, 0.73))
		fin.rotation.y = fa + 0.5
	whirly = {"head": wbh}
	# #223: a dog dozing by the charpai lifts its head now and then (substitute: solar panels dropped, no visible spot)
	var dg = Node3D.new()
	dg.position = Vector3(12.2, 0, -16.6)
	dg.rotation.y = -0.6
	add_child(dg)
	var dcol = Color(0.62, 0.45, 0.28)
	var dbody = add_sphere(dg, 0.22, Vector3(0, 0.16, 0), dcol)
	dbody.scale = Vector3(1.4, 0.8, 0.9)
	dog_head = Node3D.new()
	dog_head.position = Vector3(0.28, 0.24, 0)
	dg.add_child(dog_head)
	add_sphere(dog_head, 0.13, Vector3(0.05, 0.02, 0), Color(0.66, 0.48, 0.30))
	add_box(dog_head, Vector3(0.04, 0.09, 0.03), Vector3(0.02, 0.12, 0.06), dcol)
	add_box(dog_head, Vector3(0.04, 0.09, 0.03), Vector3(0.02, 0.12, -0.06), dcol)
	add_box(dog_head, Vector3(0.10, 0.06, 0.06), Vector3(0.16, -0.02, 0), Color(0.55, 0.38, 0.22))
	dog_tail = add_box(dg, Vector3(0.20, 0.04, 0.04), Vector3(-0.30, 0.12, 0), dcol)
	# #222: mynas pottering on the outfield scatter when the bowler runs in
	for mspot in [Vector3(4.5, 0.0, -2.0), Vector3(-2.5, 0.0, 5.5), Vector3(7.5, 0.0, 3.5)]:
		var mn = Node3D.new()
		mn.position = mspot
		mn.rotation.y = randf() * TAU
		add_child(mn)
		add_sphere(mn, 0.10, Vector3(0, 0.09, 0), Color(0.30, 0.22, 0.16))
		add_sphere(mn, 0.055, Vector3(0, 0.17, 0.06), Color(0.26, 0.19, 0.14))
		add_box(mn, Vector3(0.03, 0.02, 0.07), Vector3(0, 0.16, 0.13), Color(0.95, 0.75, 0.20))
		var mtail = add_box(mn, Vector3(0.05, 0.02, 0.14), Vector3(0, 0.09, -0.13), Color(0.24, 0.17, 0.12))
		mtail.rotation.x = -0.35
		mynas.append({"n": mn, "home": mspot, "away": Vector3(mspot.x * 0.5, 2.3, -19.6), "ph": randf() * 9.0, "flying": false, "tw": null})
	# #225: a hot air balloon drifts across the far skyline at golden hour and sunset
	balloon_node = Node3D.new()
	add_child(balloon_node)
	var env2 = add_sphere(balloon_node, 2.3, Vector3.ZERO, Color(0.85, 0.30, 0.25))
	env2.scale = Vector3(1, 1.15, 1)
	var eq2 = add_sphere(balloon_node, 2.34, Vector3(0, -0.2, 0), Color(0.95, 0.85, 0.60))
	eq2.scale = Vector3(1, 0.22, 1)
	add_box(balloon_node, Vector3(0.9, 0.7, 0.9), Vector3(0, -4.4, 0), Color(0.45, 0.30, 0.18))
	balloon_node.visible = false
	# #226: substitutes on a far-parapet bench leap up when a six is hit
	var dg0 = Vector3(-8.5, 0, -16.8)
	add_box(self, Vector3(2.2, 0.10, 0.45), dg0 + Vector3(0, 0.42, 0), COL.wood)
	add_box(self, Vector3(0.14, 0.42, 0.45), dg0 + Vector3(-0.9, 0.21, 0), COL.wood)
	add_box(self, Vector3(0.14, 0.42, 0.45), dg0 + Vector3(0.9, 0.21, 0), COL.wood)
	for sx2 in [-0.55, 0.55]:
		var sub = Node3D.new()
		sub.position = dg0 + Vector3(sx2, 0.47, 0.0)
		add_child(sub)
		add_box(sub, Vector3(0.30, 0.42, 0.20), Vector3(0, 0.21, 0), COL.teal)
		add_sphere(sub, 0.12, Vector3(0, 0.55, 0), Color(0.85, 0.65, 0.50))
		add_box(sub, Vector3(0.34, 0.12, 0.24), Vector3(0, 0.62, 0), Color(0.15, 0.20, 0.35))
		add_box(sub, Vector3(0.09, 0.34, 0.09), Vector3(-0.20, 0.24, 0), Color(0.85, 0.65, 0.50))
		add_box(sub, Vector3(0.09, 0.34, 0.09), Vector3(0.20, 0.24, 0), Color(0.85, 0.65, 0.50))
		add_box(sub, Vector3(0.11, 0.11, 0.30), Vector3(-0.09, 0.02, 0.16), Color(0.15, 0.20, 0.35))
		add_box(sub, Vector3(0.11, 0.11, 0.30), Vector3(0.09, 0.02, 0.16), Color(0.15, 0.20, 0.35))
		dugout_subs.append({"n": sub, "home": sub.position, "tw": null})
	# #229: an elevated metro line crosses the far skyline; the train runs at dusk and night
	var track_y = 33.0
	nyc_legacy_track = Node3D.new()
	add_child(nyc_legacy_track)
	add_box(nyc_legacy_track, Vector3(230.0, 0.5, 2.6), Vector3(0, track_y - 0.4, -85.0), Color(0.30, 0.31, 0.34))
	for px2 in range(-5, 6):
		add_box(nyc_legacy_track, Vector3(1.1, track_y - 0.6, 1.7), Vector3(px2 * 21.0, (track_y - 0.6) * 0.5, -85.0), Color(0.36, 0.36, 0.38))
	train_node = Node3D.new()
	nyc_legacy_track.add_child(train_node)
	for ci4 in range(3):
		var carx = ci4 * 6.7 - 6.7
		add_box(train_node, Vector3(6.3, 2.4, 2.2), Vector3(carx, 1.5, 0), Color(0.52, 0.58, 0.64))
		add_box(train_node, Vector3(5.7, 0.85, 2.3), Vector3(carx, 1.95, 0), Color(1.0, 0.85, 0.55), true)
	train_node.position = Vector3(-115.0, track_y, -85.0)
	# #230: a tidy kitchen garden behind the cheering kids on the neighbour roof
	nyc_legacy_garden = Node3D.new()
	add_child(nyc_legacy_garden)
	for gx in [-21.3, -19.5, -17.7]:
		add_box(nyc_legacy_garden, Vector3(1.5, 0.4, 0.5), Vector3(gx, 7.34, -12.4), Color(0.45, 0.30, 0.18))
		for gi in range(3):
			add_sphere(nyc_legacy_garden, 0.22, Vector3(gx - 0.5 + gi * 0.5, 7.66, -12.4), Color(0.25, 0.55, 0.25))
	add_cyl(nyc_legacy_garden, 0.09, 0.35, Vector3(-16.6, 7.32, -12.2), Color(0.60, 0.60, 0.65))
	# #232: a kid on the crowd roof flies a kite - it bobs and tugs on its string
	kid_kite = Node3D.new()
	add_child(kid_kite)
	kid_kite.position = Vector3(-16.5, 11.5, -10.5)
	var kf = add_box(kid_kite, Vector3(0.55, 0.75, 0.02), Vector3(0, 0, 0), Color(0.95, 0.45, 0.20))
	kf.rotation.z = PI / 4.0
	var kc = add_box(kid_kite, Vector3(0.06, 0.72, 0.03), Vector3(0, 0, 0.01), Color(0.98, 0.92, 0.85))
	kc.rotation.z = PI / 4.0
	for bi in range(4):
		var bcol = Color(0.30, 0.60, 0.85) if bi % 2 == 0 else Color(0.98, 0.92, 0.85)
		add_box(kid_kite, Vector3(0.10, 0.06, 0.02), Vector3(0.03 * (bi % 2 * 2 - 1), -0.55 - bi * 0.16, 0), bcol)
	var ks2 = add_cyl(kid_kite, 0.015, 4.4, Vector3(0.5, -2.6, 0.4), Color(0.92, 0.92, 0.88))
	ks2.rotation.z = -0.19
	ks2.rotation.x = 0.18
	# #231: a tyre swing hangs off the krishnachura branch and sways
	swing_node = Node3D.new()
	add_child(swing_node)
	swing_node.position = Vector3(-21.7, 3.4, 7.2)
	add_cyl(swing_node, 0.03, 2.3, Vector3(0, -1.15, 0), Color(0.55, 0.45, 0.30))
	var tyre = MeshInstance3D.new()
	var tmesh = TorusMesh.new()
	tmesh.inner_radius = 0.18
	tmesh.outer_radius = 0.34
	tyre.mesh = tmesh
	tyre.material_override = mat(Color(0.15, 0.15, 0.16))
	tyre.position = Vector3(0, -2.45, 0)
	swing_node.add_child(tyre)
	# #214: monsoon gutter drips - thin streaks falling off the tank rim and far parapet
	var drip_spots = [
		[Vector3(-24.6, 3.6, -16.0), 3.6], [Vector3(-27.4, 3.6, -15.2), 3.6],
		[Vector3(-6.0, PARAPET_H + 0.1, -ROOF_HALF + 0.6), PARAPET_H + 0.1], [Vector3(8.0, PARAPET_H + 0.1, -ROOF_HALF + 0.6), PARAPET_H + 0.1],
	]
	for ds in drip_spots:
		var dr = add_box(self, Vector3(0.03, 0.35, 0.03), ds[0], Color(0.75, 0.85, 0.95))
		dr.material_override = mat(Color(0.75, 0.85, 0.95), false, true, 0.5)
		dr.visible = false
		drip_nodes.append({"n": dr, "top": ds[0].y, "fall": ds[1], "sp": randf_range(1.4, 2.2), "ph": randf()})
		drip_meshes.append(dr)
	add_cyl(G, 1.3, 1.9, Vector3(-0.4, 6.2, 0), Color(0.20, 0.52, 0.45))
	add_cyl(G, 0.18, 0.2, Vector3(-0.4, 7.25, 0), Color(0.16, 0.4, 0.36))
	for lx in [-0.8, 0.8]:
		add_box(G, Vector3(0.12, 0.9, 0.12), Vector3(-0.4 + lx, 5.4, 0), Color(0.3, 0.3, 0.3))
	var CL = Node3D.new()
	CL.position = Vector3(-4.0, 0, -15.5)
	CL.scale = Vector3(1.5, 1.5, 1.5)
	add_child(CL)
	add_cyl(CL, 0.05, 3.2, Vector3(0, 1.6, 0), Color(0.35, 0.35, 0.38))
	add_cyl(CL, 0.05, 3.2, Vector3(5.0, 1.6, 0), Color(0.35, 0.35, 0.38))
	add_box(CL, Vector3(5.0, 0.03, 0.03), Vector3(2.5, 3.1, 0), Color(0.3, 0.3, 0.3))
	var lc = [Color(0.2, 0.5, 0.8), Color(0.95, 0.5, 0.2), Color(0.95, 0.95, 0.92), Color(0.25, 0.3, 0.6), Color(0.9, 0.35, 0.45)]
	for i in range(5):
		add_box(CL, Vector3(0.55, 0.85, 0.04), Vector3(0.6 + i * 0.95, 2.6, 0), lc[i])
	var AN = Node3D.new()
	AN.position = Vector3(16.0, 0, -15.0)
	AN.scale = Vector3(1.5, 1.5, 1.5)
	add_child(AN)
	for sx in [-0.5, 0.5]:
		add_box(AN, Vector3(0.1, 8.0, 0.1), Vector3(sx * 0.8, 4.0, 0), Color(0.28, 0.28, 0.3))
	for i in range(6):
		add_box(AN, Vector3(1.0 + (6 - i) * 0.05, 0.08, 0.08), Vector3(0, 1.0 + i * 1.3, 0), Color(0.28, 0.28, 0.3))
	add_box(AN, Vector3(0.1, 2.0, 0.1), Vector3(0, 9.0, 0), Color(0.28, 0.28, 0.3))
	win_nodes.append(add_sphere(AN, 0.15, Vector3(0, 10.1, 0), Color(1.0, 0.2, 0.2), true))


# portrait phones: the game is landscape-only, so ask to rotate instead of showing a cropped UI
var rot_layer = null
func _build_rotate_overlay():
	rot_layer = CanvasLayer.new()
	rot_layer.layer = 100
	add_child(rot_layer)
	var bg = ColorRect.new()
	bg.color = Color(0.07, 0.10, 0.22, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	rot_layer.add_child(bg)
	var l = Label.new()
	l.text = "ROTATE YOUR PHONE\nROOFTOP XI plays sideways"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 40)
	l.add_theme_color_override("font_color", Color(1.0, 0.93, 0.78))
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_child(l)
	rot_layer.visible = false
	get_viewport().size_changed.connect(_check_rotate)
	_check_rotate()

func _check_rotate():
	if rot_layer == null:
		return
	var sz = get_viewport().get_visible_rect().size
	rot_layer.visible = sz.y > sz.x * 1.05
	_apply_safe_area()

# notch / home-bar insets (web installed app uses viewport-fit=cover)
func _apply_safe_area():
	if not OS.has_feature("web") or ui_root == null:
		return
	var r = JavaScriptBridge.eval("window.rxiInsets ? window.rxiInsets() : '0,0,0,0'")
	if typeof(r) != TYPE_STRING:
		return
	var v = String(r).split(",")
	if v.size() < 4:
		return
	var win = DisplayServer.window_get_size()
	var vp = get_viewport().get_visible_rect().size
	var ppu = max(0.001, float(win.x) / max(1.0, vp.x))
	var any = false
	for x in v:
		if float(x) > 0.5:
			any = true
	if not any:
		return
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.offset_left = float(v[0]) / ppu
	ui_root.offset_right = -float(v[1]) / ppu
	ui_root.offset_top = float(v[2]) / ppu
	ui_root.offset_bottom = -float(v[3]) / ppu
