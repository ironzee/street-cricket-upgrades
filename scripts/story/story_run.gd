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
const MANIFEST = "res://story/manifest.json"

var m: Node = null
var ui: Node = null
var level: Dictionary = {}
var active := false
var settled := false
var settle_t := -1.0
var last_result: Dictionary = {}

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
	panel.position = Vector2(187, 56)
	panel.size = Vector2(480, 380)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.94, 0.84, 0.98)
	sb.set_corner_radius_all(14)
	sb.border_color = Color(0.13, 0.62, 0.60)
	sb.set_border_width_all(3)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	card_title = Label.new()
	card_title.add_theme_font_size_override("font_size", 26)
	card_title.add_theme_color_override("font_color", Color(0.10, 0.35, 0.33))
	card_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(card_title)
	card_sub = Label.new()
	card_sub.add_theme_font_size_override("font_size", 14)
	card_sub.add_theme_color_override("font_color", Color(0.30, 0.25, 0.35))
	card_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(card_sub)
	card_body = Label.new()
	card_body.add_theme_font_size_override("font_size", 16)
	card_body.add_theme_color_override("font_color", Color(0.15, 0.08, 0.20))
	card_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(card_body)
	btn_row = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vb.add_child(btn_row)


func hook(ui_node: Node) -> void:
	ui = ui_node
	if ui != null and ui.has_signal("story_launch") and not ui.story_launch.is_connected(start):
		ui.story_launch.connect(start)


func _mk_btn(text: String, col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(180, 44)
	b.add_theme_font_size_override("font_size", 20)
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
		c.queue_free()


func level_path(scenario_id: String) -> String:
	var txt := FileAccess.get_file_as_string(MANIFEST)
	var man = JSON.parse_string(txt)
	if typeof(man) != TYPE_DICTIONARY:
		return ""
	for chap in man.get("chapters", []):
		for lvl in chap.get("levels", []):
			if lvl.get("id", "") == scenario_id:
				return "res://story/levels/%s/%s.json" % [chap.get("id", ""), scenario_id]
	return ""


func start(scenario_id: String) -> bool:
	var p := level_path(scenario_id)
	if p.is_empty() or not FileAccess.file_exists(p):
		print("[story] unknown scenario: " + scenario_id)
		_return({})
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(data) != TYPE_DICTIONARY:
		_return({})
		return false
	level = data
	_show_intro()
	return true


func _show_intro() -> void:
	var st: Dictionary = level.start
	var wk_left: int = level.batting_card.xi.size() - 1 - st.wickets
	card_title.text = level.get("title", level.id)
	card_sub.text = "%s, %s  -  %s  -  %s, %s" % [
		level.stop.venue, level.stop.city, level.match.date, level.match.event, level.match.stage]
	card_body.text = "%s are %d/%d after %d overs, chasing %d.\nNeed %d off %d balls with %d wickets in hand.\n\n%s\n\nWin or tie to clear this stop." % [
		st.batting_team, st.score, st.wickets, st.overs_completed, st.target,
		level.rules.need_to_win, level.rules.legal_balls, wk_left,
		level.historical.get("detail", "")]
	_clear_buttons()
	btn_row.add_child(_mk_btn("PLAY", Color(0.85, 0.50, 0.12), _play))
	btn_row.add_child(_mk_btn("BACK", Color(0.45, 0.45, 0.50), func(): _return({})))
	_show_card()


func _play() -> void:
	_hide_card()
	m.flow.mode = "match"
	m.flow.force_defaults(true)
	m.TOTAL_BALLS = 120
	m.TOTAL_WICKETS = 10
	m.begin_innings()
	var st: Dictionary = level.start
	m.runs = st.score
	m.wickets = st.wickets
	m.balls = st.overs_completed * 6
	m.flow.chasing = true
	m.flow.chase_target = st.target
	# real 11-name batting card: historical wickets-in-hand stay exact
	var bc: Dictionary = level.batting_card
	m.match_card = MatchCard.new(bc.xi, level.bowling_xi)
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
	active = true
	settled = false
	settle_t = -1.0
	print("[story] level %s: %d/%d after %d.0, target %d" % [
		level.id, m.runs, m.wickets, st.overs_completed, m.flow.chase_target])


func _process(delta: float) -> void:
	if not active or settled:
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
	card_title.text = {"win": "HISTORY MATCHED", "tie": "TIED - JUST LIKE THE REAL GAME", "loss": "FELL SHORT"}[outcome]
	card_sub.text = level.get("title", level.id)
	var you := "You: %d/%d off %s" % [m.runs, m.wickets, m.over_text(m.balls)]
	var real: String = level.historical.get("detail", "")
	var note := ""
	match outcome:
		"win":
			note = "Target chased. The real side could not do it in regulation - they needed the Super Over."
			if level.historical.get("outcome") == "loss":
				note = "You rewrote history: the real side lost this one."
		"tie":
			note = "Exactly the real result. Level cleared."
		"loss":
			note = "The target survived. Retry to change it."
	card_body.text = "%s\n%s\n\n%s\n\n%s" % [you, note, real, "Real history: " + level.historical.get("outcome", "?")]
	_clear_buttons()
	btn_row.add_child(_mk_btn("RETRY", Color(0.45, 0.45, 0.50), _retry))
	btn_row.add_child(_mk_btn("MAP", Color(0.13, 0.62, 0.60), func(): _return(last_result)))
	_show_card()


func _retry() -> void:
	_hide_card()
	m.result_panel.visible = false
	_play()


func _return(result: Dictionary) -> void:
	_hide_card()
	active = false
	level = {}
	# defensive restore; flow._apply_limits() also resets these on every
	# normal launch, so regular matches are never affected
	m.TOTAL_WICKETS = 5
	m.TOTAL_BALLS = 12
	m.flow.chasing = false
	if ui != null and ui.has_method("open_story_map"):
		ui.open_story_map(result)
	else:
		print("[story] map seam not present; result: " + str(result))
