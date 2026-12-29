# MV30 UI07

Base d2dcf255601622e56879d48a1db09d824a831f1b. Owner paths: menu_view.gd, menu_row.gd, new visual_02/chapter_*.gd and this test directory. Evidence is external E:/godot/qa/mv30-ui07-*, no profile/save or import noise in Git.

Autonomous design choice: retain existing left panel/character/world buttons. Add chapter headers with completed fractions and a quiet progress rail, semantic row badges for locked/completed/last-played, focus/scroll to the real recent playable entry. Main exposes progress only when supplied. Final-page journey copy requires explicit final identity, never merely has_next=false. All action IDs, disabled gating, save warnings and overlays remain controller-owned.

Approved Palette/assets/dependencies remain unchanged; the additional00 request adds a local dark-glass role. Native Control/Button/ScrollContainer and existing motion/Palette are reused. Data payload enhancement for00: main/select get entries/unlocked/completed/recent; complete additionally gets current_id (or explicit is_final_level) and the same catalog. Missing optional fields retain baseline behavior and do not infer saved progress or journey completion.

Additional00 request: pause uses a local144×44 dark translucent surface/light ink inside menu_view only; original pause action remains unchanged. Floating shortcut still requires00 to call `Host.lab_entry.set_floating_surface(true)` in its owned Host. This row API survives Host palette updates. Before/after screenshots are a presentation fixture, not proof the existing Host is already wired.

Window isolation fix: _initialize precedes actual Window initialization, which reset the first runs' flags. Those original606-check records cannot support isolation PASS (reported0,0 / unfocusable=false) and remain untouched. The launcher requests hidden/minimized startup; current capture applies flags after Window creation and after size changes, asserts offscreen30000,30000/nonfocusable/input-disabled at every capture, and rejects a run unless all38 capture records verify this. Human QA remains NOT_RUN.

Verification: real MenuView and real saved catalog, fixture presentation payloads only (no fabricated gameplay Goal or Save claims). Targeted headless RED→GREEN and fresh resolution checks1920×1080/1280×720/960×720. Graphical verification only in an owned offscreen nonfocusable process with isolated profile/no external input. Engine version recorded,4.7.2 integration remains separate if unavailable. Ordinary Owner commit/push/independent remote SHA;00 integrates.
