# mv61-map09 handoff to 00

Base bd342142f4b0f2b2e5fc14a2412d8225f6e19158. Branch feat/mv61-map09.
Scope: mechanism_accents.gd and private mechanism_accents.gdshader; owner tests only.

Special supports now receive reversible fog-gold (fall), mint (goal), gray-indigo (gate/lock) stone passes with fine grain. Inlay backing and ink desaturated; shapes/numbers unchanged. Existing next_pass is respected. On cleanup only own pass is removed; no transforms, collision, occluder materials, Host, Runtime, save or project settings edited. No external assets.

Main wrapper audit: spatial_level.gd binds RoadFinish before Accents; RoadFinish excludes gate/mechanism/yellow/goal supports. This module fills those exclusions and skips occupied next_pass. Ordinary blue roads in raw Host evidence are still the RoadFinish owner's responsibility; main wrapper already adds it. Full Shell composition NOT_RUN, so 00 must review final S05_start after integration. API unchanged.

Actual validation: python tests/beta_sprint/mv61_map09/run.py --graphical. Godot 4.7.2 isolated disposable project, OpenGL, hidden process, Dummy audio, no external input. 478 checks PASS, 48 capture records plus ablation images, exit 0. Final evidence E:/godot/qa/mv61-map09-20261231-031711-be765da9. First evidence retained: 031625-75add8ea revealed stone pass hiding fascia; fixed all inlay priorities to 1 beneath digits at 2 and reran. Viewed final face-lock, fork and combined entry images. Includes four camera captures and real Runtime lifecycle/action checks. Human QA and Forward+ NOT_RUN; main Shell integration PENDING_00. No full-scene readability claim.

Owner implementation delivered; cherry-pick delivery SHA, no wiring changes. Final SHA/push verification in delivery message.
