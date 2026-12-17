extends RefCounted
## Cache image-derived data at import. Texture reads on pointer events force a
## GPU sync, and a full-canvas thumbnail hides small parts under transparent padding.
const TILE=28

static func thumbnail(img):
	var tile=Image.create(TILE,TILE,false,Image.FORMAT_RGBA8)
	tile.fill(Color("283442"))
	for y in range(0,TILE,7):
		for x in range(0,TILE,7):
			if (x+y)%14==0: tile.fill_rect(Rect2i(x,y,7,7),Color("344253"))
	var used=img.get_used_rect()
	if used.has_area():
		var crop=img.get_region(used)
		if crop.get_format()!=Image.FORMAT_RGBA8: crop.convert(Image.FORMAT_RGBA8)
		var scale=float(TILE-2)/maxi(used.size.x,used.size.y)
		crop.resize(maxi(1,roundi(used.size.x*scale)),maxi(1,roundi(used.size.y*scale)),Image.INTERPOLATE_LANCZOS)
		tile.blend_rect(crop,Rect2i(Vector2i.ZERO,crop.get_size()),(tile.get_size()-crop.get_size())/2)
	return ImageTexture.create_from_image(tile)

static func make(img):
	var mask=BitMap.new()
	mask.create_from_image_alpha(img,0.05)
	return {"tex":ImageTexture.create_from_image(img),"png":Marshalls.raw_to_base64(img.save_png_to_buffer()),"mask":mask,"thumbnail":thumbnail(img)}

static func hit(layer,local):
	if layer.get("opacity",1.0)<=0.0: return false
	var mask=layer.assets[layer.variant].mask
	var dims=mask.get_size()
	var pixel=Vector2i(local/layer.size*Vector2(dims))
	return mask.get_bitv(pixel.clamp(Vector2i.ZERO,dims-Vector2i.ONE))
