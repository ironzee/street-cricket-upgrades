extends RefCounted
## Ordered two-semifinal bracket. A historical draw follows the official path even
## if the player wins an alternate challenge; a custom draw follows play outcomes.

static func evaluate(draw: Dictionary, results: Dictionary) -> Dictionary:
	var kind: Variant = draw.get("kind")
	var pairs: Variant = draw.get("semifinals")
	if kind not in ["historical", "fictional"] or not pairs is Array or pairs.size() != 2: return {}
	if kind == "historical" and (not draw.get("source") is String or not draw.source.begins_with("https://")): return {}
	var state: Array[Dictionary] = []
	var teams := {}
	var finalists: Array[String] = []
	for i in range(2):
		var pair: Variant = pairs[i]
		if not pair is Array or pair.size() != 2: return {}
		for team in pair:
			if not team is String or team.is_empty() or teams.has(team): return {}
			teams[team] = true
		var id := "semi_%d" % (i + 1)
		var saved: Variant = results.get(id, null)
		if not _outcome(saved, pair): return {}
		var next: String = ""
		if kind == "historical":
			var official: Variant = draw.get("official_semis")
			if not official is Array or official.size() != 2 or official[i] not in pair: return {}
			if saved != null: next = official[i]
		elif saved != null:
			next = saved
		state.append({"id": id, "teams": pair.duplicate(), "played": saved != null, "played_winner": saved, "advances": next})
		if not next.is_empty(): finalists.append(next)
	var final_winner: Variant = results.get("final", null)
	for id in results:
		if id not in ["semi_1", "semi_2", "final"]: return {}
	if finalists.size() < 2 and results.has("final"): return {}
	if not _outcome(final_winner, finalists): return {}
	var official_winner: Variant = draw.get("official_winner", null)
	if kind == "historical" and (not _outcome(official_winner, draw.official_semis) or official_winner == null): return {}
	state.append({"id": "final", "teams": finalists, "played": final_winner != null, "played_winner": final_winner,
		"advances": (official_winner if kind == "historical" else final_winner) if final_winner != null else ""})
	return {"kind": kind, "rows": state, "complete": final_winner != null}

static func _outcome(winner: Variant, teams: Array) -> bool:
	return winner == null or (winner is String and winner in teams)
