#!/usr/bin/env python3
"""Extract an exact match state from a Cricsheet ball-by-ball JSON file.

Usage:
    python3 tools/story/extract_checkpoint.py story/data/raw/1415711.json --innings 2 --over 18

Prints the score, wickets, target and batter figures at the end of the
given over (legal deliveries only; wides and no-balls do not count as balls).
Every story level's starting state must come from this tool (or be
re-verified by tools/story/lint_levels.py), never from press summaries.
"""
import argparse
import json
import sys


def legal(dl):
    ex = dl.get("extras", {})
    return "wides" not in ex and "noballs" not in ex


def state_at_over(data, innings_no, over_no):
    inn = data["innings"][innings_no - 1]
    target_record = inn.get("target", {})
    target = target_record.get("runs")
    scheduled_overs = target_record.get("overs", data["info"].get("overs"))
    balls_per_over = data["info"]["balls_per_over"]
    total = 0
    wkts = 0
    balls = 0
    bat_runs = {}
    bat_balls = {}
    last_batters = []
    for ov in inn["overs"]:
        if ov["over"] >= over_no:
            break
        for dl in ov["deliveries"]:
            total += dl["runs"]["total"]
            wkts += len(dl.get("wickets", []))
            if legal(dl):
                balls += 1
                bat_balls[dl["batter"]] = bat_balls.get(dl["batter"], 0) + 1
            bat_runs[dl["batter"]] = bat_runs.get(dl["batter"], 0) + dl["runs"]["batter"]
            last_batters = [dl["batter"], dl["non_striker"]]
    # who starts the next over on strike: the striker of the next delivery
    on_strike = None
    for ov in inn["overs"]:
        if ov["over"] == over_no and ov["deliveries"]:
            on_strike = ov["deliveries"][0]["batter"]
            break
    return {
        "team": inn["team"],
        "score": total,
        "wickets": wkts,
        "legal_balls": balls,
        "overs_completed": over_no,
        "target": target,
        "need_to_win": (target - total) if target else None,
        "scheduled_overs": scheduled_overs,
        "balls_left": scheduled_overs * balls_per_over - balls if scheduled_overs is not None else None,
        "next_strike": on_strike,
        "batters_at_crease": sorted(last_batters),
        "batter_figures": {b: {"runs": bat_runs[b], "balls": bat_balls.get(b, 0)} for b in sorted(last_batters)},
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("file")
    ap.add_argument("--innings", type=int, default=2)
    ap.add_argument("--over", type=int, required=True, help="completed overs at the checkpoint")
    a = ap.parse_args()
    data = json.load(open(a.file))
    st = state_at_over(data, a.innings, a.over)
    print(json.dumps(st, indent=2))
    if st["target"] and st["need_to_win"] is not None:
        print(f"# {st['team']} {st['score']}/{st['wickets']} after {a.over}.0 overs, "
              f"need {st['need_to_win']} off {st['balls_left']} legal balls "
              f"({st['scheduled_overs']}-over innings)", file=sys.stderr)


if __name__ == "__main__":
    main()
