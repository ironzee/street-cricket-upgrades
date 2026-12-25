extends Node
# FLOW SECTION (gameplay-flow branch): match setup (overs/wickets), toss, bat/bowl choice,
# first-innings AI score + target chase, and the practice tutorial. All UI lives on its own
# CanvasLayer so the UI-fidelity branch can restyle it without touching main.gd.

var m                        # main script (scripts/main.gd)
var layer: CanvasLayer
var root: Control
var panel_setup: Control
var panel_toss: Control
var panel_info: Control
var lbl_overs: Label
var lbl_wkts: Label
var toss_title: Label
var toss_sub: Label
var coin: Label
var toss_row: HBoxContainer
var call_row: HBoxContainer
var cont_btn: Button
var info_title: Label
var info_body: Label
var target_lbl: Label
var tip_lbl: Label
var prac_lbl: Label

const OVERS_CHOICES = [1, 2, 3, 5]
var overs_i = 1
var wkts = 5
var mode = "match"            # "match", "practice" or "two_p" (#174)
var user_won_toss = false
var user_bats_first = true
var chasing = false           # user is chasing an AI score
var chase_target = 0
var ai_first_runs = 0
var ai_first_wkts = 0
var ai_first_balls = 0
var scheduled_balls := 0
var rain_adjusted := false
var rain_original_target := 0
var break_for_bowling := false
var break_card: RefCounted
var break_shots: Array = []
var super_leg := 0
var super_round := 0
var p1_runs = 0               # #174: pass-and-play - player 1 first-innings score
var p1_wkts = 0
var p1_balls = 0
var prac_best = 0
var prac_shots = 0
const PRACTICE_BALLS = 5

func setup(main_node):
	m = main_node
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	_build_setup()
	_build_toss()
	_build_info()
	target_lbl = _lbl("", 17, m.COL.cream, root)
	target_lbl.position = Vector2(187, 54)
	target_lbl.size = Vector2(480, 26)
	target_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_lbl.visible = false
	tip_lbl = _lbl("", 17, Color(0.15, 0.08, 0.20), root)
	tip_lbl.position = Vector2(207, 118)
	tip_lbl.size = Vector2(440, 44)
	tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tip_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
	var tsb = StyleBoxFlat.new()
	tsb.bg_color = Color(0.98, 0.94, 0.84, 0.95)
	tsb.set_corner_radius_all(12)
	tsb.border_color = Color(0.13, 0.62, 0.60)
	tsb.set_border_width_all(3)
	tip_lbl.add_theme_stylebox_override("normal", tsb)
	tip_lbl.visible = false
	prac_lbl = _lbl("", 15, m.COL.cream, root)
	prac_lbl.position = Vector2(700, 62)
	prac_lbl.size = Vector2(140, 50)
	prac_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prac_lbl.visible = false

# ---------- small UI helpers ----------
func _lbl(text, size, color, parent) -> Label:
	return m.label(text, size, color, parent)

func _box(parent, w, h, y) -> PanelContainer:
	var p = PanelContainer.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.08, 0.20, 0.88)
	sb.set_corner_radius_all(16)
	sb.border_color = Color(0.97, 0.92, 0.80, 0.7)
	sb.set_border_width_all(3)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	p.position = Vector2(-w / 2.0, y)
	p.custom_minimum_size = Vector2(w, h)
	parent.add_child(p)
	return p

func _btn(parent, text, size, w, h, cb, col = Color(0.13, 0.62, 0.60)) -> Button:
	var b = Button.new()
	b.text = text
	if m.font: b.add_theme_font_override("font", m.font)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.custom_minimum_size = Vector2(w, h)
	var sb = StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(12)
	sb.border_color = Color(0.97, 0.92, 0.80)
	sb.set_border_width_all(3)
	b.add_theme_stylebox_override("normal", sb)
	var sbh = sb.duplicate()
	sbh.bg_color = col.lightened(0.15)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sbh)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _vbox(parent) -> VBoxContainer:
	var v = VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	parent.add_child(v)
	return v

