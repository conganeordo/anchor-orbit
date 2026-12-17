extends RefCounted

const BUILTINS=["弹簧","头发","裙摆","重力","呼吸","眨眼","圆形碰撞","波浪"]
static var extensions={}

# Register trusted code at application startup. Documents contain only data.
static func register(id,processor):
	if not id is String or id.is_empty() or id in BUILTINS or not processor is Callable or not processor.is_valid(): return false
	extensions[id]=processor
	return true

static func types():
	return BUILTINS+extensions.keys()

static func create(id):
	return {"id":id,"amount":12.0,"cycles":2,"damping":0.6,"enabled":true,"x":0.0,"y":0.0}

static func valid(stack):
	if not stack is Array: return false
	for fx in stack:
		if not fx is Dictionary or not fx.get("id") is String or not fx.get("enabled") is bool: return false
		for k in ["amount","cycles","damping","x","y"]:
			if typeof(fx.get(k)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(fx[k]): return false
		if fx.cycles<1 or fx.cycles>100 or fx.damping<0.01 or fx.damping>5: return false
	return true

# Periodic steady state of x'' + 2*zeta*w0*x' + w0²*x = F*cos(w*t).
# Phase is derived solely from the clip clock, so reverse seeks are reproducible.
const PARAMETERS=["amount","cycles","damping","x","y"]

static func evaluated(fx,r):
	var lanes=fx.get("tracks",{}).get(r.current,{})
	if lanes.is_empty(): return fx
	var value=fx.duplicate()
	for k in lanes:
		if not lanes[k].is_empty(): value[k]=r.Motion.sample(lanes[k],r.cursor)
	return value

static func apply(r,l,verts,uv):
	var center=r.warp(l,l.size*0.5)
	var distances:PackedFloat64Array=r.fit_table(l,uv).distances
	for source in l.get("effects",[]):
		if not source.enabled: continue
		var fx=evaluated(source,r)
		if extensions.has(fx.id):
			extensions[fx.id].call(verts,uv,fx,r.cursor,r.fps)
			continue
		var phase=TAU*r.cursor*fx.cycles/r.duration
		var ratio=float(fx.cycles*r.fps)/(r.duration*1.6)
		var a=1.0-ratio*ratio
		var b=2.0*fx.damping*ratio
		var amp=fx.amount/maxf(0.2,sqrt(a*a+b*b))
		var lag=atan2(b,a)
		for i in verts.size():
			var p=uv[i]
			var t=p.y
			var offset=Vector2.ZERO
			match fx.id:
				"弹簧": offset.x=amp*sin(phase-lag)*t
				"头发": offset.x=amp*sin(phase-lag-2*t)*t*t
				"裙摆": offset=Vector2(1,0.35)*amp*sin(phase-lag-TAU*p.x)*t*t
				"重力": offset.y=fx.amount*t*t
				"呼吸": offset=(verts[i]-center)*0.01*fx.amount*sin(phase)
				"眨眼": offset.y=(center.y-verts[i].y)*pow(maxf(0,cos(phase)),40)*clampf(fx.amount/12.0,0,1)
				"圆形碰撞":
					var d=verts[i]-Vector2(fx.x,fx.y)
					if d.length()<fx.amount: offset=(d.normalized() if d.length()>0 else Vector2.UP)*(fx.amount-d.length())
				"波浪": offset.y=fx.amount*sin(phase+TAU*p.x)
			var strength=1.0 if l.local.is_empty() else minf(1.0,distances[i]/18.0)
			verts[i]+=offset*strength
