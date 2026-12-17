extends RefCounted

static func generate(l,n,alpha):
	var coords=[Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
	var masks=[]
	if alpha:
		for asset in l.assets:
			var img=Image.new()
			img.load_png_from_buffer(Marshalls.base64_to_raw(asset.png))
			img.resize(n,n,Image.INTERPOLATE_LANCZOS)
			masks.append(img)
	for y in n+1:
		for x in n+1:
			var u=Vector2(x,y)/n
			if u in coords: continue
			var keep=not alpha
			for img in masks:
				for j in range(maxi(0,y-1),mini(n,y+1)):
					for i in range(maxi(0,x-1),mini(n,x+1)):
						if img.get_pixel(i,j).a>0.002: keep=true
			if keep: coords.append(u)
	l.coords=coords
	l.weights=[]
	l.weights.resize(coords.size())
	l.weights.fill(1.0)
	triangulate(l)

static func triangulate(l):
	var ids=Geometry2D.triangulate_delaunay(PackedVector2Array(l.coords))
	l.tris=Array(ids)

static func valid(l):
	if not l.has("coords"): return not l.has("tris") and not l.has("weights")
	if not l.coords is Array or not l.get("tris") is Array or not l.get("weights") is Array: return false
	var n=l.coords.size()
	if n<4 or n>5000 or n!=l.weights.size() or l.tris.size()<3 or l.tris.size()%3!=0: return false
	for j in n:
		if not l.coords[j] is Vector2 or typeof(l.weights[j]) not in [TYPE_INT,TYPE_FLOAT] or l.weights[j]<0 or l.weights[j]>1: return false
	for i in l.tris:
		if not i is int or i<0 or i>=n: return false
	return true

static func paint(l,verts,p,radius,soft,mirror):
	var mask={}
	for j in verts.size():
		var d=verts[j].distance_to(p)
		if d>=radius: continue
		var strength=1.0-smoothstep(0,radius,d)
		l.weights[j]=lerpf(l.weights[j],soft,strength)
		if mirror: mask[Vector2(1.0-l.coords[j].x,l.coords[j].y).snapped(Vector2.ONE*0.0001)]=l.weights[j]
	if mirror:
		for j in verts.size():
			var key=l.coords[j].snapped(Vector2.ONE*0.0001)
			if mask.has(key): l.weights[j]=mask[key]

static func smooth(l):
	var sums=l.weights.duplicate()
	var counts=[]
	counts.resize(sums.size())
	counts.fill(1)
	for j in range(0,l.tris.size(),3):
		for k in 3:
			var i=l.tris[j+k]
			for dir in [1,2]:
				sums[i]+=l.weights[l.tris[j+(k+dir)%3]]
				counts[i]+=1
	for j in sums.size(): l.weights[j]=float(sums[j])/counts[j]

# If any triangle changes orientation, reduce displacement towards a rigid fit.
static func protect(l,verts,base):
	for pass_i in 10:
		var ok=true
		for j in range(0,l.tris.size(),3):
			var a=l.tris[j]
			var b=l.tris[j+1]
			var c=l.tris[j+2]
			if (verts[b]-verts[a]).cross(verts[c]-verts[a])*(base[b]-base[a]).cross(base[c]-base[a])<=0:
				ok=false
				break
		if ok: return
		for i in verts.size(): verts[i]=verts[i].lerp(base[i],0.4)
	for i in verts.size(): verts[i]=base[i]
