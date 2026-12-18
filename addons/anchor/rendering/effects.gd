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
