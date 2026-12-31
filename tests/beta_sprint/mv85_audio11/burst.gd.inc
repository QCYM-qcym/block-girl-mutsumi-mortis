
func burst(mode:String) -> void:
	var view=shell.view
	var label:="burst_"+mode
	var events:=[]
	var start:=pressed_count
	var prior:=count_cue("ui_select")
	var total_before:=cues.size()
	var player:AudioStreamPlayer=director.get_node("sfx_ui_select")
	var stamp:=Time.get_ticks_usec()
	mark("begin",label)
	for idx in [1,2,3,0,2,3,1,1,0,3,2,0]:
		var method:String=["mouse","enter","space"][events.size()%3]
		var button:Button=view._toolbar.get_child(idx)
		var accepted:bool=idx>=2 or idx!=view._world_layer
		if method=="mouse":
			var move:=InputEventMouseMotion.new()
			move.position=button.get_global_rect().get_center()
			move.global_position=move.position
			root.push_input(move,true)
		else:
			button.grab_focus()
		var n:=count_cue("ui_select")
		send_button(button,method,true)
		await process_frame
		if method!="mouse": send_button(button,method,true,true)
		send_button(button,method,false)
		events.append([idx,method,Time.get_ticks_usec()-stamp,count_cue("ui_select")-n])
		check(pressed_count==start+events.size() and count_cue("ui_select")==n+int(accepted),"one activation "+label)
		check(player.max_polyphony==1 and initial_menu==play_id("music_menu"),"single voice "+label)
		check(AudioServer.is_bus_mute(0)==(mode=="muted"),"master "+label)
		check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX"))==(mode=="zero"),"fx "+label)
		await delay(0.04)
	await delay(0.55)
	mark("finish",label)
	check(count_cue("ui_select")==prior+10 and cues.size()==total_before+10,"ten accepted "+label)
	check(not player.playing and view._world_layer==0 and initial_menu==play_id("music_menu"),"clean "+label)
	FileAccess.open(evidence.path_join(label+".json"),FileAccess.WRITE).store_string(JSON.stringify(events))
