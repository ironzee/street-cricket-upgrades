extends Node
# META SECTION (gameplay-flow branch): settings (sound/music/level), saved stats and best score,
# achievements and streaks with toast banners, ambient crowd loop, bat sound variety.
# Saves to user:// (on the web export that is the browser's own persistent storage).

var m
const U = preload("res://scripts/ui_util.gd")
const PATH = "user://rooftopxi.cfg"
var cfg := ConfigFile.new()
var sfx_vol = 1.0
var music_vol = 0.5
var music_enabled := false
var stats = {"matches": 0, "wins": 0, "streak": 0, "best_streak": 0, "best_score": 0, "total_runs": 0, "balls": 0, "sixes": 0, "fours": 0, "super_wins": 0}
var hints_seen := false  # #173: one-time first-match how-to overlay
var unlocked: Array = []

var layer: CanvasLayer
var root: Control
var gear: Button
var panel: Control
var lbl_sfx: Label
var lbl_music: Label
var lbl_stats: Label
var toast: Label
var toast_q: Array = []
var toast_busy = false
var ambient: AudioStreamPlayer
var boundary_run = 0
var six_run = 0
var last_perfect = 0
var first_six_seen = false

const ACH = {
	"first_six": "FIRST SIX",
	"two_sixes": "BACK-TO-BACK SIXES",
	"boundary_trio": "BOUNDARY STREAK x3",
	"perfect_five": "PERFECT x5 IN A MATCH",
	"thirty": "30+ RUNS IN A MATCH",
	"win_streak_3": "3 WINS IN A ROW",
	"chase_win": "SUCCESSFUL CHASE",
	"super_win": "SUPER OVER HERO",
	"career_100": "100 CAREER RUNS",
	"practice_done": "PRACTICE COMPLETE",
}

func setup(main_node):
	m = main_node
	U.load_fonts()
	load_all()
	layer = CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	_build_gear()
	_build_panel()
	_build_toast()
	ambient = AudioStreamPlayer.new()
	var st = m.SFX["ambient"].duplicate()
	if st is AudioStreamOggVorbis:
		st.loop = true
	elif st is AudioStreamWAV:
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = st.data.size() / 2
	ambient.stream = st
	add_child(ambient)
	apply_volumes()

func _process(_d):
	if gear:
		gear.visible = false  # the UI skin has its own gear buttons that call toggle_panel()
		var menu_ok = m.state == m.TITLE or m.state == m.FLOWMENU or m.state == m.PAUSED or m.state == m.RESULT
		if not menu_ok and panel.visible:
			panel.visible = false

# ---------- persistence ----------
func load_all():
	if cfg.load(PATH) == OK:
		sfx_vol = cfg.get_value("settings", "sfx", 1.0)
		music_vol = cfg.get_value("settings", "music", 0.5)
		music_enabled = bool(cfg.get_value("settings", "music_enabled", false))
		for k in stats.keys():
			stats[k] = cfg.get_value("stats", k, stats[k])
		hints_seen = cfg.get_value("settings", "hints", false)
		unlocked = cfg.get_value("ach", "unlocked", [])
		tourn = cfg.get_value("tournament", "state", tourn)
		gear_unlocked = cfg.get_value("gear", "unlocked", [])
		gear_bat = cfg.get_value("gear", "bat", "")
		gear_kit = cfg.get_value("gear", "kit", "")
		print("[meta] loaded stats %s unlocked=%d" % [str(stats), unlocked.size()])
		m.ex.set_difficulty(cfg.get_value("settings", "level", "NORMAL")) if m.ex else null
		var saved_tod: String = cfg.get_value("settings", "tod", "day")
		tod_mode = saved_tod if saved_tod in TOD_CHOICES else "day"
		team_kind = cfg.get_value("settings", "team", "sun")
		weather_mode = cfg.get_value("settings", "weather", "auto")
		rules_preset = clampi(int(cfg.get_value("settings","rules_preset",0)),0,2)
		trial_ball = bool(cfg.get_value("settings", "trial_ball", false))
		retire_limit = int(cfg.get_value("settings", "retire_limit", 0))
		bounce_rule = clampi(int(cfg.get_value("settings", "bounce_rule", 0)),0,2)
		high_contrast = cfg.get_value("settings", "contrast", false)
		big_text = cfg.get_value("settings", "big_text", false)
		low_motion = cfg.get_value("settings", "low_motion", false)
		battery_saver = cfg.get_value("settings", "battery", false)
		call_deferred("_apply_modes")
		call_deferred("_apply_display_opts")

