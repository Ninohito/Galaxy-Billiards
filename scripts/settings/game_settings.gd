class_name GameSettings
extends RefCounted
## ゲームの設定(SETTINGS 画面で変更する値)。static 変数で全体から読める。
## user://settings.cfg に保存する(Web では IndexedDB に保存される)。
## 物理・ルールの値はここに置かない(表示・操作の好みだけ)。

const FILE_PATH: String = "user://settings.cfg"
const SECTION_VIEW: String = "view"

## 3D表示で、ショットを打った後(ボールが動いている間)は自動で俯瞰にする。
## 俯瞰の向きは打つ直前の視点の向きから(真上へ引いて台全体を映す)。ボールが止まると元の視点へ戻る。
static var auto_overview_after_shot: bool = true
## 3D表示で、ショット中(ストローク〜全ボール停止)は2Dのマップ表示を隠す。既定は隠さない(表示する)。
static var hide_map_during_shot: bool = false
## 3Dのキュー操作モードの視点アシスト。ON: 入ると視点がキューの真後ろへ戻り、視点は低い感度・狭い範囲だけ動かせ、
## 操作をやめるとゆっくりまっすぐの目線へ戻る(CameraRig3D)。OFF: 視点モードと同じように自由に動かせる。
static var cue_camera_assist: bool = true

static var _loaded: bool = false


## 保存された設定を読み込む(最初の1回だけ)。
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var file: ConfigFile = ConfigFile.new()
	if file.load(FILE_PATH) != OK:
		return
	auto_overview_after_shot = bool(file.get_value(SECTION_VIEW, "auto_overview_after_shot", auto_overview_after_shot))
	hide_map_during_shot = bool(file.get_value(SECTION_VIEW, "hide_map_during_shot", hide_map_during_shot))
	cue_camera_assist = bool(file.get_value(SECTION_VIEW, "cue_camera_assist", cue_camera_assist))


static func save() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value(SECTION_VIEW, "auto_overview_after_shot", auto_overview_after_shot)
	file.set_value(SECTION_VIEW, "hide_map_during_shot", hide_map_during_shot)
	file.set_value(SECTION_VIEW, "cue_camera_assist", cue_camera_assist)
	var err: Error = file.save(FILE_PATH)
	if err != OK:
		push_warning("GameSettings: failed to save (%s)" % error_string(err))
