extends SceneTree
var m: Node
var fails := 0
func _initialize(): call_deferred("run")
func check(ok: bool, name: String):
 print("PASS " if ok else "FAIL ", name)
 if not ok: fails += 1
func run():
 m = load("res://scenes/main.tscn").instantiate()
 root.add_child(m)
 m.set_process(false)
 m.bowl.set_process(false)
 m.cam_rig.set_process(false)
 m.head_look.set_process(false)
 m.cam_rig.reduce_motion = true
 m.flow.force_defaults(true)
 m.flow.launch_match()
 m.fast = true
 m.meta.trial_ball = false
 m.trial_pending = false
 m.next_ball()
 m.deliver()
 m.state = m.HITBALL
 m.ball_live = true
 m.contacted = true
 m.resolved = true
 m.bounced = true
 m.ball_rolling = true
 m.ball_vel = Vector3.ZERO
 m.ball_pos = Vector3(m.FIELD_MIN_RADIUS + 1.1, m.ph.BALL_RADIUS, m.FIELD_RING_CENTER_Z)
 m.shot_path_hint.clear()
 m.cur_wide = false
 m.cur_noball = false
 for i in range(m.fielders.size()):
  m.fielders[i].position = Vector3(-m.FIELD_MIN_RADIUS - i * 1.6, 0, m.FIELD_RING_CENTER_Z)
 var leader: Node3D = m.fielders[0]
 var origin: Vector3 = leader.position
 var sim := 0.0
 var completed := 0
 for i in range(3600):
  if i % 195 == 0 and i < 390 and m.ball_live: m._on_run_pressed()
  m.advance_live_clock(m.LIVE_TICK)
  sim += m.LIVE_TICK
  completed = maxi(completed, m.live_completed_runs())
  if m.state == m.BETWEEN: break
 print("TRACE time=",snappedf(sim,.01)," runs=",m.runs," balls=",m.balls," completed=",completed," leader travel=",leader.position.distance_to(origin)," leader clip=",leader.get_meta("last_clip","")," pickup=",m.pickup.get("phase","none")," state=",m.state)
 check(sim < 20 and m.state == m.BETWEEN and not m.ball_live, "stalled chase settles instead of remaining live for repeated runs")
 check(m.balls == 1 and m.runs > 0 and m.runs <= completed + 1 and m.wickets == 0, "settled recovery credits completed runs on a single legal ball")
 check(not m.run_button_live() and not m.runs_started and not leader.get_meta("last_clip", "") in ["run","field_walk","field_sprint"], "dead ball hides Run and stops running/chasing animations")
 if m.state == m.BETWEEN:
  m.next_ball()
  check(m.state == m.BOWL_RUNUP and m.balls == 1 and m.pickup.is_empty() and not m.runs_started, "next delivery starts with clean state and preserved score")
 # An unknown pickup phase models a second, unrelated fielding hang. The normal
 # tick continues, and the final safety stop must count only grounded legs.
 m.deliver()
 m.state = m.HITBALL
 m.ball_live = true
 m.contacted = true
 m.resolved = true
 m.cur_wide = false
 m.cur_noball = false
 m.pickup = {"f": m.fielders[0], "phase": "qa_stalled", "elapsed": 0.0, "start": m.ball_pos}
 var previous_runs: int = m.runs
 m._on_run_pressed()
 var t := 0.0
 while t < 25.0 and m.state == m.HITBALL:
  if absf(t - 1.6) < 0.004 or absf(t - 23.6) < 0.004: m._on_run_pressed()
  m.advance_live_clock(m.LIVE_TICK)
  t += m.LIVE_TICK
 print("SAFETY time=",snappedf(t,.01)," new runs=",m.runs-previous_runs," balls=",m.balls)
 check(t >= 24.0 and t < 24.1 and m.state == m.BETWEEN and m.pickup.is_empty(), "safety stop settles a forced invalid return state")
 check(m.runs - previous_runs == 2 and m.balls == 2 and m.wickets == 0, "safety stop counts two completed legs and not the unfinished third")
 check(not m.runs_started and not m.run_button_live(), "both runners and Run stop after fallback")
 m.next_ball()
 check(m.state == m.BOWL_RUNUP and m.balls == 2 and not m.runs_started, "next delivery also works after safety stop")
 quit(1 if fails else 0)
