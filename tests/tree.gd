extends SceneTree
const Player=preload("res://addons/anchor/playback/anchor_player.gd")
var fired=[]
func _initialize():
	run.call_deferred()

func run():
	var actor=Player.new()
	actor.name="Actor"
	actor.playing=false
	actor.source="res://art/Orbit.anchor.json"
	actor.initial_clip="run"
	root.add_child(actor)
	actor.animation_event.connect(func(name):fired.append(name))
	actor.set_overlays([{"clip":"combat","pins":[12,13],"layers":[5],"weight":0.0}])
	var ap=AnimationPlayer.new()
	ap.name="Clock"
	root.add_child(ap)
	var animation=Animation.new()
	animation.length=1.0
	for prop in ["tree_phase","tree_weight"]:
		var track=animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(track,NodePath("Actor:"+prop))
		animation.track_insert_key(track,0.0,0.0)
		animation.track_insert_key(track,1.0,1.0)
	var library=AnimationLibrary.new()
	library.add_animation("drive",animation)
	ap.add_animation_library("",library)
	var tree=AnimationTree.new()
	var node=AnimationNodeAnimation.new()
	node.animation="drive"
	tree.tree_root=node
	tree.anim_player=NodePath("../Clock")
	tree.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	root.add_child(tree)
	tree.active=true
	tree.advance(0.0)
	tree.advance(0.25)
	tree.advance(0.25)
	print("AnimationTree phase ",actor.tree_phase," weight ",actor.tree_weight," events ",fired)
	var ok=absf(actor.tree_phase-0.5)<0.0001 and absf(actor.tree_weight-0.5)<0.0001 and fired.is_empty() and not actor.playing
	if ok: print("PASS AnimationTree silent control")
	quit(int(not ok))
