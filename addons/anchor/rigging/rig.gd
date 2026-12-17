extends RefCounted

# Points are shared across layers. Each binding stores a pixel in the original texture.
var points = []
var layers = []
const Limb=preload("limb_solver.gd")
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
	while parent!=-1:
		if parent==id or parent<0 or parent>=points.size(): return false
		parent=points[parent].get("parent",-1)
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
	var pending=targets.keys()
	var children={}
	for i in points.size():
		var a=points[i]
		if not a.has("parent") or not control(i).get("follow",true) or locked(i) or a.fixed or targets.has(i): continue
		if not children.has(a.parent): children[a.parent]=[]
		children[a.parent].append(i)
	var destinations=targets.duplicate()
	while not pending.is_empty():
		var i=pending.pop_back()
		if locked(i): continue
		var delta=destinations[i]-points[i].p
		points[i].p=destinations[i]
		for child in children.get(i,[]):
			destinations[child]=points[child].p+delta
			pending.append(child)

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

func sample(t):
	cursor=t
	var c=clips[current]
	active_controls.clear()
	for i in points.size():
		if not points[i].has("tracks"): continue
		for k in points[i].tracks.get(current,{}).get("control",[]):
			if k.t>t: break
			active_controls[i]=k.value
		if active_controls.has(i) and locked(i): points[i].p=active_controls[i].world
	if not keys.is_empty():
		sample_base(t)
	elif c.has("rest"):
		restore(c.rest)
	elif clips.size()>1 or (points+layers).any(func(obj): return obj.get("tracks",{}).has(current)):
		ensure_rest()
	var targets={}
	for i in points.size():
		var track=Motion.track(points[i],current,"p")
		if not track.is_empty() and not locked(i): targets[i]=Motion.sample(track,t)
	for l in layers:
		for prop in ["opacity","turn","magnify"]:
			if l.has("base_"+prop): l[prop]=l["base_"+prop]
		var tracks=l.get("tracks",{}).get(current,{})
		for prop in tracks:
			if tracks[prop].is_empty(): continue
			# Older and generated clips may omit base values. Capture them before
			# the first animated write so a later unkeyed clip restores the layer.
			if prop!="variant" and not l.has("base_"+prop):
				l["base_"+prop]=l.get(prop,Motion.DEFAULTS[prop])
			l[prop]=Motion.sample(tracks[prop],t)
	apply_targets(targets)
	var relative={}
	for i in points.size():
		if not points[i].has("tracks"): continue
		var offsets=points[i].tracks.get(current,{}).get("relative",[])
		if not offsets.is_empty() and not locked(i) and control(i).get("follow",true) and points[i].has("parent"):
			relative[i]=points[points[i].parent].p+Motion.sample(offsets,t)
	apply_targets(relative)

func apply_targets(targets):
	if targets.is_empty(): return
	var pairs=edges()
	if targets.size()==1:
		var id=targets.keys()[0]
		if Limb.solve(self,pairs,id,targets[id]): return
	place(targets)
	# Hold animated pins while their neighbours catch up. Release them only
	# for the final pass so an impossible request cannot stretch a rigid limb.
	if mode!=2: project(pairs,64,targets)
	project([] if mode==2 else pairs,48)

func sample_base(t):
	var frames=keys.keys()
	frames.sort()
	var a=frames.front()
	var b=frames.back()
	for f in frames:
		if f<=t: a=f
		if f>=t:
			b=f
			break
	restore(keys[a])
	if a!=b:
		var u=Motion.ease_fraction(keys[a].get("curve","linear"),float(t-a)/(b-a))
		for i in points.size():
			if locked(i): continue
			points[i].p=points[i].p.lerp(keys[b].p[i],u)
		solve(-1,Vector2.ZERO)

func edges():
	var result=[]
	for l in layers:
		for j in l.ids.size():
			for k in range(j+1,l.ids.size()):
				if l.soft and k!=j+1: continue
				result.append([l.ids[j],l.ids[k],l.local[j].distance_to(l.local[k])])
	return result

