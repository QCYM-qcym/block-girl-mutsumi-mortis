# MV30 Art005 independent review

Reviewer scope: read-only inspection of the actual Host/Runtime/geometry contracts, `mechanism_accents.gd`, `test_accents.gd`, and `run.py`; inspection of existing isolated QA reports and rendered images. The reviewer did not run Godot, change production code, or operate a user window.

Code review: **no blocking findings** in the reviewed implementation.

- Runtime access is observational. Lock state uses the explicit committed latch state; Goal uses the existing official query. Gate/camera notches describe authored identity and never claim movement permission.
- Visuals use an independent Host child, real geometry anchors, and the current layer. There are no collision nodes, gameplay actions, platform edits, or gameplay geometry/path changes.
- Commit/scope polling covers reset, cancellation, unload, pause/resume, close/rebind, and Host destruction. Snapshot records are deep copies.
- The original dot overlap was addressed by the 0.048 surface lift. Goal completion also closes outer corner outlines. Independent side fascia anchors avoid inheriting a shifted/scaled top Goal stamp and remain outside the actor footprint.
- Forks are distinguished from single-exit edges using authored distinct destination count. No destination ID or route is exposed by the visual snapshot.

The test suite checks actual saved maps and Runtime witness actions with natural Presenter completion, lifecycle isolation, wrong/correct lock arrival, official Goal results, authored branch counts, pause visibility, and nested snapshot isolation. Graphical checks include actual frame content and same-state module removal ablation rather than reproducing internal stroke vertices. The runner copies an allowlisted source subset into a new QA project/profile and selects the fixed Godot 4.7.2 executable with Dummy audio and disabled Host/GUI input; it does not import the owner or integration project.

Final evidence independently inspected:

- `E:/godot/qa/mv30-art005-20261230-024046-5ae32003`: actual headless report **PASS, 276 checks, zero failed assertions, empty headless stderr**.
- `E:/godot/qa/mv30-art005-20261230-024104-28c9e5cf`: actual graphical report **PASS, 483 checks, 48 captures, zero failed assertions**. The five entry ablations changed **121/142/186/38/186** sampled pixels. The reviewer viewed final `lock_matched_0.png` and `face_lock_lab_goal_0.png`: side lock/Goal markings remain visible beneath an occupied support, and the fascia uses the final 0.6 scale and 0.26 depth.
- Both final source manifests match the current module, test script, and runner byte-for-byte. Module SHA-256: `39524aa6eef0b74f03dc00f571843481cfa3d6d16cd9ae76262b3bc7054d1a11`; test SHA-256: `e1637560b749cceceddc6f62195fa4b1409d8577873ba2c83e9c511901b1b219`; runner SHA-256: `cf21c0ab28a931c13ec05ad46bc893ca74d2b71bf87ebc0ea26d65335ab97714`.

Open **P2 / untriaged lifecycle warning**: the final graphical stderr reports `8 ObjectDB instances were leaked at exit` at engine cleanup. It contains no script/error entry and no test assertion failed. This review has not attributed the warning to the module, shared Host, renderer, or harness, and does not claim a production defect or a clean graphical exit. The final headless stderr is empty. Owner-reported negative-control warnings do not establish causality.

Earlier review findings about hidden center-only Goal changes and single-exit Y glyphs were corrected in the final implementation. Historical runs `023816-f221bdac` (headless, warning present) and `023838-a0b52448` (graphical, smaller 0.4 fascia) remain retained evidence; their PASS results are not used as final-source verification.

Residual limits: player readability/Human QA is **NOT_RUN**, and 00 integration remains pending. The existing shared Host labels and camera composition were not changed by this owner module. No additional Godot process was launched by the reviewer.
