# MV30 inter001 — Owner local delivery

Owner: 001 / independent world atmosphere. Base:
`d2dcf255601622e56879d48a1db09d824a831f1b`.
Worktree: `E:/godot/worktrees/mv30-inter001`.
Branch: `feat/mv30-inter001`.
Stage: **Owner local COMPLETE**. Integration: **PENDING_00**.
Human QA: **NOT_RUN**. No integration merge or release/tag action.
Final local/remote commit identity is recorded in the external `DELIVERY.json`
after commit and push (a commit cannot contain its own hash).

## Production scope and connection

Only `game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere.gd`,
its shader and same-prefix UID resources are added. All other additions live
under `tests/beta_sprint/mv30_inter001/`. No dependencies or downloaded art.
The shader and scenery are original procedural code using Godot's existing
QuadMesh/ShaderMaterial. No frozen assets are modified.

00 owns wiring. After the existing `add_child(host)` in the formal level's
`_ready()`, with the actual spatial_lab now ready:

```gdscript
var atmosphere := preload("res://game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere.gd").new()
host.add_child(atmosphere)
atmosphere.bind(host)
```

Optional `atmosphere.set_dynamic_enabled(false)` freezes autonomous mist/dust.
Existing Host `_reduced_motion` and `paused` also freeze it automatically.
Committed world changes still choose Surface/Inner palette while frozen.
No shader TIME. Rebinding is idempotent; pending-ready and Runtime observers
are disconnected on rebind/free. As a Host child, the decoration unloads with it.

The follow-up classic reuse request is included in this same branch. 00 may
attach it after `presenter.bind(graph, mover, view, content)` in the shared
`l01_presented.gd` (this Owner did not edit that shared file):

```gdscript
var atmosphere := preload("res://game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere.gd").new()
presenter.add_child(atmosphere)
atmosphere.bind_classic(presenter)
atmosphere.set_dynamic_enabled(not reduced_motion)
```

`bind_classic(presenter: Node3D)` reuses the same shader/quad and reads only
`camera`, `mover.world`, `shift_active`, `source_world`, `target_world` and
`transition_progress`. Enabled palette blending follows the existing Presenter's
smoothstep(0.16, 0.95, progress); disabled dynamics switches palette with the
actual mover world, without decorative interpolation. Classic Shell pause uses
the existing disabled ancestor `process_mode`, which also stops this component.
Classic mode has no dependency on the spatial Runtime or Host private flags.

The distant unlit quad reads the actual orthographic camera and SubViewport
size. It stays behind the spatial subjects, casts no shadows, uses no GI and
receives no fog. It does not sample screen/depth or alter projection, roads,
lighting, character, UI, Runtime, Foundation, saves, settings or InputMap.
Both worlds keep a light lower mist band so existing dark footer ink remains
readable. No signals or gameplay input are fabricated.

## Verification

Engine: **Godot 4.7.2 stable official ed1daf0bf**, console SHA256
`c8f0a6bc45a19b33541501e57f6f7cd972ab18453743266339d495cbbe846643`.
Steam 4.8 was not used. Imports only run in separately copied QA projects;
no import cache or source sidecar noise is committed from other folders.

| Check | Actual result | Evidence directory under E:/godot/qa/ |
|---|---|---|
| Baseline, no module | 10 checks, 0 failures; five formal hosts load | mv30-inter001-final-baseline-20261230-01 |
| RED, before module existed | Expected exit 1, module existence assertion | mv30-inter001-red-20261230-01 |
| Final spatial regression, headless real Runtime | 256 checks, 0 failures; five authored routes reach Goal | mv30-inter001-final-regression-unit-20261230-01 |
| Final spatial regression, real D3D12 Forward+ / RTX 5060 Ti | 422 checks, 0 failures, 63 PNGs | mv30-inter001-final-regression-graphical-20261230-01 |
| Classic RED | Expected exit 1, bind_classic absent | mv30-inter001-classic-red-20261230-01 |
| Classic no-component baseline | 10 checks, 0 failures | mv30-inter001-classic-baseline-20261230-01 |
| Classic real L01-L05 scenes, headless | 985 checks, 0 failures | mv30-inter001-classic-final-unit-20261230-02 |
| Classic real 3D rendering | 978 checks, 0 failures, 30 PNGs | mv30-inter001-classic-final-graphical-20261230-02 |