# Project pair distances. In follow mode, fixed points resist motion until
# the target cannot be reached, then the whole connected island translates.
func solve(id,target):
	if id>=0 and (points[id].fixed or locked(id)): return
	var pairs=edges()
	if id>=0 and Limb.solve(self,pairs,id,target): return
	if id<0:
		project([] if mode==2 else pairs,48)
		return
	# A perfectly straight chain needs a small, deterministic bend direction.
	for e in pairs:
		if id!=e[0] and id!=e[1]: continue
		var mid=e[0] if id==e[1] else e[1]
		if anchored(mid) or (points[mid].get("parent",-1)==id and control(mid).get("follow",true)): continue
		for f in pairs:
			if mid!=f[0] and mid!=f[1]: continue
			var root=f[0] if mid==f[1] else f[1]
			if root==id: continue
			var a=points[root].p
			var axis=target-a
			if axis.length()>=e[2]+f[2] or axis.length()<0.001: continue
			if absf(axis.normalized().cross(points[mid].p-a))<0.01:
				points[mid].p+=axis.normalized().orthogonal()*minf(2.0,f[2]*0.1)
	place({id:target})
	project(pairs,32,{id:true})
	if mode==2:
		project([],8)
		return
	project(pairs,32)
	if mode==1 and target.distance_to(points[id].p)>1.5:
		var connected=Limb.component(pairs,id)
		for i in connected:
			if barrier(i): return
		var offset=target-points[id].p
		for i in connected:
			points[i].p+=offset
			if points[i].has("rail"): points[i].rail+=offset

func neighbors(id):
	var ids=[]
	for pair in edges():
		if id in [pair[0],pair[1]]:
			var other=pair[0] if pair[1]==id else pair[1]
			if other not in ids: ids.append(other)
	return ids

# Common case without rails or angular limits. Keep the same edge order and
# convergence rule while removing Dictionary access from the iterative loop.
func project_distances(pairs,iterations:int,mobility:PackedFloat64Array):
	if pairs.is_empty(): return
	var ids=PackedInt32Array()
	var lengths=PackedFloat64Array()
	for e in pairs:
		if mobility[e[0]]+mobility[e[1]]==0: continue
		ids.append(e[0])
		ids.append(e[1])
		lengths.append(e[2])
	var pos=PackedVector2Array()
	for a in points: pos.append(a.p)
	for step in iterations:
		var error=0.0
		for k in lengths.size():
			var i=ids[k*2]
			var j=ids[k*2+1]
			var d=pos[j]-pos[i]
			var length=d.length()
			var diff=length-lengths[k]
			error=maxf(error,absf(diff))
			var dir=d.normalized() if length>0.0001 else Vector2.DOWN
			var corr=dir*diff/(mobility[i]+mobility[j])
			pos[i]+=corr*mobility[i]
			pos[j]-=corr*mobility[j]
		if error<0.001: break
	for i in pos.size(): points[i].p=pos[i]

func project(pairs,iterations,held={}):
	var mobility=[]
	var joints=[]
	for i in points.size():
		var a=points[i]
		mobility.append(0.0 if anchored(i) or held.has(i) else 1.0/a.get("mass",1.0))
		if a.has("hinge") or a.has("rail"): joints.append(i)
	if joints.is_empty():
		project_distances(pairs,iterations,PackedFloat64Array(mobility))
		return
	for step in iterations:
		var error=0.0
		for e in pairs:
			var a=points[e[0]]
			var b=points[e[1]]
			var wa=mobility[e[0]]
			var wb=mobility[e[1]]
			if wa+wb==0: continue
			var d=b.p-a.p
			var diff=d.length()-e[2]
			error=maxf(error,absf(diff))
			var dir=d.normalized() if d.length()>0.0001 else Vector2.DOWN
			var corr=dir*diff/(wa+wb)
			a.p+=corr*wa
			b.p-=corr*wb
		for i in joints:
			var m=points[i]
			if m.has("hinge"):
				var h=m.hinge
				var a=points[h[0]]
				var b=points[h[1]]
				var left=m.p-a.p
				var right=b.p-m.p
				if minf(left.length_squared(),right.length_squared())>0.00001:
					var angle=rad_to_deg(left.angle_to(right))
					var diff=deg_to_rad(clampf(angle,h[2],h[3])-angle)
					if absf(diff)>0.000001:
						error=maxf(error,absf(diff)*right.length())
						var wa=mobility[h[0]]
						var wb=mobility[h[1]]
						if wa+wb>0:
							if wa>0: a.p=m.p-left.rotated(-diff*wa/(wa+wb))
							if wb>0: b.p=m.p+right.rotated(diff*wb/(wa+wb))
						elif mobility[i]>0:
							var chord=b.p-a.p
							if chord.length()>0.001:
								var middle=(a.p+b.p)*0.5
								var half_angle=clampf(angle,h[2],h[3])*PI/360
								m.p=middle+chord.orthogonal()*0.5*tan(half_angle)
			if m.has("rail") and not anchored(i):
				var axis=Vector2.from_angle(deg_to_rad(m.axis))
				var shift=m.p-m.rail
				var move=axis*axis.dot(shift)-shift
				m.p+=move
				error=maxf(error,move.length())
		if error<0.001: break

