extends Node2D
## Stationary sky, hand-drawn orbital bands and procedural mountain silhouettes.
var distant=false
var rng=RandomNumberGenerator.new()
func poly(points,c):
	draw_colored_polygon(PackedVector2Array(points),Color(c))
func orbit(center,start):
	var path=PackedVector2Array()
	for i in 101:
		var a=start+i*PI/100
		path.append(center+Vector2(215*cos(a),32*sin(a)).rotated(-0.31))
	draw_polyline(path,Color("ffa58666"),17,true)
	draw_polyline(path,Color("ffdab8"),3,true)
	draw_polyline(path,Color("ffc99355"),32,true)

func _draw():
	rng.seed=744
	if distant:
		industry()
		return
	for i in 361:
		var v=i/360.0
		var c=Color("101436").lerp(Color("513d91"),smoothstep(0,0.58,v))
		c=c.lerp(Color("ff8487"),smoothstep(0.38,0.91,v))
		draw_rect(Rect2(0,2*i,1280,2),c)
	for i in 230:
		var p=Vector2(rng.randf_range(0,1280),rng.randf_range(0,465))
		var s=rng.randf_range(0.5,1.65)
		draw_circle(p,s,Color(1,0.91,1,rng.randf_range(0.23,0.95)),true,-1,true)
		if i%14==0:
			draw_line(p-Vector2(5,0),p+Vector2(5,0),Color("dec9ff99"),1,true)
			draw_line(p-Vector2(0,6),p+Vector2(0,6),Color("dec9ff99"),1,true)
	for p in [Vector2(456,142),Vector2(1130,277),Vector2(240,296)]:
		draw_polyline_colors([p,p+Vector2(94,-36)],[Color("fff2e5"),Color("d3ceff00")],2,true)
	var sun=Vector2(923,217)
	for i in range(22,0,-1): draw_circle(sun,103+i*5,Color("ff958405"))
	orbit(sun,PI)
	draw_circle(sun,107,Color("ffd59e"),true,-1,true)
	for y in range(-104,105):
		var dx=sqrt(105*105-y*y)
		var ratio=(105+y)/210.0
		var col=Color("ffda98").lerp(Color("f76c88"),ratio)
		if y in range(-32,-19) or y in range(52,75) or y in range(-8,-3): col=col.lightened(0.12)
		draw_line(sun+Vector2(-dx,y).rotated(-0.31),sun+Vector2(dx,y).rotated(-0.31),col,1.8,true)
	orbit(sun,0)
	draw_circle(Vector2(658,226),21,Color("b5a8fc"),true,-1,true)
	draw_circle(Vector2(650,221),18,Color("57458e"),true,-1,true)
	for i in 37:
		var x=rng.randf_range(0,1280)
		var y=rng.randf_range(348,530)
		var w=rng.randf_range(48,260)
		poly([Vector2(x,y),Vector2(x+w*0.75,y-4),Vector2(x+w,y),Vector2(x+22,y+3)],"ffb7b326")
	for k in 3:
		var x=-60
		var ink=["74519f","493b82","292855"][k]
		while x<1320:
			var h=rng.randi_range(328,515)+84*k
			var w=rng.randi_range(65,245)
			poly([Vector2(x-w,h+215),Vector2(x,h),Vector2(x+27,h+28),Vector2(x+39,h+25),Vector2(x+w,h+215),Vector2(x+w,940),Vector2(x-w,940)],ink)
			poly([Vector2(x,h),Vector2(x-13,h+64),Vector2(x+6,h+51),Vector2(x-12,h+110),Vector2(x-w,h+215)],["9460a4","614791","3e3369"][k])
			x+=rng.randi_range(68,154)

func tower(x,y,s):
	var ink=Color("262651")
	draw_line(Vector2(x,y),Vector2(x,720),ink,9*s)
	for d in [-1,1]:
		draw_line(Vector2(x,y+24),Vector2(x+d*54*s,720),ink,7*s)
		for i in 4:
			draw_line(Vector2(x,y+70+i*43),Vector2(x+d*12*s,y+112+i*43),ink,3*s)
	draw_rect(Rect2(x-26*s,y+20,52*s,9),ink)
	draw_line(Vector2(x,y-30),Vector2(x,y+8),ink,3)
	draw_circle(Vector2(x,y-30),8,Color("ff7b9633"))
	draw_circle(Vector2(x,y-30),3,Color("ff9182"))

func industry():
	for i in 11:
		var x=i*465-100
		var y=365+int(sin(i*17)*78)
		tower(x,y,1)
		var wire=PackedVector2Array()
		for j in 51:
			var u=j/50.0
			wire.append(Vector2(x+465*u,lerpf(y,365+int(sin((i+1)*17)*78),u)+21+75*sin(PI*u)))
		draw_polyline(wire,Color("292650"),2,true)
	for i in 150:
		var x=rng.randi_range(-10,4450)
		var y=rng.randi_range(480,672)
		draw_rect(Rect2(x,y,44,720-y),Color("1d2047"))
		for j in 4: draw_rect(Rect2(x+5+8*j,y+7,4,7),Color("b296da77"))
