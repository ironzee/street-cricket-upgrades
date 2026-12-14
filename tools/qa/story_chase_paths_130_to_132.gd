extends SceneTree
## T20 regulation paths for Levels 130-132. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const ALA := "oma-ban-2021-al-amarat"
const SHJ := "pak-nz-2021-sharjah"
const DXB := "aus-nz-2021-dubai-final"
const GRO := "eng-wi-2024-gros-islet"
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

func over(sequence: Array) -> void:
	for item in sequence:
		if item is Array: deliver(item[0], item[1], item.size() > 2, item[2] if item.size() > 2 else "wicket")
		else: deliver(item)
	m.next_ball()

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
	ck(campaign.route_length() >= 132 and campaign.level_number(ALA) == 130 and campaign.level_number(SHJ) == 131 and campaign.level_number(DXB) == 132, "Stable route numbers 130-132")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 57 and odi_total >= 24 and (campaign.route_length() != 132 or (t20_total == 57 and odi_total == 24)), "Level 132 totals: TOUR 51, T20 57, ODI 24")
	for item in [[ALA,T20],[SHJ,T20],[DXB,T20]]:
		select_level(item[0], item[1])
		ck(map._current == item[0] and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + item[0])
	for n in range(1,130):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 48804 and campaign.is_unlocked(ALA) and not campaign.is_unlocked(SHJ) and not campaign.is_unlocked(DXB), "Level 129 opens only Al Amarat")
	select_level(GRO)
	ck(map._current == GRO and not map._action.disabled and campaign.is_cleared(GRO) and not map._reward.visible, "Verified Gros Islet gate remains cleared")

	start_level(ALA)
	ck(map._city.tooltip_text == "Al Amarat, Oman" and map._venue.text == "Al Amerat Cricket Ground" and map._matchup.text == "Oman vs Bangladesh" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +660 coins", "Al Amarat night map and reward")
	ck(press("PLAY"), "Al Amarat launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 104 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 154 and m.story.active_participants() == {"striker":"Naseem","partner":"Ayaan","bowler":"Shakib"}, "Al Amarat exact 50-off-24 checkpoint")
	ck("Naseem" in m.match_card.names and "Ayaan" in m.match_card.names and "Kaleemullah" in m.match_card.names, "Al Amarat display names stay first-name only")
	deliver(0)
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 6 and m.match_card.bat[4].out and m.story.active_participants().striker == "Kaleemullah", "Ayaan is caught at 17.3 before the scorebook correction")
	m.match_card.swap()
	ck(m.story.active_participants() == {"striker":"Naseem","partner":"Kaleemullah","bowler":"Shakib"}, "Crossed-ends scorebook restored: Naseem faces, Kaleemullah at the other end")
	clear_stale_banner()
	await shot("story-130-al-amarat-crossed-ends-844")
	deliver(0,"",true,"caught")
	ck(m.wickets == 7 and m.match_card.bat[6].out and m.story.active_participants().striker == "Nadeem", "Naseem is caught next ball; Nadeem enters")
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 107 and m.balls == 102 and m.story.active_participants() == {"striker":"Kaleemullah","partner":"Nadeem","bowler":"Mustafizur"}, "Shakib's 17th closes at 107/7")
	deliver(0,"W")
	deliver(4)
	deliver(0)
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.wickets == 8 and m.match_card.bat[7].out and m.story.active_participants().striker == "Fayyaz", "Kaleemullah is caught after the wide and four in the 18th")
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.wickets == 9 and m.match_card.bat[9].out and m.story.active_participants().striker == "Bilal", "Fayyaz is caught on the last ball of the 18th")
	m.next_ball()
	ck(m.runs == 112 and m.balls == 108 and m.story.active_participants() == {"striker":"Nadeem","partner":"Bilal","bowler":"Mohammad"}, "Mustafizur's 18th closes at 112/9")
	for r in [2,0,0,0,1,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 115 and m.balls == 114 and m.story.active_participants() == {"striker":"Nadeem","partner":"Bilal","bowler":"Mustafizur"}, "Mohammad's 19th leaves Nadeem facing the 20th")
	deliver(0,"W")
	deliver(4)
	deliver(0)
	deliver(0)
	deliver(0,"W")
	deliver(0)
	deliver(6)
	deliver(0)
	ck(m.runs == 127 and m.balls == 120 and m.match_card.bat[8].r == 14 and not m.match_card.bat[8].out, "Nadeem finishes 14 not out in the actual 127/9")
	await finish(ALA,"loss",127,9,120,48804,"Oman finished 127/9 in 20 overs. Bangladesh won by 26 runs.")
	clear_stale_banner()
	await shot("story-130-al-amarat-honest-loss-844")
	ck(not campaign.is_unlocked(SHJ) and press("RETRY"), "Al Amarat historical loss is unpaid; retry restarts the chase")
	for r in [6,6,6,6,6,6,6,6]: deliver(r)
	deliver(2)
	await finish(ALA,"win",154,5,105,49464,"Oman finished 127/9 in 20 overs. Bangladesh won by 26 runs.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Al Amarat rewrite is explicit and retains Bangladesh's real 26-run win")
	clear_stale_banner()
	await shot("story-130-al-amarat-alternate-win-844")
	ck(campaign.is_unlocked(SHJ) and not campaign.is_unlocked(DXB) and press("MAP") and map._chapter == T20 and map._current == ALA and not map._reward.visible, "Al Amarat alternate pays 660 and opens only Sharjah")

	start_level(SHJ)
	ck(map._city.tooltip_text == "Sharjah, United Arab Emirates" and map._venue.text == "Sharjah Cricket Stadium" and map._matchup.text == "Pakistan vs New Zealand" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +665 coins", "Sharjah night map and reward")
	ck(press("PLAY"), "Sharjah launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 98 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 135 and m.story.active_participants() == {"striker":"Shoaib","partner":"Asif","bowler":"Tim"}, "Sharjah exact 37-off-24 checkpoint")
	ck("Shoaib" in m.match_card.names and "Asif" in m.match_card.names and "Tim" in m.match_card.bowl_names and "Mitchell" in m.match_card.bowl_names and "Trent" in m.match_card.bowl_names, "Sharjah display names stay first-name only")
	deliver(1)
	deliver(6)
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 111 and m.balls == 99 and m.match_card.bat[6].r == 17 and m.match_card.bat[6].six == 2, "Asif's consecutive sixes land in the 17th")
	await shot("story-131-sharjah-asif-sixes-844")
	for r in [0,0,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 111 and m.balls == 102 and m.story.active_participants() == {"striker":"Shoaib","partner":"Asif","bowler":"Mitchell"}, "Tim's 17th closes at 111/5")
	for r in [4,2,6,1,2,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 126 and m.balls == 108 and m.match_card.bat[4].r == 25 and m.match_card.bat[6].r == 19 and m.story.active_participants() == {"striker":"Shoaib","partner":"Asif","bowler":"Trent"}, "Shoaib's four and six close Mitchell's 18th")
	deliver(1)
	deliver(0)
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 133 and m.match_card.bat[6].r == 25, "Asif's third six leaves two to win")
	deliver(2)
	ck(m.runs == 135 and m.balls == 112 and m.match_card.bat[6].r == 27 and not m.match_card.bat[6].out and m.match_card.bat[4].r == 26 and not m.match_card.bat[4].out, "Asif's winning two leaves Asif 27 not out and Shoaib 26 not out")
	await finish(SHJ,"win",135,5,112,50129,"Pakistan reached 135/5 in 18.4 overs and won by five wickets. Asif hit three sixes in the last three overs and finished on 27 not out, with Shoaib on 26 not out.")
	clear_stale_banner()
	await shot("story-131-sharjah-win-844")
	ck(campaign.is_unlocked(DXB) and press("MAP") and map._chapter == T20 and map._current == SHJ and not map._reward.visible, "Sharjah historical win pays 665 and opens Dubai")

	start_level(DXB)
	ck(map._city.tooltip_text == "Dubai, UAE" and map._venue.text == "Dubai International Cricket Stadium" and map._matchup.text == "Australia vs New Zealand" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +670 coins", "Dubai final night map and reward")
	ck(press("PLAY"), "Dubai final launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 149 and m.wickets == 2 and m.balls == 96 and m.flow.chase_target == 173 and m.story.active_participants() == {"striker":"Mitchell","partner":"Glenn","bowler":"Trent"}, "Dubai final exact 24-off-24 checkpoint")
	ck("Mitchell" in m.match_card.names and "Glenn" in m.match_card.names and "Tim" in m.match_card.bowl_names and "Trent" in m.match_card.bowl_names, "Dubai display names stay first-name only")
	for r in [2,4,1,0]: deliver(r)
	deliver(0,"W")
	for r in [1,1]: deliver(r)
	m.next_ball()
	ck(m.runs == 159 and m.balls == 102 and m.story.active_participants() == {"striker":"Mitchell","partner":"Glenn","bowler":"Adam"}, "Trent's 17th closes at 159/2")
	for r in [0,1,0,0,1,1]: deliver(r)
	m.next_ball()
	ck(m.runs == 162 and m.balls == 108 and m.story.active_participants() == {"striker":"Mitchell","partner":"Glenn","bowler":"Tim"}, "Adam's 18th leaves Tim the 19th")
	for r in [4,1,1,1]: deliver(r)
	ck(m.runs == 169 and m.balls == 112 and m.match_card.bat[2].r == 77 and m.match_card.bat[3].r == 24 and m.story.active_participants() == {"striker":"Glenn","partner":"Mitchell","bowler":"Tim"}, "Glenn faces the 19.5 winning hit with Mitchell on 77")
	clear_stale_banner()
	await shot("story-132-dubai-winning-hit-setup-844")
	deliver(4)
	ck(m.runs == 173 and m.balls == 113 and m.match_card.bat[2].r == 77 and not m.match_card.bat[2].out and m.match_card.bat[3].r == 28 and not m.match_card.bat[3].out, "Glenn's four wins the final; Mitchell 77 not out and Glenn 28 not out")
	await finish(DXB,"win",173,2,113,50799,"Australia reached 173/2 in 18.5 overs and won its first Men’s T20 World Cup by eight wickets. Mitchell finished 77 not out, and Glenn hit the winning four to finish 28 not out.")
	clear_stale_banner()
	await shot("story-132-dubai-title-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == DXB and ("T20 57/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Dubai pays 670 and returns to Map; T20 57 cleared")
	print("CHASE PATHS 130-132: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