# Weighted least-squares rotation, with a local centroid for flexible layers.
func warp(l,x):
	if l.ids.size()<=1:
		var anchor=l.origin+l.size*0.5 if l.ids.is_empty() else points[l.ids[0]].p
		var local_center=l.size*0.5 if l.ids.is_empty() else l.local[0]
		var radians=l.get("angle",0.0)+deg_to_rad(l.get("turn",0.0))
		return anchor+(x-local_center).rotated(radians)*l.get("magnify",1.0)
	var src=Vector2.ZERO
	var dst=Vector2.ZERO
	var sum=0.0
	var w=[]
	for j in l.ids.size():
		var weight=1.0/maxf(0.00001,x.distance_squared_to(l.local[j])) if l.soft else 1.0
		weight*=points[l.ids[j]].get('influence',1.0)
		w.append(weight)
		src+=l.local[j]*weight
		dst+=points[l.ids[j]].p*weight
		sum+=weight
	src/=sum
	dst/=sum
	var cs=Vector2.ZERO
	var norm=0.0
	for j in l.ids.size():
		var a=l.local[j]-src
		var b=points[l.ids[j]].p-dst
		cs+=Vector2(a.dot(b),a.cross(b))*w[j]
		norm+=a.length_squared()*w[j]
	var scale_factor=cs.length()/norm if mode==2 and norm>0.000001 else 1.0
	return dst+(x-src).rotated(cs.angle())*scale_factor

const Effects=preload('../rendering/effects.gd')
const MeshTools=preload("mesh_tools.gd")

const QUAD=[Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]
var fits={}

func is_affine(l):
	return not l.has("coords") and not l.get("wind",false) and l.get("effects",[]).is_empty() and (not l.soft or l.ids.size()<2)

# MLS centroids and local coefficients depend only on bind space.
class FitTable:
	var signature
	var weights=PackedFloat64Array()
	var coeff=PackedVector2Array()
	var totals=PackedFloat64Array()
	var norms=PackedFloat64Array()
	var offsets=PackedVector2Array()
	var distances=PackedFloat64Array()

func fit_table(l,coords:PackedVector2Array) -> FitTable:
	var influence=[]
	for id in l.ids: influence.append(points[id].get("influence",1.0))
	var signature=[l.size,l.local,coords,influence,l.soft]
	var key=hash(signature)
	if fits.has(key) and fits[key].signature==signature: return fits[key]
	var table=FitTable.new()
	table.signature=signature.duplicate(true)
	for t in coords:
		var x:Vector2=t*l.size
		var src=Vector2.ZERO
		var total=0.0
		var distance=INF if not l.local.is_empty() else x.y
		var start=table.weights.size()
		for j in l.ids.size():
			var bind:Vector2=l.local[j]
			var square=x.distance_squared_to(bind)
			distance=minf(distance,x.distance_to(bind))
			if not l.soft or l.ids.size()<2: continue
			var w:float=influence[j]/maxf(0.00001,square)
			total+=w
			src+=bind*w
			table.weights.append(w)
		table.distances.append(distance)
		if not l.soft or l.ids.size()<2: continue
		src/=total
		var norm=0.0
		for j in l.ids.size():
			var a:Vector2=l.local[j]-src
			var w=table.weights[start+j]
			norm+=a.length_squared()*w
			table.coeff.append(a*w)
		table.offsets.append(x-src)
		table.totals.append(total)
		table.norms.append(norm)
	if fits.size()>=64: fits.clear()
	fits[key]=table
	return table

