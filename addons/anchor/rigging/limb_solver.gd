extends RefCounted
## Exact two-link reach for leaf controls. Closed chains and extra constraints
## remain in the network solver, where a single branch cannot be isolated.
const EPS=0.00001

static func neighbours(pairs,id):
	var lengths={}
	for e in pairs:
		if e[0]!=id and e[1]!=id: continue
		var next=e[1] if e[0]==id else e[0]
		if lengths.has(next) and absf(lengths[next]-e[2])>EPS: return {}
		lengths[next]=e[2]
	return lengths

static func stationary(r,id):
	if r.anchored(id): return true
	# A rigid layer located by two distinct stationary points has no remaining
	# translational or rotational freedom. Its other attachment points are bases.
	for l in r.layers:
		if l.soft or id not in l.ids: continue
		var base=null
		for k in l.ids:
			if not r.anchored(k): continue
			if base!=null and base.distance_squared_to(r.points[k].p)>EPS: return true
			base=r.points[k].p
	return false

static func component(pairs,id):
	var reached={id:true}
	var queue=[id]
	while not queue.is_empty():
		var k=queue.pop_back()
		for edge in pairs:
			if edge[0]!=k and edge[1]!=k: continue
			var next=edge[1] if edge[0]==k else edge[0]
			if not reached.has(next):
				reached[next]=true
				queue.append(next)
	return reached

static func solve(r,pairs,id,target):
	var end=r.points[id]
	if r.anchored(id) or end.has("rail") or end.has("hinge"): return false
	var tail=neighbours(pairs,id)
	if tail.size()!=1: return false
	var j=tail.keys()[0]
	var joint=r.points[j]
	if r.anchored(j) or joint.has("rail"): return false
	var links=neighbours(pairs,j)
	if links.size()!=2 or not links.has(id): return false
	links.erase(id)
	var k=links.keys()[0]
	var base=r.points[k]
	if not stationary(r,k) or base.has("hinge"): return false
	var a=links[k]
	var b=tail[j]
	if minf(a,b)<EPS: return false
	var lo=-PI
	var hi=PI
	if joint.has("hinge"):
		var h=joint.hinge
		if h[0]==k and h[1]==id:
			lo=deg_to_rad(h[2])
			hi=deg_to_rad(h[3])
		elif h[0]==id and h[1]==k:
			lo=deg_to_rad(-h[3])
			hi=deg_to_rad(-h[2])
		else: return false

	var previous=joint.p-base.p
	var angle=previous.angle_to(end.p-joint.p)
	var direction=target-base.p
	var d=direction.length()
	if d<EPS:
		direction=end.p-base.p
		if direction.length()<EPS: direction=previous
	if direction.length()<EPS: direction=Vector2.RIGHT
	direction=direction.normalized()

	# Of the two possible folds, choose the nearest legal turn, keeping the
	# existing bend sign whenever the two candidates are equally reachable.
	var turn=acos(clampf((d*d-a*a-b*b)/(2.0*a*b),-1.0,1.0))
	var positive=clampf(turn,lo,hi)
	var negative=clampf(-turn,lo,hi)
	var err_p=absf(turn-absf(positive))
	var err_n=absf(turn-absf(negative))
	if err_p+EPS<err_n: turn=positive
	elif err_n+EPS<err_p: turn=negative
	else: turn=negative if angle<0 else positive
	var along=a+b*cos(turn)
	var across=b*sin(turn)
	var reach=sqrt(along*along+across*across)
	var offset=Vector2.ZERO
	if r.mode==1 and absf(reach-d)>EPS:
		offset=target-(base.p+direction*reach)
		var connected=component(pairs,k)
		for i in connected:
			if r.barrier(i):
				offset=Vector2.ZERO
				break
			if r.points[i].has("rail"): return false
		for i in connected: r.points[i].p+=offset
	var ratio=1.0
	if r.mode==2 and reach>EPS: ratio=d/reach
	if reach<EPS:
		# Equal-length fully folded links have no preferred radial direction.
		var arm=previous.normalized() if previous.length()>EPS else direction.orthogonal()
		r.place({j:base.p+arm*a,id:base.p})
	else:
		r.place({j:base.p+direction.rotated(-atan2(across,along))*a*ratio,id:base.p+direction*reach*ratio})
	return true
