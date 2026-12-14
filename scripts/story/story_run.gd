extends Node
# Story Play runtime (200-task plan, Batch 2).
# Loads a real-match challenge level, starts the chase at its exact
# historical state (score, wickets, overs, target, batting card), rules the
# result, and returns to the map through the agreed seam:
#   in : ui_skin.story_launch(scenario_id: String)
#   out: ui_skin.open_story_map({"scenario_id": ..., "outcome": "win"|"tie"|"loss"})
#        ({} = quit/back/no completion; rejection of an unknown id returns {})
# Story sessions play with the real 11-name card and a 10-wicket cap so the
# historical wickets-in-hand are exact; regular matches are untouched because
# flow._apply_limits() resets TOTAL_WICKETS/TOTAL_BALLS on every normal
# launch, and this node restores the defaults on exit as well.

const MatchCard = preload("res://scripts/match_card.gd")
const Cosmetics = preload("res://scripts/story/story_cosmetics.gd")
const Objective = preload("res://scripts/story/scenario_objective.gd")
const Credits = preload("res://scripts/story/story_credits.gd")
const FINALE_ID := "ind-sl-2011-mumbai-final"
const FINALE_SOURCE := "cricsheet:433606"
const SIMULATED_FROM := 294 # the 50th over begins after 49 full overs
const MANIFEST = "res://story/manifest.json"
const BONUS_FIXTURE = "exhibition-wa-seattle"
const BONUS_DEFEND_TARGET = 11
const BONUS_BOWLER := "Tavin (You)"
const BONUS_BATTERS := ["Zyrel", "Kelvan", "Melzor", "Orivan", "Falren", "Yevris"]

var m: Node = null
var ui: Node = null
var level: Dictionary = {}
var entry: Dictionary = {}
var _playing_bowlers: Array[String] = []
var snapshot := {}
var active := false
var historical := true
var bonus_mode := ""
var authentic_replay := false
var settled := false
var settle_t := -1.0
var last_result: Dictionary = {}
var result_saved := false
var _attempt_pending := false
var _attempt_retry := false
var _result_detail := ""
var _result_unsaved := ""
var cosmetics := Cosmetics.new()

var layer: CanvasLayer
var shade: ColorRect
var panel: PanelContainer
var card_title: Label
var card_sub: Label
var card_body: Label
var btn_row: HBoxContainer
var credit_row: HBoxContainer
var card_scroll: ScrollContainer


func setup(main_node: Node) -> void:
	m = main_node
	layer = CanvasLayer.new()
	layer.layer = 9
	layer.visible = false
	add_child(layer)
	shade = ColorRect.new()
	shade.color = Color(0.05, 0.03, 0.08, 0.82)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.94, 0.84, 0.98)
	sb.set_corner_radius_all(14)
	sb.border_color = Color(0.13, 0.62, 0.60)
	sb.set_border_width_all(3)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)
	m.get_viewport().size_changed.connect(_layout_card)
	_layout_card()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	panel.add_child(vb)
	card_title = Label.new()
	card_title.add_theme_font_size_override("font_size", 22)
	card_title.add_theme_color_override("font_color", Color(0.10, 0.35, 0.33))
	card_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(card_title)
	card_sub = Label.new()
	card_sub.add_theme_font_size_override("font_size", 13)
	card_sub.add_theme_color_override("font_color", Color(0.30, 0.25, 0.35))
	card_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(card_sub)
	card_scroll = ScrollContainer.new()
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Reserve the vertical gutter so wrapping cannot flip the scrollbar on and off.
	# A result near the fit boundary otherwise loops layout/redraw on Godot 4.5.1.
	card_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	card_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_scroll.custom_minimum_size.y = 96
	vb.add_child(card_scroll)
	card_body = Label.new()
	card_body.add_theme_font_size_override("font_size", 14)
	card_body.add_theme_color_override("font_color", Color(0.15, 0.08, 0.20))
	card_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_scroll.add_child(card_body)
	credit_row = HBoxContainer.new()
	credit_row.alignment = BoxContainer.ALIGNMENT_CENTER
	credit_row.add_theme_constant_override("separation", 12)
	credit_row.hide()
	vb.add_child(credit_row)
	btn_row = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vb.add_child(btn_row)


