extends Node2D
var game
var overlay=false
const MINT=Color("72f5d7")
const GOLD=Color("ffd16a")
const WHITE=Color("faf3ff")
const INK=Color("10132eea")
const RED=Color("ff6683")
var bold=FontVariation.new()
var styles={}

func _ready():
	bold.base_font=ThemeDB.fallback_font
	bold.variation_embolden=0.8

func box(x,y,w,h,fill,rad=12,edge=Color.TRANSPARENT):
	var key=[fill,rad,edge]
	if not styles.has(key):
		var s=StyleBoxFlat.new()
		s.bg_color=fill
		s.set_corner_radius_all(rad)
		s.border_color=edge
		s.set_border_width_all(1)
		styles[key]=s
	draw_style_box(styles[key],Rect2(x,y,w,h))

func text(x,y,label,size=18,c=WHITE,center=false):
	if center: x-=bold.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x/2
	draw_string(bold,Vector2(x,y),label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

func star(p,s,color):
	var path=[]
	for i in 10:
		path.append(p+Vector2.UP.rotated(i*PI/5.0)*s*(1 if i%2==0 else 0.5))
	draw_colored_polygon(path,color)

func heart(p,c):
	draw_circle(p+Vector2(-6,-3),7,c,true,-1,true)
	draw_circle(p+Vector2(6,-3),7,c,true,-1,true)
	draw_colored_polygon([p+Vector2(-12,1),p+Vector2(12,1),p+Vector2(0,13)],c)

func bot(p):
	draw_circle(p,39,Color("ff606121"))
	for d in [-1,1]:
		draw_line(p+Vector2(11*d,-6),p+Vector2(28*d,-19),INK,8,true)
		draw_circle(p+Vector2(28*d,-19),4,RED)
		box(p.x+d*28-6,p.y-7,12,20,Color("ff9671"),4,INK)
		draw_line(p+Vector2(28*d,14),p+Vector2(28*d,20+sin(game.clock*20)*3),GOLD,5,true)
	box(p.x-24,p.y-19,48,40,Color("151933"),15)
	box(p.x-21,p.y-16,42,32,Color("e54d76"),13)
	box(p.x-19,p.y-15,38,9,Color("ff927c"),7)
	box(p.x-20,p.y-9,40,20,INK,10)
	for d in [-1,1]:
		draw_line(p+Vector2(d*12,-4),p+Vector2(d*4,2),GOLD,4,true)
	draw_circle(p+Vector2(0,15),2,WHITE)

func flag(p,on):
	draw_line(p,p-Vector2(0,104),Color("27244c"),7)
	draw_line(p,p-Vector2(0,104),Color("b5a8dd"),2)
	var c=MINT if on else Color("ff986f")
	draw_circle(p-Vector2(0,104),5,c)
	draw_colored_polygon([p+Vector2(3,-99),p+Vector2(53,-91),p+Vector2(42,-80),p+Vector2(53,-67),p+Vector2(3,-70)],c)
	star(p+Vector2(23,-83),10,INK)
	box(p.x-13,p.y-10,26,10,INK,4)

func _draw():
	if overlay:
		interface()
		return
	var t=game.clock
	for p in [Vector2(1460,505),Vector2(2460,534)]: flag(p,game.checkpoint.x>=p.x)
	var gate=Vector2(game.FINISH+40,405)
	for i in range(6,0,-1): draw_circle(gate,66+i*6,Color("58ffe812"))
	draw_arc(gate,82,0,TAU,80,INK,15,true)
	draw_arc(gate,82,0,TAU,80,MINT,5,true)
	for i in 6: draw_arc(gate,71,t+i*TAU/6,t+i*TAU/6+0.82,15,WHITE,2,true)
	text(gate.x,297,"EXTRACTION",17,MINT,true)
	for i in game.stars.size():
		var item=game.stars[i]
		if item.taken or item.p.x<game.camera_x-32 or item.p.x>game.camera_x+1312: continue
		var p=item.p+Vector2(0,sin(t*3+i)*5)
		for k in range(3,0,-1): draw_circle(p,13+k*5,Color("ffae4319"))
		draw_circle(p,15,Color("ed823f"),true,-1,true)
		draw_circle(p-Vector2(0,2),14,GOLD,true,-1,true)
		draw_circle(p-Vector2(0,2),11,Color("f09838"),true,-1,true)
		star(p-Vector2(0,2),10,Color("fff4a7"))
	for b in game.bots:
		if b.live and b.p.x>game.camera_x-42 and b.p.x<game.camera_x+1322: bot(b.p)
	if game.hero.is_on_floor():
		draw_set_transform(game.hero.position,0,Vector2(1,0.18))
		draw_circle(Vector2.ZERO,32,Color("051021a0"))
		draw_set_transform(Vector2.ZERO)
	if game.slash>0:
		var p=game.hero.position+Vector2(game.facing*34,-65)
		var u=1-game.slash/0.19
		var dir=0 if game.facing==1 else PI
		for j in 4:
			var c=MINT if j>0 else WHITE
			c.a=1-u
			draw_arc(p,72+u*21-j*6,dir-1.23+u,dir+0.63+0.52*u,32,c,6-j,true)
	for a in game.particles:
		draw_circle(a.p,minf(4,a.t*17),a.c)
	for i in 45:
		var pos=Vector2(fposmod(i*317+t*13,1280)+game.camera_x,fposmod(i*127-t*22,720))
		draw_circle(pos,1+i%2,Color("fddac57c"))

func interface():
	box(30,26,265,58,INK,18,Color("514671"))
	for i in 3: heart(Vector2(61+i*34,55),RED if i<game.hp else Color("443752"))
	draw_line(Vector2(158,41),Vector2(158,69),Color("504a6c"),2)
	star(Vector2(187,55),15,GOLD)
	text(210,62,"%02d"%game.points,21)
	text(242,61,"/ %d"%game.stars.size(),15,Color("c3b9db"))
	box(965,26,285,58,INK,18,Color("514671"))
	text(988,50,"RELAY  01",15,MINT)
	text(1147,50,"%04d M"%int((game.FINISH-game.hero.position.x)/10.0 if game.hero.position.x<game.FINISH else 0),15)
	var u=clampf((game.hero.position.x-145)/(game.FINISH-145),0,1)
	box(989,64,236,5,Color("454263"),2)
	box(989,64,maxf(3,236*u),5,MINT,2)
	draw_circle(Vector2(989+236*u,66),5,WHITE,true,-1,true)
	if game.camera_x<360:
		var x=55-game.camera_x
		text(x,160,"O R B I T   C A T     /     0 1",15,MINT)
		text(x,217,"Relay Run",52)
		text(x,250,"Collect stars. Reach the jump gate.",18,Color("e1d9ff"))
		for i in 3:
			var p=Vector2(454-game.camera_x+i*16,511)
			draw_polyline([p+Vector2(-7,-10),p,p+Vector2(-7,10)],MINT,4,true)
	box(263,650,754,49,INK,15,Color("49466d"))
	var x=285
	for pair in [["A D","Move",114],["SHIFT","Run",125],["SPACE","Jump",150],["J","Strike",102],["R","Restart",127],["ESC","Pause",100]]:
		var w=17+pair[0].length()*9
		box(x,661,w,27,Color("2d3150"),6,Color("585e81"))
		text(x+w/2.0,680,pair[0],14,MINT,true)
		text(x+w+9,680,pair[1],15)
		x+=pair[2]
	if game.muted: text(32,700,"M  /  MUTED",13)
	if game.finished or game.lost or game.frozen:
		draw_rect(Rect2(0,0,1280,720),Color("090c23a5"))
		box(386,235,508,250,INK,26,Color("776eac"))
		text(640,281,"O R B I T   C A T     /     0 1",16,MINT,true)
		text(640,347,"Relay complete!" if game.finished else ("Signal lost" if game.lost else "Paused"),44,WHITE,true)
		text(640,392,"%d stars    ·    %d drones    ·    %.1f s"%[game.points,game.kills,game.clock],20,GOLD,true)
		text(640,448,"Press R to play again" if game.finished or game.lost else "Esc to resume",17,WHITE,true)
