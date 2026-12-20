extends RefCounted

# Points are shared across layers. Each binding stores a pixel in the original texture.
var points = []
var layers = []
var native=preload("../core/native.gd").new()
const Motion=preload("../core/motion.gd")
var current="主动画"
var clips={"主动画":Motion.clip()}
var keys:
	get: return clips[current].keys
var duration:
	get: return clips[current].length
var fps:
	get: return clips[current].fps

func poses():
	var result=[]
	for c in clips.values():
		result.append_array(c.keys.values())
		if c.has("rest"): result.append(c.rest)
	return result

# Even an unkeyed clip needs a reproducible starting pose when independent
# property tracks appear, or when a different clip becomes active.
func ensure_rest(previous=null):
	var clip=clips[current]
	if clip.has("rest"): return
	if previous==null:
		clip.rest=pose()
	else:
		clip.rest=previous.duplicate(true)

func track_owners():
	var owners=points+layers
	for l in layers: owners.append_array(l.get("effects",[]))
	return owners

func duplicate_clip(title):
	if title.is_empty() or clips.has(title): return false
	ensure_rest()
	var c=clips[current].duplicate(true)
	c.title=title
	clips[title]=c
	for obj in track_owners():
		if obj.has("tracks") and obj.tracks.has(current):
			obj.tracks[title]=obj.tracks[current].duplicate(true)
	current=title
	return true
var mode = 0
var cursor=0.0
var indices = PackedInt32Array()
var uv = PackedVector2Array()
const N = 22

func _init():
	for y in N+1:
		for x in N+1:
			uv.append(Vector2(x,y)/N)
			if x<N and y<N:
				var i = y*(N+1)+x
				indices.append_array([i,i+1,i+N+1,i+1,i+N+2,i+N+1])

func point(p, fixed=false):
	points.append({"p":p,"fixed":fixed})
	return points.size()-1

func anchored(i):
	var a=points[i]
	return a.fixed or barrier(i)

var active_controls={}

func control(i):
	return active_controls.get(i,points[i])

func locked(i):
	return control(i).get("locked",false)

func barrier(i):
	var a=control(i)
	return a.get("locked",false) or a.get("block",false)

func can_parent(id,parent):
	var stack=[parent]
	var seen={}
	while not stack.is_empty():
		var k=stack.pop_back()
		if k==-1 or seen.has(k): continue
		if k==id or k<0 or k>=points.size(): return false
		seen[k]=true
		stack.append(points[k].get("parent",-1))
		if points[k].has("attachment"): stack.append(points[k].attachment.direction)
	return true

# A rigid layer located by multiple stationary pins must move as a unit.
func rigid_selection(selection):
	var ids=selection.duplicate()
	var changed=true
	while changed:
		changed=false
		for l in layers:
			if l.soft or l.ids.size()<2: continue
			var constrained=l.ids.filter(func(i): return anchored(i))
			if constrained.size()<2 or not constrained.any(func(i):return i in ids): continue
			for i in l.ids:
				if i not in ids:
					ids.append(i)
					changed=true
	return ids

func control_targets(requested):
	var result={}
	for id in requested:
		var delta=requested[id]-points[id].p
		var group=rigid_selection([id])
		if group.any(func(i): return points[i].fixed or locked(i)): continue
		# Multiple runtime controls on one rigid attachment must agree.
		if group.any(func(i): return requested.has(i) and not (requested[i]-points[i].p).is_equal_approx(delta)): continue
		for i in group: result[i]=points[i].p+delta
	apply_targets(result)

# Explicit project-space targets override inherited displacement.
func place(targets):
	native.solve(self,targets,"place")

func asset(img):
	return preload("../core/artwork.gd").make(img)

func layer(title,img,origin,ids=[],soft=false):
	var l={"title":title,"assets":[asset(img)],"variant":0,"origin":origin,"size":Vector2(img.get_size()),"ids":ids.duplicate(),"local":[],"soft":soft,"visible":true}
	for i in ids:
		l.local.append(points[i].p-origin)
	for c in clips.values():
		for k in c.get("order",[]): k.value.append(layers.size())
	layers.append(l)
	return l

func draw_order(t=-1,front_first=false):
	var order=range(layers.size())
	for k in clips[current].get("order",[]):
		if k.t>(cursor if t<0 else t): break
		order=k.value.duplicate()
	if front_first: order.reverse()
	return order

func pose():
	var p=[]
	var v=[]
	for a in points: p.append(a.p)
	for l in layers: v.append(l.variant)
	return {"p":p,"v":v}

func restore(s):
	for i in points.size():
		if not locked(i): points[i].p=s.p[i]
	for i in layers.size(): layers[i].variant=s.v[i]

