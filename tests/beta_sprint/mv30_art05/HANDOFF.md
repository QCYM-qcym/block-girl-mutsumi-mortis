# MV30 Art05 handoff
Owner: 05. Base d2dcf255601622e56879d48a1db09d824a831f1b.
Branch feat/mv30-art05; worktree E:/godot/worktrees/mv30-art05.

Scope: character_backdrop.gd and showcase_ground.gdshader only, plus owner test.
Preserves approved GLBs, character height/camera/API/gesture actions. Reduces idle motion, direct/specular light energy; adds static broad contact and subtle distant masonry/haze in private viewport. No models, gameplay, controls or project settings changed.
Integration: cherry-pick owner commit; existing character_backdrop preload remains valid. New shader is a required dependency. No new API or caller changes.

Evidence: E:/godot/qa/mv30-art05-20261230-01.
Actual engine 4.8.stable.steam.6b1d9928d, RTX5060Ti, Forward+.
Command: Godot --path <isolated QA copy> --position -20000,-20000 --script res://review.gd.
PASS: six viewport captures, 1280x720/1920x1080/1024x768 x two worlds; reduced-motion pose stability, activation rendering lifecycle, world API. forward.log has six case PASS and no script/shader errors. Approved models imported only into isolated QA project. Hidden offscreen process, no external input.
Visual inspection: Surface 1280 and Inner 1024 opened. Forward+ Surface hair planes remain visible and contact soft. Compatibility exhibited severe clipping: NOT accepted; screenshot files subsequently replaced by Forward+ captures, original compatibility review.log retained.
Stage PARTIAL: actual 4.7.2 NOT_RUN; full menu overlay/button contrast and L01-L05 integration NOT_RUN; Human QA PENDING; Compatibility visual FAIL. No gameplay acceptance claimed.
00 must rerun actual 4.7.2 Forward+ menu with controls at three sizes, focus/pause/reduced-motion lifecycle, and approve final contrast. No resource/master changes, no audio, no third-party assets.
