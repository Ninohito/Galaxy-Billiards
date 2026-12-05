extends Node2D
## 宇宙の背景(単色+星)。固定シードなので毎回同じ配置になる。

const BACKGROUND_COLOR: Color = Color("0b0720")

@export var star_count: int = 110
@export var star_seed: int = 7


func _draw() -> void:
	var size: Vector2i = Vector2i(get_viewport_rect().size)
	draw_rect(Rect2(0, 0, size.x, size.y), BACKGROUND_COLOR)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = star_seed
	# 星の密度は画面の広さによらず同じ(star_count は 640x360 のときの数)
	var count: int = roundi(float(star_count) * float(size.x * size.y) / (640.0 * 360.0))
	for _i in range(count):
		var p: Vector2i = Vector2i(rng.randi_range(0, size.x - 1), rng.randi_range(0, size.y - 1))
		var b: float = rng.randf_range(0.25, 1.0)
		var c: Color = Color(0.75, 0.8, 1.0, b)
		draw_rect(Rect2(p.x, p.y, 1, 1), c)
		if b > 0.9:
			draw_rect(Rect2(p.x - 1, p.y, 3, 1), Color(c, 0.35))
			draw_rect(Rect2(p.x, p.y - 1, 1, 3), Color(c, 0.35))
