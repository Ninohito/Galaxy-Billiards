class_name GameSettings
extends RefCounted
## ゲームの設定(SETTINGS 画面で変更する値)。static 変数で全体から読める。
## user://settings.cfg に保存する(Web では IndexedDB に保存される)。
## 物理・ルールの値はここに置かない(チュートリアルのオン/オフ・表示・音・軽量化の好みだけ)。
## 値を変えたら save() を呼ぶ。save() は revision を進めるので、反映が必要な側(SoundManager・ViewModeController など)は
## revision の変化を見て読み直す。

const FILE_PATH: String = "user://settings.cfg"
const SECTION_GAME: String = "game"
const SECTION_VIEW: String = "view"
const SECTION_AUDIO: String = "audio"
const SECTION_PERFORMANCE: String = "performance"

# --- ゲーム(GAME) ------------------------------------------------------------
## チュートリアル(初心者向けの案内)。ON の間、案内が必要そうなショットの後に REFRAIN ボタンを明滅させる(TutorialAdvisor)。
## 今後ストーリーが入ったら、最初の試合だけ特別にする予定。判定は TutorialAdvisor.is_enabled() に集める。
static var tutorial_mode: bool = true
## 表示する言語("en" / "ja"。Localization.LANGUAGES)。
static var language: String = "en"
## AI 対戦の強さ(AiPlayer.Level: 0 = EASY / 1 = NORMAL / 2 = HARD)。タイトル画面で選ぶ。
static var ai_level: int = 1

# --- 表示(DISPLAY) ---------------------------------------------------------
## 3D表示で、ショットを打った後(ボールが動いている間)は自動で俯瞰にする。
## 俯瞰は打つ直前のカメラに近い側の長レール沿いから台全体を映す。ボールが止まると元の視点へ戻る。
static var auto_overview_after_shot: bool = true
## 3D表示で、ショット中(ストローク〜全ボール停止)は2Dのマップ表示を隠す。既定は隠す(ユーザー指示)。
static var hide_map_during_shot: bool = true
## 3Dのキュー操作モードの視点アシスト。ON: 入ると視点がキューの真後ろへ戻り、視点は低い感度・狭い範囲だけ動かせ、
## 操作をやめるとゆっくりまっすぐの目線へ戻る(CameraRig3D)。OFF: 視点モードと同じように自由に動かせる。
static var cue_camera_assist: bool = true

# --- 音(SOUND) ------------------------------------------------------------
## 音量(つまみの位置 0〜1)。実際の音量はつまみの位置の2乗(volume_gain。耳の感じ方に合わせる)。
## バスは default_bus_layout.tres(Master の下に SFX と BGM)。BGM はまだ無い(つまみだけ先に置く)。
static var master_volume: float = 0.8
static var sfx_volume: float = 1.0
static var bgm_volume: float = 0.7

# --- 軽量化(PERFORMANCE) ----------------------------------------------------
## フレームレートの上限。0 = 上限なし(画面のリフレッシュレートどおり)、1 = 60、2 = 30。物理は固定刻みなので結果は変わらない。
static var frame_rate_limit: int = 0
const FRAME_RATE_VALUES: Array[int] = [0, 60, 30]
const FRAME_RATE_NAMES: Array[String] = ["NO LIMIT", "60 FPS", "30 FPS"]
## 3D表示のマップ(2Dの台を重ねた表示)を1フレームおきに描き直す(半分の頻度)。
static var map_half_refresh: bool = false

## 設定が変わるたびに増える(反映する側が変化を見るため)。保存はしない。
static var revision: int = 0

static var _loaded: bool = false


## 保存された設定を読み込み、エンジンに反映する(最初の1回だけ)。
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var file: ConfigFile = ConfigFile.new()
	if file.load(FILE_PATH) == OK:
		tutorial_mode = bool(file.get_value(SECTION_GAME, "tutorial_mode", tutorial_mode))
		language = str(file.get_value(SECTION_GAME, "language", language))
		ai_level = clampi(int(file.get_value(SECTION_GAME, "ai_level", ai_level)), 0, 2)
		auto_overview_after_shot = bool(file.get_value(SECTION_VIEW, "auto_overview_after_shot", auto_overview_after_shot))
		hide_map_during_shot = bool(file.get_value(SECTION_VIEW, "hide_map_during_shot", hide_map_during_shot))
		cue_camera_assist = bool(file.get_value(SECTION_VIEW, "cue_camera_assist", cue_camera_assist))
		if file.has_section_key(SECTION_AUDIO, "master_volume"):
			master_volume = clampf(float(file.get_value(SECTION_AUDIO, "master_volume", master_volume)), 0.0, 1.0)
		elif file.has_section_key(SECTION_AUDIO, "sound_level"):
			# 以前の4段階(OFF / LOW / MID / HIGH の音量 0 / 0.35 / 0.65 / 1.0)から、同じ音量になるつまみの位置へ
			var old_levels: Array[float] = [0.0, 0.35, 0.65, 1.0]
			var level: int = clampi(int(file.get_value(SECTION_AUDIO, "sound_level", 2)), 0, 3)
			master_volume = sqrt(old_levels[level])
		sfx_volume = clampf(float(file.get_value(SECTION_AUDIO, "sfx_volume", sfx_volume)), 0.0, 1.0)
		bgm_volume = clampf(float(file.get_value(SECTION_AUDIO, "bgm_volume", bgm_volume)), 0.0, 1.0)
		frame_rate_limit = clampi(int(file.get_value(SECTION_PERFORMANCE, "frame_rate_limit", frame_rate_limit)), 0, FRAME_RATE_VALUES.size() - 1)
		map_half_refresh = bool(file.get_value(SECTION_PERFORMANCE, "map_half_refresh", map_half_refresh))
	apply_engine()


static func save() -> void:
	revision += 1
	apply_engine()
	var file: ConfigFile = ConfigFile.new()
	file.set_value(SECTION_GAME, "tutorial_mode", tutorial_mode)
	file.set_value(SECTION_GAME, "language", language)
	file.set_value(SECTION_GAME, "ai_level", ai_level)
	file.set_value(SECTION_VIEW, "auto_overview_after_shot", auto_overview_after_shot)
	file.set_value(SECTION_VIEW, "hide_map_during_shot", hide_map_during_shot)
	file.set_value(SECTION_VIEW, "cue_camera_assist", cue_camera_assist)
	file.set_value(SECTION_AUDIO, "master_volume", master_volume)
	file.set_value(SECTION_AUDIO, "sfx_volume", sfx_volume)
	file.set_value(SECTION_AUDIO, "bgm_volume", bgm_volume)
	file.set_value(SECTION_PERFORMANCE, "frame_rate_limit", frame_rate_limit)
	file.set_value(SECTION_PERFORMANCE, "map_half_refresh", map_half_refresh)
	var err: Error = file.save(FILE_PATH)
	if err != OK:
		push_warning("GameSettings: failed to save (%s)" % error_string(err))


## エンジン全体にかかる設定(フレームレートの上限・言語)を反映する。
static func apply_engine() -> void:
	Engine.max_fps = FRAME_RATE_VALUES[clampi(frame_rate_limit, 0, FRAME_RATE_VALUES.size() - 1)]
	Localization.apply(language)


## つまみの位置(0〜1)を音量(振幅の倍率)にする。
static func volume_gain(position: float) -> float:
	return position * position
