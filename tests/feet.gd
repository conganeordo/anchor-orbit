extends SceneTree
var game
func _initialize():
	run.call_deferred()

func press(code,on):
	var event=InputEventKey.new()
	event.keycode=code
	event.pressed=on
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func run():
	seed(7411) # Reproduce particles for frame comparisons.
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.muted=true
	var dir=ProjectSettings.globalize_path("res://.local")
	DirAccess.make_dir_recursive_absolute(dir)
	var log_file=FileAccess.open(dir.path_join("feet.csv"),FileAccess.WRITE)
	log_file.store_line("frame,clip,x,y,phase,Lx,Ly,Rx,Ry")
	var saw_run=false
	var worst=0.0
	var sunk=0.0
	var slide=0.0
	var sheet=Image.create(960,12*52,false,Image.FORMAT_RGBA8)
	for i in 180:
		if i==60: press(KEY_D,true)
		if i==120: press(KEY_SHIFT,true)
		if i==157: press(KEY_SHIFT,false)
		if i==164: press(KEY_D,false)
		await RenderingServer.frame_post_draw
		var r=game.actor.view.rig
		if game.clip=="run": saw_run=true
		var p=game.hero.position
		var l=game.actor.transform*r.points[4].p
		var h=game.actor.transform*r.points[10].p
		sunk=maxf(sunk,maxf(l.y,h.y)+7.5)
		if game.planted!="":
			var x=l.x if game.planted=="左踝" else h.x
			slide=maxf(slide,absf(p.x+x-game.plant_x))
		if i<60:
			worst=maxf(worst,maxf(absf(l.y+7.5),absf(h.y+7.5)))
			for j in [4,8]: worst=maxf(worst,absf(r.layers[j].get("turn",0)))
		log_file.store_line("%d,%s,%f,%f,%f,%f,%f,%f,%f"%[i,game.clip,p.x,p.y,r.cursor,l.x,l.y,h.x,h.y])
		var img=root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var center=Vector2i((game.world.position+p)*Vector2(img.get_size())/Vector2(1280,720))
		sheet.blit_rect(img,Rect2i(center-Vector2i(60,40),Vector2i(120,52)),Vector2i((i%8)*120,(i/8%12)*52))
		if i==95 or i==179:
			sheet.save_png(dir.path_join("feet%d.png"%i))
			sheet.fill(Color.BLACK)
	print("Idle ankle/angle deviation ",worst)
	print("Max penetration ",sunk," | stance drift ",slide)
	if not saw_run or game.hero.position.x<530:
		print("FAIL input interrupted")
		quit(1)
		return
	quit(int(worst>0.01 or sunk>0.05 or slide>0.1))
