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
