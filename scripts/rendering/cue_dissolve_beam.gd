class_name CueDissolveBeam
extends Node2D
## キュー消失時の最後に細い光の線が中央へ収束する演出(別レイヤー)を描画する。
## CueRenderer の子として配置され、Dissolve Shader を受けずに軸上へ重畳描画される。

const GLOW_COLOR: Color = Color(0.25, 0.95, 0.85, 0.65)
const CORE_COLOR: Color = Color(0.95, 1.0, 1.0, 1.0)

var _progress: float = 0.0
var _tip_distance: float = CueRenderer.REST_TIP_DISTANCE
var _cue_length: float = 0.0


func set_beam(p_progress: float, p_tip_distance: float, p_cue_length: float) -> void:
	_progress = p_progress
	_tip_distance = p_tip_distance
	_cue_length = p_cue_length
	visible = p_progress >= 0.45 and p_progress < 1.0
	if visible:
		queue_redraw()


func _draw() -> void:
	if _progress < 0.45 or _progress >= 1.0 or _cue_length <= 0.0:
		return

	var center_x: float = -_tip_distance - _cue_length * 0.5
	var half_len: float = _cue_length * 0.5
	var alpha: float = 1.0

	if _progress < 0.72:
		var t_in: float = clampf((_progress - 0.45) / 0.27, 0.0, 1.0)
		alpha = t_in
	else:
		var t_out: float = clampf((_progress - 0.72) / 0.28, 0.0, 1.0)
		half_len *= pow(1.0 - t_out, 2.2)
		alpha = 1.0 - pow(t_out, 3.0)

	if half_len >= 1.0:
		var glow_a: Color = Color(GLOW_COLOR.r, GLOW_COLOR.g, GLOW_COLOR.b, GLOW_COLOR.a * alpha)
		var core_a: Color = Color(CORE_COLOR.r, CORE_COLOR.g, CORE_COLOR.b, CORE_COLOR.a * alpha)
		draw_rect(Rect2(center_x - half_len, -1.0, half_len * 2.0, 2.0), glow_a)
		draw_rect(Rect2(center_x - half_len, -0.5, half_len * 2.0, 1.0), core_a)

	# 収束点の中心フラッシュ
	if _progress >= 0.72:
		var t_spark: float = clampf((_progress - 0.72) / 0.28, 0.0, 1.0)
		var spark_alpha: float = sin(t_spark * PI)
		if spark_alpha > 0.02:
			var spark_col: Color = Color(1.0, 1.0, 1.0, spark_alpha)
			draw_rect(Rect2(center_x - 1.5, -1.5, 3.0, 3.0), spark_col)
