extends Node2D
## Attach this script to a Node2D. Supply a saved .anchor.json file.
@export_file("*.json") var source: String
const Asset=preload("../core/anchor_resource.gd")
@export var resource:Asset:
	set(value):
		if resource and resource.changed.is_connected(reload_resource): resource.changed.disconnect(reload_resource)
		resource=value
		if value:
			resource.changed.connect(reload_resource)
			if is_node_ready(): reload_resource()
@export var initial_clip:String
@export var playing=true
@export var speed=1.0
@export var loop=true
signal animation_event(event_name)
signal animation_finished


var overlays=[]
var smooth_fade=false
var waypoint_clip=""
var waypoint_frame=0.0

func set_overlays(items):
	if not view.rig or not view.rig.native.overlays(view.rig,items): return false
	overlays=items.duplicate(true)
	seek(view.rig.cursor)
	return true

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

func play_contact_synced(title,fade_seconds=0.0):
	var r=view.rig
	if not r or not r.clips.has(title) or not is_finite(fade_seconds): return false
	var entry=r.native.core.support_frame(title,r.cursor,r.native.positions(r))
	if not play_synced(title,fade_seconds): return false
	if entry>=0: seek(entry)
	return true

func play_clip(title,fade_seconds=0.0,sync_phase=false):
	if not view.rig or not view.rig.clips.has(title) or not is_finite(fade_seconds): return false
	# Recheck mutable tracks at clip boundaries without hashing them every tick.
	var r=view.rig
	var prior=r.native.core
	if not r.native.prepare(r,true): return false
	if prior!=r.native.core: seek(r.cursor)
	var phase=normalized_phase()
	if not r.native.core.queue_waypoint(waypoint_clip if fade_seconds>0 else "",waypoint_frame): return false
	transition={"start":true} if fade_seconds>0 else {}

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
	if resource: reload_resource()
	elif source!="": load_file(source)

func load_file(path):
	var rig=preload("../core/document.gd").decode(FileAccess.get_file_as_string(path))
	if not rig: return false
	resource=null
	return install(rig)

func reload_resource():
	if not resource: return false
	var rig=resource.instantiate_rig()
	if not rig: return false
	if not view.rig: return install(rig)
	if not rig.native.prepare(rig): return false
	var phase=normalized_phase()
	var prev=view.rig
	if rig.clips.has(prev.current): rig.current=prev.current
	var pins={}
	var images={}
	for i in targets: pins[prev.points[i].get("title","")]=targets[i]
	for i in view.overrides: images[prev.layers[i].title]=view.overrides[i]
	view.rig=rig
	transition.clear()
	rig.native.frozen=true
	overlays=[]
	targets.clear()
	view.overrides.clear()
	if skin not in rig.skin_names(): skin=""
	for title in pins:
		var i=lookup(rig.points,title)
		if i>=0: targets[i]=pins[title]
	for title in images: set_texture(title,images[title])
	seek(phase*rig.duration)
	return true

# AnimationTree can drive these properties via value tracks. Its clock owns
# the event timeline in this mode, so pose sampling is silent.
var tree_phase:float:
	get: return normalized_phase()
	set(value):
		if view.rig and is_finite(value):
			pause()
			seek_phase(value)
var tree_weight:float:
	get: return overlays[0].get("weight",1.0) if not overlays.is_empty() else 0.0
	set(value):
		if view.rig and not overlays.is_empty() and is_finite(value):
			overlays[0].weight=clampf(value,0,1)
			seek(view.rig.cursor)

func install(rig):
	if rig==null: return false
	for clip in rig.clips.values():
		if not clip.has('rest'): clip.rest=rig.pose()
	if not rig.native.prepare(rig): return false
	transition={}
	overlays=[]
	targets.clear()
	view.overrides.clear()
	rig.native.frozen=true
	skin=""
	view.rig=rig
	if rig.clips.has(initial_clip): rig.current=initial_clip
	if playing: play()
	else: seek(0)
	return true

func seek(frame):
	if not view.rig or not is_finite(frame): return
	var r=view.rig
	if not r.native.overlays(r,overlays): return
	var u=fade_time/fade_duration if not transition.is_empty() and fade_duration>0 else 1.0
	r.sample(clampf(frame,0,r.duration),clampf(u,0,1),transition.get("start",false),smooth_fade)
	transition.erase("start")
	if u<1: transition.active=true

	var requested={}
	for i in targets:
		var a=view.rig.points[i]
		if not view.rig.locked(i): requested[i]=a.p.lerp(targets[i][0],targets[i][1])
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
	var tick=r.native.core.advance_clock(JSON.stringify(r.clips[r.current].events),r.cursor,end,r.duration,loop)
	if tick.is_empty(): return
	var finished=tick.finished
	var crossed=tick.events
	fade_time+=absf(dt)
	if finished or fade_time>=fade_duration: transition.clear()
	seek(tick.frame)
	if finished: playing=false
	for marker in crossed: animation_event.emit(marker)
	if finished: animation_finished.emit()

func _process(delta):
	if playing: advance(delta)

var targets={}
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
	if view.rig.rigid_selection([i]).any(func(j): return view.rig.locked(j) or view.rig.points[j].fixed) or not pos.is_finite() or not is_finite(weight) or weight<0 or weight>1:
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
