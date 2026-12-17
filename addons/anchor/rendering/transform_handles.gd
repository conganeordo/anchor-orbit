extends RefCounted
## Preview changes in the canvas. Commit on release to avoid writing
## intermediate keys, and leave the undo/redo stacks untouched on Escape.
var visible=false
var prop=""
var original_present=false
var start=0.0
var current=0.0
var initial_distance=0.0
var previous=Vector2.ZERO
var rotation=0.0
var origin=Vector2.ZERO

func available(stage):
	if stage.selected<0 or stage.selected>=stage.rig.layers.size(): return false
	var l=stage.rig.layers[stage.selected]
	return l.ids.size()<=1 and not l.get("locked",false)

func pivot(stage):
	var l=stage.rig.layers[stage.selected]
	if l.ids.is_empty(): return l.origin+l.size*0.5
	return stage.rig.points[l.ids[0]].p

func handles(stage):
	var l=stage.rig.layers[stage.selected]
	var p=pivot(stage)
	var angle=l.get("angle",0.0)+deg_to_rad(l.get("turn",0.0))
	var radius=72.0/stage.zoom
	return {"turn":p+Vector2.UP.rotated(angle)*radius,"magnify":p+Vector2.RIGHT.rotated(angle)*radius}

func begin(stage,p):
	if not visible or not available(stage): return false
	var h=handles(stage)
	for name in h:
		if h[name].distance_to(p)>13.0/stage.zoom: continue
		prop=name
		var l=stage.rig.layers[stage.selected]
		original_present=l.has(name)
		start=l.get(name,0.0 if name=="turn" else 1.0)
		current=start
		origin=pivot(stage)
		previous=p-origin
		rotation=0.0
		initial_distance=previous.length()
		return true
	return false

func preview(stage,p,snap):
	var delta=p-origin
	if delta.length()*stage.zoom<1.0: return
	if prop=="turn":
		rotation+=rad_to_deg(previous.angle_to(delta))
		current=snappedf(start+rotation,15.0) if snap else start+rotation
	else:
		var scale=start*delta.length()/initial_distance
		current=clampf(snappedf(scale,0.05) if snap else scale,0.01,100)
	previous=delta
	stage.rig.layers[stage.selected][prop]=current
	stage.refresh()

func finish(e,commit):
	if prop=="": return
	var l=e.r.layers[e.stage.selected]
	var name=prop
	prop=""
	if original_present: l[name]=start
	else: l.erase(name)
	if not commit or is_equal_approx(current,start):
		e.refresh("已取消变换" if not commit else "")
		return
	e.remember()
	l[name]=current
	e.channel=name
	if e.auto_key and e.animating: e.record()
	else: e.refresh()
	e.panels.stale=true

func draw(stage):
	if not visible or not available(stage): return
	var h=handles(stage)
	var p=pivot(stage)
	var u=1.0/stage.zoom
	var ink=Color("111823")
	var amber=Color("ffbd63")
	var blue=Color("75c8ff")
	stage.draw_arc(p,72*u,0,TAU,96,Color(0.60,0.86,1.0,0.6),1.4*u,true)
	for name in h:
		var loc=h[name]
		if name=="magnify" and prop==name: loc=p+previous
		var color=amber if name=="turn" else blue
		stage.draw_line(p,loc,color,1.6*u,true)
		if name=="turn":
			stage.draw_circle(loc,10*u,ink,true,-1,true)
			stage.draw_arc(loc,6*u,0,TAU,24,color,3*u,true)
		else:
			stage.draw_rect(Rect2(loc-Vector2.ONE*9*u,Vector2.ONE*18*u),ink)
			stage.draw_rect(Rect2(loc-Vector2.ONE*6*u,Vector2.ONE*12*u),color)
	stage.draw_circle(p,4*u,Color.WHITE,true,-1,true)
