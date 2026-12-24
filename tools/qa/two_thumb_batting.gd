extends SceneTree
var m: Node
var clock := 0.0
var action := "two"
var out := ""
var flight := false
var phase := 0
var fail := 0
var hint_shown := false
var got_hit := false
var saw_follow := false
var seen_shot := false
var fov0 := -1.0
var shot_at := 0.0
var shot_clock := 0.0
var shot_x := 0.0
var hint_frames := 0
var curve := []
var cx := Vector2.ZERO
var start_bat := Vector3.ZERO
var bag := {}
var sample_num := 0
var last_fov := -1.0
var mirror := false
var hit_z := 6.02
var incoming_in_frame := true
var incoming_frames := 0
func _initialize(): call_deferred("go")
func go():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--case="): action = arg.get_slice("=",1)
  if arg.begins_with("--out="): out = arg.get_slice("=",1)
  if arg == "--mirror": mirror = true
  if arg.begins_with("--hit-z="): hit_z = arg.get_slice("=",1).to_float()
 RenderingServer.render_loop_enabled = false
 root.size = Vector2i(640,360)
 m = load("res://scenes/main.tscn").instantiate()
 root.add_child(m)
 m.meta.trial_ball = false
 m.meta.hints_seen = true
 m.meta.battery_saver = true
 m.apply_quality(0)
 m.set_time_of_day("golden")
 m.flow.force_defaults(true)
 m.ui.set_lefty(mirror)
 m.flow.launch_match()
 process_frame.connect(tick)
func check(test: bool, msg: String):
 print("PASS " if test else "FAIL ",msg)
 if not test: fail += 1
func touch(id: int, xy: Vector2, pressed: bool,cancel := false):
 var e := InputEventScreenTouch.new()
 e.index = id
 e.position = root.get_final_transform() * (root.get_visible_rect().size * xy)
 e.pressed = pressed
 e.canceled = cancel
 Input.parse_input_event(e)
 Input.flush_buffered_events()
func drag(id: int, xy: Vector2):
 var e := InputEventScreenDrag.new()
 e.index = id
 e.position = root.get_final_transform() * (root.get_visible_rect().size * xy)
 Input.parse_input_event(e)
 Input.flush_buffered_events()
func snap(n: String):
 if out.is_empty(): return
 DirAccess.make_dir_recursive_absolute(out)
 RenderingServer.force_draw(false)
 var img := root.get_texture().get_image()
 print("SNAP ",n," ",img.get_size()," ",img.save_png(out.path_join(n+".png")))
func ratio() -> float:
 var feet: Vector2 = m.cam.unproject_position(m.batter.position)
 var head: Vector2 = m.cam.unproject_position(m.batter.position + Vector3.UP * 1.86)
 return feet.distance_to(head) / root.get_visible_rect().size.y
func frame_view():
 var feet: Vector2 = m.cam.unproject_position(m.batter.position)
 var head: Vector2 = m.cam.unproject_position(m.batter.position + Vector3.UP * 1.86)
 var bowl: Vector2 = m.cam.unproject_position(m.bowler.position+Vector3.UP * 0.95)
 var ball: Vector2 = m.cam.unproject_position(m.ball_pos)
 var rect := root.get_visible_rect()
 print("VIEW fit=",[rect.has_point(feet),rect.has_point(head),rect.has_point(bowl),rect.has_point(ball)]," ratio=",ratio()," pts=",[feet,head,bowl,ball]," viewport=",rect)
 check(rect.has_point(feet) and rect.has_point(head) and rect.has_point(bowl) and rect.has_point(ball),"batter full body, bowler and ball in frame")
 check(ratio() >= 0.38 and ratio() <= 0.58,"framing at about half screen height: " + str(ratio()))
 for end in [m.Z_STUMPS,m.Z_BOWL_STUMPS]:
  for x in [-.20, .20]:
   for y in [0.0,.86]:
    var wicket := Vector3(x,y,end)
    check(not m.cam.is_position_behind(wicket) and rect.grow(-6.0).has_point(m.cam.unproject_position(wicket)),"entire wicket in frame at z="+str(end))
