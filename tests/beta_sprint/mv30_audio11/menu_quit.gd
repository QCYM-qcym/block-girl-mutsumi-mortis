extends SceneTree
func _initialize(): call_deferred("run")
func run():
 var shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
 root.add_child(shell)
 current_scene = shell
 await create_timer(0.5).timeout
 print("ACTUAL_MENU_STATE ",shell.state," MUSIC ",shell.game_feel.audio.snapshot().playing)
 shell.request_quit()
 await create_timer(5.0).timeout
 push_error("Actual Shell request_quit did not exit")
 quit(1)
