extends SceneTree
var m
var failures := 0
func _initialize():
	call_deferred("run")

func check(ok: bool, label: String):
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func deliver(wicket := false):
	m.next_ball()
	m.match_card.delivery_striker = m.match_card.striker
	m.cur_wide = false
	m.cur_noball = false
	m.contacted = false
	m.end_ball(0, wicket, "bowled" if wicket else "dot")

func launch(cap: int):
	m.flow.set_wicket_limit(cap)
	m.flow.overs_i = 3
	m.flow.force_defaults(true)
	m.flow.launch_match()

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not "--frames" in OS.get_cmdline_user_args(): return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/downloads/" + name + ".png")

func run():
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.set_process(false)
	m.meta.stats.matches = 1
	m.meta.pick_rules(0, false)
	check(m.flow.wkts == 5 and m.ui.wk_pill.text == "6 BATTERS", "Fresh regular lobby advertises the complete six-batter order")
	m.ui.goto("lobby")
	await capture("regular-six-batters-lobby")
	m.ui.goto("")
	launch(3)
	check(m.flow.lbl_wkts.text == "3 WICKETS" and m.ui.wk_pill.text == "3 WICKETS", "Both setup screens retain the explicit short format")
	for i in range(3): deliver(true)
	check(m.wickets == 3 and m.flow.innings_done() and m.match_card.next_index == 5, "Short format still ends before all six enter")
	m.next_ball()
	check(m.flow.break_for_bowling, "Short format switches to bowling")
	launch(5)
	for i in range(6): deliver()
	deliver()
	check(m.match_card.bat[1].b == 1, "Normal over-end swap lets the second opener face")
	for i in range(4):
		deliver(true)
		check(not m.flow.innings_done(), "Full order continues after wicket %d" % (i + 1))
	deliver()
	check(m.match_card.bat[5].b == 1 and m.match_card.names[m.match_card.striker] == "NEEL", "The sixth rostered batter takes strike and faces a legal delivery")
	await capture("regular-sixth-on-strike")
	check(m.match_card.bat.all(func(row): return row.b > 0), "All six batters face on this normal-rotation route")
	deliver(true)
	m.next_ball()
	check(m.wickets == 5 and m.flow.break_for_bowling and not m.match_card.solo, "Fifth dismissal switches sides under existing two-batter rules")
	check(m.fielders.size() == 4 and m.bowler != null and m.keeper != null, "Bowling and fielding still use the same six players")
	launch(5)
	m.balls = m.TOTAL_BALLS
	check(m.flow.innings_done(), "Overs still end an innings")
	m.balls = 0
	m.flow.chasing = true
	m.flow.chase_target = 12
	m.runs = 12
	check(m.flow.innings_done(), "Reaching the chase target still ends an innings")
	print("FULL ORDER QA: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