func deform(l,coords:PackedVector2Array) -> PackedVector2Array:
	var dst=PackedVector2Array()
	for id in l.ids: dst.append(points[id].p)
	var tab=fit_table(l,coords)
	var weights:PackedFloat64Array=tab.weights
	var coeff:PackedVector2Array=tab.coeff
	var offsets:PackedVector2Array=tab.offsets
	var totals:PackedFloat64Array=tab.totals
	var norms:PackedFloat64Array=tab.norms
	var n=dst.size()
	var stretch:bool=mode==2
	var verts=PackedVector2Array()
	verts.resize(coords.size())
	var base=0
	# Three-point bends dominate arm, leg and scarf rigs. Avoid two nested
	# dynamic loops per vertex while keeping the same accumulation order.
	if n==3:
		var p=dst[0]
		var q=dst[1]
		var r=dst[2]
		for i in coords.size():
			var c=(p*weights[base]+q*weights[base+1]+r*weights[base+2])/totals[i]
			var a=coeff[base]
			var b=coeff[base+1]
			var d=coeff[base+2]
			var u=p-c
			var v=q-c
			var w=r-c
			var cs=Vector2(a.dot(u),a.cross(u))+Vector2(b.dot(v),b.cross(v))+Vector2(d.dot(w),d.cross(w))
			var scale_factor=cs.length()/norms[i] if stretch and norms[i]>0.000001 else 1.0
			verts[i]=c+offsets[i].rotated(cs.angle())*scale_factor
			base+=3
		return verts
	for i in coords.size():
		var c=Vector2.ZERO
		for j in n: c+=dst[j]*weights[base+j]
		c/=totals[i]
		var cs=Vector2.ZERO
		for j in n:
			var a:Vector2=coeff[base+j]
			var b:Vector2=dst[j]-c
			cs+=Vector2(a.dot(b),a.cross(b))
		var scale_factor=cs.length()/norms[i] if stretch and norms[i]>0.000001 else 1.0
		verts[i]=c+offsets[i].rotated(cs.angle())*scale_factor
		base+=n
	return verts

func uvs(l):
	if is_affine(l): return PackedVector2Array(QUAD)
	return PackedVector2Array(l.coords) if l.has("coords") else self.uv

func triangles(l):
	if is_affine(l): return PackedInt32Array([0,1,3,0,3,2])
	return PackedInt32Array(l.tris) if l.has("tris") else indices

# Cache the latest pose of each ordinary binding. Effects can read external
# state and painted meshes have mutable topology, so neither is memoized.
var last_mesh={}
func geometry(l):
	if l.has("coords") or not l.get("effects",[]).is_empty():
		return build_mesh(l,uvs(l))
	var key=hash([l.ids,l.local,l.size,l.origin])
	var signature=[l.ids,l.local,l.size,l.soft,l.origin,l.get("angle",0),l.get("turn",0),l.get("magnify",1),mode]
	if l.get("wind",false): signature.append_array([cursor,duration])
	for id in l.ids:
		signature.append(points[id].p)
		signature.append(points[id].get("influence",1.0))
	var prior=last_mesh.get(key)
	if prior and prior[0]==signature: return prior[1].duplicate()
	var result=build_mesh(l,uvs(l))
	if last_mesh.size()>=128 and not prior: last_mesh.clear()
	last_mesh[key]=[signature.duplicate(true),result.duplicate()]
	return result

func build_mesh(l,coords:PackedVector2Array):
	var verts=PackedVector2Array()
	if l.soft and l.ids.size()>1:
		verts=deform(l,coords)
	else:
		var base=warp(l,Vector2.ZERO)
		var dx=warp(l,Vector2(l.size.x,0))-base
		var dy=warp(l,Vector2(0,l.size.y))-base
		for t in coords: verts.append(base+dx*t.x+dy*t.y)
	if l.get("wind",false):
		var distances:PackedFloat64Array=fit_table(l,coords).distances
		var phase:float=TAU*cursor/float(duration)
		for j in verts.size():
			verts[j]+=Vector2(0.7,1.0)*minf(14,distances[j]*0.18)*sin(phase-coords[j].y*3+coords[j].x*2)
	if not l.get("effects",[]).is_empty(): Effects.apply(self,l,verts,coords)
	if l.has("coords"):
		var rigid=l.duplicate()
		rigid.soft=false
		var base=PackedVector2Array()
		var p=warp(rigid,Vector2.ZERO)
		var dx=warp(rigid,Vector2(l.size.x,0))-p
		var dy=warp(rigid,Vector2(0,l.size.y))-p
		for i in verts.size():
			base.append(p+dx*coords[i].x+dy*coords[i].y)
			verts[i]=base[i].lerp(verts[i],l.weights[i])
		if l.get("protect",false): MeshTools.protect(l,verts,base)
	return verts
func skin_names():
	var names=[]
	for l in layers:
		for title in l.get("skins",{}):
			if title not in names: names.append(title)
	return names
