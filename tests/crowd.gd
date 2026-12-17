extends SceneTree
const Player=preload("res://addons/anchor/playback/anchor_player.gd")
const Asset=preload("res://addons/anchor/core/anchor_resource.gd")
func _initialize():
	run.call_deferred()

func run():
	var source="res://art/Orbit.anchor.json"
	var asset=Asset.new()
	if not asset.update_source(FileAccess.get_file_as_string(source)):
		quit(1)
		return
	for count in [10,50,100]:
		var actors=[]
		var before=OS.get_static_memory_usage()
		for i in count:
			var p=Player.new()
			p.resource=asset
			p.playing=false
			p.initial_clip="run"
			root.add_child(p)
			p.position=Vector2(i%10*100,i/10*70)
			p.scale=Vector2.ONE*0.18
			p.seek_phase(i/float(count))
			actors.append(p)
		var times=[]
		for f in 66:
			var start=Time.get_ticks_usec()
			for actor in actors: actor.advance(1.0/60)
			var elapsed=Time.get_ticks_usec()-start
			if f>=6: times.append(elapsed)
			await process_frame
		times.sort()
		print("actors ",count," median_us ",times[30]," p95_us ",times[56]," delta_bytes ",OS.get_static_memory_usage()-before," peak_bytes ",OS.get_static_memory_peak_usage())
		for actor in actors: actor.free()
		actors.clear()
		await process_frame
		print("released delta ",OS.get_static_memory_usage()-before)
	var start_mem=OS.get_static_memory_usage()
	for i in 50:
		var p=Player.new()
		p.playing=false
		root.add_child(p)
		if not p.load_file(source): quit(1); return
		p.free()
		await process_frame
	print("PASS 50 reloads delta_bytes ",OS.get_static_memory_usage()-start_mem)
	quit()
