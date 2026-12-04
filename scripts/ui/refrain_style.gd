class_name RefrainStyle
extends RefCounted
## REFRAIN モード中の青い配色(REFRAIN ボタン・ツールバー・メニュー)。通常の緑の配色との切り替えを行う。
## 元の(緑の)スタイルは、最初に切り替えたときにノードのメタデータへ保存しておき、戻すときに使う。表示のみ。

const BG: Color = Color(0.04, 0.12, 0.32, 1.0)
const BORDER: Color = Color(0.35, 0.65, 1.0, 1.0)
const DIM_BG: Color = Color(0.03, 0.07, 0.2, 1.0)
const DIM_BORDER: Color = Color(0.2, 0.4, 0.7, 1.0)
const TEXT: Color = Color(0.8, 0.92, 1.0, 1.0)
const TEXT_DIM: Color = Color(0.4, 0.5, 0.65, 1.0)

const _BUTTON_STYLES: Array[String] = ["normal", "hover", "pressed", "hover_pressed", "disabled"]
const _BUTTON_COLORS: Array[String] = [
	"font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]
const _META: String = "refrain_original_style"


static func box(bright: bool) -> StyleBoxFlat:
	var b: StyleBoxFlat = StyleBoxFlat.new()
	b.bg_color = BG if bright else DIM_BG
	b.border_color = BORDER if bright else DIM_BORDER
	b.set_border_width_all(1)
	return b


## ボタンを青(blue = true)/元の配色にする。
static func apply_button(button: Button, blue: bool) -> void:
	if not button.has_meta(_META):
		var original: Dictionary = {}
		for key in _BUTTON_STYLES:
			original["s_" + key] = button.get_theme_stylebox(key) if button.has_theme_stylebox_override(key) else null
		for key in _BUTTON_COLORS:
			original["c_" + key] = button.get_theme_color(key) if button.has_theme_color_override(key) else null
		button.set_meta(_META, original)
	var saved: Dictionary = button.get_meta(_META)
	for key in _BUTTON_STYLES:
		if blue:
			button.add_theme_stylebox_override(key, box(key == "hover" or key == "pressed" or key == "hover_pressed"))
		elif saved["s_" + key] != null:
			button.add_theme_stylebox_override(key, saved["s_" + key])
		else:
			button.remove_theme_stylebox_override(key)
	for key in _BUTTON_COLORS:
		if blue:
			button.add_theme_color_override(key, TEXT_DIM if key == "font_disabled_color" else TEXT)
		elif saved["c_" + key] != null:
			button.add_theme_color_override(key, saved["c_" + key])
		else:
			button.remove_theme_color_override(key)


## パネル(窓)を青/元の配色にする。
static func apply_panel(panel: Panel, blue: bool) -> void:
	if not panel.has_meta(_META):
		# null はメタデータを消してしまうので、上書きが無いときは false を入れておく
		panel.set_meta(_META, panel.get_theme_stylebox("panel") if panel.has_theme_stylebox_override("panel") else false)
	var saved: Variant = panel.get_meta(_META)
	if blue:
		panel.add_theme_stylebox_override("panel", box(true))
	elif saved is StyleBox:
		panel.add_theme_stylebox_override("panel", saved)
	else:
		panel.remove_theme_stylebox_override("panel")


## ラベルの文字を青の配色(blue = true)/元の色にする。dim: 補足の文字(暗め)。
static func apply_label(label: Label, blue: bool, dim: bool = false) -> void:
	if not label.has_meta(_META):
		label.set_meta(_META, label.get_theme_color("font_color") if label.has_theme_color_override("font_color") else false)
	var saved: Variant = label.get_meta(_META)
	if blue:
		label.add_theme_color_override("font_color", Color(TEXT, 0.7) if dim else TEXT)
	elif saved is Color:
		label.add_theme_color_override("font_color", saved)
	else:
		label.remove_theme_color_override("font_color")
