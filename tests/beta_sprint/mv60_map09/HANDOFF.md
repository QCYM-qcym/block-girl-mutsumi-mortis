# mv60-map09 / 00 handoff

Base b90cff71155519c512a0c83b149800dec9a4df35; branch feat/mv60-map09.
Only production change: game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gd.
Adds lock rivet marks, READY double bars and MATCHED check, plus 0.24s sine settle from 94% to full size on committed lock state change in the same presentation scope. Only stamp geometry scales; target digits remain fixed. Existing palette and anchor/layout untouched. Node-bound tweens retire with stamps. API/binding unchanged; no new assets or licenses.

Verification: python tests/beta_sprint/mv60_map09/run.py --graphical. Reused existing mv30_art005 real Host/Runtime harness, copied into owner test scope. Godot 4.7.2 isolated disposable project, hidden offscreen OpenGL viewport, Dummy audio, no OS input. 478 checks PASS, 48 capture records plus entry ablation images; exit 0, graphical stderr empty. Checks include formal actions, four cameras, locks/goals and lifecycle. Evidence E:/godot/qa/mv60-map09-20261231-025825-32582821; hashes evidence.json. Viewed lock_wrong_0 and lock_matched_0/2; new inlays do not cover target numbers. q2 retains existing scene roof occlusion of status text (outside owner scope); this is not a global label-readability PASS. Static screenshots do not validate subjective motion quality; Human QA PENDING, Forward+ NOT_RUN. Before/after evidence is accent ablation, not prior-version pixel comparison.

Stage COMPLETE within module scope; integration PENDING_00. No Runtime, save, project settings, frozen art or map changes. 00 cherry-pick the delivery commit; no new wiring required. Full SHA and push verification are in final delivery. Stop after handoff.