func save_all():
	var story_settings: Dictionary = m.story.snapshot if m.story and m.story.is_active() else {}
	cfg.set_value("settings", "sfx", sfx_vol)
	cfg.set_value("settings", "music", music_vol)
	cfg.set_value("settings", "music_enabled", music_enabled)
	cfg.set_value("settings", "level", m.ex.DIFFS[m.ex.diff_i] if m.ex else "NORMAL")
	cfg.set_value("settings", "tod", tod_mode)
	cfg.set_value("settings", "team", team_kind)
	cfg.set_value("settings", "weather", weather_mode)
	cfg.set_value("settings", "trial_ball", story_settings.get("trial_ball", trial_ball))
	cfg.set_value("settings", "rules_preset", story_settings.get("rules_preset", rules_preset))
	cfg.set_value("settings", "retire_limit", story_settings.get("retire_limit", retire_limit))
	cfg.set_value("settings", "bounce_rule", story_settings.get("bounce_rule", bounce_rule))
	cfg.set_value("settings", "hints", hints_seen)
	cfg.set_value("settings", "contrast", high_contrast)
	cfg.set_value("settings", "big_text", big_text)
	cfg.set_value("settings", "low_motion", low_motion)
	cfg.set_value("settings", "battery", battery_saver)
	for k in stats.keys():
		cfg.set_value("stats", k, stats[k])
	cfg.set_value("ach", "unlocked", unlocked)
	cfg.set_value("tournament", "state", tourn)
	cfg.set_value("gear", "unlocked", gear_unlocked)
	cfg.set_value("gear", "bat", gear_bat)
	cfg.set_value("gear", "kit", gear_kit)
	cfg.save(PATH)

# ---------- audio ----------
func sfx_db() -> float:
	return linear_to_db(max(sfx_vol, 0.0001))

func apply_volumes():
	if ambient == null:
		return
	ambient.volume_db = (-21.0 if m.rain_on else (-18.0 if m.flow.mode == "practice" else -14.0)) + linear_to_db(max(music_vol, 0.0001))
	if not music_enabled or music_vol <= 0.001:
		ambient.stop()

func start_ambient():
	if ambient and music_enabled and music_vol > 0.001 and not ambient.playing:
		ambient.play()

func toggle_ambient_music():
	music_enabled = not music_enabled
	apply_volumes()
	start_ambient()
	save_all()

# Returning players can opt in once. Start on their first input after reload
# rather than trying to autoplay audio during the browser's launch screen.
func _input(event: InputEvent):
	if event.is_pressed() and (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey):
		start_ambient()

# Keep the listening grade separate from shot physics. A well-timed block or
# glance should not make as much noise as a well-timed drive.
func play_contact(kind: String, quality: float, shot_name := "", player_batting := true):
	if kind not in ["hit", "edge", "pad"]:
		return
	# Preserve the one gameplay RNG draw already made for each player contact.
	# The AI contact path remains deterministic and does not draw from this RNG.
	if kind == "pad":
		m.sfx("pad_thump", -5.0, m.rng.randf_range(0.94, 1.02) if player_batting else 1.0)
		return
	var pitch: float = m.rng.randf_range(0.985, 1.015) if player_batting else 1.0
	if kind == "edge":
		m.sfx("edge_tick", -1.0, pitch)
		return
	var grade := clampf(quality, 0.0, 1.0)
	if shot_name in ["FORWARD DEFENCE", "BACK-FOOT DEFENCE"]:
		grade = minf(grade, 0.45)
	elif shot_name in ["LEG GLANCE", "PADDLE SWEEP"]:
		grade = minf(grade, 0.82)
	if grade >= 0.90:
		m.sfx("bat_crack", remap(grade, 0.90, 1.0, -1.2, 0.0), pitch)
	elif grade > 0.50:
		m.sfx("bat_thwack", remap(grade, 0.50, 0.90, -2.5, -0.8), pitch)
	else:
		m.sfx("bat_thud", remap(grade, 0.0, 0.50, -4.0, -1.3), pitch)

