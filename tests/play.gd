extends SceneTree
var g
var failed=false
var visual=false

func _initialize():
	visual=DisplayServer.get_name()!="headless"
	run.call_deferred()

func check(ok,msg):
	if not ok:
		failed=true
		print("FAIL ",msg)

func key(code,down=true):
	var e=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func wait_frames(n):
	for i in n: await physics_frame

func shot(label):
	if not visual: return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.local"))
	root.get_texture().get_image().save_png("res://.local/"+label+".png")

func run():
	seed(7411) # Reproduce particles for frame comparisons.
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await wait_frames(20)
	check(g.clip=="idle" and g.hero.is_on_floor(),"idle")
	await shot("start")
	key(KEY_D)
	await wait_frames(22)
	check(g.clip=="walk","walk")
	key(KEY_SHIFT)
	await wait_frames(14)
	check(g.clip=="run","run")
	await shot("run")
	key(KEY_D,false)
	key(KEY_SHIFT,false)
	await wait_frames(17)
	key(KEY_J)
	await wait_frames(17)
	check(g.strikes==1 and g.clip=="combat","combat frame")
	await shot("strike")
	key(KEY_J,false)
	await wait_frames(40)
	check(g.clip=="idle","recover")
	key(KEY_ESCAPE)
	await wait_frames(3)
	var t=g.clock
	await wait_frames(8)
	check(g.clock==t,"pause")
	key(KEY_ESCAPE,false)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE,false)
	key(KEY_D)
	await wait_frames(160)
	check(g.hp==2,"fall and respawn")
	key(KEY_D,false)
	key(KEY_R)
	key(KEY_R,false)
	await wait_frames(8)
	check(g.hp==3 and g.points==0,"restart")
	key(KEY_D)
	key(KEY_SHIFT)
	var jumps=0
	var attacks=0
	var last=-1
	for i in 1500:
		await physics_frame
		if g.finished or g.lost: break
		var p=g.hero.position
		if g.hero.is_on_floor():
			for idx in g.platforms.size()-1:
				var r=g.platforms[idx]
				if absf(r.position.y-p.y)>1 or p.x<r.position.x or p.x<r.end.x-46 or p.x>r.end.x+10: continue
				if idx==last: continue
				print("jump ",idx," ",p," clip ",g.clip," hp ",g.hp)
				last=idx
				jumps+=1
				key(KEY_SPACE,false)
				key(KEY_SPACE)
		for b in g.bots:
			if not b.live or g.clip=="combat": continue
			var dx=b.p.x-p.x
			if dx>91 and dx<151 and absf(b.p.y-p.y+40)<82:
				key(KEY_J)
				key(KEY_J,false)
				attacks+=1
		if i==78: await shot("jump")
		if i==142: await shot("mid")
	key(KEY_SHIFT,false)
	key(KEY_D,false)
	key(KEY_SPACE,false)
	print("END ",g.hero.position," hp ",g.hp," kills ",g.kills," stars ",g.points," jumps ",jumps," attacks ",attacks," transitions ",g.clip_log)
	check(g.finished and g.kills>0 and g.points>0,"reach gate")
	await shot("end")
	if not failed: print("PASS full keyboard playthrough")
	# The audio mixer uses wall time even when physics runs with --fixed-fps.
	var end=Time.get_ticks_msec()+750
	while Time.get_ticks_msec()<end:
		OS.delay_msec(8)
		await process_frame
	g.sound.silence()
	await wait_frames(20)
	g.queue_free()
	await wait_frames(5)
	quit(int(failed))
