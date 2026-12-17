extends Node2D
## Attach this script to a Node2D. Supply a saved .anchor.json file.
@export_file("*.json") var source: String
@export var playing=true
@export var speed=1.0
@export var loop=true
signal animation_event(event_name)
signal animation_finished
const Transport=preload("motion_player.gd")

var transition={}
var fade_duration=0.0
var fade_time=0.0

func seek_phase(phase):
	if not view.rig or not is_finite(phase): return false
	seek((fposmod(phase,1.0) if loop else clampf(phase,0,1))*view.rig.duration)
	return true

func normalized_phase():
	return view.rig.cursor/float(view.rig.duration) if view.rig else 0.0

# Carry gait timing between cycles. Entering mid-cycle is a silent seek,
# so the frame-zero event cannot double-fire during a transition.
func play_synced(title,fade_seconds=0.0):
	return play_clip(title,fade_seconds,true)

func play_clip(title,fade_seconds=0.0,sync_phase=false):
	if not view.rig or not view.rig.clips.has(title) or not is_finite(fade_seconds): return false
	var phase=normalized_phase()
	transition=animated_pose.duplicate(true) if not animated_pose.is_empty() else view.rig.pose()
	transition.properties=[]
	for l in view.rig.layers:
		transition.properties.append([l.get("turn",0.0),l.get("magnify",1.0),l.get("opacity",1.0)])
	fade_duration=maxf(0,fade_seconds)
	fade_time=0.0
	view.rig.current=title
	if sync_phase:
		seek_phase(phase)
		playing=true
	else: play()
	return true

var skin=""

func set_skin(title):
	if not view.rig or (title!="" and title not in view.rig.skin_names()): return false
	skin=title
	seek(view.rig.cursor)
	return true

var view=preload("../rendering/stage.gd").new()

func _ready():
	view.clean=true
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(view)
	if source!="": load_file(source)

func load_file(path):
	var rig=preload("../core/document.gd").decode(FileAccess.get_file_as_string(path))
	if rig==null: return false
	transition={}
	targets.clear()
	view.overrides.clear()
	animated_pose.clear()
	skin=""
	view.rig=rig
	for clip in rig.clips.values():
		if not clip.has('rest'): clip.rest=rig.pose()
	if playing: play()
	else: seek(0)
	return true

func seek(frame):
	if not view.rig or not is_finite(frame): return
	view.rig.sample(clampf(frame,0,view.rig.duration))
	if not transition.is_empty() and fade_time<fade_duration:
		var u=fade_time/fade_duration
		for j in view.rig.points.size():
			view.rig.points[j].p=transition.p[j].lerp(view.rig.points[j].p,u)
		for i in view.rig.layers.size():
			var l=view.rig.layers[i]
			var a=transition.properties[i]
			if u<0.5: l.variant=transition.v[i]
			for prop in ["turn","magnify","opacity"]:
				# Preserve the unblended defaults even without a target track.
				if not l.has("base_"+prop): l["base_"+prop]=l.get(prop,view.rig.Motion.DEFAULTS[prop])
			l.turn=a[0]+wrapf(l.get("turn",0.0)-a[0],-180.0,180.0)*u
			l.magnify=lerpf(a[1],l.get("magnify",1.0),u)
			l.opacity=lerpf(a[2],l.get("opacity",1.0),u)
		if u>0: view.rig.solve(-1,Vector2.ZERO)
	animated_pose=view.rig.pose()
	var requested={}
	for i in targets:
		var a=view.rig.points[i]
		if not a.get("locked",false): requested[i]=a.p.lerp(targets[i][0],targets[i][1])
	view.rig.control_targets(requested)
	if skin!="":
		for l in view.rig.layers:
			if l.get("skins",{}).has(skin): l.variant=l.skins[skin]
	view.refresh()

func play(from_start=true):
	if from_start and view.rig: seek(view.rig.duration-1 if speed<0 else 0)
	playing=true
	if from_start and view.rig and speed>=0:
		for ev in view.rig.clips[view.rig.current].events:
			if ev.t==0: animation_event.emit(ev.name)

func pause():
	playing=false

func stop():
	playing=false
	transition.clear()
	seek(0)

func advance(dt):
	if not view.rig or dt==0 or speed==0: return
	var r=view.rig
	var end=r.cursor+dt*r.fps*speed
	if not is_finite(end): return
	var finished=not loop and (end>=r.duration or end<=0)
	if not loop: end=clampf(end,0,r.duration)
	var crossed=Transport.crossed_events(r.clips[r.current].events,r.cursor,end,r.duration,loop)
	fade_time+=absf(dt)
	if finished or fade_time>=fade_duration: transition.clear()
	seek(fposmod(end,r.duration) if loop else end)
	if finished: playing=false
	for marker in crossed: animation_event.emit(marker)
	if finished: animation_finished.emit()

func _process(delta):
	if playing: advance(delta)

var targets={}
var animated_pose={}
var last_error=""

func lookup(items,title):
	var id=-1
	last_error=""
	for i in items.size():
		if title=="" or items[i].get("title","")!=title: continue
		if id!=-1:
			last_error="Ambiguous name: "+title
			return -1
		id=i
	if id==-1: last_error="Missing name: "+title
	return id

func marker(title,toward="",offset=Vector2.ZERO):
	if not view.rig: return null
	var points=view.rig.points
	var i=lookup(points,title)
	if i<0: return null
	var angle=0.0
	if toward!="":
		var j=lookup(points,toward)
		if j<0: return null
		angle=(points[j].p-points[i].p).angle()
	return Transform2D(angle,points[i].p).translated_local(offset)

func set_target(title,pos,weight=1.0):
	if not view.rig: return false
	var i=lookup(view.rig.points,title)
	if i<0: return false
	if view.rig.rigid_selection([i]).any(func(j): return view.rig.points[j].get("locked",false) or view.rig.points[j].fixed) or not pos.is_finite() or not is_finite(weight) or weight<0 or weight>1:
		last_error="Locked pin or invalid target: "+title
		return false
	if weight==0: targets.erase(i)
	else: targets[i]=[pos,weight]
	seek(view.rig.cursor)
	return true

func release_target(title):
	if not view.rig: return false
	var i=lookup(view.rig.points,title)
	if i<0: return false
	targets.erase(i)
	seek(view.rig.cursor)
	return true

func set_texture(title,texture):
	if not view.rig: return false
	var i=lookup(view.rig.layers,title)
	if i<0: return false
	if texture==null: view.overrides.erase(i)
	elif texture is Texture2D and texture.get_width()>0 and texture.get_height()>0: view.overrides[i]=texture
	else:
		last_error="Invalid texture: "+title
		return false
	view.queue_redraw()
	return true