const TOD_CHOICES := ["day", "sunset", "dusk", "night"]
var tod_mode := "day"
var team_kind := "sun"
var trial_ball := false
var retire_limit := 0
var retire_btn: Button
var rules_preset := 0
const RULE_NAMES := ["STREET", "TAPE-BALL LEAGUE", "LAWS-ISH"]
const RULE_DESCRIPTIONS := ["Wall rebounds and no LBW. Standard catches by default.", "Trial ball, first-tip catch, retire at 25 and a last batter.", "Catches on the full, no wall bonus, and LBW on clear straight pad hits."]

func pick_rules(index: int, persist := true):
	rules_preset = clampi(index,0,RULE_NAMES.size()-1)
	trial_ball = rules_preset == 1
	bounce_rule = 1 if rules_preset == 1 else 0
	retire_limit = 25 if rules_preset == 1 else 0
	_sync_opt_btns()
	if persist: save_all()

func last_man_allowed() -> bool:
	return rules_preset == 1 and not m.flow.super_over and m.flow.mode != "practice" and m.flow.wkts == 5

var bounce_rule := 0 # Standard catch, one tip with one hand, one bounce with either hand
var weather_mode := "auto"  # auto (team-based), clear, rain
var tod_btn: Button = null
var wx_btn: Button = null
var bat_btn: Button = null
var kit_btn: Button = null
# #170: unlockable bats and kits earned through career stats
var GEAR = [
	{"id": "bat_gold", "name": "GOLD BAT", "kind": "bat", "rule": "sixes", "need": 25},
	{"id": "bat_neon", "name": "NEON BAT", "kind": "bat", "rule": "sixes", "need": 75},
	{"id": "kit_ghost", "name": "GHOST WHITES", "kind": "kit", "rule": "wins", "need": 10},
	{"id": "kit_midnight", "name": "MIDNIGHT SILKS", "kind": "kit", "rule": "matches", "need": 25},
]
var gear_unlocked: Array = []
# #165: tournament bracket - semi then final against the other semi's winner
const KIT_IDS = {"sun": "sun", "six": "six", "mon": "monsoon", "kite": "kites"}
var tournament_playing := false
var tourn = {"on": false, "round": 0, "opp": "", "other": "", "other2": ""}

func kit_id(k: String) -> String:
	return KIT_IDS.get(k, "sun")

func start_tournament(announce := true):
	var others = ["sun", "six", "mon", "kite"]
	others.erase(team_kind)
	others.shuffle()
	tourn = {"on": true, "round": 0, "opp": others[0], "other": others[1], "other2": others[2],
		"team": team_kind, "semi_opp": others[0], "other_winner": "", "result": ""}
	save_all()
	if announce: show_toast("TOURNAMENT SEMI: vs " + KIT_IDS[tourn.opp].to_upper())

func tournament_match_end(win: bool):
	if not tourn.on:
		return
	if not win:
		tourn.on = false
		tourn.result = "eliminated"
		show_toast("KNOCKED OUT - back to friendlies")
	elif tourn.round == 0:
		tourn.round = 1
		tourn.semi_opp = tourn.opp
		tourn.opp = [tourn.other, tourn.other2][randi() % 2]
		tourn.other_winner = tourn.opp
		show_toast("FINAL: vs " + KIT_IDS[tourn.opp].to_upper())
	else:
		tourn.on = false
		tourn.result = "champion"
		show_toast("TOURNAMENT CHAMPIONS!")
	save_all()

