# Owner09 road finish handoff

Base: d2dcf255601622e56879d48a1db09d824a831f1b.
Integration: preload path_finish.gd, add instance as a child after spatial_lab is ready, then call bind(host). It watches replacement geometry and applies once per new road mesh. No shared Host edit included.

Only existing walkable cubes are eligible. Gate source/target and mechanism-host cubes, nonwalkable occluders and existing next_pass owners are excluded. Actor/UI/markers are untouched. Original material/color remains live; a low-opacity surface pass adds muted teal/indigo grain, inset rim and side band without changing vertices, silhouette or rules. No external assets or licenses required.

Validation: real five-map Host before/after comparison, Godot 4.8 stable Steam, isolated profile, headless. 44 assertions PASS, exit 0. Evidence E:/godot/qa/mv30-map09-check02/{stdout,stderr}.log. Four ObjectDB leaks were reported at shutdown; provenance not established, strict stderr gate NOT_PASS. First launch check01 was asynchronous and is not acceptance evidence.

Limits: GPU visual/shader compilation and screenshots NOT_RUN; 4.7.2 NOT_RUN. This is a code candidate, not graphical acceptance. 00 should compare road contrast/edge readability in its isolated rendered build before enabling. No input injection, user-window interaction, old save or frozen Art edits. No project imports committed.