Graphical coverage: five actual formal wrappers and spatial_lab Hosts; natural
Shift in S01/S03/S05; native camera/fall in authored S04/S05 routes; Reset;
idempotent bind/rebind/free; camera/actor/platform/material/light/Runtime/HUD
invariants. 23,157 opaque subject/HUD interior samples are exactly unchanged
between before/after; anti-aliased edges are allowed to composite with the new
background. Disabled, paused and reduced-motion frame pairs are byte-identical.
Enabled mist/dust produce changed frames while subject signatures remain equal.
Sizes: 1280x720, 1920x1080, 960x720. Measured footer contrast: Surface 8.217:1,
Inner 7.081:1. These measurements do not constitute a human accessibility audit.

Classic coverage uses the five shipped scene instances, their real inherited
3D Presenters, approved art, actual Movement and four-view state. Ten natural
Shift commits cover both directions; intermediate palette samples follow actual
Presenter progress. No world/phase/progress field is assigned by the tests.
Mover/view/assets/materials/actor/camera/Environment/key light/HUD signatures
are unchanged by observation. Before/after opaque foreground interiors match
exactly, using original clear-color exclusion for the low-saturation classic
art. Surface and Inner frozen-frame pairs are byte-identical. Native reset,
disabled motion, invalidation/rebind and inherited Shell pause are covered.
Classic checks include per-frame samples, so the count can vary with frame rate.

Every run uses a fresh snapshot and fresh APPDATA/LOCALAPPDATA/TEMP/TMP paths.
The graphical root window is hidden, unfocusable, offscreen and input-disabled;
only its isolated SubViewport is drawn explicitly. No user windows, external
keyboard/mouse input, old packages or player saves are accessed.

Reproduce with a new, nonexistent evidence directory:

```powershell
python tests/beta_sprint/mv30_inter001/run.py E:/godot/qa/mv30-inter001-recheck-unit unit
python tests/beta_sprint/mv30_inter001/run.py E:/godot/qa/mv30-inter001-recheck-graphical graphical
python tests/beta_sprint/mv30_inter001/run.py E:/godot/qa/mv30-inter001-recheck-classic classic-graphical
```

Each directory contains PROCESS.json, SOURCE_SHA256.json, report.json and raw
stdout/stderr, binding the tested source hashes, executable, PID and result.
The first failed attempts are retained, including test parse/expectation fixes.

## Known limits and next gate

- All four final import runs have zero stderr and engine errors. Final classic
  headless/graphical and spatial headless runs have zero stderr. The final
  spatial graphical run retains the same **4 ObjectDB instances leaked at exit**
  warning (133 bytes) seen without the module; no engine errors. Test teardown
  stops local AudioStreamPlayers and waits 0.12s; production audio is untouched.
  An earlier classic attempt also retained active TEMP_shift_surface/exit_ready
  audio at exit; that attempt is not counted as a clean pass. The first baseline
  also recorded an intermittent existing icons_source.svg/ThorVG import error;
  later clean isolated imports succeeded without changing that source asset.
- Only the supplied orthographic spatial Host and inherited classic 3D Presenter
  contracts are supported. This is a layered
  screen-aligned scenic backdrop, not volumetric fog or world-space scenery;
  this deliberately keeps spatial projections and playable geometry unchanged.
- No broad performance certification, external-input test, integrated Shell
  save/Continue test, new player test or Human QA was run by this line.
- 00 must review the actual images, connect the module, then verify integrated
  Shell entry/return, cold Continue and accessibility settings. Other Owner
  art/environment work may require background palette coordination.
