extends Node2D
var tiles=[]
func build(layout):
	tiles=layout
	for rect in tiles:
		var body=StaticBody2D.new()
		var shape=CollisionShape2D.new()
		shape.shape=RectangleShape2D.new()
		shape.shape.size=rect.size
		shape.position=rect.get_center()
		body.add_child(shape)
		add_child(body)

func _draw():
	for rect in tiles:
		var x=rect.position.x
		var y=rect.position.y
		var w=rect.size.x
		var h=rect.size.y
		draw_rect(rect,Color("101632"))
		draw_rect(rect,Color("070e24"),false,5)
		for i in range(10,int(w)-69,83):
			draw_rect(Rect2(x+i,y+25,73,h-32),Color("1a2141"))
			draw_line(Vector2(x+i,y+26),Vector2(x+i+72,y+26),Color("34345a"),2)
			for j in 3:
				draw_rect(Rect2(x+i+11+j*11,y+33,6,3),Color("42456c"))
			if h<90: continue
			for k in range(54,int(h)-32,87):
				draw_line(Vector2(x+i+6,y+k),Vector2(x+i+65,y+k+58),Color("101731"),9)
				draw_line(Vector2(x+i+6,y+k+58),Vector2(x+i+65,y+k),Color("101731"),9)
		draw_rect(Rect2(x,y,w,18),Color("26617a"))
		draw_rect(Rect2(x,y,w,6),Color("76f5da"))
		draw_rect(Rect2(x,y,w,2),Color("dcfff4"))
		draw_rect(Rect2(x,y+6,w,4),Color("43beba"))
		for i in range(20,int(w)-20,48):
			draw_rect(Rect2(x+i,y+8,4,9),Color("152744"))
		for edge in [x,x+w-39]:
			draw_rect(Rect2(edge,y,39,18),Color("182338"))
			for j in 3:
				var a=Vector2(edge+4+j*11,y+15)
				draw_line(a,a+Vector2(7,-13),Color("ffba59"),6,true)
			draw_rect(Rect2(edge,y,39,3),Color("ffeab0"))
			draw_circle(Vector2(edge+19,y+27),3,Color("45d4c4"))
		if h<90:
			for k in [0.25,0.75]:
				draw_rect(Rect2(x+w*k-20,y+h,40,6),Color("253857"))
				draw_rect(Rect2(x+w*k-15,y+h+6,30,3),Color("67f9ee"))
