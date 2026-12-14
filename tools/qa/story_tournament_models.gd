extends SceneTree
const Table = preload("res://scripts/story/tournament_table.gd")
const Bracket = preload("res://scripts/story/tournament_bracket.gd")
const Objective = preload("res://scripts/story/scenario_objective.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	run.call_deferred()
func ck(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL " + label)
func score(runs: int, balls: int, all_out := false) -> Dictionary:
	return {"runs": runs, "balls": balls, "all_out": all_out}
func run() -> void:
	var teams := ["A", "B", "C"]
	var fixtures := [{"id":"ab","home":"A","away":"B"},{"id":"bc","home":"B","away":"C"},{"id":"ac","home":"A","away":"C"}]
	var results := {"ab":{"home":score(101, 60), "away":score(100, 42,true)}, "bc":{"no_result":true}}
	var t := Table.table(teams, fixtures, results, 120)
	ck(t.rows[0].team == "A" and t.by_team.A.points == 2 and t.by_team.A.wins == 1 and t.by_team.A.played == 1, "winner gets two; incomplete fixture ignored")
	ck(t.by_team.B.points == 1 and t.by_team.C.points == 1 and t.by_team.B.losses == 1 and t.by_team.C.no_results == 1 and not t.by_team.C.nrr_known, "no result splits points and has no NRR")
	ck(is_equal_approx(t.by_team.A.nrr, 5.1) and is_equal_approx(t.by_team.B.nrr, -5.1), "all-out innings uses quota; chase uses actual legal balls")
	results.ac = {"home":score(80,120), "away":score(80,120)}
	t = Table.table(teams, fixtures, results, 120)
	ck(t.by_team.A.ties == 1 and t.by_team.A.points == 3 and is_equal_approx(t.by_team.A.nrr, 6.0 * (181.0/180.0 - 180.0/240.0)), "tie points and aggregate runs/balls rather than averaging match NRR")
	results.ac.winner = "C"
	t = Table.table(teams, fixtures, results, 120)
	ck(t.by_team.A.points == 2 and t.by_team.C.points == 3 and t.by_team.C.wins == 1, "declared tie-break winner gets win points; NRR uses regulation")
	results.ab.winner = "B"
	ck(Table.table(teams, fixtures, results, 120).is_empty(), "reject impossible winner and malformed sessions")
	results.ab.erase("winner")
	results.ab.home.balls = 121
	ck(Table.table(teams, fixtures, results, 120).is_empty(), "reject balls above quota")
	var real := {"kind":"historical", "source":"https://example.test/qa-only", "semifinals":[["A","B"],["C","D"]], "official_semis":["A","D"], "official_winner":"D"}
	var d := Bracket.evaluate(real, {"semi_1":"B", "semi_2":"C", "final":"A"})
	ck(d.complete and d.rows[0].played_winner == "B" and d.rows[0].advances == "A" and d.rows[2].teams == ["A","D"] and d.rows[2].played_winner == "A" and d.rows[2].advances == "D", "historical order and real advancement are independent of alternate results")
	var fiction := {"kind":"fictional", "semifinals":real.semifinals}
	d = Bracket.evaluate(fiction, {"semi_1":"B", "semi_2":"C", "final":"C"})
	ck(d.rows[2].teams == ["B","C"] and d.rows[2].advances == "C", "fictional draw advances gameplay winners")
	ck(Bracket.evaluate(fiction, {"semi_1":"B", "final":"B"}).is_empty(), "cannot play final before both semifinals")
	ck(Bracket.evaluate(fiction, {"semi_1":"D"}).is_empty(), "reject non-participant winner")
	ck(Bracket.evaluate(real, {}).rows[2].teams.is_empty(), "do not unlock finale ahead of completed semifinals")
	for tuple in [["chase",95,4,17,101,5,18,""],["chase",101,4,17,101,5,18,"win"],["chase",100,4,18,101,5,18,"tie"],["chase",98,5,17,101,5,18,"loss"],["defend",95,4,17,101,5,18,""],["defend",101,4,17,101,5,18,"loss"],["defend",100,4,18,101,5,18,"tie"],["defend",99,5,17,101,5,18,"win"],["survive",0,4,17,0,5,18,""],["survive",0,4,18,0,5,18,"win"],["survive",0,5,18,0,5,18,"loss"],["unknown",0,0,0,0,5,18,"invalid"]]:
		ck(Objective.terminal(tuple[0],tuple[1],tuple[2],tuple[3],tuple[4],tuple[5],tuple[6]) == tuple[7], "scenario objective: " + str(tuple))
	print("STORY TOURNAMENT MODELS: %d/%d passed" % [checks-failures,checks])
	quit(1 if failures else 0)
