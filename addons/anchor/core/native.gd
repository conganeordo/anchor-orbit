extends RefCounted
## Explicit loading also supports --script on a fresh checkout before editor import.
const PATH="res://addons/anchor/anchor.gdextension"
const Doc=preload("document.gd")
const Effects=preload("../rendering/effects.gd")

static func create():
	if not ClassDB.class_exists("AnchorCore"):
		GDExtensionManager.load_extension(PATH)
	if not ClassDB.class_exists("AnchorCore"):
		push_error("Missing AnchorCore. Build or install the native library in addons/anchor/bin.")
		return null
	return ClassDB.instantiate("AnchorCore")

var core
var signature
var frozen=false
var overlay_json="[]"

func clear():
	signature=null
	core=null

func prepare(r,recheck=false):
	if frozen and core and not recheck: return true
	# Exclude mutable output positions, sampled attributes and texture bytes.
	var inputs=[r.mode,r.clips]
	for a in r.points:
		var pin=a.duplicate()
		if not a.get("locked",false): pin.erase("p")
		inputs.append(pin)
	for l in r.layers:
		# Preserve unanimated defaults across clips, including tracks added after load.
		for track in l.get("tracks",{}).values():
			for prop in ["turn","magnify","opacity"]:
				if track.has(prop) and not l.has("base_"+prop):
					l["base_"+prop]=l.get(prop,r.Motion.DEFAULTS[prop])
		var item=l.duplicate()
		item.assets=l.get("assets",[null]).size()
		item.erase("variant")
		for prop in ["turn","magnify","opacity"]:
			if item.has("base_"+prop): item.erase(prop)
		inputs.append(item)
	var key=hash(inputs)
	if core and signature==key: return true
	var layers=[]
	for l in r.layers:
		var copy=l.duplicate()
		copy.merge({"title":"","origin":Vector2.ZERO,"size":Vector2.ONE,"visible":true,"variant":0,"soft":false})
		copy.assets=[]
		for _i in l.get("assets",[null]).size(): copy.assets.append("")
		layers.append(copy)
	var snapshot={"anchor":2,"mode":r.mode,"points":r.points.duplicate(true),"layers":layers.duplicate(true),"current":r.current,"clips":[]}
	for c in r.clips.values():
		var clip={"title":c.title,"fps":c.fps,"length":c.length,"events":c.events,"frames":[]}
		if c.has("rest"): clip.rest=c.rest.duplicate(true)
		if c.has("contacts"): clip.contacts=c.contacts.duplicate(true)
		if c.has("order"): clip.order=c.order
		for t in c.keys:
			clip.frames.append({"frame":t,"pose":c.keys[t].duplicate(true)})
		snapshot.clips.append(clip)
	var next=create()
	if not next: return false
	var error=next.compile_project(JSON.stringify(Doc.map_values(snapshot,true),"",false,true))
	if error!="":
		push_error("AnchorCore: "+error)
		return false
	core=next
	signature=key
	overlay_json="[]"
	return true

func overlays(r,items):
	if not prepare(r): return false
	var payload=JSON.stringify(items)
	if payload==overlay_json: return true
	if not core.set_overlays(payload): return false
	overlay_json=payload
	return true

func positions(r):
	var pts=PackedVector2Array()
	pts.resize(r.points.size())
	for i in r.points.size(): pts[i]=r.points[i].p
	return pts

func solve(r,targets,mode):
	if not prepare(r): return
	var ids=PackedInt32Array(targets.keys())
	var out=core.solve(r.cursor,positions(r),ids,PackedVector2Array(targets.values()),mode)
	if out.size()!=r.points.size(): return
	for i in out.size(): r.points[i].p=out[i]
