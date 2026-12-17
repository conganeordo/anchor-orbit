extends SceneTree
const Player=preload("res://addons/anchor/playback/anchor_player.gd")
var failures=0
var events=[]
func _initialize():
	run.call_deferred()

func check(ok,msg):
	if not ok:
		if failures<4: push_error(msg)
		failures+=1

func run():
	var p=Player.new()
	p.playing=false
	root.add_child(p)
	if not p.load_file("res://art/Orbit.anchor.json"):
		quit(1)
		return
	p.animation_event.connect(func(name):events.append(name))
	var r=p.view.rig
	var samples=[]
	var delta=0.0
	for title in ["run","jump"]:
		p.play_clip(title)
		p.pause()
		events.clear()
		for i in 41:
			var frame=i*0.5
			p.set_overlays([])
			p.seek(frame)
			var baseline=r.pose()
			for add in [false,true]:
				var weight=sin(PI*i/40.0) if i<40 else 0.0
				var item={"clip":"combat","frame":i*0.45,"weight":weight,"additive":add,"pins":[12,13],"layers":[5]}
				check(p.set_overlays([item]),"mask")
				for id in r.points.size():
					if id in [12,13] and weight>0: continue
					check(r.points[id].p==baseline.p[id],"outside mask "+str(id))
				delta=maxf(delta,r.points[13].p.distance_to(baseline.p[13]))
				samples.append([title,frame,item,r.points.map(func(a):return [a.p.x,a.p.y])])
		check(events.is_empty(),"overlay fired events")
	check(delta>8,"no attack displacement")
	check(not p.set_overlays([{"clip":"combat","pins":[-1]}]),"invalid mask")
	p.set_overlays([{"clip":"combat","frame":8,"pins":[12,13],"layers":[5],"weight":0.6}])
	p.smooth_fade=true
	p.play_clip("run",0.2)
	p.advance(0.05)
	var previous=r.pose()
	p.play_clip("walk",0.25)
	for i in r.points.size(): check(previous.p[i].distance_to(r.points[i].p)<0.001,"interruption")
	if OS.get_cmdline_user_args().size():
		var file=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
		file.store_string(JSON.stringify(samples))
		file.close()
	print("overlays: ",samples.size()," samples, wrist travel ",delta,", failures ",failures)
	quit(int(failures>0))
