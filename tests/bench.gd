extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.muted=true
	game.set_physics_process(false)
	var actor=game.actor
	var rig=actor.view.rig
	for name in ["idle","walk","run","combat"]:
		actor.loop=true
		actor.play_clip(name)
		var costs=[]
		var sampling=[]
		var checksum=0.0
		for i in 192:
			var start=Time.get_ticks_usec()
			actor.advance(1.0/60)
			var end=Time.get_ticks_usec()
			checksum+=actor.view.geo[1][164].x+actor.view.geo[5][78].y
			var t=rig.cursor
			var begin=Time.get_ticks_usec()
			rig.sample(t)
			if i>=12:
				sampling.append(Time.get_ticks_usec()-begin)
				costs.append(end-start)
		costs.sort()
		sampling.sort()
		print(name," us median=",costs[90]," p95=",costs[171]," sample=",sampling[90]," check=",checksum)
	quit()
