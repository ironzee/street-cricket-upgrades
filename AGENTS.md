# Rules for AI agents working on Rooftop XI (read first, every time)

This is the owner's standing rule. It applies to every agent and every session.

1. All development goes through the GitHub repo `ironzee/street-cricket-upgrades`. No work lives only on a machine.
2. Work on a branch, never directly on `dev`. One branch per piece of work.
3. Land changes through a pull request onto `dev`. The owner has said merging is allowed without asking: after QA passes (regression run with 0 script errors, a screenshot of the change), merge your own PR onto `dev`, then rebuild from `dev` and republish the test URL https://rooftopxi-200-eb1ad210.surge.sh. Checksum-verify every published file.
4. Do not touch the original repo `ironzee/street-cricket` or the live build https://rooftopxi-a6167cb728e6.surge.sh while doing upgrades work. They stay as they are.
5. Free tools only. No spend, no new accounts without the owner's yes.
6. The look must match the mockups. Keep the pitch clean: no floating text over the field, commentary is audio only.
7. Report each landed change with a screenshot, and be honest about what is verified and what is not. The owner tests on a real iPhone.
8. Update `CHANGELOG.md` with each change.
9. Visual target: the pictures in `art/mockups/` (see its README). UI, art and lighting work should match them.

## 3D object creation: Forma / Sculta (the owner asked for this, Dec 9)

Use it for static props and building pieces (water tanks, AC units, crates, stumps, planters). It is a free, pure-Rust headless modeling tool. The repo is https://github.com/wrong-nebula/forma (the project now calls itself Sculta, npm package `sculta-3d`, GPL-3.0-or-later, v0.4.6 tested).

Run (no install, no account, needs node):

    npx -y sculta-3d@0.4.6 eval --strict --scene --out prop.glb --render prop.png <<'EOF'
    tank = cyl(0.8, 1.2, segs=16, z0=1.6) | mat("tank_teal", color=(0.30, 0.50, 0.50), metallic=0.1, roughness=0.7)
    legs = box(0.1, 0.1, 1.6, at=[(0.6,0.6,0.8), (-0.6,0.6,0.8), (-0.6,-0.6,0.8), (0.6,-0.6,0.8)]) | mat("legs", color=(0.35,0.3,0.28), metallic=0.3, roughness=0.8)
    EOF

- Always pass `--scene` for multi-part props or only the last part exports. Axes are Z-up in the tool, the GLB is Y-up (Godot imports it correctly).
- Check the PNG render (4 views) before using the GLB. Output must say `WT=ok` (watertight).
- List comprehensions only work over `range(...)`; for a set of positions pass `at=[(x,y,z), ...]` to a primitive.
- Where to read more in that repo: `SKILL.md` (syntax cheat sheet and recipes), `AGENTS.md` (agent integration guide), `llms.txt` (index), `docs/agent-setup.md` (MCP setup).
- Limits: flat polyhedral solids with simple PBR colours. No rigging or animation, so characters stay procedural in `teen.gd`. Nothing is wired into the game yet: a prop GLB goes under `art/props/` and is loaded as a scene, then it needs a visual check against `art/mockups/`.
- Licence: the tool is GPL-3.0. We run it as a separate command line tool and do not bundle or link its code, so the repo and game are not affected. Do not copy its source into this repo. Models it outputs are ours.

## QA and build tools (adopted Dec 9, owner: "do what you think is best")

All free and permissively licensed (MIT/Apache-2.0). Run them before you merge.

1. **gdUnit4 v6.2.3** (MIT, in `addons/gdUnit4`, tests in `test/`). Cricket rule tests: `G=/path/to/godot test/run_tests.sh`. Add a test in `test/` whenever you change rules in `scripts/physics.gd` or similar logic (pure logic classes are easy to test: `Physics.new()` with a seeded `rng`). The addon and tests are excluded from the web export.
2. **Playwright + pixelmatch** (Apache-2.0 / ISC) in `tools/qa/`. Opens the published or local web build in real Chrome, screenshots it, lists console errors, and diffs two screenshots. See `tools/qa/README.md`. It is Chrome with software WebGL, not iPhone Safari, so it never replaces phone testing.
3. **godot-ci** (MIT), `.github/workflows/web-export.yml`: GitHub Actions runs the gdUnit4 tests and a web export on every push and PR to `dev` with the `barichello/godot-ci:4.7.2` image. It only builds and tests. Publishing to surge stays a manual step with the checksum check.
4. **glTF-Transform** (MIT) for prop GLBs from Forma: `npx -y @gltf-transform/cli@4.5.1 optimize in.glb out.glb --compress false`. Always `--compress false`: Godot 4.7 cannot import `EXT_meshopt_compression` (tested, the import fails).
