"""Reuse MV80/MV84 unchanged production staging. Adapt only test paths and expectations."""
from pathlib import Path
import sys

here = Path(__file__).resolve().parent
if len(sys.argv) != 3 or sys.argv[2] not in ("menu", "levels", "rapid"):
    sys.exit("run.py FRESH_LABEL menu|levels|rapid")
menu = sys.argv[2] == "menu"
suite = "mv84" if menu else "mv80"
runner = here.parent / (suite + "_audio11") / "run.py"
source = runner.read_text(encoding="utf8")
if menu:
    # Remove the old experimental patch altogether. Production is already wired.
    source = source[:source.index('if mode == "candidate":')] + source[source.index('director = "game/'):]
    source = source.replace('("baseline","candidate")', '("menu",)')
elif sys.argv[2] == "levels":
    sys.argv.pop()
source = source.replace(suite+"-audio11-", "mv85-audio11-")
needle = 'director = "game/feel/audio/audio_director.gd"'
assert source.count(needle) == 1
source = source.replace(needle, "adapt(project)\n" + needle)


def adapt(project):
    folder = project / "tests/beta_sprint" / (suite + "_audio11")
    for path in folder.glob("*.gd"):
        gd = path.read_text(encoding="utf8").replace(suite+"-audio11-", "mv85-audio11-")
        if menu:
            gd = gd.replace('candidate=campaign_stage=="candidate"', 'candidate=campaign_stage=="menu"')
            anchor = '	await trial(0,"space",config[0])'
            assert gd.count(anchor) == 1
            gd = gd.replace(anchor, anchor+'\n		await burst(config[0])')
            gd += (here/"burst.gd.inc").read_text(encoding="utf8")
        elif path.name == "edge.gd":
            anchors = {
                '		game=shell.adapter.level': """		shell.pause_game()
		shell.open_settings()
		shell.game_feel.ui.buttons.muted.button_pressed=true
		shell.save_settings()
		shell.resume_game()
		check(AudioServer.is_bus_mute(0),"muted before route")
		game=shell.adapter.level""",
                '		await action("next")\n		check(result.playing and result.get_stream_playback()': """		check(AudioServer.is_bus_mute(0),"muted result")
		await action("next")
		check(AudioServer.is_bus_mute(0),"muted next")
		check(result.playing and result.get_stream_playback()""",
                '	elif campaign_stage=="expired":': """		check(AudioServer.is_bus_mute(0),"muted menu")
		var menu:AudioStreamPlayer=audio.get_node("music_menu")
		var playback:=menu.get_stream_playback()
		shell.open_settings()
		shell.game_feel.ui.buttons.muted.button_pressed=false
		shell.save_settings()
		await delay(0.85)
		check(not AudioServer.is_bus_mute(0) and peak()>-100,"audible after unmute")
		check(menu.get_stream_playback()==playback and audio.snapshot().playing==["music:menu"],"same menu after unmute")
		playback=null
	elif campaign_stage=="expired":"""
            }
            for anchor, replacement in anchors.items():
                assert gd.count(anchor)==1
                gd = gd.replace(anchor, replacement)
        path.write_text(gd,encoding="utf8",newline="\n")


exec(compile(source, str(runner), "exec"), {"__file__":str(runner), "adapt":adapt})
