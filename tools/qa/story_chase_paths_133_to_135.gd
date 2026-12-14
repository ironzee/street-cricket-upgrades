extends SceneTree
## T20 regulation paths for Levels 133-135. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const NAS := "ire-can-2024-nassau"
const HOB := "ire-sco-2022-hobart"
const KAN := "sl-aus-2026-kandy"
const DXB := "aus-nz-2021-dubai-final"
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
	ck(campaign.route_length() >= 135 and campaign.level_number(NAS) == 133 and campaign.level_number(HOB) == 134 and campaign.level_number(KAN) == 135, "Stable route numbers 133-135")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 60 and odi_total >= 24 and (campaign.route_length() != 135 or (t20_total == 60 and odi_total == 24)), "Level 135 totals: TOUR 51, T20 60, ODI 24")
	for item in [[NAS,T20],[HOB,T20],[KAN,T20]]:
		select_level(item[0], item[1])
		ck(map._current == item[0] and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + item[0])
	for n in range(1,133):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 50799 and campaign.is_unlocked(NAS) and not campaign.is_unlocked(HOB) and not campaign.is_unlocked(KAN), "Level 132 opens only New York")
	select_level(DXB)
	ck(map._current == DXB and not map._action.disabled and campaign.is_cleared(DXB) and not map._reward.visible, "Verified Dubai gate remains cleared")

	start_level(NAS)
	ck(map._city.tooltip_text == "New York, NY" and map._venue.text == "Nassau County International Cricket Stadium" and map._matchup.text == "Ireland vs Canada" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +675 coins", "New York daylight map and reward")
	ck(press("PLAY"), "New York launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 88 and m.wickets == 6 and m.balls == 96 and m.flow.chase_target == 138 and m.story.active_participants() == {"striker":"Mark","partner":"George","bowler":"Kaleem"}, "New York exact 50-off-24 checkpoint and daylight scene")
	ck("Mark" in m.match_card.names and "George" in m.match_card.names and "Barry" in m.match_card.names and "Kaleem" in m.match_card.bowl_names and "Dilon" in m.match_card.bowl_names and "Jeremy" in m.match_card.bowl_names, "New York display names stay first-name only")
	deliver(1)
	deliver(1)
	deliver(4)
	deliver(2)
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 102 and m.balls == 101 and m.match_card.bat[7].r == 21 and m.match_card.bat[7].four == 1 and m.match_card.bat[7].six == 1, "Mark's four and six land in the 17th")
	clear_stale_banner()
	await shot("story-133-new-york-mark-six-844")
	deliver(0)
	m.next_ball()
	ck(m.runs == 102 and m.balls == 102 and m.story.active_participants() == {"striker":"George","partner":"Mark","bowler":"Dilon"}, "Kaleem's 17th closes at 102/6")
	for r in [0,4,1,0,3,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 110 and m.balls == 108 and m.match_card.bat[7].r == 24 and m.story.active_participants() == {"striker":"Mark","partner":"George","bowler":"Kaleem"}, "Dilon's 18th leaves Mark facing the 19th")
	for r in [1,1,4,0,4,1]: deliver(r)
	m.next_ball()
	ck(m.runs == 121 and m.balls == 114 and m.match_card.bat[7].r == 34 and m.story.active_participants() == {"striker":"Mark","partner":"George","bowler":"Jeremy"}, "Mark reaches 34 before Jeremy's last over")
	deliver(0)
	deliver(0,"",true,"caught and bowled")
	ck(m.wickets == 7 and m.match_card.bat[7].out and m.match_card.bat[7].r == 34 and m.story.active_participants().striker == "Barry", "Jeremy catches and bowls Mark for 34 at 20.2; Barry enters")
	deliver(2)
	deliver(0)
	var barry_before: int = m.match_card.bat[8].r
	deliver(1,"B")
	ck(m.runs == 124 and m.match_card.bat[8].r == barry_before and m.match_card.extras.B == 1 and m.story.active_participants().striker == "George", "The last-over bye is team-only and changes strike")
	deliver(1)
	ck(m.runs == 125 and m.balls == 120 and m.match_card.bat[5].r == 30 and not m.match_card.bat[5].out and m.match_card.bat[8].r == 2 and not m.match_card.bat[8].out, "Ireland finishes the actual 125/7")
	await finish(NAS,"loss",125,7,120,50799,"Ireland finished 125/7 in 20 overs. Canada won by 12 runs. Jeremy caught and bowled Mark for 34 in the last over.")
	clear_stale_banner()
	await shot("story-133-new-york-honest-loss-844")
	ck(not campaign.is_unlocked(HOB) and press("RETRY"), "New York historical loss is unpaid; retry restarts the chase")
	for r in [6,6,6,6,6,6,6,6]: deliver(r)
	deliver(2)
	await finish(NAS,"win",138,6,105,51474,"Ireland finished 125/7 in 20 overs. Canada won by 12 runs. Jeremy caught and bowled Mark for 34 in the last over.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "New York rewrite is explicit and retains Canada's real 12-run win")
	clear_stale_banner()
	await shot("story-133-new-york-alternate-win-844")
	ck(campaign.is_unlocked(HOB) and not campaign.is_unlocked(KAN) and press("MAP") and map._chapter == T20 and map._current == NAS and not map._reward.visible, "New York alternate pays 675 and opens only Hobart")

	start_level(HOB)
	ck(map._city.tooltip_text == "Hobart, Australia" and map._venue.text == "Bellerive Oval" and map._matchup.text == "Ireland vs Scotland" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +680 coins", "Hobart daylight map and reward")
	ck(press("PLAY"), "Hobart launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 142 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 177 and m.story.active_participants() == {"striker":"George","partner":"Curtis","bowler":"Mark"}, "Hobart exact 35-off-24 checkpoint and daylight scene")
	ck("George" in m.match_card.names and "Curtis" in m.match_card.names and "Mark" in m.match_card.bowl_names and "Safyaan" in m.match_card.bowl_names and "Josh" in m.match_card.bowl_names, "Hobart display names stay first-name only")
	deliver(0)
	deliver(1)
	deliver(0)
	var george_before: int = m.match_card.bat[5].r
	var curtis_before: int = m.match_card.bat[4].r
	deliver(1,"B")
	ck(m.match_card.bat[5].r == george_before and m.match_card.bat[4].r == curtis_before and m.match_card.extras.B == 1 and m.story.active_participants().striker == "George", "The 17th-over bye is team-only and changes strike")
	deliver(1,"W")
	ck(m.match_card.bat[5].r == george_before and m.match_card.bat[4].r == curtis_before and m.match_card.extras.W == 2 and m.story.active_participants().striker == "Curtis", "The two wides add no batter run and change strike without a legal ball")
	deliver(4)
	deliver(3)
	m.next_ball()
	ck(m.runs == 153 and m.balls == 102 and m.match_card.bat[4].r == 49 and m.match_card.bat[5].r == 35 and m.story.active_participants() == {"striker":"Curtis","partner":"George","bowler":"Safyaan"}, "Hobart's 17th closes with Curtis 49 and Safyaan next")
	deliver(2)
	ck(m.runs == 155 and m.match_card.bat[4].r == 51, "Curtis passes 50 on the first ball of the 18th")
	clear_stale_banner()
	await shot("story-134-hobart-curtis-fifty-844")
	for r in [1,1,2,2,4]: deliver(r)
	m.next_ball()
	ck(m.runs == 165 and m.balls == 108 and m.match_card.bat[4].r == 60 and m.match_card.bat[5].r == 36 and m.story.active_participants() == {"striker":"George","partner":"Curtis","bowler":"Josh"}, "Safyaan's 18th leaves George facing the 19th")
	for r in [0,2,1]: deliver(r)
	ck(m.story.active_participants().striker == "Curtis", "George's single puts Curtis on strike for the finish")
	for r in [4,4]: deliver(r)
	clear_stale_banner()
	deliver(4)
	ck(m.runs == 180 and m.balls == 114 and m.match_card.bat[4].r == 72 and not m.match_card.bat[4].out and m.match_card.bat[5].r == 39 and not m.match_card.bat[5].out, "Curtis finishes with three straight fours: 72 not out, George 39 not out")
	await finish(HOB,"win",180,4,114,52154,"Ireland reached 180/4 in 19 overs and won by six wickets. Curtis hit three straight fours to finish on 72 not out, with George on 39 not out.")
	clear_stale_banner()
	await shot("story-134-hobart-win-844")
	ck(campaign.is_unlocked(KAN) and press("MAP") and map._chapter == T20 and map._current == HOB and not map._reward.visible, "Hobart historical win pays 680 and opens Kandy")

	start_level(KAN)
	ck(map._city.tooltip_text == "Kandy, Sri Lanka" and map._venue.text == "Pallekele International Cricket Stadium" and map._matchup.text == "Sri Lanka vs Australia" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +685 coins", "Kandy night map and reward")
	ck(press("PLAY"), "Kandy launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 151 and m.wickets == 2 and m.balls == 96 and m.flow.chase_target == 182 and m.story.active_participants() == {"striker":"Pathum","partner":"Pavan","bowler":"Nathan"}, "Kandy exact 31-off-24 checkpoint")
	ck("Pathum" in m.match_card.names and "Pavan" in m.match_card.names and "Nathan" in m.match_card.bowl_names and "Adam" in m.match_card.bowl_names, "Kandy display names stay first-name only")
	deliver(1)
	deliver(1)
	deliver(2)
	deliver(6)
	var pathum_before_wide: int = m.match_card.bat[0].r
	deliver(0,"W")
	ck(m.match_card.bat[0].r == pathum_before_wide and m.match_card.extras.W == 1, "The wide between Pathum's sixes is team-only")
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 168 and m.balls == 101 and m.match_card.bat[0].r == 88 and m.match_card.bat[0].six == 2, "Pathum's second six lands around the wide")
	await shot("story-135-kandy-pathum-sixes-844")
	deliver(1)
	m.next_ball()
	ck(m.runs == 169 and m.balls == 102 and m.match_card.bat[0].r == 89 and m.story.active_participants() == {"striker":"Pathum","partner":"Pavan","bowler":"Adam"}, "Nathan's 17th closes with Pathum facing Adam")
	deliver(4)
	deliver(0)
	deliver(4)
	deliver(2)
	deliver(1)
	ck(m.runs == 180 and m.balls == 107 and m.match_card.bat[0].r == 100 and m.match_card.bat[0].b == 52 and not m.match_card.bat[0].out and m.story.active_participants().striker == "Pavan", "Pathum's single reaches 100 not out off 52 and puts Pavan on strike")
	clear_stale_banner()
	await shot("story-135-kandy-pathum-hundred-844")
	deliver(4)
	ck(m.runs == 184 and m.balls == 108 and m.match_card.bat[0].r == 100 and not m.match_card.bat[0].out and m.match_card.bat[3].r == 28 and not m.match_card.bat[3].out, "Pavan's winning four leaves Pathum 100 not out and Pavan 28 not out")
	await finish(KAN,"win",184,2,108,52839,"Sri Lanka reached 184/2 in 18 overs and won by eight wickets. Pathum reached 100 not out off 52 balls and Pavan hit the winning four to finish 28 not out.")
	clear_stale_banner()
	await shot("story-135-kandy-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == KAN and ("T20 60/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Kandy pays 685 and returns to Map; T20 60 cleared")
	print("CHASE PATHS 133-135: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
