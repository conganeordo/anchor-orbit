extends RefCounted

# A directed edge on the deformed mesh keeps its positive half-plane.
static func valid(edge,n):
	if not edge is Array or edge.size()!=2 or edge[0]==edge[1]: return false
	for i in edge:
		if typeof(i) not in [TYPE_INT,TYPE_FLOAT] or i!=floor(i) or i<0 or i>=n: return false
	return true

static func clipped(tri,p,uv,edge):
	if edge.is_empty(): return [tri,p,uv]
	var a=p[int(edge[0])]
	var axis=p[int(edge[1])]-a
	var out=PackedVector2Array()
	var tex=PackedVector2Array()
	var indices=PackedInt32Array()
	for k in range(0,tri.size(),3):
		var start=out.size()
		var i=tri[k+2]
		var d=axis.cross(p[i]-a)
		for corner in 3:
			var j=tri[k+corner]
			var h=axis.cross(p[j]-a)
			if d*h<0:
				var t=d/(d-h)
				out.append(p[i].lerp(p[j],t))
				tex.append(uv[i].lerp(uv[j],t))
			if h>=0:
				out.append(p[j])
				tex.append(uv[j])
			i=j
			d=h
		for j in range(start+2,out.size()):
			indices.append(start)
			indices.append(j-1)
			indices.append(j)
	return [indices,out,tex]

static func submit(canvas,tri,p,color,uv,texture,edge):
	if not edge.is_empty():
		var parts=clipped(tri,p,uv,edge)
		tri=parts[0]
		p=parts[1]
		uv=parts[2]
	if not tri.is_empty():
		RenderingServer.canvas_item_add_triangle_array(canvas,tri,p,color,uv,PackedInt32Array(),PackedFloat32Array(),texture.get_rid())
