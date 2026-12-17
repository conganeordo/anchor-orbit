extends Resource
## Assign a .anchor import or call update_source explicitly for live tools.
const Doc=preload("document.gd")
const Rig=preload("../rigging/rig.gd")
@export_storage var content:String:
	set(value):
		if value==content: return
		content=value
		prototype=null
		emit_changed()
var prototype

func update_source(text):
	var parsed=Doc.decode(text)
	if not parsed: return false
	if content==text: return true
	content=text
	if not prototype: prototype=parsed
	return true

func instantiate_rig():
	if not prototype: prototype=Doc.decode(content)
	if not prototype: return null
	var rig=Rig.new()
	rig.current=prototype.current
	rig.mode=prototype.mode
	# Player clips are read-only. Layer dictionaries and pin poses are per actor.
	rig.points=prototype.points.duplicate(true)
	rig.layers=prototype.layers.duplicate(true)
	for clip in prototype.clips.values():
		if not clip.has("rest"): clip.rest=prototype.pose()
	rig.clips=prototype.clips
	return rig
