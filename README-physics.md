# Rooftop XI ball physics (scripts/physics.gd)
Sources: theconversation.com/how-cricket-balls-move-the-science-behind-swing-seam-and-spin-267965 ; news.bbc.co.uk/sport2/hi/cricket/skills/4177934.stm ; dangermouse.net/cricket/batting.html
- Delivery types: fast, swing in/out, seam, yorker, bouncer, slower ball, off spin, leg spin, googly. Each has km/h range, flight arc, swing (late lateral accel), seam kick, turn at the bounce, grip (pace lost off the pitch), weighted line and length.
- Length picks the pitch point and bounce so ball height at the bat matches: yorker ~0.2 m, full ~0.55, good ~0.95, short ~1.55, bouncer ~2.15 (game units).
- Over phases: pace early, spin in the middle, yorkers/slower/bouncers at the death; harder levels mix more.
- Shots: choose_shot picks drive/cut/pull/hook/sweep/glance/loft/defence from aim, height, line. Quality = timing bell (width scales with level) x shot fit to height/line x reach. Miss, edge (late = outside edge, early = inside edge), or clean hit with direction shifted by timing.
- Edges can be caught behind by the keeper; others use fielders.

## Shared flight and fielding (batch-105)

- Leather, tape, and tennis settings and mat, concrete, and grass responses are game tuning, not measured coefficients. Bounce varies with wetness; ground rolling slows by surface. The shared integrator advances the ball during batting and the bowling challenge.
- Fielding forecasts copy that state, advance it without consuming match randomness, and select an arrival point the fielder can reach. Forecast and live substeps differ, so positions need not be bit-for-bit equal. The opposition's bowling-challenge shot preview remains an estimate.
- Flight after blade contact and missed deliveries continues in-world; the collection and throw determine when a fielded shot settles. Geometric wicket-break and both-end run-out checks are separate follow-up work.