func _center(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

# ---------- setup screen ----------
func _build_setup():
	panel_setup = Control.new()
	panel_setup.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_setup.visible = false
	root.add_child(panel_setup)
	var dim = ColorRect.new()
	dim.color = Color(0.14, 0.08, 0.20, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_setup.add_child(dim)
	var bx = _box(panel_setup, 440, 380, 40)
	var v = _vbox(bx)
	_center(_lbl("MATCH SETUP", 34, m.COL.gold, v))
	var r1 = HBoxContainer.new()
	r1.alignment = BoxContainer.ALIGNMENT_CENTER
	r1.add_theme_constant_override("separation", 14)
	v.add_child(r1)
	_btn(r1, "-", 24, 48, 44, func(): _step_overs(-1), m.COL.rust)
	lbl_overs = _lbl("", 24, m.COL.cream, r1)
	lbl_overs.custom_minimum_size = Vector2(190, 0)
	lbl_overs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn(r1, "+", 24, 48, 44, func(): _step_overs(1))
	var r2 = HBoxContainer.new()
	r2.alignment = BoxContainer.ALIGNMENT_CENTER
	r2.add_theme_constant_override("separation", 14)
	v.add_child(r2)
	_btn(r2, "-", 24, 48, 44, func(): _step_wkts(-1), m.COL.rust)
	lbl_wkts = _lbl("", 24, m.COL.cream, r2)
	lbl_wkts.custom_minimum_size = Vector2(190, 0)
	lbl_wkts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn(r2, "+", 24, 48, 44, func(): _step_wkts(1))
	_btn(v, "PLAY MATCH", 26, 260, 54, _on_play_match, Color(0.85, 0.50, 0.12))
	_btn(v, "PRACTICE", 20, 260, 44, _on_practice)
	_btn(v, "2 PLAYERS - PASS AND PLAY", 18, 320, 40, _on_two_p, m.COL.plum)
	_refresh_setup()

func _step_overs(d):
	overs_i = clamp(overs_i + d, 0, OVERS_CHOICES.size() - 1)
	_refresh_setup()
	m.sfx("tap", -12.0)

func _step_wkts(d):
	wkts = clamp(wkts + d, 1, 5)
	_refresh_setup()
	m.sfx("tap", -12.0)

func _refresh_setup():
	var o = OVERS_CHOICES[overs_i]
	lbl_overs.text = "%d OVER%s" % [o, "" if o == 1 else "S"]
	lbl_wkts.text = "%d WICKET%s" % [wkts, "" if wkts == 1 else "S"]

func open_setup():
	m.title_panel.visible = false
	m.state = m.FLOWMENU
	panel_setup.visible = true
	panel_toss.visible = false
	panel_info.visible = false
	print("[flow] setup screen")

func _on_practice():
	mode = "practice"
	panel_setup.visible = false
	m.sfx("tap", -10.0)
	begin_practice()

func _on_play_match():
	mode = "match"
	m.sfx("tap", -10.0)
	panel_setup.visible = false
	open_toss()

func _on_two_p():
	# #174: two humans on one device - player 1 sets a score, player 2 chases it
	mode = "two_p"
	user_bats_first = true
	m.sfx("tap", -10.0)
	panel_setup.visible = false
	print("[flow] 2P pass-and-play: player 1 bats first")
	launch_match()

# ---------- toss ----------
func _build_toss():
	panel_toss = Control.new()
	panel_toss.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_toss.visible = false
	root.add_child(panel_toss)
	var dim = ColorRect.new()
	dim.color = Color(0.14, 0.08, 0.20, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_toss.add_child(dim)
	var bx = _box(panel_toss, 520, 380, 30)
	var v = _vbox(bx)
	toss_title = _center(_lbl("TOSS TIME", 38, m.COL.gold, v))
	toss_sub = _center(_lbl("Sun Chasers vs Monsoon Strikers. Call it!", 17, m.COL.cream, v))
	coin = _center(_lbl("(  )", 64, m.COL.gold, v))
	coin.pivot_offset = Vector2(40, 40)
	call_row = HBoxContainer.new()
	call_row.alignment = BoxContainer.ALIGNMENT_CENTER
	call_row.add_theme_constant_override("separation", 16)
	v.add_child(call_row)
	_btn(call_row, "HEADS", 24, 170, 54, func(): _flip(true))
	_btn(call_row, "TAILS", 24, 170, 54, func(): _flip(false), m.COL.plum)
	toss_row = HBoxContainer.new()
	toss_row.alignment = BoxContainer.ALIGNMENT_CENTER
	toss_row.add_theme_constant_override("separation", 16)
	toss_row.visible = false
	v.add_child(toss_row)
	_btn(toss_row, "BAT FIRST", 22, 190, 54, func(): _choose(true))
	_btn(toss_row, "BOWL FIRST", 22, 190, 54, func(): _choose(false), m.COL.plum)
	cont_btn = _btn(v, "CONTINUE", 22, 220, 50, func(): _choose(user_bats_first), Color(0.85, 0.50, 0.12))
	cont_btn.visible = false

func open_toss():
	panel_toss.visible = true
	call_row.visible = true
	toss_row.visible = false
	cont_btn.visible = false
	toss_title.text = "TOSS TIME"
	toss_sub.text = "Sun Chasers vs Monsoon Strikers. Call it!"
	coin.text = "(  )"
	coin.scale = Vector2.ONE
	m.state = m.FLOWMENU
	print("[flow] toss screen")

func _flip(call_heads: bool):
	call_row.visible = false
	m.sfx("tap", -10.0)
	toss_sub.text = "You called %s..." % ("HEADS" if call_heads else "TAILS")
	var heads = m.rng.randf() < 0.5
	var tw = create_tween()
	for i in range(6):
		tw.tween_property(coin, "scale:x", -1.0, 0.11)
		tw.tween_property(coin, "scale:x", 1.0, 0.11)
	tw.tween_callback(func():
		coin.scale = Vector2.ONE
		coin.text = "HEADS" if heads else "TAILS"
		user_won_toss = (heads == call_heads)
		m.sfx("cheer" if user_won_toss else "ooh", -10.0)
		if user_won_toss:
			toss_title.text = "YOU WON THE TOSS"
			toss_sub.text = "Pick your innings"
			toss_row.visible = true
		else:
			var ai_bats = m.rng.randf() < 0.5
			user_bats_first = not ai_bats
			toss_title.text = "MONSOON STRIKERS WON"
			toss_sub.text = "They chose to %s first, so you %s first." % ["bat" if ai_bats else "bowl", "bowl" if ai_bats else "bat"]
			cont_btn.visible = true
		print("[flow] toss: heads=%s called=%s user_won=%s" % [heads, call_heads, user_won_toss]))

func _choose(bat_first: bool):
	if OS.has_feature("web") and str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('bowlfirst') || ''")) == "1":
		bat_first = false  # test hook: ?bowlfirst=1
	user_bats_first = bat_first
	panel_toss.visible = false
	m.sfx("tap", -10.0)
	print("[flow] user bats first: %s" % bat_first)
	launch_match()

func force_defaults(bat_first := true):
	# used by the --auto test path and rematch-less starts
	mode = "match"
	user_bats_first = bat_first

# ---------- info card ----------
func _build_info():
	panel_info = Control.new()
	panel_info.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_info.visible = false
	root.add_child(panel_info)
	var dim = ColorRect.new()
	dim.color = Color(0.14, 0.08, 0.20, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_info.add_child(dim)
	var bx = _box(panel_info, 480, 260, 80)
	var v = _vbox(bx)
	info_title = _center(_lbl("", 30, m.COL.gold, v))
	info_body = _center(_lbl("", 20, m.COL.cream, v))
	_btn(v, "START BATTING", 24, 240, 52, _on_info_go, Color(0.85, 0.50, 0.12))

func _on_info_go():
	panel_info.visible = false
	m.sfx("tap", -10.0)
	if break_for_bowling:
		break_for_bowling = false
		m.start_chase(false)
	else:
		m.begin_innings()

# ---------- match launch ----------
func _apply_limits():
	m.TOTAL_BALLS = OVERS_CHOICES[overs_i] * 6
	scheduled_balls = m.TOTAL_BALLS
	m.TOTAL_WICKETS = wkts + int(m.meta.last_man_allowed())

var cup_match: Dictionary = {}
var _ordinary_kits: Array[String] = []

func leave_tournament_match() -> void:
	if cup_match.is_empty(): return
	cup_match.clear()
	m.meta.tournament_playing = false
	if _ordinary_kits.size() == 2:
		var ordinary_home: String = m.meta.kit_id(m.meta.team_kind)
		m.set_team_kits(ordinary_home, _ordinary_kits[1])
		m.ui.set_team(m.meta.team_kind)
	_ordinary_kits.clear()

func launch_match(as_tournament := false):
	leave_tournament_match()
	super_over = false
	super_leg = 0
	super_round = 0
	break_for_bowling = false
	break_card = null
	break_shots.clear()
	m.first_card = null
	rain_adjusted = false
	if m.meta: m.meta.tournament_playing = as_tournament and m.meta.tourn.get("on", false)
	if m.meta and m.meta.tournament_playing:
		_ordinary_kits.assign([m.bat_team, m.field_team])
		cup_match = {"home": m.meta.tourn.get("team", m.meta.team_kind), "away": m.meta.tourn.opp}
		m.set_team_kits(m.meta.kit_id(cup_match.home), m.meta.kit_id(cup_match.away))
		m.ui.set_team(cup_match.home)
	_apply_limits()
	chasing = false
	chase_target = 0
	target_lbl.visible = false
	prac_lbl.visible = false
	tip_lbl.visible = false
	if user_bats_first:
		m.begin_innings()
		return
	# AI bats first. The user bowls it (interactive) or it is simulated (auto tests).
	if m.bowl.interactive():
		m.bowl.start(0, "first")
		return
	var res = sim_ai_innings()
	after_user_bowled(res[0], res[1], res[2],res[3])

static func required_text(need: int, left: int) -> String:
	if need <= 0: return "TARGET REACHED"
	if left <= 0: return "%d SHORT • NO BALLS LEFT" % need
	return "NEED %d OFF %d  •  %.1f/OV" % [need,left,need*6.0/left]

# Arcade par table: short chases get proportionally more value from wickets in hand.
# This is deliberately not the official ICC/DLS table.
static func plan_chase(first_total: int, original: int, monsoon: bool) -> Dictionary:
	var cut := 6 if monsoon and original >= 12 else 0
	var length := maxi(1,original - cut)
	var fraction := float(length) / maxi(original,1)
	var band := clampi(roundi(fraction*12),0,12)
	var pct: int = [0,14,25,36,46,55,64,71,78,84,90,95,100][band]
	var par := floori(first_total*pct/100.0) if cut > 0 else first_total
	return {"balls":length,"target":par+1,"par":par,"cut":cut,"original_target":first_total+1}

func set_chase_plan(first_total: int):
	var plan := plan_chase(first_total,scheduled_balls,m.rain_on and mode == "match" and not super_over)
	m.TOTAL_BALLS = plan.balls
	chase_target = plan.target
	rain_adjusted = plan.cut > 0
	rain_original_target = plan.original_target

func setup_break_for_bowling():
	break_for_bowling = true
	break_card = m.match_card
	break_shots = m.ex.shots.duplicate(true)
	var plan := plan_chase(m.runs,scheduled_balls,m.rain_on)
	rain_adjusted = plan.cut > 0
	info_title.text = "%s %d/%d" % [m.ui.match_team_name().to_upper(),m.runs,m.wickets]
	info_body.text = "%s\n%s" % ["RAIN PAR %d • TARGET %d" % [plan.par,plan.target] if rain_adjusted else "TARGET %d" % plan.target, required_text(plan.target,plan.balls)]
	panel_info.visible = true
	m.state = m.FLOWMENU

func after_user_bowled(r, w, b, card: RefCounted = null):
	ai_first_runs = r
	ai_first_wkts = w
	ai_first_balls = b
	break_for_bowling = false
	break_card = card
	m.first_card = card
	break_shots = card.shots.duplicate(true) if card else []
	chasing = true
	set_chase_plan(ai_first_runs)
	info_title.text = "%s %d/%d" % [m.ui.match_team_name(true).to_upper(),ai_first_runs, ai_first_wkts]
	info_body.text = "%s\n%s" % ["RAIN PAR %d • TARGET %d" % [chase_target-1,chase_target] if rain_adjusted else "TARGET %d" % chase_target,required_text(chase_target,m.TOTAL_BALLS)]
	if m.auto_play:
		_on_info_go()
		return
	panel_info.visible = true
	m.state = m.FLOWMENU
	print("[flow] AI first innings %d/%d off %d, target %d" % [ai_first_runs, ai_first_wkts, ai_first_balls, chase_target])

# simulated AI innings, standard ball-by-ball weights with steady aggression
func sim_ai_innings() -> Array:
	var r = 0
	var w = 0
	var b = 0
	var card: RefCounted = m.MatchCard.new(m.SQUAD_OPP,m.SQUAD_YOU)
	var skills = [1.0, 0.88, 0.72, 0.55, 0.45]
	while b < m.TOTAL_BALLS and w < m.TOTAL_WICKETS:
		b += 1
		var skill = skills[min(w, skills.size() - 1)] * m.ex.ai_mult()
		# smarter: steady start, pushes harder in the last third and when wickets are in hand
		var late = 0.25 if b > m.TOTAL_BALLS * 2 / 3 else 0.0
		var hand = 0.10 * float(m.TOTAL_WICKETS - w) / float(max(m.TOTAL_WICKETS, 1))
		var aggr = clamp(0.30 + late + hand, 0.2, 0.9)
		var wt = [
			max(0.34 - 0.18 * aggr * skill, 0.06),
			0.28,
			0.09,
			0.05 + 0.12 * aggr * skill,
			0.02 + 0.10 * aggr * skill,
			0.07 + 0.13 * aggr * (1.25 - skill),
		]
		var tot = 0.0
		for x in wt:
			tot += x
		var roll = m.rng.randf() * tot
		var acc = 0.0
		var pick = 0
		for i in range(wt.size()):
			acc += wt[i]
			if roll <= acc:
				pick = i
				break
		match pick:
			1: r += 1
			2: r += 2
			3: r += 4
			4: r += 6
			5: w += 1
		var score: int = [0,1,2,4,6,0][pick]
		card.record_bat(card.striker,score,true,score if score >= 4 else 0)
		card.record_bowl(card.ordered_bowler(b-1),score,true,pick == 5)
		if pick == 5: card.replace_out(card.striker,m.meta.last_man_allowed())
		elif score % 2 == 1: card.swap()
		if b % 6 == 0: card.swap()
	return [r, w, b, card]

# ---------- #174: pass-and-play handoff ----------
func start_p2_innings():
	break_card = null
	break_shots.clear()
	break_for_bowling = false
	p1_runs = m.runs
	p1_wkts = m.wickets
	p1_balls = m.balls
	chasing = true
	chase_target = p1_runs + 1
	info_title.text = "PASS THE PHONE"
	info_body.text = "PLAYER 2 TO BAT\nPLAYER 1: %d/%d (%s)\nTARGET %d off %d balls" % [p1_runs, p1_wkts, m.over_text(p1_balls), chase_target, m.TOTAL_BALLS]
	panel_info.visible = true
	m.sfx("whistle", -6.0)
	print("[flow] 2P: pass the phone - player 2 needs %d off %d" % [chase_target, m.TOTAL_BALLS])
	if m.auto_play:
		_on_info_go()

# ---------- during the user's innings ----------
func update_target_hud():
	if mode == "practice":
		target_lbl.visible = false
		return
	if chasing:
		var need = max(0, chase_target - m.runs)
		var left = m.TOTAL_BALLS - m.balls
		target_lbl.text = "TARGET %d   %s" % [chase_target,required_text(need,left)]
		target_lbl.visible = true
	else:
		target_lbl.visible = false

func innings_done() -> bool:
	# called from main.next_ball to decide whether the user's innings is over
	if mode == "practice":
		return m.balls >= PRACTICE_BALLS
	if chasing and chase_target > 0 and m.runs >= chase_target:
		return true
	return m.balls >= m.TOTAL_BALLS or m.wickets >= m.TOTAL_WICKETS

# ---------- practice tutorial ----------
# Shot feeds: type, length, line, height, aim, loft.
const TRAINER := {
	"FORWARD DEFENCE": ["fast","good",.10,.85,0.0,false],
	"BACK-FOOT DEFENCE": ["fast","short",.10,1.28,0.0,false],
	"STRAIGHT DRIVE": ["fast","full",.17,.60,.10,false],
	"OFF DRIVE": ["fast","full",.41,.59,.37,false],
	"COVER DRIVE": ["fast","full",.82,.64,.75,false],
	"ON DRIVE": ["fast","full",-.27,.59,-.45,false],
	"SQUARE DRIVE": ["fast","full",1.08,.48,1.38,false],
	"BACK-FOOT PUNCH": ["fast","short",.77,1.31,.97,false],
	"SQUARE CUT": ["fast","short",1.04,1.43,1.75,false],
	"LATE CUT": ["fast","short",1.05,1.24,2.54,false],
	"PULL SHOT": ["fast","short",-.20,1.52,-1.35,false],
	"HOOK SHOT": ["fast","bouncer",-.52,1.93,-2.33,false],
	"LEG GLANCE": ["fast","good",-.42,.67,-2.36,false],
	"WRISTY FLICK": ["fast","full",-.42,.68,-.98,false],
	"SWEEP": ["offspin","full",-.13,.45,-1.58,false],
	"REVERSE SWEEP": ["legspin","full",.52,.53,2.32,false],
	"PADDLE SWEEP": ["legspin","full",-.47,.46,-2.77,false],
	"LOFTED STRAIGHT DRIVE": ["fast","full",.18,.63,.10,true],
	"SLOG SWEEP": ["legspin","full",-.25,.58,-1.14,true],
	"RAMP SHOT": ["fast","full",.41,.57,-3.02,true],
}
var trainer_shot := ""
var trainer_grade := ""
var trainer_best := 0
var trainer_hit := false
var trainer_heading := 0.0

func open_trainer(wanted: String):
	if not TRAINER.has(wanted): return
	trainer_shot = wanted
	m.ui.goto("")
	_on_practice()

func trainer_feed(hand: float) -> Dictionary:
	var v: Array = TRAINER[trainer_shot]
	var delivery: Dictionary = m.ph.make_delivery(v[0],v[1],"stumps")
	delivery.x_t = float(v[2])*hand
	delivery.h_c = float(v[3])
	delivery.z_t = m.ph.LENGTHS[v[1]][0]
	delivery.kmh = 86.0 if v[0] != "fast" else 125.0
	delivery.strike_x = clampf(float(v[2]),-.59,.69)*hand
	m.ph.limit_batting_height(delivery)
	return delivery

func trainer_matches(aim: float, loft: bool, tapped: bool) -> bool:
	if not TRAINER.has(trainer_shot): return false
	var v: Array = TRAINER[trainer_shot]
	if trainer_shot.contains("DEFENCE"): return tapped or (not loft and absf(aim) < .34)
	return loft == bool(v[5]) and absf(wrapf(aim-float(v[4]),-PI,PI)) <= .33

func trainer_tip() -> String:
	if not TRAINER.has(trainer_shot): return ""
	var v: Array = TRAINER[trainer_shot]
	var ang: float = v[4]
	if m.lefty: ang *= -1.0
	var direction := "UP" if absf(ang) < .25 else ("RIGHT" if ang > 0.0 else "LEFT")
	if absf(ang) > 2.90: direction = "DOWN"
	elif absf(ang) >= 2.05: direction += " + DOWN"
	elif absf(ang) < 1.18 and absf(ang) >= .25: direction += " + UP"
	return "TAP SWING" if trainer_shot.contains("DEFENCE") else ("LONG " if v[5] else "SHORT ") + direction

func grade_trainer(shot: String, type: String, quality: float):
	if trainer_shot.is_empty(): return
	var grade := 0
	if type == "hit" and shot == trainer_shot:
		grade = 3 if quality >= .72 else (2 if quality >= .40 else 1)
	elif type == "edge" and shot == trainer_shot:
		grade = 1
	trainer_hit = true
	trainer_best = maxi(trainer_best,grade)
	trainer_grade = ["TRY AGAIN", "C · CONTACT", "B · GOOD", "A · CLEAN"][grade]

func begin_practice():
	trainer_grade = ""
	trainer_best = 0
	trainer_hit = false
	super_over = false
	chasing = false
	prac_best = 0
	prac_shots = 0
	m.TOTAL_BALLS = PRACTICE_BALLS
	m.TOTAL_WICKETS = 99
	prac_lbl.visible = true
	_update_prac()
	m.begin_innings()

func tip_for_ball(b: int) -> String:
	if b <= 1: return "STEP 1 OF 3: tap SWING when the marker reaches green"
	if b <= 3: return "STEP 2 OF 3: swipe left or right to place the shot"
	return "STEP 3 OF 3: swipe long to loft it for a SIX"

func on_ball_start(b: int):
	if mode == "practice":
		trainer_hit = false
		tip_lbl.text = tip_for_ball(b)
		tip_lbl.visible = true
		_update_prac()
	else:
		tip_lbl.visible = false

func on_ball_end(r: int, wicket: bool):
	if mode != "practice":
		return
	if not trainer_shot.is_empty() and not trainer_hit: grade_trainer("","miss",0.0)
	prac_shots += 1
	prac_best = max(prac_best, r)
	_update_prac()

func _update_prac():
	prac_lbl.text = "PRACTICE\nSHOTS %d/%d  BEST %s" % [prac_shots, PRACTICE_BALLS, "-" if prac_best == 0 else str(prac_best)]

func hide_hud():
	target_lbl.visible = false
	tip_lbl.visible = false
	prac_lbl.visible = false

var fh_lbl: Label
func set_free_hit(on: bool):
	if fh_lbl == null:
		fh_lbl = _lbl("FREE HIT", 18, m.COL.gold, root)
		fh_lbl.position = Vector2(187, 80)
		fh_lbl.size = Vector2(480, 26)
		fh_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fh_lbl.visible = on

# ---------- super over (tied scores) ----------
var super_over = false

func start_super_over(repeat := false):
	super_over = true
	super_leg = 1
	super_round = super_round + 1 if repeat else 1
	chasing = false
	rain_adjusted = false
	m.state = m.FLOWMENU
	m.TOTAL_BALLS = 6
	m.TOTAL_WICKETS = 2
	m.show_callout("SUPER OVER %d" % super_round, m.COL.gold)
	m.sfx("whistle", -6.0)
	print("[flow] scores tied, super over %d (6 balls, 2 wickets each)" % super_round)
	await get_tree().create_timer(0.3 if m.fast else 2.2).timeout
	if m.state == m.FLOWMENU and super_over: m.begin_innings()
