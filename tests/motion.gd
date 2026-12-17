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
	var entries=[]
	player.animation_event.connect(func(event): entries.append(event))
	player.play_clip("walk")
	player.seek(9)
	entries.clear()
	player.play_synced("run",0.1)
	check(is_equal_approx(player.normalized_phase(),0.375) and entries.is_empty(),"phase without spurious step")
	player.play_clip("jump")
	player.seek(6)
	player.play_clip("idle")
	var height_error=0.0
	var length_error=0.0
	for name in ["idle","walk","run","combat","jump"]:
		player.play_clip(name)
		var edges=r.edges()
		var speed=156 if name=="walk" else 345
		var fraction=0.5 if name=="walk" else 0.35
		for tick in r.duration*4+1:
			player.seek(tick/4.0)
			for e in edges:
				length_error=maxf(length_error,absf(r.points[e[0]].p.distance_to(r.points[e[1]].p)-e[2]))
			for side in 2:
				var ankle=r.points[4+6*side].p
				var turn=r.layers[4+4*side].get("turn",0.0)
				if name in ["idle","combat"]:
					height_error=maxf(height_error,absf(ankle.y-177))
					check(absf(turn)<0.001,"unkeyed heel rotation")
				if name not in ["walk","run"]: continue
				var u=fposmod(player.normalized_phase()+0.5*side,1)
				if u>fraction+0.00001: continue
				var travel=speed*r.duration/float(r.fps)
				var ideal=Vector2((side*2-1)*32*0.3+travel*(fraction/2-u),177*0.3)
				foot_error=maxf(foot_error,(ankle*0.3).distance_to(ideal))
	print("leg/arm segment error ",length_error," | idle/combat height error ",height_error)
	check(height_error<0.01,"grounded height")
	check(length_error<0.05,"segment integrity")
	print("max cut (art px) ",worst," | jacket gap (art px) ",gap," | planted foot (game px) ",foot_error)
	check(worst<0.001,"cut")
	check(gap<0.05,"jacket")
	check(foot_error<0.01,"foot slip")
	player.free()
	if not failed: print("PASS 25 transitions + contact")
	quit(int(failed))
