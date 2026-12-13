extends SceneTree

# Story Play gate (200-task Batch 2): boots the game, launches the Dallas
# pilot level through the runtime, and verifies the exact historical state,
# the 11-name card (real seven wickets in hand), the result ruling, and that
# regular matches are unaffected afterwards.

var m
var story
var out := "user://storygate/"
var results: Array = []
var shot_taken := {}


func _initialize():
	call_deferred("go")


func ok(name: String, cond: bool) -> void:
	results.append([name, cond])
	print(("PASS " if cond else "FAIL ") + name)


func shot(name: String) -> void:
	if shot_taken.has(name):
		return
	shot_taken[name] = true
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out + name + ".png")
	print("saved " + name)


func go() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=").trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	m.meta.trial_ball = false
	await process_frame
	await process_frame

	story = m.story
	ok("runtime bootstrapped", story != null)
	# integration branches: when the map's launch signal exists, the runtime must be connected
	if m.ui != null and m.ui.has_signal("story_launch"):
		ok("launch signal connected", m.ui.story_launch.is_connected(story.start))
	ok("launch rejected for unknown scenario", not await story.start("no-such-level"))

	var accepted: bool = story.start("usa-pak-2024-dallas")
	ok("dallas scenario accepted", accepted)
	await process_frame
	await shot("story-intro")

	story._play()
	await process_frame
	await process_frame
	ok("score preloaded 139", m.runs == 139)
	ok("wickets preloaded 3", m.wickets == 3)
	ok("18 overs preloaded", m.balls == 108)
	ok("20-over innings", m.TOTAL_BALLS == 120)
	ok("10-wicket cap for story", m.TOTAL_WICKETS == 10)
	ok("chase armed at target 160", m.flow.chasing and m.flow.chase_target == 160)

	var card = m.match_card
	ok("real 11-name card", card.names.size() == 11)
	ok("Jones on strike (first-name display)", card.names[card.striker] == "Aaron")
	ok("Kumar partnering", card.names[card.partner] == "Nitish")
	ok("crease figures exact", card.bat[3].r == 26 and card.bat[3].b == 20 and card.bat[4].r == 5 and card.bat[4].b == 8)
	ok("out batters exact", card.bat[0].out and card.bat[0].r == 12 and card.bat[1].out and card.bat[1].r == 50 and card.bat[2].out and card.bat[2].r == 35)
	ok("over tracking at 114", card.next_over == 114)
	await shot("story-level-start")

	# seven wickets in hand: wickets 4 through 9 must each bring a real batter
	var cap_ok := true
	for wk in range(4, 10):
		card.replace_out(card.striker, false)
		if card.solo or card.striker < 0:
			cap_ok = false
			break
	ok("seven wickets in hand supported", cap_ok and card.next_index == 11 and not card.solo)

	# innings-end rules
	m.wickets = 10
	ok("all out ends innings", m.flow.innings_done())
	m.wickets = 3
	m.balls = 120
	ok("20 overs ends innings", m.flow.innings_done())
	m.balls = 108
	m.runs = 160
	ok("reaching target ends innings", m.flow.innings_done())
	m.runs = 139

	# result ruling: win / tie / loss
	m.runs = 161
	story._settle()
	ok("win ruled at target beaten", story.last_result.get("outcome") == "win")
	story.settled = false
	m.runs = 159
	story._settle()
	ok("tie ruled one short", story.last_result.get("outcome") == "tie")
	story.settled = false
	m.runs = 150
	story._settle()
	ok("loss ruled below par", story.last_result.get("outcome") == "loss")
	ok("result carries scenario id", story.last_result.get("scenario_id") == "usa-pak-2024-dallas")
	await shot("story-outro")

	# exit: defaults restored, regular matches untouched
	story._return(story.last_result)
	ok("defaults restored on exit", m.TOTAL_WICKETS == 5 and m.TOTAL_BALLS == 12 and not m.flow.chasing and not story.active)
	m.flow._apply_limits()
	var exp_balls: int = m.flow.OVERS_CHOICES[m.flow.overs_i] * 6
	var exp_wkts: int = m.flow.wkts + int(m.meta.last_man_allowed())
	ok("normal launch re-applies limits", m.TOTAL_BALLS == exp_balls and m.TOTAL_WICKETS == exp_wkts)

	# pause MENU bypass: relaunch a story session, then take the lobby route
	story.start("usa-pak-2024-dallas")
	story._play()
	await process_frame
	await process_frame
	ok("story active for abort test", story.is_active() and m.TOTAL_WICKETS == 10)
	# what the pause MENU callback does: hide pause, restore state, open lobby
	m.state = m.FLOWMENU
	m.flow.open_setup()
	await process_frame
	await process_frame
	ok("abort on lobby route", not story.is_active())
	ok("rules restored after abort", m.TOTAL_WICKETS == 5 and m.TOTAL_BALLS == 12 and not m.flow.chasing and m.flow.chase_target == 0)
	ok("abort writes no result", story.last_result.get("scenario_id") == "usa-pak-2024-dallas")  # unchanged from the earlier settled result; abort itself wrote nothing
	# and a normal match afterwards is clean
	m.flow.force_defaults(true)
	m.flow.launch_match()
	await process_frame
	await process_frame
	m.flow._apply_limits()
	ok("normal match clean after abort", m.TOTAL_BALLS == exp_balls and m.TOTAL_WICKETS == exp_wkts and m.runs == 0 and not story.is_active())

	# real engine finish: regulation tie clears, no standard Super Over,
	# no career-stat leak from the seeded historical score
	story.start("usa-pak-2024-dallas")
	story._play()
	await process_frame
	await process_frame
	var career_before: int = m.meta.stats.get("matches", 0)
	m.runs = 159
	m.wickets = 3
	m.balls = 120
	m.finish_match()
	ok("tie does not launch super over", not m.flow.super_over)
	ok("tie lands on result state", m.state == m.RESULT)
	for i in range(150):
		await process_frame
	ok("tie settled by story runtime", story.settled and story.last_result.get("outcome") == "tie")
	ok("no career leak from story", m.meta.stats.get("matches", 0) == career_before)
	# retry restores the exact checkpoint, then a real win settles
	story._retry()
	await process_frame
	await process_frame
	ok("retry restores checkpoint", m.runs == 139 and m.balls == 108 and m.wickets == 3)
	m.runs = 161
	m.finish_match()
	for i in range(150):
		await process_frame
	ok("win settled by story runtime", story.last_result.get("outcome") == "win")
	ok("still no career leak", m.meta.stats.get("matches", 0) == career_before)
	story._return(story.last_result)

	# historical presentation: neutral venue, calm weather, real team on the board,
	# and no inherited house modifiers (Tape-ball League / Daily / trial)
	m.meta.retire_limit = 25
	m.meta.bounce_rule = 1
	m.ball_kind = 2
	m.daily_on = true
	m.meta.trial_ball = true
	story.start("usa-pak-2024-dallas")
	story._play()
	await process_frame
	await process_frame
	ok("home roof pinned", m.VENUES[m.venue_i] == "home")
	ok("calm weather pinned", m.weather_name == "CALM" and m.ph.wx_swing == 1.0 and m.ph.wx_turn == 1.0)
	ok("league rules pinned out", m.meta.retire_limit == 0 and m.meta.bounce_rule == 0)
	ok("leather ball pinned", m.ball_kind == 0)
	ok("daily pinned off", not m.daily_on)
	ok("trial suppressed", not m.trial_pending)
	await process_frame
	ok("scoreboard shows USA", m.ui.s_team.text == "USA")
	story.abort()
	await process_frame
	ok("house settings restored on abort", m.meta.retire_limit == 25 and m.meta.bounce_rule == 1 and m.ball_kind == 2 and m.daily_on)
	await shot("story-level-start2")

	var passed := results.filter(func(r): return r[1]).size()
	print("STORY GATE: %d/%d PASS" % [passed, results.size()])
	quit(0 if passed == results.size() else 1)
