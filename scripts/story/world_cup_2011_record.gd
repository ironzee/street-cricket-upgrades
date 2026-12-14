extends RefCounted
## The published record, never a save or a live draw. Days are local to each host city.
## ICC confirmed fixture order and advancement:
## https://www.icc-cricket.com/news/line-up-and-schedule-for-quarter-finals-confirmed-x1493
## ESPNcricinfo played results and scorecards:
## https://www.espncricinfo.com/icc_cricket_worldcup2011/engine/series/381449.html
const FIXTURES := [
	{"id":"C", "round":"QF", "day":"23 Mar", "city":"Mirpur", "teams":["Pakistan", "West Indies"], "winner":"Pakistan", "margin":"10 wickets", "from":[]},
	{"id":"E", "round":"QF", "day":"24 Mar", "city":"Ahmedabad", "teams":["India", "Australia"], "winner":"India", "margin":"5 wickets", "from":[]},
	{"id":"F", "round":"QF", "day":"25 Mar", "city":"Mirpur", "teams":["New Zealand", "South Africa"], "winner":"New Zealand", "margin":"49 runs", "from":[]},
	{"id":"D", "round":"QF", "day":"26 Mar", "city":"Colombo", "teams":["Sri Lanka", "England"], "winner":"Sri Lanka", "margin":"10 wickets", "from":[]},
	{"id":"SF1", "round":"SF", "day":"29 Mar", "city":"Colombo", "teams":["Sri Lanka", "New Zealand"], "winner":"Sri Lanka", "margin":"5 wickets", "from":["D", "F"]},
	{"id":"SF2", "round":"SF", "day":"30 Mar", "city":"Mohali", "teams":["Pakistan", "India"], "winner":"India", "margin":"29 runs", "from":["C", "E"], "story_id":"pak-ind-2011-mohali-semi", "story_level":80},
	{"id":"FNL", "round":"FINAL", "day":"2 Apr", "city":"Mumbai", "teams":["Sri Lanka", "India"], "winner":"India", "margin":"6 wickets", "from":["SF1", "SF2"], "story_id":"ind-sl-2011-mumbai-final", "story_level":200},
]
