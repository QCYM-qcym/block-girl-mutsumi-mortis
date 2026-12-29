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

## Godot 4.7.2 follow-up on a63a260
Evidence E:/godot/qa/mv30-art05-472-1798569227129, separate from 4.8.
Official ed1daf0bf, RTX 5060 Ti. Same isolated review.gd with --no-focus and explicit --rendering-method gl_compatibility or forward_plus. Both approved characters at all three sizes before and after. Activation, reduced motion and world API passed 6 cases per run. Compatibility alone uses linear tonemapping and lower private stage lighting. No caller changes.
Compatibility clipping fixed locally. Full-frame fraction with all RGB channels >=250 fell from 88.57% to 0.00282% for 1280 Surface and from 18.16% to 0.00228% for Inner. All six final captures below 0.004%. Inspected Surface 1280 and Inner 1024. Compatibility shadows remain stronger than Forward+. Forward+ all six matched pre-change RGB exactly. See comparison.txt for fractions and absolute deltas.
Full menu overlay and levels NOT_RUN. Human QA and integration PENDING. Godot 4.8 not retested.
