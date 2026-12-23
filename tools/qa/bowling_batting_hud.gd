extends SceneTree
var m: Node
var fails := 0
var prefix := ""
func _initialize(): call_deferred("run")
func check(ok: bool, message: String):
 print("PASS " if ok else "FAIL ", message)
 if not ok: fails += 1
func delivery_buttons_visible() -> int:
 var count := 0
 for b in m.bowl.type_btns.values():
  if b.is_visible_in_tree(): count += 1
 return count
func frames(n := 2):
 for i in range(n): await process_frame
func shot(name: String):
 if prefix.is_empty(): return
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(prefix + name + ".png")
func bats_only() -> bool:
 return delivery_buttons_visible() == 0 and not m.ui.stick.is_visible_in_tree() and not m.ui.bat_btn.is_visible_in_tree() and not m.ui.bowl_group.is_visible_in_tree() and not m.ui.bowl_release.is_visible_in_tree()
func bowls_only() -> bool:
 return delivery_buttons_visible() == 5 and m.ui.bowl_group.is_visible_in_tree() and m.ui.bowl_release.is_visible_in_tree()
func run():
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--hud-proof="): prefix = a.trim_prefix("--hud-proof=")
 m = load("res://scenes/main.tscn").instantiate()
 root.add_child(m)
 m.set_process(false)
 m.bowl.set_process(false)
 m.cam_rig.set_process(false)
 m.head_look.set_process(false)
 m.meta.trial_ball = true
 m.meta.hints_seen = true
 m.flow.force_defaults(false)
 m.flow.launch_match()
 await frames()
 check(bowls_only(), "ordinary bowling trial has all five options plus Release, no bat controls")
 m._on_pause()
 m._on_pause()
 await frames()
 check(bowls_only(), "resume keeps existing bowling controls")
 m._on_pause()
 m.ui._exit_pause_menu()
 await frames()
 check(not m.bowl.active and delivery_buttons_visible() == 0, "Pause -> Menu immediately clears bowling state and hides its options")
 m.flow.force_defaults(false)
 m.flow.launch_match()
 await frames()
 check(bowls_only(), "restart bowling still has all five options and Release")
 await shot("bowl")
 m.bowl.tap_control(m.bowl.type_btns["spin"])
 await frames(3)
 check(m.bowl.sel_type == "spin", "touch selects an actual bowling type")
 m.bowl.tap_control(m.ui.bowl_release)
 await frames(3)
 check(m.bowl.phase == "power" and bowls_only(), "touch locks aim without hiding the bowling controls")
 OS.delay_msec(340) # The UI debounce uses wall time, even with a fixed simulation clock.
 await frames(2)
 m.bowl.pow_v = .6
 m.bowl.tap_control(m.ui.bowl_release)
 await frames(3)
 check(m.bowl.phase == "run" and delivery_buttons_visible() == 0 and not m.ui.bowl_release.is_visible_in_tree() , "touch releases the delivery and hides both sets of controls during flight")
 for i in range(500):
  if m.bowl.phase == "gap": break
  m.bowl._process(.075)
 check(m.bowl.phase == "gap" and m.bowl.r_balls == 0, "bowled trial delivery resolves without scoring a legal ball")
 m.bowl.next_ball_or_end()
 await frames()
 check(bowls_only() and not m.bowl.trial_now, "standard bowling restores all five options and Release")
 m.bowl.end_innings()
 await frames()
 m.flow._on_info_go()
 m.next_ball()
 await frames()
 check(m.trial_live and m.ui.banner.text.contains("TRIAL BALL") and bats_only(), "bowling-to-batting trial shows only batting controls; visible type buttons=" + str(delivery_buttons_visible()))
 if not prefix.is_empty():
  await create_timer(.35).timeout
  await shot("bat-trial")
 m.deliver()
 m.state = m.FLIGHT
 await m.inject_swipe(155.0, -30.0)
 await frames()
 check(not m.locked_shot.is_empty() and m.locked_shot.aim > 1.0 and m.locked_shot.loft and not m.locked_shot.tapped, "trial batting screen swipe aims and swings without a button")
 m.end_ball(0, false, "dot")
 check(m.balls == 0 and not m.trial_live, "batting trial does not count toward scoreboard")
 m.next_ball()
 await frames()
 check(not m.trial_live and bats_only(), "standard batting shows only batting controls; visible type buttons=" + str(delivery_buttons_visible()))
 if not prefix.is_empty():
  m.ui.banner.hide()
  await shot("bat-standard")
 m.deliver()
 m.state = m.FLIGHT
 m.aim_idx = 2
 m.loft = false
 m.swing_age = 99.0
 await m.inject_swipe(0.0, 0.0)
 await frames()
 check(m.locked_shot.is_empty(), "standard batting tap does not swing")
 await m.inject_swipe(0.0, -65.0)
 await frames()
 check(not m.locked_shot.is_empty() and not m.locked_shot.tapped and is_zero_approx(m.locked_shot.aim), "standard batting swipe starts a straight timing shot without a button")
 m.state = m.HITBALL
 m.ball_live = true
 m.update_run_button()
 await frames()
 check(m.btn_run.is_visible_in_tree(), "Run still appears when a scored ball is in play")
 await shot("bat-run")
 m.bowl.tap_control(m.btn_run)
 await frames(3)
 check(m.runs_started, "Run responds to touch and starts the runners")
 print("HUD REGRESSION FAILURES ", fails)
 quit(1 if fails else 0)
