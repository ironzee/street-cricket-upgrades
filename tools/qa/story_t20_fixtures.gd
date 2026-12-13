extends SceneTree

const IDS := ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"]
var m: Node
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func finish(score: int, added: int) -> void:
	m.runs = score
	m.balls = 119
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.end_ball(added, false, "single" if added else "dot")
	for _i in range(150):
		if m.story.settled: return
		await process_frame

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	var c = m.ui.story_map._campaign
	var first = IDS[0]
	check(not c.is_unlocked(first) and not c.record_result({"scenario_id":first,"outcome":"win"}), "World Cup progress is unavailable before Seattle")
	for earlier in c.chapter_levels("us-tour"):
		if earlier.campaign_level < 8:
			c.record_result({"scenario_id":earlier.id,"outcome":"win"})
	check(c.coin_balance() == 965 and c.is_unlocked(first) and not c.is_unlocked(IDS[1]), "Seattle clear unlocks only the first World Cup chase")
	var inputs := [
		[108,6,116,"NEP","dusk",{"striker":"Gulsan","partner":"Sompal","bowler":"Ottneil"},"114/7",161],
		[161,6,177,"SA","night",{"striker":"David","partner":"Keshav","bowler":"Hardik"},"169/8",166],
		[137,6,156,"WI","golden",{"striker":"Carlos","partner":"Marlon","bowler":"Ben"},"four consecutive sixes",176],
	]
	var expected := 965
	for i in range(IDS.size()):
		var id = IDS[i]
		var f = inputs[i]
		check(c.is_unlocked(id) and c.first_clear_coins(id) == f[7] and m.story.start(id), "T20 fixture is available at the intended campaign number " + str(i+8))
		m.story.btn_row.get_child(0).pressed.emit()
		await process_frame
		check(m.runs == f[0] and m.wickets == f[1] and m.balls == 114 and m.flow.chase_target == f[2] and m.ui.s_team.text == f[3] and m.TOTAL_BALLS == 120, "Exact chase state and real team HUD: " + id)
		check(m.story.active_participants() == f[5] and m.tod_name == f[4], "Verified active roles and authored rooftop lighting: " + id)
		if i == 0:
			await finish(f[2]-1, 0)
			check(m.story.last_result.outcome == "tie" and c.coin_balance() == expected and not c.is_unlocked(IDS[1]), "Nepal tie is not a clear and grants no coins")
			m.story.btn_row.get_child(0).pressed.emit()
			await process_frame
		await finish(f[2]-1, 1)
		expected += f[7]
		check(m.story.result_saved and c.coin_balance() == expected and c.is_cleared(id), "Win pays exactly once at actual settlement: " + id)
		check(f[6] in m.story.card_body.text and "What really happened" in m.story.card_body.text, "The actual finish stays separate from the player's result: " + id)
		m.story.btn_row.get_child(1).pressed.emit()
		await process_frame
	check(c.coin_balance() == 1468, "All ten first clears total 1468 coins")
	print("STORY T20 FIXTURES: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
