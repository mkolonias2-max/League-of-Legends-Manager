extends SceneTree
# Fixed-step samples from a test battle, using the same camera and render
# path as interactive playback. Write outside the project and exported APK.
const FPS=24
var index:int=0
var folder:String

func _initialize():
	call_deferred("run")

func run():
	var state=root.get_node("League")
	folder=OS.get_environment("REEL_DIR")
	if folder.is_empty() or not state.Careers.available(1):
		quit(1)
		return
	state.rng.seed=1234
	state.fresh(2,1)
	preload("res://tests/gallery.gd").effects_fixture(state)
	var arena=load("res://Match.tscn").instantiate()
	root.add_child(arena)
	arena.set_process(false)
	var samples:Dictionary={}
	for i in range(arena.timeline.size()):
		var f=arena.timeline[i]
		if f.has("encounter") and not samples.has(f.encounter.kind): samples[f.encounter.kind]=i
	for kind in ["dragon","fight","baron"]:
		var frame:int=samples[kind]
		arena.apply_frame(frame-1,true)
		arena.open_scene(frame,false)
		var start:float={"dragon":.54,"fight":.62,"baron":maxf(0,arena.study.log_data.duration-5.0)}[kind]
		for step in range(5*FPS):
			arena.study.seek(start+float(step)/FPS)
			if DisplayServer.get_name()!="headless":
				await process_frame
				await RenderingServer.frame_post_draw
				var img=root.get_texture().get_image()
				if img.save_jpg(folder.path_join("%04d.jpg"%index),.90)!=OK:
					printerr("Capture error ",index)
					quit(1)
					return
			index+=1
		arena.finish_scene()
		print("Recorded ",kind," / ",index," frames")
	root.remove_child(arena)
	arena.free()
	quit()