func tournament_preview() -> Dictionary:
	# Old active saves resume without guessing the missing defeated semifinalist.
	var cup: Dictionary = tourn if tourn is Dictionary else {}
	var home: String = cup.get("team", team_kind)
	var phase: int = cup.get("round", 0)
	var opp: String = cup.get("opp", "")
	var state: String = cup.get("result", "")
	return {"running": cup.get("on", false), "team": home, "semi": cup.get("semi_opp", opp if phase == 0 else ""),
		"other": cup.get("other", ""), "other2": cup.get("other2", ""), "final": cup.get("other_winner", opp if phase == 1 else ""),
		"result": state, "round": phase}
var gear_bat := ""
var gear_kit := ""

# #166: career mode - the kid grows across seasons as career runs pile up
const CAREER_LEVELS = [[0, "ROOKIE"], [100, "STREET REGULAR"], [500, "GULLY STAR"], [2000, "ROOFTOP LEGEND"]]

func career_season() -> int:
	return stats.matches / 10 + 1

func career_level() -> String:
	var lv = CAREER_LEVELS[0][1]
	for L in CAREER_LEVELS:
		if stats.total_runs >= L[0]:
			lv = L[1]
	return lv

func career_scale() -> float:
	# the kid literally grows: 1.00 as a rookie up to 1.12 as a legend
	return 1.0 + 0.12 * clamp(stats.total_runs / 2000.0, 0.0, 1.0)

func gear_name(id: String, fallback: String) -> String:
	for g in GEAR:
		if g.id == id:
			return g.name
	return fallback

func check_gear():
	for g in GEAR:
		if not gear_unlocked.has(g.id) and stats.get(g.rule, 0) >= g.need:
			gear_unlocked.append(g.id)
			show_toast("UNLOCKED: " + g.name + " - settings to equip")

func cycle_gear(kind: String):
	var owned = [""]
	for g in GEAR:
		if g.kind == kind and gear_unlocked.has(g.id):
			owned.append(g.id)
	if kind == "bat":
		gear_bat = owned[(owned.find(gear_bat) + 1) % owned.size()]
	else:
		gear_kit = owned[(owned.find(gear_kit) + 1) % owned.size()]
	m.apply_gear()
	save_all()
	refresh_panel()

# ---------- settings UI ----------
func _style(b: Button, col: Color):
	var sb = U.sbox(col, Color(0.97, 0.84, 0.55), 18, 3)
	var sbh = U.sbox(col.lightened(0.12), Color(0.97, 0.84, 0.55), 18, 3)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_color_override("font_color", Color(0.99, 0.94, 0.82))
	b.add_theme_font_override("font", U.F_HEAD)

func _lab(text: String, size: int, col: Color, parent: Node, head := false) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_override("font", U.F_HEAD if head else U.F_BODY)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _btn(parent, text, size, pos, sz, cb, col = Color(0.10, 0.42, 0.42)) -> Button:
	var b = Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.position = pos
	b.size = sz
	_style(b, col)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _build_gear():
	gear = _btn(root, "SETTINGS", 14, Vector2(10, 438), Vector2(112, 34), toggle_panel, Color(0.38, 0.22, 0.45))
	gear.visible = false

