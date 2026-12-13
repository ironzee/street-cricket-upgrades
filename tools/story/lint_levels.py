#!/usr/bin/env python3
"""Story level gate: every level's starting state must recompute exactly
from its cited Cricsheet data file, and every level must carry honest
labels and source links. Fails the build on any drift.

Usage: python3 tools/story/lint_levels.py
Exit code 0 = all levels pass.
"""
import glob
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LEVELS = os.path.join(ROOT, "story", "levels")
RAW = os.path.join(ROOT, "story", "data", "raw")

REQUIRED_TOP = ["id", "chapter", "stop", "match", "title", "start", "rules", "historical", "sources"]
REQUIRED_START = ["innings", "batting_team", "score", "wickets", "overs_completed", "target", "batters"]
REQUIRED_RULES = ["mode", "need_to_win", "need_to_tie", "legal_balls"]
REQUIRED_SOURCES = ["scorecard", "ball_by_ball", "data"]


def legal(dl):
    ex = dl.get("extras", {})
    return "wides" not in ex and "noballs" not in ex


def state_at_over(data, innings_no, over_no):
    inn = data["innings"][innings_no - 1]
    total = wkts = 0
    bat_runs, bat_balls, crease = {}, {}, []
    for ov in inn["overs"]:
        if ov["over"] >= over_no:
            break
        for dl in ov["deliveries"]:
            total += dl["runs"]["total"]
            wkts += len(dl.get("wickets", []))
            if legal(dl):
                bat_balls[dl["batter"]] = bat_balls.get(dl["batter"], 0) + 1
            bat_runs[dl["batter"]] = bat_runs.get(dl["batter"], 0) + dl["runs"]["batter"]
            crease = [dl["batter"], dl["non_striker"]]
    return total, wkts, bat_runs, bat_balls, sorted(crease)


def check(path):
    errs = []
    lvl = json.load(open(path))
    for k in REQUIRED_TOP:
        if k not in lvl:
            errs.append(f"missing top-level key: {k}")
    for k in REQUIRED_START:
        if k not in lvl.get("start", {}):
            errs.append(f"missing start key: {k}")
    for k in REQUIRED_RULES:
        if k not in lvl.get("rules", {}):
            errs.append(f"missing rules key: {k}")
    for k in REQUIRED_SOURCES:
        if k not in lvl.get("sources", {}):
            errs.append(f"missing sources key: {k}")
    if errs:
        return errs

    hist = lvl["historical"]
    if "outcome" not in hist or "rewrite_history" not in hist:
        errs.append("historical needs outcome and rewrite_history")
    if hist.get("outcome") == "loss" and not hist.get("rewrite_history"):
        errs.append("historical loss must carry rewrite_history: true")

    ref = lvl["sources"]["data"]
    if not ref.startswith("cricsheet:"):
        errs.append(f"unknown data source: {ref}")
        return errs
    raw_path = os.path.join(RAW, ref.split(":", 1)[1] + ".json")
    if not os.path.exists(raw_path):
        errs.append(f"raw data file missing: {raw_path}")
        return errs

    st = lvl["start"]
    total, wkts, bat_runs, bat_balls, crease = state_at_over(
        json.load(open(raw_path)), st["innings"], st["overs_completed"])
    if total != st["score"]:
        errs.append(f"score drift: level says {st['score']}, data says {total}")
    if wkts != st["wickets"]:
        errs.append(f"wickets drift: level says {st['wickets']}, data says {wkts}")
    for b in st["batters"]:
        dn = b.get("data_name", b["name"])
        if dn not in crease:
            errs.append(f"batter not at crease in data: {dn} (display: {b['name']})")
            continue
        if bat_runs[dn] != b["runs"] or bat_balls.get(dn, 0) != b["balls"]:
            errs.append(
                f"batter figures drift: {b['name']} level says {b['runs']}({b['balls']}), "
                f"data says {bat_runs[dn]}({bat_balls.get(dn, 0)})")
    # rules must agree with the data
    target = st["target"]
    if target - st["score"] != lvl["rules"]["need_to_win"]:
        errs.append("need_to_win does not equal target - score")
    if lvl["rules"]["need_to_tie"] != lvl["rules"]["need_to_win"] - 1:
        errs.append("need_to_tie must be need_to_win - 1")
    return errs


def main():
    files = sorted(glob.glob(os.path.join(LEVELS, "**", "*.json"), recursive=True))
    if not files:
        print("no levels found")
        return 1
    bad = 0
    for f in files:
        errs = check(f)
        rel = os.path.relpath(f, ROOT)
        if errs:
            bad += 1
            for e in errs:
                print(f"FAIL {rel}: {e}")
        else:
            print(f"PASS {rel}")
    print(f"{len(files) - bad}/{len(files)} levels pass")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
