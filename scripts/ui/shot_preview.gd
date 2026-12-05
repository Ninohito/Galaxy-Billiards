class_name ShotPreview
extends Label
## SHOT PREVIEW: 次に打つショットの内容(照準方向・撞点・強さ)を1行で表示する。

## 符号付きの小数文字列(例: +0.25 / -0.10)。
static func signed(v: float) -> String:
	var s: String = "%.2f" % v
	return s if v < 0.0 else "+" + s


## 画面上の角度(度、0〜360、右が0で時計回り)。
static func angle_degrees(direction: Vector2) -> float:
	return fposmod(rad_to_deg(direction.angle()), 360.0)


## power_text: 強さの表示文字列(ゲージ未確定のときは "--" など)。
func show_shot(data: ShotData, power_text: String) -> void:
	text = tr("%s CUE   AIM %.1f deg   SPIN X%s Y%s   POWER %s") % [
		tr(CueType.display_name(data.cue_kind)),
		angle_degrees(data.aim_direction),
		signed(data.spin_x),
		signed(data.spin_y),
		power_text,
	]