func finish():
 print("FINISH failures=",fail)
 quit(fail)
func tick():
 clock += 1.0/30.0
 if clock > 12.0: check(false,"test deadline"); finish(); return
 if m.state == m.BOWL_RUNUP and m.runup_t >= 0.05 and fov0 < 0.0:
  fov0 = m.cam.fov
  snap("runup")
 if m.state == m.BOWL_RUNUP and m.runup_t > 0.20:
  if m.cam.fov < fov0 - 0.1 and curve.is_empty(): curve.append(m.cam.fov)
 if m.ui.bat_hint_left.visible:
  hint_frames += 1
  if not hint_shown:
   hint_shown = true
   if action != "persist": snap("hints")
 if m.state == m.FLIGHT and m.ball_live:
  incoming_frames += 1
  incoming_in_frame = incoming_in_frame and not m.cam.is_position_behind(m.ball_pos) and root.get_visible_rect().has_point(m.cam.unproject_position(m.ball_pos))
 if m.state == m.FLIGHT and not flight:
  flight = true
  print("RELEASE ",clock," fov=",m.cam.fov," before=",fov0," fromrunup=",curve)
  check(not curve.is_empty() and m.cam.fov < fov0 - 5.0,"camera starts pushing in during the run-up")
  check(not m.ui.stick.visible and not m.ui.bat_btn.visible,"legacy controls hidden")
  if action == "persist":
   check(not hint_shown and m.ui.bat_hint_seen,"hints stay dismissed after restart")
   finish(); return
  frame_view(); snap("crease")
  start_bat = m.batter.position
 var move_x := 0.25 if not mirror else 0.75
 var shot_x1 := 1.0 - move_x
 var sign_x := 1.0 if not mirror else -1.0
 if m.state == m.FLIGHT and m.inbound_clock > 0.12 and phase == 0:
  phase = 1
  if action == "two":
   touch(11,Vector2(move_x,0.74),true)
   touch(22,Vector2(shot_x1,0.74),true)
   check(m.move_pointer == 11 and m.shot_pointer == 22,"two fingers own independent lanes")
   drag(11,Vector2(move_x+0.30*sign_x,0.72))
   check(m.locked_shot.is_empty() and m.move_goal.x != start_bat.x,"movement finger crossed midline without swinging")
   check(is_equal_approx(m.batter.position.x,start_bat.x),"no position jump in drag event")
  elif action == "cancel":
   touch(33,Vector2(shot_x1,0.74),true)
   touch(33,Vector2(shot_x1,0.74),false,true)
   check(m.shot_pointer == m.NO_BAT_POINTER and m.locked_shot.is_empty(),"canceled touch never swings")
   touch(33,Vector2(shot_x1,0.74),true)
   touch(33,Vector2(shot_x1,0.74),false)
   check(m.shot_pointer == m.NO_BAT_POINTER and m.locked_shot.is_empty(),"tap does not swing")
   touch(11,Vector2(move_x,0.72),true)
   root.size = Vector2i(360,640)
   phase = 8
   return
  else:
   touch(22,Vector2(shot_x1,0.74),true)
   if action == "both":
    touch(11,Vector2(move_x,0.74),true)
    drag(11,Vector2(move_x-0.018*sign_x,0.74))
    check(m.move_pointer == 11 and m.shot_pointer == 22,"both touches held while preparing a scoring shot")
 if phase == 8:
  if clock - 4.8 > 0.6:
   check(m.move_pointer == m.NO_BAT_POINTER and not m.batting_gestures_active(),"rotation clears owner and native portrait blocks batting")
   finish()
  return
 if m.state == m.FLIGHT and phase == 1 and m.inbound_clock > 0.35 and action == "two":
  phase = 2
  check(absf(m.batter.position.x-start_bat.x) > 0.25 and (m.batter.position.x - start_bat.x) * sign_x > 0.25,"character follows move thumb smoothly: " + str(m.batter.position.x-start_bat.x))
  check(m.locked_shot.is_empty() and m.shot_pointer == 22,"hold on shot half does not time or trigger a shot")
  var old_goal: Vector2 = m.move_goal
  var old_x: float = m.batter.position.x
  drag(22,Vector2(shot_x1-0.37*sign_x,0.53))
  check(not m.locked_shot.is_empty() and m.shot_pointer == 22,"shot starts when swipe crosses the dead zone, before lift")
  check(old_goal.is_equal_approx(m.move_goal) and is_equal_approx(old_x,m.batter.position.x),"shot crossing midline never moves the batter")
  if not m.locked_shot.is_empty():
   check((m.locked_shot.aim as float) < -0.6,"swipe direction feeds the existing shot aim")
   print("TWO power=",m.locked_shot.gesture_power," aim=",m.locked_shot.aim)
  touch(22,Vector2(shot_x1-0.37*sign_x,0.53),false)
  check(m.move_pointer == 11 and m.shot_pointer == m.NO_BAT_POINTER,"lifting shot thumb keeps movement thumb captured")
  touch(11,Vector2(move_x+0.30*sign_x,0.72),false)
  check(hint_shown and m.ui.bat_hint_seen,"onboarding appears and saves immediately")
  finish(); return
 if m.state == m.FLIGHT and phase == 1 and action not in ["two","cancel","persist"] and m.ball_pos.z >= hit_z:
  phase = 2
  last_fov = m.cam.fov
  shot_at = m.ball_pos.z
  if action == "slow": OS.delay_msec(250)
  drag(22,Vector2(shot_x1,0.74 - (0.31 if action == "loft" else (0.19 if action in ["long","slow"] else 0.050))))
  check(not m.locked_shot.is_empty() and m.shot_pointer == 22,"shot recognized without lifting")
  if action == "both":
   check(m.move_pointer == 11 and absf(m.batter.position.x-start_bat.x) > 0.12,"shot triggered while movement thumb remained down and stance moved")
  if action == "promote" and not m.locked_shot.is_empty():
   var old_timing: float = m.locked_shot.timing
   var old_zone: float = m.locked_shot.zone_z
   drag(22,Vector2(shot_x1,0.43))
   check(m.locked_shot.loft and m.locked_shot.timing == old_timing and m.locked_shot.zone_z == old_zone,"continued long swipe lofts without re-timing the shot")
  if not m.locked_shot.is_empty():
   check(is_equal_approx(m.locked_shot.pressed_z,shot_at),"shot uses drag frame at z="+str(shot_at))
   print("POWER ",action," ",m.locked_shot.gesture_power," press_z=",shot_at," aim=",m.locked_shot.aim)
  snap("swing")
 if phase == 2 and not got_hit and m.state == m.HITBALL:
  got_hit = true
  shot_clock = clock
  print("CONTACT ",clock," v=",m.ball_vel," speed=",m.ball_vel.length()," fov=",m.cam.fov)
  touch(22,Vector2(shot_x1,0.50),false)
 if got_hit and not saw_follow and m.state == m.HITBALL and clock-shot_clock >= 0.38:
  saw_follow = true
  var p0: Vector2 = m.cam.unproject_position(m.ball_pos)
  var centered: Vector2 = (p0 / root.get_visible_rect().size - Vector2.ONE*0.5).abs()
  check(m.cam.fov > last_fov + 4.0 and centered.x < 0.14 and centered.y < 0.16,"after contact camera eases out and tracks the ball: " + str(centered))
  snap("follow")
 if m.state == m.BETWEEN and flight:
  check(got_hit and saw_follow,"real contact and post-contact camera recorded")
  check(incoming_in_frame,"incoming ball projected in frame across %d sampled frames" % incoming_frames)
  print("OUTCOME ", m.runs,"/",m.wickets," legal=",m.balls)
  snap("result")
  finish()
