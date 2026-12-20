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
	l.tris=[]
	for k in range(0,ids.size(),3):
		var a=l.coords[ids[k]]
		if absf((l.coords[ids[k+1]]-a).cross(l.coords[ids[k+2]]-a))>0.00000001:
			l.tris.append_array([ids[k],ids[k+1],ids[k+2]])

const CHANNELS=["stiffness","stretch","bend","area"]

static func valid_span(l,edge):
	if not l.has("coords") or not edge is Array or edge.size()!=2: return false
	for i in edge:
		if not i is int or i<0 or i>=l.coords.size(): return false
	return ((l.coords[edge[0]]-l.coords[edge[1]])*l.size).length()>=0.0001

static func valid_joins(layers):
	var occupied={}
	var followers={}
	for i in layers.size():
		var src=layers[i]
		if not src.get("seams",[]) is Array: return false
		for s in src.get("seams",[]):
			if not s is Dictionary or not s.get("disabled",false) is bool: return false
			if s.get("mode","weld")=="shared" and not s.get("disabled",false):
				if followers.has(i): return false
				followers[i]=true
	for i in layers.size():
		var l=layers[i]
		if not l.get("seams",[]) is Array: return false
		for seam in l.get("seams",[]):
			if not seam is Dictionary or not seam.get("other") is int: return false
			var j=seam.other
			if j<0 or j>=layers.size() or j==i: return false
			if not valid_span(l,seam.get("edge")) or not valid_span(layers[j],seam.get("paired")): return false
			for spec in [["overlap",-10000,10000],["width",0,1],["limit",1,10],["radius",0,100000]]:
				var x=seam.get(spec[0])
				if typeof(x) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(x) or x<spec[1] or x>spec[2]: return false
			var mode=seam.get("mode","weld")
			if mode not in ["weld","region","shared","angle","distance","section","probe"]: return false
			for spec in [["slide",0,10000],["area",0,1],["start",-100000,100000],["end",-100000,100000]]:
				var v=seam.get(spec[0],0)
				if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(v) or v<spec[1] or v>spec[2]: return false
			if mode in ["angle","distance"] and absf(seam.get("end",0)-seam.get("start",0))<0.0001: return false
			if seam.get("disabled",false): continue
			if followers.has(j) or (followers.has(i) and mode!="shared"): return false
			if mode=="shared" and (l.coords!=layers[j].coords or l.tris!=layers[j].tris): return false
			if mode in ["angle","distance","shared","probe"]: continue
			for side in [[i,seam.edge],[j,seam.paired]]:
				if side[0]==j and mode!="weld": continue
				for v in side[1]:
					var endpoint=Vector2i(side[0],v)
					if occupied.has(endpoint): return false
					occupied[endpoint]=true
	return true

static func valid(l):
	if l.has("material"):
		if not l.material is Dictionary or not l.get("coords") is Array: return false
		for channel in l.material:
			var values=l.material[channel]
			if channel not in CHANNELS or not values is Array or values.size()!=l.coords.size(): return false
			for x in values:
				if typeof(x) not in [TYPE_INT,TYPE_FLOAT] or x<0 or x>1: return false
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