func _build_panel():
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.visible = false
	root.add_child(panel)
	var dim = ColorRect.new()
	dim.color = Color(0.1, 0.05, 0.15, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(dim)
	var box = Panel.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.93, 0.82)
	sb.set_corner_radius_all(20)
	sb.border_color = Color(0.10, 0.42, 0.42)
	sb.set_border_width_all(5)
	box.add_theme_stylebox_override("panel", sb)
	box.position = Vector2(207, 21)
	box.size = Vector2(440, 438)
	panel.add_child(box)
	var t = _lab("SETTINGS", 30, Color(0.06, 0.27, 0.29), box, true)
	t.position = Vector2(0, 8)
	t.size = Vector2(440, 40)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row = 58.0
	var items = [["SOUND", "sfx"], ["MUSIC", "music"]]
	for it in items:
		var nm = _lab(it[0], 20, Color(0.09, 0.16, 0.20), box)
		nm.position = Vector2(26, row + 6)
		_btn(box, "-", 22, Vector2(190, row), Vector2(44, 40), func(): _vol(it[1], -0.1), Color(0.82, 0.20, 0.12))
		var lb = _lab("", 22, Color(0.06, 0.27, 0.29), box)
		lb.position = Vector2(240, row + 6)
		lb.size = Vector2(80, 30)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_btn(box, "+", 22, Vector2(326, row), Vector2(44, 40), func(): _vol(it[1], 0.1))
		if it[1] == "sfx": lbl_sfx = lb
		else: lbl_music = lb
		row += 40
	var lv = _btn(box, "", 18, Vector2(130, row), Vector2(180, 36), func(): _cycle_level(), Color(0.31, 0.16, 0.42))
	lv.name = "lvbtn"
	row += 40
	tod_btn = _btn(box, "", 16, Vector2(40, row), Vector2(170, 36), func(): _cycle_tod(), Color(0.16, 0.28, 0.52))
	wx_btn = _btn(box, "", 16, Vector2(230, row), Vector2(170, 36), func(): _cycle_wx(), Color(0.20, 0.42, 0.50))
	bat_btn = _btn(box, "", 15, Vector2(40, row + 106), Vector2(170, 30), func(): cycle_gear("bat"), Color(0.55, 0.38, 0.10))
	kit_btn = _btn(box, "", 15, Vector2(230, row + 106), Vector2(170, 30), func(): cycle_gear("kit"), Color(0.30, 0.30, 0.34))
	# #193/#194/#195/#197: display options row
	contrast_btn = _btn(box, "", 13, Vector2(40, row + 140), Vector2(170, 28), func(): _toggle_opt("high_contrast"), Color(0.16, 0.16, 0.30))
	bigtext_btn = _btn(box, "", 13, Vector2(230, row + 140), Vector2(170, 28), func(): _toggle_opt("big_text"), Color(0.30, 0.20, 0.44))
	motion_btn = _btn(box, "", 13, Vector2(40, row + 174), Vector2(170, 28), func(): _toggle_opt("low_motion"), Color(0.20, 0.36, 0.30))
	battery_btn = _btn(box, "", 13, Vector2(230, row + 174), Vector2(170, 28), func(): _toggle_opt("battery_saver"), Color(0.36, 0.30, 0.14))
	_sync_opt_btns()
	# #183: career stats as a framed card with an accent bar
	var card = Panel.new()
	var csb = StyleBoxFlat.new()
	csb.bg_color = Color(0.93, 0.87, 0.70)
	csb.set_corner_radius_all(10)
	card.add_theme_stylebox_override("panel", csb)
	card.position = Vector2(16, row + 44)
	card.size = Vector2(408, 56)
	box.add_child(card)
	var bar = ColorRect.new()
	bar.color = Color(0.10, 0.42, 0.42)
	bar.position = Vector2(0, 0)
	bar.size = Vector2(5, 56)
	card.add_child(bar)
	lbl_stats = _lab("", 12, Color(0.06, 0.27, 0.29), card)
	lbl_stats.position = Vector2(14, 3)
	lbl_stats.size = Vector2(388, 50)
	lbl_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trial_btn = _btn(box,"",13,Vector2(24,378),Vector2(160,26),func():
		trial_ball = not trial_ball
		_sync_opt_btns()
		save_all(),Color(0.23,0.25,0.43))
	bounce_btn = _btn(box,"",13,Vector2(197,378),Vector2(219,26),func():
		bounce_rule = (bounce_rule + 1) % 3
		_sync_opt_btns()
		save_all(),Color(0.16,0.34,0.34))
	retire_btn = _btn(box,"",13,Vector2(24,408),Vector2(190,24),func():
		var levels := [0,25,50]
		retire_limit = levels[(levels.find(retire_limit)+1)%3]
		_sync_opt_btns()
		save_all(),Color(.28,.32,.22))
	_btn(box, "CLOSE", 12, Vector2(268, 408), Vector2(140, 24), toggle_panel, Color(0.95, 0.48, 0.09))
	_sync_opt_btns()

