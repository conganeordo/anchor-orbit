extends RefCounted
## Godot example. Keep sheet.json and its PNG pages together.
## Set AnimatedSprite2D.centered=false and offset=-origin for project alignment.
static func load_sheet(path):
	var info=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not info is Dictionary or info.get("anchor_sheet")!=1: return null
	var pages=[]
	for page in info.pages:
		if page.get_file()!=page: return null
		var file=path.get_base_dir().path_join(page)
		var texture
		if file.begins_with("res://") and ResourceLoader.exists(file): texture=load(file)
		else:
			var img=Image.load_from_file(file)
			if img: texture=ImageTexture.create_from_image(img)
		if not texture: return null
		pages.append(texture)
	var frames=SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation(info.name)
	frames.set_animation_loop(info.name,info.loop)
	frames.set_animation_speed(info.name,info.fps)
	for f in info.frames:
		var tex=AtlasTexture.new()
		tex.atlas=pages[int(f.page)]
		tex.region=Rect2(f.rect[0],f.rect[1],f.rect[2],f.rect[3])
		tex.filter_clip=true
		frames.add_frame(info.name,tex)
	return {"frames":frames,"origin":Vector2(info.origin[0],info.origin[1]),"info":info}

static func marker(sheet,frame,title):
	if not sheet.info.has("markers") or frame<0 or frame>=sheet.info.frames.size(): return null
	var m=sheet.info.markers[frame].get(title)
	if not m: return null
	return Transform2D(m[2],Vector2(m[0],m[1])*sheet.info.scale)
