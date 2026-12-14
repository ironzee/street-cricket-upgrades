extends SceneTree
## T20 regulation paths for Levels 136-138. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const KIN := "ned-ban-2024-kingstown"
const GEE := "ned-uae-2022-geelong"
const DEL := "sa-zim-2026-delhi"
const KAN := "sl-aus-2026-kandy"
const Campaign = preload("res://scripts/story/campaign_progress.gd")
var m: Node
var map: Control
var campaign: RefCounted
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func ck(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func press(text: String) -> bool:
	for node in m.story.btn_row.get_children():
		if node.text == text and not node.is_queued_for_deletion():
			node.pressed.emit()
			return true
	return false

func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--out="): continue
		for i in range(2): await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join(name + ".png"))

func deliver(runs: int, extra := "", wicket := false, dismissal := "wicket") -> void:
	m.cur_wide = extra == "W"
	m.running_extra = extra
	m.cur_noball = extra == "NB"
	m.trial_live = false
	m.contacted = runs in [4,6] and extra.is_empty()
	m.runs_started = runs in [1, 2, 3]
	m.match_card.delivery_striker = m.match_card.striker
	var note := dismissal if wicket else ("SIX" if m.contacted and runs == 6 else ("FOUR" if m.contacted and runs == 4 else ("runs" if runs else "dot")))
	m.end_ball(runs, wicket, note)
	m.running_extra = ""

func settle() -> void:
	for i in range(180):
		if m.story.settled: return
		if m.state == m.RESULT and m.story.settle_t > 0.0:
			m.story.settle_t = 1.61
		await process_frame

func select_level(id: String, chapter := T20) -> void:
	map._tabs[chapter].pressed.emit()
	var rows: Dictionary = map._cup_rows.get(chapter, {})
	ck(rows.has(id), "Chapter row exists: " + id)
	if rows.has(id): rows[id].pressed.emit()

func start_level(id: String, chapter := T20) -> void:
	select_level(id, chapter)
	ck(map._current == id and not map._action.disabled, "Unlocked tournament challenge: " + id)
	map._action.pressed.emit()
	ck(m.story.level.get("id") == id, "Fixture intro loaded: " + id)

func finish(id: String, result: String, score: int, wickets: int, balls: int, coins: int, history: String) -> void:
	await settle()
	var saved := Campaign.open_default()
	ck(m.story.result_saved and saved.last_outcome(id) == result and saved.is_cleared(id) == (result == "win") and m.runs == score and m.wickets == wickets and m.balls == balls and saved.coin_balance() == coins and not m.flow.super_over, "Saved exact %s and wallet after reload: %s" % [result, id])
	ck(history in m.story.card_body.text, "Historical finish kept separate: " + id)