func _layout_card() -> void:
	var vp := m.get_viewport().get_visible_rect().size
	var height := 374.0 if is_instance_valid(credit_row) and credit_row.visible else 320.0
	panel.size = Vector2(minf(500.0, vp.x - 24.0), minf(height, vp.y - 24.0))
	panel.position = (vp - panel.size) * 0.5


func hook(ui_node: Node) -> void:
	ui = ui_node
	if ui != null and ui.has_signal("story_launch") and not ui.story_launch.is_connected(start):
		ui.story_launch.connect(start)


func _mk_btn(text: String, col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(118, 44)
	b.add_theme_font_size_override("font_size", 18)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(cb)
	return b


func _show_card() -> void:
	layer.visible = true
	card_scroll.scroll_vertical = 0
	_layout_card.call_deferred()
	if authentic_replay:
		# The shared credit card queues a size pass as its rows change.
		# Center the replay again after that pass, not at the transient minimum.
		await get_tree().process_frame
		if authentic_replay and layer.visible: _layout_card()


func _hide_card() -> void:
	layer.visible = false


func _clear_buttons() -> void:
	for c in btn_row.get_children():
		btn_row.remove_child(c)
		c.queue_free()


func _manifest_entry(scenario_id: String) -> Dictionary:
	var man = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not man is Dictionary:
		return {}
	for chapter in man.get("chapters", []):
		for item in chapter.get("levels", []):
			if item.get("id") == scenario_id:
				var found: Dictionary = item.duplicate(true)
				found["chapter_id"] = chapter.id
				return found
	return {}


func level_path(scenario_id: String) -> String:
	var item := _manifest_entry(scenario_id)
	if not item.get("historical") is bool:
		return ""
	var folder := "levels" if item.historical else "exhibitions"
	return "res://story/%s/%s/%s.json" % [folder, item.chapter_id, scenario_id]

func valid_fixture(item: Dictionary, data: Dictionary) -> bool:
	if not item.get("historical") is bool or item.get("id") != data.get("id"):
		return false
	if not _valid_gameplay_bowling(item, data):
		return false
	if item.historical:
		return data.get("historical") is Dictionary and data.get("match") is Dictionary and data.get("sources") is Dictionary and data.get("stop") is Dictionary and not data.has("exhibition")
	if data.has("historical") or data.has("match") or data.has("sources") or data.has("stop"):
		return false
	if item.has("venue") or not item.get("stop") is String:
		return false
	var exhibit: Variant = data.get("exhibition")
	if not exhibit is Dictionary or exhibit.keys().size() != 2:
		return false
	for key in ["home", "away"]:
		if not exhibit.get(key) is String or exhibit[key].strip_edges().is_empty():
			return false
	return exhibit.home != exhibit.away


# Only the source-verified 2011 final may define a non-historical over.
# Keep the documented bowling sequence intact and the extra role identity-free.
func _valid_gameplay_bowling(item: Dictionary, data: Dictionary) -> bool:
	if data.get("id") != FINALE_ID:
		return not data.has("gameplay_only_bowlers")
	if item.get("historical") != true or item.get("campaign_level") != 200 or item.get("chapter_id") != "odi-world-cup" or data.get("chapter") != "odi-world-cup":
		return false
	var sources: Variant = data.get("sources")
	var history: Variant = data.get("historical")
	var st: Variant = data.get("start")
	var rules: Variant = data.get("rules")
	var recorded: Variant = data.get("remaining_bowlers")
	if not sources is Dictionary or sources.get("data") != FINALE_SOURCE or not history is Dictionary or history.get("outcome") != "win":
		return false
	var historical_finish: Variant = history.get("finish")
	if not historical_finish is Dictionary or historical_finish.get("legal_balls") != 290:
		return false
	if not st is Dictionary or st.get("overs_completed") != 46 or not rules is Dictionary or rules.get("legal_balls") != 24:
		return false
	if not recorded is Array or recorded.size() != 3:
		return false
	var expected := [["Nuwan", "KMDN Kulasekara"], ["Lasith", "SL Malinga"], ["Nuwan", "KMDN Kulasekara"]]
	for i in range(expected.size()):
		var row: Variant = recorded[i]
		if not row is Dictionary or row.get("over") != 47 + i or row.get("name") != expected[i][0] or row.get("data_name") != expected[i][1]:
			return false
	var extra: Variant = data.get("gameplay_only_bowlers")
	if not extra is Array or extra.size() != 1 or not extra[0] is Dictionary:
		return false
	var slot: Dictionary = extra[0]
	return slot.size() == 2 and slot.get("over") == 50 and slot.get("name") == "Simulated"

func is_simulated_over(legal_balls: int) -> bool:
	if not active: return false
	if authentic_replay: return legal_balls >= int(level.historical.finish.legal_balls)
	return level.get("id") == FINALE_ID and legal_balls >= SIMULATED_FROM

func simulated_over_label() -> String:
	return "SIMULATED BOWLING" if authentic_replay else "50TH OVER: SIMULATED"

func start_authentic_replay(key: String) -> bool:
	if active or key not in ["C", "E", "F-35", "F-41", "D", "SF1"]: return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://story/knockout/%s.json" % key))
	if not data is Dictionary or data.get("fixture") != key or data.start.overs_completed * 6 + data.rules.legal_balls != 300:
		return false
	authentic_replay = true
	bonus_mode = ""
	level = data
	entry = {"id":data.id, "historical":true, "chapter_id":"odi-world-cup"}
	historical = true
	_show_intro()
	var venue := String(data.stop.venue).strip_edges()
	var city := String(data.stop.city).strip_edges()
	if not venue.to_lower().ends_with(city.to_lower()): venue += ", " + city
	card_sub.text = "%s | %s" % [venue, data.match.date]
	var batters: Array = data.start.batters
	card_body.text = "%s %d/%d after %d overs. Target: %d.\n%s on strike; %s at the other end.\n\n50-over replay. Bowling after %s is simulated and unnamed.\nOfficial result, campaign and coins stay unchanged." % [data.hud_team, data.start.score, data.start.wickets, data.start.overs_completed, data.start.target, batters[0].name, batters[1].name, m.over_text(int(data.historical.finish.legal_balls))]
	return true

func start(scenario_id: String) -> bool:
	if active and authentic_replay: return false
	authentic_replay = false
	bonus_mode = ""
	var item := _manifest_entry(scenario_id)
	var p := level_path(scenario_id)
	if p.is_empty() or not FileAccess.file_exists(p):
		print("[story] unknown scenario: " + scenario_id)
		_return({})
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(data) != TYPE_DICTIONARY or not valid_fixture(item, data):
		push_warning("Story fixture rejected: " + scenario_id)
		_return({})
		return false
	level = data
	entry = item
	historical = item.historical
	_show_intro()
	return true


func start_bonus(mode: String) -> bool:
	if mode not in ["defend", "survive"] or active or not start(BONUS_FIXTURE): return false
	bonus_mode = mode
	card_title.text = "DEFEND 10" if mode == "defend" else "SURVIVE THE LAST OVER"
	card_sub.text = "Fictional Rooftop Challenge  /  No campaign reward"
	card_body.text = "Bowl one over. Keep the Cloud Kestrels below 10 to win; exactly 10 ties. Wides and no-balls can cost runs without using a legal ball." if mode == "defend" else "Sound Lanterns have one wicket left. Bat through the last six legal balls without being all out. There is no run target."
	return true

func bonus_pause_text() -> String:
	if bonus_mode == "defend":
		return "DEFEND 10\nCloud Kestrels %d/%d (%s)" % [m.bowl.r_runs, m.bowl.r_wkts, m.over_text(m.bowl.r_balls)]
	return "SURVIVE\n%d legal balls left" % maxi(0, int(m.TOTAL_BALLS) - int(m.balls))

func _tie_clears() -> bool:
	return entry.get("tie_clears", false) == true

func _show_match_credits(show_credits: bool) -> void:
	for child in credit_row.get_children():
		credit_row.remove_child(child)
		child.queue_free()
	credit_row.visible = show_credits
	if show_credits:
		Credits.add_match_links(credit_row, level.sources)


func _show_intro() -> void:
	_show_match_credits(historical and not authentic_replay)
	var st: Dictionary = level.start
	var wk_left: int = level.batting_card.xi.size() - 1 - int(st.wickets)
	card_title.text = level.get("title", level.id)
	if historical:
		card_sub.text = "%s, %s  -  %s  -  %s, %s" % [
			level.stop.venue, level.stop.city, level.match.date, level.match.event, level.match.stage]
	else:
		card_sub.text = "Fictional exhibition | %s\n%s vs %s" % [entry.stop, level.exhibition.home, level.exhibition.away]
	var striker: String = level.batting_card.xi[int(level.batting_card.striker_index)]
	var partner: String = level.batting_card.xi[int(level.batting_card.partner_index)]
	var clear_text := "Win or tie to clear." if _tie_clears() else ("Win in regulation to clear." if entry.get("chapter_id", "") == "odi-world-cup" else "Win to clear.")
	var wickets_text := "1 wicket in hand" if wk_left == 1 else "%d wickets in hand" % wk_left
	card_body.text = "%s %d/%d after %d overs. Target: %d.\n%d off %d to win, %d to tie. %s.\n\n%s on strike, %s at the other end.\n%s Played on the Rooftop XI set." % [
		level.hud_team, st.score, st.wickets, st.overs_completed, st.target,
		level.rules.need_to_win, level.rules.legal_balls, level.rules.need_to_tie, wickets_text,
		striker, partner, clear_text]
	if level.get("id") == FINALE_ID:
		card_body.text += "\nIf needed, the 50th over is simulated. It was not bowled in the real match."
	if historical:
		var finish: Variant = level.historical.get("finish")
		if finish is Dictionary and finish.has_all(["score", "wickets", "legal_balls"]):
			card_body.text += "\nReal chase finish: %d/%d (%s)." % [finish.score, finish.wickets, m.over_text(int(finish.legal_balls))]
	if not authentic_replay and ui != null and ui.has_method("story_level_stats"):
		var counts: Dictionary = ui.story_level_stats(level.id)
		if not counts.is_empty() and int(counts.attempts) > 0:
			card_body.text += "\nRecorded attempts: %d · Wins: %d · Retries: %d" % [counts.attempts, counts.wins, counts.retries]
	_clear_buttons()
	btn_row.add_child(_mk_btn("PLAY", Color(0.85, 0.50, 0.12), _play))
	btn_row.add_child(_mk_btn("BACK", Color(0.45, 0.45, 0.50), func(): _return({})))
	_show_card()


func _play(retry := false) -> void:
	# The active fixture owns the sequence. Build it at the point of play so
	# retry and direct checkpoint entry cannot inherit an empty or stale list.
	if not _valid_gameplay_bowling(entry, level):
		push_warning("Story fixture rejected at play: invalid gameplay-only bowling.")
		_return({})
		return
	_playing_bowlers.clear()
	for row in level.remaining_bowlers:
		_playing_bowlers.append(row.name)
	for row in level.get("gameplay_only_bowlers", []):
		_playing_bowlers.append(row.name)
	if authentic_replay: _playing_bowlers.append("Simulated")
	_attempt_retry = false
	_attempt_pending = false
	if not authentic_replay and bonus_mode.is_empty():
		# Play remains available when storage fails. A later successful result save
		# records the pending attempt and win together, exactly once.
		_attempt_retry = retry
		_attempt_pending = ui == null or not ui.has_method("record_story_attempt") or not ui.record_story_attempt(level.id, retry)
	_hide_card()
	m.flow.mode = "match"
	m.flow.force_defaults(true)
	# historical mode: neutral home roof, no venue-rotation banner, calm weather
	# historical sessions run on standard rules and a leather ball; the
	# player's league/daily settings are snapshotted and restored on exit
	if snapshot.is_empty():
		snapshot = {
			"retire_limit": m.meta.retire_limit, "bounce_rule": m.meta.bounce_rule,
			"rules_preset": m.meta.rules_preset, "trial_ball": m.meta.trial_ball,
			"ball_kind": m.ball_kind, "daily_on": m.daily_on, "rain_on": m.rain_on,
			"venue_i": m.venue_i, "skyline_i": m.skyline_i, "walls_on": m.walls_on,
			"balls": m.TOTAL_BALLS, "wickets": m.TOTAL_WICKETS,
			"super_over": m.flow.super_over,
			"time_of_day": m.tod_name, "ambient_cycle": m.ambient_cycle,
		}
	if bonus_mode == "defend":
		_play_defend()
		return
	m.TOTAL_BALLS = int(level.start.overs_completed) * 6 + int(level.rules.legal_balls)
	m.TOTAL_WICKETS = level.batting_card.xi.size() - 1
	m.venue_i = m.VENUES.size() - 1
	m.skyline_i = 0
	m.force_calm_weather = true
	m.walls_on = false
	m.rain_on = false
	if m.wet_shine: m.wet_shine.visible = false
	m.meta.rules_preset = 2  # no wall bonuses; uses existing Laws-ish LBW
	m.meta.retire_limit = 0
	m.meta.bounce_rule = 0
	m.meta.trial_ball = false
	m.flow.super_over = false
	m.daily_on = false
	m.ball_kind = 0
	active = true
	m.ambient_cycle = false
	m.set_time_of_day(entry.get("presentation", {}).get("time_of_day", "sunset"))
	m.begin_innings()
	if authentic_replay and ui != null:
		if ui.banner_tw != null and ui.banner_tw.is_valid(): ui.banner_tw.kill()
		ui.banner.hide()
		ui.oc_t = 0.0
		ui.bnd_t = 0.0
		ui.oc_pill.hide()
		ui.bnd_pill.hide()
	cosmetics.apply(m, ui.equipped_story_cosmetics() if ui != null and ui.has_method("equipped_story_cosmetics") else {})
	m.ball_look()
	m.trial_pending = false  # no first-time tutorial inside a historical chase
	var st: Dictionary = level.start
	m.runs = int(st.score)
	m.wickets = (m.TOTAL_WICKETS - 1) if bonus_mode == "survive" else int(st.wickets)
	m.balls = int(st.overs_completed) * 6
	m.flow.chasing = true # Story settlement owns the last ball, including survival.
	m.flow.chase_target = 0 if bonus_mode == "survive" else int(st.target)
	# real 11-name batting card: historical wickets-in-hand stay exact
	var bc: Dictionary = level.batting_card
	m.match_card = MatchCard.new(bc.xi, _playing_bowlers)
	var card = m.match_card
	card.striker = bc.striker_index
	card.partner = bc.partner_index
	card.delivery_striker = bc.striker_index
	card.next_index = maxi(bc.striker_index, bc.partner_index) + 1
	card.next_over = (st.overs_completed + 1) * 6
	for ob in bc.get("out", []):
		var i: int = bc.xi.find(ob.name)
		if i >= 0:
			card.bat[i].out = true
			card.bat[i].appeared = true
			card.bat[i].r = ob.runs
			card.bat[i].b = ob.balls
	if bonus_mode == "survive":
		for i in range(card.names.size()):
			if i not in [card.striker, card.partner]:
				card.bat[i].out = true
				card.bat[i].appeared = true
		card.next_index = card.names.size()
	for cb in st.batters:
		var i: int = bc.xi.find(cb.name)
		if i >= 0:
			card.bat[i].appeared = true
			card.bat[i].r = cb.runs
			card.bat[i].b = cb.balls
	m.update_score_hud()
	m.flow.update_target_hud()
	if ui != null and ui.has_method("sync_scoreboard"):
		ui.sync_scoreboard(true)
	last_result = {}
	result_saved = false
	settled = false
	settle_t = -1.0
	print("[story] level %s: %d/%d after %d.0, target %d" % [
		level.id, m.runs, m.wickets, st.overs_completed, m.flow.chase_target])


func _play_defend() -> void:
	m.TOTAL_BALLS = 6
	m.TOTAL_WICKETS = 5
	m.meta.rules_preset = 2
	m.meta.trial_ball = false
	m.meta.retire_limit = 0
	m.meta.bounce_rule = 0
	m.rain_on = false
	m.force_calm_weather = true
	m.daily_on = false
	m.flow.chasing = false
	m.flow.chase_target = 0
	m.flow.super_over = false
	m.ball_kind = 0
	m.ball_look()
	last_result = {}
	result_saved = false
	settled = false
	settle_t = -1.0
	active = true
	m.bowl.start(BONUS_DEFEND_TARGET, "story_defend", BONUS_BATTERS, [BONUS_BOWLER])

func finish_defend() -> void:
	if active and bonus_mode == "defend":
		m.state = m.RESULT
		m.chase_ticker.visible = false

func is_active() -> bool:
	return active


func bowler_index(legal_before: int) -> int:
	if authentic_replay and is_simulated_over(legal_before): return _playing_bowlers.size() - 1
	return clampi(floori(legal_before / 6.0) - int(level.start.overs_completed), 0, _playing_bowlers.size() - 1)


func active_participants() -> Dictionary:
	if active and bonus_mode == "defend" and m.bowl.card != null:
		var defense_card: RefCounted = m.bowl.card
		var participants := {"bowler": defense_card.bowl_names[0]}
		if defense_card.striker >= 0 and defense_card.striker < defense_card.names.size() and not defense_card.bat[defense_card.striker].out:
			participants.striker = defense_card.names[defense_card.striker]
		if defense_card.partner >= 0 and defense_card.partner < defense_card.names.size() and not defense_card.bat[defense_card.partner].out:
			participants.partner = defense_card.names[defense_card.partner]
		return participants
	if not active or not m.match_card:
		return {}
	var card = m.match_card
	return {"striker": card.names[card.striker], "partner": card.names[card.partner],
		"bowler": _playing_bowlers[bowler_index(int(m.balls))]}


func abort() -> void:
	# public API for the UI owner (pause MENU and friends): leave a story
	# session without a result. Restores normal rules, records no outcome, and
	# does NOT call open_story_map - the caller decides where to go next.
	if not active:
		return
	print("[story] session aborted without result")
	_restore_rules()
	active = false
	authentic_replay = false
	settled = false
	level = {}
	entry = {}
	_hide_card()


func _restore_rules() -> void:
	if m.bowl != null and m.bowl.kind == "story_defend" and m.bowl.active:
		m.bowl.abort_if_stuck()
	cosmetics.restore()
	m.flow.chasing = false
	m.flow.chase_target = 0
	m.force_calm_weather = false
	if not snapshot.is_empty():
		m.TOTAL_BALLS = snapshot.balls
		m.TOTAL_WICKETS = snapshot.wickets
		m.meta.rules_preset = snapshot.rules_preset
		m.meta.trial_ball = snapshot.trial_ball
		m.flow.super_over = snapshot.super_over
		m.venue_i = snapshot.venue_i
		m.skyline_i = snapshot.skyline_i
		m.walls_on = snapshot.walls_on
		m.rain_on = snapshot.rain_on
		if m.wet_shine: m.wet_shine.visible = m.rain_on
		m.meta.retire_limit = snapshot.retire_limit
		m.meta.bounce_rule = snapshot.bounce_rule
		m.daily_on = snapshot.daily_on
		m.ball_kind = snapshot.ball_kind
		m.ball_look()
		m.set_time_of_day(snapshot.time_of_day)
		m.ambient_cycle = snapshot.ambient_cycle
		snapshot = {}


func _process(delta: float) -> void:
	if not active or settled:
		return
	# backstop: any route back to the lobby/title leaves the story session
	if m.state == m.FLOWMENU or m.state == m.TITLE:
		abort()
		return
	if m.state == m.RESULT:
		if settle_t < 0.0:
			settle_t = 0.0
		settle_t += delta
		if settle_t > 1.6:
			_settle()


func _settle() -> void:
	_show_match_credits(false)
	settled = true
	var st: Dictionary = level.start
	if not bonus_mode.is_empty():
		_settle_bonus()
		return
	var outcome := "loss"
	if m.runs >= st.target:
		outcome = "win"
	elif m.runs == st.target - 1:
		outcome = "tie"
	last_result = {"scenario_id": level.id, "outcome": outcome}
	if authentic_replay:
		_settle_authentic_replay(outcome)
		return
	last_result = {"scenario_id": level.id, "outcome": outcome,
		"completed_attempt": true, "attempt_pending": _attempt_pending, "retry": _attempt_retry,
		"legal_balls_spare": maxi(0, m.TOTAL_BALLS - m.balls)}
	card_title.text = {"win": "TARGET CHASED", "tie": "MATCH TIED", "loss": "FELL SHORT"}[outcome]
	card_sub.text = level.get("title", level.id) if historical else "Fictional exhibition | " + str(entry.stop)
	var you := "Your finish: %d/%d (%s)" % [m.runs, m.wickets, m.over_text(m.balls)]
	var real: String = "\n\nWhat really happened: " + str(level.historical.get("detail", "")) if historical else ""
	var passed := outcome == "win" or (outcome == "tie" and _tie_clears())
	var note := "Level cleared." if passed else ("Win in regulation to clear this level." if entry.get("chapter_id", "") == "odi-world-cup" else "Win the chase to clear this level.")
	if passed and level.get("id") == FINALE_ID:
		note = "Campaign complete. All 200 levels cleared."
	if is_simulated_over(int(m.balls)) and (m.balls > SIMULATED_FROM or m.match_card.figures[-1].r > 0 or m.match_card.figures[-1].w > 0):
		you += "\n50th over: simulated for gameplay."
	_result_detail = "%s\n%s%s" % [you, note, real]
	_result_unsaved = "%s\nResult not saved. Retry saving to keep your progress.%s" % [you, real]
	_save_result()
	_show_card()


func _settle_bonus() -> void:
	var defend := bonus_mode == "defend"
	var score: int = m.bowl.r_runs if defend else m.runs
	var wickets: int = m.bowl.r_wkts if defend else m.wickets
	var balls: int = m.bowl.r_balls if defend else m.balls
	var outcome := Objective.terminal(bonus_mode, score, wickets, balls, BONUS_DEFEND_TARGET if defend else 0, m.TOTAL_WICKETS, m.TOTAL_BALLS)
	if outcome not in ["win", "tie", "loss"]:
		settled = false
		return
	last_result = {"outcome": outcome, "mode": bonus_mode}
	card_title.text = ("TOTAL DEFENDED" if defend else "OVER SURVIVED") if outcome == "win" else ("MATCH TIED" if outcome == "tie" else ("TOTAL CHASED" if defend else "ALL OUT"))
	card_body.text = "%s: %d/%d (%s).\nNo campaign progress or coins changed." % ["Cloud Kestrels" if defend else "Sound Lanterns", score, wickets, m.over_text(balls)]
	_clear_buttons()
	btn_row.add_child(_mk_btn("RETRY", Color(0.45, 0.45, 0.50), _retry))
	btn_row.add_child(_mk_btn("CHALLENGES", Color(0.13, 0.62, 0.60), func(): _return({})))
	_show_card()

func _settle_authentic_replay(outcome: String) -> void:
	card_title.text = {"win":"TARGET CHASED", "tie":"REPLAY TIED", "loss":"FELL SHORT"}[outcome]
	card_sub.text = "Authentic ODI replay | Regulation finish"
	var note: String = "" if not is_simulated_over(int(m.balls)) or (m.balls == int(level.historical.finish.legal_balls) and m.match_card.figures[-1].r == 0 and m.match_card.figures[-1].w == 0) else "\nBowling after the recorded finish was simulated."
	card_body.text = "Your replay: %d/%d (%s).%s\n\nOfficial result: %s\nNo campaign progress or coins changed." % [m.runs, m.wickets, m.over_text(m.balls), note, level.historical.detail]
	_clear_buttons()
	btn_row.add_child(_mk_btn("RETRY", Color(0.45, 0.45, 0.50), _retry))
	btn_row.add_child(_mk_btn("BRACKET", Color(0.13, 0.62, 0.60), func(): _return({})))
	_show_card()

func is_authentic_replay() -> bool:
	return authentic_replay

func _save_result() -> void:
	if authentic_replay or not bonus_mode.is_empty() or result_saved or last_result.is_empty():
		return
	result_saved = ui != null and ui.has_method("record_story_result") and ui.record_story_result(last_result)
	_clear_buttons()
	if result_saved:
		var detail := _result_detail
		if ui.has_method("story_star_result"):
			var grade: Dictionary = ui.story_star_result(last_result)
			if not grade.is_empty():
				var award := "%d %s: %s" % [grade.stars, "star" if grade.stars == 1 else "stars", grade.reason]
				# Keep the reason above the historical recap even on small cards.
				var split := detail.find("\n\nWhat really happened:")
				if split < 0: split = detail.length()
				detail = detail.insert(split, "\n" + award)
		card_body.text = detail
		btn_row.add_child(_mk_btn("RETRY", Color(0.45, 0.45, 0.50), _retry))
		btn_row.add_child(_mk_btn("MAP", Color(0.13, 0.62, 0.60), func(): _return(last_result)))
	else:
		card_body.text = _result_unsaved
		btn_row.add_child(_mk_btn("RETRY SAVE", Color(0.13, 0.62, 0.60), _save_result))
		btn_row.add_child(_mk_btn("LEAVE UNSAVED", Color(0.45, 0.45, 0.50), func(): _return(last_result)))


func _retry() -> void:
	_hide_card()
	m.result_panel.visible = false
	_play(true)


func _return(result: Dictionary) -> void:
	_hide_card()
	active = false
	level = {}
	entry = {}
	# defensive restore; flow._apply_limits() also resets these on every
	# normal launch, so regular matches are never affected
	_restore_rules()
	if authentic_replay:
		authentic_replay = false
		ui.open_tournament_history()
		return
	if not bonus_mode.is_empty() and ui != null:
		bonus_mode = ""
		ui.open_tournament()
		return
	if ui != null and ui.has_method("open_story_map"):
		if result.is_empty():
			ui.open_story_map()
		else:
			ui.open_story_map(result, true)
	else:
		print("[story] map seam not present; result: " + str(result))
