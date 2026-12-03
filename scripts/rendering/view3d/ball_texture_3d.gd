class_name BallTexture3D
extends RefCounted
## 3D表示用のボール模様テクスチャ(正距円筒図法)を作る。模様は 2D と同じ BallRenderer.surface_color。
## テクスチャは「3Dメッシュのローカル方向」で引く(shaders/ball_3d.gdshader と対応):
##   u = atan2(x, z) / TAU + 0.5、v = acos(y) / PI

const WIDTH: int = 128
const HEIGHT: int = 64

static var _cache: Dictionary = {}


static func get_texture(ball_id: int) -> ImageTexture:
	if _cache.has(ball_id):
		return _cache[ball_id]
	var img: Image = Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGB8)
	for py in range(HEIGHT):
		var phi: float = (float(py) + 0.5) / float(HEIGHT) * PI
		for px in range(WIDTH):
			var theta: float = ((float(px) + 0.5) / float(WIDTH) - 0.5) * TAU
			var d3: Vector3 = Vector3(sin(phi) * sin(theta), cos(phi), sin(phi) * cos(theta))
			img.set_pixel(px, py, BallRenderer.surface_color(ball_id, View3DMapping.dir_to_2d_local(d3)))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache[ball_id] = tex
	return tex
