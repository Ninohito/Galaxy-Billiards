class_name ToggleFx
extends RefCounted
## 切り替え系のボタン(ON/OFF・キュー・視点など)を押したときの小さなアニメーション。
## 一瞬大きく明るくなり、弾むように元へ戻る。表示だけで、ボタンの状態には触れない。

const POP_SCALE: float = 1.18
const DURATION: float = 0.22
## 押した瞬間の明るさ(modulate)。1 より大きいと白く光る。
const FLASH_COLOR: Color = Color(1.9, 1.9, 1.5, 1.0)
const META_KEY: StringName = &"toggle_fx_tween"


static func play(control: Control) -> void:
	if control == null or not control.is_inside_tree():
		return
	if control.has_meta(META_KEY):
		var old: Tween = control.get_meta(META_KEY) as Tween
		if old != null and old.is_valid():
			old.kill()
	control.pivot_offset = control.size * 0.5
	control.scale = Vector2.ONE * POP_SCALE
	control.modulate = FLASH_COLOR
	var tween: Tween = control.create_tween().set_parallel(true)
	tween.tween_property(control, "scale", Vector2.ONE, DURATION) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "modulate", Color.WHITE, DURATION * 1.4) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	control.set_meta(META_KEY, tween)
