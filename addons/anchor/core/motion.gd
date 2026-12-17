extends RefCounted

const LAYER_PROPERTIES=["variant","opacity","turn","magnify"]
const DEFAULTS={"turn":0.0,"magnify":1.0,"opacity":1.0,"variant":0,"p":Vector2.ZERO}

static func clip(title="主动画",length=48,fps=24):
	return {"title":title,"length":length,"fps":fps,"keys":{},"events":[]}

static func track(obj,name,prop,create=false):
	if create:
		if not obj.has("tracks"): obj.tracks={}
		if not obj.tracks.has(name): obj.tracks[name]={}
		if not obj.tracks[name].has(prop): obj.tracks[name][prop]=[]
	return obj.get("tracks",{}).get(name,{}).get(prop,[])

static func put(arr,t,value,curve):
	for k in arr:
		if k.t==t:
			k.value=value
			k.curve=curve
			return
	arr.append({"t":t,"value":value,"curve":curve})
	arr.sort_custom(func(a,b): return a.t<b.t)

# Two numbers are the legacy Y-only form. Four are cubic (x1,y1,x2,y2).
static func valid_curve(c):
	if c is String: return c in ["linear","step"]
	if not c is Array or c.size() not in [2,4]: return false
	for n in c:
		if typeof(n) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(n) or n<0 or n>1: return false
	return true

static func cubic(t,a,b):
	var v=1.0-t
	return 3*v*v*t*a+3*v*t*t*b+t*t*t

static func ease_fraction(c,u):
	if u<=0.0: return 0.0
	if u>=1.0: return 1.0
	if c is String: return 0.0 if c=="step" else u
	if c.size()==2: return cubic(u,c[0],c[1])
	# Invert the graph's time axis, including nearly vertical end tangents.
	var lo=0.0
	var hi=1.0
	for _step in 21:
		var mid=(lo+hi)*0.5
		if cubic(mid,c[0],c[2])<u: lo=mid
		else: hi=mid
	return cubic((lo+hi)*0.5,c[1],c[3])

static func sample(arr,t):
	if t<=arr.front().t: return arr.front().value
	for i in range(1,arr.size()):
		var b=arr[i]
		if t>=b.t: continue
		var a=arr[i-1]
		if a.curve is String and a.curve=="step": return a.value
		var u=ease_fraction(a.curve,(t-a.t)/float(b.t-a.t))
		if a.value is Vector2: return a.value.lerp(b.value,u)
		return lerpf(a.value,b.value,u)
	return arr.back().value

static func validate(obj,clips,props):
	var tracks=obj.get("tracks",{})
	if not tracks is Dictionary: return false
	for name in tracks:
		if not clips.has(name) or not tracks[name] is Dictionary: return false
		for prop in tracks[name]:
			if prop not in props or not tracks[name][prop] is Array: return false
			var prev=-1
			for k in tracks[name][prop]:
				if not k is Dictionary or not k.get("t") is int or k.t<=prev or k.t>clips[name].length: return false
				prev=k.t
				var c=k.get("curve")
				if not valid_curve(c): return false
				var v=k.get("value")
				if prop in ["p","relative"] and not v is Vector2: return false
				if prop=="control":
					if not v is Dictionary or not v.get("world") is Vector2 or c!="step": return false
					for flag in ["follow","block","locked"]:
						if not v.get(flag) is bool: return false
				if prop=="variant" and (not v is int or v<0 or v>=obj.assets.size() or not c is String or c!="step"): return false
				if prop in ["amount","cycles","damping","x","y"]:
					if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(v): return false
					if prop=="cycles" and (v<1 or v>100): return false
					if prop=="damping" and (v<0.01 or v>5): return false
				if prop in ["magnify","turn"] and (typeof(v) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(v)): return false
				if prop=="magnify" and (v<0.01 or v>100): return false
				if prop=="opacity" and (typeof(v) not in [TYPE_FLOAT,TYPE_INT] or v<0 or v>1): return false
	return true