var high_contrast := false
var big_text := false
var low_motion := false
var battery_saver := false
var battery_prev_q := 1
var contrast_btn: Button
var bigtext_btn: Button
var motion_btn: Button
var battery_btn: Button
var trial_btn: Button
var bounce_btn: Button

func _toggle_opt(which: String):
	set(which, not get(which))
	if which == "battery_saver" and battery_saver:
		battery_prev_q = m.quality
	save_all()
	_sync_opt_btns()
	m.apply_display_opts()

func _sync_opt_btns():
	if contrast_btn == null:
		return
	contrast_btn.text = "CONTRAST: " + ("ON" if high_contrast else "OFF")
	bigtext_btn.text = "BIG TEXT: " + ("ON" if big_text else "OFF")
	motion_btn.text = "LOW MOTION: " + ("ON" if low_motion else "OFF")
	battery_btn.text = "BATTERY: " + ("ON" if battery_saver else "OFF")
	if trial_btn:
		trial_btn.text = "TRIAL BALL: " + ("ON" if trial_ball else "OFF")
	if retire_btn: retire_btn.text = "RETIRE: " + (str(retire_limit) if retire_limit > 0 else "OFF")
	if bounce_btn:
		bounce_btn.text = ["CATCH: ON THE FULL", "CATCH: 1 TIP, 1 HAND", "CATCH: 1 BOUNCE"][bounce_rule]

func _apply_display_opts():
	_sync_opt_btns()
	if m != null:
		m.apply_display_opts()

func toggle_panel():
	m.sfx("tap", -12.0)
	panel.visible = not panel.visible
	if panel.visible:
		refresh_panel()
	else:
		save_all()

func _vol(which: String, d: float):
	if which == "sfx":
		sfx_vol = clamp(snappedf(sfx_vol + d, 0.1), 0.0, 1.0)
	else:
		music_vol = clamp(snappedf(music_vol + d, 0.1), 0.0, 1.0)
		if music_vol > 0.001:
			start_ambient()
	apply_volumes()
	m.sfx("tap", -8.0)
	refresh_panel()

func _cycle_level():
	m.ex.cycle_difficulty()
	refresh_panel()

func _cycle_tod():
	tod_mode = TOD_CHOICES[(TOD_CHOICES.find(tod_mode) + 1) % TOD_CHOICES.size()]
	save_all()
	m.sfx("tap", -12.0)
	_apply_tod()
	refresh_panel()

func _cycle_wx():
	var order = ["auto", "clear", "rain"]
	weather_mode = order[(order.find(weather_mode) + 1) % order.size()]
	m.sfx("tap", -12.0)
	_apply_weather()
	refresh_panel()

func _apply_tod():
	m.set_time_of_day(tod_mode)

func _apply_weather():
	if weather_mode == "auto":
		m.rain_on = m.bat_team == "monsoon" or m.field_team == "monsoon"
	else:
		m.rain_on = weather_mode == "rain"
	if m.wet_shine:
		m.wet_shine.visible = m.rain_on
	m.apply_quality(m.quality)

func save_field(home: Array):
	var arr: Array = []
	for h in home:
		arr.append([h.x, h.z])
	cfg.set_value("settings", "field_spots", arr)
	cfg.save(PATH)

func load_field() -> Array:
	var out: Array = []
	var arr: Array = cfg.get_value("settings", "field_spots", [])
	for p in arr:
		if p is Array and p.size() == 2:
			out.append(Vector2(float(p[0]), float(p[1])))
	return out

func clear_field():
	cfg.set_value("settings", "field_spots", [])
	cfg.save(PATH)

func _apply_modes():
	# Honor an explicit local/web preview (and don't override a loading story).
	if m.tod_name == "day" and (m.story == null or not m.story.is_active()):
		_apply_tod()
	_apply_weather()
	refresh_panel()

