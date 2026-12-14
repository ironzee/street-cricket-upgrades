extends RefCounted
## Scores an innings from the player's point of view. Terminal checks use legal
## deliveries; a wide can reach a target without advancing the ball count.

static func terminal(mode: String, runs: int, wickets: int, balls: int, goal: int, wicket_cap: int, ball_cap: int) -> String:
	if runs < 0 or wickets < 0 or balls < 0 or wicket_cap < 1 or ball_cap < 1 or balls > ball_cap: return "invalid"
	if mode == "survive":
		if wickets >= wicket_cap: return "loss"
		return "win" if balls == ball_cap else ""
	if mode not in ["chase", "defend"] or goal < 1: return "invalid"
	if runs >= goal: return "win" if mode == "chase" else "loss"
	if balls < ball_cap and wickets < wicket_cap: return ""
	if runs == goal - 1: return "tie"
	return "loss" if mode == "chase" else "win"
