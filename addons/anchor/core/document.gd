extends RefCounted

# Keep the interchange data readable without Godot's Variant decoder.
static func map_values(v,writing,field=""):
	if writing and v is Vector2:
		return {"x":v.x,"y":v.y}
	if v is Dictionary:
		if not writing and field!="skins" and v.size()==2 and v.get("x") is float and v.get("y") is float:
			return Vector2(v.x,v.y)
		for key in v.keys(): v[key]=map_values(v[key],writing,key)
	elif v is Array:
		for i in v.size(): v[i]=map_values(v[i],writing)
	elif not writing and v is float and absf(v)<2147483648 and v==floor(v):
		return int(v)
	return v

static func encode(r):
	var data={"anchor":1,"mode":r.mode,"points":r.points.duplicate(true),"layers":r.layers.duplicate(true),"frames":[]}
	data.cursor=r.cursor
	for l in data.layers:
		for i in l.assets.size(): l.assets[i]=l.assets[i].png
	data.current=r.current
	data.clips=[]
	for c in r.clips.values():
		var item={"title":c.title,"length":c.length,"fps":c.fps,"events":c.events.duplicate(true),"frames":[]}
		if c.has('guide'): item.guide=c.guide
		if c.has('rest'): item.rest=c.rest.duplicate(true)
		if c.has('render'): item.render=c.render.duplicate()
		for f in c.keys:
			item.frames.append({"frame":f,"pose":c.keys[f].duplicate(true)})
		if c.has("contacts"): item.contacts=c.contacts.duplicate(true)
		if c.has("order"): item.order=c.order.duplicate(true)
		data.clips.append(item)
	data.erase("frames")
	data.anchor=2
	return JSON.stringify(map_values(data,true), "\t")

