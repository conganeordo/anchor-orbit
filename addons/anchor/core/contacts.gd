extends RefCounted

static func valid(items,length,count):
	if not items is Array: return false
	var spans={}
	for c in items:
		if not c is Dictionary or not c.get("pins") is Array or not c.get("targets") is Array: return false
		if c.pins.size() not in [1,2] or c.pins.size()!=c.targets.size(): return false
		for key in ["start","end","ease_in","ease_out"]:
			if not c.get(key) is int or c[key]<0 or c[key]>length: return false
		if c.end<c.start+c.ease_in+c.ease_out: return false
		for key in ["weight","tolerance"]:
			if typeof(c.get(key)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(c[key]) or c[key]<0: return false
		if c.weight>1 or not c.get("displacement") is Vector2 or not c.displacement.is_finite(): return false
		for v in c.targets:
			if not v is Vector2 or not v.is_finite(): return false
		if c.targets.size()==2 and c.targets[0].distance_to(c.targets[1])<0.0001: return false
		for id in c.pins:
			if not id is int or id<0 or id>=count: return false
			if not spans.has(id): spans[id]=[]
			for pair in spans[id]:
				if c.start<=pair.y and c.end>=pair.x: return false
			spans[id].append(Vector2i(c.start,c.end))
	return true

static func remove_pin(r,id):
	for clip in r.clips.values():
		if not clip.has("contacts"): continue
		clip.contacts=clip.contacts.filter(func(c):return id not in c.pins)
		for c in clip.contacts:
			for j in c.pins.size():
				if c.pins[j]>id: c.pins[j]-=1
