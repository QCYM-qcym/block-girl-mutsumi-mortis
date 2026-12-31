# MV85 settings drag interruption

Tested 718a34bd21325f17c3cf6d8c36d345976ec8a2ea with Godot 4.7.2 Forward+ on a private desktop. Human QA NOT_RUN. Run from the repository root with a fresh directory:

```
python -B tests/beta_sprint/mv85_qa08/run.py E:/godot/qa/mv85-qa08-new
```

The runner uses the MV84 cache donor and checks imported source hashes before copying. All input originates in the isolated engine. The test emits Window focus signals during a held drag. It does not test Windows task switching, OS pointer capture or immediate focus visibility on return without resizing.

Evidence in `E:/godot/qa/mv85-qa08-1798679000940/menu` includes report.json, process.json, run.log and 46 verified frames. 270 checks passed. An earlier runner count of 42 omitted four frames from the expected total. The rerun verifies each required name.

Both main menu and paused L01 Inner showed the following.

- MV83/84 replay kept the last switch visible after shrinking. Wheel burst stayed at 288 until the first Left revealed master without editing. Held resizes to heights 780/760/800 stayed at offsets 208/228/208. Release stayed at 208 for 36 frames.
- From offset 236 at 960×720, focus loss cleared the drag guard. On regain and resize to 900×780 before mouse-up, master was visible at offset 0. See main_loss_restored.png.
- Esc during drag cleared the guard. After release, focus returned to Settings. Enter reopened on master at 0. Eight Tabs and resizing to 900×700 kept the last switch in view at 290. See pause_close_reopened.png and pause_close_last.png. Cancel preserved settings and play resumed in Inner.

No production change recommended for these paths.
