extends RefCounted
## The base clip owns events and draw order. Masks are explicit index sets.
const Rig=preload("../rigging/rig.gd")
var sampler
var stack=[]

func configure(r,items):
	if not items is Array: return false
	for item in items:
		if not item is Dictionary or not r.clips.has(item.get("clip")): return false
		for k in ["weight","frame","reference"]:
			if not item.has(k): continue
			var n=item[k]
			if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(n) or n<0 or n>(1 if k=="weight" else r.clips[item.clip].length): return false
		if not item.get("additive",false) is bool: return false
		for k in ["pins","layers"]:
			var ids=item.get(k,[])
			if not ids is Array: return false
			var seen={}
			for id in ids:
				if not id is int or id<0 or id>=(r.points.size() if k=="pins" else r.layers.size()) or seen.has(id): return false
				seen[id]=true
	if not sampler and not items.is_empty():
		sampler=Rig.new()
		sampler.mode=r.mode
		sampler.clips=r.clips
		sampler.layers=r.layers.duplicate(true)
		sampler.points=r.points.duplicate(true)
	stack=items.duplicate(true)
	return true

func sample(t):
	sampler.sample(t)
	var result=sampler.pose()
	result.attrs=[]
	for l in sampler.layers:
		result.attrs.append([l.get("turn",0.0),l.get("magnify",1.0),l.get("opacity",1.0)])
	return result

func apply(r):
	for item in stack:
		var w=item.get("weight",1.0)
		if w==0: continue
		sampler.current=item.clip
		var b=sample(item.get("frame",r.cursor/r.duration*sampler.duration))
		var add=item.get("additive",false)
		var ref=sample(item.get("reference",0)) if add else null
		var pins=item.get("pins",[])
		if not pins.is_empty():
			var held={}
			for i in r.points.size():
				var a=r.points[i]
				if i not in pins or r.locked(i):
					held[i]=a.p
				else:
					a.p+=(b.p[i]-(ref.p[i] if add else a.p))*w
			r.project([] if r.mode==2 else r.edges(),48,held)
			for i in held: r.points[i].p=held[i]
		for i in item.get("layers",[]):
			var l=r.layers[i]
			if not add and w>=0.5: l.variant=b.v[i]
			var props=["turn","magnify","opacity"]
			for j in props.size():
				var prop=props[j]
				var v=l.get(prop,r.Motion.DEFAULTS[prop])
				if not l.has("base_"+prop): l["base_"+prop]=v
				var diff=b.attrs[i][j]-(ref.attrs[i][j] if add else v)
				if j==0: diff=wrapf(diff,-180,180)
				l[prop]=v+w*diff
			l.magnify=clampf(l.magnify,0.01,100)
			l.opacity=clampf(l.opacity,0,1)