func clear_stale_banner() -> void:
	if m.ui.banner_tw and m.ui.banner_tw.is_valid(): m.ui.banner_tw.kill()
	m.ui.banner.hide()
	if m.timing_tw and m.timing_tw.is_valid(): m.timing_tw.kill()
	m.hud_timing.modulate.a = 0.0
	if m.ui.oc_pill:
		m.ui.oc_t = 0.0
		m.ui.oc_pill.hide()
	if m.meta.toast:
		m.meta.toast_q.clear()
		m.meta.toast_busy = false
		m.meta.toast.hide()
		m.meta.toast.position.y = -60.0

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(campaign.route_length() >= 138 and campaign.level_number(KIN) == 136 and campaign.level_number(GEE) == 137 and campaign.level_number(DEL) == 138, "Stable route numbers 136-138")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 63 and odi_total >= 24 and (campaign.route_length() != 138 or (t20_total == 63 and odi_total == 24)), "Level 138 totals: TOUR 51, T20 63, ODI 24")
	for item in [[KIN,T20],[GEE,T20],[DEL,T20]]:
		select_level(item[0], item[1])
		ck(map._current == item[0] and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + item[0])
	for n in range(1,136):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 52839 and campaign.is_unlocked(KIN) and not campaign.is_unlocked(GEE) and not campaign.is_unlocked(DEL), "Level 135 opens only Kingstown")
	select_level(KAN)
	ck(map._current == KAN and not map._action.disabled and campaign.is_cleared(KAN) and not map._reward.visible, "Verified Kandy gate remains cleared")

	start_level(KIN)
	ck(map._city.tooltip_text == "Kingstown, St. Vincent and the Grenadines" and map._venue.text == "Arnos Vale Ground" and map._matchup.text == "Netherlands vs Bangladesh" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +690 coins", "Kingstown daylight map and reward")
	ck(press("PLAY"), "Kingstown launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 116 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 160 and m.story.active_participants() == {"striker":"Scott","partner":"Logan","bowler":"Mustafizur"}, "Kingstown exact 44-off-24 checkpoint and daylight scene")
	ck("Scott" in m.match_card.names and "Logan" in m.match_card.names and "Tim" in m.match_card.names and "Aryan" in m.match_card.names and "Taskin" in m.match_card.bowl_names, "Kingstown display names stay first-name only")
	deliver(0,"W")
	deliver(0,"",true,"caught")
	ck(m.wickets == 6 and m.match_card.bat[4].out and m.match_card.bat[4].r == 25 and m.story.active_participants().striker == "Tim", "Scott is caught after the 17th-over wide; Tim enters")
	for r in [0,0,0,0,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 117 and m.balls == 102 and m.story.active_participants() == {"striker":"Logan","partner":"Tim","bowler":"Rishad"}, "Mustafizur's 17th closes at 117/6")
	deliver(0,"",true,"caught and bowled")
	ck(m.wickets == 7 and m.match_card.bat[6].out and m.story.active_participants().striker == "Aryan", "Logan is caught and bowled by Rishad; Aryan enters")
	deliver(0)
	deliver(0)
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 123 and m.balls == 106 and m.match_card.bat[8].r == 6 and m.match_card.bat[8].six == 1, "Aryan's six lands in the 18th")
	await shot("story-136-kingstown-aryan-six-844")
	deliver(0)
	deliver(1)
	m.next_ball()
	ck(m.runs == 124 and m.balls == 108 and m.story.active_participants() == {"striker":"Aryan","partner":"Tim","bowler":"Mustafizur"}, "Rishad's 18th closes with Aryan facing the 19th")
	deliver(0)
	deliver(2)
	var aryan_before_lb: int = m.match_card.bat[8].r
	deliver(1,"LB")
	ck(m.runs == 127 and m.match_card.bat[8].r == aryan_before_lb and m.match_card.extras.LB == 1 and m.story.active_participants().striker == "Tim", "The 19th-over leg bye is team-only and changes strike")
	for r in [0,0,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 127 and m.balls == 114 and m.story.active_participants() == {"striker":"Aryan","partner":"Tim","bowler":"Taskin"}, "Mustafizur's 19th leaves Aryan facing Taskin")
	for r in [0,1,1,4,1]: deliver(r)
	deliver(0,"",true,"bowled")
	ck(m.runs == 134 and m.balls == 120 and m.wickets == 8 and m.match_card.bat[7].out and m.match_card.bat[7].r == 1 and m.match_card.figures[3].w == 1, "Taskin bowls Tim on the last ball in the actual 134/8")
	await finish(KIN,"loss",134,8,120,52839,"The Netherlands finished 134/8 in 20 overs. Bangladesh won by 25 runs, with Taskin bowling Tim on the last ball.")
	clear_stale_banner()
	await shot("story-136-kingstown-honest-loss-844")
	ck(not campaign.is_unlocked(GEE) and press("RETRY"), "Kingstown historical loss is unpaid; retry restarts the chase")
	for r in [6,6,6,6,6,6,6]: deliver(r)
	deliver(2)
	await finish(KIN,"win",160,5,104,53529,"The Netherlands finished 134/8 in 20 overs. Bangladesh won by 25 runs, with Taskin bowling Tim on the last ball.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Kingstown rewrite is explicit and retains Bangladesh's real 25-run win")
	clear_stale_banner()
	await shot("story-136-kingstown-alternate-win-844")
	ck(campaign.is_unlocked(GEE) and not campaign.is_unlocked(DEL) and press("MAP") and map._chapter == T20 and map._current == KIN and not map._reward.visible, "Kingstown alternate pays 690 and opens only Geelong")

	start_level(GEE)
	ck(map._city.tooltip_text == "Geelong, Australia" and map._venue.text == "GMHBA Stadium" and map._matchup.text == "Netherlands vs United Arab Emirates" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +695 coins", "Geelong night map and reward")
	ck(press("PLAY"), "Geelong launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 86 and m.wickets == 6 and m.balls == 96 and m.flow.chase_target == 112 and m.story.active_participants() == {"striker":"Scott","partner":"Tim","bowler":"Zawar"}, "Geelong exact 26-off-24 checkpoint")
	ck("Scott" in m.match_card.names and "Tim" in m.match_card.names and "Logan" in m.match_card.names and "Zawar" in m.match_card.bowl_names and "Zahoor" in m.match_card.bowl_names, "Geelong display names stay first-name only")
	deliver(1)
	deliver(2)
	deliver(2)
	deliver(1)
	var scott_before_lb: int = m.match_card.bat[5].r
	deliver(1,"LB")
	ck(m.runs == 93 and m.match_card.bat[5].r == scott_before_lb and m.match_card.extras.LB == 1 and m.story.active_participants().striker == "Tim", "Geelong's first team-only leg bye changes strike in the 17th")
	deliver(0)
	m.next_ball()
	ck(m.runs == 93 and m.balls == 102 and m.story.active_participants() == {"striker":"Scott","partner":"Tim","bowler":"Junaid"}, "Zawar's 17th closes at 93/6")
	for r in [1,1,1,2,1,3]: deliver(r)
	m.next_ball()
	ck(m.runs == 102 and m.balls == 108 and m.story.active_participants() == {"striker":"Scott","partner":"Tim","bowler":"Zahoor"}, "Junaid's 18th leaves Scott facing Zahoor")
	deliver(1)
	deliver(0)
	deliver(0,"",true,"bowled")
	ck(m.wickets == 7 and m.match_card.bat[7].out and m.match_card.bat[7].r == 15 and m.story.active_participants().striker == "Logan", "Zahoor bowls Tim at 19.3; Logan enters")
	clear_stale_banner()
	await shot("story-137-geelong-tim-bowled-844")
	deliver(1)
	scott_before_lb = m.match_card.bat[5].r
	deliver(1,"LB")
	ck(m.runs == 105 and m.match_card.bat[5].r == scott_before_lb and m.match_card.extras.LB == 2 and m.story.active_participants().striker == "Logan", "Geelong's second team-only leg bye changes strike in the 19th")
	deliver(1)
	m.next_ball()
	ck(m.runs == 106 and m.balls == 114 and m.story.active_participants() == {"striker":"Logan","partner":"Scott","bowler":"Zawar"}, "Zahoor's 19th leaves Logan facing the last over")
	for r in [1,1,1,2]: deliver(r)
	ck(m.runs == 111 and m.balls == 118 and m.story.active_participants().striker == "Scott", "Last-over singles and a two leave Scott one to win")
	clear_stale_banner()
	deliver(1)
	ck(m.runs == 112 and m.balls == 119 and m.match_card.bat[5].r == 16 and not m.match_card.bat[5].out and m.match_card.bat[8].r == 4 and not m.match_card.bat[8].out and m.match_card.bat[5].four == 0 and m.match_card.bat[5].six == 0 and m.match_card.bat[7].four == 0 and m.match_card.bat[7].six == 0 and m.match_card.bat[8].four == 0 and m.match_card.bat[8].six == 0, "Scott's winning single finishes a no-boundary chase: Scott 16 not out")
	await finish(GEE,"win",112,7,119,54224,"The Netherlands reached 112/7 in 19.5 overs and won by three wickets. Scott hit the winning single and finished on 16 not out.")
	clear_stale_banner()
	await shot("story-137-geelong-win-844")
	ck(campaign.is_unlocked(DEL) and press("MAP") and map._chapter == T20 and map._current == GEE and not map._reward.visible, "Geelong historical win pays 695 and opens Delhi")

	start_level(DEL)
	ck(map._city.tooltip_text == "Delhi, India" and map._venue.text == "Arun Jaitley Stadium" and map._matchup.text == "South Africa vs Zimbabwe" and map._lighting.text == "Rooftop lighting: Golden hour" and map._reward.text == "First clear: +700 coins", "Delhi golden-hour map and reward")
	ck(press("PLAY"), "Delhi launches")
	ck(m.tod_name == "golden" and m.TOTAL_BALLS == 120 and m.runs == 138 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 154 and m.story.active_participants() == {"striker":"George","partner":"Tristan","bowler":"Ryan"}, "Delhi exact 16-off-24 checkpoint under golden hour")
	ck("George" in m.match_card.names and "Tristan" in m.match_card.names and "Ryan" in m.match_card.bowl_names and "Blessing" in m.match_card.bowl_names, "Delhi display names stay first-name only")
	for r in [4,1,1,1]: deliver(r)
	deliver(0,"W")
	ck(m.match_card.extras.W == 1, "Ryan's wide in the 17th is team-only")
	for r in [0,1]: deliver(r)
	m.next_ball()
	ck(m.runs == 147 and m.balls == 102 and m.match_card.bat[6].r == 28 and m.match_card.bat[5].r == 17 and m.story.active_participants() == {"striker":"Tristan","partner":"George","bowler":"Blessing"}, "Ryan's 17th closes at 147/5")
	for r in [1,1,1,1]: deliver(r)
	deliver(0,"NB")
	ck(m.runs == 152 and m.balls == 106 and m.free_hit and m.story.active_participants() == {"striker":"Tristan","partner":"George","bowler":"Blessing"}, "Blessing's no-ball leaves two to win on a free hit")
	await shot("story-138-delhi-free-hit-844")
	deliver(2)
	ck(m.runs == 154 and m.balls == 107 and m.match_card.bat[5].r == 21 and not m.match_card.bat[5].out and m.match_card.bat[6].r == 30 and not m.match_card.bat[6].out, "Tristan's winning two leaves Tristan 21 not out and George 30 not out")
	await finish(DEL,"win",154,5,107,54924,"South Africa reached 154/5 in 17.5 overs and won by five wickets. Tristan took two off the free hit to win and finished on 21 not out, with George on 30 not out.")
	clear_stale_banner()
	await shot("story-138-delhi-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == DEL and ("T20 63/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Delhi pays 700 and returns to Map; T20 63 cleared")
	print("CHASE PATHS 136-138: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
