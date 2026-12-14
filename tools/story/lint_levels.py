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
EXHIBITIONS = os.path.join(ROOT, "story", "exhibitions")

REQUIRED_TOP = ["id", "chapter", "stop", "match", "title", "start", "rules", "historical", "sources", "remaining_bowlers"]
REQUIRED_START = ["innings", "batting_team", "score", "wickets", "overs_completed", "target", "batters"]
REQUIRED_RULES = ["mode", "need_to_win", "need_to_tie", "legal_balls"]
REQUIRED_SOURCES = ["scorecard", "ball_by_ball", "data"]

# Raw Cricsheet city strings normally match the fixture city. If a record
# names the island instead, allow only the individually verified match,
# raw city, venue and display city here. Do not add a broad alias.
RAW_CITY_EXCEPTIONS = {
    "cricsheet:247467": {
        "raw_city": "St Lucia",
        "city": "Gros Islet",
        "venue": "Beausejour Stadium",
        "raw_venue": "Beausejour Stadium, Gros Islet, St Lucia",
        "source": "https://www.espncricinfo.com/series/icc-world-cup-2006-07-125929/canada-vs-england-11th-match-group-c-247467/full-scorecard",
    },
    "cricsheet:412703": {
        "raw_city": "Barbados",
        "city": "Bridgetown",
        "venue": "Kensington Oval",
        "source": "https://www.icc-cricket.com/news/kensington-oval",
    },
    "cricsheet:247504": {
        "raw_city": "Barbados",
        "city": "Bridgetown",
        "venue": "Kensington Oval",
        "source": "https://www.icc-cricket.com/news/kensington-oval",
    },
    "cricsheet:412680": {
        "raw_city": "St Lucia",
        "city": "Gros Islet",
        "venue": "Beausejour Stadium",
        "raw_venue": "Beausejour Stadium, Gros Islet, St Lucia",
        "source": "https://www.espncricinfo.com/series/icc-world-twenty20-2010-412671/bangladesh-vs-pakistan-4th-match-group-a-412680/full-scorecard",
    },
    "cricsheet:412689": {
        "raw_city": "Barbados",
        "city": "Bridgetown",
        "venue": "Kensington Oval",
        "raw_venue": "Kensington Oval",
        "source": "https://www.icc-cricket.com/news/kensington-oval",
    },
    "cricsheet:412698": {
        "raw_city": "St Lucia",
        "city": "Gros Islet",
        "venue": "Beausejour Stadium",
        "raw_venue": "Beausejour Stadium, Gros Islet, St Lucia",
        "source": "https://www.espncricinfo.com/series/icc-world-twenty20-2010-412671/england-vs-new-zealand-22nd-match-group-e-412698/full-scorecard",
    },
    "cricsheet:412693": {
        "raw_city": "Barbados",
        "city": "Bridgetown",
        "venue": "Kensington Oval",
        "source": "https://www.icc-cricket.com/news/kensington-oval",
    },
    "cricsheet:412678": {
        "raw_city": "Guyana",
        "city": "Providence",
        "venue": "Providence Stadium",
        "raw_venue": "Providence Stadium, Guyana",
        "source": "https://www.espncricinfo.com/series/icc-world-twenty20-2010-412671/new-zealand-vs-sri-lanka-1st-match-group-b-412678/full-scorecard",
    },
    "cricsheet:533288": {
        "raw_city": None,
        "city": "Pallekele",
        "venue": "Pallekele International Cricket Stadium",
        "source": "https://www.espncricinfo.com/series/icc-world-twenty20-2012-13-531597/england-vs-new-zealand-17th-match-group-1-533288/full-scorecard",
    },
    "cricsheet:533283": {
        "raw_city": None,
        "city": "Pallekele",
        "venue": "Pallekele International Cricket Stadium",
        "source": "https://www.espncricinfo.com/series/icc-world-twenty20-2012-13-531597/bangladesh-vs-pakistan-12th-match-group-d-533283/full-scorecard",
    },
}


# This ground has two spellings in the sources. Keep the raw record intact.
def venue_matches(level, info, source_ref):
    display = level["stop"]["venue"]
    raw = info.get("venue", "")
    if display in raw:
        return True
    return (
        source_ref in {"cricsheet:1415735", "cricsheet:1415742", "cricsheet:1415745"}
        and display == "Daren Sammy National Cricket Stadium"
        and raw == "Darren Sammy National Cricket Stadium, Gros Islet, St Lucia"
        and info.get("city") == "Gros Islet"
        and level["sources"].get("venue_location") == "https://www.icc-cricket.com/tournaments/t20cricketworldcup/fans/venues/daren-sammy-cricket-ground"
    )