func sample(t,fade=1.0,start=false,smooth=false):
	cursor=t
	active_controls.clear()
	for i in points.size():
		if not points[i].has("tracks"): continue
		for k in points[i].tracks.get(current,{}).get("control",[]):
			if k.t>t: break
			active_controls[i]=k.value
	if keys.is_empty() and not clips[current].has("rest"):
		if clips.size()>1 or not clips[current].get("contacts",[]).is_empty() or points.any(func(p):return p.has("attachment")) or (points+layers).any(func(obj):return obj.get("tracks",{}).has(current)): ensure_rest()
		elif fade>=1.0 and native.overlay_json=="[]": return
	if not native.prepare(self): return
	var values=native.core.sample(current,t,fade,start,smooth)
	if values.size()!=points.size()+2*layers.size(): return
	for i in points.size(): points[i].p=values[i]
	for i in layers.size():
		var l=layers[i]
		var k=points.size()+i*2
		l.variant=int(values[k+1].y)
		var attrs=[values[k].x,values[k].y,values[k+1].x]
		var props=["turn","magnify","opacity"]
		for j in 3:
			var prop=props[j]
			if l.has(prop) or l.has("base_"+prop) or attrs[j]!=Motion.DEFAULTS[prop]: l[prop]=attrs[j]

func apply_targets(targets):
	if not targets.is_empty(): native.solve(self,targets,"targets")

func edges():
	var result=[]
	for l in layers:
		for j in l.ids.size():
			for k in range(j+1,l.ids.size()):
				if l.soft and k!=j+1: continue
				result.append([l.ids[j],l.ids[k],l.local[j].distance_to(l.local[k])])
	return result

func solve(id,target):
	if id<0:
		native.solve(self,{},"project")
	elif not points[id].fixed and not locked(id):
		native.solve(self,{id:target},"targets")

func neighbors(id):
	var ids=[]
	for pair in edges():
		if id in [pair[0],pair[1]]:
			var other=pair[0] if pair[1]==id else pair[1]
			if other not in ids: ids.append(other)
	return ids



func warp(l,x):
	var i=layers.find_custom(func(item):return is_same(item,l))
	if i<0 or not native.prepare(self): return Vector2.ZERO
	return native.core.warp(i,native.positions(self),x,l.soft,Vector2(l.get("turn",0.0),l.get("magnify",1.0)))

const Effects=preload('../rendering/effects.gd')
const MeshTools=preload("mesh_tools.gd")

const QUAD=[Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]
func is_affine(l):
	return not l.has("coords") and not l.get("wind",false) and l.get("effects",[]).is_empty() and (not l.soft or l.ids.size()<2)

func uvs(l):
	if is_affine(l): return PackedVector2Array(QUAD)
	return PackedVector2Array(l.coords) if l.has("coords") else self.uv

func triangles(l):
	if is_affine(l): return PackedInt32Array([0,1,3,0,3,2])
	return PackedInt32Array(l.tris) if l.has("tris") else indices

func geometry_all(prepared=false):
	if not prepared and not native.prepare(self): return []
	var geo=[]
	var joined=false
	for l in layers:
		geo.append(raw_geometry(l))
		if not l.get("seams",[]).is_empty(): joined=true
	if not joined: return geo
	var packed=PackedVector2Array()
	for vertices in geo: packed.append_array(vertices)
	var solved=native.core.stitch(packed)
	if solved.size()!=packed.size(): return []
	var cursor_i=0
	for i in geo.size():
		var end=cursor_i+geo[i].size()
		geo[i]=solved.slice(cursor_i,end)
		cursor_i=end
	return geo

func geometry(l,prepared=false):
	if not prepared and not native.prepare(self): return PackedVector2Array()
	if layers.any(func(item):return not item.get("seams",[]).is_empty()):
		var index=layers.find_custom(func(item):return is_same(item,l))
		return geometry_all(true)[index] if index>=0 else PackedVector2Array()
	return raw_geometry(l)

func raw_geometry(l):
	var i=layers.find_custom(func(item):return is_same(item,l))
	if i<0: return PackedVector2Array()
	var hook=Callable()
	if not Effects.extensions.is_empty() and not l.get("effects",[]).is_empty():
		hook=apply_plugin.bind(l)
	return native.core.mesh(i,cursor,native.positions(self),Vector2(l.get("turn",0.0),l.get("magnify",1.0)),hook)

func apply_plugin(index,verts,l):
	var fx=l.effects[index]
	if Effects.extensions.has(fx.id):
		Effects.extensions[fx.id].call(verts,uvs(l),Effects.evaluated(fx,self),cursor,fps)
	return verts

func skin_names():
	var names=[]
	for l in layers:
		for title in l.get("skins",{}):
			if title not in names: names.append(title)
	return names
