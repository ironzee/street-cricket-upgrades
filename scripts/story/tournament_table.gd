extends RefCounted
## Pure standings for one equal-format group. No simulated results or implicit tiebreaks.

static func table(teams: Array, fixtures: Array, results: Dictionary, quota: int) -> Dictionary:
	if quota < 1 or quota > 300 or teams.size() < 2: return {}
	var rows := {}
	for team in teams:
		if not team is String or team.is_empty() or rows.has(team): return {}
		rows[team] = {"team": team, "played": 0, "wins": 0, "losses": 0, "ties": 0, "no_results": 0, "points": 0,
			"runs_for": 0, "balls_for": 0, "runs_against": 0, "balls_against": 0, "nrr": 0.0, "nrr_known": false}
	var seen := {}
	for fixture in fixtures:
		if not fixture is Dictionary: return {}
		var id: Variant = fixture.get("id")
		var home: Variant = fixture.get("home")
		var away: Variant = fixture.get("away")
		if not id is String or id.is_empty() or seen.has(id) or not rows.has(home) or not rows.has(away) or home == away: return {}
		seen[id] = true
		if not results.has(id): continue
		var result: Variant = results[id]
		if not result is Dictionary or result.has("adjusted_quota") or result.has("dls"): return {}
		var a: Dictionary = rows[home]
		var b: Dictionary = rows[away]
		a.played += 1
		b.played += 1
		if result.get("no_result", false) == true:
			if result.has("home") or result.has("away") or result.has("winner"): return {}
			a.no_results += 1
			b.no_results += 1
			a.points += 1
			b.points += 1
			continue
		var sa := _innings(result.get("home"), quota)
		var sb := _innings(result.get("away"), quota)
		if sa.is_empty() or sb.is_empty(): return {}
		var winner: Variant = result.get("winner", "")
		if winner != "" and winner != home and winner != away: return {}
		if sa.runs != sb.runs:
			var regulation_winner: String = home if sa.runs > sb.runs else away
			if winner != "" and winner != regulation_winner: return {}
			winner = regulation_winner
		if winner == home: _award(a, b)
		elif winner == away: _award(b, a)
		else:
			a.ties += 1
			b.ties += 1
			a.points += 1
			b.points += 1
		_score(a, sa, sb)
		_score(b, sb, sa)
	for id in results:
		if not seen.has(id): return {}
	var ordered: Array = rows.values()
	for row in ordered:
		row.nrr_known = row.balls_for > 0 and row.balls_against > 0
		if row.nrr_known:
			row.nrr = 6.0 * (float(row.runs_for) / row.balls_for - float(row.runs_against) / row.balls_against)
	ordered.sort_custom(_comes_before)
	return {"rows": ordered, "by_team": rows}

static func _comes_before(a: Dictionary, b: Dictionary) -> bool:
	if a.points != b.points: return a.points > b.points
	if a.wins != b.wins: return a.wins > b.wins
	if a.nrr != b.nrr: return a.nrr > b.nrr
	return a.team < b.team # stable display only; caller must resolve competition-specific ties.

static func _innings(value: Variant, quota: int) -> Dictionary:
	if not value is Dictionary: return {}
	var runs: Variant = value.get("runs")
	var balls: Variant = value.get("balls")
	var all_out: Variant = value.get("all_out")
	if not runs is int or runs < 0 or runs > 2400 or not balls is int or balls < 1 or balls > quota or not all_out is bool: return {}
	return {"runs": runs, "balls": quota if all_out else balls}

static func _award(winner: Dictionary, loser: Dictionary) -> void:
	winner.points += 2
	winner.wins += 1
	loser.losses += 1

static func _score(row: Dictionary, own: Dictionary, opponent: Dictionary) -> void:
	row.runs_for += own.runs
	row.balls_for += own.balls
	row.runs_against += opponent.runs
	row.balls_against += opponent.balls