def city_matches(level, info, source_ref):
    expected = level["stop"]["city"].split(",")[0]
    raw_city = info.get("city")
    if expected == raw_city:
        return True
    exception = RAW_CITY_EXCEPTIONS.get(source_ref)
    return (
        exception is not None
        and raw_city == exception.get("raw_city")
        and expected == exception.get("city")
        and level["stop"].get("venue") == exception.get("venue")
        and info.get("venue") == exception.get("raw_venue", exception.get("venue"))
        and level["sources"].get("venue_location") == exception.get("source")
    )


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
    if "gameplay_only_bowlers" in lvl and not (
        ref == "cricsheet:433606" and lvl.get("id") == "ind-sl-2011-mumbai-final"
        and lvl.get("chapter") == "odi-world-cup"
    ):
        errs.append("gameplay-only bowling is not supported for this fixture")
    if not ref.startswith("cricsheet:"):
        errs.append(f"unknown data source: {ref}")
        return errs
    raw_path = os.path.join(RAW, ref.split(":", 1)[1] + ".json")
    if not os.path.exists(raw_path):
        errs.append(f"raw data file missing: {raw_path}")
        return errs

    st = lvl["start"]
    with open(raw_path) as src:
        raw = json.load(src)
    inn = raw["innings"][st["innings"] - 1]
    info = raw["info"]
    completed = st["overs_completed"]
    total, wkts, bat_runs, bat_balls, _ = state_at_over(raw, st["innings"], completed)
    next_overs = [o for o in inn["overs"] if o["over"] >= completed and o["deliveries"]]
    if not next_overs or next_overs[0]["over"] != completed:
        return errs + ["no recorded next delivery at this checkpoint"]
    first = next_overs[0]["deliveries"][0]
    expected_roles = {True: first["batter"], False: first["non_striker"]}
    actual_roles = {b.get("on_strike"): b.get("data_name") for b in st["batters"]}
    if len(st["batters"]) != 2 or expected_roles != actual_roles:
        errs.append("opening striker or partner differs from the first recorded delivery")
    crease = expected_roles.values()
    target_record = inn.get("target", {})
    legal_used = sum(legal(d) for o in inn["overs"] if o["over"] < completed for d in o["deliveries"])
    legal_per_over = info["balls_per_over"]
    odi = os.path.basename(os.path.dirname(path)) == "odi-world-cup"
    if odi:
        if lvl["chapter"] != "odi-world-cup" or info.get("match_type") != "ODI" or info.get("overs") != 50 or target_record.get("overs", 50) != 50 or legal_per_over != 6:
            errs.append("ODI World Cup chapter requires a cited full 50-over ODI chase")
        expected_over_numbers = list(range(completed, 50))
        recorded_overs = [o["over"] for o in next_overs]
        if ref == "cricsheet:433606" and lvl.get("id") == "ind-sl-2011-mumbai-final":
            # The actual win ends at 48.2. Only the entirely unbowled 50th
            # gets a separate simulated role, never a historical bowler.
            replay = [d for o in inn["overs"] for d in o["deliveries"]]
            if (completed != 46 or recorded_overs != expected_over_numbers[:-1]
                    or sum(legal(d) for d in replay) != 290
                    or info["outcome"].get("winner") != inn["team"]
                    or sum(d["runs"]["total"] for d in replay) < target_record.get("runs", float("inf"))
                    or lvl.get("gameplay_only_bowlers") != [{"over": 50, "name": "Simulated"}]):
                errs.append("Mumbai final requires exact recorded overs 47–49 and only a separately labeled simulated 50th")
        elif recorded_overs != expected_over_numbers:
            errs.append("ODI needs source bowlers for every remaining over; do not invent overs after an early finish")
        assigned = [row["data_name"] for row in lvl["remaining_bowlers"]]
        if any(a == b for a, b in zip(assigned, assigned[1:])):
            errs.append("ODI bowler assignment cannot repeat in consecutive overs")
    if legal_used != completed * legal_per_over:
        errs.append("checkpoint does not follow the expected number of completed legal balls")
    if st["target"] != target_record.get("runs"):
        errs.append("target differs from the delivery record")
    if lvl["rules"]["legal_balls"] != target_record.get("overs", info.get("overs", 0)) * legal_per_over - legal_used:
        errs.append("legal balls remaining differ from the delivery record")
    if st["batting_team"] != inn["team"] or st.get("bowling_team") not in set(info["teams"]) - {inn["team"]}:
        errs.append("batting or bowling team differs from the delivery record")
    if lvl["match"]["date"] not in info["dates"] or set(lvl["match"]["teams"]) != set(info["teams"]):
        errs.append("event date or teams differ from the delivery record")
    if not venue_matches(lvl, info, ref) or not city_matches(lvl, info, ref):
        errs.append("historical venue or city differs from the delivery record")
    expected_bowlers = {o["over"] + 1: {d["bowler"] for d in o["deliveries"]} for o in next_overs}
    supplied = {r["over"]: r["data_name"] for r in lvl["remaining_bowlers"]}
    if len(supplied) != len(lvl["remaining_bowlers"]) or any(expected_bowlers.get(k) != {v} for k, v in supplied.items()) or set(supplied) != set(expected_bowlers):
        errs.append("over-by-over bowler assignments differ from the delivery record")
    for r in lvl["remaining_bowlers"]:
        first_name = r.get("full_name", r["data_name"]).split()[0]
        # This scorecard has two Mitchells in the remaining overs. Keep
        # their bowling figures and single-token labels distinct.
        if ref == "cricsheet:951337" and r["data_name"] == "MJ Santner" and r.get("full_name") == "Mitchell Santner":
            first_name = "Santner"
        # This scorecard has a Ryan on each side of the closing overs. Keep
        # their single-token labels distinct.
        if ref == "cricsheet:355991" and r["data_name"] == "RJ Sidebottom" and r.get("full_name") == "Ryan Sidebottom":
            first_name = "Sidebottom"
        # This scorecard has a Craig on each side of the closing overs. Keep
        # their single-token labels distinct.
        if ref == "cricsheet:1273722" and r["data_name"] == "CA Young" and r.get("full_name") == "Craig Young":
            first_name = "Young"
        # This scorecard has a Chris on each side of the closing overs. Keep
        # their single-token labels distinct.
        if ref == "cricsheet:951331" and r["data_name"] == "CJ Jordan" and r.get("full_name") == "Chris Jordan":
            first_name = "Jordan"
        # Pakistan's closing attack here has three Mohammads. Keep their
        # bowling figures and single-token labels distinct.
        if ref == "cricsheet:412680" and r["data_name"] == "Mohammad Amir" and r.get("full_name") == "Mohammad Amir":
            first_name = "Amir"
        if ref == "cricsheet:412680" and r["data_name"] == "Mohammad Sami" and r.get("full_name") == "Mohammad Sami":
            first_name = "Sami"
        # Pakistan's closing attack here has three Mohammads. Keep their
        # bowling figures and single-token labels distinct.
        if ref == "cricsheet:412689" and r["data_name"] == "Mohammad Asif" and r.get("full_name") == "Mohammad Asif":
            first_name = "Asif"
        if ref == "cricsheet:412689" and r["data_name"] == "Mohammad Amir" and r.get("full_name") == "Mohammad Amir":
            first_name = "Amir"
        if r["name"] != first_name:
            errs.append("bowler display must be the verified first name or a source-verified collision label")
            break
    winner = info["outcome"].get("winner")
    regulation = "tied" if info["outcome"].get("result") == "tie" else "win" if winner == inn["team"] else "loss" if winner else None
    final_deliveries = [d for o in inn["overs"] for d in o["deliveries"]]
    final_score = sum(d["runs"]["total"] for d in final_deliveries)
    final_wickets = sum(len(d.get("wickets", [])) for d in final_deliveries)
    final_balls = sum(legal(d) for d in final_deliveries)
    if odi:
        regulation = "win" if final_score >= st["target"] else "tied" if final_score == st["target"] - 1 else "loss"
        if info["outcome"].get("result") == "tie" and regulation != "tied":
            errs.append("recorded ODI tie does not reconcile with the regulation chase")
        if info["outcome"].get("eliminator"):
            decider = hist.get("eliminator", {})
            eliminator = [i for i in raw["innings"] if i.get("super_over") is True]
            scores = {i["team"]: sum(d["runs"]["total"] for o in i["overs"] for d in o["deliveries"]) for i in eliminator}
            if decider.get("method") != "boundary_countback" or not decider.get("source", "").startswith("https://www.icc-cricket.com/") or decider.get("winner") != info["outcome"]["eliminator"] or decider.get("super_over_scores") != scores or len(scores) != 2:
                errs.append("historical ODI tiebreak scores or winner differ from the delivery record")
    if "finish" in hist and hist["finish"] != {"score": final_score, "wickets": final_wickets, "legal_balls": final_balls}:
        errs.append("historical final score, wickets or legal balls differ from the delivery record")
    if regulation != hist.get("outcome"):
        errs.append("historical regulation outcome differs from the delivery record")
    if total != st["score"]:
        errs.append(f"score drift: level says {st['score']}, data says {total}")
    if wkts != st["wickets"]:
        errs.append(f"wickets drift: level says {st['wickets']}, data says {wkts}")
    for b in st["batters"]:
        dn = b.get("data_name", b["name"])
        if dn not in crease:
            errs.append(f"batter not at crease in data: {dn} (display: {b['name']})")
            continue
        if bat_runs.get(dn, 0) != b["runs"] or bat_balls.get(dn, 0) != b["balls"]:
            errs.append(
                f"batter figures drift: {b['name']} level says {b['runs']}({b['balls']}), "
                f"data says {bat_runs.get(dn, 0)}({bat_balls.get(dn, 0)})")
    # rules must agree with the data
    target = st["target"]
    if target - st["score"] != lvl["rules"]["need_to_win"]:
        errs.append("need_to_win does not equal target - score")
    if lvl["rules"]["need_to_tie"] != lvl["rules"]["need_to_win"] - 1:
        errs.append("need_to_tie must be need_to_win - 1")

    # batting card: full XI, out batters' figures from the data, valid crease
    bc = lvl.get("batting_card")
    if not bc:
        errs.append("missing batting_card (story sessions play with the real XI)")
        return errs
    xi = bc.get("xi", [])
    if len(xi) != 11:
        errs.append(f"batting_card.xi must have 11 names, has {len(xi)}")
    if not lvl.get("bowling_xi") or len(lvl["bowling_xi"]) != 11:
        errs.append("bowling_xi must have 11 names")
    si, pi = bc.get("striker_index", -1), bc.get("partner_index", -1)
    if not (0 <= si < len(xi) and 0 <= pi < len(xi) and si != pi):
        errs.append("striker/partner index out of range")
    else:
        crease_names = {xi[si], xi[pi]}
        level_names = {b["name"] for b in st["batters"]}
        if not any(b["name"] == xi[si] and b.get("on_strike") is True for b in st["batters"]):
            errs.append("batting card starts the wrong player on strike")
        if crease_names != level_names:
            errs.append(f"crease mismatch: card {sorted(crease_names)} vs start.batters {sorted(level_names)}")
    # Z's display rule: player-facing names are single tokens (first/short
    # name); full identity lives only in data_name / xi_full for verification.
    # First-name display is a style choice, not legal clearance.
    disp = list(xi) + list(lvl.get("bowling_xi", [])) + [b["name"] for b in st["batters"]] + [o["name"] for o in bc.get("out", [])]
    for nm in disp:
        if len(str(nm).split()) != 1:
            errs.append(f"display name must be a single token: {nm!r}")
    # out batters' figures must match the raw record
    real_runs, real_balls, dismissed = {}, {}, []
    for ov in inn["overs"]:
        if ov["over"] >= st["overs_completed"]:
            break
        for dl in ov["deliveries"]:
            real_runs[dl["batter"]] = real_runs.get(dl["batter"], 0) + dl["runs"]["batter"]
            if legal(dl):
                real_balls[dl["batter"]] = real_balls.get(dl["batter"], 0) + 1
            for w in dl.get("wickets", []):
                dismissed.append(w["player_out"])
    out_rows = bc.get("out", [])
    out_data_names = [o.get("data_name", o["name"]) for o in out_rows]
    if len(out_data_names) != len(dismissed) or set(out_data_names) != set(dismissed):
        errs.append("dismissed batters must be present exactly once at the checkpoint")
    if len(set(xi)) != len(xi):
        errs.append("batting display names must be distinct for live-card scoring")
    if 0 <= si < len(xi) and 0 <= pi < len(xi) and si != pi:
        appeared = [o["name"] for o in out_rows] + [xi[si], xi[pi]]
        if len(appeared) != len(set(appeared)) or set(xi[:max(si, pi) + 1]) != set(appeared):
            errs.append("the batting order would skip or replay a player when the next wicket falls")
    for ob in out_rows:
        dn = ob.get("data_name", ob["name"])
        if dn not in dismissed:
            errs.append(f"card says out but data does not: {ob['name']}")
        # A non-striker can be run out before facing their first delivery.
        elif real_runs.get(dn, 0) != ob["runs"] or real_balls.get(dn, 0) != ob["balls"]:
            errs.append(
                f"out figures drift: {ob['name']} card says {ob['runs']}({ob['balls']}), "
                f"data says {real_runs.get(dn, 0)}({real_balls.get(dn, 0)})")
    return errs


