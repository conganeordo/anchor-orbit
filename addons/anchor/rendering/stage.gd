extends Control

var rig
var zoom=1.0
var pan=Vector2.ZERO
var active=-1
var selected=-1
var mesh=false
var paint_channel="weights"
var handles=preload("transform_handles.gd").new()
var pins=true
var geo=[]
var ghosts=[]
var trajectory=PackedVector2Array()
var clean=false
var camera_frame=Rect2()
var bg=0
var multi=[]
var box=Rect2()

var overrides={}

func center():
	return size*0.5+pan

func world(p):
	return (p-center())/zoom

# Batch several pose changes within a physics tick. Points and markers
# remain current, geometry is rebuilt once when the outer batch ends.
var batch_depth=0
var pending=false

func begin_update():
	batch_depth+=1

func end_update():
	assert(batch_depth>0)
	batch_depth-=1
	if batch_depth==0 and pending: refresh()

func refresh():
	if batch_depth>0:
		pending=true
		return
	pending=false
	geo.clear()
	if not rig.native.prepare(rig): return
	geo=rig.geometry_all(true)
	queue_redraw()

func nearest(p):
	var best=-1
	var dist=15/zoom
	for i in rig.points.size():
		var d=p.distance_to(rig.points[i].p)
		if d<dist or (best>=0 and is_equal_approx(d,dist) and i==active):
			best=i
			dist=d
	return best

func local_at(index,p):
	var v=geo[index]
	var ids=rig.triangles(rig.layers[index])
	var uv=rig.uvs(rig.layers[index])
	for j in range(0,ids.size(),3):
		var a=ids[j]
		var b=ids[j+1]
		var c=ids[j+2]
		var u=v[b]-v[a]
		var w=v[c]-v[a]
		var det=u.cross(w)
		if absf(det)<0.000001: continue
		var x=(p-v[a]).cross(w)/det
		var y=u.cross(p-v[a])/det
		if x>=-0.00001 and y>=-0.00001 and x+y<=1.00001:
			return (uv[a]*(1-x-y)+uv[b]*x+uv[c]*y)*rig.layers[index].size
	return null

func _draw():
	if not rig: return
	var mint=Color("aeacff")
	if not clean:
		draw_rect(Rect2(Vector2.ZERO,size),[Color("101011"),Color("b1bbc5"),Color("242426")][bg])
		if bg==2:
			for i in range(0,int(size.x),16):
				for j in range(0,int(size.y),16):
					if (i+j)%32==0: draw_rect(Rect2(i,j,16,16),Color("38383b"))
		var step=32*zoom
		while step<16: step*=2
		var x=fposmod(center().x,step)
		while x<size.x:
			var y=fposmod(center().y,step)
			while y<size.y:
				draw_circle(Vector2(x,y),1,Color("28282c"))
				y+=step
			x+=step
		draw_line(Vector2(0,center().y+203*zoom),Vector2(size.x,center().y+203*zoom),Color("303034"))
	draw_set_transform(center(),0,Vector2.ONE*zoom)
	for g in ghosts:
		preload("res://addons/anchor/rendering/cut.gd").submit(get_canvas_item(),g[0],g[1],PackedColorArray([Color(0.6,0.9,1,0.19/absf(g[4])) if g.size()>4 and g[4]<0 else Color(1,0.68,0.42,0.19/absf(g[4]) if g.size()>4 else 0.19)]),g[2],g[3],g[5] if g.size()>5 else [])
	for i in rig.draw_order():
		var l=rig.layers[i]
		if not l.visible: continue
		var texture=overrides.get(i,l.assets[l.variant].tex)
		preload("res://addons/anchor/rendering/cut.gd").submit(get_canvas_item(),rig.triangles(l),geo[i],PackedColorArray([Color(1,1,1,l.get('opacity',1.0)) ]),rig.uvs(l),texture,l.get("cut",[]))
	if clean: return
	if trajectory.size()>1:
		draw_polyline(trajectory,Color("ffaf68"),1.4/zoom,true)
		for p in trajectory: draw_circle(p,2.2/zoom,Color("ffcf94"))
	if camera_frame.has_area():
		draw_rect(camera_frame,Color(0.40,0.76,1.0,0.88),false,1.5/zoom)
		for v in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]:
			var corner=camera_frame.position+v*camera_frame.size
			draw_rect(Rect2(corner-Vector2.ONE*3/zoom,Vector2.ONE*6/zoom),Color("81dfff"))
	handles.draw(self)
	if mesh and selected>=0:
		var v=geo[selected]
		var l=rig.layers[selected]
		var ids=rig.triangles(l)
		if l.has('weights'):
			var field=l.get("material",{}).get(paint_channel,[])
			for i in v.size():
				var val=l.weights[i] if paint_channel=="weights" else (field[i] if not field.is_empty() else 0)
				var color=Color("ff755f").lerp(mint,val) if paint_channel=="weights" else Color("438bff").lerp(Color("ffb338"),val)
				draw_circle(v[i],2.8/zoom,color)
		for j in range(0,ids.size(),3):
			var a=v[ids[j]]
			var b=v[ids[j+1]]
			var c=v[ids[j+2]]
			draw_polyline([a,b,c],Color(0.65,0.64,1.0,0.48),0.8/zoom)
	if box.size!=Vector2.ZERO:
		draw_rect(box.abs(),Color(0.65,0.64,1.0,0.12))
		draw_rect(box.abs(),mint,false,1/zoom)
	if not pins: return
	if selected>=0:
		var line=PackedVector2Array()
		for id in rig.layers[selected].ids: line.append(rig.points[id].p)
		if line.size()>1: draw_polyline(line,Color(0.65,0.64,1.0,0.8),2/zoom,true)
	for i in rig.points.size():
		var a=rig.points[i]
		var color=Color("ffbf69") if rig.anchored(i) else mint
		if a.get("locked",false): color=Color("ff818e")
		if i==active and a.has("parent"):
			draw_dashed_line(rig.points[a.parent].p,a.p,Color("a69dff"),1.4/zoom,5/zoom)
		if i==active or i in multi: draw_arc(a.p,13/zoom,0,TAU,36,color,1.6/zoom,true)
		draw_circle(a.p,8/zoom,Color("17171b"),true,-1,true)
		draw_circle(a.p,5.4/zoom,color,true,-1,true)
		if a.fixed or a.get("locked",false): draw_rect(Rect2(a.p-Vector2.ONE*2.6/zoom,Vector2.ONE*5.2/zoom),Color("17171b"))
		else: draw_circle(a.p,2.6/zoom,Color("17171b"))
