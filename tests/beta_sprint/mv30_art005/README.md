# MV30 Art005 — spatial mechanism accents

Owner worktree: `E:/godot/worktrees/mv30-art005`

Branch: `feat/mv30-art005`

Base: `d2dcf255601622e56879d48a1db09d824a831f1b`

The only production addition is
`game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gd`.
It creates its own cached triangle inlays and materials. There are no external
assets, collision objects, new routes, Runtime writes, character edits or changes
to the existing Host's geometry and labels. Research/approval-pending artwork is
not consumed.

## Integration seam for 00

After the actual `spatial_lab` Host has completed `_ready()`:

```gdscript
const MechanismAccents = preload("res://game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gd")
var accents := MechanismAccents.new()
host.add_child(accents)
accents.bind(host)
```

00 owns the wrapper/Host wiring. This branch does not perform that wiring.
`bind()` is idempotent, `close()` disconnects only this consumer, and
`snapshot()` returns detached diagnostic records. A bound Host being freed retires
the consumer; it can also be rebound to a different ready Host.

- Shift gates: broken ring and paired chevrons identify authored points. No
  available/blocked claim is inferred from UI or partial rule checks.
- Face Lock: READY has an open shackle, MATCHED closes it only when the real
  committed mechanism state equals `latched_state`. The stable 0-based
  `required_local_face` remains the source; the existing 1-based numeral stays
  visible after matching. No new six-symbol vocabulary is introduced.
- Perspective edges: single destination uses one arrow; distinct multiple
  destinations use a split mark. Four notches annotate authored/current camera
  identities, not permission. They do not draw the solution or target routes.
- Goal: authored nested diamonds and corner marks; the completed contour follows
  the existing `Goal.is_goal()` query, including its flags and Safety conditions.
- Lock and Goal have four small side inlays on the supporting cube fascia so the
  standing actor need not reveal a floor glyph. These are cosmetic meshes,
  below the support plane, with no collision or walkable surface contract.

Paused presentation is hidden. Scope, commit count and load status are observed;
reload/reset/cancel/world changes and unload retire stale visuals. No animation
timer decides gameplay. Mesh/material resources are cached; unchanged frames do
not rebuild the mark layer.

## Reproduce local checks

```powershell
python tests/beta_sprint/mv30_art005/run.py
python tests/beta_sprint/mv30_art005/run.py --graphical
```

The runner requires the installed **4.7.2** engine at
`E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64_console.exe`.
It copies only the necessary dependencies into a new `E:/godot/qa/mv30-art005-*`
directory, with a separate application profile, then imports that copy. It never
imports the Owner/integration worktree. Graphical checks use an offscreen
SubViewport in a new hidden process positioned outside the desktop, Dummy audio,
and disabled input. They send no OS input and do not manipulate existing windows.

Checks use all five real saved maps, Runtime and Host, natural Presenter/native
completion, wrong/correct face witnesses, reset, pause, world/camera changes,
unload, repeated bind and cross-Host rebinding. Screenshots use the real four
camera actions. Entry ablation removes only this visual consumer at the same
committed state and checks actual image differences. Nonempty image checks reject
blank frames. The `--red-control` option substitutes a no-op consumer only in the
disposable copy; it intentionally exits nonzero and proves the checks detect
missing presentation. It never overwrites the real module.

Owner-local automated checks and rendered evidence do not equal Human QA,
USER_ART_ACCEPTANCE or integration acceptance. The final integration handoff and
remote SHA receipt record those acceptance states separately.