def check_exhibition(item, path):
    """A separately authored chase, never a sourced or purported historic match."""
    with open(path) as src:
        level = json.load(src)
    allowed = {"id", "title", "start", "rules", "hud_team", "batting_card", "remaining_bowlers", "exhibition"}
    if item.get("historical") is not False or set(level) != allowed or set(item) & {"venue", "match", "sources"}:
        return ["fictional exhibition contains historical or unexpected fields"]
    if level["id"] != item.get("id"):
        return ["fictional exhibition ID differs from manifest"]
    try:
        teams, start, rules, card = (level[k] for k in ("exhibition", "start", "rules", "batting_card"))
        if set(teams) != {"home", "away"} or not all(isinstance(n,str) and n.strip() for n in teams.values()) or teams["home"] == teams["away"]:
            return ["fictional exhibition needs two distinct invented teams"]
        if item.get("matchup") != f"{teams['home']} vs {teams['away']}":
            return ["fictional exhibition card teams must match the fixture"]
        if set(start) != {"score", "wickets", "overs_completed", "target", "batters"}:
            return ["fictional starting state includes unexpected details"]
        score, wickets, overs, target = (start[k] for k in ("score", "wickets", "overs_completed", "target"))
        if any(type(x) is not int for x in (score, wickets, overs, target)) or not (0 <= score < target and 0 <= wickets < 10 and 0 <= overs < 20):
            return ["fictional exhibition needs a valid chase state"]
        if rules != {"mode":"chase", "need_to_win":target-score, "need_to_tie":target-score-1, "legal_balls":(20-overs)*6}:
            return ["fictional chase arithmetic does not match its starting state"]
        xi = card["xi"]
        si, pi = card["striker_index"], card["partner_index"]
        roles = {b['on_strike']: b['name'] for b in start['batters']}
        outs = [b['name'] for b in card['out']]
        if len(xi) != 11 or len(set(xi)) != 11 or not (0 <= si < 11 and 0 <= pi < 11 and si != pi):
            return ["fictional exhibition needs an unambiguous invented lineup"]
        if len(start['batters']) != 2 or roles != {True:xi[si],False:xi[pi]} or len(outs) != wickets or len(set(outs)) != wickets or set(outs) & set(roles.values()) or set(xi[:max(si,pi)+1]) != set(outs) | set(roles.values()):
            return ["fictional exhibition lineup, active players and wickets must agree"]
        bow = level['remaining_bowlers']
        if [b['over'] for b in bow] != list(range(overs+1,21)) or any(set(b) != {'over','name'} for b in bow):
            return ["fictional exhibition requires one invented bowler role per remaining over"]
        if any(not isinstance(n,str) or len(n.split()) != 1 for n in xi + [b['name'] for b in bow]):
            return ["fictional names must be single display tokens"]
    except (TypeError, KeyError, IndexError, ValueError):
        return ["malformed fictional exhibition fixture"]
    return []


