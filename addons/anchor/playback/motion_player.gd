extends Node2D
## Godot renderer for AVM1 .motion.json files.
@export_file("*.json") var source=""
@export var playing=true
@export var speed=1.0
@export var skin="":
	set(value):
		skin=value
		queue_redraw()
@export var loop=true
signal animation_finished
signal animation_event(event_name)

var data={}
var core
var cursor=0.0

func _ready():
	if source!="": load_file(source)

func load_file(path):
	var parser=JSON.new()
	if not FileAccess.file_exists(path) or parser.parse(FileAccess.get_file_as_string(path))!=OK: return false
	var pack=parser.data
	if not pack is Dictionary or pack.get("anchor_motion")!=1: return false
	if not pack.get("layers") is Array or not pack.get("frames") is Array or pack.frames.is_empty(): return false
	if not pack.get("fps") is float or pack.fps<=0 or pack.fps>240 or floor(pack.fps)!=pack.fps or not pack.get("events") is Array: return false
	for l in pack.layers:
		if not l is Dictionary or not l.get("uv") is Array or not l.get("triangles") is Array or not l.get("images") is Array or not l.get("skins") is Dictionary: return false
		var uv=PackedVector2Array()
		for t in l.uv:
			if not t is Array or t.size()!=2 or not t[0] is float or not t[1] is float: return false
			uv.append(Vector2(t[0],t[1]))
		l.uv=uv
		if l.has("cut") and not preload("res://addons/anchor/rendering/cut.gd").valid(l.cut,uv.size()): return false
		if uv.size()<3 or l.triangles.is_empty() or l.triangles.size()%3!=0: return false
		for i in l.triangles:
			if not i is float or i<0 or i>=uv.size() or floor(i)!=i: return false
		l.triangles=PackedInt32Array(l.triangles)
		for i in l.images.size():
			var img=Image.new()
			if not l.images[i] is String or img.load_png_from_buffer(Marshalls.base64_to_raw(l.images[i]))!=OK: return false
			l.images[i]=ImageTexture.create_from_image(img)
		for v in l.skins.values():
			if not v is float or floor(v)!=v or v<0 or v>=l.images.size(): return false
	if not pack.get("order",[]) is Array: return false
	var prior=-1
	for key in pack.get("order",[]):
		if not key is Dictionary or key.get("curve","step")!="step" or not key.get("t") is float or key.t!=floor(key.t) or key.t<=prior or key.t>pack.frames.size() or not key.get("value") is Array: return false
		prior=key.t
		var ids=[]
		for i in key.value:
			if not i is float or i!=floor(i): return false
			ids.append(int(i))
		key.value=ids.duplicate()
		ids.sort()
		if ids!=range(pack.layers.size()): return false
	if pack.has("markers"):
		if not pack.markers is Array or pack.markers.size()!=pack.frames.size(): return false
		for row in pack.markers:
			if not row is Dictionary: return false
			for m in row.values():
				if not m is Array or m.size()!=3 or not m.all(func(x): return x is float and is_finite(x)): return false
	for frame in pack.frames:
		if not frame is Array or frame.size()!=pack.layers.size(): return false
		for i in frame.size():
			var s=frame[i]
			if not s is Dictionary or not s.get("xy") is String or not s.get("variant") is float or not s.get("opacity") is float: return false
			if s.opacity<0 or s.opacity>1 or floor(s.variant)!=s.variant or s.variant<0 or s.variant>=pack.layers[i].images.size(): return false
			var bytes=Marshalls.base64_to_raw(s.xy)
			if bytes.size()!=8*pack.layers[i].uv.size(): return false
			var pts=PackedVector2Array()
			for j in range(0,bytes.size(),8):
				var v=Vector2(bytes.decode_float(j),bytes.decode_float(j+4))
				if not v.is_finite(): return false
				pts.append(v)
			s.xy=pts
	for ev in pack.events:
		if not ev is Dictionary or not ev.get("t") is float or not ev.get("name") is String: return false
		if ev.t<0 or ev.t>pack.frames.size() or floor(ev.t)!=ev.t: return false
		ev.t=int(ev.t)
	if not core: core=preload("../core/native.gd").create()
	if not core: return false
	data=pack
	if playing: play()
	else: seek(0)
	return true

func seek(t):
	if data.is_empty() or not is_finite(t): return
	cursor=fposmod(t,data.frames.size()) if loop else clampf(t,0,data.frames.size()-1)
	queue_redraw()

func set_skin(title):
	if title!="" and not data.get("layers",[]).any(func(l): return l.skins.has(title)): return false
	skin=title
	return true

func play(from_start=true):
	if from_start and not data.is_empty():
		seek(data.frames.size()-1 if speed<0 else 0)
	playing=true
	if from_start and not data.is_empty() and speed>=0:
		for ev in data.events:
			if ev.t==0: animation_event.emit(ev.name)

func pause():
	playing=false

func stop():
	playing=false
	seek(0)

func advance(dt):
	if data.is_empty() or dt==0 or speed==0: return
	var n=data.frames.size()
	var end=cursor+dt*data.fps*speed
	if not is_finite(end): return
	var tick=core.advance_clock(JSON.stringify(data.events),cursor,end,n,loop)
	if tick.is_empty(): return
	var finished=tick.finished
	var crossed=tick.events
	cursor=tick.frame
	queue_redraw()
	if finished: playing=false
	for marker in crossed: animation_event.emit(marker)
	if finished: animation_finished.emit()

func _process(dt):
	if playing: advance(dt)

func _draw():
	if data.is_empty(): return
	var n=data.frames.size()
	var a=data.frames[mini(int(cursor),n-1)]
	var b=data.frames[(int(cursor)+1)%n if loop else mini(int(cursor)+1,n-1)]
	var t=cursor-floor(cursor)
	var order=range(data.layers.size())
	for k in data.get("order",[]):
		if k.t>cursor: break
		order=k.value
	for i in order:
		var l=data.layers[i]
		var verts:PackedVector2Array=a[i].xy
		if t>0:
			verts=core.interpolate(verts,b[i].xy,t)
		var texture=l.images[int(l.skins.get(skin,a[i].variant))]
		var colors=PackedColorArray([Color(1,1,1,lerpf(a[i].opacity,b[i].opacity,t))])
		preload("res://addons/anchor/rendering/cut.gd").submit(get_canvas_item(),l.triangles,verts,colors,l.uv,texture,l.get("cut",[]))

func marker(title):
	if not data.has("markers"): return null
	var m=data.markers[mini(int(cursor),data.frames.size()-1)].get(title)
	return Transform2D(m[2],Vector2(m[0],m[1])) if m else null
