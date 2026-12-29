# Owner09 road finish handoff

Base: d2dcf255601622e56879d48a1db09d824a831f1b.
Integration: preload path_finish.gd, add instance as a child after spatial_lab is ready, then call bind(host). It watches replacement geometry and applies once per new road mesh. No shared Host edit included.

Only existing walkable cubes are eligible. Gate source/target and mechanism-host cubes, nonwalkable occluders and existing next_pass owners are excluded. Actor/UI/markers are untouched. Original material/color remains live; a low-opacity surface pass adds muted teal/indigo grain, inset rim and side band without changing vertices, silhouette or rules. No external assets or licenses required.

Validation: real five-map Host before/after comparison, Godot 4.8 stable Steam, isolated profile, headless. 44 assertions PASS, exit 0. Evidence E:/godot/qa/mv30-map09-check02/{stdout,stderr}.log. Four ObjectDB leaks were reported at shutdown; provenance not established, strict stderr gate NOT_PASS. First launch check01 was asynchronous and is not acceptance evidence.

Limits: GPU visual/shader compilation and screenshots NOT_RUN; 4.7.2 NOT_RUN. This is a code candidate, not graphical acceptance. 00 should compare road contrast/edge readability in its isolated rendered build before enabling. No input injection, user-window interaction, old save or frozen Art edits. No project imports committed.


## 4.7.2 followup (supersedes earlier NOT_RUN fields)
Real Godot 4.7.2 baseline02 and finish02 each pass44 assertions, exit0/stderr0. Verbose original baseline01 leaks AudioStreamWAV/AudioStreamPlaybackWAV even without bind; finish01 leaks same types. Test reused maps and terminated before asynchronous audio cleanup. Only Owner09 test lifecycle changed: wait after map loads and queue_free Host with cleanup time. Both variants then clean. No evidence of a path-finish resource leak; no public audio/Host patch made or broader audio bug closure claimed.

render02 uses hidden/no-focus root and own-world SubViewport, real Windows OpenGL compatibility GPU renderer. Twelve960x720 PNGs: fiveSurface map pairs plus InnerGate pair reached through real MOVE and SHIFT, natural completion. Exit0/stderr0, Shader compiled. All ten first-run Surface images and finalInner pair inspected: subtle rim/grain, preserved silhouettes/status colors/symbols; no added fake connections. Final render02 preserves formal state across finish application. Evidence hashes in verification_472.json. Old failures/logs preserved externally. No user input injection or user-window operation.

Remaining scope: Forward+/Vulkan and four-camera/motion visual matrix not run; subtle detailing may be less visible on distant roads. Gameplay full matrix not rerun. Integration API unchanged.
