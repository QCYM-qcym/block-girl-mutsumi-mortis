# MV30 inter001 — world atmosphere

Owner: 001, base `d2dcf255601622e56879d48a1db09d824a831f1b`.
Exclusive production scope: `game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere*`.

The supplied task authorizes autonomous implementation and fixes the interface:
`extends Node`, `bind(host: Node) -> void`. Integration wiring belongs to 00.

Design: an unlit, shadow-free background quad behind the actual spatial scene,
aligned by reading its orthographic camera. A procedural shader supplies a quiet
teal/indigo sky, distant silhouettes, soft mist and sparse luminous dust. It has
an explicit phase uniform, never shader TIME. The module reads committed world,
pause and reduced-motion state; it never calls Runtime mutators or changes
camera, lighting, geometry, actor, UI, settings or saves. No external assets.
CanvasLayer was considered but does not by itself establish depth isolation from
3D; a depth-tested distant quad avoids requiring any Environment/viewport edits.

- [x] Verify clean baseline and five actual spatial maps in an isolated snapshot.
- [x] RED: module contract test fails because the module does not exist.
- [x] Implement idempotent binding, read-only world selection, explicit dynamics,
      lifecycle cleanup, procedural background shader.
- [x] GREEN: test all five actual hosts, natural world shift/reset, rebind/unload,
      paused/reduced/disabled motion, camera/material/Runtime invariants.
- [x] Render before/after frames in an offscreen SubViewport using a hidden,
      unfocusable, input-disabled process; compare subject pixels and frozen frames.
- [x] Audit allowlist and sizes. Commit/push verification is recorded after the
      delivery commit in external DELIVERY.json. Human QA and integrated
      acceptance remain NOT_RUN/PENDING.

Follow-up reuse request: preserve the completed spatial stage (commit
9266853a7138e5690319b66f1fd9c96b5d5e8a45), add bind_classic(presenter: Node3D)
in the same module, read only existing camera/mover/world/transition fields,
and leave L01-L05 shared wiring to 00. Classic RED is recorded before adding
the entry point. Final classic tests use all five actual scenes and ten natural
Shift commits; repeat the full spatial headless/graphical regression afterwards.
