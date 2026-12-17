extends RefCounted
## Document camera coordinates do not depend on editor window dimensions.
const DEFAULTS={"width":1024,"height":1024,"x":0.0,"y":0.0,"view_height":512.0,"start":0,"until":0,"audio":false}

static func get_for(r):
	var config=DEFAULTS.duplicate()
	config.merge(r.clips[r.current].get("render",{}),true)
	for key in ["x","y","view_height"]: config[key]=float(config[key])
	return config

static func bounds(config):
	var size=Vector2(float(config.width)/config.height,1.0)*config.view_height
	return Rect2(Vector2(config.x,config.y)-size*0.5,size)

static func limit(config,duration):
	return duration if config.until==0 else config.until

static func validate(config,duration):
	if not config is Dictionary: return "需要输出设置"
	for prop in ["width","height","start","until"]:
		if not config.get(prop) is int: return "像素尺寸和帧号须为整数"
	for prop in ["view_height","x","y"]:
		if typeof(config.get(prop)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(config[prop]): return "取景参数须为数字"
	if not config.get("audio") is bool: return "音频开关无效"
	if config.width<16 or config.height<16 or config.width>8192 or config.height>8192: return "宽高须在 16–8192 像素范围内"
	if config.width*config.height>16777216: return "单帧最多 16777216 像素，请缩小宽高"
	if config.view_height<=0.0 or config.view_height>1000000.0: return "取景高度须在 0 到 1000000 之间"
	var end=limit(config,duration)
	if end>duration or config.start<0 or config.start>=end: return "起点应小于终点，终点不能超过片段时长"
	return ""

static func from_view(stage):
	return {"x":-stage.pan.x/stage.zoom,"y":-stage.pan.y/stage.zoom,"view_height":stage.size.y/stage.zoom}
