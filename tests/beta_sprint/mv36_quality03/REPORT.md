# MV36 Quality 03 · interrupted actions

Base 03581493550ec1db08970d680f35ef131635e6a0. Run from repo on Windows with Python 3.11+.

    python -B tests/beta_sprint/mv36_quality03/run.py E:/godot/qa/mv36-quality03-NEW

Selected evidence E:/godot/qa/mv36-quality03-04. Godot 4.7.2 D3D12 Forward+,
fixed 60 simulation ticks/s, Dummy audio, private desktop, PID 9076, exit 0.
1088 assertion executions, no failures or runtime diagnostics, no detected
source drift. 18 settled PNGs. Separate stderr unavailable. Report SHA256
5bd3cebeb320fc9518d9281119f90c815877abb4e9feca0eecfd980d35b16e3f.

Each row below passed uninterrupted reference, rapid conflicting taps, Esc
pause/resume, engine focus-out/in notifications plus explicit resume, paused
reset, and main menu plus Continue. Inputs use Input.parse_input_event.
Reset and navigation use Shell methods. After cancellation check spawn before
repeating the original action. Compare HUD text and visibility, active camera
transform and size, player orientation, world, quadrant and next move against
the uninterrupted run. Check pause freeze over 45 ticks.

| Level | Trigger | Recovered move |
|---|---|---|
| L01 | E rotate east | A moves (0,5) to (0,4) |
| S01 | D to gate then Space | inner_gate, Space back, F to source |
| S04 | E from east to south then F | target_b, A to return |

No stuck controls or persistent camera divergence reproduced. Separate probe
confirmed Space activates focused Resume. Sending Esc afterwards pauses again.
See game/shell/visual_01/approved_shell_view.gd show_screen and _focus_initial,
game/shell/game_shell.gd _on_action and handle_shell_input. Pause freeze probes
exclude Space after pause, retaining it during active gameplay bursts.

Prior diagnostics retained separately in -01 through -03. Corrected CanvasLayer
visibility access, menu confirmation and S04 setup (two E taps from east reach
west, outside the south drop permission). No production change.
Import caveat on -04: ThorVG failed importing production/ui/beta_shell_01/icons_source.svg,
a symbol-only sheet. The inherited import exception records this separately.
Only its copied .import changed. No clean asset-import claim.

Temporary unlocked selection fixture, zero completions. No progression, native
Alt-Tab, physical input, actual audio, human QA, release EXE or timing sweep.
Runner adapted from mv35_inter001, reuses mv34_inter001 and mv30_space009.
