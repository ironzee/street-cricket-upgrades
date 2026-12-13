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
const MANIFEST = "res://story/manifest.json"

var m: Node = null
var ui: Node = null
var level: Dictionary = {}
var entry: Dictionary = {}
var snapshot := {}
var active := false
var historical := true
var settled := false
var settle_t := -1.0
var last_result: Dictionary = {}
var result_saved := false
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
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 96
	vb.add_child(scroll)
	card_body = Label.new()
	card_body.add_theme_font_size_override("font_size", 14)
	card_body.add_theme_color_override("font_color", Color(0.15, 0.08, 0.20))
	card_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(card_body)
	btn_row = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vb.add_child(btn_row)


func _layout_card() -> void:
	var vp := m.get_viewport().get_visible_rect().size
	panel.size = Vector2(minf(500.0, vp.x - 24.0), minf(320.0, vp.y - 24.0))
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


func start(scenario_id: String) -> bool:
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


func _tie_clears() -> bool:
	return entry.get("tie_clears", false) == true

func _show_intro() -> void:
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
	_clear_buttons()
	btn_row.add_child(_mk_btn("PLAY", Color(0.85, 0.50, 0.12), _play))
	btn_row.add_child(_mk_btn("BACK", Color(0.45, 0.45, 0.50), func(): _return({})))
	_show_card()


func _play() -> void:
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
	cosmetics.apply(m, ui.equipped_story_cosmetics() if ui != null and ui.has_method("equipped_story_cosmetics") else {})
	m.ball_look()
	m.trial_pending = false  # no first-time tutorial inside a historical chase
	var st: Dictionary = level.start
	m.runs = int(st.score)
	m.wickets = int(st.wickets)
	m.balls = int(st.overs_completed) * 6
	m.flow.chasing = true
	m.flow.chase_target = int(st.target)
	# real 11-name batting card: historical wickets-in-hand stay exact
	var bc: Dictionary = level.batting_card
	var bowlers: Array = level.remaining_bowlers.map(func(row): return row.name)
	m.match_card = MatchCard.new(bc.xi, bowlers)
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


func is_active() -> bool:
	return active


func bowler_index(legal_before: int) -> int:
	return clampi(floori(legal_before / 6.0) - int(level.start.overs_completed), 0, level.remaining_bowlers.size() - 1)


func active_participants() -> Dictionary:
	if not active or not m.match_card:
		return {}
	var card = m.match_card
	return {"striker": card.names[card.striker], "partner": card.names[card.partner],
		"bowler": level.remaining_bowlers[bowler_index(int(m.balls))].name}


func abort() -> void:
	# public API for the UI owner (pause MENU and friends): leave a story
	# session without a result. Restores normal rules, writes nothing, and
	# does NOT call open_story_map - the caller decides where to go next.
	if not active:
		return
	print("[story] session aborted without result")
	_restore_rules()
	active = false
	settled = false
	level = {}
	entry = {}
	_hide_card()


func _restore_rules() -> void:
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
	settled = true
	var st: Dictionary = level.start
	var outcome := "loss"
	if m.runs >= st.target:
		outcome = "win"
	elif m.runs == st.target - 1:
		outcome = "tie"
	last_result = {"scenario_id": level.id, "outcome": outcome}
	card_title.text = {"win": "TARGET CHASED", "tie": "MATCH TIED", "loss": "FELL SHORT"}[outcome]
	card_sub.text = level.get("title", level.id) if historical else "Fictional exhibition | " + str(entry.stop)
	var you := "Your finish: %d/%d (%s)" % [m.runs, m.wickets, m.over_text(m.balls)]
	var real: String = "\n\nWhat really happened: " + str(level.historical.get("detail", "")) if historical else ""
	var passed := outcome == "win" or (outcome == "tie" and _tie_clears())
	var note := "Level cleared." if passed else ("Win in regulation to clear this level." if entry.get("chapter_id", "") == "odi-world-cup" else "Win the chase to clear this level.")
	_result_detail = "%s\n%s%s" % [you, note, real]
	_result_unsaved = "%s\nResult not saved. Retry saving to keep your progress.%s" % [you, real]
	_save_result()
	_show_card()


func _save_result() -> void:
	if result_saved or last_result.is_empty():
		return
	result_saved = ui != null and ui.has_method("record_story_result") and ui.record_story_result(last_result)
	_clear_buttons()
	if result_saved:
		card_body.text = _result_detail
		btn_row.add_child(_mk_btn("RETRY", Color(0.45, 0.45, 0.50), _retry))
		btn_row.add_child(_mk_btn("MAP", Color(0.13, 0.62, 0.60), func(): _return(last_result)))
	else:
		card_body.text = _result_unsaved
		btn_row.add_child(_mk_btn("RETRY SAVE", Color(0.13, 0.62, 0.60), _save_result))
		btn_row.add_child(_mk_btn("LEAVE UNSAVED", Color(0.45, 0.45, 0.50), func(): _return(last_result)))


func _retry() -> void:
	_hide_card()
	m.result_panel.visible = false
	_play()


func _return(result: Dictionary) -> void:
	_hide_card()
	active = false
	level = {}
	entry = {}
	# defensive restore; flow._apply_limits() also resets these on every
	# normal launch, so regular matches are never affected
	_restore_rules()
	if ui != null and ui.has_method("open_story_map"):
		if result.is_empty():
			ui.open_story_map()
		else:
			ui.open_story_map(result, true)
	else:
		print("[story] map seam not present; result: " + str(result))