func refresh_panel():
	lbl_sfx.text = "%d%%" % int(round(sfx_vol * 100))
	lbl_music.text = "%d%%" % int(round(music_vol * 100))
	var b: Button = panel.get_child(1).get_node("lvbtn")
	b.text = "LEVEL: " + m.ex.DIFFS[m.ex.diff_i]
	if tod_btn:
		tod_btn.text = "TIME: " + tod_mode.to_upper()
	if wx_btn:
		wx_btn.text = "WEATHER: " + weather_mode.to_upper()
	if bat_btn:
		bat_btn.text = "BAT: " + gear_name(gear_bat, "CLASSIC")
	if kit_btn:
		kit_btn.text = "KIT: " + gear_name(gear_kit, "TEAM")
	lbl_stats.text = "SEASON %d - %s (%d RUNS)\nMATCHES %d   WINS %d   STREAK %d (BEST %d)\nSIXES %d   FOURS %d   ACHIEVEMENTS %d / %d" % [career_season(), career_level(), stats.total_runs, stats.matches, stats.wins, stats.streak, stats.best_streak, stats.sixes, stats.fours, unlocked.size(), ACH.size()]

# ---------- toasts ----------
func _build_toast():
	toast = _lab("", 17, Color(0.25, 0.13, 0.02), root, true)
	toast.position = Vector2(282, -60)  # centered in 854-wide canvas: clears the left cluster (PTR) and the scoreboard
	toast.size = Vector2(290, 38)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var sb = U.sbox(Color(0.99, 0.80, 0.28), Color(0.99, 0.94, 0.82), 19, 3)
	toast.add_theme_stylebox_override("normal", sb)

func show_toast(text: String):
	toast_q.append(text)
	print("[meta] toast: " + text)
	if not toast_busy:
		_next_toast()

func _next_toast():
	if toast_q.is_empty():
		toast_busy = false
		return
	toast_busy = true
	toast.text = toast_q.pop_front()
	var tw = create_tween()
	tw.tween_property(toast, "position:y", 100.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.8)
	tw.tween_property(toast, "position:y", -60.0, 0.25)
	tw.tween_callback(_next_toast)

func unlock(id: String, play_audio := true):
	if unlocked.has(id):
		return
	unlocked.append(id)
	if play_audio: m.sfx("whistle", -8.0, 1.3)
	show_toast("ACHIEVEMENT: " + ACH[id])
	save_all()

# ---------- hooks from main ----------
func on_innings_start():
	boundary_run = 0
	six_run = 0
	last_perfect = 0
	start_ambient()

# Keep the unlock and toast, but do not play a whistle over a batting shot.
func on_ball(r: int, wicket: bool, contacted := false):
	if m.flow.mode == "practice":
		return
	if r >= 4:
		boundary_run += 1
		if boundary_run == 3:
			show_toast("BOUNDARY STREAK x3!")
			unlock("boundary_trio", not contacted)
	elif r > 0 or wicket or r == 0:
		boundary_run = 0
	if r == 6:
		unlock("first_six", not contacted)
		six_run += 1
		if six_run >= 2:
			unlock("two_sixes", not contacted)
	else:
		six_run = 0
	if m.st_perfect >= 5:
		unlock("perfect_five", not contacted)
	if m.runs >= 30:
		unlock("thirty", not contacted)

func on_practice():
	unlock("practice_done")
	save_all()

func on_match_end(win: bool, tie: bool, super_win := false):
	stats.matches += 1
	stats.total_runs += m.runs
	stats.balls += m.ex.c_balls if m.ex else 0
	stats.sixes += m.st_sixes
	stats.fours += m.st_fours
	if win:
		stats.wins += 1
		stats.streak += 1
		stats.best_streak = max(stats.best_streak, stats.streak)
		if stats.streak >= 3:
			unlock("win_streak_3")
		if m.flow.chasing:
			unlock("chase_win")
	elif not tie:
		stats.streak = 0
	if super_win:
		stats.super_wins += 1
		unlock("super_win")
	if m.runs > stats.best_score and not m.flow.super_over:
		if stats.best_score > 0:
			show_toast("NEW BEST SCORE: %d" % m.runs)
		stats.best_score = m.runs
	if stats.total_runs >= 100:
		unlock("career_100")
	if tournament_playing:
		tournament_playing = false
		tournament_match_end(win)
	check_gear()
	save_all()
	print("[meta] saved stats %s" % str(stats))
