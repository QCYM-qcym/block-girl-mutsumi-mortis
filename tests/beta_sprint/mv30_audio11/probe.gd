extends SceneTree
const Director = preload("res://game/feel/audio/audio_director.gd")
var subject: Node
func _initialize(): call_deferred("run")
func run():
 var mode := "director"
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--mode="): mode = arg.trim_prefix("--mode=")
 if mode.begins_with("plain"):
  subject = AudioStreamPlayer.new()
  subject.stream = AudioStreamWAV.load_from_file("res://production/experimental/game_feel_01/audio/exports/bgm_menu.wav")
  subject.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
  subject.stream.loop_end = int(subject.stream.get_length()*subject.stream.mix_rate)
  root.add_child(subject)
  subject.play()
 elif mode != "empty":
  subject = Director.new()
  root.add_child(subject)
  subject.set_music("menu")
 await create_timer(0.5).timeout
 if mode == "plain_wait": subject.stop()
 if mode == "director_wait": subject.clear()
 if mode.ends_with("_wait"): await create_timer(0.2).timeout
 print("PROBE_MODE ",mode," PLAYING ",subject.playing if mode.begins_with("plain") else (subject.snapshot().playing if subject != null else []))
 quit()
