extends SceneTree
const Player=preload("res://addons/anchor/playback/anchor_player.gd")
var failed=false

func check(ok,why):
	if not ok:
		print("FAIL ",why)
		failed=true

func _initialize():
	run.call_deferred()

func run():
	var player=Player.new()
	player.playing=false
	root.add_child(player)
	if not player.load_file("res://art/Orbit.anchor.json"):
		quit(1)
		return
	var r=player.view.rig
	var worst=0.0
	var foot_error=0.0
	var gap=0.0
	for src in r.clips:
		for dst in r.clips:
			player.play_clip(src)
			player.seek(r.duration*0.38)
			var before=r.pose()
			player.play_clip(dst,0.115)
			for i in r.points.size(): worst=maxf(worst,r.points[i].p.distance_to(before.p[i]))
			for j in 9:
				player.advance(1.0/60)
				var coat=r.layers[9]
				for k in coat.ids.size():
					gap=maxf(gap,r.warp(coat,coat.local[k]).distance_to(r.points[coat.ids[k]].p))
			check(player.transition.is_empty(),"complete fade")
	for name in ["walk","run"]:
		player.play_clip(name)
		var speed=156 if name=="walk" else 345
		var fraction=0.5 if name=="walk" else 0.36
		var start=r.points[4].p
		for i in int(fraction*r.duration)+1:
			player.seek(i)
			var travel=Vector2(speed*i/float(r.fps),0)
			foot_error=maxf(foot_error,((r.points[4].p-start)*0.3+travel).length())
	print("max cut (art px) ",worst," | jacket gap (art px) ",gap," | planted foot (game px) ",foot_error)
	check(worst<0.001,"cut")
	check(gap<0.05,"jacket")
	check(foot_error<0.01,"foot slip")
	player.free()
	if not failed: print("PASS 25 transitions + contact")
	quit(int(failed))