def check_manifest():
    """Campaign numbering: one canonical ordered path, unique stable ints."""
    errs = []
    mp = os.path.join(ROOT, "story", "manifest.json")
    man = json.load(open(mp))
    seen = {}
    for chap in man.get("chapters", []):
        for lvl in chap.get("levels", []):
            if lvl.get("presentation", {}).get("time_of_day") not in {"day", "golden", "sunset", "dusk", "night"}:
                errs.append(f"{lvl.get('id')}: missing or unknown cosmetic time_of_day")
            cl = lvl.get("campaign_level")
            if not isinstance(cl, int) or cl < 1:
                errs.append(f"{lvl.get('id')}: campaign_level must be a positive int")
                continue
            if cl in seen:
                errs.append(f"campaign_level {cl} used by both {seen[cl]} and {lvl.get('id')}")
            seen[cl] = lvl.get("id")
            kind = lvl.get("historical")
            if type(kind) is not bool:
                errs.append(f"{lvl.get('id')}: historical must be explicitly true or false")
                continue
            folder = LEVELS if kind else EXHIBITIONS
            lp = os.path.join(folder, chap.get("id", ""), str(lvl.get("id")) + ".json")
            if not os.path.exists(lp):
                errs.append(f"manifest entry has no level file: {lp}")
            elif not kind:
                errs.extend(f"{lvl.get('id')}: {err}" for err in check_exhibition(lvl,lp))
    return errs


def main():
    files = sorted(glob.glob(os.path.join(LEVELS, "**", "*.json"), recursive=True))
    if not files:
        print("no levels found")
        return 1
    bad = 0
    merrs = check_manifest()
    for e in merrs:
        print(f"FAIL story/manifest.json: {e}")
        bad += 1
    if not merrs:
        print("PASS story/manifest.json (campaign numbering)")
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
