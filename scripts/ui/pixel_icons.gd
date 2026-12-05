class_name PixelIcons
extends RefCounted
## UI用の小さなドット絵アイコン(黄色)をコードで作る。

const ICON_COLOR: Color = Color(1.0, 0.92, 0.3, 1.0)
## アイコンの1ドットの大きさ(画面のpx)。960x540 の UI に合わせて2倍で描く。
const DOT: int = 2


## dir の向きの小さな三角形(5x5)。color: 色(既定は黄色)。
static func arrow(dir: Vector2i, color: Color = ICON_COLOR) -> ImageTexture:
	var img: Image = Image.create(5, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for k in range(3):
		# k=0 が先端(1ドット)、k=2 が底辺(5ドット)
		for j in range(-k, k + 1):
			var along: int = k + 1  # 先端からの位置(1〜3)
			var p: Vector2i
			if dir == Vector2i.RIGHT:
				p = Vector2i(4 - along, 2 + j)
			elif dir == Vector2i.LEFT:
				p = Vector2i(along, 2 + j)
			elif dir == Vector2i.UP:
				p = Vector2i(2 + j, along)
			else:
				p = Vector2i(2 + j, 4 - along)
			img.set_pixelv(p, color)
	return _texture(img)


## 歯車(11x11、歯8枚、中央に穴)。
static func gear() -> ImageTexture:
	var size: int = 11
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var c: float = float(size - 1) * 0.5
	for y in range(size):
		for x in range(size):
			var d: Vector2 = Vector2(float(x) - c, float(y) - c)
			var r: float = d.length()
			# 歯: 45度ごと。角度の中心からのずれ(ラジアン)
			var a: float = fposmod(d.angle() + PI / 8.0, PI / 4.0) - PI / 8.0
			var body: bool = r <= 3.7
			var tooth: bool = r <= 5.3 and absf(a) * r <= 0.9
			if (body or tooth) and r > 1.5:
				img.set_pixel(x, y, ICON_COLOR)
	return _texture(img)


static func _texture(img: Image) -> ImageTexture:
	img.resize(img.get_width() * DOT, img.get_height() * DOT, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)