static func decode(content):
	var parser=JSON.new()
	if parser.parse(content)!=OK: return null
	var raw=parser.data
	if not raw is Dictionary: return null
	var d=map_values(raw,false)
	if not d is Dictionary or d.get("anchor") not in [1,2]: return null
	if not d.get("points") is Array or not d.get("layers") is Array: return null
	var r=preload("../rigging/rig.gd").new()
	if not d.get("mode") in [0,1,2]: return null
	r.mode=int(d.mode)
	if typeof(d.get("cursor",0)) not in [TYPE_FLOAT,TYPE_INT]: return null
	r.cursor=d.get("cursor",0)
	for a in d.points:
		if not a is Dictionary or not a.get("p") is Vector2 or not a.get("fixed") is bool: return null
		for flag in ["locked","block","follow"]:
			if not a.get(flag,false) is bool: return null
		if a.has("parent") and (not a.parent is int or a.parent<0 or a.parent>=d.points.size()): return null
		if not a.get('title','') is String: return null
		for field in ["mass","influence"]:
			if typeof(a.get(field,1)) not in [TYPE_FLOAT,TYPE_INT] or a.get(field,1)<0.01 or a.get(field,1)>100: return null
		if a.has("rail") and (not a.rail is Vector2 or typeof(a.get("axis")) not in [TYPE_FLOAT,TYPE_INT]): return null
		if a.has("hinge"):
			var h=a.hinge
			if not h is Array or h.size()!=4: return null
			for i in 2:
				if not h[i] is int or h[i]<0 or h[i]>=d.points.size() or typeof(h[i+2]) not in [TYPE_FLOAT,TYPE_INT]: return null
			if h[2]>h[3] or h[2]<-180 or h[3]>180: return null
		if a.has("attachment"):
			var f=a.attachment
			if not f is Dictionary or not a.has("parent") or not f.get("direction") is int: return null
			if f.direction<0 or f.direction>=d.points.size() or f.direction==a.parent: return null
			for key in ["origin","offset","axis"]:
				if not f.get(key) is Vector2 or not f[key].is_finite(): return null
			if f.axis.length()<0.0001: return null
			for key in ["translation","rotation","scale","angle","min_angle","max_angle"]:
				if typeof(f.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(f[key]): return null
				if key in ["translation","rotation","scale"] and (f[key]<0 or f[key]>1): return null
				if absf(f[key])>360: return null
			if f.min_angle>f.max_angle: return null
		r.points.append(a)
	var done={}
	for i in r.points.size():
		if r.points[i].has("attachment") and not r.can_parent(i,r.points[i].attachment.direction): return null
		var k=i
		while k!=-1 and not done.has(k):
			done[k]=i
			k=r.points[k].get("parent",-1)
		if done.get(k,-1)==i: return null
	for l in d.layers:
		if not l is Dictionary or not l.get("title") is String or not l.get("size") is Vector2 or not l.get("origin") is Vector2: return null
		if not l.get("locked",false) is bool or not l.get("group","") is String: return null
		if typeof(l.get("base_opacity",1)) not in [TYPE_FLOAT,TYPE_INT]: return null
		if typeof(l.get("opacity",1)) not in [TYPE_FLOAT,TYPE_INT] or l.get("opacity",1)<0 or l.get("opacity",1)>1: return null
		if not l.get("visible") is bool or not l.get("soft") is bool: return null
		if not l.get("wind",false) is bool or l.size.x<=0 or l.size.y<=0: return null
		for prop in ["angle","turn","magnify","base_turn","base_magnify"]:
			if typeof(l.get(prop,0)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(l.get(prop,0)): return null
		for prop in ["magnify","base_magnify"]:
			if l.get(prop,1)<0.01 or l.get(prop,1)>100: return null
		if not valid_surface(l,r.points.size()): return null
		if not l.get("ids") is Array or not l.get("local") is Array or l.ids.size()!=l.local.size(): return null
		for i in l.ids.size():
			if not l.ids[i] is int or l.ids.find(l.ids[i])!=i or l.ids[i]<0 or l.ids[i]>=r.points.size() or not l.local[i] is Vector2: return null
		if not l.get("assets") is Array or not l.get("variant") is int or l.variant<0 or l.variant>=l.assets.size(): return null
		if l.has("asset_names"):
			if not l.asset_names is Array or l.asset_names.size()!=l.assets.size(): return null
			for label in l.asset_names:
				if not label is String or label.is_empty(): return null
		for i in l.assets.size():
			if not l.assets[i] is String: return null
			var img=Image.new()
			if img.load_png_from_buffer(Marshalls.base64_to_raw(l.assets[i]))!=OK: return null
			l.assets[i]=r.asset(img)
		if not r.Effects.valid(l.get('effects',[])): return null
		if not r.MeshTools.valid(l) or not l.get('protect',false) is bool: return null
		if not l.get("skins",{}) is Dictionary: return null
		for v in l.get("skins",{}).values():
			if not v is int or v<0 or v>=l.assets.size(): return null
		r.layers.append(l)
	if not r.MeshTools.valid_joins(r.layers): return null
	var list=d.get("clips",[{"title":"主动画","length":48,"fps":24,"events":[],"frames":d.get("frames")}])
	if d.anchor==2 and (not d.has("current") or not d.has("clips")): return null
	if not list is Array or list.is_empty(): return null
	r.clips.clear()
	for c in list:
		if not c is Dictionary or not c.get("title") is String or c.title.is_empty() or r.clips.has(c.title): return null
		if not c.get("length") is int or c.length<=0 or c.length>1000000 or not c.get("fps") is int or c.fps<1 or c.fps>240: return null
		if not c.get("frames") is Array or not c.get("events") is Array: return null
		for event in c.events:
			if not event is Dictionary or not event.get("t") is int or not event.get("name") is String or event.t<0 or event.t>c.length: return null
		r.current=c.title
		r.clips[r.current]=r.Motion.clip(c.title,c.length,c.fps)
		r.clips[r.current].events=c.events
		if c.has("contacts"):
			if not preload("contacts.gd").valid(c.contacts,c.length,r.points.size()): return null
			r.clips[r.current].contacts=c.contacts
		if c.has("order"):
			if not c.order is Array: return null
			var prior=-1
			for k in c.order:
				if not k is Dictionary or k.get("curve","step")!="step" or not k.get("t") is int or k.t<=prior or k.t>c.length or not k.get("value") is Array: return null
				if not k.value.all(func(i): return i is int): return null
				var ids=k.value.duplicate()
				ids.sort()
				if ids!=range(r.layers.size()): return null
				prior=k.t
				k.curve="step"
			r.clips[r.current].order=c.order
		if c.has("render"):
			if preload("../rendering/render_settings.gd").validate(c.render,c.length)!="": return null
			r.clips[r.current].render=c.render
		if c.has("guide"):
			if not c.guide is String: return null
			r.clips[r.current].guide=c.guide
		if c.has("rest"):
			if not valid_pose(r,c.rest): return null
			r.clips[r.current].rest=c.rest
		elif list.size()>1 or (r.points+r.layers).any(func(obj): return obj.get("tracks") is Dictionary and obj.tracks.has(c.title)):
			r.ensure_rest()
		if not read_frames(r,c.frames): return null
	r.current=d.get("current","主动画")
	if not r.clips.has(r.current): return null
	r.cursor=clampf(r.cursor,0,r.duration)
	for a in r.points:
		if not r.Motion.validate(a,r.clips,["p","relative","control"]): return null
		for tracks in a.get("tracks",{}).values():
			if not a.has("parent") and not tracks.get("relative",[]).is_empty(): return null
	for l in r.layers:
		if not r.Motion.validate(l,r.clips,r.Motion.LAYER_PROPERTIES): return null
		for fx in l.get("effects",[]):
			if not r.Motion.validate(fx,r.clips,r.Effects.PARAMETERS): return null
	return r

static func read_frames(r,frames):
	for k in frames:
		if not k is Dictionary or not k.get("frame") is int or not k.get("pose") is Dictionary: return false
		if k.frame<0 or k.frame>r.duration: return false
		var s=k.pose
		if not valid_pose(r,s): return false
		if r.keys.has(k.frame): return null
		r.keys[k.frame]=s
	return true

static func valid_pose(r,s):
	if not s is Dictionary or not r.Motion.valid_curve(s.get("curve","linear")) or not s.get("p") is Array or not s.get("v") is Array: return false
	if s.p.size()!=r.points.size() or s.v.size()!=r.layers.size(): return false
	for p in s.p:
		if not p is Vector2 or not p.is_finite(): return false
	for i in s.v.size():
		if not s.v[i] is int or s.v[i]<0 or s.v[i]>=r.layers[i].assets.size(): return false
	return true

static func valid_surface(l,n):
	if not (l.has("fields") or l.has("strip") or l.has("cut")): return true
	if not l.get("coords") is Array: return false
	if l.has("cut") and not preload("res://addons/anchor/rendering/cut.gd").valid(l.cut,l.coords.size()): return false
	if not l.get("fields",[]) is Array: return false
	for f in l.get("fields",[]):
		if not f is Dictionary or not f.get("pin") is int or f.pin<0 or f.pin>=n: return false
		for key in ["rest","center"]:
			if not f.get(key) is Vector2 or not f[key].is_finite() or maxf(absf(f[key].x),absf(f[key].y))>1000: return false
		for item in [["radius",0.01,100000],["gain",-4,4],["cap",0,100000]]:
			if not bounded(f.get(item[0]),item[1],item[2]): return false
	if l.has("strip"):
		var s=l.strip
		if not s is Dictionary or not s.get("swing",false) is bool or not s.get("pins") is Array or s.pins.size()!=3: return false
		for i in s.pins:
			if not i is int or i<0 or i>=n or s.pins.count(i)!=1: return false
		if not s.get("terminal",false) is bool: return false
		if s.get("terminal",false) and (not l.get("ids") is Array or l.ids.size()<2 or s.pins[2] not in l.ids or not bounded(s.get("from"),-4,1.999999)): return false
		if not bounded(s.get("from"),-4,6) or not bounded(s.get("to"),-4,6) or s.from>=s.to or not bounded(s.get("round"),0.01,1): return false
	return true

static func bounded(value,lo,hi):
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(value) and value>=lo and value<=hi
